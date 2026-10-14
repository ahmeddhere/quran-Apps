// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Quran';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonCancelUpper => 'CANCEL';

  @override
  String get commonSave => 'Save';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonRemove => 'Remove';

  @override
  String get commonClose => 'Close';

  @override
  String get commonSearch => 'Search';

  @override
  String get commonClear => 'Clear';

  @override
  String get commonTryAgain => 'Try again';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonOk => 'OK';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonRename => 'Rename';

  @override
  String get commonRestart => 'Restart';

  @override
  String get commonReset => 'Reset';

  @override
  String get commonUndo => 'Undo';

  @override
  String get commonClearAll => 'Clear all';

  @override
  String get commonNext => 'Next';

  @override
  String get commonGo => 'Go';

  @override
  String get commonMore => 'More';

  @override
  String get commonToday => 'Today';

  @override
  String get commonSettings => 'Settings';

  @override
  String get commonPlay => 'Play';

  @override
  String get commonPause => 'Pause';

  @override
  String get commonResume => 'Resume';

  @override
  String get commonStop => 'Stop';

  @override
  String get commonPreparing => 'Preparing…';

  @override
  String get commonNote => 'Note';

  @override
  String get commonTag => 'Tag';

  @override
  String get commonTags => 'Tags';

  @override
  String get commonNewTag => 'New Tag';

  @override
  String get commonShare => 'Share';

  @override
  String get commonCopy => 'Copy';

  @override
  String get commonDownloaded => 'Downloaded';

  @override
  String get commonComingSoon =>
      'We\'re working on this feature. Check back soon.';

  @override
  String get commonPage => 'Page';

  @override
  String commonPageNumber(int page) {
    return 'Page $page';
  }

  @override
  String get commonSurah => 'Surah';

  @override
  String commonSurahTitle(String name) {
    return 'Surah $name';
  }

  @override
  String commonJuzNumber(int number) {
    return 'Juz\' $number';
  }

  @override
  String commonJuzPlain(int number) {
    return 'Juz $number';
  }

  @override
  String commonAyahNumber(int number) {
    return 'Ayah $number';
  }

  @override
  String get commonMakki => 'Makki';

  @override
  String get commonMadani => 'Madani';

  @override
  String get commonHadith => 'Hadith';

  @override
  String get commonSessions => 'Sessions';

  @override
  String get commonNewSession => 'New session';

  @override
  String get commonNoReadingSessions => 'No reading sessions yet';

  @override
  String get commonNoReadingSessionsHint =>
      'Create one to keep a separate reading position for daily reading, memorisation review, or study.';

  @override
  String commonCouldNotSaveTag(String name) {
    return 'Couldn\'t save \"$name\". Try again.';
  }

  @override
  String get commonNoTagsYet => 'No tags yet — create one below.';

  @override
  String get commonTranslation => 'Translation';

  @override
  String get commonShowTranslation => 'Show translation';

  @override
  String get commonHideTranslation => 'Hide translation';

  @override
  String get commonSearchLanguageOrTranslator =>
      'Search language or translator';

  @override
  String commonNoTranslationsMatch(String query) {
    return 'No translations match \"$query\".';
  }

  @override
  String get commonCantLoadTranslations =>
      'Can\'t load the list of translations.\nCheck your connection and try again.';

  @override
  String commonRightToLeft(String language) {
    return '$language  ·  right-to-left';
  }

  @override
  String get commonJustNow => 'just now';

  @override
  String get commonJustNowCapital => 'Just now';

  @override
  String commonMinutesAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String commonHoursAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String commonDaysAgo(int days) {
    return '${days}d ago';
  }

  @override
  String commonWeeksAgo(int weeks) {
    return '${weeks}w ago';
  }

  @override
  String commonMonthsAgo(int months) {
    return '${months}mo ago';
  }

  @override
  String commonYearsAgo(int years) {
    return '${years}y ago';
  }

  @override
  String get audioDownloadFailed =>
      'Couldn\'t download the audio — check your connection and try again.';

  @override
  String get audioPlaybackFailed => 'Something went wrong playing this audio.';

  @override
  String audioInsufficientStorage(String needed, String available) {
    return 'Not enough storage to download this audio: needs $needed, only $available free.';
  }

  @override
  String get khatmaReminderTitle => 'Haven\'t read your Khatma today';

  @override
  String get khatmaReminderBody =>
      'Pick up your Mushaf before the day is over.';

  @override
  String get khatmaReminderChannelName => 'Khatma reminder';

  @override
  String get khatmaReminderChannelDescription =>
      'Reminds you when you haven\'t read your Khatma yet today';

  @override
  String get settingsSectionDisplay => 'Display';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get settingsLanguageSubtitle =>
      'The language of the app\'s menus and buttons';

  @override
  String get settingsDarkMode => 'Dark Mode';

  @override
  String get settingsDarkModeSubtitle => 'Invert the page for low light';

  @override
  String get settingsSectionDownloadOptions => 'Download Options';

  @override
  String get settingsStreaming => 'Streaming';

  @override
  String get settingsStreamingSubtitle => 'Stream audio instead of downloading';

  @override
  String get settingsDownloadAmount => 'Download amount';

  @override
  String get settingsDownloadAmountSubtitle =>
      'Preferred download amount for non-gapless audio';

  @override
  String get audioManagerTitle => 'Audio Manager';

  @override
  String get settingsAudioManagerSubtitle =>
      'Download or delete recitations and Tafsiir';

  @override
  String get settingsSectionReadingPreferences => 'Reading Preferences';

  @override
  String get settingsPageTypeExperimental => 'Page Type (experimental)';

  @override
  String get settingsPageTypeSubtitle => 'Select the type of reading pages';

  @override
  String get settingsPageType => 'Page Type';

  @override
  String get settingsKhatmaScrolling => 'Khatma (Scrolling)';

  @override
  String get settingsKhatmaScrollingSubtitle =>
      'The unit the reader moves through';

  @override
  String get settingsNotify => 'Notify';

  @override
  String get settingsNotifySubtitle => 'Remind me if I haven\'t read my Khatma';

  @override
  String get settingsReminderTime => 'Reminder time';

  @override
  String get settingsReminderTimeSubtitle =>
      'When to remind you, if you haven\'t read';

  @override
  String get settingsShowPageInfo => 'Show page info';

  @override
  String get settingsShowPageInfoSubtitle =>
      'Overlay page number, Surah name, and Juz\' number while reading';

  @override
  String get settingsDisplayMarkerPopups => 'Display marker popups';

  @override
  String get settingsDisplayMarkerPopupsSubtitle =>
      'Display popup on reaching juz\', hizb, etc.';

  @override
  String get settingsHighlightBookmarks => 'Highlight bookmarks';

  @override
  String get settingsHighlightBookmarksSubtitle =>
      'Highlight bookmarked ayahs while reading';

  @override
  String get settingsVolumeKeyNavigation => 'Volume key navigation';

  @override
  String get settingsVolumeKeyNavigationSubtitle =>
      'Navigate between pages using volume keys';

  @override
  String get settingsSectionSubacOptions => 'Subac AI Options';

  @override
  String get settingsSubacRange => 'Range';

  @override
  String get settingsSubacRangeSubtitle => 'Preselected when Subac AI opens';

  @override
  String get settingsSubacStartFrom => 'Start from';

  @override
  String get settingsSubacStartFromSubtitle => 'Where a session begins';

  @override
  String get settingsSubacFirstReciter => 'First reciter';

  @override
  String get settingsSubacFirstReciterSubtitle => 'Who takes the first verse';

  @override
  String get settingsSubacFirstReciterDialog => 'Subac AI first reciter';

  @override
  String get settingsSubacReview => 'Review after your turn';

  @override
  String get settingsSubacReviewSubtitle => 'Reveal the verse you read for 5s';

  @override
  String get settingsSubacAi => 'AI listening';

  @override
  String get settingsSubacAiSubtitle =>
      'Hears your turn and shows each word you say right';

  @override
  String get settingsSubacRules => 'How Subac AI works';

  @override
  String get settingsSubacRulesSubtitle => 'The rules, in a few lines';

  @override
  String get subacRulesTitle => 'How Subac AI works';

  @override
  String get subacRulesGotIt => 'Got it';

  @override
  String get subacRuleListen => 'Listen to the reciter say one ayah.';

  @override
  String get subacRuleRecite =>
      'Then say the next ayah from memory. The phone listens.';

  @override
  String get subacRuleRight => 'Each word you say right appears in green.';

  @override
  String get subacRuleWrong =>
      'A wrong, missed or close word stays hidden, with a red or yellow cover.';

  @override
  String get subacRuleAgain =>
      'Then say the ayah again to fix the covered words.';

  @override
  String get subacRuleHint =>
      'Still wrong after two tries? The word is shown as a hint, and you try once more.';

  @override
  String get subacSayAgain => 'Say it again';

  @override
  String subacStatsSummary(int good, int fixed, int hinted) {
    return '$good right, $fixed fixed on a second try, $hinted needed a hint';
  }

  @override
  String get subacGettingReady => 'Getting ready';

  @override
  String get subacWhoReciter => 'Reciter';

  @override
  String get subacWhoYou => 'You';

  @override
  String get scrollingModeThuluth => 'Thuluth';

  @override
  String get scrollingModeJalad => 'Jalad';

  @override
  String get scrollingModeSedexJuz => 'Sedex Juz';

  @override
  String get scrollingModeLabaJuz => 'Laba Juz';

  @override
  String get scrollingModeJuz => 'Juz\'';

  @override
  String get scrollingModeXisbi => 'Xisbi';

  @override
  String get scrollingModeThuluthDescription =>
      'The Quran split into three equal parts';

  @override
  String get scrollingModeJaladDescription =>
      'Seven bound volumes, one for each day of the week';

  @override
  String get scrollingModeSedexJuzDescription =>
      'Ten groups of three Juz\' each';

  @override
  String get scrollingModeLabaJuzDescription =>
      'Fifteen groups of two Juz\' each';

  @override
  String get scrollingModeJuzDescription => 'Thirty equal parts of the Quran';

  @override
  String get scrollingModeXisbiDescription => 'Sixty parts, two to a Juz\'';

  @override
  String scrollingModeNext(String unit) {
    return 'Next $unit';
  }

  @override
  String get downloadAmountPage => 'Page';

  @override
  String get downloadAmountSurahs => 'Surahs';

  @override
  String get downloadAmountJuz => 'Juz\'';

  @override
  String get mushafPageTypeStandard => 'Standard';

  @override
  String get subacRangePage => 'Page';

  @override
  String get subacRangeSurah => 'Surah';

  @override
  String get subacRangeJuz => 'Juz';

  @override
  String get subacStartCurrentPage => 'Current page';

  @override
  String get subacStartSelectedRange => 'Selected range';

  @override
  String get subacReviewFiveSeconds => 'Review for 5 seconds';

  @override
  String get subacReviewSkip => 'Skip review';

  @override
  String get subacReviewFiveSecondsShort => 'Review 5s';

  @override
  String get subacReviewSkipShort => 'Skip';

  @override
  String indexSurahSubtitle(int count, String type) {
    return 'verse $count - $type';
  }

  @override
  String get adkarTitle => 'Adkar';

  @override
  String get adkarAllDhikr => 'All Dhikr';

  @override
  String get adkarFavorites => 'Favorites';

  @override
  String adkarDuasCount(int count) {
    return '$count duas';
  }

  @override
  String get adkarNoFavorites => 'No favorites yet';

  @override
  String get adkarNoFavoritesHint => 'Tap the star on any Dua to save it here.';

  @override
  String get adkarSearchHint => 'Search Adkar';

  @override
  String get adkarNoResults => 'No duas found';

  @override
  String get adkarBack5Seconds => 'Back 5 seconds';

  @override
  String get adkarFavorite => 'Favorite';

  @override
  String get adkarUnfavorite => 'Unfavorite';

  @override
  String get adkarRestartDuaQuestion => 'Restart this Dua?';

  @override
  String adkarRestartDuaBody(String name) {
    return 'This clears every dhikr\'s count in \"$name\".';
  }

  @override
  String get adkarFavoriteThisDua => 'Favorite this Dua';

  @override
  String get adkarShareThisDhikr => 'Share this dhikr';

  @override
  String adkarDhikrPosition(int index, int total) {
    return 'Dhikr $index of $total';
  }

  @override
  String get adkarRestartDua => 'Restart this Dua';

  @override
  String get commonDecreaseTextSize => 'Decrease text size';

  @override
  String get commonIncreaseTextSize => 'Increase text size';

  @override
  String get adkarResetDhikr => 'Reset this dhikr';

  @override
  String audioSurahsDownloaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count surahs downloaded',
      one: '$count surah downloaded',
    );
    return '$_temp0';
  }

  @override
  String get audioDownloadAllSurahs => 'Download all surahs';

  @override
  String audioDownloadingPercent(int percent) {
    return 'Downloading… $percent%';
  }

  @override
  String get audioAllSurahsDownloaded => 'All surahs downloaded';

  @override
  String get audioDownloadDatabase => 'Download database';

  @override
  String get audioDatabase => 'Audio Database';

  @override
  String get audioDeleteSurah => 'Delete surah';

  @override
  String get audioDownloadSurah => 'Download surah';

  @override
  String get audioPreviousAyah => 'Previous ayah';

  @override
  String get audioNextAyah => 'Next ayah';

  @override
  String get audioRepeatInfinite => 'Repeat ayah (∞) — tap for 1×';

  @override
  String audioRepeatCount(int count, String nextCount) {
    return 'Repeat ayah ($count×) — tap for $nextCount';
  }

  @override
  String get audioRepeatOff => 'Repeat ayah — tap for 2×';

  @override
  String get audioAyahRange => 'Ayah range';

  @override
  String get audioRangeFrom => 'From';

  @override
  String get audioRangeTo => 'To';

  @override
  String get audioRangeApply => 'Play range';

  @override
  String get audioRangeSetRepeat => 'Repeat range';

  @override
  String get audioRangeEachRepeat => 'Repeat ayah';

  @override
  String get audioRangeSpeed => 'Speed';

  @override
  String get audioRangeOnly => 'Only play the above verses';

  @override
  String get subacResume => 'Resume Subac AI';

  @override
  String get subacPause => 'Pause Subac AI';

  @override
  String get audioSelectReciter => 'Select a reciter';

  @override
  String get audioSelectReciterTitle => 'Select a Reciter';

  @override
  String audioDownloadingProgress(int completed, int total) {
    return 'Downloading $completed/$total';
  }

  @override
  String get audioTapToChooseReciter => 'Tap to choose a reciter';

  @override
  String get audioPlaying => 'Playing';

  @override
  String get audioPaused => 'Paused';

  @override
  String get audioReadyToPlay => 'Ready to play';

  @override
  String get subacStatusPaused => 'Subac AI paused';

  @override
  String get subacStatusListen => 'Subac AI — listen';

  @override
  String get subacStatusYourTurn => 'Subac AI — your turn';

  @override
  String get subacStatusReview => 'Subac AI — review';

  @override
  String get subacStatusComplete => 'Subac AI complete';

  @override
  String get subacName => 'Subac AI';

  @override
  String get audioAllReciters => 'All reciters';

  @override
  String get audioNotDownloaded => 'Not downloaded';

  @override
  String tafsirNotAvailableYet(int surah, int ayah) {
    return 'Tafsiir for $surah:$ayah is not available yet.';
  }

  @override
  String get tafsirNoInternet =>
      'No internet connection. Connect and tap Tafsiir again.';

  @override
  String get tafsirTooSlow =>
      'The internet connection is too slow. Try again on a better one.';

  @override
  String get tafsirServerUnavailable =>
      'The Tafsiir server is not responding. Try again later.';

  @override
  String get tafsirNotOnServer =>
      'This Tafsiir audio is not on the server yet.';

  @override
  String get tafsirInterrupted =>
      'The download was interrupted. Tap Tafsiir to try again.';

  @override
  String get tafsirNoSpace =>
      'Not enough storage on your phone. Each Tafsiir part needs about 60 MB.';

  @override
  String get tafsirDownloadFailed =>
      'Could not download the Tafsiir audio. Try again.';

  @override
  String get tafsirNotInBuild => 'Tafsiir audio is not available in this build';

  @override
  String get bookmarkSaveFailed =>
      'Couldn\'t save this bookmark. Please try again.';

  @override
  String get bookmarkRemoveFailed =>
      'Couldn\'t remove this bookmark. Please try again.';

  @override
  String get bookmarkClearFailed =>
      'Couldn\'t clear your bookmarks. Please try again.';

  @override
  String get bookmarkRestoreFailed =>
      'Couldn\'t restore your bookmarks. Please try again.';

  @override
  String get sessionCreateFailed =>
      'Couldn\'t create this session. Please try again.';

  @override
  String get sessionSwitchFailed =>
      'Couldn\'t switch reading sessions. Please try again.';

  @override
  String get sessionRenameFailed =>
      'Couldn\'t rename this session. Please try again.';

  @override
  String get sessionDeleteFailed =>
      'Couldn\'t delete this session. Please try again.';

  @override
  String get tagSaveFailed => 'Couldn\'t save this tag. Please try again.';

  @override
  String get tagDeleteFailed => 'Couldn\'t delete this tag. Please try again.';

  @override
  String get tagsClearAllBookmarksQuestion => 'Clear all bookmarks?';

  @override
  String tagsClearAllBookmarksBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'This removes $count bookmarks from every Surah. You can undo it straight after.',
      one:
          'This removes 1 bookmark from every Surah. You can undo it straight after.',
    );
    return '$_temp0';
  }

  @override
  String tagsClearedBookmarks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cleared $count bookmarks',
      one: 'Cleared 1 bookmark',
    );
    return '$_temp0';
  }

  @override
  String tagsDeleteTagQuestion(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get tagsDeleteTagBody =>
      'This removes the tag and every ayah link saved under it. Your bookmarks are not affected.';

  @override
  String get tagsNothingSaved => 'Nothing saved yet';

  @override
  String get tagsNothingSavedHint =>
      'Bookmark a page from the reader, or long-press an ayah and tag it, and it will show up here.';

  @override
  String get tagsLastPage => 'Last page';

  @override
  String get tagsAyahBookmarks => 'Ayah Bookmarks';

  @override
  String get tagsEnterName => 'Enter a name';

  @override
  String get tagsName => 'Name';

  @override
  String get tagsNoAyahsYet => 'No ayahs yet';

  @override
  String tagsAyahCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ayahs',
      one: '1 ayah',
    );
    return '$_temp0';
  }

  @override
  String get tagsNoAyahsTagged => 'No ayahs tagged yet.';

  @override
  String get tagsDeleteTag => 'Delete tag';

  @override
  String tagsAyahTitle(String surah, int number) {
    return '$surah — Ayah $number';
  }

  @override
  String tagsPageAndAge(int page, String age) {
    return 'Page $page · $age';
  }

  @override
  String get tagsRemoveTag => 'Remove tag';

  @override
  String bookmarkAyahJuzAge(int ayah, int juz, String age) {
    return 'Ayah $ayah · Juz\' $juz · $age';
  }

  @override
  String get bookmarkRemove => 'Remove bookmark';

  @override
  String get sessionsRenameSession => 'Rename session';

  @override
  String get sessionsTitleHint => 'e.g. Daily Juz\'';

  @override
  String sessionsKindTitle(String kind) {
    return '$kind sessions';
  }

  @override
  String sessionsNewKindSession(String kind) {
    return 'New $kind session';
  }

  @override
  String get sessionsActive => 'Active';

  @override
  String get sessionsHadithUnavailable => 'Hadith unavailable';

  @override
  String get hadithEmptyChapterTitle => 'No hadiths here yet';

  @override
  String get hadithEmptyChapterBody =>
      'This chapter\'s hadiths aren\'t included in the current data.';

  @override
  String get hadithMyFiles => 'My files';

  @override
  String get hadithNoSavedFiles => 'No saved files yet';

  @override
  String get hadithNoSavedFilesHint =>
      'Save hadiths into folders from the reader menu.';

  @override
  String get hadithNoLongerAvailable => 'This hadith is no longer available';

  @override
  String get commonCopied => 'Copied';

  @override
  String get commonFeatureNotAvailable => 'This feature is not available yet';

  @override
  String get hadithTableOfContents => 'Table of contents';

  @override
  String get hadithBaabList => 'Chapters (Baab)';

  @override
  String get hadithBeforeFirstBaab => 'Before the first chapter';

  @override
  String get hadithBaabHeadingOnly => 'Heading only — no hadith';

  @override
  String get hadithGoToNumber => 'Go to hadith number';

  @override
  String hadithSearchInBookHint(String book) {
    return 'Search in $book';
  }

  @override
  String get commonNoResults => 'No results';

  @override
  String get hadithNoResultsHint =>
      'Try another word, or the hadith number directly.';

  @override
  String get hadithNavHome => 'Home';

  @override
  String get hadithNavBooks => 'Books';

  @override
  String get hadithNavSearch => 'Search';

  @override
  String get hadithNavHomeSemantic => 'The Nine Books';

  @override
  String get hadithNavBooksSemantic => 'Chapters of this book';

  @override
  String get hadithNavSearchSemantic => 'Search the hadith collections';

  @override
  String get hadithNavSessionsSemantic => 'Reading sessions';

  @override
  String get hadithNavMoreSemantic => 'More reading actions';

  @override
  String get hadithSearchInThisBook => 'Search in this book';

  @override
  String get hadithCopyTakhrij => 'Copy the scholarly citation';

  @override
  String get hadithShare => 'Share the hadith';

  @override
  String get hadithCreateFolder => 'Create a new folder';

  @override
  String get hadithNoNarratorInfo => 'No biography available for this narrator';

  @override
  String get hadithNoNarratorInfoBody =>
      'Narrator biographies aren\'t included in the current data.';

  @override
  String get hadithListen => 'Listen';

  @override
  String get hadithListenTooltip => 'Listen to this hadith';

  @override
  String get hadithMeaning => 'Meaning';

  @override
  String get hadithMeaningTooltip => 'Listen to the meaning';

  @override
  String get hadithTranslate => 'Translate';

  @override
  String get hadithTranslateTooltip => 'Translate this hadith';

  @override
  String get hadithNoteTooltip => 'Add a note on this hadith';

  @override
  String get hadithTagTooltip => 'Tag this hadith';

  @override
  String get hadithSearchHint => 'Search Hadith (Arabic, English or number)';

  @override
  String get hadithSearchTitle => 'Search';

  @override
  String get hadithSearchTabHadith => 'Hadith';

  @override
  String get hadithSearchTabNarrators => 'Narrators';

  @override
  String get hadithSearchTabBaabs => 'Chapters';

  @override
  String get hadithSearchButton => 'Search';

  @override
  String get hadithSearchFieldHint => 'Type a search word';

  @override
  String get hadithSearchIntroHadithTitle => 'Search by hadith';

  @override
  String get hadithSearchIntroHadithBody =>
      'Type a hadith, part of one, or its number to see the hadiths that match';

  @override
  String get hadithSearchIntroNarratorsTitle => 'Search by narrator';

  @override
  String get hadithSearchIntroNarratorsBody =>
      'Type a narrator\'s name to see the hadiths whose chain includes them';

  @override
  String get hadithSearchIntroBaabsTitle => 'Search chapters';

  @override
  String get hadithSearchIntroBaabsBody =>
      'Type a word from a chapter (Baab) title to see the chapters that match';

  @override
  String get hadithSearchNoBaabs => 'No chapter found';

  @override
  String get hadithNotFound => 'No hadith found';

  @override
  String get hadithNotFoundWords =>
      'Try different words, in Arabic or English.';

  @override
  String get hadithNotFoundNumber =>
      'No hadith carries that number. Try another.';

  @override
  String hadithNarratedBy(String narrator) {
    return 'Narrated $narrator';
  }

  @override
  String get hadithNoTranslation => 'No translation available';

  @override
  String get hadithNoTranslationBody =>
      'This hadith has no bundled English translation on this device.';

  @override
  String get hadithNumberNotInBook =>
      'There\'s no hadith with that number in this book';

  @override
  String hadithNumberNotInBookRange(String range) {
    return 'There\'s no hadith with that number in this book ($range)';
  }

  @override
  String get hadithNumberLabel => 'Hadith number';

  @override
  String hadithNumberRangeHint(String range) {
    return 'Hadith number ($range)';
  }

  @override
  String get hijriMonth1 => 'Muharram';

  @override
  String get hijriMonth2 => 'Safar';

  @override
  String get hijriMonth3 => 'Rabi\' al-Awwal';

  @override
  String get hijriMonth4 => 'Rabi\' al-Thani';

  @override
  String get hijriMonth5 => 'Jumada al-Awwal';

  @override
  String get hijriMonth6 => 'Jumada al-Thani';

  @override
  String get hijriMonth7 => 'Rajab';

  @override
  String get hijriMonth8 => 'Sha\'ban';

  @override
  String get hijriMonth9 => 'Ramadan';

  @override
  String get hijriMonth10 => 'Shawwal';

  @override
  String get hijriMonth11 => 'Dhu al-Qi\'dah';

  @override
  String get hijriMonth12 => 'Dhu al-Hijjah';

  @override
  String get gregorianMonth1 => 'January';

  @override
  String get gregorianMonth2 => 'February';

  @override
  String get gregorianMonth3 => 'March';

  @override
  String get gregorianMonth4 => 'April';

  @override
  String get gregorianMonth5 => 'May';

  @override
  String get gregorianMonth6 => 'June';

  @override
  String get gregorianMonth7 => 'July';

  @override
  String get gregorianMonth8 => 'August';

  @override
  String get gregorianMonth9 => 'September';

  @override
  String get gregorianMonth10 => 'October';

  @override
  String get gregorianMonth11 => 'November';

  @override
  String get gregorianMonth12 => 'December';

  @override
  String get weekday1 => 'Monday';

  @override
  String get weekdayShort1 => 'Mon';

  @override
  String get weekday2 => 'Tuesday';

  @override
  String get weekdayShort2 => 'Tue';

  @override
  String get weekday3 => 'Wednesday';

  @override
  String get weekdayShort3 => 'Wed';

  @override
  String get weekday4 => 'Thursday';

  @override
  String get weekdayShort4 => 'Thu';

  @override
  String get weekday5 => 'Friday';

  @override
  String get weekdayShort5 => 'Fri';

  @override
  String get weekday6 => 'Saturday';

  @override
  String get weekdayShort6 => 'Sat';

  @override
  String get weekday7 => 'Sunday';

  @override
  String get weekdayShort7 => 'Sun';

  @override
  String get eventIslamicNewYear => 'Islamic New Year';

  @override
  String get eventIslamicNewYearDescription =>
      'The first day of Muharram, the start of the Hijri year.';

  @override
  String get eventAshura => 'Ashura';

  @override
  String get eventAshuraDescription =>
      'The 10th of Muharram, observed with fasting.';

  @override
  String get eventMawlid => 'Mawlid al-Nabi';

  @override
  String get eventMawlidDescription =>
      'The traditional date for the Prophet\'s ﷺ birth.';

  @override
  String get eventRamadanStart => 'Start of Ramadan';

  @override
  String get eventRamadanStartDescription =>
      'The first day of the fasting month.';

  @override
  String get eventLaylatAlQadr => 'Laylat al-Qadr (commonly observed)';

  @override
  String get eventLaylatAlQadrDescription =>
      'The Night of Decree — most commonly observed on the 27th of Ramadan, though it falls on one of the last ten odd nights and is not fixed to any single date.';

  @override
  String get eventEidAlFitr => 'Eid al-Fitr';

  @override
  String get eventEidAlFitrDescription =>
      'The festival marking the end of Ramadan.';

  @override
  String get eventHajjSeason => 'Hajj Season';

  @override
  String get eventHajjSeasonDescription =>
      'The days of the Hajj pilgrimage rites.';

  @override
  String get eventDayOfArafah => 'Day of Arafah';

  @override
  String get eventDayOfArafahDescription =>
      'The 9th of Dhu al-Hijjah, the day of Hajj\'s central rite.';

  @override
  String get eventEidAlAdha => 'Eid al-Adha';

  @override
  String get eventEidAlAdhaDescription =>
      'The festival of sacrifice, on the 10th of Dhu al-Hijjah.';

  @override
  String get calendarTitle => 'Hijri Calendar';

  @override
  String calendarHijriDate(int day, String month, int year) {
    return '$day $month $year AH';
  }

  @override
  String calendarGregorianDate(String month, int day, int year) {
    return '$month $day, $year';
  }

  @override
  String calendarGregorianRangeSameMonth(
    String month,
    int startDay,
    int endDay,
    int year,
  ) {
    return '$month $startDay–$endDay, $year';
  }

  @override
  String calendarGregorianRangeCrossMonth(
    String startMonth,
    int startDay,
    String endMonth,
    int endDay,
    int year,
  ) {
    return '$startMonth $startDay – $endMonth $endDay, $year';
  }

  @override
  String calendarMonthYear(String month, int year) {
    return '$month $year';
  }

  @override
  String calendarWeekdayDate(String weekday, String date) {
    return '$weekday, $date';
  }

  @override
  String calendarEventDates(String hijri, String gregorian) {
    return '$hijri · $gregorian';
  }

  @override
  String calendarInDays(int count) {
    return 'in $count d';
  }

  @override
  String get calendarDisclaimer =>
      'Dates are calculated using the tabular Islamic calendar, not confirmed moon sightings. Local announcements (e.g. for Ramadan or Eid) may fall a day earlier or later.';

  @override
  String get calendarUpcoming => 'Upcoming';

  @override
  String get calendarPreviousMonth => 'Previous month';

  @override
  String get calendarNextMonth => 'Next month';

  @override
  String get calendarNoteHint => 'Add a personal reminder for this day…';

  @override
  String get qiblaTitle => 'Qibla Direction';

  @override
  String get qiblaServiceOffTitle => 'Location services are off';

  @override
  String get qiblaServiceOffBody =>
      'Turn on location in your device settings so the compass can work out the Qibla direction from where you are.';

  @override
  String get qiblaOpenLocationSettings => 'Open location settings';

  @override
  String get qiblaPermissionNeededTitle => 'Location permission needed';

  @override
  String get qiblaPermissionNeededBody =>
      'The Qibla compass needs your location once to work out the Kaaba\'s direction from here. Nothing is sent anywhere else — the calculation happens entirely on this device.';

  @override
  String get qiblaAllowLocation => 'Allow location access';

  @override
  String get qiblaPermissionDeniedTitle => 'Location permission denied';

  @override
  String get qiblaPermissionDeniedBody =>
      'Location access was turned off for this app. Enable it in Settings to use the Qibla compass.';

  @override
  String get qiblaOpenAppSettings => 'Open app settings';

  @override
  String get qiblaNoPositionTitle => 'Couldn\'t get your location';

  @override
  String get qiblaNoPositionBody =>
      'Make sure you have a clear view of the sky (or are near a window) and try again.';

  @override
  String get qiblaFindingLocation => 'Finding your location…';

  @override
  String get qiblaLabel => 'Qibla';

  @override
  String get qiblaHeading => 'Heading';

  @override
  String get qiblaDistance => 'Distance';

  @override
  String qiblaDistanceKm(String distance) {
    return '$distance km';
  }

  @override
  String qiblaNoCompass(int degrees) {
    return 'This device has no compass sensor. Face north, then turn $degrees° clockwise to face the Kaaba.';
  }

  @override
  String get qiblaCalibrate =>
      'Compass accuracy is low. Move your phone in a figure-8 motion, away from metal or magnets, to calibrate it.';

  @override
  String get qiblaFacing => 'You\'re facing the Qibla';

  @override
  String get qiblaTurnAround => 'Turn around';

  @override
  String get qiblaTurnRight => 'Turn right';

  @override
  String get qiblaTurnLeft => 'Turn left';

  @override
  String get tasbihTitle => 'Tasbih';

  @override
  String get tasbihChooseDhikr => 'Choose dhikr';

  @override
  String get tasbihLoops => 'Loops';

  @override
  String get tasbihTotalCount => 'Total count';

  @override
  String get tasbihVibrate => 'Vibrate';

  @override
  String get tasbihSound => 'Sound';

  @override
  String get tasbihHint => 'Tap the circle to count · hold to undo';

  @override
  String tasbihLoopComplete(String dhikr, int target) {
    return '$dhikr × $target complete';
  }

  @override
  String get tasbihResetQuestion => 'Reset count?';

  @override
  String tasbihResetBody(String dhikr) {
    return 'This clears the count and loops for $dhikr.';
  }

  @override
  String tasbihTarget(int target) {
    return 'Target $target';
  }

  @override
  String get tasbihAddCustom => 'Add custom dhikr';

  @override
  String get tasbihVibrateOnTap => 'Vibrate on tap';

  @override
  String get tasbihSoundOnTap => 'Sound on tap';

  @override
  String get tasbihTargetForDhikr => 'Target for this dhikr';

  @override
  String get tasbihPhrase => 'Phrase';

  @override
  String get tasbihArabicOptional => 'Arabic (optional)';

  @override
  String get tasbihTargetCount => 'Target count';

  @override
  String tasbihOfTarget(int target) {
    return 'of $target';
  }

  @override
  String get toolsTitle => 'Tools';

  @override
  String get toolsQuickActions => 'Quick Actions';

  @override
  String get toolsOn => 'On';

  @override
  String get libraryTitle => 'Library';

  @override
  String get libraryLessons => 'Lessons';

  @override
  String get libraryLectures => 'Lectures';

  @override
  String get libraryTools => 'Tools';

  @override
  String get dailyReminderTitle => 'Today\'s Reminder';

  @override
  String get dailyReminderDua => 'Dua';

  @override
  String get fiqhTitle => 'Fiqh al-Shafi\'i';

  @override
  String get fiqhNavLabel => 'Fiqh';

  @override
  String get fiqhChooseLevel => 'Choose a level';

  @override
  String fiqhLevelNumber(int number) {
    return 'Level $number';
  }

  @override
  String get fiqhLevel1Name => 'Beginners\' Stage';

  @override
  String get fiqhLevel2Name => 'Intermediate Stage';

  @override
  String get fiqhLevel3Name => 'Advanced Stage';

  @override
  String get fiqhLevel4Name => 'Stage of the Masters and Muftis';

  @override
  String fiqhBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count books',
      one: '1 book',
    );
    return '$_temp0';
  }

  @override
  String get fiqhBookComingSoon => 'This book\'s text is coming soon';

  @override
  String get wordNoteHint => 'e.g. mercy, not anger';

  @override
  String get translationChangeLanguage => 'Change language';

  @override
  String translationDownloadFailed(String name) {
    return 'Couldn\'t download $name. Check your connection and try again.';
  }

  @override
  String get translationChooseTitle => 'Choose a Translation';

  @override
  String get translationAvailableToDownload => 'Available to download';

  @override
  String get translationPickerSubtitle =>
      'Read the meaning of the verses alongside the Arabic.';

  @override
  String get translationReadingNow => 'Reading now';

  @override
  String get translationAllTranslations => 'All translations';

  @override
  String get translationServiceUnreachable =>
      'Can\'t reach the translation service — showing the Arabic only until you reconnect.';

  @override
  String get translationNotSavedOffline =>
      'This translation isn\'t saved for offline reading yet.';

  @override
  String get translationNoteLabel => 'NOTE';

  @override
  String translationSurahHeader(String meaning, String revelation, int count) {
    return '$meaning  ·  $revelation  ·  $count verses';
  }

  @override
  String get mushafDownloadTitle => 'The Noble Qur’an';

  @override
  String get mushafDownloadDownloading =>
      'Downloading every page for offline reading. This happens once.';

  @override
  String get mushafDownloadProcessing => 'Processing…';

  @override
  String get mushafDownloadFailed =>
      'The connection dropped. Your progress is saved.';

  @override
  String get mushafDownloadReady => 'Ready.';

  @override
  String mushafPagesProgress(int done, int total) {
    return '$done / $total pages';
  }

  @override
  String mushafPagesChecked(int done, int total) {
    return '$done / $total pages checked';
  }

  @override
  String mushafPagesSavedReconnecting(int done, int total) {
    return '$done / $total pages saved · reconnecting…';
  }

  @override
  String get readerSubacComplete => 'Subac AI complete — well recited';

  @override
  String get readerAutoScrollEnd => 'Auto-scroll stopped — end of the Mushaf';

  @override
  String get readerSubacUnavailable => 'Subac AI is unavailable on this page';

  @override
  String get readerAiSearchComingSoon => 'AI Search is coming soon';

  @override
  String get readerToggleBars => 'Show or hide the bars';

  @override
  String get readerPreviousPage => 'Previous page';

  @override
  String get readerNextPage => 'Next page';

  @override
  String get readerDecreaseAutoScrollSpeed => 'Decrease auto-scroll speed';

  @override
  String get readerIncreaseAutoScrollSpeed => 'Increase auto-scroll speed';

  @override
  String get readerAddBookmark => 'Add bookmark';

  @override
  String get ayahCopied => 'Ayah copied';

  @override
  String get noteSaveFailed => 'Couldn\'t save this note. Try again.';

  @override
  String goToPageSurahVerses(String name, int count) {
    return 'Surah $name has $count verses';
  }

  @override
  String goToPageRange(int firstPage, int lastPage) {
    return 'Page must be between $firstPage and $lastPage';
  }

  @override
  String get goToPageEnterPageOrSurah => 'Enter a page or choose a surah';

  @override
  String get goToPageTitle => 'Go To Page';

  @override
  String get goToPageVerse => 'Verse';

  @override
  String get readerToggleAudioPlayer => 'Toggle audio player';

  @override
  String get readerPlayRecitation => 'Play recitation';

  @override
  String get readerStopAutoScroll => 'Stop auto-scroll';

  @override
  String get readerStartAutoScroll => 'Start auto-scroll';

  @override
  String get readerAutoScroll => 'Auto-scroll';

  @override
  String get searchNoMatchingVerses => 'No matching verses';

  @override
  String get navQuranSemantic => 'Return to the Mushaf';

  @override
  String get navFiqhSemantic => 'Fiqh al-Shafi\'i — study levels and books';

  @override
  String get navToolsSemantic =>
      'Lessons, lectures, tools and today\'s reminder';

  @override
  String get navSessionsSemantic => 'Saved reading sessions';

  @override
  String get navHadithSemantic => 'Hadith — coming soon';

  @override
  String get indexTabIndex => 'Index';

  @override
  String get indexTabParts => 'Parts';

  @override
  String get indexTabBookmarks => 'Bookmarks';

  @override
  String get indexSearchSurahNames => 'Search in Sorah(s) names';

  @override
  String get indexNoSurahMatches => 'No Surah matches';

  @override
  String indexHizbLine(int hizb, String surah, int ayah) {
    return 'Hizb $hizb · $surah: $ayah';
  }

  @override
  String get topBarCloseSearch => 'Close search';

  @override
  String get topBarIndexAndMenu => 'Index and menu';

  @override
  String get topBarSearchMushaf => 'Search the Mushaf';

  @override
  String get topBarClearSearch => 'Clear search';

  @override
  String get topBarLightMode => 'Switch to light mode';

  @override
  String get topBarDarkMode => 'Switch to dark mode';

  @override
  String get topBarMoreOptions => 'More options';

  @override
  String get topBarAiSearch => 'AI Search';

  @override
  String get ayahActionTilawa => 'Tilawa';

  @override
  String get ayahActionPlayTooltip => 'Play this ayah';

  @override
  String get ayahActionTafsir => 'Tafsir';

  @override
  String get ayahActionTafsirTooltip => 'Tafsir of this ayah';

  @override
  String get ayahActionTarjuma => 'Tarjuma';

  @override
  String get ayahActionSubacTooltip => 'Memorise from this ayah';

  @override
  String get ayahActionHifz => 'Macalin AI';

  @override
  String get ayahActionHifzTooltip =>
      'Recite after the teacher and check this ayah';

  @override
  String get hifzStartLesson => 'Start the lesson';

  @override
  String get hifzDoneTurn => 'Done';

  @override
  String get hifzChecking => 'Checking…';

  @override
  String get hifzWellDone => 'Well done!';

  @override
  String get hifzListenAgain => 'Listen again';

  @override
  String get hifzMovingOn => 'Next ayah';

  @override
  String get hifzAudioFailed => 'Recitation download failed';

  @override
  String hifzLessonSummary(int passed, int total) {
    return '$passed of $total ayahs memorised';
  }

  @override
  String get hifzRepeatWeak => 'Repeat weak ayahs';

  @override
  String get hifzDone => 'Done';

  @override
  String get macalinListen => 'Listen';

  @override
  String macalinListenSub(int ayah) {
    return 'Ayah $ayah';
  }

  @override
  String get macalinYourTurn => 'Your turn';

  @override
  String macalinYourTurnSub(int ayah) {
    return 'Say ayah $ayah, then tap Done';
  }

  @override
  String get macalinGettingReady => 'Getting ready…';

  @override
  String get macalinGettingRecitation => 'Getting the recitation…';

  @override
  String macalinDownloading(int percent) {
    return 'Downloading $percent%';
  }

  @override
  String get macalinFirstTimeOnly => 'First time only';

  @override
  String get macalinListenThenSay => 'Then say it once more';

  @override
  String get macalinLegendRight => 'Right';

  @override
  String get macalinLegendAlmost => 'Almost';

  @override
  String get macalinLegendPractice => 'Practice';

  @override
  String get hifzModelNotConfigured => 'Model location not set';

  @override
  String get hifzDownloadFailed => 'Download failed — check connection';

  @override
  String get hifzMicDenied => 'Allow the microphone in Settings';

  @override
  String get hifzGenericError => 'Something went wrong';

  @override
  String get hifzAttribution => 'Speech model by Muno459 / Quran-Lab (NPL-1.1)';

  @override
  String get ayahActionShareTooltip => 'Share this ayah';

  @override
  String get ayahActionCopyTooltip => 'Copy this ayah';

  @override
  String get ayahActionTagTooltip => 'Tag this ayah';

  @override
  String get ayahActionNoteTooltip => 'Note on this word';

  @override
  String subacEnterPageBetween(int firstPage, int lastPage) {
    return 'Enter a page between $firstPage and $lastPage';
  }

  @override
  String get subacStepAyahRange => 'Ayah range';

  @override
  String get subacStepWhoStarts => 'Who starts';

  @override
  String get subacStepReview => 'Review';

  @override
  String subacSetupTitle(String step) {
    return 'Subac AI — $step';
  }

  @override
  String get subacStart => 'Start Subac AI';

  @override
  String get subacPreparingAudio => 'Preparing audio…';

  @override
  String subacDownloadingAudio(int completed, int total) {
    return 'Downloading audio — $completed/$total';
  }

  @override
  String get subacFrom => 'From';

  @override
  String get subacTo => 'To';

  @override
  String get subacChooseRange => 'Choose the Ayah range to review';

  @override
  String get subacRangeUnit => 'Range unit';

  @override
  String get subacWhoFirst => 'Who takes the first turn?';

  @override
  String get subacReciterFirstSubtitle =>
      'The reciter opens; your turns come after';

  @override
  String get subacYouFirstSubtitle => 'Your turn comes first, from memory';

  @override
  String get subacAfterYourTurn => 'After your turn';

  @override
  String get subacListen => 'Listen';

  @override
  String get subacYourTurn => 'Your turn';

  @override
  String get subacCheck => 'Check';

  @override
  String get subacDone => 'Done';

  @override
  String subacCountdown(String title, int seconds) {
    return '$title ${seconds}s';
  }

  @override
  String get subacStop => 'Stop Subac AI';

  @override
  String get tafsirDownloadsTitle => 'Tafsiir audio';

  @override
  String tafsirPartsDownloaded(int downloaded, int total) {
    return '$downloaded of $total parts downloaded';
  }

  @override
  String get tafsirDownloadAll => 'Download all Tafsiir';

  @override
  String tafsirPartsLeft(int count, String size) {
    return '$count parts left · about $size';
  }

  @override
  String get tafsirAllDownloaded => 'All Tafsiir parts downloaded';

  @override
  String tafsirDownloadingPart(int part, int total, int percent) {
    return 'Downloading part $part of $total… $percent%';
  }

  @override
  String tafsirPartTitle(int number) {
    return 'Hizb $number';
  }

  @override
  String get tafsirConfirmTitle => 'Download all Tafsiir?';

  @override
  String tafsirConfirmBody(int count, String size) {
    return 'This downloads $count parts, about $size. Use Wi-Fi if you can, and keep the app open until it finishes. Parts you already have are skipped.';
  }

  @override
  String get tafsirConfirmDownload => 'Download';

  @override
  String get tafsirStopDownload => 'Stop download';

  @override
  String get tafsirDeleteAll => 'Delete all Tafsiir audio';

  @override
  String tafsirDeleteAllConfirm(String size) {
    return 'Delete all downloaded Tafsiir audio ($size)? You can download it again later.';
  }

  @override
  String tafsirDownloadStoppedBecause(String reason) {
    return 'Download stopped: $reason';
  }

  @override
  String get onboardingLanguageTitle => 'Choose your language';

  @override
  String get onboardingLanguageSubtitle =>
      'This changes the app\'s menus and buttons. You can change it later in Settings.';

  @override
  String get onboardingContinue => 'Continue';

  @override
  String get onboardingNotificationsTitle => 'Allow notifications';

  @override
  String get onboardingNotificationsBody =>
      'Notifications show recitation controls, download progress and your daily reading reminder. Nothing else.';

  @override
  String get onboardingNotificationsDenied =>
      'No problem. You can turn notifications on later in your phone\'s Settings.';

  @override
  String get onboardingAllow => 'Allow';

  @override
  String get onboardingNotNow => 'Not now';

  @override
  String get hifzStopLesson => 'Stop';

  @override
  String get macalinListening => 'The phone is listening';
}
