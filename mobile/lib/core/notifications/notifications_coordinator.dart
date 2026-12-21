import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/domain/auth_state.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/media/presentation/downloads_controller.dart';
import '../../l10n/generated/app_localizations.dart';
import '../i18n/locale_controller.dart';
import '../providers.dart';
import '../router/app_router.dart';
import '../router/deep_links.dart';
import 'download_notices.dart';
import 'notification_service.dart';
import 'push_service.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) => NotificationService());
final pushServiceProvider = Provider<PushService>((ref) => PushService());

/// Joins notifications to the app (PRD-10 FR-03, FR-04, FR-08): opens the screen a tapped notification or app
/// link points to, shows pushes that arrive while the app is open, sends this phone's push token once signed in
/// (and again when FCM rotates it), and keeps download notices and reminders in step with the downloads.
class NotificationsCoordinator {
  NotificationsCoordinator(this._ref);

  final Ref _ref;
  bool _started = false;
  String? _registeredFor;
  Timer? _reschedule;

  AppLocalizations get _l10n => lookupAppLocalizations(_ref.read(localeControllerProvider));

  Future<void> start() async {
    if (_started) return;
    _started = true;
    final notifications = _ref.read(notificationServiceProvider);
    final push = _ref.read(pushServiceProvider);

    await notifications.init(_ref.read(localeControllerProvider));
    notifications.taps.listen(open);
    final launch = notifications.launchTarget;
    if (launch != null) open(launch);

    await push.start(
      onForeground: (title, body, link) => notifications.show(
        id: notificationIdFor('push:$title:$body:${DateTime.now().millisecondsSinceEpoch}'),
        channel: NotificationChannels.updates,
        title: title,
        body: body,
        target: link == null ? null : 'web:$link',
      ),
      onOpen: (link) {
        if (link != null) open('web:$link');
      },
    );
    push.tokenRefreshes.listen((token) => unawaited(_upload(token)));

    _ref.listen(authControllerProvider, (_, next) => unawaited(_register(next)));
    unawaited(_register(_ref.read(authControllerProvider)));

    final downloadNotices = DownloadNotices(notifications);
    _ref.listen(downloadsControllerProvider, (previous, next) {
      for (final entry in DownloadNotices.justFinished(previous, next)) {
        unawaited(downloadNotices.finished(entry, _l10n));
      }
      // Progress changes the list many times a second: rebuild reminders once it settles.
      _reschedule?.cancel();
      _reschedule = Timer(const Duration(seconds: 5), () => unawaited(downloadNotices.reschedule(next, _l10n)));
    });
    _ref.onDispose(() => _reschedule?.cancel());
  }

  /// A notification target (`app:/route`, `web:/path`) or an App Link (`https://…`).
  void open(String target) {
    final String? location;
    if (target.startsWith('app:')) {
      location = target.substring(4).split('#').first;
    } else {
      final link = target.startsWith('web:') ? target.substring(4) : target;
      location = appLocationFor(link, webHost: _ref.read(appConfigProvider).webHost);
    }
    if (location == null) return;
    // After the first frame: the router may not be listening yet when a tap starts the app.
    scheduleMicrotask(() => _ref.read(routerProvider).push(location!));
  }

  Future<void> _register(AuthState auth) async {
    if (auth is! SignedIn || _registeredFor == auth.user.id) return;
    _registeredFor = auth.user.id;
    final push = _ref.read(pushServiceProvider);
    if (!push.isConfigured) {
      // Local notices still need the permission on Android 13+.
      await _ref.read(notificationServiceProvider).requestPermission();
      return;
    }
    await _upload(await push.token());
  }

  Future<void> _upload(String? token) async {
    if (_ref.read(authControllerProvider) is! SignedIn) return;
    try {
      await _ref.read(authRepositoryProvider).updateCurrentDevice(pushToken: token);
    } catch (_) {
      _registeredFor = null; // offline or refused: try again at the next sign-in state change or launch
    }
  }
}

final notificationsCoordinatorProvider = Provider<NotificationsCoordinator>((ref) => NotificationsCoordinator(ref));
