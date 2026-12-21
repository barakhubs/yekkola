/**
 * Android App Links (PRD-10 FR-04 deep links): lets the Yekkola app open this site's course, professor and learning
 * links. `ANDROID_APP_FINGERPRINTS` holds the SHA-256 fingerprints of the app's signing certificates (Play app
 * signing + upload key, comma-separated); empty, no app is trusted and links stay in the browser.
 * `ANDROID_APP_PACKAGES` lists the apps that may open them (default: the production app only, so a staging build
 * on the same phone doesn't make Android ask which app to use).
 */
export const dynamic = "force-dynamic";

export function GET() {
  const packages = (process.env.ANDROID_APP_PACKAGES || "com.yekkola.app")
    .split(",")
    .map((p) => p.trim())
    .filter((p) => /^[a-z][a-z0-9_]*(\.[a-z0-9_]+)+$/.test(p));
  const fingerprints = (process.env.ANDROID_APP_FINGERPRINTS ?? "")
    .split(",")
    .map((f) => f.trim().toUpperCase())
    .filter((f) => /^([0-9A-F]{2}:){31}[0-9A-F]{2}$/.test(f));

  const statements =
    fingerprints.length === 0
      ? []
      : packages.map((name) => ({
          relation: ["delegate_permission/common.handle_all_urls"],
          target: { namespace: "android_app", package_name: name, sha256_cert_fingerprints: fingerprints },
        }));

  return Response.json(statements, { headers: { "Cache-Control": "public, max-age=3600" } });
}
