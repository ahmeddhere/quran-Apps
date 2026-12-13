// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Somali (`so`).
class AppLocalizationsSo extends AppLocalizations {
  AppLocalizationsSo([String locale = 'so']) : super(locale);

  @override
  String get appTitle => 'Quraan';

  @override
  String get commonCancel => 'Ka noqo';

  @override
  String get commonCancelUpper => 'KA NOQO';

  @override
  String get commonSave => 'Kaydi';

  @override
  String get commonDelete => 'Tirtir';

  @override
  String get commonRemove => 'Ka saar';

  @override
  String get commonClose => 'Xir';

  @override
  String get commonSearch => 'Raadi';

  @override
  String get commonClear => 'Tirtir';

  @override
  String get commonTryAgain => 'Isku day mar kale';

  @override
  String get commonRetry => 'Isku day mar kale';

  @override
  String get commonOk => 'Haye';

  @override
  String get commonAdd => 'Ku dar';

  @override
  String get commonCreate => 'Samee';

  @override
  String get commonRename => 'Magac beddel';

  @override
  String get commonRestart => 'Dib u bilow';

  @override
  String get commonReset => 'Dib u deji';

  @override
  String get commonUndo => 'Ka noqo';

  @override
  String get commonClearAll => 'Tirtir dhammaan';

  @override
  String get commonNext => 'Xiga';

  @override
  String get commonGo => 'Tag';

  @override
  String get commonMore => 'Wax kale';

  @override
  String get commonToday => 'Maanta';

  @override
  String get commonSettings => 'Dejinta';

  @override
  String get commonPlay => 'Daar';

  @override
  String get commonPause => 'Hakad';

  @override
  String get commonResume => 'Sii wad';

  @override
  String get commonStop => 'Jooji';

  @override
  String get commonPreparing => 'Diyaarinaya…';

  @override
  String get commonNote => 'Qoraal';

  @override
  String get commonTag => 'Summad';

  @override
  String get commonTags => 'Summadaha';

  @override
  String get commonNewTag => 'Summad cusub';

  @override
  String get commonShare => 'La wadaag';

  @override
  String get commonCopy => 'Koobiyee';

  @override
  String get commonDownloaded => 'La soo dejiyay';

  @override
  String get commonComingSoon =>
      'Waxaan ka shaqaynaynaa qaybtan. Dib u eeg dhawaan.';

  @override
  String get commonPage => 'Bog';

  @override
  String commonPageNumber(int page) {
    return 'Bog $page';
  }

  @override
  String get commonSurah => 'Suurad';

  @override
  String commonSurahTitle(String name) {
    return 'Suuradda $name';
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
    return 'Aayad $number';
  }

  @override
  String get commonMakki => 'Makki';

  @override
  String get commonMadani => 'Madani';

  @override
  String get commonHadith => 'Xadiis';

  @override
  String get commonSessions => 'Fadhiyada';

  @override
  String get commonNewSession => 'Fadhi cusub';

  @override
  String get commonNoReadingSessions => 'Weli ma jiraan fadhiyo akhris';

  @override
  String get commonNoReadingSessionsHint =>
      'Mid samee si aad u haysato meel akhris oo gooni ah oo loogu talagalay akhriska maalinlaha, dib-u-eegista xifdiga, ama waxbarashada.';

  @override
  String commonCouldNotSaveTag(String name) {
    return 'Lama kaydin karin \"$name\". Isku day mar kale.';
  }

  @override
  String get commonNoTagsYet => 'Weli summado ma jiraan — mid ka samee hoos.';

  @override
  String get commonTranslation => 'Tarjuma';

  @override
  String get commonShowTranslation => 'Muuji tarjumaada';

  @override
  String get commonHideTranslation => 'Qari tarjumaada';

  @override
  String get commonSearchLanguageOrTranslator => 'Raadi luqad ama turjumaan';

  @override
  String commonNoTranslationsMatch(String query) {
    return 'Ma jiraan tarjumado la mid ah \"$query\".';
  }

  @override
  String get commonCantLoadTranslations =>
      'Lama soo gelin karo liiska tarjumaadaha.\nHubi xiriirkaaga oo isku day mar kale.';

  @override
  String commonRightToLeft(String language) {
    return '$language  ·  midig ilaa bidix';
  }

  @override
  String get commonJustNow => 'hadda';

  @override
  String get commonJustNowCapital => 'Hadda';

  @override
  String commonMinutesAgo(int minutes) {
    return '$minutes daq kahor';
  }

  @override
  String commonHoursAgo(int hours) {
    return '$hours saac kahor';
  }

  @override
  String commonDaysAgo(int days) {
    return '$days maal kahor';
  }

  @override
  String commonWeeksAgo(int weeks) {
    return '$weeks tod kahor';
  }

  @override
  String commonMonthsAgo(int months) {
    return '$months bil kahor';
  }

  @override
  String commonYearsAgo(int years) {
    return '$years sano kahor';
  }

  @override
  String get audioDownloadFailed =>
      'Codka lama soo dejin karin — hubi xiriirkaaga oo isku day mar kale.';

  @override
  String get audioPlaybackFailed =>
      'Khalad ayaa dhacay markii codkan la shidayay.';

  @override
  String audioInsufficientStorage(String needed, String available) {
    return 'Kaydin kuma filna si codkan loo soo dejiyo: waxaa loo baahan yahay $needed, waxaa bannaan $available oo keliya.';
  }

  @override
  String get khatmaReminderTitle => 'Maanta ma aadan akhrin Khatmadaada';

  @override
  String get khatmaReminderBody =>
      'Qaado Kitaabkaaga ka hor inta aysan maalintu dhammaan.';

  @override
  String get khatmaReminderChannelName => 'Xusuusinta Khatmada';

  @override
  String get khatmaReminderChannelDescription =>
      'Wuxuu ku xusuusiyaa marka aadan maanta weli akhrin Khatmadaada';

  @override
  String get settingsSectionDisplay => 'Muuqaalka';

  @override
  String get settingsLanguage => 'Luqadda';

  @override
  String get settingsLanguageSubtitle =>
      'Luqadda liisaska iyo badhamada barnaamijka';

  @override
  String get settingsDarkMode => 'Habka Mugdiga';

  @override
  String get settingsDarkModeSubtitle =>
      'Rog midabada bogga si loogu akhriyo iftiin yar';

  @override
  String get settingsSectionDownloadOptions => 'Doorashooyinka Soo Dejinta';

  @override
  String get settingsStreaming => 'Toos u dhageyso';

  @override
  String get settingsStreamingSubtitle =>
      'Codka toos u dhageyso intii aad soo dejin lahayd';

  @override
  String get settingsDownloadAmount => 'Inta la soo dejinayo';

  @override
  String get settingsDownloadAmountSubtitle =>
      'Inta la doorbido in la soo dejiyo ee codka aan isku xirnayn';

  @override
  String get audioManagerTitle => 'Maamulka Codadka';

  @override
  String get settingsAudioManagerSubtitle =>
      'Soo deji ama tirtir akhrinta iyo Tafsiirka';

  @override
  String get settingsSectionReadingPreferences => 'Doorashooyinka Akhriska';

  @override
  String get settingsPageTypeExperimental => 'Nooca Bogga (tijaabo)';

  @override
  String get settingsPageTypeSubtitle => 'Dooro nooca bogagga akhriska';

  @override
  String get settingsPageType => 'Nooca Bogga';

  @override
  String get settingsKhatmaScrolling => 'Khatmada (Dhaqdhaqaaqa)';

  @override
  String get settingsKhatmaScrollingSubtitle =>
      'Qaybta akhristuhu ku dhex socdo';

  @override
  String get settingsNotify => 'Ogeysii';

  @override
  String get settingsNotifySubtitle =>
      'I xusuusi haddii aanan akhrin Khatmadayda';

  @override
  String get settingsShowPageInfo => 'Muuji macluumaadka bogga';

  @override
  String get settingsShowPageInfoSubtitle =>
      'Muuji lambarka bogga, magaca Suuradda iyo lambarka Juz\'-ka inta aad akhrinayso';

  @override
  String get settingsDisplayMarkerPopups => 'Muuji digniinaha calaamadaha';

  @override
  String get settingsDisplayMarkerPopupsSubtitle =>
      'Muuji digniin marka aad gaarto juz\', xisbi, iwm.';

  @override
  String get settingsHighlightBookmarks => 'Iftiimi calaamadaha';

  @override
  String get settingsHighlightBookmarksSubtitle =>
      'Iftiimi aayadaha la calaamadeeyay inta aad akhrinayso';

  @override
  String get settingsVolumeKeyNavigation => 'Ku dhex mar badhamada codka';

  @override
  String get settingsVolumeKeyNavigationSubtitle =>
      'Bogagga ku kala gudub badhamada codka';

  @override
  String get settingsSectionSubacOptions => 'Doorashooyinka Subac AI';

  @override
  String get settingsSubacRange => 'Xadka';

  @override
  String get settingsSubacRangeSubtitle =>
      'Horay loo doortay marka Subac AI furmo';

  @override
  String get settingsSubacStartFrom => 'Ka bilow';

  @override
  String get settingsSubacStartFromSubtitle => 'Halka fadhigu ka bilaabmo';

  @override
  String get settingsSubacFirstReciter => 'Akhristaha koowaad';

  @override
  String get settingsSubacFirstReciterSubtitle =>
      'Cidda akhrinaysa aayadda koowaad';

  @override
  String get settingsSubacFirstReciterDialog =>
      'Akhristaha koowaad ee Subac AI';

  @override
  String get subacGettingReady => 'Diyaarin';

  @override
  String get subacWhoReciter => 'Qaariga';

  @override
  String get subacWhoYou => 'Adiga';

  @override
  String get scrollingModeContinuous => 'Joogsi la\'aan';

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
      'Akhri adigoon joogsan, Juz\' ama Xisbi ilaa kan ku xiga';

  @override
  String get scrollingModeThuluthDescription =>
      'Quraanka oo loo qaybiyay saddex qaybood oo siman';

  @override
  String get scrollingModeJaladDescription =>
      'Toddoba jalad, mid walba maalin ka mid ah toddobaadka';

  @override
  String get scrollingModeSedexJuzDescription =>
      'Toban koox, koox walba saddex Juz\'';

  @override
  String get scrollingModeLabaJuzDescription =>
      'Shan iyo toban koox, koox walba laba Juz\'';

  @override
  String get scrollingModeJuzDescription =>
      'Soddon qaybood oo siman oo Quraanka ah';

  @override
  String get scrollingModeXisbiDescription =>
      'Lixdan qaybood, laba Juz\' kasta';

  @override
  String scrollingModeNext(String unit) {
    return '$unit ku xiga';
  }

  @override
  String get downloadAmountPage => 'Bog';

  @override
  String get downloadAmountSurahs => 'Suurado';

  @override
  String get downloadAmountJuz => 'Juz\'';

  @override
  String get mushafPageTypeClassic => 'Mushafka Caadiga ah';

  @override
  String get mushafPageTypeMadani => 'Mushafka Madiina';

  @override
  String get mushafPageTypeClassicDetail =>
      'Sadar sadar, wuxuu la socdaa app-ka';

  @override
  String get mushafPageTypeMadaniDetail =>
      'Daabacaadda Majmaca Malik Fahad, 1441 H';

  @override
  String get mushafPageTypeIntro =>
      'Dooro Mushafka bogaggaagu ka yimaadaan. Meeshaada, calaamadahaaga iyo qoraaladaadu sidooda ayay ahaanayaan.';

  @override
  String get mushafPageTypeInUse => 'Waa la isticmaalayaa';

  @override
  String get mushafPageTypeUse => 'Isticmaal Mushafkan';

  @override
  String get mushafPageTypeDownload => 'Soo deji';

  @override
  String mushafPageTypeDownloadSize(String size) {
    return 'Soo deji ($size)';
  }

  @override
  String mushafPageTypeDownloading(int percent) {
    return 'Waa la soo dejinayaa $percent%';
  }

  @override
  String get mushafPageTypeChecking => 'Bogagga ayaa la hubinayaa…';

  @override
  String get mushafPageTypeFailed =>
      'Soo dejintu way istaagtay. Taabo si aad isku daydo.';

  @override
  String get mushafPageTypeCancel => 'Jooji soo dejinta';

  @override
  String get mushafPageTypePreviewUnavailable =>
      'Muuqaalku wuxuu u baahan yahay internet';

  @override
  String mushafPageTypeUpdating(int percent) {
    return 'Daabacaadda cusub ayaa la soo dejinayaa $percent% — sii akhri';
  }

  @override
  String get mushafPageTypeUpdateFailed =>
      'Soo dejinta daabacaadda cusub way istaagtay.';

  @override
  String get subacRangePage => 'Bog';

  @override
  String get subacRangeSurah => 'Suurad';

  @override
  String get subacRangeJuz => 'Juz';

  @override
  String get subacStartCurrentPage => 'Bogga hadda';

  @override
  String get subacStartSelectedRange => 'Xadka la doortay';

  @override
  String indexSurahSubtitle(int count, String type) {
    return '$count aayadood - $type';
  }

  @override
  String get adkarTitle => 'Hisnul Muslim';

  @override
  String get adkarAllDhikr => 'Dhammaan Adkaarta';

  @override
  String get adkarFavorites => 'Kuwa la jecel yahay';

  @override
  String adkarDuasCount(int count) {
    return '$count ducooyin';
  }

  @override
  String get adkarNoFavorites => 'Weli wax la jecel yahay ma jiraan';

  @override
  String get adkarNoFavoritesHint =>
      'Taabo xiddigta ducada kasta si aad halkan ugu kaydiso.';

  @override
  String get adkarSearchHint => 'Raadi Hisnul Muslim';

  @override
  String get adkarNoResults => 'Wax ducooyin ah lama helin';

  @override
  String get adkarBack5Seconds => 'Dib u celi 5 ilbiriqsi';

  @override
  String get adkarFavorite => 'Ku dar kuwa la jecel yahay';

  @override
  String get adkarUnfavorite => 'Ka saar kuwa la jecel yahay';

  @override
  String get adkarRestartDuaQuestion => 'Dib ma u bilaabaysaa ducadan?';

  @override
  String adkarRestartDuaBody(String name) {
    return 'Tani waxay tirtiraysaa tirinta dhikri kasta ee \"$name\".';
  }

  @override
  String get adkarFavoriteThisDua => 'Ku dar ducadan kuwa la jecel yahay';

  @override
  String get adkarShareThisDhikr => 'La wadaag dhikrigan';

  @override
  String adkarDhikrPosition(int index, int total) {
    return 'Dhikri $index ee $total';
  }

  @override
  String get adkarRestartDua => 'Dib u bilow ducadan';

  @override
  String get commonDecreaseTextSize => 'Yaree cabbirka qoraalka';

  @override
  String get commonIncreaseTextSize => 'Kordhi cabbirka qoraalka';

  @override
  String get adkarResetDhikr => 'Dib u deji dhikrigan';

  @override
  String adkarRepeatTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jeer',
      one: 'Hal mar',
    );
    return '$_temp0';
  }

  @override
  String get adhkarMorning => 'Subaxa';

  @override
  String get adhkarEvening => 'Fiidka';

  @override
  String get adhkarSource => 'Laga soo xigtay Xisnul Muslim';

  @override
  String audioSurahsDownloaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count suuradood ayaa la soo dejiyay',
      one: '$count suurad ayaa la soo dejiyay',
    );
    return '$_temp0';
  }

  @override
  String get audioDownloadAllSurahs => 'Soo deji dhammaan suuradaha';

  @override
  String audioDownloadingPercent(int percent) {
    return 'Waa la soo dejinayaa… $percent%';
  }

  @override
  String get audioAllSurahsDownloaded =>
      'Dhammaan suuradaha waa la soo dejiyay';

  @override
  String get audioDownloadDatabase => 'Soo deji keydka';

  @override
  String get audioDatabase => 'Keydka Codka';

  @override
  String audioDownloadedMbOfSurah(String done, String total, int surah) {
    return 'La soo dejiyay $done MB / $total MB oo suuradda $surah';
  }

  @override
  String get audioDatabaseDownloaded => 'Keydka waa la soo dejiyay';

  @override
  String get audioDatabaseHint => 'Waqtiyada aayadaha ee iftiiminta';

  @override
  String get audioDeleteSurah => 'Tirtir suuradda';

  @override
  String get audioDownloadSurah => 'Soo deji suuradda';

  @override
  String get audioDownloadQueued => 'Waa la sugayaa — taabo si aad u joojiso';

  @override
  String get audioDownloadTapToRetry =>
      'Soo dejintu way istaagtay — taabo si aad isku daydo';

  @override
  String get audioPreviousAyah => 'Aayadda hore';

  @override
  String get audioNextAyah => 'Aayadda xigta';

  @override
  String get audioRepeatInfinite => 'Ku celi aayadda (∞) — taabo 1×';

  @override
  String audioRepeatCount(int count, String nextCount) {
    return 'Ku celi aayadda ($count×) — taabo $nextCount';
  }

  @override
  String get audioRepeatOff => 'Ku celi aayadda — taabo 2×';

  @override
  String get audioAyahRange => 'Aayadaha la dhageysanayo';

  @override
  String get audioRangeFrom => 'Laga bilaabo';

  @override
  String get audioRangeTo => 'Ilaa';

  @override
  String get audioRangeApply => 'Daar';

  @override
  String get audioRangeSetRepeat => 'Ku celi guud';

  @override
  String get audioRangeEachRepeat => 'Ku celi aayad';

  @override
  String get audioRangeSpeed => 'Xawaaraha';

  @override
  String get audioRangeOnly => 'Ku ekow aayadahan oo kaliya';

  @override
  String get subacResume => 'Sii wad Subac AI';

  @override
  String get subacPause => 'Hakad Subac AI';

  @override
  String get audioSelectReciter => 'Dooro qaari';

  @override
  String get audioSelectReciterTitle => 'Dooro Qaari';

  @override
  String get audioDownloadAndPlay => 'Soo deji oo dhageyso';

  @override
  String get audioPickBeforeDownload =>
      'Weli kuma jiro taleefankaaga. Marka hore dooro Sheekha — codkiisa oo keliya ayaa la soo dejin doonaa.';

  @override
  String audioDownloadingProgress(int completed, int total) {
    return 'Waa la soo dejinayaa $completed/$total';
  }

  @override
  String get audioTapToChooseReciter => 'Taabo si aad u doorato qaari';

  @override
  String get audioPlaying => 'Waa socdaa';

  @override
  String get audioPaused => 'Waa hakad';

  @override
  String get audioReadyToPlay => 'Diyaar u ah in la daaro';

  @override
  String get subacStatusPaused => 'Subac AI waa hakad';

  @override
  String get subacStatusListen => 'Subac AI — dhageyso';

  @override
  String get subacStatusYourTurn => 'Subac AI — waa kaa';

  @override
  String get subacStatusComplete => 'Subac AI waa dhammaaday';

  @override
  String get subacName => 'Subac AI';

  @override
  String get audioAllReciters => 'Dhammaan qaarriyada';

  @override
  String get audioNotDownloaded => 'Aan la soo dejin';

  @override
  String get audioSearchReciters => 'Raadi qaari';

  @override
  String get audioCurrentReciter => 'Qaariga hadda';

  @override
  String get audioOnThisPhone => 'Taleefankan ku jira';

  @override
  String get audioSavedTag => 'La keydiyay';

  @override
  String get audioNewTag => 'Cusub';

  @override
  String get audioNewReciters => 'Qaarriyo cusub';

  @override
  String tafsirNotAvailableYet(int surah, int ayah) {
    return 'Tafsiirka $surah:$ayah weli lama heli karo.';
  }

  @override
  String get tafsirNoInternet =>
      'Internet ma jiro. Ku xirmo oo mar kale taabo Tafsiirka.';

  @override
  String get tafsirTooSlow =>
      'Internetku aad buu u gaabis yahay. Isku day mar kale xiriir ka wanaagsan.';

  @override
  String get tafsirServerUnavailable =>
      'Server-ka Tafsiirka ma jawaabayo. Mar dambe isku day.';

  @override
  String get tafsirNotOnServer => 'Codka Tafsiirkan weli kuma jiro server-ka.';

  @override
  String get tafsirInterrupted =>
      'Soo dejintu way go\'day. Taabo Tafsiirka si aad mar kale isugu dayto.';

  @override
  String get tafsirNoSpace =>
      'Kaydinta taleefankaagu kuma filna. Qayb kasta oo Tafsiir ah waxay u baahan tahay ku dhawaad 60 MB.';

  @override
  String get tafsirDownloadFailed =>
      'Codka Tafsiirka lama soo dejin karin. Isku day mar kale.';

  @override
  String get tafsirNotInBuild => 'Codka Tafsiirku kuma jiro noocan barnaamijka';

  @override
  String get bookmarkSaveFailed =>
      'Calaamaddan lama kaydin karin. Fadlan isku day mar kale.';

  @override
  String get bookmarkRemoveFailed =>
      'Calaamaddan lama saari karin. Fadlan isku day mar kale.';

  @override
  String get bookmarkClearFailed =>
      'Calaamadahaaga lama tirtiri karin. Fadlan isku day mar kale.';

  @override
  String get bookmarkRestoreFailed =>
      'Calaamadahaaga lama soo celin karin. Fadlan isku day mar kale.';

  @override
  String get sessionCreateFailed =>
      'Fadhigan lama samayn karin. Fadlan isku day mar kale.';

  @override
  String get sessionSwitchFailed =>
      'Fadhiyada akhriska lama beddeli karin. Fadlan isku day mar kale.';

  @override
  String get sessionRenameFailed =>
      'Magaca fadhigan lama beddeli karin. Fadlan isku day mar kale.';

  @override
  String get sessionDeleteFailed =>
      'Fadhigan lama tirtiri karin. Fadlan isku day mar kale.';

  @override
  String get tagSaveFailed =>
      'Summaddan lama kaydin karin. Fadlan isku day mar kale.';

  @override
  String get tagDeleteFailed =>
      'Summaddan lama tirtiri karin. Fadlan isku day mar kale.';

  @override
  String get tagsClearAllBookmarksQuestion =>
      'Ma tirtiraysaa dhammaan calaamadaha?';

  @override
  String tagsClearAllBookmarksBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Tani waxay ka saaraysaa $count calaamadood dhammaan Suuradaha. Isla markiiba waad ka noqon kartaa.',
      one:
          'Tani waxay ka saaraysaa 1 calaamad dhammaan Suuradaha. Isla markiiba waad ka noqon kartaa.',
    );
    return '$_temp0';
  }

  @override
  String tagsClearedBookmarks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count calaamadood ayaa la tirtiray',
      one: '1 calaamad ayaa la tirtiray',
    );
    return '$_temp0';
  }

  @override
  String tagsDeleteTagQuestion(String name) {
    return 'Ma tirtiraysaa \"$name\"?';
  }

  @override
  String get tagsDeleteTagBody =>
      'Tani waxay tirtiraysaa summadda iyo aayad kasta oo lagu kaydiyay. Calaamadahaaga wax isbeddel ah kuma iman doono.';

  @override
  String get tagsNothingSaved => 'Weli waxba lama kaydin';

  @override
  String get tagsNothingSavedHint =>
      'Calaamadee bog adigoo akhrinaya, ama aayad si dheer u taabo oo summad u sii, halkan ayay ka muuqan doontaa.';

  @override
  String get tagsLastPage => 'Boggii ugu dambeeyay';

  @override
  String get tagsAyahBookmarks => 'Calaamadaha Aayadaha';

  @override
  String get tagsEnterName => 'Geli magac';

  @override
  String get tagsName => 'Magaca';

  @override
  String get tagsNoAyahsYet => 'Weli aayado ma jiraan';

  @override
  String tagsAyahCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count aayadood',
      one: '1 aayad',
    );
    return '$_temp0';
  }

  @override
  String get tagsNoAyahsTagged => 'Weli aayado lama summadayn.';

  @override
  String get tagsDeleteTag => 'Tirtir summadda';

  @override
  String tagsAyahTitle(String surah, int number) {
    return '$surah — Aayadda $number';
  }

  @override
  String tagsPageAndAge(int page, String age) {
    return 'Bog $page · $age';
  }

  @override
  String get tagsRemoveTag => 'Ka saar summadda';

  @override
  String bookmarkAyahJuzAge(int ayah, int juz, String age) {
    return 'Aayad $ayah · Juz\' $juz · $age';
  }

  @override
  String get bookmarkRemove => 'Ka saar calaamadda';

  @override
  String get sessionsRenameSession => 'Magac u beddel fadhiga';

  @override
  String get sessionsTitleHint => 'tusaale: Juz\'ka maalinlaha';

  @override
  String sessionsKindTitle(String kind) {
    return 'Fadhiyada $kind';
  }

  @override
  String sessionsNewKindSession(String kind) {
    return 'Fadhi $kind cusub';
  }

  @override
  String get sessionsActive => 'Firfircoon';

  @override
  String get sessionsHadithUnavailable => 'Xadiisku lama heli karo';

  @override
  String get hadithEmptyChapterTitle => 'Weli xadiisyo halkan ma yaallaan';

  @override
  String get hadithEmptyChapterBody =>
      'Xadiisyada babkan kuma jiraan xogta hadda.';

  @override
  String get hadithMyFiles => 'Faylashayda';

  @override
  String get hadithNoSavedFiles => 'Weli fayl la kaydiyay ma jiro';

  @override
  String get hadithNoSavedFilesHint =>
      'Xadiisyada ku kaydi galal adigoo isticmaalaya liiska akhriyaha.';

  @override
  String get hadithNoLongerAvailable => 'Xadiiskan hadda lama heli karo';

  @override
  String get hadithBookmarksEmptyTitle => 'Weli xadiis lama kaydin';

  @override
  String get hadithBookmarksEmptyHint =>
      'Riix badhanka calaamadda markaad akhrinayso xadiis si aad halkan ugu kaydiso.';

  @override
  String get hadithRecentSearches => 'Raadintii u dambaysay';

  @override
  String get hadithNavSaved => 'Kaydsan';

  @override
  String get hadithSavedTitle => 'Xadiisyada kaydsan';

  @override
  String get hadithClearAllSavedQuestion =>
      'Ma tirtirtaa dhammaan xadiisyada kaydsan?';

  @override
  String hadithClearAllBookmarksBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count xadiis oo la kaydiyay',
      one: '1 xadiis oo la kaydiyay',
    );
    return 'Tani waxay tirtiraysaa $_temp0. Isla markiiba waad soo celin kartaa.';
  }

  @override
  String get commonCopied => 'Waa la koobiyeeyay';

  @override
  String get commonFeatureNotAvailable => 'Qaybtan weli lama heli karo';

  @override
  String get hadithTableOfContents => 'Tusmada kitaabka';

  @override
  String get hadithBaabList => 'Babbada';

  @override
  String get hadithBeforeFirstBaab => 'Ka hor babka koowaad';

  @override
  String get hadithBaabHeadingOnly => 'Cinwaan keliya — xadiis ma leh';

  @override
  String get hadithGoToNumber => 'U gudub lambarka xadiiska';

  @override
  String hadithSearchInBookHint(String book) {
    return 'Ka raadi $book';
  }

  @override
  String get commonNoResults => 'Natiijo ma jirto';

  @override
  String get hadithNoResultsHint =>
      'Isku day eray kale, ama si toos ah lambarka xadiiska.';

  @override
  String get hadithNavHome => 'Hoyga';

  @override
  String get hadithStartOver => 'Ka bilow bilowga';

  @override
  String get hadithStartOverMessage =>
      'Ma iloobaysaa xadiiskii aad akhrinaysay? Qaybta Xadiiska waxay ka furmi doontaa liiska kutubta ilaa aad mid kale akhrido.';

  @override
  String get hadithStartOverConfirm => 'Dib u bilow';

  @override
  String get hadithStartOverDone => 'Meeshii akhriska waa la tirtiray.';

  @override
  String get hadithNavBooks => 'Kutubta';

  @override
  String get hadithNavSearch => 'Raadi';

  @override
  String get hadithNavHomeSemantic => 'Kutubta Xadiiska';

  @override
  String get hadithNavBooksSemantic => 'Cutubyada kitaabkan';

  @override
  String get hadithNavSearchSemantic => 'Raadi kutubta xadiiska';

  @override
  String get hadithNavSessionsSemantic => 'Fadhiyada akhriska';

  @override
  String get hadithNavMoreSemantic => 'Ficillo akhris oo dheeraad ah';

  @override
  String get hadithSearchInThisBook => 'Ka raadi kitaabkan';

  @override
  String get hadithCopyTakhrij => 'Koobiyee tixraaca cilmiga';

  @override
  String get hadithShare => 'La wadaag xadiiska';

  @override
  String get hadithCreateFolder => 'Samee gal cusub';

  @override
  String get hadithNoNarratorInfo => 'Taariikh nololeed looma hayo wariyahan';

  @override
  String get hadithNoNarratorInfoBody =>
      'Taariikhda wariyayaasha kuma jirto xogta hadda.';

  @override
  String get hadithListen => 'Dhageyso';

  @override
  String get hadithListenTooltip => 'Dhageyso xadiiskan';

  @override
  String get hadithMeaning => 'Macnaha';

  @override
  String get hadithMeaningTooltip => 'Dhageyso macnaha';

  @override
  String get hadithTranslate => 'Turjun';

  @override
  String get hadithTranslateTooltip => 'Turjun xadiiskan';

  @override
  String get hadithNoteTooltip => 'Ku dar qoraal xadiiskan';

  @override
  String get hadithTagTooltip => 'Summadee xadiiskan';

  @override
  String get hadithSearchHint => 'Raadi Xadiis (Carabi, Ingiriisi ama lambar)';

  @override
  String get hadithSearchTitle => 'Raadin';

  @override
  String get hadithSearchTabHadith => 'Xadiis';

  @override
  String get hadithSearchTabNarrators => 'Wariyayaasha';

  @override
  String get hadithSearchTabBaabs => 'Babbada';

  @override
  String get hadithSearchButton => 'Raadi';

  @override
  String get hadithSearchFieldHint => 'Qor erayga raadinta';

  @override
  String get hadithSearchIntroHadithTitle => 'Ku raadi xadiis';

  @override
  String get hadithSearchIntroHadithBody =>
      'Qor xadiis, qayb ka mid ah, ama lambarkiisa si aad u aragto xadiisyada ku habboon';

  @override
  String get hadithSearchIntroNarratorsTitle => 'Ku raadi wariye';

  @override
  String get hadithSearchIntroNarratorsBody =>
      'Qor magaca wariyaha si aad u aragto xadiisyada uu ku jiro silsiladooda';

  @override
  String get hadithSearchIntroBaabsTitle => 'Raadi babbada';

  @override
  String get hadithSearchIntroBaabsBody =>
      'Qor eray ka mid ah cinwaanka babka si aad u aragto babbada ku habboon';

  @override
  String get hadithSearchNoBaabs => 'Bab lama helin';

  @override
  String get hadithNotFound => 'Xadiis lama helin';

  @override
  String get hadithNotFoundWords =>
      'Isku day erayo kale, Carabi ama Ingiriisi.';

  @override
  String get hadithNotFoundNumber =>
      'Xadiis lambarkaas leh ma jiro. Isku day mid kale.';

  @override
  String hadithNarratedBy(String narrator) {
    return 'Waxaa weriyay $narrator';
  }

  @override
  String get hadithNoTranslation => 'Tarjumo lama heli karo';

  @override
  String get hadithNoTranslationBody =>
      'Xadiiskan ma laha tarjumo Ingiriisi ah oo ku jirta qalabkan.';

  @override
  String get hadithNumberNotInBook =>
      'Xadiis lambarkaas leh kuma jiro kitaabkan';

  @override
  String hadithNumberNotInBookRange(String range) {
    return 'Xadiis lambarkaas leh kuma jiro kitaabkan ($range)';
  }

  @override
  String get hadithNumberLabel => 'Lambarka xadiiska';

  @override
  String hadithNumberRangeHint(String range) {
    return 'Lambarka xadiiska ($range)';
  }

  @override
  String get hadithAudioListen => 'Dhageyso xadiiskan';

  @override
  String hadithAudioTrackTitle(String book, String number) {
    return '$book, xadiiska $number';
  }

  @override
  String get hadithTextAudio => 'Nasul Xadiis';

  @override
  String get hadithExplanationSheikh => 'Sh Cabdillaahi Cali Geelle';

  @override
  String get hadithExplanationNotOnServer =>
      'Sharaxa xadiiskan weli server-ka kuma jiro.';

  @override
  String get hadithAudioPlayThis => 'Shid xadiiska shaashadda ku jira';

  @override
  String get hadithAudioLoading => 'Codka waa la soo dejinayaa…';

  @override
  String get hadithAudioNotRecorded => 'Xadiiskan weli lama duubin.';

  @override
  String get hadithAudioNoInternet =>
      'Internet ma jiro. Ku xirmo oo mar kale isku day.';

  @override
  String get hadithAudioServerUnavailable =>
      'Server-ka codka ma jawaabayo. Mar dambe isku day.';

  @override
  String get hadithAudioNoSpace =>
      'Kaydinta taleefankaagu kuma filna si codkan loo soo dejiyo.';

  @override
  String hadithAudioBackSeconds(int seconds) {
    return 'Dib u celi $seconds ilbiriqsi';
  }

  @override
  String hadithAudioForwardSeconds(int seconds) {
    return 'Hor u mari $seconds ilbiriqsi';
  }

  @override
  String hadithAudioNumber(String number) {
    return 'Xadiis $number';
  }

  @override
  String get hadithAudioPrevious => 'Xadiiskii hore';

  @override
  String get hadithAudioNext => 'Xadiiska xiga';

  @override
  String get hadithAudioRange => 'Xadiisyada la dhageysanayo';

  @override
  String get hadithAudioRangeEachRepeat => 'Ku celi xadiis';

  @override
  String get hadithAudioRangeOnly => 'Ku ekow xadiisyadan oo kaliya';

  @override
  String get hadithAudioRepeatInfinite => 'Ku celi xadiiska (∞) — taabo 1×';

  @override
  String hadithAudioRepeatCount(int count, String nextCount) {
    return 'Ku celi xadiiska ($count×) — taabo $nextCount';
  }

  @override
  String get hadithAudioRepeatOff => 'Ku celi xadiiska — taabo 2×';

  @override
  String get hijriMonth1 => 'Muxarram';

  @override
  String get hijriMonth2 => 'Safar';

  @override
  String get hijriMonth3 => 'Rabiicul Awwal';

  @override
  String get hijriMonth4 => 'Rabiicul Aakhir';

  @override
  String get hijriMonth5 => 'Jumaadal Uulaa';

  @override
  String get hijriMonth6 => 'Jumaadal Aakhira';

  @override
  String get hijriMonth7 => 'Rajab';

  @override
  String get hijriMonth8 => 'Shacbaan';

  @override
  String get hijriMonth9 => 'Ramadaan';

  @override
  String get hijriMonth10 => 'Shawwaal';

  @override
  String get hijriMonth11 => 'Dul Qacda';

  @override
  String get hijriMonth12 => 'Dul Xijja';

  @override
  String get gregorianMonth1 => 'Janaayo';

  @override
  String get gregorianMonth2 => 'Febraayo';

  @override
  String get gregorianMonth3 => 'Maarso';

  @override
  String get gregorianMonth4 => 'Abriil';

  @override
  String get gregorianMonth5 => 'Maajo';

  @override
  String get gregorianMonth6 => 'Juun';

  @override
  String get gregorianMonth7 => 'Luuliyo';

  @override
  String get gregorianMonth8 => 'Ogost';

  @override
  String get gregorianMonth9 => 'Sebtembar';

  @override
  String get gregorianMonth10 => 'Oktoobar';

  @override
  String get gregorianMonth11 => 'Nofembar';

  @override
  String get gregorianMonth12 => 'Desembar';

  @override
  String get weekday1 => 'Isniin';

  @override
  String get weekdayShort1 => 'Isn';

  @override
  String get weekday2 => 'Talaado';

  @override
  String get weekdayShort2 => 'Tal';

  @override
  String get weekday3 => 'Arbaco';

  @override
  String get weekdayShort3 => 'Arb';

  @override
  String get weekday4 => 'Khamiis';

  @override
  String get weekdayShort4 => 'Kha';

  @override
  String get weekday5 => 'Jimco';

  @override
  String get weekdayShort5 => 'Jim';

  @override
  String get weekday6 => 'Sabti';

  @override
  String get weekdayShort6 => 'Sab';

  @override
  String get weekday7 => 'Axad';

  @override
  String get weekdayShort7 => 'Axd';

  @override
  String get eventIslamicNewYear => 'Sannadka Cusub ee Hijriyada';

  @override
  String get eventIslamicNewYearDescription =>
      'Maalinta koowaad ee Muxarram, bilowga sannadka Hijriyada.';

  @override
  String get eventAshura => 'Caashuura';

  @override
  String get eventAshuraDescription => 'Tobanka Muxarram, oo la soomo.';

  @override
  String get eventMawlid => 'Mawliidka Nabiga';

  @override
  String get eventMawlidDescription =>
      'Taariikhda caadiga ah ee dhalashada Nabiga ﷺ.';

  @override
  String get eventRamadanStart => 'Bilowga Ramadaan';

  @override
  String get eventRamadanStartDescription =>
      'Maalinta koowaad ee bisha soonka.';

  @override
  String get eventLaylatAlQadr => 'Laylatul Qadr (inta badan la xuso)';

  @override
  String get eventLaylatAlQadrDescription =>
      'Habeenka Qadarka — inta badan waxaa la xusaa 27-ka Ramadaan, inkastoo uu ku beegan yahay mid ka mid ah habeennada kisiga ah ee tobanka dambe, oo aan lagu go\'aamin hal taariikh.';

  @override
  String get eventEidAlFitr => 'Ciidul Fidri';

  @override
  String get eventEidAlFitrDescription => 'Ciidda lagu soo gunaanado Ramadaan.';

  @override
  String get eventHajjSeason => 'Xilliga Xajka';

  @override
  String get eventHajjSeasonDescription => 'Maalmaha cibaadada Xajka.';

  @override
  String get eventDayOfArafah => 'Maalinta Carafo';

  @override
  String get eventDayOfArafahDescription =>
      'Sagaalka Dul Xijja, maalinta tiirka ugu weyn ee Xajka.';

  @override
  String get eventEidAlAdha => 'Ciidul Adxa';

  @override
  String get eventEidAlAdhaDescription =>
      'Ciidda udhxiyada, tobanka Dul Xijja.';

  @override
  String get calendarTitle => 'Taariikhda Hijriyada';

  @override
  String calendarHijriDate(int day, String month, int year) {
    return '$day $month $year H';
  }

  @override
  String calendarGregorianDate(String month, int day, int year) {
    return '$day $month $year';
  }

  @override
  String calendarGregorianRangeSameMonth(
    String month,
    int startDay,
    int endDay,
    int year,
  ) {
    return '$startDay–$endDay $month $year';
  }

  @override
  String calendarGregorianRangeCrossMonth(
    String startMonth,
    int startDay,
    String endMonth,
    int endDay,
    int year,
  ) {
    return '$startDay $startMonth – $endDay $endMonth $year';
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
    return '$count maal kadib';
  }

  @override
  String get calendarDisclaimer =>
      'Taariikhaha waxaa lagu xisaabiyaa jadwalka Hijriyada, ee ma aha muuqashada bisha ee la xaqiijiyay. Ogeysiisyada deegaanka (tusaale Ramadaan ama Ciid) waxay dhici karaan maalin ka hor ama ka dib.';

  @override
  String get calendarUpcoming => 'Soo socda';

  @override
  String get calendarPreviousMonth => 'Bishii hore';

  @override
  String get calendarNextMonth => 'Bisha xigta';

  @override
  String get calendarNoteHint => 'Ku dar xusuusin gaar ah maalintan…';

  @override
  String get qiblaTitle => 'Jihada Qiblada';

  @override
  String get qiblaServiceOffTitle => 'Adeegyada goobta way dansan yihiin';

  @override
  String get qiblaServiceOffBody =>
      'Ka shid goobta dejinta qalabkaaga si jiheeyuhu u ogaado jihada Qiblada meesha aad joogto.';

  @override
  String get qiblaOpenLocationSettings => 'Fur dejinta goobta';

  @override
  String get qiblaPermissionNeededTitle =>
      'Ogolaanshaha goobta ayaa loo baahan yahay';

  @override
  String get qiblaPermissionNeededBody =>
      'Jiheeyaha Qiblada wuxuu u baahan yahay goobtaada hal mar si uu u ogaado jihada Kacbada. Waxba meel kale looma diro — xisaabtu gebi ahaanba waxay ka dhacdaa qalabkan.';

  @override
  String get qiblaAllowLocation => 'Ogolow helitaanka goobta';

  @override
  String get qiblaPermissionDeniedTitle => 'Ogolaanshaha goobta waa la diiday';

  @override
  String get qiblaPermissionDeniedBody =>
      'Helitaanka goobta waa laga xiray barnaamijkan. Ka shid Dejinta si aad u isticmaasho jiheeyaha Qiblada.';

  @override
  String get qiblaOpenAppSettings => 'Fur dejinta barnaamijka';

  @override
  String get qiblaNoPositionTitle => 'Goobtaada lama helin';

  @override
  String get qiblaNoPositionBody =>
      'Hubi in cirku kuu muuqdo (ama aad daaqad u dhowdahay) oo isku day mar kale.';

  @override
  String get qiblaFindingLocation => 'Waa la raadinayaa goobtaada…';

  @override
  String get qiblaLabel => 'Qiblada';

  @override
  String get qiblaHeading => 'Jihada';

  @override
  String get qiblaDistance => 'Masaafada';

  @override
  String qiblaDistanceKm(String distance) {
    return '$distance km';
  }

  @override
  String qiblaNoCompass(int degrees) {
    return 'Qalabkan ma laha dareeme jiheeye. U jeeso waqooyi, kadibna u wareeg $degrees° dhanka saacadda si aad u wajahdo Kacbada.';
  }

  @override
  String get qiblaCalibrate =>
      'Saxnaanta jiheeyuhu way hooseysaa. Taleefankaaga u dhaqaaji qaabka lambarka 8, kana fogee birta ama birlabta, si aad u hagaajiso.';

  @override
  String get qiblaFacing => 'Waxaad wajahaysaa Qiblada';

  @override
  String get qiblaTurnAround => 'Dib u jeeso';

  @override
  String get qiblaTurnRight => 'U leexo midig';

  @override
  String get qiblaTurnLeft => 'U leexo bidix';

  @override
  String get tasbihTitle => 'Tasbiixa';

  @override
  String get tasbihChooseDhikr => 'Dooro dhikri';

  @override
  String get tasbihLoops => 'Wareegyada';

  @override
  String get tasbihTotalCount => 'Wadarta';

  @override
  String get tasbihVibrate => 'Gariir';

  @override
  String get tasbihSound => 'Cod';

  @override
  String get tasbihHint =>
      'Taabo goobada si aad u tiriso · hay si aad uga noqoto';

  @override
  String get tasbihMilestones => 'Heerarka';

  @override
  String get tasbihLifetimeTotal => 'Dhikrigaaga guud';

  @override
  String tasbihMilestoneNext(String remaining, String milestone) {
    return 'Waxaa kuu hadhay $remaining si aad u gaarto $milestone';
  }

  @override
  String tasbihMilestoneReached(String count) {
    return 'Waxaad gaartay $count dhikri';
  }

  @override
  String tasbihLoopComplete(String dhikr, int target) {
    return '$dhikr × $target waa dhammaaday';
  }

  @override
  String get tasbihResetQuestion => 'Dib ma u dejinaysaa tirinta?';

  @override
  String tasbihResetBody(String dhikr) {
    return 'Tani waxay tirtiraysaa tirinta iyo wareegyada $dhikr.';
  }

  @override
  String tasbihTarget(int target) {
    return 'Hadafka $target';
  }

  @override
  String get tasbihAddCustom => 'Ku dar dhikri gaar ah';

  @override
  String get tasbihVibrateOnTap => 'Gariir marka hadafka la gaaro';

  @override
  String get tasbihSoundOnTap => 'Cod marka hadafka la gaaro';

  @override
  String get tasbihTargetForDhikr => 'Hadafka dhikrigan';

  @override
  String get tasbihPhrase => 'Weedha';

  @override
  String get tasbihArabicOptional => 'Carabi (ikhtiyaari)';

  @override
  String get tasbihTargetCount => 'Tirada hadafka';

  @override
  String get tasbihCountPerTap => 'Tirinta taabasho kasta';

  @override
  String get tasbihCountPerTapHint =>
      'Inta taabasho kastaa ku darayso — tusaale 10 marka aad tobanka farood hal mar ku tirinayso.';

  @override
  String get tasbihCustomStep => 'Gaar ah';

  @override
  String tasbihOfTarget(int target) {
    return 'ee $target';
  }

  @override
  String get toolsTitle => 'Qalabka';

  @override
  String get toolsQuickActions => 'Ficillo Degdeg ah';

  @override
  String get toolsOn => 'Shidan';

  @override
  String get libraryTitle => 'Maktabada';

  @override
  String get libraryLessons => 'Duruus';

  @override
  String get libraryLectures => 'Muxaadaraat';

  @override
  String get libraryTools => 'Adawaat';

  @override
  String get dailyReminderTitle => 'Thaakiratal Yowm';

  @override
  String get dailyReminderDua => 'Ducada';

  @override
  String get fiqhTitle => 'Fiqh al-Shafi\'i';

  @override
  String get fiqhNavLabel => 'Fiqh';

  @override
  String get fiqhChooseLevel => 'Dooro heer';

  @override
  String fiqhLevelNumber(int number) {
    return 'Heerka $number';
  }

  @override
  String get fiqhLevel1Name => 'Marxaladda Bilowga';

  @override
  String get fiqhLevel2Name => 'Marxaladda Dhexe';

  @override
  String get fiqhLevel3Name => 'Marxaladda Xeeldheerayaasha';

  @override
  String get fiqhLevel4Name => 'Marxaladda Culimada iyo Muftiyada';

  @override
  String fiqhBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kitaab',
      one: '1 kitaab',
    );
    return '$_temp0';
  }

  @override
  String get fiqhBookComingSoon => 'Qoraalka kitaabkan dhawaan ayuu imanayaa';

  @override
  String get wordNoteHint => 'tusaale: naxariis, ma aha cadho';

  @override
  String get translationChangeLanguage => 'Beddel luqadda';

  @override
  String translationDownloadFailed(String name) {
    return '$name lama soo dejin karin. Hubi xiriirkaaga oo isku day mar kale.';
  }

  @override
  String get translationChooseTitle => 'Dooro Tarjumo';

  @override
  String get translationAvailableToDownload => 'Diyaar u ah soo dejin';

  @override
  String get translationPickerSubtitle =>
      'Akhri macnaha aayadaha oo ay la socdaan Carabiga.';

  @override
  String get translationReadingNow => 'Hadda la akhrinayo';

  @override
  String get translationAllTranslations => 'Dhammaan tarjumaadaha';

  @override
  String get translationServiceUnreachable =>
      'Adeegga tarjumaadda lama gaari karo — Carabiga oo keliya ayaa la muujinayaa ilaa aad dib ugu xirmayso.';

  @override
  String get translationNotSavedOffline =>
      'Tarjumaaddan weli looma kaydin akhris aan internet lahayn.';

  @override
  String get translationNoteLabel => 'FIIRO GAAR AH';

  @override
  String translationSurahHeader(String meaning, String revelation, int count) {
    return '$meaning  ·  $revelation  ·  $count aayadood';
  }

  @override
  String get mushafDownloadTitle => 'Quraanka Kariimka ah';

  @override
  String get mushafDownloadDownloading =>
      'Bog kasta waa la soo dejinayaa si loogu akhriyo internet la\'aan. Tani hal mar ayay dhacdaa.';

  @override
  String get mushafDownloadProcessing => 'Waa la habaynayaa…';

  @override
  String get mushafDownloadFailed =>
      'Xiriirku wuu go\'ay. Horumarkaaga waa la kaydiyay.';

  @override
  String get mushafDownloadReady => 'Diyaar.';

  @override
  String get mushafPageLoadFailed => 'Boggan lama soo dejin karo.';

  @override
  String mushafPagesProgress(int done, int total) {
    return '$done / $total bog';
  }

  @override
  String mushafPagesChecked(int done, int total) {
    return '$done / $total bog ayaa la hubiyay';
  }

  @override
  String mushafPagesSavedReconnecting(int done, int total) {
    return '$done / $total bog ayaa la kaydiyay · dib ayaa loo xirayaa…';
  }

  @override
  String get readerSubacComplete =>
      'Subac AI waa dhammaaday — si fiican ayaad u akhriday';

  @override
  String get readerAutoScrollEnd =>
      'Dhaqdhaqaaqa tooska ah wuu istaagay — dhammaadka Kitaabka';

  @override
  String get readerSubacUnavailable => 'Subac AI laguma heli karo boggan';

  @override
  String get readerToggleBars => 'Muuji ama qari baararka';

  @override
  String get readerPreviousPage => 'Boggii hore';

  @override
  String get readerNextPage => 'Bogga xiga';

  @override
  String get readerDecreaseAutoScrollSpeed =>
      'Yaree xawaaraha dhaqdhaqaaqa tooska ah';

  @override
  String get readerIncreaseAutoScrollSpeed =>
      'Kordhi xawaaraha dhaqdhaqaaqa tooska ah';

  @override
  String get readerAddBookmark => 'Ku dar calaamad';

  @override
  String get ayahCopied => 'Aayadda waa la koobiyeeyay';

  @override
  String get noteSaveFailed =>
      'Qoraalkan lama kaydin karin. Isku day mar kale.';

  @override
  String goToPageSurahVerses(String name, int count) {
    return 'Suuradda $name waxay leedahay $count aayadood';
  }

  @override
  String goToPageRange(int firstPage, int lastPage) {
    return 'Boggu waa inuu u dhexeeyaa $firstPage iyo $lastPage';
  }

  @override
  String get goToPageEnterPageOrSurah => 'Geli bog ama dooro suurad';

  @override
  String get goToPageTitle => 'U gudub Bog';

  @override
  String get goToPageVerse => 'Aayadda';

  @override
  String get readerToggleAudioPlayer => 'Fur ama xir ciyaaraha codka';

  @override
  String get readerPlayRecitation => 'Daar akhrinta';

  @override
  String get readerStopAutoScroll => 'Jooji dhaqdhaqaaqa tooska ah';

  @override
  String get readerStartAutoScroll => 'Bilow dhaqdhaqaaqa tooska ah';

  @override
  String get readerAutoScroll => 'Dhaqdhaqaaq toos ah';

  @override
  String get searchNoMatchingVerses => 'Aayado la mid ah ma jiraan';

  @override
  String get navQuranSemantic => 'Ku noqo Kitaabka';

  @override
  String get navFiqhSemantic => 'Fiqh al-Shafi\'i — heerarka iyo kutubta';

  @override
  String get navToolsSemantic =>
      'Duruus, muxaadaraat, qalabka iyo xusuusta maanta';

  @override
  String get navSessionsSemantic => 'Fadhiyada akhriska ee la kaydiyay';

  @override
  String get navHadithSemantic => 'Xadiis — dhawaan';

  @override
  String get indexTabIndex => 'Tusmada';

  @override
  String get indexTabParts => 'Qaybaha';

  @override
  String get indexTabBookmarks => 'Calaamadaha';

  @override
  String get indexSearchSurahNames => 'Ka raadi magacyada suuradaha';

  @override
  String get indexNoSurahMatches => 'Suurad la mid ah ma jirto';

  @override
  String indexHizbLine(int hizb, String surah, int ayah) {
    return 'Xisbi $hizb · $surah: $ayah';
  }

  @override
  String readerSectionHizb(int hizb) {
    return 'Xisbi $hizb';
  }

  @override
  String readerSectionHizbQuarter(String fraction, int hizb) {
    return '$fraction Xisbi $hizb';
  }

  @override
  String readerSectionSemantics(String section, String juz) {
    return 'Qaybta hadda: $section, $juz';
  }

  @override
  String get topBarCloseSearch => 'Xir raadinta';

  @override
  String get topBarIndexAndMenu => 'Tusmada iyo liiska';

  @override
  String get topBarSearchMushaf => 'Ka raadi Kitaabka';

  @override
  String get topBarSearchMushafOrPage =>
      'Raadi aayad ama lambarka bogga (1–604)';

  @override
  String get topBarClearSearch => 'Tirtir raadinta';

  @override
  String get topBarLightMode => 'U beddel habka iftiinka';

  @override
  String get topBarDarkMode => 'U beddel habka mugdiga';

  @override
  String get topBarMoreOptions => 'Doorashooyin kale';

  @override
  String get ayahActionTilawa => 'Tilaawo';

  @override
  String get ayahActionPlayTooltip => 'Daar aayaddan';

  @override
  String get ayahActionTafsir => 'Tafsiir';

  @override
  String get ayahActionTafsirTooltip => 'Tafsiirka aayaddan';

  @override
  String get ayahActionTarjuma => 'Tarjuma';

  @override
  String get ayahActionSubacTooltip => 'Ka xifdi aayaddan';

  @override
  String get ayahActionHifz => 'Macalin AI';

  @override
  String get ayahActionHifzTooltip => 'Ku celi macalinka oo hubi aayaddan';

  @override
  String get hifzStartLesson => 'Bilow casharka';

  @override
  String get hifzDoneTurn => 'Dhammeeyay';

  @override
  String get hifzChecking => 'Waa la hubinayaa…';

  @override
  String get hifzWellDone => 'Si fiican!';

  @override
  String get hifzListenAgain => 'Dhegeyso mar kale';

  @override
  String get hifzMovingOn => 'Aayadda xigta';

  @override
  String get hifzAudioFailed => 'Akhriska lama soo dejin karin';

  @override
  String hifzLessonSummary(int passed, int total) {
    return '$passed ka mid ah $total aayadood ayaad xifdisay';
  }

  @override
  String get hifzRepeatWeak => 'Ku celi aayadaha daciifka ah';

  @override
  String get hifzDone => 'Dhammee';

  @override
  String get macalinListen => 'Dhegeyso';

  @override
  String macalinListenSub(int ayah) {
    return 'Aayadda $ayah';
  }

  @override
  String get macalinYourTurn => 'Waa markaaga';

  @override
  String macalinYourTurnSub(int ayah) {
    return 'Akhri aayadda $ayah, kadib taabo «Dhammeeyay»';
  }

  @override
  String get macalinGettingReady => 'Waa la diyaarinayaa…';

  @override
  String get macalinGettingRecitation => 'Akhriska waa la keenayaa…';

  @override
  String macalinDownloading(int percent) {
    return 'Waa la soo dejinayaa $percent%';
  }

  @override
  String get macalinFirstTimeOnly => 'Markii ugu horreysay oo keliya';

  @override
  String get macalinListenThenSay => 'Kadib mar kale akhri';

  @override
  String get macalinLegendRight => 'Sax';

  @override
  String get macalinLegendAlmost => 'Ku dhawaad';

  @override
  String get macalinLegendPractice => 'Tababar';

  @override
  String get hifzModelNotConfigured => 'Meesha moodeelka lama qeexin';

  @override
  String get hifzDownloadFailed =>
      'Soo dejintu way fashilantay — hubi xiriirka';

  @override
  String get hifzMicDenied => 'Ka ogolow makarafoonka dejinta';

  @override
  String get hifzGenericError => 'Wax baa khaldamay';

  @override
  String get hifzAttribution =>
      'Moodeelka codka: Muno459 / Quran-Lab (NPL-1.1)';

  @override
  String get ayahActionShareTooltip => 'La wadaag aayaddan';

  @override
  String get ayahActionCopyTooltip => 'Koobiyee aayaddan';

  @override
  String get ayahActionTagTooltip => 'Summadee aayaddan';

  @override
  String get ayahActionNoteTooltip => 'Qoraal ku saabsan eraygan';

  @override
  String subacEnterPageBetween(int firstPage, int lastPage) {
    return 'Geli bog u dhexeeya $firstPage iyo $lastPage';
  }

  @override
  String get subacStepAyahRange => 'Xadka aayadaha';

  @override
  String get subacStepWhoStarts => 'Cidda bilaabaysa';

  @override
  String subacSetupTitle(String step) {
    return 'Subac AI — $step';
  }

  @override
  String get subacStart => 'Bilow Subac AI';

  @override
  String get subacPreparingAudio => 'Codka waa la diyaarinayaa…';

  @override
  String subacDownloadingAudio(int completed, int total) {
    return 'Codka waa la soo dejinayaa — $completed/$total';
  }

  @override
  String get subacFrom => 'Laga bilaabo';

  @override
  String get subacTo => 'Ilaa';

  @override
  String get subacChooseRange => 'Dooro xadka aayadaha la dib u eegayo';

  @override
  String get subacRangeUnit => 'Halbeegga xadka';

  @override
  String get subacWhoFirst => 'Yaa qaadanaya doorka koowaad?';

  @override
  String get subacReciterFirstSubtitle =>
      'Qaarigu wuu furayaa; dooradaadu way ka dambeysaa';

  @override
  String get subacYouFirstSubtitle => 'Dooradaadu waa koowaad, xifdi ahaan';

  @override
  String get subacListen => 'Dhageyso';

  @override
  String get subacYourTurn => 'Waa kaa';

  @override
  String get subacDone => 'Dhammaad';

  @override
  String subacCountdown(String title, int seconds) {
    return '$title ${seconds}s';
  }

  @override
  String get subacStop => 'Jooji Subac AI';

  @override
  String get tafsirDownloadsTitle => 'Codka Tafsiirka';

  @override
  String tafsirPartsDownloaded(int downloaded, int total) {
    return '$downloaded ka mid ah $total qaybood ayaa la soo dejiyay';
  }

  @override
  String get tafsirDownloadAll => 'Soo deji Tafsiirka oo dhan';

  @override
  String tafsirPartsLeft(int count, String size) {
    return '$count qaybood ayaa haray · qiyaastii $size';
  }

  @override
  String get tafsirAllDownloaded =>
      'Dhammaan qaybaha Tafsiirka waa la soo dejiyay';

  @override
  String tafsirSurahsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count suuro ayaa haray',
      one: '$count suuro ayaa haray',
    );
    return '$_temp0';
  }

  @override
  String get tafsirAllSurahsDownloaded =>
      'Dhammaan suuradaha Tafsiirka waa la soo dejiyay';

  @override
  String tafsirConfirmSurahsBody(int count) {
    return 'Tani waxay soo dejinaysaa $count suuro, fayl aayad kasta, sidaa darteed waxay noqon kartaa mid weyn. Isticmaal Wi-Fi haddii aad awooddo, oo app-ka hay furan ilaa uu dhammaado. Aayadaha aad horey u haysatay waa laga boodayaa.';
  }

  @override
  String get audioRecitationsTitle => 'Akhriska Qur\'aanka';

  @override
  String audioRecitersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count qaari',
      one: '$count qaari',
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
      other: '$count sheekh',
      one: '$count sheekh',
    );
    return '$_temp0';
  }

  @override
  String tafsirAyahsDownloaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count aayadood ayaa la soo dejiyay',
      one: '$count aayad ayaa la soo dejiyay',
    );
    return '$_temp0';
  }

  @override
  String tafsirSurahAyahsDownloaded(int downloaded, int total) {
    return '$downloaded ka mid ah $total aayadood ayaa la soo dejiyay';
  }

  @override
  String tafsirDeleteSurahConfirm(String surah) {
    return 'Ma tirtiraysaa Tafsiirka la soo dejiyay ee $surah?';
  }

  @override
  String tafsirDownloadingPart(int part, int total, int percent) {
    return 'Waxaa la soo dejinayaa qaybta $part ee $total… $percent%';
  }

  @override
  String tafsirPartTitle(int number) {
    return 'Xisbiga $number-aad';
  }

  @override
  String tafsirLessonTitle(int number) {
    return 'Qaybta $number-aad';
  }

  @override
  String get tafsirConfirmTitle => 'Ma soo dejinaysaa Tafsiirka oo dhan?';

  @override
  String tafsirConfirmBody(int count, String size) {
    return 'Tani waxay soo dejinaysaa $count qaybood, qiyaastii $size. Isticmaal Wi-Fi haddii aad awooddo, oo app-ka hay furan ilaa uu dhammaado. Qaybaha aad horey u haysatay waa laga boodayaa.';
  }

  @override
  String get tafsirConfirmDownload => 'Soo deji';

  @override
  String get tafsirStopDownload => 'Jooji soo dejinta';

  @override
  String get tafsirDeleteAll => 'Tirtir dhammaan codka Tafsiirka';

  @override
  String tafsirDeleteAllConfirm(String size) {
    return 'Ma tirtiraysaa dhammaan codka Tafsiirka la soo dejiyay ($size)? Mar kale ayaad soo dejin kartaa.';
  }

  @override
  String tafsirDownloadStoppedBecause(String reason) {
    return 'Soo dejintii way joogsatay: $reason';
  }

  @override
  String get onboardingLanguageTitle => 'Dooro luuqadaada';

  @override
  String get onboardingLanguageSubtitle =>
      'Tani waxay beddeshaa menu-yada iyo badhamada app-ka. Mar dambe waad ka beddeli kartaa Settings.';

  @override
  String get onboardingContinue => 'Sii wad';

  @override
  String get onboardingNotificationsTitle => 'Ogolow ogeysiisyada';

  @override
  String get onboardingNotificationsBody =>
      'Ogeysiisyadu waxay muujiyaan xakameynta akhrinta, horumarka soo dejinta iyo xasuusinta akhriska maalinlaha ah. Wax kale ma jiraan.';

  @override
  String get onboardingNotificationsDenied =>
      'Waa hagaag. Ogeysiisyada mar dambe ka daar Settings-ka taleefankaaga.';

  @override
  String get onboardingAllow => 'Ogolow';

  @override
  String get onboardingNotNow => 'Hadda ma aha';

  @override
  String get hifzStopLesson => 'Jooji';

  @override
  String get macalinListening => 'Taleefanku wuu dhegeysanayaa';

  @override
  String get commonHelp => 'Caawimaad';

  @override
  String get helpIntro =>
      'Taabo mawduuc si aad u aragto sida uu u shaqeeyo, tallaabo tallaabo.';

  @override
  String helpStepNumber(int number) {
    return 'Tallaabada $number';
  }

  @override
  String get helpReadingTitle => 'Akhrinta Kitaabka';

  @override
  String get helpReadingStep1 =>
      'Bogga dhinac u jiid, ama taabo geeskiisa bidix ama midig, si aad bogagga u rogto.';

  @override
  String get helpReadingStep2 =>
      'Taabo bartamaha bogga si aad u muujiso ama u qariso xariijimaha sare iyo hoose.';

  @override
  String get helpReadingStep3 =>
      'Barnaamijku wuxuu ka furmaa meeshii aad ku joojisay markii ugu dambeysay, si aad akhriska u sii wadato.';

  @override
  String get helpReadingStep4 =>
      'Taabo badhanka qorraxda ama dayaxa ee sare si aad u kala beddesho iftiinka iyo mugdiga.';

  @override
  String get helpFindTitle => 'Helitaanka Suurad ama bog';

  @override
  String get helpFindStep1 =>
      'Taabo ☰ ee sare si aad u furto Tusmada. Ka dooro Suurad «Tusmada», Juz\' ama Xisbi «Qaybaha», ama bog la keydiyey «Calaamadaha».';

  @override
  String get helpFindStep2 =>
      'Taabo goobta raadinta ee sare oo qor eray si aad uga raadiso Kitaabka. Taabo natiijo si aad ugu gudubto boggeeda.';

  @override
  String get helpFindStep3 =>
      'Taabo ⋮, kadib «U gudub Bog». Qor lambarka bogga, ama dooro Suurad iyo aayad, kadib taabo «Tag».';

  @override
  String get helpBookmarksTitle => 'Calaamadaha';

  @override
  String get helpBookmarksStep1 =>
      'Taabo badhanka calaamadda ee sare si aad u keydiso bogga aad joogto.';

  @override
  String get helpBookmarksStep2 =>
      'Mar kale taabo si aad calaamadda uga saarto.';

  @override
  String get helpBookmarksStep3 =>
      'Calaamadahaaga oo dhan waxaad ka helaysaa Tusmada, qaybta «Calaamadaha».';

  @override
  String get helpAyahTitle => 'Waxyaabaha aayadda';

  @override
  String get helpAyahStep1 =>
      'Aayad ku hay farta si aad u doorato. Liis doorashooyin ah ayaa furmaya.';

  @override
  String get helpAyahStep2 =>
      '«Tilaawo» waxay akhrisaa aayadda. «Tafsiir» wuu sharxaa. «Tarjuma» waxay muujisaa macnaheeda turjumaadda aad doorato.';

  @override
  String get helpAyahStep3 =>
      '«Subac AI» iyo «Macalin AI» waxay kaa caawiyaan xifdinta, laga bilaabo aayaddan.';

  @override
  String get helpAyahStep4 =>
      '«La wadaag» iyo «Koobiyee» waxay diraan qoraalka aayadda. «Summad» waxay ku dartaa koox aayado ah. «Qoraal» wuxuu qoraal ku qoraa erayga aad haysay.';

  @override
  String get helpAudioTitle => 'Dhageysiga tilaawada';

  @override
  String get helpAudioStep1 =>
      'Taabo badhanka ciyaarista ee hoose si aad u dhageysato tilaawada laga bilaabo bogga aad joogto.';

  @override
  String get helpAudioStep2 =>
      'Isticmaal xariijinta ciyaarista si aad u hakiso ama u sii wadato. Taabo akhristaha si aad u doorato mid kale.';

  @override
  String get helpAudioStep3 =>
      'Boggu wuu la socdaa tilaawada wuxuuna iftiimiyaa aayadda la akhrinayo.';

  @override
  String get helpAudioStep4 =>
      'Si aad u dhageysato internet la\'aan, soo deji akhriste Dejinta → Maamulka Codadka.';

  @override
  String get helpAutoScrollTitle => 'Dhaqdhaqaaq toos ah';

  @override
  String get helpAutoScrollStep1 =>
      'Taabo badhanka dhaqdhaqaaqa tooska ah ee hoose si boggu iskiis u socdo.';

  @override
  String get helpAutoScrollStep2 =>
      'Isticmaal badhanka xawaaraha ee ku xiga si aad u dedejiso ama u gaabiso.';

  @override
  String get helpAutoScrollStep3 =>
      'Mar kale taabo badhanka dhaqdhaqaaqa si aad u joojiso.';

  @override
  String get helpAutoScrollStep4 =>
      'Wuxuu istaagaa dhammaadka wirdigaaga maalinlaha ah. Taabo badhanka «ku xiga» si aad u sii wadato.';

  @override
  String get helpWirdTitle => 'Wirdiga maalinlaha iyo xusuusinta';

  @override
  String get helpWirdStep1 =>
      'Fur Dejinta oo taabo «Khatmada (Dhaqdhaqaaqa)» si aad u doorato wirdigaaga: Thuluth, Jalad, Sedex Juz, Laba Juz, Juz\' ama Xisbi.';

  @override
  String get helpWirdStep2 =>
      'Akhrisku wuxuu istaagaa bogga ugu dambeeya ee wirdigaaga. Taabo badhanka «ku xiga» si aad u bilowdo kan xiga.';

  @override
  String get helpWirdStep3 =>
      'Ogeysiintu waa shidan tahay. Haddii aadan maanta akhrin, xusuusin ayaa kuu imaanaysa ka hor 6:00 galabnimo — goor hore haddii wirdigu dheer yahay (5:30 Juz\' kasta, 4:00 Jalad). Thuluth waxay imaanaysaa 6:00 subaxnimo.';

  @override
  String get helpWirdStep4 =>
      'Dami «Ogeysii» Dejinta haddii aadan rabin xusuusin.';

  @override
  String get helpSubacTitle => 'Subac AI — ku xifdi kala wareeg';

  @override
  String get helpSubacStep1 =>
      'Ku hay farta aayadda aad ka bilaabayso, kadib taabo «Subac AI».';

  @override
  String get helpSubacStep2 =>
      'Akhristuhu hal aayad ayuu akhriyaa. Aayadda xigta waa qarsoon tahay: kor uga akhri xifdigaaga. Eray kasta wuxuu u soo baxayaa cagaar marka aad si sax ah u tiraahdo.';

  @override
  String get helpSubacStep3 =>
      'Marka aad dhammeyso, aamus in yar ama taabo ✓. Haddii erayo ka dhiman yihiin, mar kale dheh; kadib waxaa lagu siinayaa tilmaan. Dhammaadka waxaad arkaysaa inta aayadood ee aad saxday.';

  @override
  String get helpSubacStep4 =>
      'Isticmaal badhamada hakinta iyo ✕ ee xariijinta yar ee sabeynaysa. Jiid haddii ay bogga daboosho.';

  @override
  String get helpSubacStep5 =>
      'Ka dooro xadka, meesha laga bilaabo iyo cidda hore u akhrisa Dejinta → Doorashooyinka Subac AI.';

  @override
  String get helpMacalinTitle => 'Macalin AI — u akhri macallin';

  @override
  String get helpMacalinStep1 =>
      'Ku hay farta aayad, kadib taabo «Macalin AI».';

  @override
  String get helpMacalinStep2 => 'Dhageyso macallinka oo akhrinaya aayadda.';

  @override
  String get helpMacalinStep3 =>
      'Marka uu yiraahdo «Waa markaaga», kor u akhri aayadda, kadib taabo «Dhammee».';

  @override
  String get helpMacalinStep4 =>
      'Erayadaada ayaa bogga lagu midabeeyaa: cagaar waa sax, jaale waa ku dhow, casaan wuxuu u baahan yahay tababar.';

  @override
  String get helpMacalinStep5 =>
      'Markii ugu horreysay, barnaamijku wuxuu codsanayaa makarafoonka wuxuuna soo dejinayaa waxa uu u baahan yahay si uu kuu maqlo.';

  @override
  String get helpTranslationTitle => 'Turjumaadda';

  @override
  String get helpTranslationStep1 =>
      'Ku hay farta aayad, kadib taabo «Tarjuma».';

  @override
  String get helpTranslationStep2 =>
      'Ka dooro luqad ama turjumaan liiska. Turjumaadaha la soo dejiyey internet la\'aan ayay ku shaqeeyaan.';

  @override
  String get helpTranslationStep3 =>
      'Akhri aayadda iyo macnaheeda hoosteeda, kuna sii soco aayadaha xiga.';

  @override
  String get helpSessionsTitle => 'Fadhiyada';

  @override
  String get helpSessionsStep1 =>
      'Taabo «Fadhiyada» ee xariijinta hoose si aad u aragto meelaha akhriskaaga la keydiyey.';

  @override
  String get helpSessionsStep2 =>
      'Taabo + si aad u bilowdo fadhi cusub, tusaale ahaan mid Juz\'-gaaga maalinlaha ah.';

  @override
  String get helpSessionsStep3 =>
      'Taabo fadhi si aad ugu noqoto meeshii uu ku istaagay. Meeshaada waa la keydiyaa inta aad akhrinayso.';

  @override
  String get helpSessionsStep4 =>
      'Fadhiga dhinac u jiid, ama ku hay farta, si aad u tirtirto.';

  @override
  String get helpHadithTitle => 'Xadiis';

  @override
  String get helpHadithStep1 =>
      'Taabo «Xadiis» ee xariijinta hoose oo dooro mid ka mid ah kutubta Xadiiska.';

  @override
  String get helpHadithStep2 =>
      'Isticmaal «Kutubta» si aad u dhex marto cutubyada, iyo «Raadi» si aad xadiis ugu hesho erayadiisa, lambarkiisa, weriyaha ama cutubka.';

  @override
  String get helpHadithStep3 =>
      'Xadiis kasta hoostiisa waad dhageysan kartaa, maqli kartaa macnihiisa, turjumi kartaa, qoraal ku dari kartaa ama summadayn kartaa.';

  @override
  String get helpHadithStep4 =>
      'Xadiisyada ku keydi galal, kana hel mar kale «Faylashayda».';

  @override
  String get helpFiqhTitle => 'Fiqhiga Shaaficiga';

  @override
  String get helpFiqhStep1 => 'Taabo «Fiqh» ee xariijinta hoose.';

  @override
  String get helpFiqhStep2 =>
      'Dooro heer, laga bilaabo bilowga ilaa kan ugu sarreeya, kadib fur kitaab.';

  @override
  String get helpFiqhStep3 =>
      'Kutubta qaar weli waa la soo darayaa, dhawaan ayay imaan doonaan.';

  @override
  String get helpLibraryTitle => 'Maktabada';

  @override
  String get helpLibraryStep1 => 'Taabo «Maktabada» ee xariijinta hoose.';

  @override
  String get helpLibraryStep2 =>
      '«Thaakiratal Yowm» waxay muujisaa xusuusin gaaban oo maalinta ah.';

  @override
  String get helpLibraryStep3 =>
      '«Duruus» iyo «Muxaadaraat» dhawaan ayay imaan doonaan. Taabo «Adawaat» si aad u hesho Tasbiixa, Hisnul Muslim, Taariikhda Hijriyada iyo Qiblada.';

  @override
  String get helpToolsTitle => 'Adawaat';

  @override
  String get helpToolsStep1 =>
      'Tasbiixa: taabo goobada si aad u tiriso, hay si aad uga noqoto. Dooro dikri, dhig tiro hadaf ah, shidna ama dami codka iyo gariirka.';

  @override
  String get helpToolsStep2 =>
      'Hisnul Muslim: fur qayb oo taabo dikri kasta si aad u tiriso. Taabo xiddigga si aad duco ugu keydiso kuwa la jecel yahay.';

  @override
  String get helpToolsStep3 =>
      'Taariikhda Hijriyada: arag bilaha Islaamka iyo munaasabadaha soo socda. Taabo maalin si aad u aragto oo qoraal ugu darto.';

  @override
  String get helpToolsStep4 =>
      'Qiblada: oggolow goobta, kadib wareeji taleefankaaga ilaa uu ku yiraahdo waxaad wajahaysaa Qiblada.';

  @override
  String get helpSettingsTitle => 'Dejinta';

  @override
  String get helpSettingsStep1 => 'Ka fur Dejinta ⋮ ee dhanka sare.';

  @override
  String get helpSettingsStep2 =>
      '«Luqadda» iyo «Habka Mugdiga» waxay beddelaan muuqaalka barnaamijka. Dooro midkood oo si toos ah ayaa laguugu celinayaa boggaaga.';

  @override
  String get helpSettingsStep3 =>
      '«Toos u dhageyso», «Inta la soo dejinayo» iyo «Maamulka Codadka» waxay maamulaan sida tilaawooyinka loo dhageysto loona soo dejiyo.';

  @override
  String get helpSettingsStep4 =>
      '«Khatmada (Dhaqdhaqaaqa)» iyo «Ogeysii» waxay dejiyaan wirdigaaga maalinlaha ah iyo xusuusintiisa.';

  @override
  String get helpSettingsStep5 =>
      '«Muuji macluumaadka bogga», «Muuji digniinaha calaamadaha», «Iftiimi calaamadaha» iyo «Ku dhex mar badhamada codka» waxay beddelaan muuqaalka bogagga iyo sida loo rogo.';

  @override
  String get helpSettingsStep6 =>
      '«Doorashooyinka Subac AI» waxay dejiyaan xadka, meesha laga bilaabo iyo cidda hore u akhrisa.';

  @override
  String get helpWhatItIs => 'Waa maxay';

  @override
  String get helpHowToUse => 'Sida loo isticmaalo';

  @override
  String get helpGroupReading => 'Akhrinta Quraanka';

  @override
  String get helpGroupListening => 'Dhegeysiga iyo xifdinta';

  @override
  String get helpGroupKeepingUp => 'Joogtaynta akhrinta';

  @override
  String get helpGroupMore => 'Wax kale oo app-ka ku jira';

  @override
  String get helpSearchHint => 'Ka raadi caawinta';

  @override
  String helpNoMatch(String query) {
    return 'Caawinta kuma jiro wax u dhigma “$query”';
  }

  @override
  String get helpNoMatchHint => 'Isku day eray ka gaaban ama ka duwan.';

  @override
  String get helpReadingAbout =>
      'Kitaabku waa shaashadda ugu muhiimsan ee barnaamijka: Quraanka oo bog bog loo muujiyey sida nuqulka daabacan, midig ilaa bidix.';

  @override
  String get helpFindAbout =>
      'Siyaabo aad si degdeg ah ugu gaarto meel kasta oo Quraanka ah — Suurad, Juz\' ama Xisbi, lambarka bogga, ama raadinta erayo.';

  @override
  String get helpBookmarksAbout =>
      'Calaamaddu waxay keydisaa bog si aad dib ugu soo noqoto hal taabasho.';

  @override
  String get helpAyahAbout =>
      'Aayad kasta waxay leedahay liis u gaar ah: dhageyso, akhri tafsiirkeeda ama macnaheeda, xifdi, la wadaag, ama qoraal ku keydi.';

  @override
  String get helpAudioAbout =>
      'Dhageyso Quraanka oo uu akhrinayo akhriste aad dooratay, inta boggu la socdo aayadda la akhrinayo.';

  @override
  String get helpAutoScrollAbout =>
      'Dhaqdhaqaaqa tooska ahi wuxuu Kitaabka si tartiib ah iskiis u kor qaadaa, si aad u akhrido adigoon taleefanka taaban.';

  @override
  String get helpWirdAbout =>
      'Wirdigaagu waa qaybta Quraanka aad maalin kasta akhrido, sida hal Juz\'. Barnaamijku wuu kuu joojinayaa dhammaadkiisa wuuna ku xusuusinayaa haddii aadan weli akhrin.';

  @override
  String get helpSubacAbout =>
      'Subac AI wuxuu kaa caawiyaa xifdinta adigoo la kala wareegaya akhriste: akhristuhu hal aayad ayuu akhriyaa, kadibna adigu kan xiga ayaad xifdigaaga ka akhrisaa inta taleefanku ku dhageysanayo.';

  @override
  String get helpMacalinAbout =>
      'Macalin AI waa sida aad macallin ugu akhrinayso: waxaad maqlaysaa aayad, dib u sheeg, barnaamijkuna wuu ku dhageysanayaa wuxuuna muujinayaa erayada aad saxday.';

  @override
  String get helpTranslationAbout =>
      'Akhri macnaha aayadda luqaddaada, turjumaado ay sameeyeen turjumaanno la isku halleyn karo.';

  @override
  String get helpSessionsAbout =>
      'Fadhigu waa meel la keydiyey oo akhriskaaga ah. Mid gaar ah u yeelo ujeeddo kasta — Juz\' maalinle ah, Khatmad, ama xifdi.';

  @override
  String get helpHadithAbout =>
      'Kutubta Xadiiska, cutubyadooda, raadinta, iyo qalab lagu dhageysto, lagu turjumo laguna keydiyo xadiisyada.';

  @override
  String get helpFiqhAbout =>
      'Waddo waxbarasho oo fiqhiga Shaaficiga ah, loo kala soocay heerar laga bilaabo bilowga ilaa culimada, heer kastana leeyahay kutub u gaar ah.';

  @override
  String get helpLibraryAbout =>
      'Maktabadu waxay hal meel isugu keentaa duruusta, muxaadaraadka, qalabka maalinlaha ah iyo xusuusinta maalinta.';

  @override
  String get helpToolsAbout =>
      'Qalab maalinle ah oo cibaadada ah: tiriye dikri, Hisnul Muslim, taariikhda Islaamka iyo jihada Qiblada.';

  @override
  String get helpSettingsAbout =>
      'Dejintu waxay kuu oggolaanaysaa inaad beddesho luqadda, muuqaalka barnaamijka, codka, wirdigaaga maalinlaha ah iyo sida bogaggu u dhaqmaan.';

  @override
  String get subacSayAgain => 'Mar kale dheh';

  @override
  String subacStatsSummary(int good, int fixed, int hinted) {
    return '$good sax, $fixed lagu saxay isku day labaad, $hinted u baahday tilmaan';
  }

  @override
  String get tasmeeName => 'Dareeris';

  @override
  String get ayahActionTasmeeTooltip => 'Aayaddan xifdi ka akhri oo la hubiyo';

  @override
  String get tasmeeStart => 'Bilow akhriska';

  @override
  String tasmeeReciteFromMemory(int ayah) {
    return 'Xifdi ka akhri aayadda $ayah';
  }

  @override
  String get tasmeeFixedResult => 'Sax — isku day kale kadib';

  @override
  String get tasmeeHintedResult =>
      'Tilmaan ayay u baahatay — ku celi si ay kuu dhegto';

  @override
  String get tasmeeRepeatAyah => 'Ku celi';

  @override
  String get tasmeeFinish => 'Dhammee';

  @override
  String tasmeeProgress(int current, int total) {
    return 'Aayadda $current ee $total';
  }

  @override
  String get tasbihPeriodNone => 'Dib uma bilaabanayo';

  @override
  String get tasbihPeriodDaily => 'Maalinle';

  @override
  String get tasbihPeriodWeekly => 'Toddobaadle';

  @override
  String get tasbihPeriodMonthly => 'Bille';

  @override
  String get tasbihResetSchedule => 'Jadwalka dib-u-bilaabidda';

  @override
  String get tasbihResetsTonight => 'Caawa ayuu dib u bilaabmayaa';

  @override
  String tasbihResetsInDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count maalmood kadib ayuu dib u bilaabmayaa',
      one: 'Berri habeen ayuu dib u bilaabmayaa',
    );
    return '$_temp0';
  }

  @override
  String get tasbihMyAdhkar => 'Adkaartaada';

  @override
  String get tasbihEditDhikr => 'Wax ka beddel dhikriga';

  @override
  String get tasbihDeleteDhikr => 'Tirtir dhikriga';

  @override
  String tasbihDeleteDhikrBody(String dhikr) {
    return '$dhikr waa la tirtiri doonaa. Maalmihii hore waxay ku jiri doonaan warbixinnadaada.';
  }

  @override
  String get tasbihPeriodNoneHint => 'Kaliya marka aad dib u bilowdo';

  @override
  String get tasbihPeriodDailyHint =>
      'Habeen kasta saqda dhexe ayuu dib u bilaabmaa';

  @override
  String get tasbihPeriodWeeklyHint =>
      'Habeen kasta oo Jimce ah ayuu dib u bilaabmaa';

  @override
  String get tasbihPeriodMonthlyHint =>
      'Dhammaadka bil kasta ayuu dib u bilaabmaa';

  @override
  String tasbihDoneTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count jeer la dhammeeyey',
      one: 'Hal mar la dhammeeyey',
    );
    return '$_temp0';
  }

  @override
  String get tasbihPickerHint =>
      'Taabo si aad u doorato · hay si aad wax uga beddesho';

  @override
  String get libraryReports => 'Warbixin';

  @override
  String get toolsReport => 'Warbixin';

  @override
  String get activityTitle => 'Warbixinta dhaqdhaqaaqa';

  @override
  String get activityTabOverview => 'Guud';

  @override
  String get activityTabQuran => 'Quraan';

  @override
  String get activityTabKhatma => 'Khatmada';

  @override
  String get activityTabRoutines => 'Subax & fiid';

  @override
  String get activityTabHadith => 'Xadiis';

  @override
  String get activityTabAdkar => 'Hisnul Muslim';

  @override
  String get activityTabTasbih => 'Tasbiixa';

  @override
  String get activityPeriodDay => 'Maalin';

  @override
  String get activityPeriodWeek => 'Toddobaad';

  @override
  String get activityPeriodMonth => 'Bil';

  @override
  String get activityToday => 'Maanta';

  @override
  String get activityThisWeek => 'Toddobaadkan';

  @override
  String get activityThisMonth => 'Bishan';

  @override
  String get activityPrevious => 'Kii hore';

  @override
  String get activityNext => 'Kan xiga';

  @override
  String get activityCurrentStreak => 'Isdabajoogga hadda';

  @override
  String get activityBestStreak => 'Isdabajoogga ugu dheer';

  @override
  String get activityConsistency => 'Joogtaynta';

  @override
  String get activityActiveDays => 'Maalmaha firfircoon';

  @override
  String get activityAllTime => 'Wadarta guud';

  @override
  String get activityPages => 'Bogag';

  @override
  String get activityAyahs => 'Aayado';

  @override
  String get activitySurahs => 'Suurado';

  @override
  String get activityJuz => 'Juz';

  @override
  String get activityDailyAverage => 'Celceliska maalintii';

  @override
  String get activityTopSurahs => 'Suuradaha ugu badan ee la akhriyey';

  @override
  String get activityHadithRead => 'Xadiisyada la akhriyey';

  @override
  String get activityBooks => 'Kutubta';

  @override
  String get activityByBook => 'Kitaab kasta';

  @override
  String get activityRepetitions => 'Ku celin';

  @override
  String get activityDuasCompleted => 'Ducooyinka la dhammeeyey';

  @override
  String get activityDuasPractised => 'Ducooyinka la akhriyey';

  @override
  String get activityTodayProgress => 'Horumarka maanta';

  @override
  String get activityMostRecited => 'Kuwa ugu badan ee la akhriyey';

  @override
  String get activityMorning => 'Subaxa';

  @override
  String get activityEvening => 'Fiidka';

  @override
  String get activityBothDone => 'Labadaba waa la dhammeeyey';

  @override
  String get activityCompletionRate => 'Heerka dhammaystirka';

  @override
  String get activityDone => 'Waa la dhammeeyey';

  @override
  String get activityNotYet => 'Weli';

  @override
  String get activityTargetsReached => 'Hadafyada la gaadhay';

  @override
  String get activityDhikrCounted => 'Dhikriga la tiriyey';

  @override
  String get activityByDhikr => 'Dhikri kasta';

  @override
  String get activityCurrentTarget => 'Hadafka hadda';

  @override
  String get activityKhatmaCurrent => 'Khatmada hadda';

  @override
  String get activityKhatmaStarted => 'La bilaabay';

  @override
  String get activityKhatmaPace => 'Xawaaraha';

  @override
  String get activityKhatmaForecast => 'Dhammaadka la filayo';

  @override
  String get activityKhatmaCompleted => 'Khatmooyinka la dhammeeyey';

  @override
  String get activityKhatmaSurahsDone => 'Suuradaha la dhammeeyey';

  @override
  String get activityKhatmaByJuz => 'Juz kasta';

  @override
  String get activityKhatmaNotStarted =>
      'Khatmadaadu waxay ka bilaabmaysaa bogga xiga ee aad akhrido.';

  @override
  String get activityKhatmaRestart => 'Bilow Khatmo cusub';

  @override
  String get activityKhatmaRestartConfirm =>
      'Bogagga Khatmadan lagu akhriyey waa la tirtirayaa. Khatmooyinka la dhammeeyey waa la hayaa.';

  @override
  String get activityKhatmaNone => 'Weli Khatmo lama dhammayn.';

  @override
  String get activityLastRead => 'Boggii ugu dambeeyey';

  @override
  String get activityEmptyTitle => 'Weli waxba lama diiwaangelin';

  @override
  String get activityEmptyPeriod => 'Muddadan wax dhaqdhaqaaq ah kuma jiro.';

  @override
  String get activityEmptyHint =>
      'Akhri Quraanka ama xadiis, akhri adkaartaada ama tiri tasbiix, halkan ayuu ka muuqanayaa.';

  @override
  String get activityAcrossApp => 'Guud ahaan app-ka';

  @override
  String get activityCalendar => 'Jadwalka';

  @override
  String get activityAchievements => 'Guulaha';

  @override
  String get activityAchFirstPage => 'Boggii ugu horreeyey';

  @override
  String get activityAchPages100 => '100 bog';

  @override
  String get activityAchFirstKhatma => 'Khatmadii ugu horreysay';

  @override
  String get activityAchStreak7 => '7 maalmood oo isdaba joog ah';

  @override
  String get activityAchStreak30 => '30 maalmood oo isdaba joog ah';

  @override
  String get activityAchRoutines7 => 'Toddobaad adkaarta subaxa iyo fiidka';

  @override
  String get activityAchHadith100 => '100 xadiis';

  @override
  String get activityAchTasbih1000 => '1,000 tasbiix';

  @override
  String get activityLess => 'Yar';

  @override
  String get activityMore => 'Badan';

  @override
  String get activityCountingNote =>
      'Bog waxaa loo tiriyaa la akhriyey marka uu shaashadda ku jiro 40 ilbiriqsi, xadiis marka uu 20 ku jiro. Maalmihii ka horreeyey warbixintan kuma jiraan.';

  @override
  String activityDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count maalmood',
      one: '1 maalin',
    );
    return '$_temp0';
  }

  @override
  String activityPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count bogag',
      one: '1 bog',
    );
    return '$_temp0';
  }

  @override
  String activityOfTotal(String value, String total) {
    return '$value ka mid ah $total';
  }

  @override
  String activityPerDay(String value) {
    return '$value maalintii';
  }

  @override
  String activityPageNumber(String page) {
    return 'Bogga $page';
  }

  @override
  String get prayerTimesTitle => 'Waqtiyada Salaadda';

  @override
  String get prayerFajr => 'Subax';

  @override
  String get prayerSunrise => 'Qorrax-ka-soo-bax';

  @override
  String get prayerDhuhr => 'Duhur';

  @override
  String get prayerAsr => 'Casar';

  @override
  String get prayerMaghrib => 'Maqrib';

  @override
  String get prayerIsha => 'Cishaa';

  @override
  String get prayerTimesNext => 'Salaadda xigta';

  @override
  String prayerTimesIn(String duration) {
    return '$duration kadib';
  }

  @override
  String prayerTimesHoursMinutes(String hours, String minutes) {
    return '$hours saac $minutes daq';
  }

  @override
  String prayerTimesMinutes(String minutes) {
    return '$minutes daqiiqo';
  }

  @override
  String get prayerTimesToday => 'Maanta';

  @override
  String get prayerTimesMethod => 'Habka xisaabinta';

  @override
  String get prayerAsrStandard => 'Caadi (Shaafici, Maaliki, Xanbali)';

  @override
  String get prayerAsrHanafi => 'Xanafi';

  @override
  String get prayerMethodMwl => 'Ururka Caalamka Islaamka';

  @override
  String get prayerMethodEgyptian => 'Hay\'adda Guud ee Sahanka Masar';

  @override
  String get prayerMethodUmmAlQura => 'Umm al-Qura, Makkah';

  @override
  String get prayerMethodKarachi => 'Jaamacadda Cilmiga Islaamka, Karachi';

  @override
  String get prayerMethodIsna => 'Ururka Islaamka ee Waqooyiga Ameerika';

  @override
  String get prayerMethodGulf => 'Gobolka Khaliijka';

  @override
  String get prayerMethodKuwait => 'Kuwayt';

  @override
  String get prayerMethodQatar => 'Qadar';

  @override
  String get prayerMethodSingapore => 'Singapore';

  @override
  String get prayerMethodTurkey => 'Turkiga (Diyanet)';

  @override
  String get prayerTimesServiceOffBody =>
      'Ka shid goobta dejinta qalabkaaga si waqtiyada salaadda loogu xisaabiyo meesha aad joogto.';

  @override
  String get prayerTimesPermissionBody =>
      'Waqtiyada salaadda waxay u baahan yihiin goobtaada hal mar si loo xisaabiyo waqtiyada maanta. Waxba meelna looma diro — xisaabtu waxay ka dhacdaa qalabkan oo keliya.';

  @override
  String get prayerTimesPermissionDeniedBody =>
      'Gelitaanka goobta waa laga xiray app-kan. Ka fur Dejinta si aad u aragto waqtiyada salaadda meesha aad joogto.';

  @override
  String get prayerTimesNote =>
      'Waqtiyada waxaa lagu xisaabiyaa qalabkan. Jadwalka masjidkaagu wuxuu ku kala duwanaan karaa dhowr daqiiqo.';

  @override
  String get prayerSetupTitle => 'Sidee loo xisaabiyaa waqtiyada salaadda?';

  @override
  String get prayerSetupBody =>
      'Dooro habka uu raaco masjidka xaafaddaadu. Waad beddeli kartaa wakhti kasta.';

  @override
  String get prayerSetupSuggested => 'Lagu taliyay goobtaada';

  @override
  String get prayerSetupConfirm => 'Tus waqtiyada salaadda';

  @override
  String get prayerAsrHanafiHint =>
      'Casar dambe, marka hooska shay uu labanlaabmo';

  @override
  String get prayerRegionMwl => 'Yurub, Bariga Fog, qaybo ka mid ah Ameerika';

  @override
  String get prayerRegionEgyptian => 'Afrika, Suuriya, Ciraaq, Lubnaan';

  @override
  String get prayerRegionUmmAlQura => 'Sacuudiga, Yaman';

  @override
  String get prayerRegionKarachi =>
      'Bakistaan, Hindiya, Bangaladheesh, Afgaanistaan';

  @override
  String get prayerRegionIsna => 'Maraykanka, Kanada';

  @override
  String get prayerRegionGulf => 'Imaaraadka, Cumaan, Baxrayn';

  @override
  String get prayerRegionKuwait => 'Kuwayt';

  @override
  String get prayerRegionQatar => 'Qadar';

  @override
  String get prayerRegionSingapore => 'Singapore, Malaysia, Indoneesiya';

  @override
  String get prayerRegionTurkey => 'Turkiga, Balkanka';

  @override
  String get prayerSettingsTitle => 'Dejinta salaadda';

  @override
  String get prayerSettingsMadhab => 'Madhabka (dugsiga fiqhiga)';

  @override
  String get prayerSettingsPreferences => 'Doorbidyada';

  @override
  String get prayerNotifyTitle => 'Ogeysiisyada salaadda';

  @override
  String get prayerNotifyBody =>
      'La soo socodsii marka waqti salaad kasta galo';

  @override
  String get prayerAutoLocationTitle => 'Si toos ah u ogow goobta';

  @override
  String get prayerAutoLocationBody =>
      'Isticmaal GPS si waqtiyadu u saxnaadaan';

  @override
  String get prayerSettingsSave => 'Kaydi dejinta';

  @override
  String prayerNotificationBody(String prayer) {
    return 'Waa waqtigii salaadda $prayer.';
  }

  @override
  String get prayerTimesWeek => 'Toddobaadkan';

  @override
  String get prayerTimesMonth => 'Bishan';

  @override
  String get prayerScheduleFilter => 'Muuji jadwalka';

  @override
  String get prayerScheduleDay => 'Maalin';

  @override
  String prayerIqamahAt(String time) {
    return 'Iqaamo $time';
  }

  @override
  String prayerIqamahIn(String duration) {
    return 'Iqaamo $duration kadib';
  }

  @override
  String get prayerVoiceTitle => 'Codka addimada';

  @override
  String get prayerVoiceMakkah => 'Makkah · Masjidul Xaraam';

  @override
  String get prayerVoiceMadinah => 'Madiina · Masjidka Nabiga';

  @override
  String get prayerVoicePreview => 'Dhagayso';

  @override
  String get prayerVoiceStop => 'Jooji';

  @override
  String get prayerVoiceMissing => 'Codkan weli kuma jiro app-ka.';

  @override
  String get prayerAlertsTitle => 'Sida laguu ogeysiinayo';

  @override
  String get prayerAlertsHint => 'Isku mid shanta salaadood.';

  @override
  String get prayerAlertAdhan => 'Codka addimada';

  @override
  String get prayerAlertVibrate => 'Gariir kaliya';

  @override
  String prayerChannelAdhan(String voice) {
    return 'Addimo · $voice';
  }

  @override
  String get prayerChannelVibrate => 'Waqtiyada salaadda · gariir';

  @override
  String get prayerVoiceHargeisa => 'Hargeysa · Masjidka Cali Mataan';

  @override
  String get prayerVoiceSyria => 'Sabaax Fakhri · Suuriya';

  @override
  String get prayerVoiceAaqib => 'Caaqib Casiis';

  @override
  String get prayerVoiceArkani => 'Ibraahim Al-Arkaani';

  @override
  String get prayerVoiceQatami => 'Naasir Al-Qadaami';

  @override
  String get prayerVoiceKhatba => 'Suhayb Khadba';

  @override
  String get prayerVoiceChebae => 'Maalik Shabaa';

  @override
  String get prayerStyleHijazi => 'Makki';

  @override
  String get prayerStyleMadani => 'Madani';

  @override
  String get prayerStyleGulf => 'Khaliiji';

  @override
  String get prayerStyleLevantine => 'Shaami';

  @override
  String get prayerStyleOther => 'Kale';

  @override
  String get prayerFajrVoiceTitle => 'Addinta Subax';

  @override
  String get prayerFajrVoiceHint =>
      'Subaxda waxaa had iyo jeer la dhawaajiyaa addinteeda gaarka ah, oo leh “salaaddu way ka khayr badan tahay hurdada”.';

  @override
  String get prayerFajrSame => 'Codka salaadaha kale oo kale';

  @override
  String get prayerSectionCalculation => 'Xisaabinta';

  @override
  String get prayerSectionAadhan => 'Addinta';

  @override
  String get prayerSectionLocation => 'Goobta';

  @override
  String get prayerVoiceUse => 'Dooro codkan';

  @override
  String get prayerVoiceTapToHear => 'Taabo cod si aad u maqasho';

  @override
  String get prayerAsrStandardShort => 'Caadi';

  @override
  String get prayerMaqamTitle => 'Maqaam';

  @override
  String get prayerColumnAdhan => 'Addimo';

  @override
  String get prayerColumnIqamah => 'Iqaamo';

  @override
  String get prayerAlertOff => 'Dansan';

  @override
  String get prayerModeSilent => 'Aamus';

  @override
  String get prayerModeVibrate => 'Gariir kaliya';

  @override
  String get prayerModeSound => 'Cod kaliya';

  @override
  String get prayerModeSoundVibrate => 'Cod + gariir';

  @override
  String get prayerStopAdhan => 'Jooji addimada';

  @override
  String get prayerStopAdhanHint =>
      'Si aad u joojiso addimada: taabo ogeysiiska, riix “Jooji addimada”, ama riix badhanka codka. Waxay ku baxdaa codka alaarmiga, xitaa haddii taleefanku gariir ama aamusnaan ku jiro.';

  @override
  String get prayerExactTitle => 'Addimada waqtigeeda saxda ah';

  @override
  String get prayerExactBody =>
      'Android wuxuu addimada dib u dhigi karaa ilaa hal saac. Si aad u maqasho waqtigeeda, bogga xiga uga daar app-kan “Alarms & reminders”.';

  @override
  String get prayerBlockedTitle => 'Addimada waa ka xiran tahay taleefankan';

  @override
  String get prayerBlockedBody =>
      'Taleefanku wuu xiray ogeysiisyada app-kan, sidaas darteed addimadu ma dhici karto.';

  @override
  String get prayerOffTitle => 'Addimadu waa dansan tahay';

  @override
  String get prayerOffBody => 'Salaadna lagugu ogeysiin maayo.';

  @override
  String get prayerAlertsTurnOn => 'Daar';

  @override
  String get prayerMethodAll => 'Dhammaan hababka';

  @override
  String get prayerSegAdhan => 'Addimo';

  @override
  String get prayerSegSound => 'Cod';

  @override
  String get prayerSegVibrate => 'Gariir';

  @override
  String get prayerSegSilent => 'Aamus';

  @override
  String get settingsSectionAdvanced => 'Horumarsan';

  @override
  String get advancedOptionsTitle => 'Doorashooyin Horumarsan';

  @override
  String get advancedOptionsSubtitle => 'Kaydi oo soo celi xogtaada';

  @override
  String get backupSectionTitle => 'Kayd';

  @override
  String get backupExportTitle => 'Dhoofi';

  @override
  String get backupExportSubtitle =>
      'Ku kaydi calaamadaha, qoraallada, summadaha, fadhiyada, Tasbiixa iyo wax kale fayl kayd ah';

  @override
  String get backupExportCsvTitle => 'Dhoofi CSV';

  @override
  String get backupExportCsvSubtitle =>
      'Calaamadaha u kaydi sida xaashi xog ah (dhoofin keliya)';

  @override
  String get backupImportTitle => 'Soo deji';

  @override
  String get backupImportSubtitle => 'Ka soo celi xogtaada fayl kayd ah';

  @override
  String backupExported(String path) {
    return 'Xogta waxaa loo dhoofiyay $path';
  }

  @override
  String get backupExportError =>
      'Khalad ayaa dhacay markii xogta la dhoofinayay';

  @override
  String backupImportConfirm(int bookmarks, int tags) {
    return 'Haddii aad soo dejiso faylkan, wuxuu dhammaan calaamadahaaga ku beddeli doonaa $bookmarks calaamad iyo $tags summad. Ma soo dejinaysaa?';
  }

  @override
  String get backupImportAction => 'Soo deji';

  @override
  String get backupImportInvalid =>
      'Fayl kayd ah oo aan sax ahayn (ama faylka kaydka lama akhrin karo).';

  @override
  String get backupImportPermission =>
      'Faylka kaydka lama akhrin karo khalad oggolaansho dartiis.';

  @override
  String get backupImportDone => 'Soo dejintii way dhammaatay';

  @override
  String get backupImportConfirmExtras =>
      'Waxa kale oo uu beddeli doonaa qoraalladaada, summadaha aayadaha iyo xadiisyada, calaamadaha xadiiska, fadhiyada akhriska, Tasbiixa, qoraallada kalandarka, Hisnul Muslim iyo taariikhda hawsha, kuwa faylkan ku jira.';

  @override
  String get backupImportRestart =>
      'Soo dejintii way dhammaatay. App-ku hadda wuu xirmayaa. Mar kale fur si aad u aragto dhammaan xogtaada la soo celiyay.';
}
