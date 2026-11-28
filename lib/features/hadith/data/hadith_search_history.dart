import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The reader's recent Hadith searches, newest first, kept in
/// `SharedPreferences` so they outlive a restart.
///
/// A search is remembered when it is run on purpose — the ابحث button or
/// the keyboard's search key — or when one of its results is opened; not
/// on every pause in typing, which would fill the list with half-words.
class HadithSearchHistory extends ChangeNotifier {
  static const String prefsKey = 'hadith_search_history';

  /// How many searches are kept; the oldest goes first.
  static const int maxEntries = 20;

  final SharedPreferences _prefs;

  HadithSearchHistory(this._prefs)
    : _entries = List.unmodifiable(
        _prefs.getStringList(prefsKey) ?? const <String>[],
      );

  /// The history above [context], or null where none is set up (a test) —
  /// the search screen then just shows no history. Rebuilds [context] on
  /// changes, like `context.watch` — unless [listen] is false, as it must be
  /// outside `build`.
  static HadithSearchHistory? maybeOf(
    BuildContext context, {
    bool listen = true,
  }) {
    try {
      return Provider.of<HadithSearchHistory>(context, listen: listen);
    } on ProviderNotFoundException {
      return null;
    }
  }

  List<String> _entries;

  /// Recent searches, newest first.
  List<String> get entries => _entries;

  /// Puts [query] at the top, once — the same words searched again move up
  /// rather than appearing twice.
  void add(String query) {
    final text = query.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.isEmpty) return;
    _save(
      [
        text,
        for (final e in _entries)
          if (e != text) e,
      ].take(maxEntries).toList(),
    );
  }

  void remove(String query) => _save([
    for (final e in _entries)
      if (e != query) e,
  ]);

  void clear() => _save(const []);

  void _save(List<String> entries) {
    if (listEquals(entries, _entries)) return;
    _entries = List.unmodifiable(entries);
    notifyListeners();
    unawaited(_prefs.setStringList(prefsKey, _entries));
  }
}
