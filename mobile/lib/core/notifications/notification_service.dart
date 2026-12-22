import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../l10n/generated/app_localizations.dart';

/// Where a tapped notification leads: an app route (`app:/downloads`) or a web path from the API
/// (`web:/courses/algebre`, mapped by `appLocationFor`).
typedef NotificationTarget = String;

/// Notification channels (Android settings show them by name; the student can mute one).
abstract final class NotificationChannels {
  /// Pushes from the API (payments, answers, new course versions…); FCM's default channel (AndroidManifest).
  static const updates = 'updates';

  /// Download finished, download about to expire (PRD-10 FR-08).
  static const downloads = 'downloads';
}

/// Local notifications on the phone (flutter_local_notifications): shows pushes received while the app is open,
/// download notices, and reminders scheduled for later. Taps come out of [taps] (and [launchTarget] when a tap
/// started the app).
class NotificationService {
  NotificationService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final _taps = StreamController<NotificationTarget>.broadcast();
  bool _ready = false;

  Stream<NotificationTarget> get taps => _taps.stream;

  /// The tap that opened the app, if any. Call [init] first.
  NotificationTarget? launchTarget;

  Future<void> init(Locale locale) async {
    if (_ready) return;
    _ready = true;
    tz_data.initializeTimeZones();
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) _taps.add(payload);
        },
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final payload = launch?.notificationResponse?.payload;
      if ((launch?.didNotificationLaunchApp ?? false) && payload != null && payload.isNotEmpty) {
        launchTarget = payload;
      }
      await _createChannels(locale);
    } catch (_) {
      // No notifications on this phone (or a platform without them): the app works without.
    }
  }

  Future<void> _createChannels(Locale locale) async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    final l10n = lookupAppLocalizations(locale);
    await android.createNotificationChannel(
      AndroidNotificationChannel(
        NotificationChannels.updates,
        l10n.notificationChannelUpdates,
        importance: Importance.high,
      ),
    );
    await android.createNotificationChannel(
      AndroidNotificationChannel(NotificationChannels.downloads, l10n.notificationChannelDownloads),
    );
  }

  /// Android 13+ and iOS ask the student once; true when notifications may show.
  Future<bool> requestPermission() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.requestNotificationsPermission() ?? false;
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> show({
    required int id,
    required String channel,
    required String title,
    required String body,
    NotificationTarget? target,
  }) async {
    try {
      await _plugin.show(id: id, title: title, body: body, notificationDetails: _details(channel), payload: target);
    } catch (_) {}
  }

  /// Shown at [when] even if the app is closed (inexact: Android may deliver it a little later).
  Future<void> schedule({
    required int id,
    required DateTime when,
    required String channel,
    required String title,
    required String body,
    NotificationTarget? target,
  }) async {
    try {
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime.from(when.toUtc(), tz.UTC),
        notificationDetails: _details(channel),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
        payload: target,
      );
    } catch (_) {}
  }

  /// Ids of the reminders waiting to be shown whose target starts with [prefix].
  Future<Set<int>> pendingIds({required String prefix}) async {
    try {
      final pending = await _plugin.pendingNotificationRequests();
      return {
        for (final p in pending)
          if (p.payload?.startsWith(prefix) ?? false) p.id,
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> cancel(int id) async {
    try {
      await _plugin.cancel(id: id);
    } catch (_) {}
  }

  NotificationDetails _details(String channel) {
    final high = channel == NotificationChannels.updates;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel,
        channel,
        importance: high ? Importance.high : Importance.defaultImportance,
        priority: high ? Priority.high : Priority.defaultPriority,
      ),
      iOS: const DarwinNotificationDetails(),
    );
  }
}

/// A stable notification id for [key] (FNV-1a, positive 31 bits): the same lesson always gets the same reminder.
int notificationIdFor(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}
