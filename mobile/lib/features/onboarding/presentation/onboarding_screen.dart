import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/brand_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/widgets/auth_scaffold.dart';
import 'onboarding_controller.dart';

/// Welcome pages on a new install: who teaches, learning offline, paying with mobile money. Skippable;
/// then on to where the app was opened for ([from], e.g. a shared course link), else the catalogue.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.from});

  final String? from;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _count = 3;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish({bool signIn = false}) async {
    await ref.read(onboardingControllerProvider.notifier).complete();
    if (!mounted) return;
    final target = safeReturn(widget.from) ?? Routes.explore;
    context.go(signIn ? signInFrom(target) : target);
  }

  void _next() => _pages.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final last = _page == _count - 1;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        actions: [
          const LanguageMenu(),
          if (!last) TextButton(onPressed: _finish, child: Text(l10n.onboardingSkip)),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (page) => setState(() => _page = page),
                children: [
                  _Page(
                    art: Image.asset(
                      theme.brightness == Brightness.dark ? 'assets/dark-logo.png' : 'assets/logo.png',
                      width: 240,
                      semanticLabel: 'Yekkola',
                    ),
                    title: l10n.appTagline,
                    body: l10n.onboardingTeachersBody,
                  ),
                  _Page(
                    art: const _Badge(icon: Icons.download_for_offline_rounded),
                    title: l10n.onboardingOfflineTitle,
                    body: l10n.onboardingOfflineBody,
                  ),
                  _Page(
                    art: const _Badge(icon: Icons.phone_android_rounded),
                    title: l10n.onboardingPayTitle,
                    body: l10n.onboardingPayBody,
                  ),
                ],
              ),
            ),
            Semantics(
              label: l10n.onboardingPage(_page + 1, _count),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _count; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: i == _page ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: i == _page ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              child: Column(
                children: [
                  FilledButton(
                    onPressed: last ? _finish : _next,
                    child: Text(last ? l10n.onboardingStart : l10n.onboardingNext),
                  ),
                  // Keeps the button in place from page to page.
                  SizedBox(
                    height: 48,
                    child: last
                        ? TextButton(onPressed: () => _finish(signIn: true), child: Text(l10n.onboardingHaveAccount))
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.art, required this.title, required this.body});

  final Widget art;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              art,
              const SizedBox(height: 40),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              Text(
                body,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The brand's round badge: an indigo disc with an amber ring.
class _Badge extends StatelessWidget {
  const _Badge({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 160,
      height: 160,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: dark ? Indigo.c900 : Indigo.c50,
        border: Border.all(color: Amber.c300, width: 6),
      ),
      child: Icon(icon, size: 80, color: dark ? Indigo.c300 : Indigo.c800),
    );
  }
}
