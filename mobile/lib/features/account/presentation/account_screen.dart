import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/i18n/formatters.dart';
import '../../../core/i18n/locale_controller.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/auth_controller.dart';

/// The account tab: who is signed in, devices, language and sign-out. Downloads have their own tab.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final auth = ref.watch(authControllerProvider);
    final user = auth is SignedIn ? auth.user : null;
    final language = ref.watch(localeControllerProvider).languageCode;
    final name = user?.name?.trim() ?? '';

    Future<void> chooseLanguage() async {
      final code = await showModalBottomSheet<String>(
        context: context,
        builder: (context) => SafeArea(
          child: RadioGroup<String>(
            groupValue: language,
            onChanged: (value) => Navigator.pop(context, value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(l10n.languageLabel, style: theme.textTheme.titleLarge),
                ),
                RadioListTile(value: 'fr', title: Text(l10n.languageFrench)),
                RadioListTile(value: 'en', title: Text(l10n.languageEnglish)),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      );
      if (code != null && code != language) await ref.read(authControllerProvider.notifier).changeLanguage(code);
    }

    Future<void> signOut() async {
      final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.accountSignOutTitle),
          content: Text(l10n.accountSignOutBody),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.commonCancel)),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.accountSignOut)),
          ],
        ),
      );
      if (yes == true) await ref.read(authControllerProvider.notifier).signOut();
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.navAccount)),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: CircleAvatar(
                    radius: 32,
                    backgroundColor: theme.colorScheme.primary,
                    foregroundColor: theme.colorScheme.onPrimary,
                    child: Text(
                      _initials(name),
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: theme.colorScheme.onPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      if (user != null)
                        Text(
                          Formatters.phone(user.phone),
                          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _Group(
            title: l10n.accountLearning,
            children: [
              ListTile(
                leading: const Icon(Icons.workspace_premium_outlined),
                title: Text(l10n.certificatesTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.certificates),
              ),
              ListTile(
                leading: const Icon(Icons.devices_outlined),
                title: Text(l10n.accountDevices),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.devices),
              ),
            ],
          ),
          _Group(
            title: l10n.accountPreferences,
            children: [
              ListTile(
                leading: const Icon(Icons.translate),
                title: Text(l10n.languageLabel),
                subtitle: Text(language == 'en' ? l10n.languageEnglish : l10n.languageFrench),
                trailing: const Icon(Icons.chevron_right),
                onTap: chooseLanguage,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
                side: BorderSide(color: theme.colorScheme.error),
              ),
              icon: const Icon(Icons.logout),
              label: Text(l10n.accountSignOut),
              onPressed: signOut,
            ),
          ),
        ],
      ),
    );
  }
}

String _initials(String name) {
  final parts = name.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final first = parts.first.characters.first;
  final last = parts.length > 1 ? parts.last.characters.first : '';
  return (first + last).toUpperCase();
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Semantics(
              header: true,
              label: title,
              excludeSemantics: true,
              child: Text(
                title.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          ),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[if (i > 0) const Divider(indent: 56), children[i]],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
