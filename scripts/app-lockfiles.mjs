#!/usr/bin/env node
// Writes apps/<app>/pnpm-lock.yaml from the root pnpm-lock.yaml.
//
// Laravel Cloud deploys each app from its own folder and checks the lockfile it finds there against that
// folder's package.json, reading the lockfile's root importer ("."). The workspace lockfile's root importer is
// the repo root, so a link to it fails that check. Each app gets a copy where its own importer is ".", pruned to
// the packages it reaches (directly or through the workspace packages it links). Versions come from the root
// lockfile, which stays the only one pnpm uses: installs run from the repo root.
//
// Usage: node scripts/app-lockfiles.mjs          write the files
//        node scripts/app-lockfiles.mjs --check  exit 1 if a committed file is stale (CI)

import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { dirname, join, posix, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const APPS = ['apps/web', 'apps/admin'];
const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const check = process.argv.includes('--check');

const text = readFileSync(join(root, 'pnpm-lock.yaml'), 'utf8').replace(/\r\n/g, '\n');
const lines = text.split('\n');

// Top-level sections: "key:" lines at column 0, with everything up to the next one.
const sections = new Map();
let current = null;
for (const line of lines) {
  const top = /^([A-Za-z]\w*):/.exec(line);
  if (top) {
    current = top[1];
    sections.set(current, [line]);
  } else if (current) {
    sections.get(current).push(line);
  }
}

// Entries two spaces in: name -> lines (key line first, trailing blank lines dropped).
function entries(name) {
  const map = new Map();
  let key = null;
  for (const line of sections.get(name)?.slice(1) ?? []) {
    const m = /^  (\S.*):(?: \{\})?$/.exec(line);
    if (m && !line.startsWith('   ')) {
      key = unquote(m[1]);
      map.set(key, [line]);
    } else if (key) {
      map.get(key).push(line);
    }
  }
  for (const body of map.values()) while (body.at(-1) === '') body.pop();
  return map;
}

const unquote = (s) => s.replace(/^'(.*)'$/, '$1');

const importers = entries('importers');
const packages = entries('packages');
const snapshots = entries('snapshots');

// Importer body -> [{ name, version }] for every dependency group.
function importerDeps(body) {
  const deps = [];
  let name = null;
  for (const line of body) {
    const n = /^      (\S.*):$/.exec(line);
    if (n) name = unquote(n[1]);
    const v = /^        version: (.+)$/.exec(line);
    if (v && name) deps.push({ name, version: unquote(v[1]) });
  }
  return deps;
}

// Snapshot body -> "name@version" keys of its dependencies and optional dependencies.
function snapshotDeps(body) {
  const out = [];
  let inDeps = false;
  for (const line of body.slice(1)) {
    const group = /^    (\w+):/.exec(line);
    if (group) inDeps = group[1] === 'dependencies' || group[1] === 'optionalDependencies';
    const dep = /^      (\S.*?): (.+)$/.exec(line);
    if (inDeps && dep) out.push(`${unquote(dep[1])}@${unquote(dep[2])}`);
  }
  return out;
}

// "name@1.2.3(peer@4)" -> "name@1.2.3" (the packages: key).
const packageKey = (snapshotKey) => snapshotKey.replace(/\(.*$/, '');

function build(app) {
  const own = importers.get(app);
  if (!own) throw new Error(`No importer "${app}" in pnpm-lock.yaml`);

  // Walk the app and the workspace packages it links, collecting registry snapshots.
  const seenImporters = new Set();
  const wanted = new Set();
  const queue = [];
  const visitImporter = (path) => {
    if (seenImporters.has(path)) return;
    seenImporters.add(path);
    for (const { version } of importerDeps(importers.get(path) ?? [])) {
      if (version.startsWith('link:')) visitImporter(posix.join(path, version.slice(5)));
    }
    for (const { name, version } of importerDeps(importers.get(path) ?? [])) {
      if (!version.startsWith('link:')) queue.push(`${name}@${version}`);
    }
  };
  visitImporter(app);
  while (queue.length) {
    const key = queue.pop();
    if (wanted.has(key)) continue;
    if (!snapshots.has(key)) throw new Error(`${app}: "${key}" is not in the snapshots section`);
    wanted.add(key);
    queue.push(...snapshotDeps(snapshots.get(key)));
  }

  const keep = (map, keys) => [...map].filter(([key]) => keys.has(key)).flatMap(([, body]) => [...body, '']);
  const head = lines.slice(0, lines.findIndex((l) => l.startsWith('importers:')));
  const importerBody = own.slice(1);

  return [
    `# Generated from ../../pnpm-lock.yaml by scripts/app-lockfiles.mjs, for Laravel Cloud. Do not edit.`,
    ...head,
    'importers:',
    '',
    '  .:',
    ...importerBody,
    '',
    'packages:',
    '',
    ...keep(packages, new Set([...wanted].map(packageKey))),
    'snapshots:',
    '',
    ...keep(snapshots, wanted),
  ]
    .join('\n')
    .replace(/\n+$/, '\n');
}

let stale = false;
for (const app of APPS) {
  const file = join(root, app, 'pnpm-lock.yaml');
  const next = build(app);
  const prev = existsSync(file) ? readFileSync(file, 'utf8').replace(/\r\n/g, '\n') : null;
  if (prev === next) continue;
  if (check) {
    console.error(`${app}/pnpm-lock.yaml is out of date. Run 'node scripts/app-lockfiles.mjs' and commit it.`);
    stale = true;
  } else {
    writeFileSync(file, next);
    console.log(`Wrote ${app}/pnpm-lock.yaml`);
  }
}
process.exit(stale ? 1 : 0);
