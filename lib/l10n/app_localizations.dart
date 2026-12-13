import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';
import 'app_localizations_so.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
    Locale('so'),
  ];

  /// App name shown by the OS task switcher.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get appTitle;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// Upper-case Cancel used by the Settings pickers.
  ///
  /// In en, this message translates to:
  /// **'CANCEL'**
  String get commonCancelUpper;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @commonRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get commonRemove;

  /// No description provided for @commonClose.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// No description provided for @commonSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get commonSearch;

  /// No description provided for @commonClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get commonClear;

  /// No description provided for @commonTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get commonTryAgain;

  /// No description provided for @commonRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get commonRetry;

  /// No description provided for @commonOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// No description provided for @commonAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get commonAdd;

  /// No description provided for @commonCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get commonCreate;

  /// No description provided for @commonRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get commonRename;

  /// No description provided for @commonRestart.
  ///
  /// In en, this message translates to:
  /// **'Restart'**
  String get commonRestart;

  /// No description provided for @commonReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get commonReset;

  /// No description provided for @commonUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get commonUndo;

  /// No description provided for @commonClearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get commonClearAll;

  /// No description provided for @commonNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get commonNext;

  /// No description provided for @commonGo.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get commonGo;

  /// No description provided for @commonMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get commonMore;

  /// No description provided for @commonToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get commonToday;

  /// No description provided for @commonSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get commonSettings;

  /// No description provided for @commonPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get commonPlay;

  /// No description provided for @commonPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get commonPause;

  /// No description provided for @commonResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get commonResume;

  /// No description provided for @commonStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get commonStop;

  /// No description provided for @commonPreparing.
  ///
  /// In en, this message translates to:
  /// **'Preparing…'**
  String get commonPreparing;

  /// No description provided for @commonNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get commonNote;

  /// No description provided for @commonTag.
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get commonTag;

  /// No description provided for @commonTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get commonTags;

  /// No description provided for @commonNewTag.
  ///
  /// In en, this message translates to:
  /// **'New Tag'**
  String get commonNewTag;

  /// No description provided for @commonShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get commonShare;

  /// No description provided for @commonCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get commonCopy;

  /// No description provided for @commonDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get commonDownloaded;

  /// No description provided for @commonComingSoon.
  ///
  /// In en, this message translates to:
  /// **'We\'re working on this feature. Check back soon.'**
  String get commonComingSoon;

  /// No description provided for @commonPage.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get commonPage;

  /// No description provided for @commonPageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String commonPageNumber(int page);

  /// No description provided for @commonSurah.
  ///
  /// In en, this message translates to:
  /// **'Surah'**
  String get commonSurah;

  /// A surah title from its transliterated name, e.g. "Surah Al-Faatiha".
  ///
  /// In en, this message translates to:
  /// **'Surah {name}'**
  String commonSurahTitle(String name);

  /// No description provided for @commonJuzNumber.
  ///
  /// In en, this message translates to:
  /// **'Juz\' {number}'**
  String commonJuzNumber(int number);

  /// No description provided for @commonJuzPlain.
  ///
  /// In en, this message translates to:
  /// **'Juz {number}'**
  String commonJuzPlain(int number);

  /// No description provided for @commonAyahNumber.
  ///
  /// In en, this message translates to:
  /// **'Ayah {number}'**
  String commonAyahNumber(int number);

  /// No description provided for @commonMakki.
  ///
  /// In en, this message translates to:
  /// **'Makki'**
  String get commonMakki;

  /// No description provided for @commonMadani.
  ///
  /// In en, this message translates to:
  /// **'Madani'**
  String get commonMadani;

  /// No description provided for @commonHadith.
  ///
  /// In en, this message translates to:
  /// **'Hadith'**
  String get commonHadith;

  /// No description provided for @commonSessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get commonSessions;

  /// No description provided for @commonNewSession.
  ///
  /// In en, this message translates to:
  /// **'New session'**
  String get commonNewSession;

  /// No description provided for @commonNoReadingSessions.
  ///
  /// In en, this message translates to:
  /// **'No reading sessions yet'**
  String get commonNoReadingSessions;

  /// No description provided for @commonNoReadingSessionsHint.
  ///
  /// In en, this message translates to:
  /// **'Create one to keep a separate reading position for daily reading, memorisation review, or study.'**
  String get commonNoReadingSessionsHint;

  /// No description provided for @commonCouldNotSaveTag.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save \"{name}\". Try again.'**
  String commonCouldNotSaveTag(String name);

  /// No description provided for @commonNoTagsYet.
  ///
  /// In en, this message translates to:
  /// **'No tags yet — create one below.'**
  String get commonNoTagsYet;

  /// No description provided for @commonTranslation.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get commonTranslation;

  /// No description provided for @commonShowTranslation.
  ///
  /// In en, this message translates to:
  /// **'Show translation'**
  String get commonShowTranslation;

  /// No description provided for @commonHideTranslation.
  ///
  /// In en, this message translates to:
  /// **'Hide translation'**
  String get commonHideTranslation;

  /// No description provided for @commonSearchLanguageOrTranslator.
  ///
  /// In en, this message translates to:
  /// **'Search language or translator'**
  String get commonSearchLanguageOrTranslator;

  /// No description provided for @commonNoTranslationsMatch.
  ///
  /// In en, this message translates to:
  /// **'No translations match \"{query}\".'**
  String commonNoTranslationsMatch(String query);

  /// No description provided for @commonCantLoadTranslations.
  ///
  /// In en, this message translates to:
  /// **'Can\'t load the list of translations.\nCheck your connection and try again.'**
  String get commonCantLoadTranslations;

  /// No description provided for @commonRightToLeft.
  ///
  /// In en, this message translates to:
  /// **'{language}  ·  right-to-left'**
  String commonRightToLeft(String language);

  /// No description provided for @commonJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get commonJustNow;

  /// No description provided for @commonJustNowCapital.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get commonJustNowCapital;

  /// No description provided for @commonMinutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String commonMinutesAgo(int minutes);

  /// No description provided for @commonHoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String commonHoursAgo(int hours);

  /// No description provided for @commonDaysAgo.
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String commonDaysAgo(int days);

  /// No description provided for @commonWeeksAgo.
  ///
  /// In en, this message translates to:
  /// **'{weeks}w ago'**
  String commonWeeksAgo(int weeks);

  /// No description provided for @commonMonthsAgo.
  ///
  /// In en, this message translates to:
  /// **'{months}mo ago'**
  String commonMonthsAgo(int months);

  /// No description provided for @commonYearsAgo.
  ///
  /// In en, this message translates to:
  /// **'{years}y ago'**
  String commonYearsAgo(int years);

  /// No description provided for @audioDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download the audio — check your connection and try again.'**
  String get audioDownloadFailed;

  /// No description provided for @audioPlaybackFailed.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong playing this audio.'**
  String get audioPlaybackFailed;

  /// No description provided for @audioInsufficientStorage.
  ///
  /// In en, this message translates to:
  /// **'Not enough storage to download this audio: needs {needed}, only {available} free.'**
  String audioInsufficientStorage(String needed, String available);

  /// No description provided for @khatmaReminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Haven\'t read your Khatma today'**
  String get khatmaReminderTitle;

  /// No description provided for @khatmaReminderBody.
  ///
  /// In en, this message translates to:
  /// **'Pick up your Mushaf before the day is over.'**
  String get khatmaReminderBody;

  /// No description provided for @khatmaReminderChannelName.
  ///
  /// In en, this message translates to:
  /// **'Khatma reminder'**
  String get khatmaReminderChannelName;

  /// No description provided for @khatmaReminderChannelDescription.
  ///
  /// In en, this message translates to:
  /// **'Reminds you when you haven\'t read your Khatma yet today'**
  String get khatmaReminderChannelDescription;

  /// No description provided for @settingsSectionDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get settingsSectionDisplay;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get settingsLanguage;

  /// No description provided for @settingsLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The language of the app\'s menus and buttons'**
  String get settingsLanguageSubtitle;

  /// No description provided for @settingsDarkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get settingsDarkMode;

  /// No description provided for @settingsDarkModeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Invert the page for low light'**
  String get settingsDarkModeSubtitle;

  /// No description provided for @settingsSectionDownloadOptions.
  ///
  /// In en, this message translates to:
  /// **'Download Options'**
  String get settingsSectionDownloadOptions;

  /// No description provided for @settingsStreaming.
  ///
  /// In en, this message translates to:
  /// **'Streaming'**
  String get settingsStreaming;

  /// No description provided for @settingsStreamingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Stream audio instead of downloading'**
  String get settingsStreamingSubtitle;

  /// No description provided for @settingsDownloadAmount.
  ///
  /// In en, this message translates to:
  /// **'Download amount'**
  String get settingsDownloadAmount;

  /// No description provided for @settingsDownloadAmountSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Preferred download amount for non-gapless audio'**
  String get settingsDownloadAmountSubtitle;

  /// No description provided for @audioManagerTitle.
  ///
  /// In en, this message translates to:
  /// **'Audio Manager'**
  String get audioManagerTitle;

  /// No description provided for @settingsAudioManagerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Download or delete recitations and Tafsiir'**
  String get settingsAudioManagerSubtitle;

  /// No description provided for @settingsSectionReadingPreferences.
  ///
  /// In en, this message translates to:
  /// **'Reading Preferences'**
  String get settingsSectionReadingPreferences;

  /// No description provided for @settingsPageTypeExperimental.
  ///
  /// In en, this message translates to:
  /// **'Page Type (experimental)'**
  String get settingsPageTypeExperimental;

  /// No description provided for @settingsPageTypeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select the type of reading pages'**
  String get settingsPageTypeSubtitle;

  /// No description provided for @settingsPageType.
  ///
  /// In en, this message translates to:
  /// **'Page Type'**
  String get settingsPageType;

  /// No description provided for @settingsKhatmaScrolling.
  ///
  /// In en, this message translates to:
  /// **'Khatma (Scrolling)'**
  String get settingsKhatmaScrolling;

  /// No description provided for @settingsKhatmaScrollingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The unit the reader moves through'**
  String get settingsKhatmaScrollingSubtitle;

  /// No description provided for @settingsNotify.
  ///
  /// In en, this message translates to:
  /// **'Notify'**
  String get settingsNotify;

  /// No description provided for @settingsNotifySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Remind me if I haven\'t read my Khatma'**
  String get settingsNotifySubtitle;

  /// No description provided for @settingsShowPageInfo.
  ///
  /// In en, this message translates to:
  /// **'Show page info'**
  String get settingsShowPageInfo;

  /// No description provided for @settingsShowPageInfoSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Overlay page number, Surah name, and Juz\' number while reading'**
  String get settingsShowPageInfoSubtitle;

  /// No description provided for @settingsDisplayMarkerPopups.
  ///
  /// In en, this message translates to:
  /// **'Display marker popups'**
  String get settingsDisplayMarkerPopups;

  /// No description provided for @settingsDisplayMarkerPopupsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Display popup on reaching juz\', hizb, etc.'**
  String get settingsDisplayMarkerPopupsSubtitle;

  /// No description provided for @settingsHighlightBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Highlight bookmarks'**
  String get settingsHighlightBookmarks;

  /// No description provided for @settingsHighlightBookmarksSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Highlight bookmarked ayahs while reading'**
  String get settingsHighlightBookmarksSubtitle;

  /// No description provided for @settingsVolumeKeyNavigation.
  ///
  /// In en, this message translates to:
  /// **'Volume key navigation'**
  String get settingsVolumeKeyNavigation;

  /// No description provided for @settingsVolumeKeyNavigationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Navigate between pages using volume keys'**
  String get settingsVolumeKeyNavigationSubtitle;

  /// No description provided for @settingsSectionSubacOptions.
  ///
  /// In en, this message translates to:
  /// **'Subac AI Options'**
  String get settingsSectionSubacOptions;

  /// No description provided for @settingsSubacRange.
  ///
  /// In en, this message translates to:
  /// **'Range'**
  String get settingsSubacRange;

  /// No description provided for @settingsSubacRangeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Preselected when Subac AI opens'**
  String get settingsSubacRangeSubtitle;

  /// No description provided for @settingsSubacStartFrom.
  ///
  /// In en, this message translates to:
  /// **'Start from'**
  String get settingsSubacStartFrom;

  /// No description provided for @settingsSubacStartFromSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Where a session begins'**
  String get settingsSubacStartFromSubtitle;

  /// No description provided for @settingsSubacFirstReciter.
  ///
  /// In en, this message translates to:
  /// **'First reciter'**
  String get settingsSubacFirstReciter;

  /// No description provided for @settingsSubacFirstReciterSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Who takes the first verse'**
  String get settingsSubacFirstReciterSubtitle;

  /// No description provided for @settingsSubacFirstReciterDialog.
  ///
  /// In en, this message translates to:
  /// **'Subac AI first reciter'**
  String get settingsSubacFirstReciterDialog;

  /// No description provided for @subacGettingReady.
  ///
  /// In en, this message translates to:
  /// **'Getting ready'**
  String get subacGettingReady;

  /// No description provided for @subacWhoReciter.
  ///
  /// In en, this message translates to:
  /// **'Reciter'**
  String get subacWhoReciter;

  /// No description provided for @subacWhoYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get subacWhoYou;

  /// No description provided for @scrollingModeContinuous.
  ///
  /// In en, this message translates to:
  /// **'Non-stop'**
  String get scrollingModeContinuous;

  /// No description provided for @scrollingModeThuluth.
  ///
  /// In en, this message translates to:
  /// **'Thuluth'**
  String get scrollingModeThuluth;

  /// No description provided for @scrollingModeJalad.
  ///
  /// In en, this message translates to:
  /// **'Jalad'**
  String get scrollingModeJalad;

  /// No description provided for @scrollingModeSedexJuz.
  ///
  /// In en, this message translates to:
  /// **'Sedex Juz'**
  String get scrollingModeSedexJuz;

  /// No description provided for @scrollingModeLabaJuz.
  ///
  /// In en, this message translates to:
  /// **'Laba Juz'**
  String get scrollingModeLabaJuz;

  /// No description provided for @scrollingModeJuz.
  ///
  /// In en, this message translates to:
  /// **'Juz\''**
  String get scrollingModeJuz;

  /// No description provided for @scrollingModeXisbi.
  ///
  /// In en, this message translates to:
  /// **'Xisbi'**
  String get scrollingModeXisbi;

  /// No description provided for @scrollingModeContinuousDescription.
  ///
  /// In en, this message translates to:
  /// **'Read straight through, from one Juz\' or Hizb into the next'**
  String get scrollingModeContinuousDescription;

  /// No description provided for @scrollingModeThuluthDescription.
  ///
  /// In en, this message translates to:
  /// **'The Quran split into three equal parts'**
  String get scrollingModeThuluthDescription;

  /// No description provided for @scrollingModeJaladDescription.
  ///
  /// In en, this message translates to:
  /// **'Seven bound volumes, one for each day of the week'**
  String get scrollingModeJaladDescription;

  /// No description provided for @scrollingModeSedexJuzDescription.
  ///
  /// In en, this message translates to:
  /// **'Ten groups of three Juz\' each'**
  String get scrollingModeSedexJuzDescription;

  /// No description provided for @scrollingModeLabaJuzDescription.
  ///
  /// In en, this message translates to:
  /// **'Fifteen groups of two Juz\' each'**
  String get scrollingModeLabaJuzDescription;

  /// No description provided for @scrollingModeJuzDescription.
  ///
  /// In en, this message translates to:
  /// **'Thirty equal parts of the Quran'**
  String get scrollingModeJuzDescription;

  /// No description provided for @scrollingModeXisbiDescription.
  ///
  /// In en, this message translates to:
  /// **'Sixty parts, two to a Juz\''**
  String get scrollingModeXisbiDescription;

  /// Button that carries the reader into the next unit, e.g. "Next Juz'".
  ///
  /// In en, this message translates to:
  /// **'Next {unit}'**
  String scrollingModeNext(String unit);

  /// No description provided for @downloadAmountPage.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get downloadAmountPage;

  /// No description provided for @downloadAmountSurahs.
  ///
  /// In en, this message translates to:
  /// **'Surahs'**
  String get downloadAmountSurahs;

  /// No description provided for @downloadAmountJuz.
  ///
  /// In en, this message translates to:
  /// **'Juz\''**
  String get downloadAmountJuz;

  /// No description provided for @mushafPageTypeClassic.
  ///
  /// In en, this message translates to:
  /// **'Classic Mushaf'**
  String get mushafPageTypeClassic;

  /// No description provided for @mushafPageTypeMadani.
  ///
  /// In en, this message translates to:
  /// **'Madani Mushaf'**
  String get mushafPageTypeMadani;

  /// No description provided for @mushafPageTypeClassicDetail.
  ///
  /// In en, this message translates to:
  /// **'Line by line, comes with the app'**
  String get mushafPageTypeClassicDetail;

  /// No description provided for @mushafPageTypeMadaniDetail.
  ///
  /// In en, this message translates to:
  /// **'King Fahd Complex print, 1441 AH'**
  String get mushafPageTypeMadaniDetail;

  /// No description provided for @mushafPageTypeIntro.
  ///
  /// In en, this message translates to:
  /// **'Choose the Mushaf your pages come from. Your place, bookmarks and notes stay the same.'**
  String get mushafPageTypeIntro;

  /// No description provided for @mushafPageTypeInUse.
  ///
  /// In en, this message translates to:
  /// **'In use'**
  String get mushafPageTypeInUse;

  /// No description provided for @mushafPageTypeUse.
  ///
  /// In en, this message translates to:
  /// **'Use this Mushaf'**
  String get mushafPageTypeUse;

  /// No description provided for @mushafPageTypeDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get mushafPageTypeDownload;

  /// No description provided for @mushafPageTypeDownloadSize.
  ///
  /// In en, this message translates to:
  /// **'Download ({size})'**
  String mushafPageTypeDownloadSize(String size);

  /// No description provided for @mushafPageTypeDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {percent}%'**
  String mushafPageTypeDownloading(int percent);

  /// No description provided for @mushafPageTypeChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking pages…'**
  String get mushafPageTypeChecking;

  /// No description provided for @mushafPageTypeFailed.
  ///
  /// In en, this message translates to:
  /// **'Download stopped. Tap to try again.'**
  String get mushafPageTypeFailed;

  /// No description provided for @mushafPageTypeCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get mushafPageTypeCancel;

  /// No description provided for @mushafPageTypePreviewUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Preview needs a connection'**
  String get mushafPageTypePreviewUnavailable;

  /// No description provided for @mushafPageTypeUpdating.
  ///
  /// In en, this message translates to:
  /// **'Getting the new print {percent}% — keep reading'**
  String mushafPageTypeUpdating(int percent);

  /// No description provided for @mushafPageTypeUpdateFailed.
  ///
  /// In en, this message translates to:
  /// **'The new print stopped downloading.'**
  String get mushafPageTypeUpdateFailed;

  /// No description provided for @subacRangePage.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get subacRangePage;

  /// No description provided for @subacRangeSurah.
  ///
  /// In en, this message translates to:
  /// **'Surah'**
  String get subacRangeSurah;

  /// No description provided for @subacRangeJuz.
  ///
  /// In en, this message translates to:
  /// **'Juz'**
  String get subacRangeJuz;

  /// No description provided for @subacStartCurrentPage.
  ///
  /// In en, this message translates to:
  /// **'Current page'**
  String get subacStartCurrentPage;

  /// No description provided for @subacStartSelectedRange.
  ///
  /// In en, this message translates to:
  /// **'Selected range'**
  String get subacStartSelectedRange;

  /// Surah row in the index: ayah count and Makki/Madani.
  ///
  /// In en, this message translates to:
  /// **'verse {count} - {type}'**
  String indexSurahSubtitle(int count, String type);

  /// No description provided for @adkarTitle.
  ///
  /// In en, this message translates to:
  /// **'Hisnul Muslim'**
  String get adkarTitle;

  /// No description provided for @adkarAllDhikr.
  ///
  /// In en, this message translates to:
  /// **'All Dhikr'**
  String get adkarAllDhikr;

  /// No description provided for @adkarFavorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get adkarFavorites;

  /// No description provided for @adkarDuasCount.
  ///
  /// In en, this message translates to:
  /// **'{count} duas'**
  String adkarDuasCount(int count);

  /// No description provided for @adkarNoFavorites.
  ///
  /// In en, this message translates to:
  /// **'No favorites yet'**
  String get adkarNoFavorites;

  /// No description provided for @adkarNoFavoritesHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the star on any Dua to save it here.'**
  String get adkarNoFavoritesHint;

  /// No description provided for @adkarSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search Hisnul Muslim'**
  String get adkarSearchHint;

  /// No description provided for @adkarNoResults.
  ///
  /// In en, this message translates to:
  /// **'No duas found'**
  String get adkarNoResults;

  /// No description provided for @adkarBack5Seconds.
  ///
  /// In en, this message translates to:
  /// **'Back 5 seconds'**
  String get adkarBack5Seconds;

  /// No description provided for @adkarFavorite.
  ///
  /// In en, this message translates to:
  /// **'Favorite'**
  String get adkarFavorite;

  /// No description provided for @adkarUnfavorite.
  ///
  /// In en, this message translates to:
  /// **'Unfavorite'**
  String get adkarUnfavorite;

  /// No description provided for @adkarRestartDuaQuestion.
  ///
  /// In en, this message translates to:
  /// **'Restart this Dua?'**
  String get adkarRestartDuaQuestion;

  /// No description provided for @adkarRestartDuaBody.
  ///
  /// In en, this message translates to:
  /// **'This clears every dhikr\'s count in \"{name}\".'**
  String adkarRestartDuaBody(String name);

  /// No description provided for @adkarFavoriteThisDua.
  ///
  /// In en, this message translates to:
  /// **'Favorite this Dua'**
  String get adkarFavoriteThisDua;

  /// No description provided for @adkarShareThisDhikr.
  ///
  /// In en, this message translates to:
  /// **'Share this dhikr'**
  String get adkarShareThisDhikr;

  /// No description provided for @adkarDhikrPosition.
  ///
  /// In en, this message translates to:
  /// **'Dhikr {index} of {total}'**
  String adkarDhikrPosition(int index, int total);

  /// No description provided for @adkarRestartDua.
  ///
  /// In en, this message translates to:
  /// **'Restart this Dua'**
  String get adkarRestartDua;

  /// No description provided for @commonDecreaseTextSize.
  ///
  /// In en, this message translates to:
  /// **'Decrease text size'**
  String get commonDecreaseTextSize;

  /// No description provided for @commonIncreaseTextSize.
  ///
  /// In en, this message translates to:
  /// **'Increase text size'**
  String get commonIncreaseTextSize;

  /// No description provided for @adkarResetDhikr.
  ///
  /// In en, this message translates to:
  /// **'Reset this dhikr'**
  String get adkarResetDhikr;

  /// No description provided for @adkarRepeatTimes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Once} =2{Twice} other{{count} times}}'**
  String adkarRepeatTimes(int count);

  /// No description provided for @adhkarMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get adhkarMorning;

  /// No description provided for @adhkarEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get adhkarEvening;

  /// No description provided for @adhkarSource.
  ///
  /// In en, this message translates to:
  /// **'From Ḥiṣn al-Muslim'**
  String get adhkarSource;

  /// No description provided for @audioSurahsDownloaded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{count} surah downloaded} other{{count} surahs downloaded}}'**
  String audioSurahsDownloaded(int count);

  /// No description provided for @audioDownloadAllSurahs.
  ///
  /// In en, this message translates to:
  /// **'Download all surahs'**
  String get audioDownloadAllSurahs;

  /// No description provided for @audioDownloadingPercent.
  ///
  /// In en, this message translates to:
  /// **'Downloading… {percent}%'**
  String audioDownloadingPercent(int percent);

  /// No description provided for @audioAllSurahsDownloaded.
  ///
  /// In en, this message translates to:
  /// **'All surahs downloaded'**
  String get audioAllSurahsDownloaded;

  /// No description provided for @audioDownloadDatabase.
  ///
  /// In en, this message translates to:
  /// **'Download database'**
  String get audioDownloadDatabase;

  /// No description provided for @audioDatabase.
  ///
  /// In en, this message translates to:
  /// **'Audio Database'**
  String get audioDatabase;

  /// No description provided for @audioDownloadedMbOfSurah.
  ///
  /// In en, this message translates to:
  /// **'Downloaded {done} MB / {total} MB of surah {surah}'**
  String audioDownloadedMbOfSurah(String done, String total, int surah);

  /// No description provided for @audioDatabaseDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Database downloaded'**
  String get audioDatabaseDownloaded;

  /// No description provided for @audioDatabaseHint.
  ///
  /// In en, this message translates to:
  /// **'Ayah timings for highlighting'**
  String get audioDatabaseHint;

  /// No description provided for @audioDeleteSurah.
  ///
  /// In en, this message translates to:
  /// **'Delete surah'**
  String get audioDeleteSurah;

  /// No description provided for @audioDownloadSurah.
  ///
  /// In en, this message translates to:
  /// **'Download surah'**
  String get audioDownloadSurah;

  /// No description provided for @audioDownloadQueued.
  ///
  /// In en, this message translates to:
  /// **'Waiting to download — tap to cancel'**
  String get audioDownloadQueued;

  /// No description provided for @audioDownloadTapToRetry.
  ///
  /// In en, this message translates to:
  /// **'Download stopped — tap to retry'**
  String get audioDownloadTapToRetry;

  /// No description provided for @audioPreviousAyah.
  ///
  /// In en, this message translates to:
  /// **'Previous ayah'**
  String get audioPreviousAyah;

  /// No description provided for @audioNextAyah.
  ///
  /// In en, this message translates to:
  /// **'Next ayah'**
  String get audioNextAyah;

  /// No description provided for @audioRepeatInfinite.
  ///
  /// In en, this message translates to:
  /// **'Repeat ayah (∞) — tap for 1×'**
  String get audioRepeatInfinite;

  /// No description provided for @audioRepeatCount.
  ///
  /// In en, this message translates to:
  /// **'Repeat ayah ({count}×) — tap for {nextCount}'**
  String audioRepeatCount(int count, String nextCount);

  /// No description provided for @audioRepeatOff.
  ///
  /// In en, this message translates to:
  /// **'Repeat ayah — tap for 2×'**
  String get audioRepeatOff;

  /// No description provided for @audioAyahRange.
  ///
  /// In en, this message translates to:
  /// **'Ayah range'**
  String get audioAyahRange;

  /// No description provided for @audioRangeFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get audioRangeFrom;

  /// No description provided for @audioRangeTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get audioRangeTo;

  /// No description provided for @audioRangeApply.
  ///
  /// In en, this message translates to:
  /// **'Play range'**
  String get audioRangeApply;

  /// No description provided for @audioRangeSetRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat range'**
  String get audioRangeSetRepeat;

  /// No description provided for @audioRangeEachRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat ayah'**
  String get audioRangeEachRepeat;

  /// No description provided for @audioRangeSpeed.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get audioRangeSpeed;

  /// No description provided for @audioRangeOnly.
  ///
  /// In en, this message translates to:
  /// **'Only play the above verses'**
  String get audioRangeOnly;

  /// No description provided for @subacResume.
  ///
  /// In en, this message translates to:
  /// **'Resume Subac AI'**
  String get subacResume;

  /// No description provided for @subacPause.
  ///
  /// In en, this message translates to:
  /// **'Pause Subac AI'**
  String get subacPause;

  /// No description provided for @audioSelectReciter.
  ///
  /// In en, this message translates to:
  /// **'Select a reciter'**
  String get audioSelectReciter;

  /// No description provided for @audioSelectReciterTitle.
  ///
  /// In en, this message translates to:
  /// **'Select a reciter'**
  String get audioSelectReciterTitle;

  /// No description provided for @audioDownloadAndPlay.
  ///
  /// In en, this message translates to:
  /// **'Download & play'**
  String get audioDownloadAndPlay;

  /// No description provided for @audioPickBeforeDownload.
  ///
  /// In en, this message translates to:
  /// **'Not on your phone yet. Choose the Sheikh first — only his audio will download.'**
  String get audioPickBeforeDownload;

  /// No description provided for @audioDownloadingProgress.
  ///
  /// In en, this message translates to:
  /// **'Downloading {completed}/{total}'**
  String audioDownloadingProgress(int completed, int total);

  /// No description provided for @audioTapToChooseReciter.
  ///
  /// In en, this message translates to:
  /// **'Tap to choose a reciter'**
  String get audioTapToChooseReciter;

  /// No description provided for @audioPlaying.
  ///
  /// In en, this message translates to:
  /// **'Playing'**
  String get audioPlaying;

  /// No description provided for @audioPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get audioPaused;

  /// No description provided for @audioReadyToPlay.
  ///
  /// In en, this message translates to:
  /// **'Ready to play'**
  String get audioReadyToPlay;

  /// No description provided for @subacStatusPaused.
  ///
  /// In en, this message translates to:
  /// **'Subac AI paused'**
  String get subacStatusPaused;

  /// No description provided for @subacStatusListen.
  ///
  /// In en, this message translates to:
  /// **'Subac AI — listen'**
  String get subacStatusListen;

  /// No description provided for @subacStatusYourTurn.
  ///
  /// In en, this message translates to:
  /// **'Subac AI — your turn'**
  String get subacStatusYourTurn;

  /// No description provided for @subacStatusComplete.
  ///
  /// In en, this message translates to:
  /// **'Subac AI complete'**
  String get subacStatusComplete;

  /// Name of the Subac AI (alternating memorisation recitation) feature.
  ///
  /// In en, this message translates to:
  /// **'Subac AI'**
  String get subacName;

  /// No description provided for @audioAllReciters.
  ///
  /// In en, this message translates to:
  /// **'All reciters'**
  String get audioAllReciters;

  /// No description provided for @audioNotDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Not downloaded'**
  String get audioNotDownloaded;

  /// No description provided for @audioSearchReciters.
  ///
  /// In en, this message translates to:
  /// **'Search reciters'**
  String get audioSearchReciters;

  /// No description provided for @audioCurrentReciter.
  ///
  /// In en, this message translates to:
  /// **'Current reciter'**
  String get audioCurrentReciter;

  /// No description provided for @audioOnThisPhone.
  ///
  /// In en, this message translates to:
  /// **'On this phone'**
  String get audioOnThisPhone;

  /// No description provided for @audioSavedTag.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get audioSavedTag;

  /// No description provided for @audioNewTag.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get audioNewTag;

  /// No description provided for @audioNewReciters.
  ///
  /// In en, this message translates to:
  /// **'New reciters'**
  String get audioNewReciters;

  /// No description provided for @tafsirNotAvailableYet.
  ///
  /// In en, this message translates to:
  /// **'Tafsiir for {surah}:{ayah} is not available yet.'**
  String tafsirNotAvailableYet(int surah, int ayah);

  /// No description provided for @tafsirNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Connect and tap Tafsiir again.'**
  String get tafsirNoInternet;

  /// No description provided for @tafsirTooSlow.
  ///
  /// In en, this message translates to:
  /// **'The internet connection is too slow. Try again on a better one.'**
  String get tafsirTooSlow;

  /// No description provided for @tafsirServerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The Tafsiir server is not responding. Try again later.'**
  String get tafsirServerUnavailable;

  /// No description provided for @tafsirNotOnServer.
  ///
  /// In en, this message translates to:
  /// **'This Tafsiir audio is not on the server yet.'**
  String get tafsirNotOnServer;

  /// No description provided for @tafsirInterrupted.
  ///
  /// In en, this message translates to:
  /// **'The download was interrupted. Tap Tafsiir to try again.'**
  String get tafsirInterrupted;

  /// No description provided for @tafsirNoSpace.
  ///
  /// In en, this message translates to:
  /// **'Not enough storage on your phone. Each Tafsiir part needs about 60 MB.'**
  String get tafsirNoSpace;

  /// No description provided for @tafsirDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not download the Tafsiir audio. Try again.'**
  String get tafsirDownloadFailed;

  /// No description provided for @tafsirNotInBuild.
  ///
  /// In en, this message translates to:
  /// **'Tafsiir audio is not available in this build'**
  String get tafsirNotInBuild;

  /// No description provided for @bookmarkSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save this bookmark. Please try again.'**
  String get bookmarkSaveFailed;

  /// No description provided for @bookmarkRemoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t remove this bookmark. Please try again.'**
  String get bookmarkRemoveFailed;

  /// No description provided for @bookmarkClearFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t clear your bookmarks. Please try again.'**
  String get bookmarkClearFailed;

  /// No description provided for @bookmarkRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t restore your bookmarks. Please try again.'**
  String get bookmarkRestoreFailed;

  /// No description provided for @sessionCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create this session. Please try again.'**
  String get sessionCreateFailed;

  /// No description provided for @sessionSwitchFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t switch reading sessions. Please try again.'**
  String get sessionSwitchFailed;

  /// No description provided for @sessionRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t rename this session. Please try again.'**
  String get sessionRenameFailed;

  /// No description provided for @sessionDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete this session. Please try again.'**
  String get sessionDeleteFailed;

  /// No description provided for @tagSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save this tag. Please try again.'**
  String get tagSaveFailed;

  /// No description provided for @tagDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete this tag. Please try again.'**
  String get tagDeleteFailed;

  /// No description provided for @tagsClearAllBookmarksQuestion.
  ///
  /// In en, this message translates to:
  /// **'Clear all bookmarks?'**
  String get tagsClearAllBookmarksQuestion;

  /// No description provided for @tagsClearAllBookmarksBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{This removes 1 bookmark from every Surah. You can undo it straight after.} other{This removes {count} bookmarks from every Surah. You can undo it straight after.}}'**
  String tagsClearAllBookmarksBody(int count);

  /// No description provided for @tagsClearedBookmarks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Cleared 1 bookmark} other{Cleared {count} bookmarks}}'**
  String tagsClearedBookmarks(int count);

  /// No description provided for @tagsDeleteTagQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String tagsDeleteTagQuestion(String name);

  /// No description provided for @tagsDeleteTagBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the tag and every ayah link saved under it. Your bookmarks are not affected.'**
  String get tagsDeleteTagBody;

  /// No description provided for @tagsNothingSaved.
  ///
  /// In en, this message translates to:
  /// **'Nothing saved yet'**
  String get tagsNothingSaved;

  /// No description provided for @tagsNothingSavedHint.
  ///
  /// In en, this message translates to:
  /// **'Bookmark a page from the reader, or long-press an ayah and tag it, and it will show up here.'**
  String get tagsNothingSavedHint;

  /// No description provided for @tagsLastPage.
  ///
  /// In en, this message translates to:
  /// **'Last page'**
  String get tagsLastPage;

  /// No description provided for @tagsAyahBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Ayah Bookmarks'**
  String get tagsAyahBookmarks;

  /// No description provided for @tagsEnterName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get tagsEnterName;

  /// No description provided for @tagsName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get tagsName;

  /// No description provided for @tagsNoAyahsYet.
  ///
  /// In en, this message translates to:
  /// **'No ayahs yet'**
  String get tagsNoAyahsYet;

  /// No description provided for @tagsAyahCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 ayah} other{{count} ayahs}}'**
  String tagsAyahCount(int count);

  /// No description provided for @tagsNoAyahsTagged.
  ///
  /// In en, this message translates to:
  /// **'No ayahs tagged yet.'**
  String get tagsNoAyahsTagged;

  /// No description provided for @tagsDeleteTag.
  ///
  /// In en, this message translates to:
  /// **'Delete tag'**
  String get tagsDeleteTag;

  /// No description provided for @tagsAyahTitle.
  ///
  /// In en, this message translates to:
  /// **'{surah} — Ayah {number}'**
  String tagsAyahTitle(String surah, int number);

  /// No description provided for @tagsPageAndAge.
  ///
  /// In en, this message translates to:
  /// **'Page {page} · {age}'**
  String tagsPageAndAge(int page, String age);

  /// No description provided for @tagsRemoveTag.
  ///
  /// In en, this message translates to:
  /// **'Remove tag'**
  String get tagsRemoveTag;

  /// No description provided for @bookmarkAyahJuzAge.
  ///
  /// In en, this message translates to:
  /// **'Ayah {ayah} · Juz\' {juz} · {age}'**
  String bookmarkAyahJuzAge(int ayah, int juz, String age);

  /// No description provided for @bookmarkRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove bookmark'**
  String get bookmarkRemove;

  /// No description provided for @sessionsRenameSession.
  ///
  /// In en, this message translates to:
  /// **'Rename session'**
  String get sessionsRenameSession;

  /// No description provided for @sessionsTitleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Daily Juz\''**
  String get sessionsTitleHint;

  /// No description provided for @sessionsKindTitle.
  ///
  /// In en, this message translates to:
  /// **'{kind} sessions'**
  String sessionsKindTitle(String kind);

  /// No description provided for @sessionsNewKindSession.
  ///
  /// In en, this message translates to:
  /// **'New {kind} session'**
  String sessionsNewKindSession(String kind);

  /// No description provided for @sessionsActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get sessionsActive;

  /// No description provided for @sessionsHadithUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Hadith unavailable'**
  String get sessionsHadithUnavailable;

  /// No description provided for @hadithEmptyChapterTitle.
  ///
  /// In en, this message translates to:
  /// **'No hadiths here yet'**
  String get hadithEmptyChapterTitle;

  /// No description provided for @hadithEmptyChapterBody.
  ///
  /// In en, this message translates to:
  /// **'This chapter\'s hadiths aren\'t included in the current data.'**
  String get hadithEmptyChapterBody;

  /// No description provided for @hadithMyFiles.
  ///
  /// In en, this message translates to:
  /// **'My files'**
  String get hadithMyFiles;

  /// No description provided for @hadithNoSavedFiles.
  ///
  /// In en, this message translates to:
  /// **'No saved files yet'**
  String get hadithNoSavedFiles;

  /// No description provided for @hadithNoSavedFilesHint.
  ///
  /// In en, this message translates to:
  /// **'Save hadiths into folders from the reader menu.'**
  String get hadithNoSavedFilesHint;

  /// No description provided for @hadithNoLongerAvailable.
  ///
  /// In en, this message translates to:
  /// **'This hadith is no longer available'**
  String get hadithNoLongerAvailable;

  /// No description provided for @hadithBookmarksEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No saved hadiths yet'**
  String get hadithBookmarksEmptyTitle;

  /// No description provided for @hadithBookmarksEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the bookmark button while reading a hadith to save it here.'**
  String get hadithBookmarksEmptyHint;

  /// No description provided for @hadithRecentSearches.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get hadithRecentSearches;

  /// No description provided for @hadithNavSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get hadithNavSaved;

  /// No description provided for @hadithSavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Saved hadiths'**
  String get hadithSavedTitle;

  /// No description provided for @hadithClearAllSavedQuestion.
  ///
  /// In en, this message translates to:
  /// **'Clear all saved hadiths?'**
  String get hadithClearAllSavedQuestion;

  /// No description provided for @hadithClearAllBookmarksBody.
  ///
  /// In en, this message translates to:
  /// **'This removes {count, plural, =1{1 saved hadith} other{{count} saved hadiths}}. You can undo it straight after.'**
  String hadithClearAllBookmarksBody(int count);

  /// No description provided for @commonCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get commonCopied;

  /// No description provided for @commonFeatureNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'This feature is not available yet'**
  String get commonFeatureNotAvailable;

  /// No description provided for @hadithTableOfContents.
  ///
  /// In en, this message translates to:
  /// **'Table of contents'**
  String get hadithTableOfContents;

  /// No description provided for @hadithBaabList.
  ///
  /// In en, this message translates to:
  /// **'Chapters (Baab)'**
  String get hadithBaabList;

  /// No description provided for @hadithBeforeFirstBaab.
  ///
  /// In en, this message translates to:
  /// **'Before the first chapter'**
  String get hadithBeforeFirstBaab;

  /// No description provided for @hadithBaabHeadingOnly.
  ///
  /// In en, this message translates to:
  /// **'Heading only — no hadith'**
  String get hadithBaabHeadingOnly;

  /// No description provided for @hadithGoToNumber.
  ///
  /// In en, this message translates to:
  /// **'Go to hadith number'**
  String get hadithGoToNumber;

  /// No description provided for @hadithSearchInBookHint.
  ///
  /// In en, this message translates to:
  /// **'Search in {book}'**
  String hadithSearchInBookHint(String book);

  /// No description provided for @commonNoResults.
  ///
  /// In en, this message translates to:
  /// **'No results'**
  String get commonNoResults;

  /// No description provided for @hadithNoResultsHint.
  ///
  /// In en, this message translates to:
  /// **'Try another word, or the hadith number directly.'**
  String get hadithNoResultsHint;

  /// No description provided for @hadithNavHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get hadithNavHome;

  /// No description provided for @hadithStartOver.
  ///
  /// In en, this message translates to:
  /// **'Start from the beginning'**
  String get hadithStartOver;

  /// No description provided for @hadithStartOverMessage.
  ///
  /// In en, this message translates to:
  /// **'Forget the hadith you were reading? Hadith will open on the books list until you read another.'**
  String get hadithStartOverMessage;

  /// No description provided for @hadithStartOverConfirm.
  ///
  /// In en, this message translates to:
  /// **'Start over'**
  String get hadithStartOverConfirm;

  /// No description provided for @hadithStartOverDone.
  ///
  /// In en, this message translates to:
  /// **'Reading position cleared.'**
  String get hadithStartOverDone;

  /// No description provided for @hadithNavBooks.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get hadithNavBooks;

  /// No description provided for @hadithNavSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get hadithNavSearch;

  /// No description provided for @hadithNavHomeSemantic.
  ///
  /// In en, this message translates to:
  /// **'Hadith books'**
  String get hadithNavHomeSemantic;

  /// No description provided for @hadithNavBooksSemantic.
  ///
  /// In en, this message translates to:
  /// **'Chapters of this book'**
  String get hadithNavBooksSemantic;

  /// No description provided for @hadithNavSearchSemantic.
  ///
  /// In en, this message translates to:
  /// **'Search the hadith collections'**
  String get hadithNavSearchSemantic;

  /// No description provided for @hadithNavSessionsSemantic.
  ///
  /// In en, this message translates to:
  /// **'Reading sessions'**
  String get hadithNavSessionsSemantic;

  /// No description provided for @hadithNavMoreSemantic.
  ///
  /// In en, this message translates to:
  /// **'More reading actions'**
  String get hadithNavMoreSemantic;

  /// No description provided for @hadithSearchInThisBook.
  ///
  /// In en, this message translates to:
  /// **'Search in this book'**
  String get hadithSearchInThisBook;

  /// No description provided for @hadithCopyTakhrij.
  ///
  /// In en, this message translates to:
  /// **'Copy the scholarly citation'**
  String get hadithCopyTakhrij;

  /// No description provided for @hadithShare.
  ///
  /// In en, this message translates to:
  /// **'Share the hadith'**
  String get hadithShare;

  /// No description provided for @hadithCreateFolder.
  ///
  /// In en, this message translates to:
  /// **'Create a new folder'**
  String get hadithCreateFolder;

  /// No description provided for @hadithNoNarratorInfo.
  ///
  /// In en, this message translates to:
  /// **'No biography available for this narrator'**
  String get hadithNoNarratorInfo;

  /// No description provided for @hadithNoNarratorInfoBody.
  ///
  /// In en, this message translates to:
  /// **'Narrator biographies aren\'t included in the current data.'**
  String get hadithNoNarratorInfoBody;

  /// No description provided for @hadithListen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get hadithListen;

  /// No description provided for @hadithListenTooltip.
  ///
  /// In en, this message translates to:
  /// **'Listen to this hadith'**
  String get hadithListenTooltip;

  /// No description provided for @hadithMeaning.
  ///
  /// In en, this message translates to:
  /// **'Meaning'**
  String get hadithMeaning;

  /// No description provided for @hadithMeaningTooltip.
  ///
  /// In en, this message translates to:
  /// **'Listen to the meaning'**
  String get hadithMeaningTooltip;

  /// No description provided for @hadithTranslate.
  ///
  /// In en, this message translates to:
  /// **'Translate'**
  String get hadithTranslate;

  /// No description provided for @hadithTranslateTooltip.
  ///
  /// In en, this message translates to:
  /// **'Translate this hadith'**
  String get hadithTranslateTooltip;

  /// No description provided for @hadithNoteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add a note on this hadith'**
  String get hadithNoteTooltip;

  /// No description provided for @hadithTagTooltip.
  ///
  /// In en, this message translates to:
  /// **'Tag this hadith'**
  String get hadithTagTooltip;

  /// No description provided for @hadithSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search Hadith (Arabic, English or number)'**
  String get hadithSearchHint;

  /// No description provided for @hadithSearchTitle.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get hadithSearchTitle;

  /// No description provided for @hadithSearchTabHadith.
  ///
  /// In en, this message translates to:
  /// **'Hadith'**
  String get hadithSearchTabHadith;

  /// No description provided for @hadithSearchTabNarrators.
  ///
  /// In en, this message translates to:
  /// **'Narrators'**
  String get hadithSearchTabNarrators;

  /// No description provided for @hadithSearchTabBaabs.
  ///
  /// In en, this message translates to:
  /// **'Chapters'**
  String get hadithSearchTabBaabs;

  /// No description provided for @hadithSearchButton.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get hadithSearchButton;

  /// No description provided for @hadithSearchFieldHint.
  ///
  /// In en, this message translates to:
  /// **'Type a search word'**
  String get hadithSearchFieldHint;

  /// No description provided for @hadithSearchIntroHadithTitle.
  ///
  /// In en, this message translates to:
  /// **'Search by hadith'**
  String get hadithSearchIntroHadithTitle;

  /// No description provided for @hadithSearchIntroHadithBody.
  ///
  /// In en, this message translates to:
  /// **'Type a hadith, part of one, or its number to see the hadiths that match'**
  String get hadithSearchIntroHadithBody;

  /// No description provided for @hadithSearchIntroNarratorsTitle.
  ///
  /// In en, this message translates to:
  /// **'Search by narrator'**
  String get hadithSearchIntroNarratorsTitle;

  /// No description provided for @hadithSearchIntroNarratorsBody.
  ///
  /// In en, this message translates to:
  /// **'Type a narrator\'s name to see the hadiths whose chain includes them'**
  String get hadithSearchIntroNarratorsBody;

  /// No description provided for @hadithSearchIntroBaabsTitle.
  ///
  /// In en, this message translates to:
  /// **'Search chapters'**
  String get hadithSearchIntroBaabsTitle;

  /// No description provided for @hadithSearchIntroBaabsBody.
  ///
  /// In en, this message translates to:
  /// **'Type a word from a chapter (Baab) title to see the chapters that match'**
  String get hadithSearchIntroBaabsBody;

  /// No description provided for @hadithSearchNoBaabs.
  ///
  /// In en, this message translates to:
  /// **'No chapter found'**
  String get hadithSearchNoBaabs;

  /// No description provided for @hadithNotFound.
  ///
  /// In en, this message translates to:
  /// **'No hadith found'**
  String get hadithNotFound;

  /// No description provided for @hadithNotFoundWords.
  ///
  /// In en, this message translates to:
  /// **'Try different words, in Arabic or English.'**
  String get hadithNotFoundWords;

  /// No description provided for @hadithNotFoundNumber.
  ///
  /// In en, this message translates to:
  /// **'No hadith carries that number. Try another.'**
  String get hadithNotFoundNumber;

  /// No description provided for @hadithNarratedBy.
  ///
  /// In en, this message translates to:
  /// **'Narrated {narrator}'**
  String hadithNarratedBy(String narrator);

  /// No description provided for @hadithNoTranslation.
  ///
  /// In en, this message translates to:
  /// **'No translation available'**
  String get hadithNoTranslation;

  /// No description provided for @hadithNoTranslationBody.
  ///
  /// In en, this message translates to:
  /// **'This hadith has no bundled English translation on this device.'**
  String get hadithNoTranslationBody;

  /// No description provided for @hadithNumberNotInBook.
  ///
  /// In en, this message translates to:
  /// **'There\'s no hadith with that number in this book'**
  String get hadithNumberNotInBook;

  /// No description provided for @hadithNumberNotInBookRange.
  ///
  /// In en, this message translates to:
  /// **'There\'s no hadith with that number in this book ({range})'**
  String hadithNumberNotInBookRange(String range);

  /// No description provided for @hadithNumberLabel.
  ///
  /// In en, this message translates to:
  /// **'Hadith number'**
  String get hadithNumberLabel;

  /// No description provided for @hadithNumberRangeHint.
  ///
  /// In en, this message translates to:
  /// **'Hadith number ({range})'**
  String hadithNumberRangeHint(String range);

  /// No description provided for @hadithAudioListen.
  ///
  /// In en, this message translates to:
  /// **'Listen to this hadith'**
  String get hadithAudioListen;

  /// No description provided for @hadithAudioTrackTitle.
  ///
  /// In en, this message translates to:
  /// **'{book}, hadith {number}'**
  String hadithAudioTrackTitle(String book, String number);

  /// No description provided for @hadithTextAudio.
  ///
  /// In en, this message translates to:
  /// **'Hadith text'**
  String get hadithTextAudio;

  /// No description provided for @hadithExplanationSheikh.
  ///
  /// In en, this message translates to:
  /// **'Sh Cabdillaahi Cali Geelle'**
  String get hadithExplanationSheikh;

  /// No description provided for @hadithExplanationNotOnServer.
  ///
  /// In en, this message translates to:
  /// **'The explanation of this hadith is not on the server yet.'**
  String get hadithExplanationNotOnServer;

  /// No description provided for @hadithAudioPlayThis.
  ///
  /// In en, this message translates to:
  /// **'Play the hadith on screen'**
  String get hadithAudioPlayThis;

  /// No description provided for @hadithAudioLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading audio…'**
  String get hadithAudioLoading;

  /// No description provided for @hadithAudioNotRecorded.
  ///
  /// In en, this message translates to:
  /// **'This hadith hasn\'t been recorded yet.'**
  String get hadithAudioNotRecorded;

  /// No description provided for @hadithAudioNoInternet.
  ///
  /// In en, this message translates to:
  /// **'No internet connection. Connect and try again.'**
  String get hadithAudioNoInternet;

  /// No description provided for @hadithAudioServerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The audio server is not responding. Try again later.'**
  String get hadithAudioServerUnavailable;

  /// No description provided for @hadithAudioNoSpace.
  ///
  /// In en, this message translates to:
  /// **'Not enough storage on your phone to load this audio.'**
  String get hadithAudioNoSpace;

  /// No description provided for @hadithAudioBackSeconds.
  ///
  /// In en, this message translates to:
  /// **'Back {seconds} seconds'**
  String hadithAudioBackSeconds(int seconds);

  /// No description provided for @hadithAudioForwardSeconds.
  ///
  /// In en, this message translates to:
  /// **'Forward {seconds} seconds'**
  String hadithAudioForwardSeconds(int seconds);

  /// No description provided for @hadithAudioNumber.
  ///
  /// In en, this message translates to:
  /// **'Hadith {number}'**
  String hadithAudioNumber(String number);

  /// No description provided for @hadithAudioPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous hadith'**
  String get hadithAudioPrevious;

  /// No description provided for @hadithAudioNext.
  ///
  /// In en, this message translates to:
  /// **'Next hadith'**
  String get hadithAudioNext;

  /// No description provided for @hadithAudioRange.
  ///
  /// In en, this message translates to:
  /// **'Hadith range'**
  String get hadithAudioRange;

  /// No description provided for @hadithAudioRangeEachRepeat.
  ///
  /// In en, this message translates to:
  /// **'Repeat hadith'**
  String get hadithAudioRangeEachRepeat;

  /// No description provided for @hadithAudioRangeOnly.
  ///
  /// In en, this message translates to:
  /// **'Only play the above hadiths'**
  String get hadithAudioRangeOnly;

  /// No description provided for @hadithAudioRepeatInfinite.
  ///
  /// In en, this message translates to:
  /// **'Repeat hadith (∞) — tap for 1×'**
  String get hadithAudioRepeatInfinite;

  /// No description provided for @hadithAudioRepeatCount.
  ///
  /// In en, this message translates to:
  /// **'Repeat hadith ({count}×) — tap for {nextCount}'**
  String hadithAudioRepeatCount(int count, String nextCount);

  /// No description provided for @hadithAudioRepeatOff.
  ///
  /// In en, this message translates to:
  /// **'Repeat hadith — tap for 2×'**
  String get hadithAudioRepeatOff;

  /// No description provided for @hijriMonth1.
  ///
  /// In en, this message translates to:
  /// **'Muharram'**
  String get hijriMonth1;

  /// No description provided for @hijriMonth2.
  ///
  /// In en, this message translates to:
  /// **'Safar'**
  String get hijriMonth2;

  /// No description provided for @hijriMonth3.
  ///
  /// In en, this message translates to:
  /// **'Rabi\' al-Awwal'**
  String get hijriMonth3;

  /// No description provided for @hijriMonth4.
  ///
  /// In en, this message translates to:
  /// **'Rabi\' al-Thani'**
  String get hijriMonth4;

  /// No description provided for @hijriMonth5.
  ///
  /// In en, this message translates to:
  /// **'Jumada al-Awwal'**
  String get hijriMonth5;

  /// No description provided for @hijriMonth6.
  ///
  /// In en, this message translates to:
  /// **'Jumada al-Thani'**
  String get hijriMonth6;

  /// No description provided for @hijriMonth7.
  ///
  /// In en, this message translates to:
  /// **'Rajab'**
  String get hijriMonth7;

  /// No description provided for @hijriMonth8.
  ///
  /// In en, this message translates to:
  /// **'Sha\'ban'**
  String get hijriMonth8;

  /// No description provided for @hijriMonth9.
  ///
  /// In en, this message translates to:
  /// **'Ramadan'**
  String get hijriMonth9;

  /// No description provided for @hijriMonth10.
  ///
  /// In en, this message translates to:
  /// **'Shawwal'**
  String get hijriMonth10;

  /// No description provided for @hijriMonth11.
  ///
  /// In en, this message translates to:
  /// **'Dhu al-Qi\'dah'**
  String get hijriMonth11;

  /// No description provided for @hijriMonth12.
  ///
  /// In en, this message translates to:
  /// **'Dhu al-Hijjah'**
  String get hijriMonth12;

  /// No description provided for @gregorianMonth1.
  ///
  /// In en, this message translates to:
  /// **'January'**
  String get gregorianMonth1;

  /// No description provided for @gregorianMonth2.
  ///
  /// In en, this message translates to:
  /// **'February'**
  String get gregorianMonth2;

  /// No description provided for @gregorianMonth3.
  ///
  /// In en, this message translates to:
  /// **'March'**
  String get gregorianMonth3;

  /// No description provided for @gregorianMonth4.
  ///
  /// In en, this message translates to:
  /// **'April'**
  String get gregorianMonth4;

  /// No description provided for @gregorianMonth5.
  ///
  /// In en, this message translates to:
  /// **'May'**
  String get gregorianMonth5;

  /// No description provided for @gregorianMonth6.
  ///
  /// In en, this message translates to:
  /// **'June'**
  String get gregorianMonth6;

  /// No description provided for @gregorianMonth7.
  ///
  /// In en, this message translates to:
  /// **'July'**
  String get gregorianMonth7;

  /// No description provided for @gregorianMonth8.
  ///
  /// In en, this message translates to:
  /// **'August'**
  String get gregorianMonth8;

  /// No description provided for @gregorianMonth9.
  ///
  /// In en, this message translates to:
  /// **'September'**
  String get gregorianMonth9;

  /// No description provided for @gregorianMonth10.
  ///
  /// In en, this message translates to:
  /// **'October'**
  String get gregorianMonth10;

  /// No description provided for @gregorianMonth11.
  ///
  /// In en, this message translates to:
  /// **'November'**
  String get gregorianMonth11;

  /// No description provided for @gregorianMonth12.
  ///
  /// In en, this message translates to:
  /// **'December'**
  String get gregorianMonth12;

  /// No description provided for @weekday1.
  ///
  /// In en, this message translates to:
  /// **'Monday'**
  String get weekday1;

  /// No description provided for @weekdayShort1.
  ///
  /// In en, this message translates to:
  /// **'Mon'**
  String get weekdayShort1;

  /// No description provided for @weekday2.
  ///
  /// In en, this message translates to:
  /// **'Tuesday'**
  String get weekday2;

  /// No description provided for @weekdayShort2.
  ///
  /// In en, this message translates to:
  /// **'Tue'**
  String get weekdayShort2;

  /// No description provided for @weekday3.
  ///
  /// In en, this message translates to:
  /// **'Wednesday'**
  String get weekday3;

  /// No description provided for @weekdayShort3.
  ///
  /// In en, this message translates to:
  /// **'Wed'**
  String get weekdayShort3;

  /// No description provided for @weekday4.
  ///
  /// In en, this message translates to:
  /// **'Thursday'**
  String get weekday4;

  /// No description provided for @weekdayShort4.
  ///
  /// In en, this message translates to:
  /// **'Thu'**
  String get weekdayShort4;

  /// No description provided for @weekday5.
  ///
  /// In en, this message translates to:
  /// **'Friday'**
  String get weekday5;

  /// No description provided for @weekdayShort5.
  ///
  /// In en, this message translates to:
  /// **'Fri'**
  String get weekdayShort5;

  /// No description provided for @weekday6.
  ///
  /// In en, this message translates to:
  /// **'Saturday'**
  String get weekday6;

  /// No description provided for @weekdayShort6.
  ///
  /// In en, this message translates to:
  /// **'Sat'**
  String get weekdayShort6;

  /// No description provided for @weekday7.
  ///
  /// In en, this message translates to:
  /// **'Sunday'**
  String get weekday7;

  /// No description provided for @weekdayShort7.
  ///
  /// In en, this message translates to:
  /// **'Sun'**
  String get weekdayShort7;

  /// No description provided for @eventIslamicNewYear.
  ///
  /// In en, this message translates to:
  /// **'Islamic New Year'**
  String get eventIslamicNewYear;

  /// No description provided for @eventIslamicNewYearDescription.
  ///
  /// In en, this message translates to:
  /// **'The first day of Muharram, the start of the Hijri year.'**
  String get eventIslamicNewYearDescription;

  /// No description provided for @eventAshura.
  ///
  /// In en, this message translates to:
  /// **'Ashura'**
  String get eventAshura;

  /// No description provided for @eventAshuraDescription.
  ///
  /// In en, this message translates to:
  /// **'The 10th of Muharram, observed with fasting.'**
  String get eventAshuraDescription;

  /// No description provided for @eventMawlid.
  ///
  /// In en, this message translates to:
  /// **'Mawlid al-Nabi'**
  String get eventMawlid;

  /// No description provided for @eventMawlidDescription.
  ///
  /// In en, this message translates to:
  /// **'The traditional date for the Prophet\'s ﷺ birth.'**
  String get eventMawlidDescription;

  /// No description provided for @eventRamadanStart.
  ///
  /// In en, this message translates to:
  /// **'Start of Ramadan'**
  String get eventRamadanStart;

  /// No description provided for @eventRamadanStartDescription.
  ///
  /// In en, this message translates to:
  /// **'The first day of the fasting month.'**
  String get eventRamadanStartDescription;

  /// No description provided for @eventLaylatAlQadr.
  ///
  /// In en, this message translates to:
  /// **'Laylat al-Qadr (commonly observed)'**
  String get eventLaylatAlQadr;

  /// No description provided for @eventLaylatAlQadrDescription.
  ///
  /// In en, this message translates to:
  /// **'The Night of Decree — most commonly observed on the 27th of Ramadan, though it falls on one of the last ten odd nights and is not fixed to any single date.'**
  String get eventLaylatAlQadrDescription;

  /// No description provided for @eventEidAlFitr.
  ///
  /// In en, this message translates to:
  /// **'Eid al-Fitr'**
  String get eventEidAlFitr;

  /// No description provided for @eventEidAlFitrDescription.
  ///
  /// In en, this message translates to:
  /// **'The festival marking the end of Ramadan.'**
  String get eventEidAlFitrDescription;

  /// No description provided for @eventHajjSeason.
  ///
  /// In en, this message translates to:
  /// **'Hajj Season'**
  String get eventHajjSeason;

  /// No description provided for @eventHajjSeasonDescription.
  ///
  /// In en, this message translates to:
  /// **'The days of the Hajj pilgrimage rites.'**
  String get eventHajjSeasonDescription;

  /// No description provided for @eventDayOfArafah.
  ///
  /// In en, this message translates to:
  /// **'Day of Arafah'**
  String get eventDayOfArafah;

  /// No description provided for @eventDayOfArafahDescription.
  ///
  /// In en, this message translates to:
  /// **'The 9th of Dhu al-Hijjah, the day of Hajj\'s central rite.'**
  String get eventDayOfArafahDescription;

  /// No description provided for @eventEidAlAdha.
  ///
  /// In en, this message translates to:
  /// **'Eid al-Adha'**
  String get eventEidAlAdha;

  /// No description provided for @eventEidAlAdhaDescription.
  ///
  /// In en, this message translates to:
  /// **'The festival of sacrifice, on the 10th of Dhu al-Hijjah.'**
  String get eventEidAlAdhaDescription;

  /// No description provided for @calendarTitle.
  ///
  /// In en, this message translates to:
  /// **'Hijri Calendar'**
  String get calendarTitle;

  /// No description provided for @calendarHijriDate.
  ///
  /// In en, this message translates to:
  /// **'{day} {month} {year} AH'**
  String calendarHijriDate(int day, String month, int year);

  /// No description provided for @calendarGregorianDate.
  ///
  /// In en, this message translates to:
  /// **'{month} {day}, {year}'**
  String calendarGregorianDate(String month, int day, int year);

  /// No description provided for @calendarGregorianRangeSameMonth.
  ///
  /// In en, this message translates to:
  /// **'{month} {startDay}–{endDay}, {year}'**
  String calendarGregorianRangeSameMonth(
    String month,
    int startDay,
    int endDay,
    int year,
  );

  /// No description provided for @calendarGregorianRangeCrossMonth.
  ///
  /// In en, this message translates to:
  /// **'{startMonth} {startDay} – {endMonth} {endDay}, {year}'**
  String calendarGregorianRangeCrossMonth(
    String startMonth,
    int startDay,
    String endMonth,
    int endDay,
    int year,
  );

  /// No description provided for @calendarMonthYear.
  ///
  /// In en, this message translates to:
  /// **'{month} {year}'**
  String calendarMonthYear(String month, int year);

  /// No description provided for @calendarWeekdayDate.
  ///
  /// In en, this message translates to:
  /// **'{weekday}, {date}'**
  String calendarWeekdayDate(String weekday, String date);

  /// No description provided for @calendarEventDates.
  ///
  /// In en, this message translates to:
  /// **'{hijri} · {gregorian}'**
  String calendarEventDates(String hijri, String gregorian);

  /// No description provided for @calendarInDays.
  ///
  /// In en, this message translates to:
  /// **'in {count} d'**
  String calendarInDays(int count);

  /// No description provided for @calendarDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Dates are calculated using the tabular Islamic calendar, not confirmed moon sightings. Local announcements (e.g. for Ramadan or Eid) may fall a day earlier or later.'**
  String get calendarDisclaimer;

  /// No description provided for @calendarUpcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get calendarUpcoming;

  /// No description provided for @calendarPreviousMonth.
  ///
  /// In en, this message translates to:
  /// **'Previous month'**
  String get calendarPreviousMonth;

  /// No description provided for @calendarNextMonth.
  ///
  /// In en, this message translates to:
  /// **'Next month'**
  String get calendarNextMonth;

  /// No description provided for @calendarNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Add a personal reminder for this day…'**
  String get calendarNoteHint;

  /// No description provided for @qiblaTitle.
  ///
  /// In en, this message translates to:
  /// **'Qibla Direction'**
  String get qiblaTitle;

  /// No description provided for @qiblaServiceOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Location services are off'**
  String get qiblaServiceOffTitle;

  /// No description provided for @qiblaServiceOffBody.
  ///
  /// In en, this message translates to:
  /// **'Turn on location in your device settings so the compass can work out the Qibla direction from where you are.'**
  String get qiblaServiceOffBody;

  /// No description provided for @qiblaOpenLocationSettings.
  ///
  /// In en, this message translates to:
  /// **'Open location settings'**
  String get qiblaOpenLocationSettings;

  /// No description provided for @qiblaPermissionNeededTitle.
  ///
  /// In en, this message translates to:
  /// **'Location permission needed'**
  String get qiblaPermissionNeededTitle;

  /// No description provided for @qiblaPermissionNeededBody.
  ///
  /// In en, this message translates to:
  /// **'The Qibla compass needs your location once to work out the Kaaba\'s direction from here. Nothing is sent anywhere else — the calculation happens entirely on this device.'**
  String get qiblaPermissionNeededBody;

  /// No description provided for @qiblaAllowLocation.
  ///
  /// In en, this message translates to:
  /// **'Allow location access'**
  String get qiblaAllowLocation;

  /// No description provided for @qiblaPermissionDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Location permission denied'**
  String get qiblaPermissionDeniedTitle;

  /// No description provided for @qiblaPermissionDeniedBody.
  ///
  /// In en, this message translates to:
  /// **'Location access was turned off for this app. Enable it in Settings to use the Qibla compass.'**
  String get qiblaPermissionDeniedBody;

  /// No description provided for @qiblaOpenAppSettings.
  ///
  /// In en, this message translates to:
  /// **'Open app settings'**
  String get qiblaOpenAppSettings;

  /// No description provided for @qiblaNoPositionTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t get your location'**
  String get qiblaNoPositionTitle;

  /// No description provided for @qiblaNoPositionBody.
  ///
  /// In en, this message translates to:
  /// **'Make sure you have a clear view of the sky (or are near a window) and try again.'**
  String get qiblaNoPositionBody;

  /// No description provided for @qiblaFindingLocation.
  ///
  /// In en, this message translates to:
  /// **'Finding your location…'**
  String get qiblaFindingLocation;

  /// No description provided for @qiblaLabel.
  ///
  /// In en, this message translates to:
  /// **'Qibla'**
  String get qiblaLabel;

  /// No description provided for @qiblaHeading.
  ///
  /// In en, this message translates to:
  /// **'Heading'**
  String get qiblaHeading;

  /// No description provided for @qiblaDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get qiblaDistance;

  /// No description provided for @qiblaDistanceKm.
  ///
  /// In en, this message translates to:
  /// **'{distance} km'**
  String qiblaDistanceKm(String distance);

  /// No description provided for @qiblaNoCompass.
  ///
  /// In en, this message translates to:
  /// **'This device has no compass sensor. Face north, then turn {degrees}° clockwise to face the Kaaba.'**
  String qiblaNoCompass(int degrees);

  /// No description provided for @qiblaCalibrate.
  ///
  /// In en, this message translates to:
  /// **'Compass accuracy is low. Move your phone in a figure-8 motion, away from metal or magnets, to calibrate it.'**
  String get qiblaCalibrate;

  /// No description provided for @qiblaFacing.
  ///
  /// In en, this message translates to:
  /// **'You\'re facing the Qibla'**
  String get qiblaFacing;

  /// No description provided for @qiblaTurnAround.
  ///
  /// In en, this message translates to:
  /// **'Turn around'**
  String get qiblaTurnAround;

  /// No description provided for @qiblaTurnRight.
  ///
  /// In en, this message translates to:
  /// **'Turn right'**
  String get qiblaTurnRight;

  /// No description provided for @qiblaTurnLeft.
  ///
  /// In en, this message translates to:
  /// **'Turn left'**
  String get qiblaTurnLeft;

  /// No description provided for @tasbihTitle.
  ///
  /// In en, this message translates to:
  /// **'Tasbih'**
  String get tasbihTitle;

  /// No description provided for @tasbihChooseDhikr.
  ///
  /// In en, this message translates to:
  /// **'Choose dhikr'**
  String get tasbihChooseDhikr;

  /// No description provided for @tasbihLoops.
  ///
  /// In en, this message translates to:
  /// **'Loops'**
  String get tasbihLoops;

  /// No description provided for @tasbihTotalCount.
  ///
  /// In en, this message translates to:
  /// **'Total count'**
  String get tasbihTotalCount;

  /// No description provided for @tasbihVibrate.
  ///
  /// In en, this message translates to:
  /// **'Vibrate'**
  String get tasbihVibrate;

  /// No description provided for @tasbihSound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get tasbihSound;

  /// No description provided for @tasbihHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the circle to count · hold to undo'**
  String get tasbihHint;

  /// No description provided for @tasbihMilestones.
  ///
  /// In en, this message translates to:
  /// **'Milestones'**
  String get tasbihMilestones;

  /// No description provided for @tasbihLifetimeTotal.
  ///
  /// In en, this message translates to:
  /// **'Lifetime dhikr'**
  String get tasbihLifetimeTotal;

  /// No description provided for @tasbihMilestoneNext.
  ///
  /// In en, this message translates to:
  /// **'{remaining} more to reach {milestone}'**
  String tasbihMilestoneNext(String remaining, String milestone);

  /// No description provided for @tasbihMilestoneReached.
  ///
  /// In en, this message translates to:
  /// **'Milestone reached: {count} dhikr'**
  String tasbihMilestoneReached(String count);

  /// No description provided for @tasbihLoopComplete.
  ///
  /// In en, this message translates to:
  /// **'{dhikr} × {target} complete'**
  String tasbihLoopComplete(String dhikr, int target);

  /// No description provided for @tasbihResetQuestion.
  ///
  /// In en, this message translates to:
  /// **'Reset count?'**
  String get tasbihResetQuestion;

  /// No description provided for @tasbihResetBody.
  ///
  /// In en, this message translates to:
  /// **'This clears the count and loops for {dhikr}.'**
  String tasbihResetBody(String dhikr);

  /// No description provided for @tasbihTarget.
  ///
  /// In en, this message translates to:
  /// **'Target {target}'**
  String tasbihTarget(int target);

  /// No description provided for @tasbihAddCustom.
  ///
  /// In en, this message translates to:
  /// **'Add custom dhikr'**
  String get tasbihAddCustom;

  /// No description provided for @tasbihVibrateOnTap.
  ///
  /// In en, this message translates to:
  /// **'Vibrate when goal is reached'**
  String get tasbihVibrateOnTap;

  /// No description provided for @tasbihSoundOnTap.
  ///
  /// In en, this message translates to:
  /// **'Sound when goal is reached'**
  String get tasbihSoundOnTap;

  /// No description provided for @tasbihTargetForDhikr.
  ///
  /// In en, this message translates to:
  /// **'Target for this dhikr'**
  String get tasbihTargetForDhikr;

  /// No description provided for @tasbihPhrase.
  ///
  /// In en, this message translates to:
  /// **'Phrase'**
  String get tasbihPhrase;

  /// No description provided for @tasbihArabicOptional.
  ///
  /// In en, this message translates to:
  /// **'Arabic (optional)'**
  String get tasbihArabicOptional;

  /// No description provided for @tasbihTargetCount.
  ///
  /// In en, this message translates to:
  /// **'Target count'**
  String get tasbihTargetCount;

  /// No description provided for @tasbihCountPerTap.
  ///
  /// In en, this message translates to:
  /// **'Count per tap'**
  String get tasbihCountPerTap;

  /// No description provided for @tasbihCountPerTapHint.
  ///
  /// In en, this message translates to:
  /// **'How much each tap adds — e.g. 10 when counting on all ten fingers at once.'**
  String get tasbihCountPerTapHint;

  /// No description provided for @tasbihCustomStep.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get tasbihCustomStep;

  /// No description provided for @tasbihOfTarget.
  ///
  /// In en, this message translates to:
  /// **'of {target}'**
  String tasbihOfTarget(int target);

  /// No description provided for @toolsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get toolsTitle;

  /// No description provided for @toolsQuickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick Actions'**
  String get toolsQuickActions;

  /// No description provided for @toolsOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get toolsOn;

  /// No description provided for @libraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get libraryTitle;

  /// No description provided for @libraryLessons.
  ///
  /// In en, this message translates to:
  /// **'Lessons'**
  String get libraryLessons;

  /// No description provided for @libraryLectures.
  ///
  /// In en, this message translates to:
  /// **'Lectures'**
  String get libraryLectures;

  /// No description provided for @libraryTools.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get libraryTools;

  /// No description provided for @dailyReminderTitle.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Reminder'**
  String get dailyReminderTitle;

  /// No description provided for @dailyReminderDua.
  ///
  /// In en, this message translates to:
  /// **'Dua'**
  String get dailyReminderDua;

  /// No description provided for @fiqhTitle.
  ///
  /// In en, this message translates to:
  /// **'Fiqh al-Shafi\'i'**
  String get fiqhTitle;

  /// No description provided for @fiqhNavLabel.
  ///
  /// In en, this message translates to:
  /// **'Fiqh'**
  String get fiqhNavLabel;

  /// No description provided for @fiqhChooseLevel.
  ///
  /// In en, this message translates to:
  /// **'Choose a level'**
  String get fiqhChooseLevel;

  /// No description provided for @fiqhLevelNumber.
  ///
  /// In en, this message translates to:
  /// **'Level {number}'**
  String fiqhLevelNumber(int number);

  /// No description provided for @fiqhLevel1Name.
  ///
  /// In en, this message translates to:
  /// **'Beginners\' Stage'**
  String get fiqhLevel1Name;

  /// No description provided for @fiqhLevel2Name.
  ///
  /// In en, this message translates to:
  /// **'Intermediate Stage'**
  String get fiqhLevel2Name;

  /// No description provided for @fiqhLevel3Name.
  ///
  /// In en, this message translates to:
  /// **'Advanced Stage'**
  String get fiqhLevel3Name;

  /// No description provided for @fiqhLevel4Name.
  ///
  /// In en, this message translates to:
  /// **'Stage of the Masters and Muftis'**
  String get fiqhLevel4Name;

  /// No description provided for @fiqhBookCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 book} other{{count} books}}'**
  String fiqhBookCount(int count);

  /// No description provided for @fiqhBookComingSoon.
  ///
  /// In en, this message translates to:
  /// **'This book\'s text is coming soon'**
  String get fiqhBookComingSoon;

  /// No description provided for @wordNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. mercy, not anger'**
  String get wordNoteHint;

  /// No description provided for @translationChangeLanguage.
  ///
  /// In en, this message translates to:
  /// **'Change language'**
  String get translationChangeLanguage;

  /// No description provided for @translationDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download {name}. Check your connection and try again.'**
  String translationDownloadFailed(String name);

  /// No description provided for @translationChooseTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose a Translation'**
  String get translationChooseTitle;

  /// No description provided for @translationAvailableToDownload.
  ///
  /// In en, this message translates to:
  /// **'Available to download'**
  String get translationAvailableToDownload;

  /// No description provided for @translationPickerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Read the meaning of the verses alongside the Arabic.'**
  String get translationPickerSubtitle;

  /// No description provided for @translationReadingNow.
  ///
  /// In en, this message translates to:
  /// **'Reading now'**
  String get translationReadingNow;

  /// No description provided for @translationAllTranslations.
  ///
  /// In en, this message translates to:
  /// **'All translations'**
  String get translationAllTranslations;

  /// No description provided for @translationServiceUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the translation service — showing the Arabic only until you reconnect.'**
  String get translationServiceUnreachable;

  /// No description provided for @translationNotSavedOffline.
  ///
  /// In en, this message translates to:
  /// **'This translation isn\'t saved for offline reading yet.'**
  String get translationNotSavedOffline;

  /// No description provided for @translationNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'NOTE'**
  String get translationNoteLabel;

  /// No description provided for @translationSurahHeader.
  ///
  /// In en, this message translates to:
  /// **'{meaning}  ·  {revelation}  ·  {count} verses'**
  String translationSurahHeader(String meaning, String revelation, int count);

  /// No description provided for @mushafDownloadTitle.
  ///
  /// In en, this message translates to:
  /// **'The Noble Qur’an'**
  String get mushafDownloadTitle;

  /// No description provided for @mushafDownloadDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading every page for offline reading. This happens once.'**
  String get mushafDownloadDownloading;

  /// No description provided for @mushafDownloadProcessing.
  ///
  /// In en, this message translates to:
  /// **'Processing…'**
  String get mushafDownloadProcessing;

  /// No description provided for @mushafDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'The connection dropped. Your progress is saved.'**
  String get mushafDownloadFailed;

  /// No description provided for @mushafDownloadReady.
  ///
  /// In en, this message translates to:
  /// **'Ready.'**
  String get mushafDownloadReady;

  /// No description provided for @mushafPageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'This page couldn\'t be loaded.'**
  String get mushafPageLoadFailed;

  /// No description provided for @mushafPagesProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total} pages'**
  String mushafPagesProgress(int done, int total);

  /// No description provided for @mushafPagesChecked.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total} pages checked'**
  String mushafPagesChecked(int done, int total);

  /// No description provided for @mushafPagesSavedReconnecting.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total} pages saved · reconnecting…'**
  String mushafPagesSavedReconnecting(int done, int total);

  /// No description provided for @readerSubacComplete.
  ///
  /// In en, this message translates to:
  /// **'Subac AI complete — well recited'**
  String get readerSubacComplete;

  /// No description provided for @readerAutoScrollEnd.
  ///
  /// In en, this message translates to:
  /// **'Auto-scroll stopped — end of the Mushaf'**
  String get readerAutoScrollEnd;

  /// No description provided for @readerSubacUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Subac AI is unavailable on this page'**
  String get readerSubacUnavailable;

  /// No description provided for @readerToggleBars.
  ///
  /// In en, this message translates to:
  /// **'Show or hide the bars'**
  String get readerToggleBars;

  /// No description provided for @readerPreviousPage.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get readerPreviousPage;

  /// No description provided for @readerNextPage.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get readerNextPage;

  /// No description provided for @readerDecreaseAutoScrollSpeed.
  ///
  /// In en, this message translates to:
  /// **'Decrease auto-scroll speed'**
  String get readerDecreaseAutoScrollSpeed;

  /// No description provided for @readerIncreaseAutoScrollSpeed.
  ///
  /// In en, this message translates to:
  /// **'Increase auto-scroll speed'**
  String get readerIncreaseAutoScrollSpeed;

  /// No description provided for @readerAddBookmark.
  ///
  /// In en, this message translates to:
  /// **'Add bookmark'**
  String get readerAddBookmark;

  /// No description provided for @ayahCopied.
  ///
  /// In en, this message translates to:
  /// **'Ayah copied'**
  String get ayahCopied;

  /// No description provided for @noteSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save this note. Try again.'**
  String get noteSaveFailed;

  /// No description provided for @goToPageSurahVerses.
  ///
  /// In en, this message translates to:
  /// **'Surah {name} has {count} verses'**
  String goToPageSurahVerses(String name, int count);

  /// No description provided for @goToPageRange.
  ///
  /// In en, this message translates to:
  /// **'Page must be between {firstPage} and {lastPage}'**
  String goToPageRange(int firstPage, int lastPage);

  /// No description provided for @goToPageEnterPageOrSurah.
  ///
  /// In en, this message translates to:
  /// **'Enter a page or choose a surah'**
  String get goToPageEnterPageOrSurah;

  /// No description provided for @goToPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Go To Page'**
  String get goToPageTitle;

  /// No description provided for @goToPageVerse.
  ///
  /// In en, this message translates to:
  /// **'Verse'**
  String get goToPageVerse;

  /// No description provided for @readerToggleAudioPlayer.
  ///
  /// In en, this message translates to:
  /// **'Toggle audio player'**
  String get readerToggleAudioPlayer;

  /// No description provided for @readerPlayRecitation.
  ///
  /// In en, this message translates to:
  /// **'Play recitation'**
  String get readerPlayRecitation;

  /// No description provided for @readerStopAutoScroll.
  ///
  /// In en, this message translates to:
  /// **'Stop auto-scroll'**
  String get readerStopAutoScroll;

  /// No description provided for @readerStartAutoScroll.
  ///
  /// In en, this message translates to:
  /// **'Start auto-scroll'**
  String get readerStartAutoScroll;

  /// No description provided for @readerAutoScroll.
  ///
  /// In en, this message translates to:
  /// **'Auto-scroll'**
  String get readerAutoScroll;

  /// No description provided for @searchNoMatchingVerses.
  ///
  /// In en, this message translates to:
  /// **'No matching verses'**
  String get searchNoMatchingVerses;

  /// No description provided for @navQuranSemantic.
  ///
  /// In en, this message translates to:
  /// **'Return to the Mushaf'**
  String get navQuranSemantic;

  /// No description provided for @navFiqhSemantic.
  ///
  /// In en, this message translates to:
  /// **'Fiqh al-Shafi\'i — study levels and books'**
  String get navFiqhSemantic;

  /// No description provided for @navToolsSemantic.
  ///
  /// In en, this message translates to:
  /// **'Lessons, lectures, tools and today\'s reminder'**
  String get navToolsSemantic;

  /// No description provided for @navSessionsSemantic.
  ///
  /// In en, this message translates to:
  /// **'Saved reading sessions'**
  String get navSessionsSemantic;

  /// No description provided for @navHadithSemantic.
  ///
  /// In en, this message translates to:
  /// **'Hadith — coming soon'**
  String get navHadithSemantic;

  /// No description provided for @indexTabIndex.
  ///
  /// In en, this message translates to:
  /// **'Index'**
  String get indexTabIndex;

  /// No description provided for @indexTabParts.
  ///
  /// In en, this message translates to:
  /// **'Parts'**
  String get indexTabParts;

  /// No description provided for @indexTabBookmarks.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get indexTabBookmarks;

  /// No description provided for @indexSearchSurahNames.
  ///
  /// In en, this message translates to:
  /// **'Search in Sorah(s) names'**
  String get indexSearchSurahNames;

  /// No description provided for @indexNoSurahMatches.
  ///
  /// In en, this message translates to:
  /// **'No Surah matches'**
  String get indexNoSurahMatches;

  /// No description provided for @indexHizbLine.
  ///
  /// In en, this message translates to:
  /// **'Hizb {hizb} · {surah}: {ayah}'**
  String indexHizbLine(int hizb, String surah, int ayah);

  /// Floating section badge on the Mushaf: the page opens a Hizb.
  ///
  /// In en, this message translates to:
  /// **'Hizb {hizb}'**
  String readerSectionHizb(int hizb);

  /// Floating section badge on the Mushaf: a quarter mark (Maqra') inside a Hizb. fraction is ¼, ½ or ¾.
  ///
  /// In en, this message translates to:
  /// **'{fraction} Hizb {hizb}'**
  String readerSectionHizbQuarter(String fraction, int hizb);

  /// Screen-reader label for the Mushaf's floating section badge.
  ///
  /// In en, this message translates to:
  /// **'Current section: {section}, {juz}'**
  String readerSectionSemantics(String section, String juz);

  /// No description provided for @topBarCloseSearch.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get topBarCloseSearch;

  /// No description provided for @topBarIndexAndMenu.
  ///
  /// In en, this message translates to:
  /// **'Index and menu'**
  String get topBarIndexAndMenu;

  /// No description provided for @topBarSearchMushaf.
  ///
  /// In en, this message translates to:
  /// **'Search the Mushaf'**
  String get topBarSearchMushaf;

  /// Hint in the Mushaf reader's open search field: it searches verse text, or a typed page number turns to that page.
  ///
  /// In en, this message translates to:
  /// **'Search verses or a page (1–604)'**
  String get topBarSearchMushafOrPage;

  /// No description provided for @topBarClearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get topBarClearSearch;

  /// No description provided for @topBarLightMode.
  ///
  /// In en, this message translates to:
  /// **'Switch to light mode'**
  String get topBarLightMode;

  /// No description provided for @topBarDarkMode.
  ///
  /// In en, this message translates to:
  /// **'Switch to dark mode'**
  String get topBarDarkMode;

  /// No description provided for @topBarMoreOptions.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get topBarMoreOptions;

  /// No description provided for @ayahActionTilawa.
  ///
  /// In en, this message translates to:
  /// **'Tilawa'**
  String get ayahActionTilawa;

  /// No description provided for @ayahActionPlayTooltip.
  ///
  /// In en, this message translates to:
  /// **'Play this ayah'**
  String get ayahActionPlayTooltip;

  /// No description provided for @ayahActionTafsir.
  ///
  /// In en, this message translates to:
  /// **'Tafsir'**
  String get ayahActionTafsir;

  /// No description provided for @ayahActionTafsirTooltip.
  ///
  /// In en, this message translates to:
  /// **'Tafsir of this ayah'**
  String get ayahActionTafsirTooltip;

  /// No description provided for @ayahActionTarjuma.
  ///
  /// In en, this message translates to:
  /// **'Tarjuma'**
  String get ayahActionTarjuma;

  /// No description provided for @ayahActionSubacTooltip.
  ///
  /// In en, this message translates to:
  /// **'Memorise from this ayah'**
  String get ayahActionSubacTooltip;

  /// No description provided for @ayahActionHifz.
  ///
  /// In en, this message translates to:
  /// **'Macalin AI'**
  String get ayahActionHifz;

  /// No description provided for @ayahActionHifzTooltip.
  ///
  /// In en, this message translates to:
  /// **'Recite after the teacher and check this ayah'**
  String get ayahActionHifzTooltip;

  /// No description provided for @hifzStartLesson.
  ///
  /// In en, this message translates to:
  /// **'Start the lesson'**
  String get hifzStartLesson;

  /// No description provided for @hifzDoneTurn.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get hifzDoneTurn;

  /// No description provided for @hifzChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get hifzChecking;

  /// No description provided for @hifzWellDone.
  ///
  /// In en, this message translates to:
  /// **'Well done!'**
  String get hifzWellDone;

  /// No description provided for @hifzListenAgain.
  ///
  /// In en, this message translates to:
  /// **'Listen again'**
  String get hifzListenAgain;

  /// No description provided for @hifzMovingOn.
  ///
  /// In en, this message translates to:
  /// **'Next ayah'**
  String get hifzMovingOn;

  /// No description provided for @hifzAudioFailed.
  ///
  /// In en, this message translates to:
  /// **'Recitation download failed'**
  String get hifzAudioFailed;

  /// No description provided for @hifzLessonSummary.
  ///
  /// In en, this message translates to:
  /// **'{passed} of {total} ayahs memorised'**
  String hifzLessonSummary(int passed, int total);

  /// No description provided for @hifzRepeatWeak.
  ///
  /// In en, this message translates to:
  /// **'Repeat weak ayahs'**
  String get hifzRepeatWeak;

  /// No description provided for @hifzDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get hifzDone;

  /// No description provided for @macalinListen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get macalinListen;

  /// No description provided for @macalinListenSub.
  ///
  /// In en, this message translates to:
  /// **'Ayah {ayah}'**
  String macalinListenSub(int ayah);

  /// No description provided for @macalinYourTurn.
  ///
  /// In en, this message translates to:
  /// **'Your turn'**
  String get macalinYourTurn;

  /// No description provided for @macalinYourTurnSub.
  ///
  /// In en, this message translates to:
  /// **'Say ayah {ayah}, then tap Done'**
  String macalinYourTurnSub(int ayah);

  /// No description provided for @macalinGettingReady.
  ///
  /// In en, this message translates to:
  /// **'Getting ready…'**
  String get macalinGettingReady;

  /// No description provided for @macalinGettingRecitation.
  ///
  /// In en, this message translates to:
  /// **'Getting the recitation…'**
  String get macalinGettingRecitation;

  /// No description provided for @macalinDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {percent}%'**
  String macalinDownloading(int percent);

  /// No description provided for @macalinFirstTimeOnly.
  ///
  /// In en, this message translates to:
  /// **'First time only'**
  String get macalinFirstTimeOnly;

  /// No description provided for @macalinListenThenSay.
  ///
  /// In en, this message translates to:
  /// **'Then say it once more'**
  String get macalinListenThenSay;

  /// No description provided for @macalinLegendRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get macalinLegendRight;

  /// No description provided for @macalinLegendAlmost.
  ///
  /// In en, this message translates to:
  /// **'Almost'**
  String get macalinLegendAlmost;

  /// No description provided for @macalinLegendPractice.
  ///
  /// In en, this message translates to:
  /// **'Practice'**
  String get macalinLegendPractice;

  /// No description provided for @hifzModelNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Model location not set'**
  String get hifzModelNotConfigured;

  /// No description provided for @hifzDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed — check connection'**
  String get hifzDownloadFailed;

  /// No description provided for @hifzMicDenied.
  ///
  /// In en, this message translates to:
  /// **'Allow the microphone in Settings'**
  String get hifzMicDenied;

  /// No description provided for @hifzGenericError.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get hifzGenericError;

  /// No description provided for @hifzAttribution.
  ///
  /// In en, this message translates to:
  /// **'Speech model by Muno459 / Quran-Lab (NPL-1.1)'**
  String get hifzAttribution;

  /// No description provided for @ayahActionShareTooltip.
  ///
  /// In en, this message translates to:
  /// **'Share this ayah'**
  String get ayahActionShareTooltip;

  /// No description provided for @ayahActionCopyTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy this ayah'**
  String get ayahActionCopyTooltip;

  /// No description provided for @ayahActionTagTooltip.
  ///
  /// In en, this message translates to:
  /// **'Tag this ayah'**
  String get ayahActionTagTooltip;

  /// No description provided for @ayahActionNoteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Note on this word'**
  String get ayahActionNoteTooltip;

  /// No description provided for @subacEnterPageBetween.
  ///
  /// In en, this message translates to:
  /// **'Enter a page between {firstPage} and {lastPage}'**
  String subacEnterPageBetween(int firstPage, int lastPage);

  /// No description provided for @subacStepAyahRange.
  ///
  /// In en, this message translates to:
  /// **'Ayah range'**
  String get subacStepAyahRange;

  /// No description provided for @subacStepWhoStarts.
  ///
  /// In en, this message translates to:
  /// **'Who starts'**
  String get subacStepWhoStarts;

  /// No description provided for @subacSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'Subac AI — {step}'**
  String subacSetupTitle(String step);

  /// No description provided for @subacStart.
  ///
  /// In en, this message translates to:
  /// **'Start Subac AI'**
  String get subacStart;

  /// No description provided for @subacPreparingAudio.
  ///
  /// In en, this message translates to:
  /// **'Preparing audio…'**
  String get subacPreparingAudio;

  /// No description provided for @subacDownloadingAudio.
  ///
  /// In en, this message translates to:
  /// **'Downloading audio — {completed}/{total}'**
  String subacDownloadingAudio(int completed, int total);

  /// No description provided for @subacFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get subacFrom;

  /// No description provided for @subacTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get subacTo;

  /// No description provided for @subacChooseRange.
  ///
  /// In en, this message translates to:
  /// **'Choose the Ayah range to review'**
  String get subacChooseRange;

  /// No description provided for @subacRangeUnit.
  ///
  /// In en, this message translates to:
  /// **'Range unit'**
  String get subacRangeUnit;

  /// No description provided for @subacWhoFirst.
  ///
  /// In en, this message translates to:
  /// **'Who takes the first turn?'**
  String get subacWhoFirst;

  /// No description provided for @subacReciterFirstSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The reciter opens; your turns come after'**
  String get subacReciterFirstSubtitle;

  /// No description provided for @subacYouFirstSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your turn comes first, from memory'**
  String get subacYouFirstSubtitle;

  /// No description provided for @subacListen.
  ///
  /// In en, this message translates to:
  /// **'Listen'**
  String get subacListen;

  /// No description provided for @subacYourTurn.
  ///
  /// In en, this message translates to:
  /// **'Your turn'**
  String get subacYourTurn;

  /// No description provided for @subacDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get subacDone;

  /// No description provided for @subacCountdown.
  ///
  /// In en, this message translates to:
  /// **'{title} {seconds}s'**
  String subacCountdown(String title, int seconds);

  /// No description provided for @subacStop.
  ///
  /// In en, this message translates to:
  /// **'Stop Subac AI'**
  String get subacStop;

  /// No description provided for @tafsirDownloadsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tafsiir audio'**
  String get tafsirDownloadsTitle;

  /// No description provided for @tafsirPartsDownloaded.
  ///
  /// In en, this message translates to:
  /// **'{downloaded} of {total} parts downloaded'**
  String tafsirPartsDownloaded(int downloaded, int total);

  /// No description provided for @tafsirDownloadAll.
  ///
  /// In en, this message translates to:
  /// **'Download all Tafsiir'**
  String get tafsirDownloadAll;

  /// No description provided for @tafsirPartsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} parts left · about {size}'**
  String tafsirPartsLeft(int count, String size);

  /// No description provided for @tafsirAllDownloaded.
  ///
  /// In en, this message translates to:
  /// **'All Tafsiir parts downloaded'**
  String get tafsirAllDownloaded;

  /// No description provided for @tafsirSurahsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{count} Surah left} other{{count} Surahs left}}'**
  String tafsirSurahsLeft(int count);

  /// No description provided for @tafsirAllSurahsDownloaded.
  ///
  /// In en, this message translates to:
  /// **'All Tafsiir Surahs downloaded'**
  String get tafsirAllSurahsDownloaded;

  /// No description provided for @tafsirConfirmSurahsBody.
  ///
  /// In en, this message translates to:
  /// **'This downloads {count} Surahs, one file for every ayah, so it can be large. Use Wi-Fi if you can, and keep the app open until it finishes. Ayahs you already have are skipped.'**
  String tafsirConfirmSurahsBody(int count);

  /// No description provided for @audioRecitationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Quran recitation'**
  String get audioRecitationsTitle;

  /// No description provided for @audioRecitersCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{count} reciter} other{{count} reciters}}'**
  String audioRecitersCount(int count);

  /// No description provided for @tafsirSheikhsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tafsiir'**
  String get tafsirSheikhsTitle;

  /// No description provided for @tafsirSheikhsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{count} sheikh} other{{count} sheikhs}}'**
  String tafsirSheikhsCount(int count);

  /// No description provided for @tafsirAyahsDownloaded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{count} ayah downloaded} other{{count} ayahs downloaded}}'**
  String tafsirAyahsDownloaded(int count);

  /// No description provided for @tafsirSurahAyahsDownloaded.
  ///
  /// In en, this message translates to:
  /// **'{downloaded} of {total} ayahs downloaded'**
  String tafsirSurahAyahsDownloaded(int downloaded, int total);

  /// No description provided for @tafsirDeleteSurahConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete the downloaded Tafsiir of {surah}?'**
  String tafsirDeleteSurahConfirm(String surah);

  /// No description provided for @tafsirDownloadingPart.
  ///
  /// In en, this message translates to:
  /// **'Downloading part {part} of {total}… {percent}%'**
  String tafsirDownloadingPart(int part, int total, int percent);

  /// No description provided for @tafsirPartTitle.
  ///
  /// In en, this message translates to:
  /// **'Hizb {number}'**
  String tafsirPartTitle(int number);

  /// No description provided for @tafsirLessonTitle.
  ///
  /// In en, this message translates to:
  /// **'Part {number}'**
  String tafsirLessonTitle(int number);

  /// No description provided for @tafsirConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Download all Tafsiir?'**
  String get tafsirConfirmTitle;

  /// No description provided for @tafsirConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This downloads {count} parts, about {size}. Use Wi-Fi if you can, and keep the app open until it finishes. Parts you already have are skipped.'**
  String tafsirConfirmBody(int count, String size);

  /// No description provided for @tafsirConfirmDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get tafsirConfirmDownload;

  /// No description provided for @tafsirStopDownload.
  ///
  /// In en, this message translates to:
  /// **'Stop download'**
  String get tafsirStopDownload;

  /// No description provided for @tafsirDeleteAll.
  ///
  /// In en, this message translates to:
  /// **'Delete all Tafsiir audio'**
  String get tafsirDeleteAll;

  /// No description provided for @tafsirDeleteAllConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete all downloaded Tafsiir audio ({size})? You can download it again later.'**
  String tafsirDeleteAllConfirm(String size);

  /// No description provided for @tafsirDownloadStoppedBecause.
  ///
  /// In en, this message translates to:
  /// **'Download stopped: {reason}'**
  String tafsirDownloadStoppedBecause(String reason);

  /// No description provided for @onboardingLanguageTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose your language'**
  String get onboardingLanguageTitle;

  /// No description provided for @onboardingLanguageSubtitle.
  ///
  /// In en, this message translates to:
  /// **'This changes the app\'s menus and buttons. You can change it later in Settings.'**
  String get onboardingLanguageSubtitle;

  /// No description provided for @onboardingContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get onboardingContinue;

  /// No description provided for @onboardingNotificationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Allow notifications'**
  String get onboardingNotificationsTitle;

  /// No description provided for @onboardingNotificationsBody.
  ///
  /// In en, this message translates to:
  /// **'Notifications show recitation controls, download progress and your daily reading reminder. Nothing else.'**
  String get onboardingNotificationsBody;

  /// No description provided for @onboardingNotificationsDenied.
  ///
  /// In en, this message translates to:
  /// **'No problem. You can turn notifications on later in your phone\'s Settings.'**
  String get onboardingNotificationsDenied;

  /// No description provided for @onboardingAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get onboardingAllow;

  /// No description provided for @onboardingNotNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get onboardingNotNow;

  /// No description provided for @hifzStopLesson.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get hifzStopLesson;

  /// No description provided for @macalinListening.
  ///
  /// In en, this message translates to:
  /// **'The phone is listening'**
  String get macalinListening;

  /// No description provided for @commonHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get commonHelp;

  /// No description provided for @helpIntro.
  ///
  /// In en, this message translates to:
  /// **'Tap a topic to see how it works, step by step.'**
  String get helpIntro;

  /// Screen-reader label for a numbered step in the Help guide.
  ///
  /// In en, this message translates to:
  /// **'Step {number}'**
  String helpStepNumber(int number);

  /// No description provided for @helpReadingTitle.
  ///
  /// In en, this message translates to:
  /// **'Reading the Mushaf'**
  String get helpReadingTitle;

  /// No description provided for @helpReadingStep1.
  ///
  /// In en, this message translates to:
  /// **'Swipe the page, or tap its left or right edge, to turn pages.'**
  String get helpReadingStep1;

  /// No description provided for @helpReadingStep2.
  ///
  /// In en, this message translates to:
  /// **'Tap the middle of the page to show or hide the top and bottom bars.'**
  String get helpReadingStep2;

  /// No description provided for @helpReadingStep3.
  ///
  /// In en, this message translates to:
  /// **'The app opens where you stopped last time, so you can carry on reading.'**
  String get helpReadingStep3;

  /// No description provided for @helpReadingStep4.
  ///
  /// In en, this message translates to:
  /// **'Tap the sun or moon button at the top to switch between light and dark.'**
  String get helpReadingStep4;

  /// No description provided for @helpFindTitle.
  ///
  /// In en, this message translates to:
  /// **'Finding a Surah or page'**
  String get helpFindTitle;

  /// No description provided for @helpFindStep1.
  ///
  /// In en, this message translates to:
  /// **'Tap ☰ at the top to open the Index. Choose a Surah under Index, a Juz\' or Hizb under Parts, or a saved page under Bookmarks.'**
  String get helpFindStep1;

  /// No description provided for @helpFindStep2.
  ///
  /// In en, this message translates to:
  /// **'Tap the search bar at the top and type a word to search the Mushaf. Tap a result to go to its page.'**
  String get helpFindStep2;

  /// No description provided for @helpFindStep3.
  ///
  /// In en, this message translates to:
  /// **'Tap ⋮, then Go To Page. Type a page number, or choose a Surah and verse, then tap Go.'**
  String get helpFindStep3;

  /// No description provided for @helpBookmarksTitle.
  ///
  /// In en, this message translates to:
  /// **'Bookmarks'**
  String get helpBookmarksTitle;

  /// No description provided for @helpBookmarksStep1.
  ///
  /// In en, this message translates to:
  /// **'Tap the bookmark button at the top to save the page you are on.'**
  String get helpBookmarksStep1;

  /// No description provided for @helpBookmarksStep2.
  ///
  /// In en, this message translates to:
  /// **'Tap it again to remove the bookmark.'**
  String get helpBookmarksStep2;

  /// No description provided for @helpBookmarksStep3.
  ///
  /// In en, this message translates to:
  /// **'Find all your bookmarks in the Index, under Bookmarks.'**
  String get helpBookmarksStep3;

  /// No description provided for @helpAyahTitle.
  ///
  /// In en, this message translates to:
  /// **'Verse actions'**
  String get helpAyahTitle;

  /// No description provided for @helpAyahStep1.
  ///
  /// In en, this message translates to:
  /// **'Press and hold a verse to select it. A menu of actions opens.'**
  String get helpAyahStep1;

  /// No description provided for @helpAyahStep2.
  ///
  /// In en, this message translates to:
  /// **'Tilawa plays the verse. Tafsir explains it. Tarjuma shows its meaning in your chosen translation.'**
  String get helpAyahStep2;

  /// No description provided for @helpAyahStep3.
  ///
  /// In en, this message translates to:
  /// **'Subac AI and Macalin AI help you memorise, starting from this verse.'**
  String get helpAyahStep3;

  /// No description provided for @helpAyahStep4.
  ///
  /// In en, this message translates to:
  /// **'Share and Copy send the verse\'s text. Tag adds it to a group of verses. Note writes a note on the word you held.'**
  String get helpAyahStep4;

  /// No description provided for @helpAudioTitle.
  ///
  /// In en, this message translates to:
  /// **'Listening to recitation'**
  String get helpAudioTitle;

  /// No description provided for @helpAudioStep1.
  ///
  /// In en, this message translates to:
  /// **'Tap the play button at the bottom of the page to hear the recitation from the page you are on.'**
  String get helpAudioStep1;

  /// No description provided for @helpAudioStep2.
  ///
  /// In en, this message translates to:
  /// **'Use the player bar to pause or resume. Tap the reciter in the player bar to choose a different one.'**
  String get helpAudioStep2;

  /// No description provided for @helpAudioStep3.
  ///
  /// In en, this message translates to:
  /// **'The page follows the recitation and highlights the verse being read.'**
  String get helpAudioStep3;

  /// No description provided for @helpAudioStep4.
  ///
  /// In en, this message translates to:
  /// **'To listen without internet, download a reciter in Settings → Audio Manager.'**
  String get helpAudioStep4;

  /// No description provided for @helpAutoScrollTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-scroll'**
  String get helpAutoScrollTitle;

  /// No description provided for @helpAutoScrollStep1.
  ///
  /// In en, this message translates to:
  /// **'Tap the auto-scroll button at the bottom to let the page move by itself.'**
  String get helpAutoScrollStep1;

  /// No description provided for @helpAutoScrollStep2.
  ///
  /// In en, this message translates to:
  /// **'Use the speed button next to it to read faster or slower.'**
  String get helpAutoScrollStep2;

  /// No description provided for @helpAutoScrollStep3.
  ///
  /// In en, this message translates to:
  /// **'Tap the auto-scroll button again to stop.'**
  String get helpAutoScrollStep3;

  /// No description provided for @helpAutoScrollStep4.
  ///
  /// In en, this message translates to:
  /// **'It stops at the end of your daily Wird. Tap the Next button to carry on.'**
  String get helpAutoScrollStep4;

  /// No description provided for @helpWirdTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Wird and reminder'**
  String get helpWirdTitle;

  /// No description provided for @helpWirdStep1.
  ///
  /// In en, this message translates to:
  /// **'Open Settings and tap Khatma (Scrolling) to choose your Wird: Thuluth, Jalad, Sedex Juz, Laba Juz, Juz\' or Xisbi.'**
  String get helpWirdStep1;

  /// No description provided for @helpWirdStep2.
  ///
  /// In en, this message translates to:
  /// **'Reading stops at the last page of your Wird. Tap the Next button to start the next one.'**
  String get helpWirdStep2;

  /// No description provided for @helpWirdStep3.
  ///
  /// In en, this message translates to:
  /// **'Notify is on by default. If you haven\'t read yet today, a reminder comes before 6:00 PM — earlier for a longer Wird (5:30 PM for one Juz\', 4:00 PM for a Jalad). For Thuluth it comes at 6:00 AM.'**
  String get helpWirdStep3;

  /// No description provided for @helpWirdStep4.
  ///
  /// In en, this message translates to:
  /// **'Turn Notify off in Settings if you don\'t want reminders.'**
  String get helpWirdStep4;

  /// No description provided for @helpSubacTitle.
  ///
  /// In en, this message translates to:
  /// **'Subac AI — memorise by turns'**
  String get helpSubacTitle;

  /// No description provided for @helpSubacStep1.
  ///
  /// In en, this message translates to:
  /// **'Press and hold the verse to start from, then tap Subac AI.'**
  String get helpSubacStep1;

  /// No description provided for @helpSubacStep2.
  ///
  /// In en, this message translates to:
  /// **'The reciter reads one verse. The next verse is hidden: recite it aloud from memory. Each word appears, in green, as you say it right.'**
  String get helpSubacStep2;

  /// No description provided for @helpSubacStep3.
  ///
  /// In en, this message translates to:
  /// **'When you finish, stop for a moment or tap ✓. If words are missing, say it again; after that you get a hint. At the end you see how many verses you got right.'**
  String get helpSubacStep3;

  /// No description provided for @helpSubacStep4.
  ///
  /// In en, this message translates to:
  /// **'Use the pause and ✕ buttons in the small floating pill. Drag the pill if it covers the page.'**
  String get helpSubacStep4;

  /// No description provided for @helpSubacStep5.
  ///
  /// In en, this message translates to:
  /// **'Choose the range, where to start and who reads first in Settings → Subac AI Options.'**
  String get helpSubacStep5;

  /// No description provided for @helpMacalinTitle.
  ///
  /// In en, this message translates to:
  /// **'Macalin AI — recite to a teacher'**
  String get helpMacalinTitle;

  /// No description provided for @helpMacalinStep1.
  ///
  /// In en, this message translates to:
  /// **'Press and hold a verse, then tap Macalin AI.'**
  String get helpMacalinStep1;

  /// No description provided for @helpMacalinStep2.
  ///
  /// In en, this message translates to:
  /// **'Listen to the teacher recite the verse.'**
  String get helpMacalinStep2;

  /// No description provided for @helpMacalinStep3.
  ///
  /// In en, this message translates to:
  /// **'When it says Your turn, recite the verse aloud, then tap Done.'**
  String get helpMacalinStep3;

  /// No description provided for @helpMacalinStep4.
  ///
  /// In en, this message translates to:
  /// **'Your words are coloured on the page: green is right, yellow is almost, red needs practice.'**
  String get helpMacalinStep4;

  /// No description provided for @helpMacalinStep5.
  ///
  /// In en, this message translates to:
  /// **'The first time, the app asks for the microphone and downloads what it needs to hear you.'**
  String get helpMacalinStep5;

  /// No description provided for @helpTranslationTitle.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get helpTranslationTitle;

  /// No description provided for @helpTranslationStep1.
  ///
  /// In en, this message translates to:
  /// **'Press and hold a verse, then tap Tarjuma.'**
  String get helpTranslationStep1;

  /// No description provided for @helpTranslationStep2.
  ///
  /// In en, this message translates to:
  /// **'Choose a language or translator from the list. Downloaded translations also work offline.'**
  String get helpTranslationStep2;

  /// No description provided for @helpTranslationStep3.
  ///
  /// In en, this message translates to:
  /// **'Read the verse with its meaning under it, and scroll on to the verses that follow.'**
  String get helpTranslationStep3;

  /// No description provided for @helpSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get helpSessionsTitle;

  /// No description provided for @helpSessionsStep1.
  ///
  /// In en, this message translates to:
  /// **'Tap Sessions in the bottom bar to see your saved reading places.'**
  String get helpSessionsStep1;

  /// No description provided for @helpSessionsStep2.
  ///
  /// In en, this message translates to:
  /// **'Tap + to start a new session, for example one for your daily Juz\'.'**
  String get helpSessionsStep2;

  /// No description provided for @helpSessionsStep3.
  ///
  /// In en, this message translates to:
  /// **'Tap a session to go back to where it stopped. Your place is saved as you read.'**
  String get helpSessionsStep3;

  /// No description provided for @helpSessionsStep4.
  ///
  /// In en, this message translates to:
  /// **'Swipe a session, or press and hold it, to delete it.'**
  String get helpSessionsStep4;

  /// No description provided for @helpHadithTitle.
  ///
  /// In en, this message translates to:
  /// **'Hadith'**
  String get helpHadithTitle;

  /// No description provided for @helpHadithStep1.
  ///
  /// In en, this message translates to:
  /// **'Tap Hadith in the bottom bar and choose one of the hadith books.'**
  String get helpHadithStep1;

  /// No description provided for @helpHadithStep2.
  ///
  /// In en, this message translates to:
  /// **'Use Books to browse the chapters, and Search to find a hadith by its words, its number, a narrator or a chapter.'**
  String get helpHadithStep2;

  /// No description provided for @helpHadithStep3.
  ///
  /// In en, this message translates to:
  /// **'Under a hadith you can listen to it, hear its meaning, translate it, add a note or tag it.'**
  String get helpHadithStep3;

  /// No description provided for @helpHadithStep4.
  ///
  /// In en, this message translates to:
  /// **'Save hadiths into folders, and find them again in My files.'**
  String get helpHadithStep4;

  /// No description provided for @helpFiqhTitle.
  ///
  /// In en, this message translates to:
  /// **'Fiqh al-Shafi\'i'**
  String get helpFiqhTitle;

  /// No description provided for @helpFiqhStep1.
  ///
  /// In en, this message translates to:
  /// **'Tap Fiqh in the bottom bar.'**
  String get helpFiqhStep1;

  /// No description provided for @helpFiqhStep2.
  ///
  /// In en, this message translates to:
  /// **'Choose a level, from beginners to the most advanced, then open a book.'**
  String get helpFiqhStep2;

  /// No description provided for @helpFiqhStep3.
  ///
  /// In en, this message translates to:
  /// **'Some books are still being added and will come soon.'**
  String get helpFiqhStep3;

  /// No description provided for @helpLibraryTitle.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get helpLibraryTitle;

  /// No description provided for @helpLibraryStep1.
  ///
  /// In en, this message translates to:
  /// **'Tap Library in the bottom bar.'**
  String get helpLibraryStep1;

  /// No description provided for @helpLibraryStep2.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Reminder shows a short reminder for the day.'**
  String get helpLibraryStep2;

  /// No description provided for @helpLibraryStep3.
  ///
  /// In en, this message translates to:
  /// **'Lessons and Lectures are coming soon. Tap Tools for Tasbih, Hisnul Muslim, the Hijri calendar and the Qibla.'**
  String get helpLibraryStep3;

  /// No description provided for @helpToolsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tools'**
  String get helpToolsTitle;

  /// No description provided for @helpToolsStep1.
  ///
  /// In en, this message translates to:
  /// **'Tasbih: tap the circle to count, hold it to undo. Choose a dhikr, set a target, and turn sound or vibration on or off.'**
  String get helpToolsStep1;

  /// No description provided for @helpToolsStep2.
  ///
  /// In en, this message translates to:
  /// **'Hisnul Muslim: open a category and tap each dhikr to count it. Tap the star to keep a dua in Favorites.'**
  String get helpToolsStep2;

  /// No description provided for @helpToolsStep3.
  ///
  /// In en, this message translates to:
  /// **'Hijri calendar: see the Islamic months and coming events. Tap a day to see it and add a note.'**
  String get helpToolsStep3;

  /// No description provided for @helpToolsStep4.
  ///
  /// In en, this message translates to:
  /// **'Qibla: allow location, then turn your phone until it says you\'re facing the Qibla.'**
  String get helpToolsStep4;

  /// No description provided for @helpSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get helpSettingsTitle;

  /// No description provided for @helpSettingsStep1.
  ///
  /// In en, this message translates to:
  /// **'Open Settings from ⋮ at the top right.'**
  String get helpSettingsStep1;

  /// No description provided for @helpSettingsStep2.
  ///
  /// In en, this message translates to:
  /// **'Language and Dark Mode change how the app looks. Choosing either one takes you straight back to your page.'**
  String get helpSettingsStep2;

  /// No description provided for @helpSettingsStep3.
  ///
  /// In en, this message translates to:
  /// **'Streaming, Download amount and Audio Manager control how recitations are played and downloaded.'**
  String get helpSettingsStep3;

  /// No description provided for @helpSettingsStep4.
  ///
  /// In en, this message translates to:
  /// **'Khatma (Scrolling) and Notify set your daily Wird and its reminder.'**
  String get helpSettingsStep4;

  /// No description provided for @helpSettingsStep5.
  ///
  /// In en, this message translates to:
  /// **'Show page info, Display marker popups, Highlight bookmarks and Volume key navigation change how pages look and turn.'**
  String get helpSettingsStep5;

  /// No description provided for @helpSettingsStep6.
  ///
  /// In en, this message translates to:
  /// **'Subac AI Options set the range, the start and who reads first in Subac AI.'**
  String get helpSettingsStep6;

  /// No description provided for @helpWhatItIs.
  ///
  /// In en, this message translates to:
  /// **'What it is'**
  String get helpWhatItIs;

  /// No description provided for @helpHowToUse.
  ///
  /// In en, this message translates to:
  /// **'How to use it'**
  String get helpHowToUse;

  /// No description provided for @helpGroupReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the Quran'**
  String get helpGroupReading;

  /// No description provided for @helpGroupListening.
  ///
  /// In en, this message translates to:
  /// **'Listening and memorising'**
  String get helpGroupListening;

  /// No description provided for @helpGroupKeepingUp.
  ///
  /// In en, this message translates to:
  /// **'Keeping up your reading'**
  String get helpGroupKeepingUp;

  /// No description provided for @helpGroupMore.
  ///
  /// In en, this message translates to:
  /// **'More in the app'**
  String get helpGroupMore;

  /// No description provided for @helpSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search help'**
  String get helpSearchHint;

  /// No description provided for @helpNoMatch.
  ///
  /// In en, this message translates to:
  /// **'Nothing in help matches “{query}”'**
  String helpNoMatch(String query);

  /// No description provided for @helpNoMatchHint.
  ///
  /// In en, this message translates to:
  /// **'Try a shorter or different word.'**
  String get helpNoMatchHint;

  /// No description provided for @helpReadingAbout.
  ///
  /// In en, this message translates to:
  /// **'The Mushaf is the main screen of the app: the Quran shown page by page, just like a printed copy, right to left.'**
  String get helpReadingAbout;

  /// No description provided for @helpFindAbout.
  ///
  /// In en, this message translates to:
  /// **'Ways to reach any part of the Quran quickly — by Surah, by Juz\' or Hizb, by page number, or by searching for words.'**
  String get helpFindAbout;

  /// No description provided for @helpBookmarksAbout.
  ///
  /// In en, this message translates to:
  /// **'A bookmark saves a page so you can come back to it later with one tap.'**
  String get helpBookmarksAbout;

  /// No description provided for @helpAyahAbout.
  ///
  /// In en, this message translates to:
  /// **'Every verse has its own menu: listen to it, read its explanation or meaning, memorise it, share it, or keep notes on it.'**
  String get helpAyahAbout;

  /// No description provided for @helpAudioAbout.
  ///
  /// In en, this message translates to:
  /// **'Hear the Quran recited by a reciter you choose, while the page follows along with the verse being read.'**
  String get helpAudioAbout;

  /// No description provided for @helpAutoScrollAbout.
  ///
  /// In en, this message translates to:
  /// **'Auto-scroll moves the Mushaf slowly up the screen by itself, so you can read without touching the phone.'**
  String get helpAutoScrollAbout;

  /// No description provided for @helpWirdAbout.
  ///
  /// In en, this message translates to:
  /// **'Your Wird is the part of the Quran you read each day, such as one Juz\'. The app stops you at the end of it and reminds you if you haven\'t read yet.'**
  String get helpWirdAbout;

  /// No description provided for @helpSubacAbout.
  ///
  /// In en, this message translates to:
  /// **'Subac AI helps you memorise by taking turns with a reciter: the reciter reads one verse, then you recite the next one from memory while the phone listens.'**
  String get helpSubacAbout;

  /// No description provided for @helpMacalinAbout.
  ///
  /// In en, this message translates to:
  /// **'Macalin AI is like reciting to a teacher: you hear a verse, say it back, and the app listens and shows which words you got right.'**
  String get helpMacalinAbout;

  /// No description provided for @helpTranslationAbout.
  ///
  /// In en, this message translates to:
  /// **'Read the meaning of a verse in your own language, from translations made by trusted translators.'**
  String get helpTranslationAbout;

  /// No description provided for @helpSessionsAbout.
  ///
  /// In en, this message translates to:
  /// **'A session is a saved place in your reading. Keep a separate one for each goal — a daily Juz\', a Khatma, or memorising.'**
  String get helpSessionsAbout;

  /// No description provided for @helpHadithAbout.
  ///
  /// In en, this message translates to:
  /// **'The books of Hadith, with their chapters, search, and tools to listen to, translate and save hadiths.'**
  String get helpHadithAbout;

  /// No description provided for @helpFiqhAbout.
  ///
  /// In en, this message translates to:
  /// **'A study path through Shafi\'i fiqh, arranged in levels from beginners to scholars, each with its own books.'**
  String get helpFiqhAbout;

  /// No description provided for @helpLibraryAbout.
  ///
  /// In en, this message translates to:
  /// **'The Library gathers lessons, lectures, everyday tools and a reminder for the day in one place.'**
  String get helpLibraryAbout;

  /// No description provided for @helpToolsAbout.
  ///
  /// In en, this message translates to:
  /// **'Everyday tools for worship: a dhikr counter, Hisnul Muslim, the Islamic calendar and the direction of the Qibla.'**
  String get helpToolsAbout;

  /// No description provided for @helpSettingsAbout.
  ///
  /// In en, this message translates to:
  /// **'Settings let you change the language, the look of the app, audio, your daily Wird and how pages behave.'**
  String get helpSettingsAbout;

  /// No description provided for @subacSayAgain.
  ///
  /// In en, this message translates to:
  /// **'Say it again'**
  String get subacSayAgain;

  /// No description provided for @subacStatsSummary.
  ///
  /// In en, this message translates to:
  /// **'{good} right, {fixed} fixed on a second try, {hinted} needed a hint'**
  String subacStatsSummary(int good, int fixed, int hinted);

  /// No description provided for @tasmeeName.
  ///
  /// In en, this message translates to:
  /// **'Memorization'**
  String get tasmeeName;

  /// No description provided for @ayahActionTasmeeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Recite this ayah from memory and get checked'**
  String get ayahActionTasmeeTooltip;

  /// No description provided for @tasmeeStart.
  ///
  /// In en, this message translates to:
  /// **'Start reciting'**
  String get tasmeeStart;

  /// No description provided for @tasmeeReciteFromMemory.
  ///
  /// In en, this message translates to:
  /// **'Recite ayah {ayah} from memory'**
  String tasmeeReciteFromMemory(int ayah);

  /// No description provided for @tasmeeFixedResult.
  ///
  /// In en, this message translates to:
  /// **'Right on another try'**
  String get tasmeeFixedResult;

  /// No description provided for @tasmeeHintedResult.
  ///
  /// In en, this message translates to:
  /// **'Needed a hint — repeat it to make it firm'**
  String get tasmeeHintedResult;

  /// No description provided for @tasmeeRepeatAyah.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get tasmeeRepeatAyah;

  /// No description provided for @tasmeeFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish'**
  String get tasmeeFinish;

  /// No description provided for @tasmeeProgress.
  ///
  /// In en, this message translates to:
  /// **'Ayah {current} of {total}'**
  String tasmeeProgress(int current, int total);

  /// No description provided for @tasbihPeriodNone.
  ///
  /// In en, this message translates to:
  /// **'No reset'**
  String get tasbihPeriodNone;

  /// No description provided for @tasbihPeriodDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get tasbihPeriodDaily;

  /// No description provided for @tasbihPeriodWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get tasbihPeriodWeekly;

  /// No description provided for @tasbihPeriodMonthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get tasbihPeriodMonthly;

  /// No description provided for @tasbihResetSchedule.
  ///
  /// In en, this message translates to:
  /// **'Reset schedule'**
  String get tasbihResetSchedule;

  /// No description provided for @tasbihResetsTonight.
  ///
  /// In en, this message translates to:
  /// **'Resets tonight'**
  String get tasbihResetsTonight;

  /// No description provided for @tasbihResetsInDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Resets tomorrow night} other{Resets in {count} days}}'**
  String tasbihResetsInDays(int count);

  /// No description provided for @tasbihMyAdhkar.
  ///
  /// In en, this message translates to:
  /// **'Your adhkar'**
  String get tasbihMyAdhkar;

  /// No description provided for @tasbihEditDhikr.
  ///
  /// In en, this message translates to:
  /// **'Edit dhikr'**
  String get tasbihEditDhikr;

  /// No description provided for @tasbihDeleteDhikr.
  ///
  /// In en, this message translates to:
  /// **'Delete dhikr'**
  String get tasbihDeleteDhikr;

  /// No description provided for @tasbihDeleteDhikrBody.
  ///
  /// In en, this message translates to:
  /// **'{dhikr} will be removed. Its past days stay in your reports.'**
  String tasbihDeleteDhikrBody(String dhikr);

  /// No description provided for @tasbihPeriodNoneHint.
  ///
  /// In en, this message translates to:
  /// **'Only when you reset it'**
  String get tasbihPeriodNoneHint;

  /// No description provided for @tasbihPeriodDailyHint.
  ///
  /// In en, this message translates to:
  /// **'Starts over every night at midnight'**
  String get tasbihPeriodDailyHint;

  /// No description provided for @tasbihPeriodWeeklyHint.
  ///
  /// In en, this message translates to:
  /// **'Starts over every Friday night'**
  String get tasbihPeriodWeeklyHint;

  /// No description provided for @tasbihPeriodMonthlyHint.
  ///
  /// In en, this message translates to:
  /// **'Starts over at the end of each month'**
  String get tasbihPeriodMonthlyHint;

  /// No description provided for @tasbihDoneTimes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Completed once} other{Completed {count} times}}'**
  String tasbihDoneTimes(int count);

  /// No description provided for @tasbihPickerHint.
  ///
  /// In en, this message translates to:
  /// **'Tap to choose · hold to edit'**
  String get tasbihPickerHint;

  /// No description provided for @libraryReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get libraryReports;

  /// No description provided for @toolsReport.
  ///
  /// In en, this message translates to:
  /// **'Report'**
  String get toolsReport;

  /// No description provided for @activityTitle.
  ///
  /// In en, this message translates to:
  /// **'Activity report'**
  String get activityTitle;

  /// No description provided for @activityTabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get activityTabOverview;

  /// No description provided for @activityTabQuran.
  ///
  /// In en, this message translates to:
  /// **'Quran'**
  String get activityTabQuran;

  /// No description provided for @activityTabKhatma.
  ///
  /// In en, this message translates to:
  /// **'Khatma'**
  String get activityTabKhatma;

  /// No description provided for @activityTabRoutines.
  ///
  /// In en, this message translates to:
  /// **'Morning & evening'**
  String get activityTabRoutines;

  /// No description provided for @activityTabHadith.
  ///
  /// In en, this message translates to:
  /// **'Hadith'**
  String get activityTabHadith;

  /// No description provided for @activityTabAdkar.
  ///
  /// In en, this message translates to:
  /// **'Hisnul Muslim'**
  String get activityTabAdkar;

  /// No description provided for @activityTabTasbih.
  ///
  /// In en, this message translates to:
  /// **'Tasbih'**
  String get activityTabTasbih;

  /// No description provided for @activityPeriodDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get activityPeriodDay;

  /// No description provided for @activityPeriodWeek.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get activityPeriodWeek;

  /// No description provided for @activityPeriodMonth.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get activityPeriodMonth;

  /// No description provided for @activityToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get activityToday;

  /// No description provided for @activityThisWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get activityThisWeek;

  /// No description provided for @activityThisMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get activityThisMonth;

  /// No description provided for @activityPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get activityPrevious;

  /// No description provided for @activityNext.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get activityNext;

  /// No description provided for @activityCurrentStreak.
  ///
  /// In en, this message translates to:
  /// **'Current streak'**
  String get activityCurrentStreak;

  /// No description provided for @activityBestStreak.
  ///
  /// In en, this message translates to:
  /// **'Best streak'**
  String get activityBestStreak;

  /// No description provided for @activityConsistency.
  ///
  /// In en, this message translates to:
  /// **'Consistency'**
  String get activityConsistency;

  /// No description provided for @activityActiveDays.
  ///
  /// In en, this message translates to:
  /// **'Active days'**
  String get activityActiveDays;

  /// No description provided for @activityAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get activityAllTime;

  /// No description provided for @activityPages.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get activityPages;

  /// No description provided for @activityAyahs.
  ///
  /// In en, this message translates to:
  /// **'Ayahs'**
  String get activityAyahs;

  /// No description provided for @activitySurahs.
  ///
  /// In en, this message translates to:
  /// **'Surahs'**
  String get activitySurahs;

  /// No description provided for @activityJuz.
  ///
  /// In en, this message translates to:
  /// **'Juz'**
  String get activityJuz;

  /// No description provided for @activityDailyAverage.
  ///
  /// In en, this message translates to:
  /// **'Daily average'**
  String get activityDailyAverage;

  /// No description provided for @activityTopSurahs.
  ///
  /// In en, this message translates to:
  /// **'Most read surahs'**
  String get activityTopSurahs;

  /// No description provided for @activityHadithRead.
  ///
  /// In en, this message translates to:
  /// **'Hadith read'**
  String get activityHadithRead;

  /// No description provided for @activityBooks.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get activityBooks;

  /// No description provided for @activityByBook.
  ///
  /// In en, this message translates to:
  /// **'By book'**
  String get activityByBook;

  /// No description provided for @activityRepetitions.
  ///
  /// In en, this message translates to:
  /// **'Repetitions'**
  String get activityRepetitions;

  /// No description provided for @activityDuasCompleted.
  ///
  /// In en, this message translates to:
  /// **'Duas completed'**
  String get activityDuasCompleted;

  /// No description provided for @activityDuasPractised.
  ///
  /// In en, this message translates to:
  /// **'Duas recited'**
  String get activityDuasPractised;

  /// No description provided for @activityTodayProgress.
  ///
  /// In en, this message translates to:
  /// **'Today\'s progress'**
  String get activityTodayProgress;

  /// No description provided for @activityMostRecited.
  ///
  /// In en, this message translates to:
  /// **'Most recited'**
  String get activityMostRecited;

  /// No description provided for @activityMorning.
  ///
  /// In en, this message translates to:
  /// **'Morning'**
  String get activityMorning;

  /// No description provided for @activityEvening.
  ///
  /// In en, this message translates to:
  /// **'Evening'**
  String get activityEvening;

  /// No description provided for @activityBothDone.
  ///
  /// In en, this message translates to:
  /// **'Both done'**
  String get activityBothDone;

  /// No description provided for @activityCompletionRate.
  ///
  /// In en, this message translates to:
  /// **'Completion rate'**
  String get activityCompletionRate;

  /// No description provided for @activityDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get activityDone;

  /// No description provided for @activityNotYet.
  ///
  /// In en, this message translates to:
  /// **'Not yet'**
  String get activityNotYet;

  /// No description provided for @activityTargetsReached.
  ///
  /// In en, this message translates to:
  /// **'Targets reached'**
  String get activityTargetsReached;

  /// No description provided for @activityDhikrCounted.
  ///
  /// In en, this message translates to:
  /// **'Dhikr counted'**
  String get activityDhikrCounted;

  /// No description provided for @activityByDhikr.
  ///
  /// In en, this message translates to:
  /// **'By dhikr'**
  String get activityByDhikr;

  /// No description provided for @activityCurrentTarget.
  ///
  /// In en, this message translates to:
  /// **'Current target'**
  String get activityCurrentTarget;

  /// No description provided for @activityKhatmaCurrent.
  ///
  /// In en, this message translates to:
  /// **'Current Khatma'**
  String get activityKhatmaCurrent;

  /// No description provided for @activityKhatmaStarted.
  ///
  /// In en, this message translates to:
  /// **'Started'**
  String get activityKhatmaStarted;

  /// No description provided for @activityKhatmaPace.
  ///
  /// In en, this message translates to:
  /// **'Pace'**
  String get activityKhatmaPace;

  /// No description provided for @activityKhatmaForecast.
  ///
  /// In en, this message translates to:
  /// **'Expected finish'**
  String get activityKhatmaForecast;

  /// No description provided for @activityKhatmaCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed Khatmas'**
  String get activityKhatmaCompleted;

  /// No description provided for @activityKhatmaSurahsDone.
  ///
  /// In en, this message translates to:
  /// **'Surahs finished'**
  String get activityKhatmaSurahsDone;

  /// No description provided for @activityKhatmaByJuz.
  ///
  /// In en, this message translates to:
  /// **'By juz'**
  String get activityKhatmaByJuz;

  /// No description provided for @activityKhatmaNotStarted.
  ///
  /// In en, this message translates to:
  /// **'Your Khatma starts with the next page you read.'**
  String get activityKhatmaNotStarted;

  /// No description provided for @activityKhatmaRestart.
  ///
  /// In en, this message translates to:
  /// **'Start a new Khatma'**
  String get activityKhatmaRestart;

  /// No description provided for @activityKhatmaRestartConfirm.
  ///
  /// In en, this message translates to:
  /// **'The pages read in this Khatma will be cleared. Finished Khatmas are kept.'**
  String get activityKhatmaRestartConfirm;

  /// No description provided for @activityKhatmaNone.
  ///
  /// In en, this message translates to:
  /// **'No Khatma finished yet.'**
  String get activityKhatmaNone;

  /// No description provided for @activityLastRead.
  ///
  /// In en, this message translates to:
  /// **'Last page read'**
  String get activityLastRead;

  /// No description provided for @activityEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing recorded yet'**
  String get activityEmptyTitle;

  /// No description provided for @activityEmptyPeriod.
  ///
  /// In en, this message translates to:
  /// **'No activity in this period.'**
  String get activityEmptyPeriod;

  /// No description provided for @activityEmptyHint.
  ///
  /// In en, this message translates to:
  /// **'Read the Quran or a hadith, say your adkar or count tasbih, and it shows here.'**
  String get activityEmptyHint;

  /// No description provided for @activityAcrossApp.
  ///
  /// In en, this message translates to:
  /// **'Across the app'**
  String get activityAcrossApp;

  /// No description provided for @activityCalendar.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get activityCalendar;

  /// No description provided for @activityAchievements.
  ///
  /// In en, this message translates to:
  /// **'Achievements'**
  String get activityAchievements;

  /// No description provided for @activityAchFirstPage.
  ///
  /// In en, this message translates to:
  /// **'First page read'**
  String get activityAchFirstPage;

  /// No description provided for @activityAchPages100.
  ///
  /// In en, this message translates to:
  /// **'100 pages'**
  String get activityAchPages100;

  /// No description provided for @activityAchFirstKhatma.
  ///
  /// In en, this message translates to:
  /// **'First Khatma'**
  String get activityAchFirstKhatma;

  /// No description provided for @activityAchStreak7.
  ///
  /// In en, this message translates to:
  /// **'7 days in a row'**
  String get activityAchStreak7;

  /// No description provided for @activityAchStreak30.
  ///
  /// In en, this message translates to:
  /// **'30 days in a row'**
  String get activityAchStreak30;

  /// No description provided for @activityAchRoutines7.
  ///
  /// In en, this message translates to:
  /// **'A week of morning and evening adkar'**
  String get activityAchRoutines7;

  /// No description provided for @activityAchHadith100.
  ///
  /// In en, this message translates to:
  /// **'100 hadith'**
  String get activityAchHadith100;

  /// No description provided for @activityAchTasbih1000.
  ///
  /// In en, this message translates to:
  /// **'1,000 tasbih'**
  String get activityAchTasbih1000;

  /// No description provided for @activityLess.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get activityLess;

  /// No description provided for @activityMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get activityMore;

  /// No description provided for @activityCountingNote.
  ///
  /// In en, this message translates to:
  /// **'A page counts as read after 40 seconds on screen, a hadith after 20. Days before this report was added aren\'t included.'**
  String get activityCountingNote;

  /// No description provided for @activityDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String activityDays(int count);

  /// No description provided for @activityPagesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String activityPagesCount(int count);

  /// No description provided for @activityOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{value} of {total}'**
  String activityOfTotal(String value, String total);

  /// No description provided for @activityPerDay.
  ///
  /// In en, this message translates to:
  /// **'{value} a day'**
  String activityPerDay(String value);

  /// No description provided for @activityPageNumber.
  ///
  /// In en, this message translates to:
  /// **'Page {page}'**
  String activityPageNumber(String page);

  /// No description provided for @prayerTimesTitle.
  ///
  /// In en, this message translates to:
  /// **'Prayer Times'**
  String get prayerTimesTitle;

  /// No description provided for @prayerFajr.
  ///
  /// In en, this message translates to:
  /// **'Fajr'**
  String get prayerFajr;

  /// No description provided for @prayerSunrise.
  ///
  /// In en, this message translates to:
  /// **'Sunrise'**
  String get prayerSunrise;

  /// No description provided for @prayerDhuhr.
  ///
  /// In en, this message translates to:
  /// **'Dhuhr'**
  String get prayerDhuhr;

  /// No description provided for @prayerAsr.
  ///
  /// In en, this message translates to:
  /// **'Asr'**
  String get prayerAsr;

  /// No description provided for @prayerMaghrib.
  ///
  /// In en, this message translates to:
  /// **'Maghrib'**
  String get prayerMaghrib;

  /// No description provided for @prayerIsha.
  ///
  /// In en, this message translates to:
  /// **'Isha'**
  String get prayerIsha;

  /// No description provided for @prayerTimesNext.
  ///
  /// In en, this message translates to:
  /// **'Next prayer'**
  String get prayerTimesNext;

  /// No description provided for @prayerTimesIn.
  ///
  /// In en, this message translates to:
  /// **'in {duration}'**
  String prayerTimesIn(String duration);

  /// No description provided for @prayerTimesHoursMinutes.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String prayerTimesHoursMinutes(String hours, String minutes);

  /// No description provided for @prayerTimesMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String prayerTimesMinutes(String minutes);

  /// No description provided for @prayerTimesToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get prayerTimesToday;

  /// No description provided for @prayerTimesMethod.
  ///
  /// In en, this message translates to:
  /// **'Calculation method'**
  String get prayerTimesMethod;

  /// No description provided for @prayerAsrStandard.
  ///
  /// In en, this message translates to:
  /// **'Standard (Shafi\'i, Maliki, Hanbali)'**
  String get prayerAsrStandard;

  /// No description provided for @prayerAsrHanafi.
  ///
  /// In en, this message translates to:
  /// **'Hanafi'**
  String get prayerAsrHanafi;

  /// No description provided for @prayerMethodMwl.
  ///
  /// In en, this message translates to:
  /// **'Muslim World League'**
  String get prayerMethodMwl;

  /// No description provided for @prayerMethodEgyptian.
  ///
  /// In en, this message translates to:
  /// **'Egyptian General Authority of Survey'**
  String get prayerMethodEgyptian;

  /// No description provided for @prayerMethodUmmAlQura.
  ///
  /// In en, this message translates to:
  /// **'Umm al-Qura, Makkah'**
  String get prayerMethodUmmAlQura;

  /// No description provided for @prayerMethodKarachi.
  ///
  /// In en, this message translates to:
  /// **'University of Islamic Sciences, Karachi'**
  String get prayerMethodKarachi;

  /// No description provided for @prayerMethodIsna.
  ///
  /// In en, this message translates to:
  /// **'Islamic Society of North America'**
  String get prayerMethodIsna;

  /// No description provided for @prayerMethodGulf.
  ///
  /// In en, this message translates to:
  /// **'Gulf Region'**
  String get prayerMethodGulf;

  /// No description provided for @prayerMethodKuwait.
  ///
  /// In en, this message translates to:
  /// **'Kuwait'**
  String get prayerMethodKuwait;

  /// No description provided for @prayerMethodQatar.
  ///
  /// In en, this message translates to:
  /// **'Qatar'**
  String get prayerMethodQatar;

  /// No description provided for @prayerMethodSingapore.
  ///
  /// In en, this message translates to:
  /// **'Singapore'**
  String get prayerMethodSingapore;

  /// No description provided for @prayerMethodTurkey.
  ///
  /// In en, this message translates to:
  /// **'Turkey (Diyanet)'**
  String get prayerMethodTurkey;

  /// No description provided for @prayerTimesServiceOffBody.
  ///
  /// In en, this message translates to:
  /// **'Turn on location in your device settings so the prayer times can be worked out for where you are.'**
  String get prayerTimesServiceOffBody;

  /// No description provided for @prayerTimesPermissionBody.
  ///
  /// In en, this message translates to:
  /// **'Prayer times need your location once to work out today\'s times here. Nothing is sent anywhere — the calculation happens entirely on this device.'**
  String get prayerTimesPermissionBody;

  /// No description provided for @prayerTimesPermissionDeniedBody.
  ///
  /// In en, this message translates to:
  /// **'Location access was turned off for this app. Enable it in Settings to see prayer times for where you are.'**
  String get prayerTimesPermissionDeniedBody;

  /// No description provided for @prayerTimesNote.
  ///
  /// In en, this message translates to:
  /// **'Times are calculated on this device. Your local mosque\'s timetable may differ by a few minutes.'**
  String get prayerTimesNote;

  /// No description provided for @prayerSetupTitle.
  ///
  /// In en, this message translates to:
  /// **'How should prayer times be calculated?'**
  String get prayerSetupTitle;

  /// No description provided for @prayerSetupBody.
  ///
  /// In en, this message translates to:
  /// **'Choose the method your local mosque follows. You can change it any time.'**
  String get prayerSetupBody;

  /// No description provided for @prayerSetupSuggested.
  ///
  /// In en, this message translates to:
  /// **'Suggested for your area'**
  String get prayerSetupSuggested;

  /// No description provided for @prayerSetupConfirm.
  ///
  /// In en, this message translates to:
  /// **'Show prayer times'**
  String get prayerSetupConfirm;

  /// No description provided for @prayerAsrHanafiHint.
  ///
  /// In en, this message translates to:
  /// **'Later Asr, when a shadow is twice its object\'s length'**
  String get prayerAsrHanafiHint;

  /// No description provided for @prayerRegionMwl.
  ///
  /// In en, this message translates to:
  /// **'Europe, the Far East, parts of the Americas'**
  String get prayerRegionMwl;

  /// No description provided for @prayerRegionEgyptian.
  ///
  /// In en, this message translates to:
  /// **'Africa, Syria, Iraq, Lebanon'**
  String get prayerRegionEgyptian;

  /// No description provided for @prayerRegionUmmAlQura.
  ///
  /// In en, this message translates to:
  /// **'Saudi Arabia, Yemen'**
  String get prayerRegionUmmAlQura;

  /// No description provided for @prayerRegionKarachi.
  ///
  /// In en, this message translates to:
  /// **'Pakistan, India, Bangladesh, Afghanistan'**
  String get prayerRegionKarachi;

  /// No description provided for @prayerRegionIsna.
  ///
  /// In en, this message translates to:
  /// **'United States, Canada'**
  String get prayerRegionIsna;

  /// No description provided for @prayerRegionGulf.
  ///
  /// In en, this message translates to:
  /// **'UAE, Oman, Bahrain'**
  String get prayerRegionGulf;

  /// No description provided for @prayerRegionKuwait.
  ///
  /// In en, this message translates to:
  /// **'Kuwait'**
  String get prayerRegionKuwait;

  /// No description provided for @prayerRegionQatar.
  ///
  /// In en, this message translates to:
  /// **'Qatar'**
  String get prayerRegionQatar;

  /// No description provided for @prayerRegionSingapore.
  ///
  /// In en, this message translates to:
  /// **'Singapore, Malaysia, Indonesia'**
  String get prayerRegionSingapore;

  /// No description provided for @prayerRegionTurkey.
  ///
  /// In en, this message translates to:
  /// **'Turkey, the Balkans'**
  String get prayerRegionTurkey;

  /// No description provided for @prayerSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Prayer settings'**
  String get prayerSettingsTitle;

  /// No description provided for @prayerSettingsMadhab.
  ///
  /// In en, this message translates to:
  /// **'Madhab (juristic school)'**
  String get prayerSettingsMadhab;

  /// No description provided for @prayerSettingsPreferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get prayerSettingsPreferences;

  /// No description provided for @prayerNotifyTitle.
  ///
  /// In en, this message translates to:
  /// **'Prayer notifications'**
  String get prayerNotifyTitle;

  /// No description provided for @prayerNotifyBody.
  ///
  /// In en, this message translates to:
  /// **'Get notified when each prayer time begins'**
  String get prayerNotifyBody;

  /// No description provided for @prayerAutoLocationTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-detect location'**
  String get prayerAutoLocationTitle;

  /// No description provided for @prayerAutoLocationBody.
  ///
  /// In en, this message translates to:
  /// **'Use GPS for accurate times'**
  String get prayerAutoLocationBody;

  /// No description provided for @prayerSettingsSave.
  ///
  /// In en, this message translates to:
  /// **'Save settings'**
  String get prayerSettingsSave;

  /// No description provided for @prayerNotificationBody.
  ///
  /// In en, this message translates to:
  /// **'It\'s time for {prayer}.'**
  String prayerNotificationBody(String prayer);

  /// No description provided for @prayerTimesWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get prayerTimesWeek;

  /// No description provided for @prayerTimesMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get prayerTimesMonth;

  /// No description provided for @prayerScheduleFilter.
  ///
  /// In en, this message translates to:
  /// **'Show schedule for'**
  String get prayerScheduleFilter;

  /// No description provided for @prayerScheduleDay.
  ///
  /// In en, this message translates to:
  /// **'Day'**
  String get prayerScheduleDay;

  /// No description provided for @prayerIqamahAt.
  ///
  /// In en, this message translates to:
  /// **'Iqamah {time}'**
  String prayerIqamahAt(String time);

  /// No description provided for @prayerIqamahIn.
  ///
  /// In en, this message translates to:
  /// **'Iqamah in {duration}'**
  String prayerIqamahIn(String duration);

  /// No description provided for @prayerVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Aadhan voice'**
  String get prayerVoiceTitle;

  /// No description provided for @prayerVoiceMakkah.
  ///
  /// In en, this message translates to:
  /// **'Makkah · Masjid al-Haram'**
  String get prayerVoiceMakkah;

  /// No description provided for @prayerVoiceMadinah.
  ///
  /// In en, this message translates to:
  /// **'Madinah · Masjid an-Nabawi'**
  String get prayerVoiceMadinah;

  /// No description provided for @prayerVoicePreview.
  ///
  /// In en, this message translates to:
  /// **'Play sample'**
  String get prayerVoicePreview;

  /// No description provided for @prayerVoiceStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get prayerVoiceStop;

  /// No description provided for @prayerVoiceMissing.
  ///
  /// In en, this message translates to:
  /// **'This voice\'s audio isn\'t in the app yet.'**
  String get prayerVoiceMissing;

  /// No description provided for @prayerAlertsTitle.
  ///
  /// In en, this message translates to:
  /// **'How to notify'**
  String get prayerAlertsTitle;

  /// No description provided for @prayerAlertsHint.
  ///
  /// In en, this message translates to:
  /// **'The same for all five prayers.'**
  String get prayerAlertsHint;

  /// No description provided for @prayerAlertAdhan.
  ///
  /// In en, this message translates to:
  /// **'Aadhan sound'**
  String get prayerAlertAdhan;

  /// No description provided for @prayerAlertVibrate.
  ///
  /// In en, this message translates to:
  /// **'Vibrate only'**
  String get prayerAlertVibrate;

  /// No description provided for @prayerChannelAdhan.
  ///
  /// In en, this message translates to:
  /// **'Aadhan · {voice}'**
  String prayerChannelAdhan(String voice);

  /// No description provided for @prayerChannelVibrate.
  ///
  /// In en, this message translates to:
  /// **'Prayer times · vibrate'**
  String get prayerChannelVibrate;

  /// No description provided for @prayerVoiceHargeisa.
  ///
  /// In en, this message translates to:
  /// **'Hargeisa · Ali Matan Mosque'**
  String get prayerVoiceHargeisa;

  /// No description provided for @prayerVoiceSyria.
  ///
  /// In en, this message translates to:
  /// **'Sabah Fakhri · Syria'**
  String get prayerVoiceSyria;

  /// No description provided for @prayerVoiceAaqib.
  ///
  /// In en, this message translates to:
  /// **'Aaqib Azeez'**
  String get prayerVoiceAaqib;

  /// No description provided for @prayerVoiceArkani.
  ///
  /// In en, this message translates to:
  /// **'Ibrahim Al-Arkani'**
  String get prayerVoiceArkani;

  /// No description provided for @prayerVoiceQatami.
  ///
  /// In en, this message translates to:
  /// **'Nasser Al-Qatami'**
  String get prayerVoiceQatami;

  /// No description provided for @prayerVoiceKhatba.
  ///
  /// In en, this message translates to:
  /// **'Suhaib Khatba'**
  String get prayerVoiceKhatba;

  /// No description provided for @prayerVoiceChebae.
  ///
  /// In en, this message translates to:
  /// **'Malek Chebae'**
  String get prayerVoiceChebae;

  /// No description provided for @prayerStyleHijazi.
  ///
  /// In en, this message translates to:
  /// **'Makkah'**
  String get prayerStyleHijazi;

  /// No description provided for @prayerStyleMadani.
  ///
  /// In en, this message translates to:
  /// **'Madani'**
  String get prayerStyleMadani;

  /// No description provided for @prayerStyleGulf.
  ///
  /// In en, this message translates to:
  /// **'Gulf'**
  String get prayerStyleGulf;

  /// No description provided for @prayerStyleLevantine.
  ///
  /// In en, this message translates to:
  /// **'Shami'**
  String get prayerStyleLevantine;

  /// No description provided for @prayerStyleOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get prayerStyleOther;

  /// No description provided for @prayerFajrVoiceTitle.
  ///
  /// In en, this message translates to:
  /// **'Fajr Aadhan'**
  String get prayerFajrVoiceTitle;

  /// No description provided for @prayerFajrVoiceHint.
  ///
  /// In en, this message translates to:
  /// **'Fajr always plays its own Aadhan, which adds “prayer is better than sleep”.'**
  String get prayerFajrVoiceHint;

  /// No description provided for @prayerFajrSame.
  ///
  /// In en, this message translates to:
  /// **'Same voice as the other prayers'**
  String get prayerFajrSame;

  /// No description provided for @prayerSectionCalculation.
  ///
  /// In en, this message translates to:
  /// **'Calculation'**
  String get prayerSectionCalculation;

  /// No description provided for @prayerSectionAadhan.
  ///
  /// In en, this message translates to:
  /// **'Aadhan'**
  String get prayerSectionAadhan;

  /// No description provided for @prayerSectionLocation.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get prayerSectionLocation;

  /// No description provided for @prayerVoiceUse.
  ///
  /// In en, this message translates to:
  /// **'Use this voice'**
  String get prayerVoiceUse;

  /// No description provided for @prayerVoiceTapToHear.
  ///
  /// In en, this message translates to:
  /// **'Tap a voice to hear it'**
  String get prayerVoiceTapToHear;

  /// No description provided for @prayerAsrStandardShort.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get prayerAsrStandardShort;

  /// No description provided for @prayerMaqamTitle.
  ///
  /// In en, this message translates to:
  /// **'Maqam'**
  String get prayerMaqamTitle;

  /// No description provided for @prayerColumnAdhan.
  ///
  /// In en, this message translates to:
  /// **'Aadhan'**
  String get prayerColumnAdhan;

  /// No description provided for @prayerColumnIqamah.
  ///
  /// In en, this message translates to:
  /// **'Iqamah'**
  String get prayerColumnIqamah;

  /// No description provided for @prayerAlertOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get prayerAlertOff;

  /// No description provided for @prayerModeSilent.
  ///
  /// In en, this message translates to:
  /// **'Silent'**
  String get prayerModeSilent;

  /// No description provided for @prayerModeVibrate.
  ///
  /// In en, this message translates to:
  /// **'Vibration only'**
  String get prayerModeVibrate;

  /// No description provided for @prayerModeSound.
  ///
  /// In en, this message translates to:
  /// **'Sound only'**
  String get prayerModeSound;

  /// No description provided for @prayerModeSoundVibrate.
  ///
  /// In en, this message translates to:
  /// **'Sound + vibration'**
  String get prayerModeSoundVibrate;

  /// No description provided for @prayerStopAdhan.
  ///
  /// In en, this message translates to:
  /// **'Stop Aadhan'**
  String get prayerStopAdhan;

  /// No description provided for @prayerStopAdhanHint.
  ///
  /// In en, this message translates to:
  /// **'To stop the Aadhan: tap its notification, press Stop Aadhan, or press a volume button. It plays at the alarm volume, even on vibrate or silent.'**
  String get prayerStopAdhanHint;

  /// No description provided for @prayerExactTitle.
  ///
  /// In en, this message translates to:
  /// **'Aadhan at the exact time'**
  String get prayerExactTitle;

  /// No description provided for @prayerExactBody.
  ///
  /// In en, this message translates to:
  /// **'Android may play the Aadhan up to an hour late. To hear it right on time, turn on “Alarms & reminders” for this app on the next page.'**
  String get prayerExactBody;

  /// No description provided for @prayerBlockedTitle.
  ///
  /// In en, this message translates to:
  /// **'Aadhan is blocked on this phone'**
  String get prayerBlockedTitle;

  /// No description provided for @prayerBlockedBody.
  ///
  /// In en, this message translates to:
  /// **'The phone is blocking this app’s notifications, so the Aadhan cannot play.'**
  String get prayerBlockedBody;

  /// No description provided for @prayerOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Aadhan is off'**
  String get prayerOffTitle;

  /// No description provided for @prayerOffBody.
  ///
  /// In en, this message translates to:
  /// **'No prayer will notify you.'**
  String get prayerOffBody;

  /// No description provided for @prayerAlertsTurnOn.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get prayerAlertsTurnOn;

  /// No description provided for @prayerMethodAll.
  ///
  /// In en, this message translates to:
  /// **'All methods'**
  String get prayerMethodAll;

  /// No description provided for @prayerSegAdhan.
  ///
  /// In en, this message translates to:
  /// **'Aadhan'**
  String get prayerSegAdhan;

  /// No description provided for @prayerSegSound.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get prayerSegSound;

  /// No description provided for @prayerSegVibrate.
  ///
  /// In en, this message translates to:
  /// **'Vibrate'**
  String get prayerSegVibrate;

  /// No description provided for @prayerSegSilent.
  ///
  /// In en, this message translates to:
  /// **'Silent'**
  String get prayerSegSilent;

  /// No description provided for @settingsSectionAdvanced.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get settingsSectionAdvanced;

  /// No description provided for @advancedOptionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Advanced Options'**
  String get advancedOptionsTitle;

  /// No description provided for @advancedOptionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Back up and restore your data'**
  String get advancedOptionsSubtitle;

  /// No description provided for @backupSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get backupSectionTitle;

  /// No description provided for @backupExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get backupExportTitle;

  /// No description provided for @backupExportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save bookmarks, notes, tags, sessions, Tasbih and more to a backup file'**
  String get backupExportSubtitle;

  /// No description provided for @backupExportCsvTitle.
  ///
  /// In en, this message translates to:
  /// **'Export CSV'**
  String get backupExportCsvTitle;

  /// No description provided for @backupExportCsvSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save bookmarks as a spreadsheet (export only)'**
  String get backupExportCsvSubtitle;

  /// No description provided for @backupImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get backupImportTitle;

  /// No description provided for @backupImportSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Restore your data from a backup file'**
  String get backupImportSubtitle;

  /// No description provided for @backupExported.
  ///
  /// In en, this message translates to:
  /// **'Data exported to {path}'**
  String backupExported(String path);

  /// No description provided for @backupExportError.
  ///
  /// In en, this message translates to:
  /// **'Error exporting data'**
  String get backupExportError;

  /// No description provided for @backupImportConfirm.
  ///
  /// In en, this message translates to:
  /// **'If you import this file, it will replace all your bookmarks with {bookmarks} bookmark(s) and {tags} tag(s). Import?'**
  String backupImportConfirm(int bookmarks, int tags);

  /// No description provided for @backupImportAction.
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get backupImportAction;

  /// No description provided for @backupImportInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid backup file (or unable to read backup file).'**
  String get backupImportInvalid;

  /// No description provided for @backupImportPermission.
  ///
  /// In en, this message translates to:
  /// **'Unable to read backup file due to permissions error.'**
  String get backupImportPermission;

  /// No description provided for @backupImportDone.
  ///
  /// In en, this message translates to:
  /// **'Import complete'**
  String get backupImportDone;

  /// No description provided for @backupImportConfirmExtras.
  ///
  /// In en, this message translates to:
  /// **'It will also replace your notes, ayah and hadith tags, hadith bookmarks, reading sessions, Tasbih, calendar notes, Hisnul Muslim and activity history with the ones in this file.'**
  String get backupImportConfirmExtras;

  /// No description provided for @backupImportRestart.
  ///
  /// In en, this message translates to:
  /// **'Import complete. The app will now close. Open it again to see all your restored data.'**
  String get backupImportRestart;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en', 'so'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
    case 'so':
      return AppLocalizationsSo();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
