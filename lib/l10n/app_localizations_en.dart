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
  String get subacGettingReady => 'Getting ready';

  @override
  String get subacWhoReciter => 'Reciter';

  @override
  String get subacWhoYou => 'You';

  @override
  String get scrollingModeContinuous => 'Non-stop';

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
  String get scrollingModeContinuousDescription =>
      'Read straight through, from one Juz\' or Hizb into the next';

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
  String get mushafPageTypeClassic => 'Classic Mushaf';

  @override
  String get mushafPageTypeMadani => 'Madani Mushaf';

  @override
  String get mushafPageTypeClassicDetail => 'Line by line, comes with the app';

  @override
  String get mushafPageTypeMadaniDetail => 'King Fahd Complex print, 1441 AH';

  @override
  String get mushafPageTypeIntro =>
      'Choose the Mushaf your pages come from. Your place, bookmarks and notes stay the same.';

  @override
  String get mushafPageTypeInUse => 'In use';

  @override
  String get mushafPageTypeUse => 'Use this Mushaf';

  @override
  String get mushafPageTypeDownload => 'Download';

  @override
  String mushafPageTypeDownloadSize(String size) {
    return 'Download ($size)';
  }

  @override
  String mushafPageTypeDownloading(int percent) {
    return 'Downloading $percent%';
  }

  @override
  String get mushafPageTypeChecking => 'Checking pages…';

  @override
  String get mushafPageTypeFailed => 'Download stopped. Tap to try again.';

  @override
  String get mushafPageTypeCancel => 'Cancel download';

  @override
  String get mushafPageTypePreviewUnavailable => 'Preview needs a connection';

  @override
  String mushafPageTypeUpdating(int percent) {
    return 'Getting the new print $percent% — keep reading';
  }

  @override
  String get mushafPageTypeUpdateFailed => 'The new print stopped downloading.';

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
  String indexSurahSubtitle(int count, String type) {
    return 'verse $count - $type';
  }

  @override
  String get adkarTitle => 'Hisnul Muslim';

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
  String get adkarSearchHint => 'Search Hisnul Muslim';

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
  String adkarRepeatTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      two: 'Twice',
      one: 'Once',
    );
    return '$_temp0';
  }

  @override
  String get adhkarMorning => 'Morning';

  @override
  String get adhkarEvening => 'Evening';

  @override
  String get adhkarSource => 'From Ḥiṣn al-Muslim';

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
  String audioDownloadedMbOfSurah(String done, String total, int surah) {
    return 'Downloaded $done MB / $total MB of surah $surah';
  }

  @override
  String get audioDatabaseDownloaded => 'Database downloaded';

  @override
  String get audioDatabaseHint => 'Ayah timings for highlighting';

  @override
  String get audioDeleteSurah => 'Delete surah';

  @override
  String get audioDownloadSurah => 'Download surah';

  @override
  String get audioDownloadQueued => 'Waiting to download — tap to cancel';

  @override
  String get audioDownloadTapToRetry => 'Download stopped — tap to retry';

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
  String get audioSelectReciterTitle => 'Select a reciter';

  @override
  String get audioDownloadAndPlay => 'Download & play';

  @override
  String get audioPickBeforeDownload =>
      'Not on your phone yet. Choose the Sheikh first — only his audio will download.';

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
  String get subacStatusComplete => 'Subac AI complete';

  @override
  String get subacName => 'Subac AI';

  @override
  String get audioAllReciters => 'All reciters';

  @override
  String get audioNotDownloaded => 'Not downloaded';

  @override
  String get audioSearchReciters => 'Search reciters';

  @override
  String get audioCurrentReciter => 'Current reciter';

  @override
  String get audioOnThisPhone => 'On this phone';

  @override
  String get audioSavedTag => 'Saved';

  @override
  String get audioNewTag => 'New';

  @override
  String get audioNewReciters => 'New reciters';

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
  String get hadithBookmarksEmptyTitle => 'No saved hadiths yet';

  @override
  String get hadithBookmarksEmptyHint =>
      'Tap the bookmark button while reading a hadith to save it here.';

  @override
  String get hadithRecentSearches => 'Recent searches';

  @override
  String get hadithNavSaved => 'Saved';

  @override
  String get hadithSavedTitle => 'Saved hadiths';

  @override
  String get hadithClearAllSavedQuestion => 'Clear all saved hadiths?';

  @override
  String hadithClearAllBookmarksBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saved hadiths',
      one: '1 saved hadith',
    );
    return 'This removes $_temp0. You can undo it straight after.';
  }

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
  String get hadithStartOver => 'Start from the beginning';

  @override
  String get hadithStartOverMessage =>
      'Forget the hadith you were reading? Hadith will open on the books list until you read another.';

  @override
  String get hadithStartOverConfirm => 'Start over';

  @override
  String get hadithStartOverDone => 'Reading position cleared.';

  @override
  String get hadithNavBooks => 'Books';

  @override
  String get hadithNavSearch => 'Search';

  @override
  String get hadithNavHomeSemantic => 'Hadith books';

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
  String get hadithAudioListen => 'Listen to this hadith';

  @override
  String hadithAudioTrackTitle(String book, String number) {
    return '$book, hadith $number';
  }

  @override
  String get hadithTextAudio => 'Hadith text';

  @override
  String get hadithExplanationSheikh => 'Sh Cabdillaahi Cali Geelle';

  @override
  String get hadithExplanationNotOnServer =>
      'The explanation of this hadith is not on the server yet.';

  @override
  String get hadithAudioPlayThis => 'Play the hadith on screen';

  @override
  String get hadithAudioLoading => 'Loading audio…';

  @override
  String get hadithAudioNotRecorded => 'This hadith hasn\'t been recorded yet.';

  @override
  String get hadithAudioNoInternet =>
      'No internet connection. Connect and try again.';

  @override
  String get hadithAudioServerUnavailable =>
      'The audio server is not responding. Try again later.';

  @override
  String get hadithAudioNoSpace =>
      'Not enough storage on your phone to load this audio.';

  @override
  String hadithAudioBackSeconds(int seconds) {
    return 'Back $seconds seconds';
  }

  @override
  String hadithAudioForwardSeconds(int seconds) {
    return 'Forward $seconds seconds';
  }

  @override
  String hadithAudioNumber(String number) {
    return 'Hadith $number';
  }

  @override
  String get hadithAudioPrevious => 'Previous hadith';

  @override
  String get hadithAudioNext => 'Next hadith';

  @override
  String get hadithAudioRange => 'Hadith range';

  @override
  String get hadithAudioRangeEachRepeat => 'Repeat hadith';

  @override
  String get hadithAudioRangeOnly => 'Only play the above hadiths';

  @override
  String get hadithAudioRepeatInfinite => 'Repeat hadith (∞) — tap for 1×';

  @override
  String hadithAudioRepeatCount(int count, String nextCount) {
    return 'Repeat hadith ($count×) — tap for $nextCount';
  }

  @override
  String get hadithAudioRepeatOff => 'Repeat hadith — tap for 2×';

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
  String get tasbihMilestones => 'Milestones';

  @override
  String get tasbihLifetimeTotal => 'Lifetime dhikr';

  @override
  String tasbihMilestoneNext(String remaining, String milestone) {
    return '$remaining more to reach $milestone';
  }

  @override
  String tasbihMilestoneReached(String count) {
    return 'Milestone reached: $count dhikr';
  }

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
  String get tasbihVibrateOnTap => 'Vibrate when goal is reached';

  @override
  String get tasbihSoundOnTap => 'Sound when goal is reached';

  @override
  String get tasbihTargetForDhikr => 'Target for this dhikr';

  @override
  String get tasbihPhrase => 'Phrase';

  @override
  String get tasbihArabicOptional => 'Arabic (optional)';

  @override
  String get tasbihTargetCount => 'Target count';

  @override
  String get tasbihCountPerTap => 'Count per tap';

  @override
  String get tasbihCountPerTapHint =>
      'How much each tap adds — e.g. 10 when counting on all ten fingers at once.';

  @override
  String get tasbihCustomStep => 'Custom';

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
  String get mushafPageLoadFailed => 'This page couldn\'t be loaded.';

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
  String readerSectionHizb(int hizb) {
    return 'Hizb $hizb';
  }

  @override
  String readerSectionHizbQuarter(String fraction, int hizb) {
    return '$fraction Hizb $hizb';
  }

  @override
  String readerSectionSemantics(String section, String juz) {
    return 'Current section: $section, $juz';
  }

  @override
  String get topBarCloseSearch => 'Close search';

  @override
  String get topBarIndexAndMenu => 'Index and menu';

  @override
  String get topBarSearchMushaf => 'Search the Mushaf';

  @override
  String get topBarSearchMushafOrPage => 'Search verses or a page (1–604)';

  @override
  String get topBarClearSearch => 'Clear search';

  @override
  String get topBarLightMode => 'Switch to light mode';

  @override
  String get topBarDarkMode => 'Switch to dark mode';

  @override
  String get topBarMoreOptions => 'More options';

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
  String get subacListen => 'Listen';

  @override
  String get subacYourTurn => 'Your turn';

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
  String tafsirSurahsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Surahs left',
      one: '$count Surah left',
    );
    return '$_temp0';
  }

  @override
  String get tafsirAllSurahsDownloaded => 'All Tafsiir Surahs downloaded';

  @override
  String tafsirConfirmSurahsBody(int count) {
    return 'This downloads $count Surahs, one file for every ayah, so it can be large. Use Wi-Fi if you can, and keep the app open until it finishes. Ayahs you already have are skipped.';
  }

  @override
  String get audioRecitationsTitle => 'Quran recitation';

  @override
  String audioRecitersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reciters',
      one: '$count reciter',
    );
    return '$_temp0';
  }

  @override
  String get tafsirSheikhsTitle => 'Tafsiir';

  @override
  String tafsirSheikhsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sheikhs',
      one: '$count sheikh',
    );
    return '$_temp0';
  }

  @override
  String tafsirAyahsDownloaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ayahs downloaded',
      one: '$count ayah downloaded',
    );
    return '$_temp0';
  }

  @override
  String tafsirSurahAyahsDownloaded(int downloaded, int total) {
    return '$downloaded of $total ayahs downloaded';
  }

  @override
  String tafsirDeleteSurahConfirm(String surah) {
    return 'Delete the downloaded Tafsiir of $surah?';
  }

  @override
  String tafsirDownloadingPart(int part, int total, int percent) {
    return 'Downloading part $part of $total… $percent%';
  }

  @override
  String tafsirPartTitle(int number) {
    return 'Hizb $number';
  }

  @override
  String tafsirLessonTitle(int number) {
    return 'Part $number';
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

  @override
  String get commonHelp => 'Help';

  @override
  String get helpIntro => 'Tap a topic to see how it works, step by step.';

  @override
  String helpStepNumber(int number) {
    return 'Step $number';
  }

  @override
  String get helpReadingTitle => 'Reading the Mushaf';

  @override
  String get helpReadingStep1 =>
      'Swipe the page, or tap its left or right edge, to turn pages.';

  @override
  String get helpReadingStep2 =>
      'Tap the middle of the page to show or hide the top and bottom bars.';

  @override
  String get helpReadingStep3 =>
      'The app opens where you stopped last time, so you can carry on reading.';

  @override
  String get helpReadingStep4 =>
      'Tap the sun or moon button at the top to switch between light and dark.';

  @override
  String get helpFindTitle => 'Finding a Surah or page';

  @override
  String get helpFindStep1 =>
      'Tap ☰ at the top to open the Index. Choose a Surah under Index, a Juz\' or Hizb under Parts, or a saved page under Bookmarks.';

  @override
  String get helpFindStep2 =>
      'Tap the search bar at the top and type a word to search the Mushaf. Tap a result to go to its page.';

  @override
  String get helpFindStep3 =>
      'Tap ⋮, then Go To Page. Type a page number, or choose a Surah and verse, then tap Go.';

  @override
  String get helpBookmarksTitle => 'Bookmarks';

  @override
  String get helpBookmarksStep1 =>
      'Tap the bookmark button at the top to save the page you are on.';

  @override
  String get helpBookmarksStep2 => 'Tap it again to remove the bookmark.';

  @override
  String get helpBookmarksStep3 =>
      'Find all your bookmarks in the Index, under Bookmarks.';

  @override
  String get helpAyahTitle => 'Verse actions';

  @override
  String get helpAyahStep1 =>
      'Press and hold a verse to select it. A menu of actions opens.';

  @override
  String get helpAyahStep2 =>
      'Tilawa plays the verse. Tafsir explains it. Tarjuma shows its meaning in your chosen translation.';

  @override
  String get helpAyahStep3 =>
      'Subac AI and Macalin AI help you memorise, starting from this verse.';

  @override
  String get helpAyahStep4 =>
      'Share and Copy send the verse\'s text. Tag adds it to a group of verses. Note writes a note on the word you held.';

  @override
  String get helpAudioTitle => 'Listening to recitation';

  @override
  String get helpAudioStep1 =>
      'Tap the play button at the bottom of the page to hear the recitation from the page you are on.';

  @override
  String get helpAudioStep2 =>
      'Use the player bar to pause or resume. Tap the reciter in the player bar to choose a different one.';

  @override
  String get helpAudioStep3 =>
      'The page follows the recitation and highlights the verse being read.';

  @override
  String get helpAudioStep4 =>
      'To listen without internet, download a reciter in Settings → Audio Manager.';

  @override
  String get helpAutoScrollTitle => 'Auto-scroll';

  @override
  String get helpAutoScrollStep1 =>
      'Tap the auto-scroll button at the bottom to let the page move by itself.';

  @override
  String get helpAutoScrollStep2 =>
      'Use the speed button next to it to read faster or slower.';

  @override
  String get helpAutoScrollStep3 => 'Tap the auto-scroll button again to stop.';

  @override
  String get helpAutoScrollStep4 =>
      'It stops at the end of your daily Wird. Tap the Next button to carry on.';

  @override
  String get helpWirdTitle => 'Daily Wird and reminder';

  @override
  String get helpWirdStep1 =>
      'Open Settings and tap Khatma (Scrolling) to choose your Wird: Thuluth, Jalad, Sedex Juz, Laba Juz, Juz\' or Xisbi.';

  @override
  String get helpWirdStep2 =>
      'Reading stops at the last page of your Wird. Tap the Next button to start the next one.';

  @override
  String get helpWirdStep3 =>
      'Notify is on by default. If you haven\'t read yet today, a reminder comes before 6:00 PM — earlier for a longer Wird (5:30 PM for one Juz\', 4:00 PM for a Jalad). For Thuluth it comes at 6:00 AM.';

  @override
  String get helpWirdStep4 =>
      'Turn Notify off in Settings if you don\'t want reminders.';

  @override
  String get helpSubacTitle => 'Subac AI — memorise by turns';

  @override
  String get helpSubacStep1 =>
      'Press and hold the verse to start from, then tap Subac AI.';

  @override
  String get helpSubacStep2 =>
      'The reciter reads one verse. The next verse is hidden: recite it aloud from memory. Each word appears, in green, as you say it right.';

  @override
  String get helpSubacStep3 =>
      'When you finish, stop for a moment or tap ✓. If words are missing, say it again; after that you get a hint. At the end you see how many verses you got right.';

  @override
  String get helpSubacStep4 =>
      'Use the pause and ✕ buttons in the small floating pill. Drag the pill if it covers the page.';

  @override
  String get helpSubacStep5 =>
      'Choose the range, where to start and who reads first in Settings → Subac AI Options.';

  @override
  String get helpMacalinTitle => 'Macalin AI — recite to a teacher';

  @override
  String get helpMacalinStep1 => 'Press and hold a verse, then tap Macalin AI.';

  @override
  String get helpMacalinStep2 => 'Listen to the teacher recite the verse.';

  @override
  String get helpMacalinStep3 =>
      'When it says Your turn, recite the verse aloud, then tap Done.';

  @override
  String get helpMacalinStep4 =>
      'Your words are coloured on the page: green is right, yellow is almost, red needs practice.';

  @override
  String get helpMacalinStep5 =>
      'The first time, the app asks for the microphone and downloads what it needs to hear you.';

  @override
  String get helpTranslationTitle => 'Translation';

  @override
  String get helpTranslationStep1 =>
      'Press and hold a verse, then tap Tarjuma.';

  @override
  String get helpTranslationStep2 =>
      'Choose a language or translator from the list. Downloaded translations also work offline.';

  @override
  String get helpTranslationStep3 =>
      'Read the verse with its meaning under it, and scroll on to the verses that follow.';

  @override
  String get helpSessionsTitle => 'Sessions';

  @override
  String get helpSessionsStep1 =>
      'Tap Sessions in the bottom bar to see your saved reading places.';

  @override
  String get helpSessionsStep2 =>
      'Tap + to start a new session, for example one for your daily Juz\'.';

  @override
  String get helpSessionsStep3 =>
      'Tap a session to go back to where it stopped. Your place is saved as you read.';

  @override
  String get helpSessionsStep4 =>
      'Swipe a session, or press and hold it, to delete it.';

  @override
  String get helpHadithTitle => 'Hadith';

  @override
  String get helpHadithStep1 =>
      'Tap Hadith in the bottom bar and choose one of the hadith books.';

  @override
  String get helpHadithStep2 =>
      'Use Books to browse the chapters, and Search to find a hadith by its words, its number, a narrator or a chapter.';

  @override
  String get helpHadithStep3 =>
      'Under a hadith you can listen to it, hear its meaning, translate it, add a note or tag it.';

  @override
  String get helpHadithStep4 =>
      'Save hadiths into folders, and find them again in My files.';

  @override
  String get helpFiqhTitle => 'Fiqh al-Shafi\'i';

  @override
  String get helpFiqhStep1 => 'Tap Fiqh in the bottom bar.';

  @override
  String get helpFiqhStep2 =>
      'Choose a level, from beginners to the most advanced, then open a book.';

  @override
  String get helpFiqhStep3 =>
      'Some books are still being added and will come soon.';

  @override
  String get helpLibraryTitle => 'Library';

  @override
  String get helpLibraryStep1 => 'Tap Library in the bottom bar.';

  @override
  String get helpLibraryStep2 =>
      'Today\'s Reminder shows a short reminder for the day.';

  @override
  String get helpLibraryStep3 =>
      'Lessons and Lectures are coming soon. Tap Tools for Tasbih, Hisnul Muslim, the Hijri calendar and the Qibla.';

  @override
  String get helpToolsTitle => 'Tools';

  @override
  String get helpToolsStep1 =>
      'Tasbih: tap the circle to count, hold it to undo. Choose a dhikr, set a target, and turn sound or vibration on or off.';

  @override
  String get helpToolsStep2 =>
      'Hisnul Muslim: open a category and tap each dhikr to count it. Tap the star to keep a dua in Favorites.';

  @override
  String get helpToolsStep3 =>
      'Hijri calendar: see the Islamic months and coming events. Tap a day to see it and add a note.';

  @override
  String get helpToolsStep4 =>
      'Qibla: allow location, then turn your phone until it says you\'re facing the Qibla.';

  @override
  String get helpSettingsTitle => 'Settings';

  @override
  String get helpSettingsStep1 => 'Open Settings from ⋮ at the top right.';

  @override
  String get helpSettingsStep2 =>
      'Language and Dark Mode change how the app looks. Choosing either one takes you straight back to your page.';

  @override
  String get helpSettingsStep3 =>
      'Streaming, Download amount and Audio Manager control how recitations are played and downloaded.';

  @override
  String get helpSettingsStep4 =>
      'Khatma (Scrolling) and Notify set your daily Wird and its reminder.';

  @override
  String get helpSettingsStep5 =>
      'Show page info, Display marker popups, Highlight bookmarks and Volume key navigation change how pages look and turn.';

  @override
  String get helpSettingsStep6 =>
      'Subac AI Options set the range, the start and who reads first in Subac AI.';

  @override
  String get helpWhatItIs => 'What it is';

  @override
  String get helpHowToUse => 'How to use it';

  @override
  String get helpGroupReading => 'Reading the Quran';

  @override
  String get helpGroupListening => 'Listening and memorising';

  @override
  String get helpGroupKeepingUp => 'Keeping up your reading';

  @override
  String get helpGroupMore => 'More in the app';

  @override
  String get helpSearchHint => 'Search help';

  @override
  String helpNoMatch(String query) {
    return 'Nothing in help matches “$query”';
  }

  @override
  String get helpNoMatchHint => 'Try a shorter or different word.';

  @override
  String get helpReadingAbout =>
      'The Mushaf is the main screen of the app: the Quran shown page by page, just like a printed copy, right to left.';

  @override
  String get helpFindAbout =>
      'Ways to reach any part of the Quran quickly — by Surah, by Juz\' or Hizb, by page number, or by searching for words.';

  @override
  String get helpBookmarksAbout =>
      'A bookmark saves a page so you can come back to it later with one tap.';

  @override
  String get helpAyahAbout =>
      'Every verse has its own menu: listen to it, read its explanation or meaning, memorise it, share it, or keep notes on it.';

  @override
  String get helpAudioAbout =>
      'Hear the Quran recited by a reciter you choose, while the page follows along with the verse being read.';

  @override
  String get helpAutoScrollAbout =>
      'Auto-scroll moves the Mushaf slowly up the screen by itself, so you can read without touching the phone.';

  @override
  String get helpWirdAbout =>
      'Your Wird is the part of the Quran you read each day, such as one Juz\'. The app stops you at the end of it and reminds you if you haven\'t read yet.';

  @override
  String get helpSubacAbout =>
      'Subac AI helps you memorise by taking turns with a reciter: the reciter reads one verse, then you recite the next one from memory while the phone listens.';

  @override
  String get helpMacalinAbout =>
      'Macalin AI is like reciting to a teacher: you hear a verse, say it back, and the app listens and shows which words you got right.';

  @override
  String get helpTranslationAbout =>
      'Read the meaning of a verse in your own language, from translations made by trusted translators.';

  @override
  String get helpSessionsAbout =>
      'A session is a saved place in your reading. Keep a separate one for each goal — a daily Juz\', a Khatma, or memorising.';

  @override
  String get helpHadithAbout =>
      'The books of Hadith, with their chapters, search, and tools to listen to, translate and save hadiths.';

  @override
  String get helpFiqhAbout =>
      'A study path through Shafi\'i fiqh, arranged in levels from beginners to scholars, each with its own books.';

  @override
  String get helpLibraryAbout =>
      'The Library gathers lessons, lectures, everyday tools and a reminder for the day in one place.';

  @override
  String get helpToolsAbout =>
      'Everyday tools for worship: a dhikr counter, Hisnul Muslim, the Islamic calendar and the direction of the Qibla.';

  @override
  String get helpSettingsAbout =>
      'Settings let you change the language, the look of the app, audio, your daily Wird and how pages behave.';

  @override
  String get subacSayAgain => 'Say it again';

  @override
  String subacStatsSummary(int good, int fixed, int hinted) {
    return '$good right, $fixed fixed on a second try, $hinted needed a hint';
  }

  @override
  String get tasmeeName => 'Memorization';

  @override
  String get ayahActionTasmeeTooltip =>
      'Recite this ayah from memory and get checked';

  @override
  String get tasmeeStart => 'Start reciting';

  @override
  String tasmeeReciteFromMemory(int ayah) {
    return 'Recite ayah $ayah from memory';
  }

  @override
  String get tasmeeFixedResult => 'Right on another try';

  @override
  String get tasmeeHintedResult => 'Needed a hint — repeat it to make it firm';

  @override
  String get tasmeeRepeatAyah => 'Repeat';

  @override
  String get tasmeeFinish => 'Finish';

  @override
  String tasmeeProgress(int current, int total) {
    return 'Ayah $current of $total';
  }

  @override
  String get tasbihPeriodNone => 'No reset';

  @override
  String get tasbihPeriodDaily => 'Daily';

  @override
  String get tasbihPeriodWeekly => 'Weekly';

  @override
  String get tasbihPeriodMonthly => 'Monthly';

  @override
  String get tasbihResetSchedule => 'Reset schedule';

  @override
  String get tasbihResetsTonight => 'Resets tonight';

  @override
  String tasbihResetsInDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Resets in $count days',
      one: 'Resets tomorrow night',
    );
    return '$_temp0';
  }

  @override
  String get tasbihMyAdhkar => 'Your adhkar';

  @override
  String get tasbihEditDhikr => 'Edit dhikr';

  @override
  String get tasbihDeleteDhikr => 'Delete dhikr';

  @override
  String tasbihDeleteDhikrBody(String dhikr) {
    return '$dhikr will be removed. Its past days stay in your reports.';
  }

  @override
  String get tasbihPeriodNoneHint => 'Only when you reset it';

  @override
  String get tasbihPeriodDailyHint => 'Starts over every night at midnight';

  @override
  String get tasbihPeriodWeeklyHint => 'Starts over every Friday night';

  @override
  String get tasbihPeriodMonthlyHint => 'Starts over at the end of each month';

  @override
  String tasbihDoneTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Completed $count times',
      one: 'Completed once',
    );
    return '$_temp0';
  }

  @override
  String get tasbihPickerHint => 'Tap to choose · hold to edit';

  @override
  String get libraryReports => 'Reports';

  @override
  String get toolsReport => 'Report';

  @override
  String get activityTitle => 'Activity report';

  @override
  String get activityTabOverview => 'Overview';

  @override
  String get activityTabQuran => 'Quran';

  @override
  String get activityTabKhatma => 'Khatma';

  @override
  String get activityTabRoutines => 'Morning & evening';

  @override
  String get activityTabHadith => 'Hadith';

  @override
  String get activityTabAdkar => 'Hisnul Muslim';

  @override
  String get activityTabTasbih => 'Tasbih';

  @override
  String get activityPeriodDay => 'Day';

  @override
  String get activityPeriodWeek => 'Week';

  @override
  String get activityPeriodMonth => 'Month';

  @override
  String get activityToday => 'Today';

  @override
  String get activityThisWeek => 'This week';

  @override
  String get activityThisMonth => 'This month';

  @override
  String get activityPrevious => 'Previous';

  @override
  String get activityNext => 'Next';

  @override
  String get activityCurrentStreak => 'Current streak';

  @override
  String get activityBestStreak => 'Best streak';

  @override
  String get activityConsistency => 'Consistency';

  @override
  String get activityActiveDays => 'Active days';

  @override
  String get activityAllTime => 'All time';

  @override
  String get activityPages => 'Pages';

  @override
  String get activityAyahs => 'Ayahs';

  @override
  String get activitySurahs => 'Surahs';

  @override
  String get activityJuz => 'Juz';

  @override
  String get activityDailyAverage => 'Daily average';

  @override
  String get activityTopSurahs => 'Most read surahs';

  @override
  String get activityHadithRead => 'Hadith read';

  @override
  String get activityBooks => 'Books';

  @override
  String get activityByBook => 'By book';

  @override
  String get activityRepetitions => 'Repetitions';

  @override
  String get activityDuasCompleted => 'Duas completed';

  @override
  String get activityDuasPractised => 'Duas recited';

  @override
  String get activityTodayProgress => 'Today\'s progress';

  @override
  String get activityMostRecited => 'Most recited';

  @override
  String get activityMorning => 'Morning';

  @override
  String get activityEvening => 'Evening';

  @override
  String get activityBothDone => 'Both done';

  @override
  String get activityCompletionRate => 'Completion rate';

  @override
  String get activityDone => 'Done';

  @override
  String get activityNotYet => 'Not yet';

  @override
  String get activityTargetsReached => 'Targets reached';

  @override
  String get activityDhikrCounted => 'Dhikr counted';

  @override
  String get activityByDhikr => 'By dhikr';

  @override
  String get activityCurrentTarget => 'Current target';

  @override
  String get activityKhatmaCurrent => 'Current Khatma';

  @override
  String get activityKhatmaStarted => 'Started';

  @override
  String get activityKhatmaPace => 'Pace';

  @override
  String get activityKhatmaForecast => 'Expected finish';

  @override
  String get activityKhatmaCompleted => 'Completed Khatmas';

  @override
  String get activityKhatmaSurahsDone => 'Surahs finished';

  @override
  String get activityKhatmaByJuz => 'By juz';

  @override
  String get activityKhatmaNotStarted =>
      'Your Khatma starts with the next page you read.';

  @override
  String get activityKhatmaRestart => 'Start a new Khatma';

  @override
  String get activityKhatmaRestartConfirm =>
      'The pages read in this Khatma will be cleared. Finished Khatmas are kept.';

  @override
  String get activityKhatmaNone => 'No Khatma finished yet.';

  @override
  String get activityLastRead => 'Last page read';

  @override
  String get activityEmptyTitle => 'Nothing recorded yet';

  @override
  String get activityEmptyPeriod => 'No activity in this period.';

  @override
  String get activityEmptyHint =>
      'Read the Quran or a hadith, say your adkar or count tasbih, and it shows here.';

  @override
  String get activityAcrossApp => 'Across the app';

  @override
  String get activityCalendar => 'Calendar';

  @override
  String get activityAchievements => 'Achievements';

  @override
  String get activityAchFirstPage => 'First page read';

  @override
  String get activityAchPages100 => '100 pages';

  @override
  String get activityAchFirstKhatma => 'First Khatma';

  @override
  String get activityAchStreak7 => '7 days in a row';

  @override
  String get activityAchStreak30 => '30 days in a row';

  @override
  String get activityAchRoutines7 => 'A week of morning and evening adkar';

  @override
  String get activityAchHadith100 => '100 hadith';

  @override
  String get activityAchTasbih1000 => '1,000 tasbih';

  @override
  String get activityLess => 'Less';

  @override
  String get activityMore => 'More';

  @override
  String get activityCountingNote =>
      'A page counts as read after 40 seconds on screen, a hadith after 20. Days before this report was added aren\'t included.';

  @override
  String activityDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String activityPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String activityOfTotal(String value, String total) {
    return '$value of $total';
  }

  @override
  String activityPerDay(String value) {
    return '$value a day';
  }

  @override
  String activityPageNumber(String page) {
    return 'Page $page';
  }

  @override
  String get prayerTimesTitle => 'Prayer Times';

  @override
  String get prayerFajr => 'Fajr';

  @override
  String get prayerSunrise => 'Sunrise';

  @override
  String get prayerDhuhr => 'Dhuhr';

  @override
  String get prayerAsr => 'Asr';

  @override
  String get prayerMaghrib => 'Maghrib';

  @override
  String get prayerIsha => 'Isha';

  @override
  String get prayerTimesNext => 'Next prayer';

  @override
  String prayerTimesIn(String duration) {
    return 'in $duration';
  }

  @override
  String prayerTimesHoursMinutes(String hours, String minutes) {
    return '$hours h $minutes min';
  }

  @override
  String prayerTimesMinutes(String minutes) {
    return '$minutes min';
  }

  @override
  String get prayerTimesToday => 'Today';

  @override
  String get prayerTimesMethod => 'Calculation method';

  @override
  String get prayerAsrStandard => 'Standard (Shafi\'i, Maliki, Hanbali)';

  @override
  String get prayerAsrHanafi => 'Hanafi';

  @override
  String get prayerMethodMwl => 'Muslim World League';

  @override
  String get prayerMethodEgyptian => 'Egyptian General Authority of Survey';

  @override
  String get prayerMethodUmmAlQura => 'Umm al-Qura, Makkah';

  @override
  String get prayerMethodKarachi => 'University of Islamic Sciences, Karachi';

  @override
  String get prayerMethodIsna => 'Islamic Society of North America';

  @override
  String get prayerMethodGulf => 'Gulf Region';

  @override
  String get prayerMethodKuwait => 'Kuwait';

  @override
  String get prayerMethodQatar => 'Qatar';

  @override
  String get prayerMethodSingapore => 'Singapore';

  @override
  String get prayerMethodTurkey => 'Turkey (Diyanet)';

  @override
  String get prayerTimesServiceOffBody =>
      'Turn on location in your device settings so the prayer times can be worked out for where you are.';

  @override
  String get prayerTimesPermissionBody =>
      'Prayer times need your location once to work out today\'s times here. Nothing is sent anywhere — the calculation happens entirely on this device.';

  @override
  String get prayerTimesPermissionDeniedBody =>
      'Location access was turned off for this app. Enable it in Settings to see prayer times for where you are.';

  @override
  String get prayerTimesNote =>
      'Times are calculated on this device. Your local mosque\'s timetable may differ by a few minutes.';

  @override
  String get prayerSetupTitle => 'How should prayer times be calculated?';

  @override
  String get prayerSetupBody =>
      'Choose the method your local mosque follows. You can change it any time.';

  @override
  String get prayerSetupSuggested => 'Suggested for your area';

  @override
  String get prayerSetupConfirm => 'Show prayer times';

  @override
  String get prayerAsrHanafiHint =>
      'Later Asr, when a shadow is twice its object\'s length';

  @override
  String get prayerRegionMwl => 'Europe, the Far East, parts of the Americas';

  @override
  String get prayerRegionEgyptian => 'Africa, Syria, Iraq, Lebanon';

  @override
  String get prayerRegionUmmAlQura => 'Saudi Arabia, Yemen';

  @override
  String get prayerRegionKarachi => 'Pakistan, India, Bangladesh, Afghanistan';

  @override
  String get prayerRegionIsna => 'United States, Canada';

  @override
  String get prayerRegionGulf => 'UAE, Oman, Bahrain';

  @override
  String get prayerRegionKuwait => 'Kuwait';

  @override
  String get prayerRegionQatar => 'Qatar';

  @override
  String get prayerRegionSingapore => 'Singapore, Malaysia, Indonesia';

  @override
  String get prayerRegionTurkey => 'Turkey, the Balkans';

  @override
  String get prayerSettingsTitle => 'Prayer settings';

  @override
  String get prayerSettingsMadhab => 'Madhab (juristic school)';

  @override
  String get prayerSettingsPreferences => 'Preferences';

  @override
  String get prayerNotifyTitle => 'Prayer notifications';

  @override
  String get prayerNotifyBody => 'Get notified when each prayer time begins';

  @override
  String get prayerAutoLocationTitle => 'Auto-detect location';

  @override
  String get prayerAutoLocationBody => 'Use GPS for accurate times';

  @override
  String get prayerSettingsSave => 'Save settings';

  @override
  String prayerNotificationBody(String prayer) {
    return 'It\'s time for $prayer.';
  }

  @override
  String get prayerTimesWeek => 'This week';

  @override
  String get prayerTimesMonth => 'This month';

  @override
  String get prayerScheduleFilter => 'Show schedule for';

  @override
  String get prayerScheduleDay => 'Day';

  @override
  String prayerIqamahAt(String time) {
    return 'Iqamah $time';
  }

  @override
  String prayerIqamahIn(String duration) {
    return 'Iqamah in $duration';
  }

  @override
  String get prayerVoiceTitle => 'Aadhan voice';

  @override
  String get prayerVoiceMakkah => 'Makkah · Masjid al-Haram';

  @override
  String get prayerVoiceMadinah => 'Madinah · Masjid an-Nabawi';

  @override
  String get prayerVoicePreview => 'Play sample';

  @override
  String get prayerVoiceStop => 'Stop';

  @override
  String get prayerVoiceMissing => 'This voice\'s audio isn\'t in the app yet.';

  @override
  String get prayerAlertsTitle => 'How to notify';

  @override
  String get prayerAlertsHint => 'The same for all five prayers.';

  @override
  String get prayerAlertAdhan => 'Aadhan sound';

  @override
  String get prayerAlertVibrate => 'Vibrate only';

  @override
  String prayerChannelAdhan(String voice) {
    return 'Aadhan · $voice';
  }

  @override
  String get prayerChannelVibrate => 'Prayer times · vibrate';

  @override
  String get prayerVoiceHargeisa => 'Hargeisa · Ali Matan Mosque';

  @override
  String get prayerVoiceSyria => 'Sabah Fakhri · Syria';

  @override
  String get prayerVoiceAaqib => 'Aaqib Azeez';

  @override
  String get prayerVoiceArkani => 'Ibrahim Al-Arkani';

  @override
  String get prayerVoiceQatami => 'Nasser Al-Qatami';

  @override
  String get prayerVoiceKhatba => 'Suhaib Khatba';

  @override
  String get prayerVoiceChebae => 'Malek Chebae';

  @override
  String get prayerStyleHijazi => 'Makkah';

  @override
  String get prayerStyleMadani => 'Madani';

  @override
  String get prayerStyleGulf => 'Gulf';

  @override
  String get prayerStyleLevantine => 'Shami';

  @override
  String get prayerStyleOther => 'Other';

  @override
  String get prayerFajrVoiceTitle => 'Fajr Aadhan';

  @override
  String get prayerFajrVoiceHint =>
      'Fajr always plays its own Aadhan, which adds “prayer is better than sleep”.';

  @override
  String get prayerFajrSame => 'Same voice as the other prayers';

  @override
  String get prayerSectionCalculation => 'Calculation';

  @override
  String get prayerSectionAadhan => 'Aadhan';

  @override
  String get prayerSectionLocation => 'Location';

  @override
  String get prayerVoiceUse => 'Use this voice';

  @override
  String get prayerVoiceTapToHear => 'Tap a voice to hear it';

  @override
  String get prayerAsrStandardShort => 'Standard';

  @override
  String get prayerMaqamTitle => 'Maqam';

  @override
  String get prayerColumnAdhan => 'Aadhan';

  @override
  String get prayerColumnIqamah => 'Iqamah';

  @override
  String get prayerAlertOff => 'Off';

  @override
  String get prayerModeSilent => 'Silent';

  @override
  String get prayerModeVibrate => 'Vibration only';

  @override
  String get prayerModeSound => 'Sound only';

  @override
  String get prayerModeSoundVibrate => 'Sound + vibration';

  @override
  String get prayerStopAdhan => 'Stop Aadhan';

  @override
  String get prayerStopAdhanHint =>
      'To stop the Aadhan: tap its notification, press Stop Aadhan, or press a volume button. It plays at the alarm volume, even on vibrate or silent.';

  @override
  String get prayerExactTitle => 'Aadhan at the exact time';

  @override
  String get prayerExactBody =>
      'Android may play the Aadhan up to an hour late. To hear it right on time, turn on “Alarms & reminders” for this app on the next page.';

  @override
  String get prayerBlockedTitle => 'Aadhan is blocked on this phone';

  @override
  String get prayerBlockedBody =>
      'The phone is blocking this app’s notifications, so the Aadhan cannot play.';

  @override
  String get prayerOffTitle => 'Aadhan is off';

  @override
  String get prayerOffBody => 'No prayer will notify you.';

  @override
  String get prayerAlertsTurnOn => 'Turn on';

  @override
  String get prayerMethodAll => 'All methods';

  @override
  String get prayerSegAdhan => 'Aadhan';

  @override
  String get prayerSegSound => 'Sound';

  @override
  String get prayerSegVibrate => 'Vibrate';

  @override
  String get prayerSegSilent => 'Silent';

  @override
  String get settingsSectionAdvanced => 'Advanced';

  @override
  String get advancedOptionsTitle => 'Advanced Options';

  @override
  String get advancedOptionsSubtitle => 'Back up and restore your data';

  @override
  String get backupSectionTitle => 'Backup';

  @override
  String get backupExportTitle => 'Export';

  @override
  String get backupExportSubtitle =>
      'Save bookmarks, notes, tags, sessions, Tasbih and more to a backup file';

  @override
  String get backupExportCsvTitle => 'Export CSV';

  @override
  String get backupExportCsvSubtitle =>
      'Save bookmarks as a spreadsheet (export only)';

  @override
  String get backupImportTitle => 'Import';

  @override
  String get backupImportSubtitle => 'Restore your data from a backup file';

  @override
  String backupExported(String path) {
    return 'Data exported to $path';
  }

  @override
  String get backupExportError => 'Error exporting data';

  @override
  String backupImportConfirm(int bookmarks, int tags) {
    return 'If you import this file, it will replace all your bookmarks with $bookmarks bookmark(s) and $tags tag(s). Import?';
  }

  @override
  String get backupImportAction => 'Import';

  @override
  String get backupImportInvalid =>
      'Invalid backup file (or unable to read backup file).';

  @override
  String get backupImportPermission =>
      'Unable to read backup file due to permissions error.';

  @override
  String get backupImportDone => 'Import complete';

  @override
  String get backupImportConfirmExtras =>
      'It will also replace your notes, ayah and hadith tags, hadith bookmarks, reading sessions, Tasbih, calendar notes, Hisnul Muslim and activity history with the ones in this file.';

  @override
  String get backupImportRestart =>
      'Import complete. The app will now close. Open it again to see all your restored data.';
}
