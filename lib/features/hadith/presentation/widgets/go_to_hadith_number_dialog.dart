import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../l10n/l10n.dart';
import '../hadith_provider.dart';

/// Prompts for a hadith *number* — the "حديث رقم N" every screen shows
/// (`Hadith.hadithNumber`), not a 1-based position in the book — and checks
/// it against [numbers], the numbers the book actually carries, before
/// returning it. The caller (`HadithPage`) resolves the number to a hadith
/// via `resolveHadithNumber`; null means the reader cancelled.
///
/// A position was what this used to take, which opened the wrong hadith for
/// almost every number: positions drift from numbers as soon as a book has
/// lettered variants (Sahih Muslim's 8a/8b/8c) or doesn't start at 1 (Sunan
/// ad-Darimi's first hadith is 650).
class GoToHadithNumberDialog extends StatefulWidget {
  final Set<int> numbers;

  const GoToHadithNumberDialog({super.key, required this.numbers});

  static Future<int?> show(BuildContext context, {required Set<int> numbers}) {
    return showDialog<int>(
      context: context,
      builder: (_) => GoToHadithNumberDialog(numbers: numbers),
    );
  }

  @override
  State<GoToHadithNumberDialog> createState() => _GoToHadithNumberDialogState();
}

class _GoToHadithNumberDialogState extends State<GoToHadithNumberDialog> {
  final _field = TextEditingController();
  String? _error;

  /// "1 - 7563" — the book's lowest and highest numbers, for the hint and
  /// the error. Null for a book with no numbered hadith at all.
  late final String? _range = widget.numbers.isEmpty
      ? null
      : '${widget.numbers.reduce((a, b) => a < b ? a : b)} - '
            '${widget.numbers.reduce((a, b) => a > b ? a : b)}';

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  void _submit() {
    final value = hadithNumberQuery(_field.text);
    if (value == null || !widget.numbers.contains(value)) {
      setState(
        () => _error = _range == null
            ? context.l10n.hadithNumberNotInBook
            : context.l10n.hadithNumberNotInBookRange(_range),
      );
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    // A localized dialog: it reads in the interface language's own
    // direction rather than being pinned right-to-left.
    return AlertDialog(
      title: Text(context.l10n.hadithGoToNumber),
      content: TextField(
        key: const Key('go-to-hadith-number-field'),
        controller: _field,
        autofocus: true,
        keyboardType: TextInputType.number,
        // Arabic-Indic/Persian digits too, which `hadithNumberQuery`
        // folds to ASCII — what an Arabic keyboard actually types.
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩۰-۹]')),
        ],
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: _range == null
              ? context.l10n.hadithNumberLabel
              : context.l10n.hadithNumberRangeHint(_range),
          border: const OutlineInputBorder(),
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonCancel),
        ),
        FilledButton(onPressed: _submit, child: Text(context.l10n.commonGo)),
      ],
    );
  }
}
