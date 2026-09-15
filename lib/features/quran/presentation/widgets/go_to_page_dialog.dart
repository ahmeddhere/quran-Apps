import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_remix/flutter_remix.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/mushaf.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/quran_metadata_repository.dart';
import '../../domain/surah.dart';

/// Cap on the Surah dropdown, so 114 items open as a scrollable list rather
/// than a full-height wall of names.
const double _menuMaxHeight = 320;

/// The one way to jump somewhere in the Mushaf by number: a page, a Surah, or a
/// verse within a Surah. Opened from both the index and the reader.
///
/// Returns the resolved page number, or null if dismissed.
class GoToPageDialog extends StatefulWidget {
  /// Pre-filled in the Page field, so the dialog opens showing where you are.
  final int currentPage;

  /// Exposed so widget tests can target the Page field without depending on
  /// its label being inside the field itself.
  static const pageFieldKey = Key('go-to-page-page-field');
  static const verseFieldKey = Key('go-to-page-verse-field');

  const GoToPageDialog({super.key, required this.currentPage});

  static Future<int?> show(BuildContext context, {required int currentPage}) {
    return showDialog<int>(
      context: context,
      builder: (_) => GoToPageDialog(currentPage: currentPage),
    );
  }

  @override
  State<GoToPageDialog> createState() => _GoToPageDialogState();
}

class _GoToPageDialogState extends State<GoToPageDialog> {
  /// Pre-filled *and* pre-selected: the field opens showing where you are, and
  /// the first digit typed replaces it rather than appending to it.
  late final TextEditingController _pageField = TextEditingController.fromValue(
    TextEditingValue(
      text: '${widget.currentPage}',
      selection: TextSelection(
        baseOffset: 0,
        extentOffset: '${widget.currentPage}'.length,
      ),
    ),
  );
  final TextEditingController _verseField = TextEditingController();

  /// The Surah the dialog opened with, so a still-unedited Page field (which
  /// is itself prefilled) can be told apart from the reader having actually
  /// picked a different Surah.
  late final Surah _initialSurah;
  Surah? _selectedSurah;
  bool _pageFieldEdited = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Preselect where the reader already is, so the Surah field never opens
    // empty; getSurahForPage falls back to Al-Fatiha for a page at or before
    // its start, which covers "no current position" too.
    _initialSurah = context.read<QuranMetadataRepository>().getSurahForPage(
      widget.currentPage,
    );
    _selectedSurah = _initialSurah;
    _pageField.addListener(_onPageFieldEdited);
  }

  void _onPageFieldEdited() {
    _pageFieldEdited = true;
  }

  @override
  void dispose() {
    _pageField.removeListener(_onPageFieldEdited);
    _pageField.dispose();
    _verseField.dispose();
    super.dispose();
  }

  void _onSurahChanged(Surah? surah) {
    setState(() {
      _selectedSurah = surah;
      _error = null;
    });
  }

  /// Most specific wins: a verse within a Surah, then picking a new Surah
  /// with the Page field left untouched, then an explicit page, then the
  /// selected Surah's opening page.
  void _submit() {
    final surah = _selectedSurah;
    final verseText = _verseField.text.trim();

    if (surah != null && verseText.isNotEmpty) {
      final verse = int.tryParse(verseText);
      if (verse == null || verse < 1 || verse > surah.ayahCount) {
        _showError(
          'Surah ${surah.transliteration} has ${surah.ayahCount} verses',
        );
        return;
      }
      final repository = context.read<QuranMetadataRepository>();
      _close(repository.pageForAyah(surah.number, verse));
      return;
    }

    if (surah != null && surah != _initialSurah && !_pageFieldEdited) {
      _close(surah.startPage);
      return;
    }

    final page = int.tryParse(_pageField.text.trim());
    if (page != null) {
      if (!Mushaf.containsPage(page)) {
        _showError(
          'Page must be between ${Mushaf.firstPage} and ${Mushaf.lastPage}',
        );
        return;
      }
      _close(page);
      return;
    }

    if (surah != null) {
      _close(surah.startPage);
      return;
    }

    _showError('Enter a page or choose a surah');
  }

  void _showError(String message) => setState(() => _error = message);

  void _close(int page) => Navigator.of(context).pop(page);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final surahs = context.read<QuranMetadataRepository>().getSurahs();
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
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(
                    title: 'Go To Page',
                    color: scheme.primary,
                    onColor: scheme.onPrimary,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.xxl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _LabeledField(
                                fieldKey: GoToPageDialog.pageFieldKey,
                                label: 'Page',
                                controller: _pageField,
                                autofocus: true,
                                onSubmitted: _submit,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.lg),
                            Expanded(
                              child: _LabeledField(
                                fieldKey: GoToPageDialog.verseFieldKey,
                                label: 'Verse',
                                controller: _verseField,
                                onSubmitted: _submit,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _LabeledSurahField(
                          surahs: surahs,
                          selected: _selectedSurah,
                          onChanged: _onSurahChanged,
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
                                borderRadius: BorderRadius.circular(
                                  AppRadius.md,
                                ),
                              ),
                            ),
                            onPressed: _submit,
                            child: const Text('Go'),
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
/// Showing and hiding the message outright snaps the dialog taller and shorter
/// under the reader's finger, which reads as the dialog jumping rather than as
/// an answer to what they typed.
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

/// A field decoration shared by the number fields and the Surah dropdown: a
/// filled, borderless box with its label set above rather than floating
/// inside it, so Page and Verse can sit side by side without their labels
/// competing for the same narrow width.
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
  final bool autofocus;
  final VoidCallback onSubmitted;

  const _LabeledField({
    this.fieldKey,
    required this.controller,
    required this.label,
    required this.onSubmitted,
    this.autofocus = false,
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
          autofocus: autofocus,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          textInputAction: TextInputAction.go,
          decoration: _fieldDecoration(theme.colorScheme),
          onSubmitted: (_) => onSubmitted(),
        ),
      ],
    );
  }
}

class _LabeledSurahField extends StatelessWidget {
  final List<Surah> surahs;
  final Surah? selected;
  final ValueChanged<Surah?> onChanged;

  const _LabeledSurahField({
    required this.surahs,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Surah',
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        DropdownButtonFormField<Surah>(
          initialValue: selected,
          isExpanded: true,
          // Without a cap the 114-item menu opens as a full-screen wall.
          menuMaxHeight: _menuMaxHeight,
          decoration: _fieldDecoration(theme.colorScheme),
          items: [
            for (final option in surahs)
              DropdownMenuItem(
                value: option,
                child: Text(
                  '${option.number}. ${option.transliteration}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}
