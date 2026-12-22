import '../../features/media/presentation/downloads_controller.dart';
import '../../l10n/generated/app_localizations.dart';
import 'notification_service.dart';

/// Local notices about downloads (PRD-10 FR-08): "download finished", and a reminder before a download stops
/// playing offline. Reminders are rebuilt from the list of downloads each time it changes, so a renewal moves
/// them, a deletion removes them, and nothing is left behind.
class DownloadNotices {
  DownloadNotices(this._notifications, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  static const _expiryPrefix = 'app:/downloads#expiry';

  /// How long before expiry the reminder shows. Online, the entitlement sync renews downloads well before.
  static const reminderLead = Duration(days: 2);

  final NotificationService _notifications;
  final DateTime Function() _clock;

  /// Lessons that just finished downloading (compared with the previous list).
  static Iterable<DownloadEntry> justFinished(Map<String, DownloadEntry>? previous, Map<String, DownloadEntry> next) =>
      next.entries
          .where((e) => e.value.phase == DownloadPhase.done && previous?[e.key]?.phase == DownloadPhase.downloading)
          .map((e) => e.value);

  Future<void> finished(DownloadEntry entry, AppLocalizations l10n) => _notifications.show(
    id: notificationIdFor('done:${entry.download?.lessonUid ?? entry.lessonTitle}'),
    channel: NotificationChannels.downloads,
    title: l10n.notificationDownloadDoneTitle,
    body: l10n.notificationDownloadDoneBody(entry.lessonTitle ?? ''),
    target: 'app:/downloads',
  );

  /// When the reminder for a download should show, or null when none is needed.
  DateTime? reminderTime(DownloadEntry entry) {
    final download = entry.download;
    if (download == null || !download.isComplete) return null;
    final at = download.expiresAt.subtract(reminderLead);
    return at.isAfter(_clock()) ? at : null;
  }

  Future<void> reschedule(Map<String, DownloadEntry> downloads, AppLocalizations l10n) async {
    final wanted = <int>{};
    for (final entry in downloads.values) {
      final at = reminderTime(entry);
      if (at == null) continue;
      final id = notificationIdFor('expiry:${entry.download!.lessonUid}');
      wanted.add(id);
      await _notifications.schedule(
        id: id,
        when: at,
        channel: NotificationChannels.downloads,
        title: l10n.notificationDownloadExpiringTitle,
        body: l10n.notificationDownloadExpiringBody(entry.lessonTitle ?? ''),
        target: _expiryPrefix,
      );
    }
    for (final id in await _notifications.pendingIds(prefix: _expiryPrefix)) {
      if (!wanted.contains(id)) await _notifications.cancel(id);
    }
  }
}
