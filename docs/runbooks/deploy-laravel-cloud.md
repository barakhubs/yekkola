# Deploying the Next.js apps on Laravel Cloud

The web app and the back office deploy as two separate Cloud applications from this one repository (Cloud monorepo
support). Each is scoped to its own folder.

## Why it is set up this way

- **Only the app's folder is deployed**, but the whole repository is available during the build. We use pnpm
  workspaces, so `apps/<app>/node_modules` is mostly links into the root `node_modules`, which would not be deployed.
  Both apps therefore build with `output: "standalone"` (`next.config.ts`): `next build` writes a self-contained
  server, with its dependencies copied in, under `apps/<app>/.next/standalone/`. `scripts/standalone-assets.mjs`
  (run by each app's `build` script) copies `.next/static` (and `public/`, if any) next to it.
- **Cloud needs a lockfile in the app's folder that matches that folder's `package.json`.** Before building, it
  reads the lockfile's root importer (`.`) and fails if the app's dependencies aren't there ("Your pnpm-lock.yaml is
  out of sync with package.json…"). The workspace lockfile at the repo root lists the repo root as `.`, so
  `apps/admin/pnpm-lock.yaml` and `apps/web/pnpm-lock.yaml` are generated copies of it, with the app as `.` and only
  the packages that app reaches: `pnpm lockfiles` (`scripts/app-lockfiles.mjs`). **Run it after any change to the
  root lockfile** and commit the result; CI (`web.yml`) fails if they are stale. The installs themselves still run
  from the repo root against the root lockfile (build command below). The files used to be symlinks to the root
  lockfile, which Cloud's check rejects.
- **Start:** Cloud runs the `start` script, which is `node start.mjs`: it starts the standalone server on `PORT`
  (set by Cloud) and listens on every interface, **IPv4 and IPv6** (`HOSTNAME=::`). Cloud's startup probes come
  over IPv6: with `0.0.0.0` the server starts, the probe never reaches it, and Cloud aborts the deployment
  ("App cluster shutdown drain… exitCode 143").
- **Health check:** both apps also serve `GET /up` → 200 `ok` (`src/app/up/route.ts`), outside the locale
  middleware, for a custom HTTP health check if one is set.

## Settings per application

| Setting | `yekkola-admin` | `yekkola-web` |
| --- | --- | --- |
| Root directory | `apps/admin` | `apps/web` |
| Runtime | Node.js 22, 24 or 26 | Node.js 22, 24 or 26 |
| Build command | see below | see below |
| Start command | `node start.mjs` | `node start.mjs` |

Build command (replace `admin` with `web` for the web app):

```sh
cd ../.. && pnpm --filter @yekkola/admin build
```

**Don't install in the build command.** Cloud runs `pnpm install` at the workspace root on its own before the
build command, with its own pnpm store. A second `pnpm install` sees modules from a different store and stops at
an interactive prompt ("The modules directories will be removed and reinstalled from scratch. Proceed?"). The
prompt has no line ending, so it doesn't show in the log, and the build hangs until it times out. Cloud picks the
pnpm version from `packageManager` in the app's `package.json` (`pnpm@10.11.0`, the same as the root one): update
all three together.

## Environment variables

Set them on each Cloud environment from the app's `.env.example`. `NEXT_PUBLIC_*` values are compiled into the
browser code at build time: **redeploy after changing one**.

- Both: `NEXT_PUBLIC_API_URL` (the API's origin, on the same parent domain), `NEXT_PUBLIC_IMAGE_HOSTS`,
  `NEXT_PUBLIC_TURNSTILE_SITE_KEY`.
- Web only: `NEXT_PUBLIC_SITE_URL` (Cloud sets it to the app's URL), `WEB_SERVER_KEY`, `WEB_REVALIDATE_SECRET`
  (same values as in the API), optional `API_INTERNAL_URL`, `ANDROID_APP_FINGERPRINTS` (Android App Links;
  see [mobile-release.md](mobile-release.md)).
- On the API: `FRONTEND_WEB_URL` and `FRONTEND_ADMIN_URL` must be these apps' URLs (CORS, "View as" redirects).
- Staging without an SMS provider: `OTP_TEST_CODE=<6 digits>` makes every sign-in code that value (no log or worker
  needed to read it). Never in production: the API refuses to boot with it set.

## Files and media on Cloudflare R2

Laravel Cloud's disk is not shared between instances and is wiped on deploy, so **nothing may be stored on the
API's local disk**: with `PUBLIC_DISK=public`, uploaded logos, avatars and covers get `https://api.…/storage/…`
URLs that answer 404. Use R2 for every environment except your own machine.

1. **Buckets** (Cloudflare dashboard → R2 → Create bucket), one pair per environment, e.g.
   `yekkola-staging-private` and `yekkola-staging-public` (and `yekkola-production-…`). Location: automatic.
2. **Public URL for the public bucket** (bucket → Settings → Public access): connect a custom domain such as
   `media.yekkola.com` (recommended; the r2.dev address is rate-limited and for testing only). This is
   `R2_PUBLIC_URL`, e.g. `https://media.yekkola.com`. The private bucket stays private (no public access).
3. **API token** (R2 → Manage R2 API tokens → Create API token): permission *Object Read & Write*, limited to the
   environment's two buckets. Copy the *Access Key ID*, the *Secret Access Key* (shown once) and the S3 endpoint
   `https://<ACCOUNT_ID>.r2.cloudflarestorage.com`.
4. **CORS on the private bucket** (bucket → Settings → CORS policy), with your web and admin origins:

   ```json
   [
     {
       "AllowedOrigins": ["https://www.yekkola.com", "https://admin.yekkola.com"],
       "AllowedMethods": ["GET", "HEAD", "PUT"],
       "AllowedHeaders": ["*"],
       "ExposeHeaders": ["ETag"],
       "MaxAgeSeconds": 3600
     }
   ]
   ```

   `PUT` + `ETag`: the studio uploads video in parts straight to R2. `GET`/`HEAD`: the player loads the video
   segments. No CORS rule is needed on the public bucket (images load with plain `<img>` tags).
5. **API environment variables** (Laravel Cloud → `yekkola-api` → the environment → Settings → Environment
   variables), then **redeploy**:

   ```dotenv
   R2_ENDPOINT=https://<ACCOUNT_ID>.r2.cloudflarestorage.com
   R2_ACCESS_KEY_ID=<access key id>
   R2_SECRET_ACCESS_KEY=<secret access key>
   R2_PRIVATE_BUCKET=yekkola-staging-private
   R2_PUBLIC_BUCKET=yekkola-staging-public
   R2_PUBLIC_URL=https://media.yekkola.com
   PUBLIC_DISK=r2-public
   PRIVATE_DISK=r2-private
   MEDIA_DISK=r2-private
   ```

   Lesson video moves to R2 only with `VIDEO_DRIVER=r2`; keep `VIDEO_DRIVER=fake` until the next section is done.

## Real video and audio (`VIDEO_DRIVER=r2`)

1. **FFmpeg**: add `sh scripts/install-ffmpeg.sh` to the API's build commands (and nothing else that writes to
   `api/bin`), **before** any `php artisan
   config:cache` / `optimize`. It downloads static FFmpeg + FFprobe for both x86_64 and arm64 into `api/bin`
   (the build machine may differ from the instances), and `bin/ffmpeg` picks the right one at run time. The API finds them there; leave `FFMPEG_BINARY` / `FFPROBE_BINARY` unset. Check after the deploy
   with `bin/ffmpeg -version` in Commands.
2. **Watermark font**: nothing to do. Nunito (OFL) ships in `resources/media/Nunito-Bold.ttf` and is the default
   (`MEDIA_WATERMARK_FONT` overrides it). Optional logo: a transparent PNG at `resources/media/watermark.png`.
3. **Video worker** (not needed with `VIDEO_DRIVER=fake`, which processes at once): a second background process (or worker cluster) for the `media` queue:
   `php artisan queue:work <media connection> --queue=media --tries=3 --timeout=12600 --memory=1024 --sleep=5`,
   where the connection is `database-media` when `QUEUE_CONNECTION=database`, `redis-media` when it is `redis`
   (`php artisan tinker --execute="echo config('yekkola.media.queue_connection');"` prints it).
   Idle, it uses little memory; FFmpeg uses CPU only while converting.
4. Set `VIDEO_DRIVER=r2`, redeploy, and upload a 1–2 minute video: it goes straight to R2, turns *processing*,
   then *ready*; a failure is logged as `Media processing failed` in the video worker's logs. Lessons uploaded
   under `fake` are placeholders: upload them again. Back out with `VIDEO_DRIVER=fake`.
6. **Web and admin apps**: add the public host to `NEXT_PUBLIC_IMAGE_HOSTS` (e.g. `media.yekkola.com`, comma
   separated with any others) and **redeploy both** (the value is compiled in).
7. **Re-upload** what was stored on the old local disk: brand images (back office → Settings → Branding), then
   professor avatars and course covers. Files on the API's old disk are gone and are not moved automatically.
8. **Check**: a brand image URL now starts with `R2_PUBLIC_URL` and opens in the browser; uploading an identity
   document in the studio and opening it in the back office works (private bucket, streamed by the API).

## API workers and scheduler

- One plain worker is enough to start (low memory), on the default connection (`QUEUE_CONNECTION`):
  `php artisan queue:work --queue=payments,otp,default,notifications --tries=3 --timeout=90 --sleep=3 --memory=128 --max-jobs=500`.
  Without it, sign-in codes, notifications and payment checks never run. Horizon (`php artisan horizon`, configured
  for production, staging and local) can replace it later for auto-scaling and its dashboard. Transcoding runs on its own connection: with Horizon this is the
  `supervisor-media` supervisor; without Horizon run a second worker,
  `php artisan queue:work redis-media --queue=media --timeout=12600` (`MEDIA_TRANSCODE_TIMEOUT` + 30 min).
- The scheduler must run (`php artisan schedule:run` every minute): payment reconciliation, payouts, the ledger
  check, the professor digest and staff alerts depend on it.
- Push notifications: `PUSH_DRIVER=fcm` with `FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, `FCM_PRIVATE_KEY` (from a Firebase
  service account; write its line breaks as `\n`). Without them, leave `PUSH_DRIVER=log` (staging only).

## Troubleshooting (seen on the first deploys)

| Symptom | Cause | Fix |
| --- | --- | --- |
| `php artisan horizon` runs but jobs (sign-in codes, notifications) never run; `queue:work --once` does run them | `APP_ENV` has no entry in `config/horizon.php` → `environments`, so Horizon starts no workers | Add the environment there (production, staging and local are defined) and redeploy. |
| Logos, avatars or covers return 404 at `https://api.…/storage/…` | Files on the API's local disk (`PUBLIC_DISK=public`): not served, not shared, wiped on deploy | Move to R2 (section "Files and media on Cloudflare R2"), redeploy, re-upload the images. |
| Deploy fails before the build: "pnpm-lock.yaml is out of sync with package.json: … is missing from the lockfile" | The app folder's lockfile doesn't list the app's dependencies (stale, or a symlink to the root lockfile) | Run `pnpm lockfiles`, commit `apps/*/pnpm-lock.yaml`, redeploy. |
| Build: `corepack: not found` | Old build command | Use the build command above. |
| Build never finishes; the log stops after `npm notice` / "added 1 package" | The build command runs `pnpm install` again after Cloud's own install and waits at pnpm's hidden "reinstall from scratch?" prompt | Use the build command above (no install step). If one is ever needed, run it with `CI=true` so pnpm doesn't prompt. |
| Build: page "took more than 60 seconds" | The API wasn't answering while pages were prerendered | Fixed in code: build-time API calls time out after 10 s and the page fills in at its first revalidation. Deploy the API first anyway. |
| Deploy aborts after "Ready", exit code 143 | Server not reachable by Cloud's probes | Fixed in code: `start.mjs` listens on IPv4 and IPv6. Check the start command is `node start.mjs`. |
| Pages that load data return 500, log shows `Failed to parse URL from /api/v1/…` | An API URL variable set but empty (`API_INTERNAL_URL=`) | Remove it or set it to the API's URL; empty values are now ignored. |
| Browser: `blocked by CORS policy` on `api.…/api/v1/me` | API doesn't list this app's origin | On the API: `FRONTEND_WEB_URL` / `FRONTEND_ADMIN_URL` (with `https://`, no trailing slash), `SANCTUM_STATEFUL_DOMAINS` (host names), `SESSION_DOMAIN=.<parent domain>`, `SESSION_SECURE_COOKIE=true`; redeploy. |
| API build: `Refusing to boot production with fake/log integration drivers` | `APP_ENV=production` before real SMS, payments, video and Turnstile are configured | Intended. Run the environment as `APP_ENV=staging` until those providers are set. |

## Checking a build locally

```sh
pnpm --filter @yekkola/admin build
cd apps/admin && PORT=3011 node start.mjs   # then open http://localhost:3011
```

## Known limits

- Next.js keeps its data cache and ISR pages on each replica's disk, and every deploy clears them. Fine for now;
  a shared cache handler (Valkey) is a TODO before scaling to several replicas of the web app.
