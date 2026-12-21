import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../domain/app_version.dart';
import 'app_update_controller.dart';

/// Shown instead of the whole app when this version is older than the minimum (architecture §9). Downloads stay
/// on the phone; they play again once the app is updated.
class UpdateRequiredScreen extends ConsumerWidget {
  const UpdateRequiredScreen({super.key, required this.status});

  final UpdateStatus status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Icon(Icons.system_update_rounded, size: 36, color: theme.colorScheme.onPrimaryContainer),
                ),
                const SizedBox(height: 24),
                Text(l10n.updateRequiredTitle, style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                Text(l10n.updateRequiredBody, style: theme.textTheme.bodyLarge, textAlign: TextAlign.center),
                const SizedBox(height: 32),
                FilledButton.icon(
                  onPressed: () => _openStore(context),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(l10n.updateRequiredButton),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => ref.read(appUpdateControllerProvider.notifier).check(),
                  child: Text(l10n.commonRetry),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openStore(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    var url = status.storeUrl;
    if (url == null && Platform.isAndroid) {
      final info = await PackageInfo.fromPlatform();
      url = 'https://play.google.com/store/apps/details?id=${info.packageName}';
    }
    final opened = url != null && await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!opened) messenger.showSnackBar(SnackBar(content: Text(l10n.updateRequiredNoStore)));
  }
}
