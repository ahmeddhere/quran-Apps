import 'adkar.dart';

/// Adhkar al-Sabah and Adhkar al-Masaa — the two daily lists the Library's
/// Adhkar card opens (see `AdhkarCard`).
///
/// Neither list is stored anywhere of its own: both are cut, at runtime,
/// from the one Hisnul Muslim chapter the catalog already holds —
/// [sourceCategoryId], "أذكار الصباح والمساء", seeded from hisnmuslim.com
/// like the rest of the book. That chapter gives each dua once, in its
/// morning wording, with the evening wording only as a bracketed note
/// ("[وإذا أمسى قال: …]"). Splitting it into two lists the reader can say
/// straight through takes, per dua, the small curated overlay below:
///
/// * which list(s) it belongs to — the book itself marks 93–95 "إذا أصبح"
///   (morning) and 97 "إذا أمسى" (evening); every other dua is said at both;
/// * its evening wording, as the book's own note gives it (أصبحنا →
///   أمسينا, هذا اليوم → هذه الليلة, …) — kept as word swaps applied to the
///   catalog's text, so every other letter and mark stays as shipped — and
///   the matching English;
/// * dua 76 — the three Quls, three times — which the book lists but the
///   import lost; its text is the app's own Quran text (112–114);
/// * dua 83's repeat count, seven ("سَبْعَ مَرّاتٍ" in its own text), which
///   the import stored as one.
///
/// Everything else — the Arabic, English, counts and audio — is the
/// catalog's own, untouched.
enum AdhkarRoutine {
  morning,
  evening;

  /// The Hisnul Muslim chapter both lists come from.
  static const int sourceCategoryId = 27;

  /// Duas the Morning/Evening page prints in red, whole — 6, 7, 9 and 15 of
  /// the morning list's 23 (the same places in the evening list).
  static const Set<int> redDuas = {80, 81, 83, 89};

  /// Duas where only this part is printed in red — 13 of 23's repeat note.
  /// Exactly as the catalog spells it, marks included.
  static const Map<int, String> redPhrases = {
    // '(ثلاثَ مرَّاتٍ)' in code points: editors reorder the marks on ر.
    87: '(\u062B\u0644\u0627\u062B\u064E \u0645\u0631\u0651\u064E\u0627\u062A\u064D)',
  };

  /// The id the derived list goes by — kept negative so it can never
  /// collide with a hisnmuslim.com category id.
  int get categoryId => switch (this) {
    AdhkarRoutine.morning => -1,
    AdhkarRoutine.evening => -2,
  };

  String get arabicName => switch (this) {
    AdhkarRoutine.morning => 'أذكار الصباح',
    AdhkarRoutine.evening => 'أذكار المساء',
  };

  /// The routine for the time of day [now] falls in: morning from before
  /// Fajr to mid-afternoon, evening from around 'Asr through the night —
  /// the windows these adhkar are said in, without needing prayer times.
  static AdhkarRoutine forTime(DateTime now) => now.hour >= 3 && now.hour < 15
      ? AdhkarRoutine.morning
      : AdhkarRoutine.evening;

  /// This routine's list, cut from the [sourceCategoryId] chapter of
  /// [catalog] — or null when the catalog doesn't hold that chapter.
  AdkarCategory? from(List<AdkarCategory> catalog) {
    final source = catalog.where((c) => c.id == sourceCategoryId).firstOrNull;
    if (source == null) return null;
    final morning = this == AdhkarRoutine.morning;
    final skipped = morning ? _eveningOnly : _morningOnly;
    final hasQuls = source.items.any((d) => d.id == _muawwidhat.id);
    final items = <AdkarDhikr>[];
    for (final dhikr in source.items) {
      if (skipped.contains(dhikr.id)) continue;
      items.add(_variantOf(dhikr, morning: morning));
      // Restored right after Ayat al-Kursi, where the book has it.
      if (dhikr.id == 75 && !hasQuls) items.add(_muawwidhat);
    }
    return AdkarCategory(id: categoryId, name: arabicName, items: items);
  }

  static AdkarDhikr _variantOf(AdkarDhikr dhikr, {required bool morning}) {
    var text = _withoutEveningNote(dhikr.text);
    if (!morning) {
      for (final (from, to)
          in _eveningWording[dhikr.id] ?? const <(String, String)>[]) {
        text = text.replaceAll(from, to);
      }
    }
    // The book's "((…))" round every dua are dropped — on a page of nothing
    // but duas they only crowd it. Its "(ثلاثَ مرَّاتٍ)"-style counts keep
    // their single brackets, and the Qur'an keeps its ﴿…﴾.
    text = text.replaceAll('((', '').replaceAll('))', '');
    final translation =
        (morning ? _morningTranslation : _eveningTranslation)[dhikr.id] ??
        dhikr.translation;
    return AdkarDhikr(
      id: dhikr.id,
      text: text,
      count: _countFix[dhikr.id] ?? dhikr.count,
      translation: translation,
      transliteration: dhikr.transliteration,
      reference: dhikr.reference,
      audioFilename: dhikr.audioFilename,
    );
  }

  /// The "[وإذا أمسى قال: …]" notes, which only make sense while both
  /// wordings share one page.
  static final RegExp _eveningNote = RegExp(r'\s*\[\s*وإذا أمسى[^\]]*\]');

  static String _withoutEveningNote(String text) =>
      text.replaceAll(_eveningNote, '').trim();

  static const Set<int> _morningOnly = {93, 94, 95};
  static const Set<int> _eveningOnly = {97};

  static const Map<int, int> _countFix = {83: 7};

  static const AdkarDhikr _muawwidhat = AdkarDhikr(
    id: 76,
    text:
        'بِسْمِ اللَّهِ الرَّحْمَـٰنِ الرَّحِيمِ ﴿قُلْ هُوَ اللَّهُ أَحَدٌ (١) '
        'اللَّهُ الصَّمَدُ (٢) '
        'لَمْ يَلِدْ وَلَمْ يُولَدْ (٣) '
        'وَلَمْ يَكُن لَّهُ كُفُوًا أَحَدٌ (٤)﴾\n'
        'بِسْمِ اللَّهِ الرَّحْمَـٰنِ الرَّحِيمِ ﴿قُلْ أَعُوذُ بِرَبِّ الْفَلَقِ (١) '
        'مِن شَرِّ مَا خَلَقَ (٢) '
        'وَمِن شَرِّ غَاسِقٍ إِذَا وَقَبَ (٣) '
        'وَمِن شَرِّ النَّفَّاثَاتِ فِي الْعُقَدِ (٤) '
        'وَمِن شَرِّ حَاسِدٍ إِذَا حَسَدَ (٥)﴾\n'
        'بِسْمِ اللَّهِ الرَّحْمَـٰنِ الرَّحِيمِ ﴿قُلْ أَعُوذُ بِرَبِّ النَّاسِ (١) '
        'مَلِكِ النَّاسِ (٢) '
        'إِلَـٰهِ النَّاسِ (٣) '
        'مِن شَرِّ الْوَسْوَاسِ الْخَنَّاسِ (٤) '
        'الَّذِي يُوَسْوِسُ فِي صُدُورِ النَّاسِ (٥) '
        'مِنَ الْجِنَّةِ وَالنَّاسِ (٦)﴾\n'
        '(ثلاثَ مرَّاتٍ).',
    count: 3,
    translation:
        'Sūrat al-Ikhlāṣ, Sūrat al-Falaq and Sūrat an-Nās (Qur’an 112–114), '
        'each begun with “In the name of Allah, the Most Gracious, the Most '
        'Merciful”. (three times)',
    audioFilename: '76',
  );

  /// The evening wording, as the words to change in the morning text —
  /// so every other letter and mark stays exactly as the catalog has it.
  static const Map<int, List<(String, String)>> _eveningWording = {
    77: [
      ('أَصْبَحْنَا وَأَصْبَحَ', 'أَمْسَيْنَا وَأَمْسَى'),
      ('هَذَا الْيَوْمِ', 'هَذِهِ اللَّيْلَةِ'),
      ('بَعْدَهُ', 'بَعْدَهَا'),
    ],
    78: [
      (
        'بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا',
        'بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا',
      ),
      ('النُّشُورُ', 'الْمَصِيرُ'),
    ],
    80: [('أَصْبَحْتُ', 'أَمْسَيْتُ')],
    81: [('أَصْبَحَ', 'أَمْسَى')],
    89: [
      ('أَصْبَحْنَا وَأَصْبَحَ', 'أَمْسَيْنَا وَأَمْسَى'),
      ('هَذَا الْيَوْمِ:', 'هَذِهِ اللَّيْلَةِ: '),
      (
        'فَتْحَهُ، وَنَصْرَهُ، وَنورَهُ، وَبَرَكَتَهُ، وَهُدَاهُ',
        'فَتْحَهَا، وَنَصْرَهَا، وَنورَهَا، وَبَرَكَتَهَا، وَهُدَاهَا',
      ),
      ('مَا فِيهِ', 'مَا فِيهَا'),
      ('بَعْدَهُ', 'بَعْدَهَا'),
    ],
    90: [('أَصْبَحْنا', 'أَمْسَيْنَا')],
  };

  /// The catalog's English for these gives both wordings, or a note about
  /// the evening one, or (83) the wrong count; each list keeps only its own.
  static const Map<int, String> _morningTranslation = {
    78:
        '(O Allah, by Your leave we have reached the morning and by Your '
        'leave we have reached the evening, by Your leave we live and die and '
        'unto You is our resurrection.)',
    80:
        '(O Allah, verily I have reached the morning and call on You, the '
        'bearers of Your throne, Your angels, and all of Your creation to '
        'witness that You are Allah, none has the right to be worshipped '
        'except You, alone, without partner and that Muhammad is Your Servant '
        'and Messenger.) (four times)',
    81:
        '(O Allah, what blessing I or any of Your creation have risen upon, '
        'is from You alone, without partner, so for You is all praise and '
        'unto You all thanks.) (Whoever says this in the morning has indeed '
        'offered his day’s thanks.)',
    83: _hasbiyallahTranslation,
    89:
        '(We have reached the morning and at this very time all sovereignty '
        'belongs to Allah, Lord of the worlds. O Allah, I ask You for the '
        'good of this day, its triumphs and its victories, its light and its '
        'blessings and its guidance, and I take refuge in You from the evil '
        'of this day and the evil that follows it.)',
    90:
        '(We rise upon the fitrah of Islam, and the word of pure faith, and '
        'upon the religion of our Prophet Muhammad and the religion of our '
        'forefather Ibraheem, who was a Muslim and of true faith and was not '
        'of those who associate others with Allah.) (fitrah: the religion of '
        'Islam, the way of Ibraheem.)',
  };

  static const Map<int, String> _eveningTranslation = {
    77:
        '(We have reached the evening and at this very time unto Allah '
        'belongs all sovereignty, and all praise is for Allah. None has the '
        'right to be worshipped except Allah, alone, without any partner, to '
        'Him belong all sovereignty and praise and He is over all things '
        'omnipotent. My Lord, I ask You for the good of this night and the '
        'good of what follows it and I take refuge in You from the evil of '
        'this night and the evil of what follows it. My Lord, I take refuge '
        'in You from laziness and senility. My Lord, I take refuge in You '
        'from torment in the Fire and punishment in the grave.)',
    78:
        '(O Allah, by Your leave we have reached the evening and by Your '
        'leave we have reached the morning, by Your leave we live and die and '
        'unto You is our return.)',
    80:
        '(O Allah, verily I have reached the evening and call on You, the '
        'bearers of Your throne, Your angels, and all of Your creation to '
        'witness that You are Allah, none has the right to be worshipped '
        'except You, alone, without partner and that Muhammad is Your Servant '
        'and Messenger.) (four times)',
    81:
        '(O Allah, what blessing I or any of Your creation have reached the '
        'evening upon, is from You alone, without partner, so for You is all '
        'praise and unto You all thanks.) (Whoever says this in the evening '
        'has indeed offered his night’s thanks.)',
    83: _hasbiyallahTranslation,
    89:
        '(We have reached the evening and at this very time all sovereignty '
        'belongs to Allah, Lord of the worlds. O Allah, I ask You for the '
        'good of tonight, its triumphs and its victories, its light and its '
        'blessings and its guidance, and I take refuge in You from the evil '
        'of tonight and the evil that follows it.)',
    90:
        '(We have reached the evening upon the fitrah of Islam, and the word '
        'of pure faith, and upon the religion of our Prophet Muhammad and the '
        'religion of our forefather Ibraheem, who was a Muslim and of true '
        'faith and was not of those who associate others with Allah.) '
        '(fitrah: the religion of Islam, the way of Ibraheem.)',
  };

  static const String _hasbiyallahTranslation =
      '(Allah is Sufficient for me, none has the right to be worshipped '
      'except Him, upon Him I rely and He is Lord of the exalted throne.) '
      '(seven times)';
}
