import 'dart:convert';

import '../../../core/api/api_exception.dart';
import '../../../core/api/generated/yekkola_api.dart';
import '../../../core/device/device_identity.dart';
import '../../../core/storage/secure_store.dart';
import '../domain/app_version.dart';

/// The launch check against `GET /config` (architecture §9). The last answer is kept, so a phone that is offline
/// at launch still honours a minimum it saw before; with no answer ever, every version opens.
class AppUpdateRepository {
  AppUpdateRepository(this._api, this._store, this._device);

  static const storageKey = 'app.min_version';

  final YekkolaApi _api;
  final SecureStore _store;
  final DeviceIdentity _device;

  /// From the last answer kept on the phone.
  Future<UpdateStatus> cached() async {
    try {
      final raw = await _store.read(storageKey);
      if (raw == null) return UpdateStatus.ok;
      final json = (jsonDecode(raw) as Map).cast<String, Object?>();
      return _status(json['min_version'] as String? ?? '0.0.0', json['store_url'] as String?);
    } catch (_) {
      return UpdateStatus.ok;
    }
  }

  /// Asks the API; on any failure (offline, server error) the kept answer stands.
  Future<UpdateStatus> refresh() async {
    try {
      final response = await ApiException.guard(() => _api.config.configShow());
      final app = response.data.app;
      final (minVersion, storeUrl) = _device.platform == 'ios'
          ? (app.ios.minVersion, app.ios.storeUrl)
          : (app.android.minVersion, app.android.storeUrl);
      await _store.write(storageKey, jsonEncode({'min_version': minVersion, 'store_url': storeUrl}));
      return _status(minVersion, storeUrl);
    } on ApiException {
      return cached();
    }
  }

  UpdateStatus _status(String minVersion, String? storeUrl) => compareVersions(_device.appVersion, minVersion) < 0
      ? UpdateStatus(required: true, storeUrl: storeUrl)
      : UpdateStatus.ok;
}
