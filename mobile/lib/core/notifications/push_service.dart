import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

/// FCM (PRD-10 FR-04), configured at build time so no Firebase file lives in the repository:
/// `--dart-define=FIREBASE_API_KEY=… FIREBASE_APP_ID=… FIREBASE_MESSAGING_SENDER_ID=… FIREBASE_PROJECT_ID=…`
/// (docs/runbooks/mobile-release.md). Without them push is off: in-app notifications and local notices still work.
class PushService {
  PushService({FirebaseOptions? options}) : _options = options ?? optionsFromEnvironment();

  final FirebaseOptions? _options;
  bool _started = false;

  static FirebaseOptions? optionsFromEnvironment() {
    const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
    const appId = String.fromEnvironment('FIREBASE_APP_ID');
    const senderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    if ([apiKey, appId, senderId, projectId].any((v) => v.isEmpty)) return null;
    return const FirebaseOptions(apiKey: apiKey, appId: appId, messagingSenderId: senderId, projectId: projectId);
  }

  bool get isConfigured => _options != null;

  /// Starts FCM. [onForeground]: a push arrived while the app is open (the system shows nothing then).
  /// [onOpen]: the student tapped a push (app in the background or closed). Both get the push's `link` and
  /// notification `type`.
  Future<bool> start({
    required void Function(String title, String body, String? link, String? type) onForeground,
    required void Function(String? link, String? type) onOpen,
  }) async {
    if (_started || _options == null) return _started;
    try {
      await Firebase.initializeApp(options: _options);
      FirebaseMessaging.onMessage.listen((message) {
        final notification = message.notification;
        if (notification == null) return;
        onForeground(
          notification.title ?? '',
          notification.body ?? '',
          message.data['link'] as String?,
          message.data['type'] as String?,
        );
      });
      FirebaseMessaging.onMessageOpenedApp.listen(
        (message) => onOpen(message.data['link'] as String?, message.data['type'] as String?),
      );
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) onOpen(initial.data['link'] as String?, initial.data['type'] as String?);
      _started = true;
    } catch (_) {
      // Play services missing or Firebase misconfigured: no push on this phone.
    }
    return _started;
  }

  /// Asks permission (iOS; Android 13+), then the current token. Null: no permission or no push.
  ///
  /// FCM registration tokens on purpose: the API's FCM sender (HTTP v1 `token`) sends to them. The newer
  /// installation-ID registration (`register()` / `onRegistered`) is off by default and would need the API to
  /// send by FID instead (TODO.md Phase 3).
  Future<String?> token() async {
    if (!_started) return null;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return null;
      // ignore: deprecated_member_use
      return await FirebaseMessaging.instance.getToken();
    } catch (_) {
      return null;
    }
  }

  Stream<String> get tokenRefreshes =>
      // ignore: deprecated_member_use
      _started ? FirebaseMessaging.instance.onTokenRefresh : const Stream<String>.empty();
}
