import 'package:flutter/foundation.dart';

import '../../../core/platform/download_keep_alive.dart';
import '../../settings/domain/settings_repository.dart';
import '../domain/reader_content_mode.dart';
import '../domain/translated_ayah.dart';
import '../domain/translation_edition.dart';
import '../domain/translation_edition_order.dart';
import '../domain/translation_repository.dart';

/// Drives everything Translation Mode needs: which view the reader is in
/// (Mushaf vs translation), which edition is selected, the list of available
/// editions, and the lazily-loaded translated text of each surah.
///
/// Persistence of the reader mode and the selected edition goes through
/// [SettingsRepository]; the editions list and surah text go through
/// [TranslationRepository], which handles the QuranEnc API and the offline
/// cache. This class only tracks in-memory state and fans out change
/// notifications.
class TranslationProvider extends ChangeNotifier {
  final SettingsRepository _settings;

  // Assigned in the constructor body — a private field cannot be a named
  // initializing formal.
  late final TranslationRepository _repository;

  TranslationProvider(
    this._settings, {
    required TranslationRepository repository,
    String? initialTranslationKey,
    ReaderContentMode initialMode = ReaderContentMode.mushaf,
  }) : _selectedKeys = _decodeKeys(initialTranslationKey),
       _selectionChosen = initialTranslationKey != null,
       _mode = initialMode {
    _repository = repository;
  }

  // ---- reader mode ------------------------------------------------------

  ReaderContentMode _mode;

  ReaderContentMode get mode => _mode;

  Future<void> setMode(ReaderContentMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    await _settings.saveReaderMode(mode);
  }

  // ---- selected editions ----------------------------------------------
  //
  // The reader can show several editions under each ayah at once, so the
  // choice is an ordered list. It is persisted through the single
  // `selected_translation` setting as comma-joined keys (edition keys never
  // contain a comma), which keeps a stored single key readable as a list of one.

  List<String> _selectedKeys;

  /// False until the reader has chosen (or the setting has been read); only
  /// then is the default edition applied once the edition list arrives. An
  /// explicit empty choice stays empty.
  bool _selectionChosen;

  static List<String> _decodeKeys(String? stored) {
    if (stored == null) return [];
    return [
      for (final part in stored.split(','))
        if (part.trim().isNotEmpty) part.trim(),
    ];
  }

  /// Every selected edition key, in the order they were chosen.
  List<String> get selectedKeys => List.unmodifiable(_selectedKeys);

  bool isSelected(String key) => _selectedKeys.contains(key);

  /// The first selected edition — what single-edition callers read.
  String? get selectedEditionKey =>
      _selectedKeys.isEmpty ? null : _selectedKeys.first;

  TranslationEdition? get selectedEdition {
    final key = selectedEditionKey;
    return key == null ? null : editionFor(key);
  }

  TranslationEdition? editionFor(String key) {
    final all = _editions;
    if (all == null) return null;
    for (final edition in all) {
      if (edition.key == key) return edition;
    }
    return null;
  }

  /// The selected editions that are in the loaded list, in chosen order.
  List<TranslationEdition> get selectedEditions => [
    for (final key in _selectedKeys) ?editionFor(key),
  ];

  /// Makes [key] the only selected edition.
  Future<void> selectEdition(String key) async {
    if (_selectedKeys.length == 1 && _selectedKeys.first == key) return;
    await _setSelection([key]);
  }

  /// Adds [key] to the selection, or removes it if already selected.
  Future<void> toggleEdition(String key) async {
    final next = [..._selectedKeys];
    if (!next.remove(key)) next.add(key);
    await _setSelection(next);
  }

  Future<void> _setSelection(List<String> keys) async {
    _selectedKeys = keys;
    _selectionChosen = true;
    // Text already loaded for editions that stay selected is kept; a
    // deselected edition's text is dropped.
    _loadedSuras.removeWhere((key, _) => !keys.contains(key));
    _suraErrors.removeWhere((key, _) => !keys.contains(key));
    notifyListeners();
    await _settings.saveSelectedTranslation(keys.join(','));
  }

  // ---- editions list ------------------------------------------------

  List<TranslationEdition>? _editions;
  bool _editionsLoading = false;
  Object? _editionsError;

  List<TranslationEdition>? get editions => _editions;
  bool get editionsLoading => _editionsLoading;
  Object? get editionsError => _editionsError;

  Future<void> loadEditions({bool force = false}) async {
    if (_editionsLoading) return;
    if (_editions != null && !force) return;
    _editionsLoading = true;
    _editionsError = null;
    notifyListeners();
    try {
      // Somali, then Arabic, then every other language (stable order).
      final editions = orderEditionsByLanguagePriority(
        await _repository.listEditions(),
      );
      _editions = editions;
      if (!_selectionChosen) {
        final fallback = _defaultEditionKey(editions);
        if (fallback != null) _selectedKeys = [fallback];
      }
    } on Object catch (error) {
      _editionsError = error;
    } finally {
      _editionsLoading = false;
      notifyListeners();
    }
  }

  static String? _defaultEditionKey(List<TranslationEdition> editions) {
    for (final edition in editions) {
      if (edition.key == 'english_saheeh') return edition.key;
    }
    for (final edition in editions) {
      if (edition.languageIso == 'en') return edition.key;
    }
    return editions.isEmpty ? null : editions.first.key;
  }

  // ---- per-surah translated text --------------------------------------

  // Keyed by edition key, then surah number.
  final Map<String, Map<int, List<TranslatedAyah>>> _loadedSuras = {};
  final Map<String, Map<int, Object>> _suraErrors = {};
  final Map<String, Set<int>> _inFlight = {};

  /// The loaded verses of [surah] in the first selected edition, or null if it
  /// has not loaded yet.
  List<TranslatedAyah>? suraTranslations(int surah) {
    final key = selectedEditionKey;
    return key == null ? null : suraTranslationsFor(key, surah);
  }

  /// The loaded verses of [surah] in edition [key], or null if not loaded.
  List<TranslatedAyah>? suraTranslationsFor(String key, int surah) =>
      _loadedSuras[key]?[surah];

  bool suraFailed(int surah) {
    final key = selectedEditionKey;
    return key != null && suraFailedFor(key, surah);
  }

  bool suraFailedFor(String key, int surah) =>
      _suraErrors[key]?.containsKey(surah) ?? false;

  /// Loads [surah] for every selected edition that has not loaded it or is
  /// loading it. A previous failure is not retried unless [retry] is set — the
  /// view offers an explicit "try again" affordance for that.
  Future<void> ensureSuraLoaded(int surah, {bool retry = false}) async {
    await Future.wait([
      for (final key in List.of(_selectedKeys)) _ensureLoaded(key, surah, retry),
    ]);
  }

  Future<void> _ensureLoaded(String key, int surah, bool retry) async {
    if (_loadedSuras[key]?.containsKey(surah) ?? false) return;
    final inFlight = _inFlight.putIfAbsent(key, () => {});
    if (inFlight.contains(surah)) return;
    final errors = _suraErrors.putIfAbsent(key, () => {});
    if (errors.containsKey(surah) && !retry) return;

    inFlight.add(surah);
    errors.remove(surah);
    if (retry) notifyListeners();
    try {
      final loaded = await _repository.getSurah(key, surah);
      // A selection change while this was in flight clears the maps; drop a
      // result for an edition that is no longer selected.
      if (_selectedKeys.contains(key)) {
        _loadedSuras.putIfAbsent(key, () => {})[surah] = loaded;
      }
    } on Object catch (error) {
      _suraErrors.putIfAbsent(key, () => {})[surah] = error;
    } finally {
      _inFlight[key]?.remove(surah);
      notifyListeners();
    }
  }

  // ---- download status --------------------------------------------------

  /// Cached surah counts per edition, as last read from the on-device store —
  /// see [cachedSuraCounts]. An edition absent here has never been checked or
  /// has zero surahs cached; either way it reads as [EditionDownloadStatus.notDownloaded].
  final Map<String, int> _downloadedCounts = {};
  final Set<String> _downloadingKeys = {};
  final Map<String, (int done, int total)> _downloadProgress = {};
  final Map<String, Object> _downloadErrors = {};

  /// Reads how many surahs are cached for every edition from local storage —
  /// the actual download status, not an assumption. Cheap to call again; the
  /// language screen does so whenever it opens.
  Future<void> refreshDownloadStatuses() async {
    final counts = await _repository.cachedSuraCounts();
    _downloadedCounts
      ..clear()
      ..addAll(counts);
    notifyListeners();
  }

  EditionDownloadStatus statusOf(String editionKey) {
    if (_downloadingKeys.contains(editionKey)) {
      return EditionDownloadStatus.downloading;
    }
    if ((_downloadedCounts[editionKey] ?? 0) >= kTranslationSurahCount) {
      return EditionDownloadStatus.downloaded;
    }
    return EditionDownloadStatus.notDownloaded;
  }

  bool isDownloaded(String editionKey) =>
      statusOf(editionKey) == EditionDownloadStatus.downloaded;

  /// (surahs done, total) while [editionKey] is downloading, else null.
  (int, int)? downloadProgress(String editionKey) =>
      _downloadProgress[editionKey];

  /// The error from [editionKey]'s last failed download attempt, cleared once
  /// a new attempt starts.
  Object? downloadError(String editionKey) => _downloadErrors[editionKey];

  /// Downloads every surah of [editionKey] not already cached. A no-op while
  /// that edition is already downloading — callers can call this freely (e.g.
  /// on screen entry) without worrying about starting a second download.
  Future<void> downloadEdition(String editionKey) async {
    if (_downloadingKeys.contains(editionKey)) return;
    _downloadingKeys.add(editionKey);
    _downloadErrors.remove(editionKey);
    _downloadProgress[editionKey] = (0, kTranslationSurahCount);
    notifyListeners();
    try {
      // Held as a foreground service, so leaving the app does not freeze it
      // partway through its 114 requests; the surahs already cached are
      // skipped when it is run again.
      await DownloadKeepAlive.instance.track('Downloading a translation', (
        report,
      ) {
        return _repository.downloadEdition(
          editionKey,
          onProgress: (done, total) {
            _downloadProgress[editionKey] = (done, total);
            report(total == 0 ? null : done / total);
            notifyListeners();
          },
        );
      });
      _downloadedCounts[editionKey] = kTranslationSurahCount;
      DownloadKeepAlive.instance.notifyFinished(
        'Translation',
        'Download complete',
      );
    } on Object catch (error) {
      _downloadErrors[editionKey] = error;
      DownloadKeepAlive.instance.notifyFinished(
        'Translation',
        'Download stopped — open the app to retry',
      );
    } finally {
      _downloadingKeys.remove(editionKey);
      _downloadProgress.remove(editionKey);
      notifyListeners();
    }
  }
}

/// Whether an edition's translation data is on-device, as read from local
/// storage — never assumed from whether it was ever selected.
enum EditionDownloadStatus { notDownloaded, downloading, downloaded }
