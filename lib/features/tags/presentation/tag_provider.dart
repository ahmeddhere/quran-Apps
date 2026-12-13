import 'package:flutter/foundation.dart';

import '../../../l10n/l10n.dart';
import '../domain/tag.dart';
import '../domain/tag_repository.dart';

/// Exposes the set of tags to the UI and keeps it in sync with storage.
///
/// Seeded with [initialTags] read during startup, matching `BookmarkProvider`.
/// Unlike bookmarks, ayah-to-tag membership is *not* held here: "is this page
/// bookmarked" is asked on every page turn and has to answer synchronously,
/// where "which tags does this ayah have" is only asked once, when a picker
/// sheet opens — a cold path the sheet queries [TagRepository] for directly.
/// This provider owns only the flat list of tags themselves.
class TagProvider extends ChangeNotifier {
  final TagRepository _repository;

  TagProvider(this._repository, {List<Tag> initialTags = const []})
    : _tags = _sorted(initialTags);

  List<Tag> _tags;

  /// Builds the message for the last write that failed, in whatever
  /// language the UI reading it is in; null when nothing has failed.
  String Function(AppLocalizations l10n)? _error;

  /// All tags, alphabetical by name.
  List<Tag> get tags => List.unmodifiable(_tags);

  bool get isEmpty => _tags.isEmpty;

  /// Set when a write failed and the change was rolled back. The UI shows it
  /// once and calls [clearError].
  String? errorMessage(AppLocalizations l10n) => _error?.call(l10n);

  /// Creates [name], or returns the tag that name already belongs to.
  Future<Tag> createTag(String name) async {
    final trimmed = name.trim();
    final existing = _tags.where(
      (tag) => tag.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (existing.isNotEmpty) return existing.first;

    final optimistic = Tag(name: trimmed, createdAt: DateTime.now());
    final previous = _snapshot();
    _apply([..._tags, optimistic]);

    Tag stored = optimistic;
    await _persist(
      () async {
        stored = await _repository.getOrCreateTag(trimmed);
        _apply([..._tags.where((tag) => tag != optimistic), stored]);
      },
      onFailure: previous,
      message: (l10n) => l10n.tagSaveFailed,
    );
    return stored;
  }

  Future<void> deleteTag(int tagId) async {
    final previous = _snapshot();
    _apply(_tags.where((tag) => tag.id != tagId));

    await _persist(
      () => _repository.deleteTag(tagId),
      onFailure: previous,
      message: (l10n) => l10n.tagDeleteFailed,
    );
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
  }

  /// Re-reads the tag list from storage — after a backup import replaced it.
  /// A failed read keeps the list as it was.
  Future<void> reload() async {
    try {
      _apply(await _repository.getTags());
    } catch (error) {
      debugPrint('TagProvider: could not reload tags: $error');
    }
  }

  // ---- internals ----------------------------------------------------------

  List<Tag> _snapshot() => List.of(_tags);

  void _apply(Iterable<Tag> tags) {
    _tags = _sorted(tags);
    notifyListeners();
  }

  Future<void> _persist(
    Future<void> Function() write, {
    required List<Tag> onFailure,
    required String Function(AppLocalizations l10n) message,
  }) async {
    try {
      await write();
      if (_error != null) clearError();
    } catch (error) {
      _apply(onFailure);
      _fail(message, error);
    }
  }

  void _fail(String Function(AppLocalizations l10n) message, Object error) {
    debugPrint('TagProvider: write failed — $error');
    _error = message;
    notifyListeners();
  }

  static List<Tag> _sorted(Iterable<Tag> tags) {
    return [...tags]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }
}
