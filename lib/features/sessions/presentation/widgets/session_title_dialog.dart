import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/reading_session.dart';
import '../session_kind_labels.dart';

/// The dialog behind both "+" (new session) and long-press "Rename" on a
/// session row — the same field either way, seeded with the existing title
/// when renaming and empty (falling back to "Session N") when creating.
class SessionTitleDialog extends StatefulWidget {
  final String actionLabel;
  final String? initialTitle;

  /// The kind of session being created, named in the dialog's title ("New
  /// Hadith session"). Null falls back to the plain "New session".
  final SessionKind? kind;

  const SessionTitleDialog({
    super.key,
    required this.actionLabel,
    this.initialTitle,
    this.kind,
  });

  /// Resolves to the trimmed title the reader entered — possibly empty, on
  /// Create with a blank field, which the caller treats as "no title given"
  /// rather than "cancelled" — or null if the dialog was dismissed via
  /// Cancel or the back gesture without submitting at all.
  static Future<String?> show(
    BuildContext context, {
    required String actionLabel,
    String? initialTitle,
    SessionKind? kind,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => SessionTitleDialog(
        actionLabel: actionLabel,
        initialTitle: initialTitle,
        kind: kind,
      ),
    );
  }

  @override
  State<SessionTitleDialog> createState() => _SessionTitleDialogState();
}

class _SessionTitleDialogState extends State<SessionTitleDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialTitle,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initialTitle != null
            ? context.l10n.sessionsRenameSession
            : widget.kind?.newSessionTitle(context.l10n) ??
                  context.l10n.commonNewSession,
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        // The example title is a Quran one ("Daily Juz'").
        decoration: InputDecoration(
          hintText: widget.kind == null || widget.kind == SessionKind.mushaf
              ? context.l10n.sessionsTitleHint
              : null,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.actionLabel)),
      ],
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.md,
      ),
    );
  }
}
