/**
 * Android App Links (PRD-10 FR-04 deep links): lets the Yekkola app open this site's course, professor and learning
 * links. `ANDROID_APP_FINGERPRINTS` holds the SHA-256 fingerprints of the app's signing certificates (Play app
 * signing + upload key, comma-separated); empty, no app is trusted and links stay in the browser.
 */
export const dynamic = "force-dynamic";

const PACKAGES = ["com.yekkola.app", "com.yekkola.app.staging"];

export function GET() {
  const fingerprints = (process.env.ANDROID_APP_FINGERPRINTS ?? "")
    .split(",")
    .map((f) => f.trim().toUpperCase())
    .filter((f) => /^([0-9A-F]{2}:){31}[0-9A-F]{2}$/.test(f));

  const statements =
    fingerprints.length === 0
      ? []
      : PACKAGES.map((name) => ({
          relation: ["delegate_permission/common.handle_all_urls"],
          target: { namespace: "android_app", package_name: name, sha256_cert_fingerprints: fingerprints },
        }));

  return Response.json(statements, { headers: { "Cache-Control": "public, max-age=3600" } });
}
