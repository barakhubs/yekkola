import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/app_update_repository.dart';
import '../domain/app_version.dart';

final appUpdateRepositoryProvider = Provider<AppUpdateRepository>(
  (ref) => AppUpdateRepository(ref.watch(yekkolaApiProvider), ref.watch(deviceIdentityProvider)),
);

/// Whether this app version may still be used. Checked at launch and whenever the app comes back to the
/// foreground ([check]); only an online answer from the API turns the update screen on.
class AppUpdateController extends Notifier<UpdateStatus> {
  @override
  UpdateStatus build() {
    unawaited(Future.microtask(check));
    return UpdateStatus.ok;
  }

  Future<void> check() async {
    final status = await ref.read(appUpdateRepositoryProvider).check();
    if (ref.mounted) state = status;
  }
}

final appUpdateControllerProvider = NotifierProvider<AppUpdateController, UpdateStatus>(AppUpdateController.new);
