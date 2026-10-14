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
  String get settingsReminderTime => 'Waqtiga xusuusinta';

  @override
  String get settingsReminderTimeSubtitle =>
      'Goorta lagu xusuusinayo, haddii aadan akhrin';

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
  String get settingsSubacReview => 'Dib u eeg dooradaada kadib';

  @override
  String get settingsSubacReviewSubtitle =>
      'Muuji aayadda aad akhriday 5 ilbiriqsi';

  @override
  String get settingsSubacAi => 'Dhegeysi AI';

  @override
  String get settingsSubacAiSubtitle =>
      'Wuu dhegeystaa jilkaaga oo muujiyaa eray kasta oo aad si sax ah u tiraahdo';

  @override
  String get settingsSubacRules => 'Sida Subac AI u shaqeeyo';

  @override
  String get settingsSubacRulesSubtitle => 'Xeerarka, in yar oo xariijin ah';

  @override
  String get subacRulesTitle => 'Sida Subac AI u shaqeeyo';

  @override
  String get subacRulesGotIt => 'Waan fahmay';

  @override
  String get subacRuleListen => 'Dhegeyso akhristaha oo aayad dhigaya.';

  @override
  String get subacRuleRecite =>
      'Kadib aayadda xigta ka dheh xifdi. Taleefanku wuu dhegeystaa.';

  @override
  String get subacRuleRight =>
      'Eray kasta oo aad si sax ah u tiraahdo wuxuu ka muuqdaa cagaar.';

  @override
  String get subacRuleWrong =>
      'Erayga khaldan, ka tagay ama ku dhow wuu qarsoon yahay, isagoo leh dabool casaan ama jaalle ah.';

  @override
  String get subacRuleAgain =>
      'Kadib mar kale dheh aayadda si aad u saxdo erayada la daboolay.';

  @override
  String get subacRuleHint =>
      'Weli waa khaldan yahay labo isku day kadib? Erayga waa la tusayaa tilmaan ahaan, mar kalena waad isku daydaa.';

  @override
  String get subacSayAgain => 'Mar kale dheh';

  @override
  String subacStatsSummary(int good, int fixed, int hinted) {
    return '$good sax, $fixed lagu saxay isku day labaad, $hinted u baahday tilmaan';
  }

  @override
  String get subacGettingReady => 'Diyaarin';

  @override
  String get subacWhoReciter => 'Qaariga';

  @override
  String get subacWhoYou => 'Adiga';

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
  String get mushafPageTypeStandard => 'Caadi';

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
  String get subacReviewFiveSeconds => 'Dib u eeg 5 ilbiriqsi';

  @override
  String get subacReviewSkip => 'Ka bood dib-u-eegista';

  @override
  String get subacReviewFiveSecondsShort => 'Dib u eeg 5s';

  @override
  String get subacReviewSkipShort => 'Ka bood';

  @override
  String indexSurahSubtitle(int count, String type) {
    return '$count aayadood - $type';
  }

  @override
  String get adkarTitle => 'Adkaarta';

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
  String get adkarSearchHint => 'Raadi Adkaarta';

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
  String get audioDeleteSurah => 'Tirtir suuradda';

  @override
  String get audioDownloadSurah => 'Soo deji suuradda';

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
  String get subacStatusReview => 'Subac AI — dib u eeg';

  @override
  String get subacStatusComplete => 'Subac AI waa dhammaaday';

  @override
  String get subacName => 'Subac AI';

  @override
  String get audioAllReciters => 'Dhammaan qaarriyada';

  @override
  String get audioNotDownloaded => 'Aan la soo dejin';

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
  String get hadithNavBooks => 'Kutubta';

  @override
  String get hadithNavSearch => 'Raadi';

  @override
  String get hadithNavHomeSemantic => 'Sagaalka Kitaab';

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
  String get tasbihVibrateOnTap => 'Gariir marka la taabto';

  @override
  String get tasbihSoundOnTap => 'Cod marka la taabto';

  @override
  String get tasbihTargetForDhikr => 'Hadafka dhikrigan';

  @override
  String get tasbihPhrase => 'Weedha';

  @override
  String get tasbihArabicOptional => 'Carabi (ikhtiyaari)';

  @override
  String get tasbihTargetCount => 'Tirada hadafka';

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
  String get readerAiSearchComingSoon => 'Raadinta AI dhawaan ayay imanaysaa';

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
  String get topBarCloseSearch => 'Xir raadinta';

  @override
  String get topBarIndexAndMenu => 'Tusmada iyo liiska';

  @override
  String get topBarSearchMushaf => 'Ka raadi Kitaabka';

  @override
  String get topBarClearSearch => 'Tirtir raadinta';

  @override
  String get topBarLightMode => 'U beddel habka iftiinka';

  @override
  String get topBarDarkMode => 'U beddel habka mugdiga';

  @override
  String get topBarMoreOptions => 'Doorashooyin kale';

  @override
  String get topBarAiSearch => 'Raadinta AI';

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
  String get subacStepReview => 'Dib u eegis';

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
  String get subacAfterYourTurn => 'Dooradaada kadib';

  @override
  String get subacListen => 'Dhageyso';

  @override
  String get subacYourTurn => 'Waa kaa';

  @override
  String get subacCheck => 'Hubi';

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
  String tafsirDownloadingPart(int part, int total, int percent) {
    return 'Waxaa la soo dejinayaa qaybta $part ee $total… $percent%';
  }

  @override
  String tafsirPartTitle(int number) {
    return 'Xisbiga $number-aad';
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
}
