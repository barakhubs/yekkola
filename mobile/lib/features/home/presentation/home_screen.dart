import 'package:flutter/material.dart';

import '../../../l10n/generated/app_localizations.dart';

/// Bottom navigation between the signed-in tabs: home, search, my courses, downloads, account. Downloads get
/// their own tab because download-then-watch is how most students learn (PRD-07).
class TabsShell extends StatelessWidget {
  const TabsShell({super.key, required this.selectedIndex, required this.onSelect, required this.child});

  final int selectedIndex;
  final void Function(int index) onSelect;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: child,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
        ),
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelect,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: l10n.navHome,
            ),
            NavigationDestination(
              icon: const Icon(Icons.search_rounded),
              selectedIcon: const Icon(Icons.saved_search_rounded),
              label: l10n.navSearch,
            ),
            NavigationDestination(
              icon: const Icon(Icons.play_circle_outline_rounded),
              selectedIcon: const Icon(Icons.play_circle_rounded),
              label: l10n.homeTitle,
            ),
            NavigationDestination(
              icon: const Icon(Icons.download_for_offline_outlined),
              selectedIcon: const Icon(Icons.download_for_offline_rounded),
              label: l10n.navDownloads,
            ),
            NavigationDestination(
              icon: const Icon(Icons.person_outline_rounded),
              selectedIcon: const Icon(Icons.person_rounded),
              label: l10n.navAccount,
            ),
          ],
        ),
      ),
    );
  }
}
