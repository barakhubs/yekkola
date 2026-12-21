import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';

/// Whether this install has been through the welcome pages. Shown once per install (the flag lives in the
/// app's storage, which an uninstall clears); people already signed in when it shipped skip it.
class OnboardingController extends Notifier<bool> {
  static const storageKey = 'onboarding_done';

  /// Read in main() before the first frame, so the first screen is the right one.
  static bool resolve(String? stored, {required bool signedIn}) => stored == '1' || signedIn;

  @override
  bool build() => ref.watch(initialOnboardedProvider);

  Future<void> complete() async {
    if (state) return;
    state = true;
    await ref.read(secureStoreProvider).write(storageKey, '1');
  }
}

final initialOnboardedProvider = Provider<bool>((ref) => true);

final onboardingControllerProvider = NotifierProvider<OnboardingController, bool>(OnboardingController.new);
