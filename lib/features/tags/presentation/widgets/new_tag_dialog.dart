import 'package:flutter/material.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../domain/tag.dart';
import '../tag_provider.dart';

/// The dialog "+ New Tag" opens: a name field and one way to confirm it.
///
/// Built on the same coloured-header card as `GoToPageDialog`, so every
/// "type something, confirm it" moment in the app reads as one design
/// rather than each picker inventing its own dialog chrome.
///
/// Resolves to the created (or reused, if the name already exists) tag, or
/// null if dismissed without one.
class NewTagDialog extends StatefulWidget {
  /// Exposed so widget tests can target the field without depending on its
  /// label being inside the field itself.
  static const nameFieldKey = Key('new-tag-name-field');

  const NewTagDialog({super.key});

  static Future<Tag?> show(BuildContext context) {
    return showDialog<Tag>(
      context: context,
      builder: (_) => const NewTagDialog(),
    );
  }

  @override
  State<NewTagDialog> createState() => _NewTagDialogState();
}

class _NewTagDialogState extends State<NewTagDialog> {
  final TextEditingController _nameField = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _nameField.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameField.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a name');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final provider = context.read<TagProvider>();
    final tag = await provider.createTag(name);
    if (!mounted) return;

    if (tag.id == null) {
      // createTag rolled the optimistic tag back after a failed save; the
      // provider already recorded why, so surface that instead of a generic
      // message and let the reader try again without retyping the name.
      setState(() {
        _submitting = false;
        _error = provider.errorMessage ?? "Couldn't save this tag. Try again.";
      });
      return;
    }

    Navigator.of(context).pop(tag);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bodyColor = theme.dialogTheme.backgroundColor ?? scheme.surface;

    return Dialog(
      // The card paints its own colours in two bands (header, body), so the
      // Dialog's own Material is made transparent rather than fighting it.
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
                _Header(
                  title: 'Tag',
                  color: scheme.primary,
                  onColor: scheme.onPrimary,
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xxl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _LabeledField(
                        fieldKey: NewTagDialog.nameFieldKey,
                        label: 'Name',
                        controller: _nameField,
                        onSubmitted: _submit,
                      ),
                      _ErrorLine(message: _error),
                      const SizedBox(height: AppSpacing.xl),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: scheme.primary,
                            foregroundColor: scheme.onPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                          ),
                          onPressed: _submitting ? null : _submit,
                          child: _submitting
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: scheme.onPrimary,
                                  ),
                                )
                              : const Text('OK'),
                        ),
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

/// The dialog's coloured cap, standing in for a plain Material title so the
/// card reads as one deliberate object rather than a generic AlertDialog.
class _Header extends StatelessWidget {
  final String title;
  final Color color;
  final Color onColor;

  const _Header({
    required this.title,
    required this.color,
    required this.onColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: color,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      alignment: Alignment.center,
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(color: onColor),
      ),
    );
  }
}

/// The validation message, given its own height animation.
///
/// Showing and hiding the message outright snaps the dialog taller and
/// shorter under the reader's finger, which reads as the dialog jumping
/// rather than as an answer to what they typed.
class _ErrorLine extends StatelessWidget {
  final String? message;

  const _ErrorLine({required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AnimatedSize(
      duration: AppMotion.duration(context, AppMotion.standard),
      curve: AppMotion.enter,
      alignment: Alignment.topCenter,
      child: message == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    FlutterRemix.error_warning_line,
                    size: 18,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    // Announced as soon as it appears, rather than only when
                    // the reader happens to move focus onto it.
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        message!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// A field decoration matching `GoToPageDialog`'s: a filled, borderless box
/// with its label set above rather than floating inside it.
InputDecoration _fieldDecoration(ColorScheme scheme) {
  final radius = BorderRadius.circular(AppRadius.md);
  return InputDecoration(
    filled: true,
    fillColor: scheme.surfaceContainerHighest,
    contentPadding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.md,
    ),
    border: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: scheme.primary, width: 2),
    ),
  );
}

class _LabeledField extends StatelessWidget {
  final Key? fieldKey;
  final TextEditingController controller;
  final String label;
  final VoidCallback onSubmitted;

  const _LabeledField({
    this.fieldKey,
    required this.controller,
    required this.label,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          key: fieldKey,
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: _fieldDecoration(theme.colorScheme),
          onSubmitted: (_) => onSubmitted(),
        ),
      ],
    );
  }
}
