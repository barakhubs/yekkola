import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/app_update_repository.dart';
import '../domain/app_version.dart';

final appUpdateRepositoryProvider = Provider<AppUpdateRepository>(
  (ref) => AppUpdateRepository(
    ref.watch(yekkolaApiProvider),
    ref.watch(secureStoreProvider),
    ref.watch(deviceIdentityProvider),
  ),
);

/// Whether this app version may still be used. Checked at launch (kept answer first, then the API) and again
/// whenever the app comes back to the foreground ([check]).
class AppUpdateController extends Notifier<UpdateStatus> {
  @override
  UpdateStatus build() {
    unawaited(Future.microtask(check));
    return UpdateStatus.ok;
  }

  Future<void> check() async {
    final repository = ref.read(appUpdateRepositoryProvider);
    final kept = await repository.cached();
    if (ref.mounted) state = kept;
    final fresh = await repository.refresh();
    if (ref.mounted) state = fresh;
  }
}

final appUpdateControllerProvider = NotifierProvider<AppUpdateController, UpdateStatus>(AppUpdateController.new);
