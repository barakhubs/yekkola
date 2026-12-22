import '../../../core/api/generated/yekkola_api.dart';
import '../../../core/device/device_identity.dart';
import '../domain/app_version.dart';

/// The launch check against `GET /config` (architecture §9). Only an answer from the API can require an update:
/// offline, or on any failure, the app opens — a student far from a network keeps watching their downloads
/// (download-then-watch comes first) and gets the update screen the next time they are online.
class AppUpdateRepository {
  AppUpdateRepository(this._api, this._device);

  final YekkolaApi _api;
  final DeviceIdentity _device;

  Future<UpdateStatus> check() async {
    try {
      final app = (await _api.config.configShow()).data.app;
      final (minVersion, storeUrl) = _device.platform == 'ios'
          ? (app.ios.minVersion, app.ios.storeUrl)
          : (app.android.minVersion, app.android.storeUrl);
      return compareVersions(_device.appVersion, minVersion) < 0
          ? UpdateStatus(required: true, storeUrl: storeUrl)
          : UpdateStatus.ok;
    } catch (_) {
      return UpdateStatus.ok;
    }
  }
}
