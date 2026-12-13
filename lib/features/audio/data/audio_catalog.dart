import '../../hadith/data/hadith_audio_config.dart';
import '../../hadith/data/hadith_audio_file_numbers.dart';
import '../domain/reciter.dart';
import '../domain/reciter_names.dart';
import '../domain/tafsir_reciter.dart';
import 'everyayah_reciters.dart';
import 'gapless_reciters.dart';
import 'per_ayah_tafsir_reciters.dart';
import 'tafsir_timing_table.dart';
import 'timed_tafsir_reciters.dart';

/// Everything the app can play that is not shipped inside it — Qur'an
/// reciters, Tafsiir Sheikhs, hadith books — as one list the server can add
/// to without an app update.
///
/// The lists this build ships with ([AudioCatalog.bundled]) are always the
/// base: a catalog from the server ([AudioCatalog.fromJson], fetched by
/// `AudioCatalogSync`) can add entries, rename them, fix their URLs or hide
/// them, but an entry it leaves out stays as it was — a bad publish can never
/// empty a list.
///
/// Each section of the catalog numbers its entries on its own, from 1, with no
/// gaps (see `tool/audio_catalog/audio_catalog.json`):
///
/// * `quran` — 1–40 gapped, 41–53 gapless. 51–53 are the three gapless
///   reciters this app first knew as 101–103: on the phone they keep those
///   ids ([Reciter.id], their `legacy_id`), which name their download folders,
///   their timings and the saved "last reciter". Every later reciter's id is
///   its catalog id.
/// * `tafsir` — 1–8 as the app has always numbered them; the id is also the
///   server folder `/Tafsiir/<id>/`.
/// * `hadith` — 1–8, one per book (`book` is its slug in the hadith database).
///
/// The sections `hadith_tafsir`, `adkar`, `adhan`, `fiqh_books` and
/// `fiqh_audio` are numbered the same way in the server's file, but this
/// build has no list for the server to add to there yet, so it reads none of
/// them.
class AudioCatalog {
  /// The catalog layout this build reads.
  static const int format = 1;

  /// The catalog every list reads. Set once at launch, before anything reads
  /// a list, from the copy `AudioCatalogSync` keeps; a catalog fetched later
  /// takes effect on the next launch.
  static AudioCatalog get current => _current;
  static set current(AudioCatalog catalog) {
    _current = catalog;
    catalogArabicNames = catalog.arabicNames;
  }

  static AudioCatalog _current = AudioCatalog.bundled();

  /// Qur'an reciters whose catalog id is not their id on the phone.
  static const Map<int, int> _quranCatalogIds = {101: 51, 102: 52, 103: 53};

  /// The hadith file-number tables a catalog entry can name in `file_map`.
  static const Map<String, Map<String, int>> _fileMaps = {
    'muslim': muslimAudioFileNumbers,
    'malik': malikAudioFileNumbers,
  };

  static const Set<String> _audioExtensions = {'mp3', 'ogg', 'opus', 'm4a'};

  /// Gapped reciters, as `EveryAyahReciters.all` lists them.
  final List<Reciter> gapped;

  /// Gapless reciters, as `GaplessReciters.all` lists them.
  final List<Reciter> gapless;

  /// Reciters the picker tags "New" — `GaplessReciters.newIds`.
  final Set<int> newQuranIds;

  final List<PerAyahTafsirReciter> perAyahTafsir;
  final List<TimedTafsirReciter> timedTafsir;

  /// Hadith books with recordings, by slug, in catalog order.
  final Map<String, HadithAudioSource> hadithSources;

  /// Arabic spellings the catalog gives, by catalog name — read before the
  /// ones `reciter_names.dart` ships with.
  final Map<String, String> arabicNames;

  /// Why each entry of a server catalog was left out, for the log.
  final List<String> skipped;

  const AudioCatalog._({
    required this.gapped,
    required this.gapless,
    required this.newQuranIds,
    required this.perAyahTafsir,
    required this.timedTafsir,
    required this.hadithSources,
    this.arabicNames = const {},
    this.skipped = const [],
  });

  /// The lists this build ships with.
  factory AudioCatalog.bundled() => const AudioCatalog._(
    gapped: EveryAyahReciters.bundled,
    gapless: GaplessReciters.bundled,
    newQuranIds: GaplessReciters.bundledNewIds,
    perAyahTafsir: PerAyahTafsirReciters.bundled,
    timedTafsir: TimedTafsirReciters.bundled,
    hadithSources: HadithAudioConfig.bundledSources,
  );

  /// The catalog id of the Qur'an reciter whose id on the phone is [id].
  static int quranCatalogId(int id) => _quranCatalogIds[id] ?? id;

  /// The bundled lists with [json] — a decoded server catalog — applied.
  ///
  /// Throws [FormatException] when [json] is not a catalog this build reads;
  /// an entry that cannot be used is left out and noted in [skipped], never
  /// fatal.
  factory AudioCatalog.fromJson(Object? json) {
    if (json is! Map || json['format'] != format) {
      throw const FormatException('unsupported audio catalog');
    }
    final skipped = <String>[];
    final arabic = <String, String>{};

    void each(String section, void Function(_Entry entry) apply) {
      final list = json[section];
      if (list == null) return;
      if (list is! List) throw FormatException('audio catalog: $section');
      final seen = <int>{};
      for (final raw in list) {
        if (raw is! Map) {
          skipped.add('$section: an entry is not an object');
          continue;
        }
        final entry = _Entry(raw);
        try {
          final id = entry.id;
          if (!seen.add(id)) throw FormatException('id $id listed twice');
          apply(entry);
          final ar = entry.optionalString('name_ar');
          final name = entry.optionalString('name');
          if (ar != null && name != null) arabic[name] = ar;
        } on Object catch (error) {
          skipped.add('$section ${raw['id']}: $error');
        }
      }
    }

    // --- Qur'an -----------------------------------------------------------
    final reciters = <int, Reciter>{
      for (final r in [
        ...EveryAyahReciters.bundled,
        ...GaplessReciters.bundled,
      ])
        r.id: r,
    };
    final hiddenReciters = <int>{};
    final newIds = {...GaplessReciters.bundledNewIds};
    each('quran', (entry) {
      final legacy = entry.optionalInt('legacy_id');
      final id = legacy ?? entry.id;
      final known = reciters[id];
      if (known == null && legacy != null) {
        throw FormatException('no reciter $legacy in this build');
      }
      if (known != null && quranCatalogId(id) != entry.id) {
        throw FormatException('is reciter ${quranCatalogId(id)} in this build');
      }
      if (known == null && _quranCatalogIds.containsValue(id)) {
        throw FormatException('id $id is not free');
      }
      final isGapless = switch (entry.string('kind')) {
        'gapped' => false,
        'gapless' => true,
        final kind => throw FormatException('unknown kind "$kind"'),
      };
      if (known != null && known.isGapless != isGapless) {
        throw const FormatException('kind differs from this build');
      }
      final reciter = Reciter(
        id: id,
        name:
            entry.optionalString('name') ?? known?.name ?? entry.string('name'),
        baseUrl:
            entry.optionalFolderUrl('mp3_url') ??
            known?.baseUrl ??
            entry.folderUrl('mp3_url'),
        isGapless: isGapless,
        opusBaseUrl: entry.has('opus_url')
            ? entry.optionalFolderUrl('opus_url')
            : known?.opusBaseUrl,
        path: known?.path,
        hasGaplessAlternative:
            entry.optionalBool('gapless_alternative') ??
            known?.hasGaplessAlternative ??
            false,
        databaseName: entry.has('database')
            ? entry.optionalString('database')
            : known?.databaseName,
      );
      final hidden = entry.optionalBool('hidden') ?? false;
      final isNew = entry.optionalBool('new');
      reciters[id] = reciter;
      if (hidden) hiddenReciters.add(id);
      if (isNew == true) newIds.add(id);
      if (isNew == false) newIds.remove(id);
    });
    // In the bundled lists' order, then the catalog's additions in its order.
    final offered = [
      for (final r in reciters.values)
        if (!hiddenReciters.contains(r.id)) r,
    ];

    // --- Tafsiir ----------------------------------------------------------
    final perAyah = <int, PerAyahTafsirReciter>{
      for (final s in PerAyahTafsirReciters.bundled) s.reciter.id: s,
    };
    final timed = <int, TimedTafsirReciter>{
      for (final s in TimedTafsirReciters.bundled) s.reciter.id: s,
    };
    final hiddenSheikhs = <int>{};
    each('tafsir', (entry) {
      final id = entry.id;
      final kind = entry.string('kind');
      final hidden = entry.optionalBool('hidden') ?? false;
      if (id == TafsirReciterTable.abdiqaniCayniId) {
        // His timings ship in the app and are published file by file; the
        // catalog only numbers him.
        if (kind != 'files') throw const FormatException('must be "files"');
        return;
      }
      switch (kind) {
        case 'per_ayah':
          final known = perAyah[id];
          if (known == null && timed.containsKey(id)) {
            throw const FormatException('kind differs from this build');
          }
          perAyah[id] = PerAyahTafsirReciter(
            reciter: TafsirReciter(
              id: id,
              name:
                  entry.optionalString('name') ??
                  known?.reciter.name ??
                  entry.string('name'),
            ),
            legacyFolder: known?.legacyFolder,
            legacyId: known?.legacyId,
          );
        case 'timed':
          final known = timed[id];
          if (known == null && perAyah.containsKey(id)) {
            throw const FormatException('kind differs from this build');
          }
          final bytes =
              entry.optionalInt('lesson_bytes') ??
              known?.approxLessonBytes ??
              entry.integer('lesson_bytes');
          if (bytes <= 0) throw const FormatException('bad lesson_bytes');
          timed[id] = TimedTafsirReciter(
            reciter: TafsirReciter(
              id: id,
              name:
                  entry.optionalString('name') ??
                  known?.reciter.name ??
                  entry.string('name'),
            ),
            approxLessonBytes: bytes,
          );
        default:
          throw FormatException('unknown kind "$kind"');
      }
      if (hidden) hiddenSheikhs.add(id);
    });

    // --- Hadith -----------------------------------------------------------
    final hadith = Map<String, HadithAudioSource>.of(
      HadithAudioConfig.bundledSources,
    );
    final hadithBooks = [...hadith.keys];
    final hiddenBooks = <String>{};
    each('hadith', (entry) {
      final book = entry.string('book');
      if (!RegExp(r'^[a-z0-9-]+$').hasMatch(book)) {
        throw FormatException('bad book "$book"');
      }
      final index = hadithBooks.indexOf(book);
      if (index >= 0 && index + 1 != entry.id) {
        throw FormatException('"$book" is hadith ${index + 1} in this build');
      }
      if (index < 0 && entry.id <= HadithAudioConfig.bundledSources.length) {
        throw FormatException('id ${entry.id} is not free');
      }
      final known = hadith[book];
      final folder =
          entry.optionalString('folder') ??
          known?.folder ??
          entry.string('folder');
      if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(folder)) {
        throw FormatException('bad folder "$folder"');
      }
      final digits = entry.optionalInt('digits') ?? known?.digits ?? 4;
      if (digits < 1 || digits > 8) throw const FormatException('bad digits');
      final extension =
          entry.optionalString('ext') ?? known?.extension ?? 'mp3';
      if (!_audioExtensions.contains(extension)) {
        throw FormatException('bad ext "$extension"');
      }
      final Map<String, int>? fileNumbers;
      if (entry.has('file_map')) {
        final name = entry.optionalString('file_map');
        fileNumbers = name == null ? null : _fileMaps[name];
        if (name != null && fileNumbers == null) {
          throw FormatException('no file_map "$name" in this build');
        }
      } else {
        fileNumbers = known?.fileNumbers;
      }
      final prefix = entry.has('prefix')
          ? (entry._map['prefix'] is String
                ? entry._map['prefix']! as String
                : throw const FormatException('bad prefix'))
          : known?.prefix ?? '';
      if (!RegExp(r'^[A-Za-z0-9_-]*$').hasMatch(prefix)) {
        throw FormatException('bad prefix "$prefix"');
      }
      final hidden = entry.optionalBool('hidden') ?? false;
      hadith[book] = HadithAudioSource(
        folder,
        prefix: prefix,
        digits: digits,
        extension: extension,
        fileNumbers: fileNumbers,
      );
      if (index < 0) hadithBooks.add(book);
      if (hidden) hiddenBooks.add(book);
    });

    return AudioCatalog._(
      gapped: [
        for (final r in offered)
          if (!r.isGapless) r,
      ],
      gapless: [
        for (final r in offered)
          if (r.isGapless) r,
      ],
      newQuranIds: {
        for (final r in offered)
          if (newIds.contains(r.id)) r.id,
      },
      perAyahTafsir: [
        for (final s in perAyah.values)
          if (!hiddenSheikhs.contains(s.reciter.id)) s,
      ]..sort((a, b) => a.reciter.id.compareTo(b.reciter.id)),
      timedTafsir: [
        for (final s in timed.values)
          if (!hiddenSheikhs.contains(s.reciter.id)) s,
      ]..sort((a, b) => a.reciter.id.compareTo(b.reciter.id)),
      hadithSources: {
        for (final book in hadithBooks)
          if (!hiddenBooks.contains(book)) book: hadith[book]!,
      },
      arabicNames: arabic,
      skipped: skipped,
    );
  }

  /// This catalog's `quran`, `tafsir` and `hadith` sections, in the server
  /// file's layout — what `tool/audio_catalog/audio_catalog.json` holds for
  /// them (a test keeps the two in step).
  Map<String, Object?> toJson() {
    String? arabicOf(String name) {
      final names = reciterSearchNames(name).toList();
      return names.length > 1 ? names[1] : null;
    }

    final books = [...hadithSources.keys];
    return {
      'format': format,
      'quran': [
        for (final r in [
          ...gapped,
          ...gapless,
        ]..sort((a, b) => quranCatalogId(a.id).compareTo(quranCatalogId(b.id))))
          {
            'id': quranCatalogId(r.id),
            if (quranCatalogId(r.id) != r.id) 'legacy_id': r.id,
            'name': r.name,
            'name_ar': arabicOf(r.name),
            'kind': r.isGapless ? 'gapless' : 'gapped',
            'mp3_url': r.baseUrl,
            'opus_url': r.opusBaseUrl,
            'database': r.databaseName,
            'gapless_alternative': r.hasGaplessAlternative,
            'new': newQuranIds.contains(r.id),
          },
      ],
      'tafsir': [
        {
          'id': TafsirReciterTable.abdiqaniCayniId,
          'name': TafsirReciterTable.abdiqaniCayniName,
          'name_ar': arabicOf(TafsirReciterTable.abdiqaniCayniName),
          'kind': 'files',
        },
        for (final s in perAyahTafsir)
          {
            'id': s.reciter.id,
            'name': s.reciter.name,
            'name_ar': arabicOf(s.reciter.name),
            'kind': 'per_ayah',
          },
        for (final s in timedTafsir)
          {
            'id': s.reciter.id,
            'name': s.reciter.name,
            'name_ar': arabicOf(s.reciter.name),
            'kind': 'timed',
            'lesson_bytes': s.approxLessonBytes,
          },
      ]..sort((a, b) => (a['id']! as int).compareTo(b['id']! as int)),
      'hadith': [
        for (final (i, book) in books.indexed)
          {
            'id': i + 1,
            'book': book,
            'folder': hadithSources[book]!.folder,
            'prefix': hadithSources[book]!.prefix,
            'digits': hadithSources[book]!.digits,
            'ext': hadithSources[book]!.extension,
            'file_map': [
              for (final m in _fileMaps.entries)
                if (identical(m.value, hadithSources[book]!.fileNumbers)) m.key,
            ].firstOrNull,
          },
      ],
    };
  }
}

/// One catalog entry, read with the checks every section needs.
class _Entry {
  final Map<Object?, Object?> _map;

  _Entry(this._map);

  bool has(String key) => _map.containsKey(key);

  /// A positive whole number.
  int get id {
    final id = _map['id'];
    if (id is! int || id < 1) throw const FormatException('bad id');
    return id;
  }

  String string(String key) =>
      optionalString(key) ?? (throw FormatException('no $key'));

  String? optionalString(String key) {
    final value = _map[key];
    if (value == null) return null;
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('bad $key');
    }
    return value;
  }

  int integer(String key) =>
      optionalInt(key) ?? (throw FormatException('no $key'));

  int? optionalInt(String key) {
    final value = _map[key];
    if (value == null) return null;
    if (value is! int) throw FormatException('bad $key');
    return value;
  }

  bool? optionalBool(String key) {
    final value = _map[key];
    if (value == null) return null;
    if (value is! bool) throw FormatException('bad $key');
    return value;
  }

  String folderUrl(String key) =>
      optionalFolderUrl(key) ?? (throw FormatException('no $key'));

  /// An HTTPS folder URL — files are appended to it, so it ends in `/`.
  String? optionalFolderUrl(String key) {
    final value = optionalString(key);
    if (value == null) return null;
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        !value.endsWith('/')) {
      throw FormatException('bad $key "$value"');
    }
    return value;
  }
}
