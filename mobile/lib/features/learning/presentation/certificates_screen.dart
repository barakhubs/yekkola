import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pdfx/pdfx.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/generated/yekkola_api.dart';
import '../../../core/cache/response_cache.dart';
import '../../../core/i18n/formatters.dart';
import '../../../core/providers.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/domain/auth_state.dart';
import '../../auth/presentation/api_error_text.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../catalog/presentation/catalog_providers.dart';
import '../../catalog/presentation/widgets/catalog_widgets.dart';
import '../data/certificate_repository.dart';
import 'document_screen.dart';
import 'learning_providers.dart';

final certificateRepositoryProvider = Provider<CertificateRepository>(
  (ref) => CertificateRepository(api: ref.watch(dioProvider), root: ref.watch(documentRepositoryProvider).root),
);

/// My certificates (PRD-06 FR-10, FR-11), newest first, revoked ones marked; kept on the phone.
final certificatesProvider = StreamProvider.autoDispose<Cached<List<CertificateResource>>>((ref) {
  final auth = ref.watch(authControllerProvider);
  if (auth is! SignedIn) return const Stream.empty();
  final api = ref.watch(yekkolaApiProvider);
  final refreshed = ref.watch(learningRefreshProvider);
  return ref
      .watch(responseCacheProvider)
      .watch(
        'user:${auth.user.id}:certificates',
        force: refreshed != null && DateTime.now().difference(refreshed) < const Duration(seconds: 30),
        fetch: () async => (await ApiException.guard(() => api.certificate.meCertificatesIndex(perPage: 100))).toJson(),
        parse: (json) => MeCertificatesIndexResponse200.fromJson(json).data,
      )
      .map((cached) {
        // A fresh list from the API: drop saved PDFs of certificates no longer valid.
        if (cached.refreshError == null) {
          final valid = {
            for (final c in cached.data)
              if (c.revokedAt == null) c.id,
          };
          unawaited(ref.read(certificateRepositoryProvider).keepOnly(auth.user.id, valid).catchError((Object _) {}));
        }
        return cached;
      });
}, retry: (_, _) => null);

/// The valid certificate for [courseId], if I have one (the course view's "Voir mon certificat").
final courseCertificateProvider = Provider.autoDispose.family<CertificateResource?, String>((ref, courseId) {
  final all = ref.watch(certificatesProvider).value?.data ?? const <CertificateResource>[];
  return all.where((c) => c.course.id == courseId && c.revokedAt == null).firstOrNull;
});

class CertificatesScreen extends ConsumerWidget {
  const CertificatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(certificatesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.certificatesTitle)),
      body: CachedView(
        value: value,
        onRetry: () => ref.invalidate(certificatesProvider),
        builder: (context, cached) => RefreshIndicator(
          onRefresh: () {
            ref.read(learningRefreshProvider.notifier).pull();
            return ref.read(certificatesProvider.future).then((_) {}, onError: (_) {});
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              OfflineNotice(cached: cached),
              if (cached.data.isEmpty)
                EmptyState(icon: Icons.workspace_premium_outlined, title: l10n.certificatesEmpty)
              else
                for (final certificate in cached.data) _CertificateTile(certificate: certificate),
            ],
          ),
        ),
      ),
    );
  }
}

class _CertificateTile extends StatelessWidget {
  const _CertificateTile({required this.certificate});

  final CertificateResource certificate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final issued = DateTime.tryParse(certificate.issuedAt);
    final revoked = certificate.revokedAt != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Card(
        child: InkWell(
          onTap: () => context.push(Routes.certificate(certificate.id), extra: certificate),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: revoked ? theme.colorScheme.surfaceContainer : theme.colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Icon(
                      Icons.workspace_premium_rounded,
                      size: 28,
                      color: revoked ? theme.colorScheme.onSurfaceVariant : theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        certificate.course.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        certificate.professorName,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 6),
                      if (revoked)
                        Pill(label: l10n.certificateRevoked, icon: Icons.block)
                      else if (issued != null)
                        Text(
                          l10n.certificateIssued(Formatters.date(issued, locale)),
                          style: theme.textTheme.labelSmall,
                        ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One certificate: the PDF (kept on the phone, so it opens offline), its serial and the public verification
/// link to copy. A revoked certificate shows why there is no PDF and its saved copy is deleted.
class CertificateScreen extends ConsumerStatefulWidget {
  const CertificateScreen({super.key, required this.certificateId, this.initial});

  final String certificateId;
  final CertificateResource? initial;

  @override
  ConsumerState<CertificateScreen> createState() => _CertificateScreenState();
}

class _CertificateScreenState extends ConsumerState<CertificateScreen> {
  PdfControllerPinch? _pdf;
  ApiException? _error;
  bool _loading = false;

  CertificateResource? get _certificate =>
      (ref.read(certificatesProvider).value?.data ?? const <CertificateResource>[])
          .where((c) => c.id == widget.certificateId)
          .firstOrNull ??
      widget.initial;

  String? get _userId => switch (ref.read(authControllerProvider)) {
    SignedIn(:final user) => user.id,
    SignedOut() => null,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_open()));
  }

  @override
  void dispose() {
    _pdf?.dispose();
    super.dispose();
  }

  Future<void> _open({bool refresh = false}) async {
    final userId = _userId;
    final certificate = _certificate;
    if (userId == null || certificate == null) return;
    final repo = ref.read(certificateRepositoryProvider);
    if (certificate.revokedAt != null) {
      await repo.forget(userId, certificate.id);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final file =
          (refresh ? null : await repo.saved(userId, certificate.id)) ?? await repo.fetch(userId, certificate.id);
      if (!mounted) return;
      _show(file);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } catch (_) {
      // Storage trouble (full phone…): say so rather than spin.
      if (mounted) setState(() => _error = const ApiException(code: 'certificate.unreadable', status: 0));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _show(File file) {
    final old = _pdf;
    setState(() => _pdf = PdfControllerPinch(document: PdfDocument.openFile(file.path)));
    old?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    // Opened before the list was loaded: open the PDF once it arrives.
    ref.listen(certificatesProvider, (_, _) {
      if (_pdf == null && _error == null && !_loading) unawaited(_open());
    });
    final certificate = _certificate;
    final pdf = _pdf;

    if (certificate == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(l10n.offlineNothing)),
      );
    }
    final issued = DateTime.tryParse(certificate.issuedAt);
    final revoked = certificate.revokedAt != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(certificate.course.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (pdf != null)
            IconButton(
              tooltip: l10n.documentRefresh,
              icon: const Icon(Icons.refresh),
              onPressed: _loading ? null : () => _open(refresh: true),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: revoked
                ? EmptyState(icon: Icons.block, title: l10n.certificateRevoked, body: l10n.certificateRevokedBody)
                : pdf != null
                ? ColoredBox(
                    color: theme.colorScheme.surfaceContainer,
                    child: PdfViewPinch(controller: pdf),
                  )
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _error!.isNetwork ? l10n.offlineNothing : apiErrorText(l10n, _error!),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(onPressed: _open, child: Text(l10n.commonRetry)),
                        ],
                      ),
                    ),
                  )
                : Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(l10n.certificatePreparing),
                      ],
                    ),
                  ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            certificate.studentName,
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            [
                              l10n.certificateSerial(certificate.serial),
                              if (issued != null) l10n.certificateIssued(Formatters.date(issued, locale)),
                            ].join(' · '),
                            style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    if (!revoked)
                      TextButton.icon(
                        icon: const Icon(Icons.link),
                        label: Text(l10n.certificateCopy),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          await Clipboard.setData(ClipboardData(text: certificate.verificationUrl));
                          messenger.showSnackBar(SnackBar(content: Text(l10n.certificateCopied)));
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
