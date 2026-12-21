import 'package:flutter_test/flutter_test.dart';
import 'package:yekkola/core/api/generated/yekkola_api.dart';
import 'package:yekkola/core/device/device_identity.dart';
import 'package:yekkola/core/storage/secure_store.dart';
import 'package:yekkola/features/app_update/data/app_update_repository.dart';
import 'package:yekkola/features/app_update/domain/app_version.dart';
import 'package:dio/dio.dart';

void main() {
  test('compares versions part by part, ignoring build suffixes', () {
    expect(compareVersions('1.2.0', '1.10.0'), lessThan(0));
    expect(compareVersions('2.0.0', '1.99.99'), greaterThan(0));
    expect(compareVersions('1.4.0+12', '1.4.0'), 0);
    expect(compareVersions('1.4.0-staging', '1.4.1'), lessThan(0));
    expect(compareVersions('1.4', '1.4.0'), 0);
    expect(compareVersions('0.1.0', '0.0.0'), greaterThan(0));
  });

  test('offline at launch, the last minimum seen still applies; never seen, the app opens', () async {
    final store = MemorySecureStore();
    const device = DeviceIdentity(installId: 'i', platform: 'android', name: null, appVersion: '1.2.0');
    // No API reachable: every call fails as a network error.
    final api = YekkolaApi(
      Dio(BaseOptions(baseUrl: 'http://127.0.0.1:9', connectTimeout: const Duration(milliseconds: 200))),
    );
    final repository = AppUpdateRepository(api, store, device);

    expect((await repository.refresh()).required, isFalse);

    store.values[AppUpdateRepository.storageKey] = '{"min_version":"1.3.0","store_url":"https://store.example/y"}';
    final status = await repository.refresh();
    expect(status.required, isTrue);
    expect(status.storeUrl, 'https://store.example/y');
  });
}
