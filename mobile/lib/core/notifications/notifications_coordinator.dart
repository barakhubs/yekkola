import 'dart:async';

import 'package:flutter/widgets.dart';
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
      onForeground: (title, body, link, type) => notifications.show(
        id: notificationIdFor('push:$title:$body:${DateTime.now().millisecondsSinceEpoch}'),
        channel: NotificationChannels.updates,
        title: title,
        body: body,
        target: link == null ? null : _pushTarget(link, type),
      ),
      onOpen: (link, type) {
        if (link != null) open(_pushTarget(link, type));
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

  /// A push's link with its notification type (`web:<type>:/path`): the type picks the screen for lesson links.
  static String _pushTarget(String link, String? type) => 'web:${type ?? ''}:$link';

  /// The tab roots: opened by switching tab, never stacked.
  static const _tabs = {Routes.explore, Routes.searchTab, Routes.home, Routes.downloads, Routes.account};

  /// A notification target (`app:/route`, `web:<type>:/path`). Guests reach public pages; anything else goes
  /// through sign-in and comes back (the router's redirect).
  void open(String target) {
    final signedIn = _ref.read(authControllerProvider) is SignedIn;
    final String? location;
    if (target.startsWith('app:')) {
      location = target.substring(4).split('#').first;
    } else if (target.startsWith('web:')) {
      final rest = target.substring(4);
      final colon = rest.indexOf(':');
      final type = colon <= 0 ? null : rest.substring(0, colon);
      location = appLocationFor(rest.substring(colon + 1), webHost: _ref.read(appConfigProvider).webHost, type: type);
    } else {
      location = null;
    }
    if (location == null) return;
    // After the first frame: the router may not be showing anything yet when a tap starts the app.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final router = _ref.read(routerProvider);
      // Tab roots and sign-in detours replace the stack; anything else stacks on what was open.
      final stack = !_tabs.contains(location) && (signedIn || isPublicLocation(location!));
      stack ? router.push(location!) : router.go(location!);
    });
  }

  Future<void> _register(AuthState auth) async {
    if (auth is! SignedIn) {
      // Signing in again (even as the same account) registers the device anew and clears its push token.
      _registeredFor = null;
      return;
    }
    if (_registeredFor == auth.user.id) return;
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
