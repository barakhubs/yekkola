import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/generated/yekkola_api.dart';
import '../../../core/providers.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../auth/presentation/api_error_text.dart';

/// A "⋮" menu with "Signaler" for someone else's review, question or reply (PRD-06 FR-14).
class ReportMenu extends StatelessWidget {
  const ReportMenu({super.key, required this.target, required this.id});

  final ReportTarget target;
  final String id;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<void>(
      tooltip: MaterialLocalizations.of(context).showMenuTooltip,
      icon: const Icon(Icons.more_vert, size: 20),
      itemBuilder: (_) => [
        PopupMenuItem(
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => ReportSheet(target: target, id: id),
          ),
          child: Row(
            children: [const Icon(Icons.flag_outlined, size: 20), const SizedBox(width: 12), Text(l10n.reportAction)],
          ),
        ),
      ],
    );
  }
}

/// Why it is reported; sent online (a report is not worth queuing). The API decides what is required.
class ReportSheet extends ConsumerStatefulWidget {
  const ReportSheet({super.key, required this.target, required this.id});

  final ReportTarget target;
  final String id;

  @override
  ConsumerState<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<ReportSheet> {
  ReportReason? _reason;
  final _details = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    if (reason == null) return;
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final details = _details.text.trim();
      await ApiException.guard(
        () => ref
            .read(yekkolaApiProvider)
            .report
            .reportsStore(
              body: ReportRequest(
                type2: widget.target,
                id: widget.id,
                reason: reason,
                details: details.isEmpty ? null : details,
              ),
            ),
      );
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(l10n.reportSent)));
    } on ApiException catch (e) {
      setState(() => _error = e.fieldError('details') ?? apiErrorText(l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final reasons = [
      (ReportReason.spam, l10n.reportReasonSpam),
      (ReportReason.abusive, l10n.reportReasonAbusive),
      (ReportReason.inappropriate, l10n.reportReasonInappropriate),
      (ReportReason.misleading, l10n.reportReasonMisleading),
      (ReportReason.copyright, l10n.reportReasonCopyright),
      (ReportReason.fraud, l10n.reportReasonFraud),
      (ReportReason.other, l10n.reportReasonOther),
    ];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          child: RadioGroup<ReportReason>(
            groupValue: _reason,
            onChanged: (value) => setState(() => _reason = value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(l10n.reportTitle, style: theme.textTheme.titleLarge),
                ),
                for (final (reason, label) in reasons)
                  RadioListTile<ReportReason>(value: reason, title: Text(label), dense: true),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: TextField(
                    controller: _details,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 1000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(labelText: l10n.reportDetails, alignLabelWithHint: true),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(onPressed: _reason == null || _busy ? null : _send, child: Text(l10n.reportSend)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
