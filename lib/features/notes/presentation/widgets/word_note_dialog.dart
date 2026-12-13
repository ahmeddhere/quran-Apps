import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../l10n/l10n.dart';
import '../../domain/word_note.dart';

/// What [WordNoteDialog] resolves to. Null from `show` means the reader
/// cancelled — nothing changes. [save] carries the text to write; [delete]
/// asks for the word's note to be removed (also what an emptied field on an
/// existing note resolves to).
@immutable
class WordNoteDialogResult {
  final String? _text;

  const WordNoteDialogResult.save(String text) : _text = text;
  const WordNoteDialogResult.delete() : _text = null;

  bool get isDelete => _text == null || _text.trim().isEmpty;

  /// The trimmed text to save. Only read when [isDelete] is false.
  String get text => _text!.trim();
}

/// The small dialog the **Note** action opens over the reader: one short line
/// of text pinned to the held word.
///
/// Built on the same coloured-header card as `NewTagDialog` and
/// `GoToPageDialog`, so every "type something, confirm it" moment in the app
/// reads as one design. The character limit ([WordNote.maxLength]) is enforced
/// in the field itself and shown as a live counter — the constraint is
/// deliberate (a note is a short reminder shown in a small popup over its
/// word), not a bug the reader has run into.
class WordNoteDialog extends StatefulWidget {
  /// Exposed so widget tests can target the field without depending on a
  /// label sitting inside it.
  static const fieldKey = Key('word-note-field');

  /// The note already on this word, if any — the field opens pre-filled with
  /// it and a **Delete** action appears.
  final String? existingText;

  /// The Quran word the note is pinned to, shown above the field so the
  /// reader sees which word they are writing about. Null hides it.
  final String? word;

  /// Exposed so widget tests can find the shown word.
  static const wordKey = Key('word-note-word');

  const WordNoteDialog({super.key, this.existingText, this.word});

  static Future<WordNoteDialogResult?> show(
    BuildContext context, {
    String? existingText,
    String? word,
  }) {
    return showDialog<WordNoteDialogResult>(
      context: context,
      builder: (_) => WordNoteDialog(existingText: existingText, word: word),
    );
  }

  @override
  State<WordNoteDialog> createState() => _WordNoteDialogState();
}

class _WordNoteDialogState extends State<WordNoteDialog> {
  // Pre-filled with the note being edited, cursor at its end, so the reader
  // can add to it, change it, or clear it (an emptied field deletes it).
  late final TextEditingController _field = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.existingText ?? '',
      selection: TextSelection.collapsed(
        offset: (widget.existingText ?? '').length,
      ),
    ),
  );

  bool get _isEditing => widget.existingText != null;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.of(context).pop(WordNoteDialogResult.save(_field.text));
  }

  void _delete() {
    Navigator.of(context).pop(const WordNoteDialogResult.delete());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bodyColor = theme.dialogTheme.backgroundColor ?? scheme.surface;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxl,
        vertical: AppSpacing.xxl,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.large,
        child: Material(
          color: bodyColor,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: double.infinity,
                  color: scheme.primary,
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                  alignment: Alignment.center,
                  child: Text(
                    context.l10n.commonNote,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: scheme.onPrimary,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xxl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.word case final word?
                          when word.trim().isNotEmpty) ...[
                        // Arabic on its own line, never mixed with the
                        // interface language.
                        Text(
                          word,
                          key: WordNoteDialog.wordKey,
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: scheme.primary,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      TextField(
                        key: WordNoteDialog.fieldKey,
                        controller: _field,
                        autofocus: true,
                        maxLength: WordNote.maxLength,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(WordNote.maxLength),
                        ],
                        decoration: InputDecoration(
                          hintText: context.l10n.wordNoteHint,
                          filled: true,
                          fillColor: scheme.surfaceContainerHighest,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.md,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            borderSide: BorderSide(
                              color: scheme.primary,
                              width: 2,
                            ),
                          ),
                        ),
                        onSubmitted: (_) => _save(),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      OverflowBar(
                        alignment: MainAxisAlignment.end,
                        spacing: AppSpacing.sm,
                        overflowAlignment: OverflowBarAlignment.end,
                        children: [
                          if (_isEditing)
                            TextButton(
                              onPressed: _delete,
                              style: TextButton.styleFrom(
                                foregroundColor: scheme.error,
                              ),
                              child: Text(context.l10n.commonDelete),
                            ),
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: Text(context.l10n.commonCancel),
                          ),
                          FilledButton(
                            onPressed: _save,
                            child: Text(context.l10n.commonSave),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
