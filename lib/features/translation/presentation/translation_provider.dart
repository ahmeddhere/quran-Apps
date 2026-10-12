import 'package:flutter/foundation.dart';

import '../../settings/domain/settings_repository.dart';
import '../domain/reader_content_mode.dart';
import '../domain/translated_ayah.dart';
import '../domain/translation_edition.dart';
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
  }) : _selectedEditionKey = initialTranslationKey,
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

  // ---- selected edition ----------------------------------------------

  String? _selectedEditionKey;

  String? get selectedEditionKey => _selectedEditionKey;

  TranslationEdition? get selectedEdition {
    final key = _selectedEditionKey;
    final all = _editions;
    if (key == null || all == null) return null;
    for (final edition in all) {
      if (edition.key == key) return edition;
    }
    return null;
  }

  Future<void> selectEdition(String key) async {
    if (key == _selectedEditionKey) return;
    _selectedEditionKey = key;
    _loadedSuras.clear();
    _suraErrors.clear();
    _inFlight.clear();
    notifyListeners();
    await _settings.saveSelectedTranslation(key);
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
      final editions = await _repository.listEditions();
      _editions = editions;
      _selectedEditionKey ??= _defaultEditionKey(editions);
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

  final Map<int, List<TranslatedAyah>> _loadedSuras = {};
  final Map<int, Object> _suraErrors = {};
  final Set<int> _inFlight = {};

  /// The loaded verses of [surah], or null if it has not loaded yet.
  List<TranslatedAyah>? suraTranslations(int surah) => _loadedSuras[surah];

  bool suraFailed(int surah) => _suraErrors.containsKey(surah);

  /// Loads [surah]'s translation if it is not already loaded or in flight.
  /// A previous failure is not retried unless [retry] is set — the view offers
  /// an explicit "try again" affordance for that.
  Future<void> ensureSuraLoaded(int surah, {bool retry = false}) async {
    final key = _selectedEditionKey;
    if (key == null) return;
    if (_loadedSuras.containsKey(surah)) return;
    if (_inFlight.contains(surah)) return;
    if (_suraErrors.containsKey(surah) && !retry) return;

    _inFlight.add(surah);
    _suraErrors.remove(surah);
    if (retry) notifyListeners();
    try {
      _loadedSuras[surah] = await _repository.getSurah(key, surah);
    } on Object catch (error) {
      _suraErrors[surah] = error;
    } finally {
      _inFlight.remove(surah);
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
      await _repository.downloadEdition(
        editionKey,
        onProgress: (done, total) {
          _downloadProgress[editionKey] = (done, total);
          notifyListeners();
        },
      );
      _downloadedCounts[editionKey] = kTranslationSurahCount;
    } on Object catch (error) {
      _downloadErrors[editionKey] = error;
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
