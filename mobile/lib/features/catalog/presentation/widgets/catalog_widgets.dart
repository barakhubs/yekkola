import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/api/api_exception.dart';
import '../../../../core/cache/response_cache.dart';
import '../../../../core/i18n/formatters.dart';
import '../../../../core/theme/brand_colors.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../auth/presentation/api_error_text.dart';

/// A cover or avatar from the public bucket, cached on disk (it shows offline) and decoded at display size
/// so low-end phones don't hold full-size bitmaps.
class NetImage extends StatelessWidget {
  const NetImage(this.url, {super.key, required this.width, required this.height, this.radius = 8, this.icon});

  final String? url;
  final double width;
  final double height;
  final double radius;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Icon(icon ?? Icons.school_outlined, color: scheme.onSurfaceVariant),
    );
    final ratio = MediaQuery.devicePixelRatioOf(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: url == null
            ? placeholder
            : CachedNetworkImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                memCacheWidth: width.isFinite ? (width * ratio).round() : null,
                placeholder: (_, _) => placeholder,
                errorWidget: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}

/// "Gratuit" on the amber accent (never white on amber), or the price in its own currency.
class PriceTag extends StatelessWidget {
  const PriceTag({super.key, required this.isFree, this.amountMinor, this.currency, this.large = false, this.color});

  final bool isFree;

  /// Price text colour (white on the course page's dark header).
  final Color? color;
  final int? amountMinor;
  final String? currency;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final style = (large ? theme.textTheme.headlineSmall : theme.textTheme.titleMedium)?.copyWith(
      fontWeight: FontWeight.w800,
    );

    // The API says what is free; a paid course without a price shows none rather than "Gratuit".
    if (!isFree && (amountMinor == null || currency == null)) return const SizedBox.shrink();
    if (isFree) {
      final brand = theme.extension<BrandColors>()!;
      return DecoratedBox(
        decoration: BoxDecoration(color: brand.accent, borderRadius: BorderRadius.circular(6)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          child: Text(
            l10n.priceFree,
            style: (large ? style : theme.textTheme.labelMedium)?.copyWith(
              color: brand.onAccent,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
    }
    final locale = Localizations.localeOf(context).languageCode;
    return Text(
      Formatters.money(amountMinor!, currency!, locale),
      style: style?.copyWith(color: color, fontFeatures: const [FontFeature.tabularFigures()]),
    );
  }
}

/// Score, five stars and the number of reviews ("4,6 ***** (128)"), or "Nouveau" before the first review.
class Rating extends StatelessWidget {
  const Rating({super.key, required this.rating, required this.count, this.size = 14, this.onDark = false});

  final num? rating;
  final int count;
  final double size;

  /// On the course page's dark header.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final brand = theme.extension<BrandColors>()!;
    // No rating yet: "Nouveau" rather than a misleading score (PRD-04 BR-02).
    if (rating == null || count == 0) return Pill(label: l10n.ratingNew, tone: PillTone.accent);

    final locale = Localizations.localeOf(context).languageCode;
    final score = Formatters.decimal(rating!, locale);
    final muted = onDark ? Slate.c300 : theme.colorScheme.onSurfaceVariant;
    final style = theme.textTheme.labelMedium?.copyWith(fontSize: size, height: 1.2);
    final star = onDark || theme.brightness == Brightness.dark ? Amber.c300 : Amber.c500;

    return Semantics(
      label: l10n.courseRating(score, count),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            score,
            style: style?.copyWith(fontWeight: FontWeight.w800, color: onDark ? Amber.c300 : brand.accentText),
          ),
          const SizedBox(width: 4),
          for (var i = 1; i <= 5; i++)
            Icon(
              rating! >= i
                  ? Icons.star_rounded
                  : rating! >= i - 0.5
                  ? Icons.star_half_rounded
                  : Icons.star_outline_rounded,
              size: size + 2,
              color: star,
            ),
          const SizedBox(width: 4),
          Text(
            '($count)',
            style: style?.copyWith(color: muted, fontWeight: FontWeight.w400),
          ),
        ],
      ),
    );
  }
}

enum PillTone { accent, primary, neutral }

/// A small rounded label: "Nouveau", "Aperçu", a level. Indigo text on amber, never white on amber.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, this.tone = PillTone.neutral, this.icon});

  final String label;
  final PillTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = theme.extension<BrandColors>()!;
    final scheme = theme.colorScheme;
    final (background, foreground) = switch (tone) {
      PillTone.accent => (brand.accent, brand.onAccent),
      PillTone.primary => (scheme.primaryContainer, scheme.onPrimaryContainer),
      PillTone.neutral => (scheme.surfaceContainer, scheme.onSurfaceVariant),
    };

    return DecoratedBox(
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(6)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 14, color: foreground), const SizedBox(width: 4)],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(color: foreground, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A list heading with an optional "Tout voir".
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.subtitle, this.onSeeAll, this.padding});

  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: padding ?? const EdgeInsets.fromLTRB(16, 24, 8, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          if (onSeeAll != null)
            TextButton(onPressed: onSeeAll, child: Text(AppLocalizations.of(context).catalogSeeAll)),
        ],
      ),
    );
  }
}

/// A centred icon, message and optional action for empty lists.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.body, this.action});

  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(color: theme.colorScheme.primaryContainer, shape: BoxShape.circle),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Icon(icon, size: 36, color: theme.colorScheme.onPrimaryContainer),
            ),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
          if (body != null) ...[
            const SizedBox(height: 6),
            Text(
              body!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    );
  }
}

/// Shown above a page read from the phone's copy because the network failed.
class OfflineNotice extends StatelessWidget {
  const OfflineNotice({super.key, required this.cached});

  final Cached<Object?> cached;

  @override
  Widget build(BuildContext context) {
    final error = cached.refreshError;
    if (error == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);

    return Semantics(
      liveRegion: true,
      child: Material(
        color: theme.colorScheme.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(cached.isOffline ? Icons.cloud_off : Icons.error_outline, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  cached.isOffline
                      ? l10n.offlineCopy(Formatters.dateTime(cached.fetchedAt, locale))
                      : l10n.refreshFailedCopy(Formatters.dateTime(cached.fetchedAt, locale)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Loading / nothing-saved-and-offline / content, for a page backed by [ResponseCache].
class CachedView<T> extends StatelessWidget {
  const CachedView({super.key, required this.value, required this.builder, required this.onRetry});

  final AsyncValue<Cached<T>> value;
  final Widget Function(BuildContext context, Cached<T> cached) builder;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (value) {
      AsyncData(:final value) => builder(context, value),
      AsyncError(:final error) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                error is ApiException && error.isNetwork ? Icons.cloud_off : Icons.error_outline,
                size: 40,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                error is ApiException && error.isNetwork
                    ? l10n.offlineNothing
                    : (error is ApiException ? apiErrorText(l10n, error) : l10n.errorGeneric),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
            ],
          ),
        ),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

/// A course in a list: cover, title, professor, rating, price. [compact] is the card for horizontal shelves;
/// otherwise a full-width row.
class CourseTile extends StatelessWidget {
  const CourseTile({
    super.key,
    required this.title,
    required this.professor,
    required this.coverUrl,
    required this.isFree,
    required this.price,
    required this.rating,
    required this.ratingCount,
    required this.onTap,
    this.compact = false,
    this.width = 240,
    this.badges = const [],
  });

  final String title;
  final String professor;
  final String? coverUrl;
  final bool isFree;
  final ({int amountMinor, String currency})? price;
  final num? rating;
  final int ratingCount;
  final VoidCallback onTap;
  final bool compact;

  /// Card width on shelves.
  final double width;

  /// Extra labels under the price (level, duration).
  final List<String> badges;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = <Widget>[
      Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleMedium?.copyWith(height: 1.3, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 2),
      Text(
        professor,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
      const SizedBox(height: 4),
      Rating(rating: rating, count: ratingCount),
      const SizedBox(height: 6),
      PriceTag(isFree: isFree, amountMinor: price?.amountMinor, currency: price?.currency),
      if (badges.isNotEmpty) ...[
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 4, children: [for (final b in badges) Pill(label: b)]),
      ],
    ];

    if (compact) {
      return SizedBox(
        width: width,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NetImage(coverUrl, width: width, height: width * 9 / 16, radius: 12),
              const SizedBox(height: 10),
              ...details,
            ],
          ),
        ),
      );
    }
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NetImage(coverUrl, width: 128, height: 72, radius: 10),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: details),
            ),
          ],
        ),
      ),
    );
  }
}
