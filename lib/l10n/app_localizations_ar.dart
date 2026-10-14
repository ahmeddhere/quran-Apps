// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'القرآن';

  @override
  String get commonCancel => 'إلغاء';

  @override
  String get commonCancelUpper => 'إلغاء';

  @override
  String get commonSave => 'حفظ';

  @override
  String get commonDelete => 'حذف';

  @override
  String get commonRemove => 'إزالة';

  @override
  String get commonClose => 'إغلاق';

  @override
  String get commonSearch => 'بحث';

  @override
  String get commonClear => 'مسح';

  @override
  String get commonTryAgain => 'أعد المحاولة';

  @override
  String get commonRetry => 'إعادة المحاولة';

  @override
  String get commonOk => 'حسنًا';

  @override
  String get commonAdd => 'إضافة';

  @override
  String get commonCreate => 'إنشاء';

  @override
  String get commonRename => 'إعادة تسمية';

  @override
  String get commonRestart => 'إعادة البدء';

  @override
  String get commonReset => 'إعادة تعيين';

  @override
  String get commonUndo => 'تراجع';

  @override
  String get commonClearAll => 'مسح الكل';

  @override
  String get commonNext => 'التالي';

  @override
  String get commonGo => 'انتقال';

  @override
  String get commonMore => 'المزيد';

  @override
  String get commonToday => 'اليوم';

  @override
  String get commonSettings => 'الإعدادات';

  @override
  String get commonPlay => 'تشغيل';

  @override
  String get commonPause => 'إيقاف مؤقت';

  @override
  String get commonResume => 'استئناف';

  @override
  String get commonStop => 'إيقاف';

  @override
  String get commonPreparing => 'جارٍ التحضير…';

  @override
  String get commonNote => 'ملاحظة';

  @override
  String get commonTag => 'وسم';

  @override
  String get commonTags => 'الوسوم';

  @override
  String get commonNewTag => 'وسم جديد';

  @override
  String get commonShare => 'مشاركة';

  @override
  String get commonCopy => 'نسخ';

  @override
  String get commonDownloaded => 'تم تنزيلها';

  @override
  String get commonComingSoon => 'نعمل على هذه الميزة. عُد قريبًا.';

  @override
  String get commonPage => 'الصفحة';

  @override
  String commonPageNumber(int page) {
    return 'صفحة $page';
  }

  @override
  String get commonSurah => 'السورة';

  @override
  String commonSurahTitle(String name) {
    return 'سورة $name';
  }

  @override
  String commonJuzNumber(int number) {
    return 'الجزء $number';
  }

  @override
  String commonJuzPlain(int number) {
    return 'الجزء $number';
  }

  @override
  String commonAyahNumber(int number) {
    return 'الآية $number';
  }

  @override
  String get commonMakki => 'مكية';

  @override
  String get commonMadani => 'مدنية';

  @override
  String get commonHadith => 'الحديث';

  @override
  String get commonSessions => 'الجلسات';

  @override
  String get commonNewSession => 'جلسة جديدة';

  @override
  String get commonNoReadingSessions => 'لا توجد جلسات قراءة بعد';

  @override
  String get commonNoReadingSessionsHint =>
      'أنشئ جلسة لتحفظ موضع قراءة مستقلًا للورد اليومي أو مراجعة الحفظ أو الدراسة.';

  @override
  String commonCouldNotSaveTag(String name) {
    return 'تعذّر حفظ \"$name\". حاول مرة أخرى.';
  }

  @override
  String get commonNoTagsYet => 'لا توجد وسوم بعد — أنشئ واحدًا في الأسفل.';

  @override
  String get commonTranslation => 'الترجمة';

  @override
  String get commonShowTranslation => 'إظهار الترجمة';

  @override
  String get commonHideTranslation => 'إخفاء الترجمة';

  @override
  String get commonSearchLanguageOrTranslator => 'ابحث عن لغة أو مترجم';

  @override
  String commonNoTranslationsMatch(String query) {
    return 'لا توجد ترجمات تطابق \"$query\".';
  }

  @override
  String get commonCantLoadTranslations =>
      'تعذّر تحميل قائمة الترجمات.\nتحقّق من اتصالك وحاول مرة أخرى.';

  @override
  String commonRightToLeft(String language) {
    return '$language  ·  من اليمين إلى اليسار';
  }

  @override
  String get commonJustNow => 'الآن';

  @override
  String get commonJustNowCapital => 'الآن';

  @override
  String commonMinutesAgo(int minutes) {
    return 'قبل $minutes د';
  }

  @override
  String commonHoursAgo(int hours) {
    return 'قبل $hours س';
  }

  @override
  String commonDaysAgo(int days) {
    return 'قبل $days ي';
  }

  @override
  String commonWeeksAgo(int weeks) {
    return 'قبل $weeks أ';
  }

  @override
  String commonMonthsAgo(int months) {
    return 'قبل $months ش';
  }

  @override
  String commonYearsAgo(int years) {
    return 'قبل $years سنة';
  }

  @override
  String get audioDownloadFailed =>
      'تعذّر تنزيل الصوت — تحقّق من اتصالك وحاول مرة أخرى.';

  @override
  String get audioPlaybackFailed => 'حدث خطأ أثناء تشغيل هذا الصوت.';

  @override
  String audioInsufficientStorage(String needed, String available) {
    return 'لا توجد مساحة كافية لتنزيل هذا الصوت: يلزم $needed، والمتاح $available فقط.';
  }

  @override
  String get khatmaReminderTitle => 'لم تقرأ وردك من الختمة اليوم';

  @override
  String get khatmaReminderBody => 'افتح مصحفك قبل أن ينقضي اليوم.';

  @override
  String get khatmaReminderChannelName => 'تذكير الختمة';

  @override
  String get khatmaReminderChannelDescription =>
      'يذكّرك إن لم تقرأ وردك من الختمة اليوم';

  @override
  String get settingsSectionDisplay => 'العرض';

  @override
  String get settingsLanguage => 'اللغة';

  @override
  String get settingsLanguageSubtitle => 'لغة القوائم والأزرار في التطبيق';

  @override
  String get settingsDarkMode => 'الوضع الداكن';

  @override
  String get settingsDarkModeSubtitle => 'اقلب ألوان الصفحة للإضاءة الخافتة';

  @override
  String get settingsSectionDownloadOptions => 'خيارات التنزيل';

  @override
  String get settingsStreaming => 'البث';

  @override
  String get settingsStreamingSubtitle => 'بث الصوت بدلًا من تنزيله';

  @override
  String get settingsDownloadAmount => 'مقدار التنزيل';

  @override
  String get settingsDownloadAmountSubtitle =>
      'مقدار التنزيل المفضّل للصوت غير المتصل';

  @override
  String get audioManagerTitle => 'إدارة الصوتيات';

  @override
  String get settingsAudioManagerSubtitle => 'نزّل التلاوات والتفسير أو احذفها';

  @override
  String get settingsSectionReadingPreferences => 'تفضيلات القراءة';

  @override
  String get settingsPageTypeExperimental => 'نوع الصفحة (تجريبي)';

  @override
  String get settingsPageTypeSubtitle => 'اختر نوع صفحات القراءة';

  @override
  String get settingsPageType => 'نوع الصفحة';

  @override
  String get settingsKhatmaScrolling => 'الختمة (التمرير)';

  @override
  String get settingsKhatmaScrollingSubtitle => 'الوحدة التي يتنقّل بها القارئ';

  @override
  String get settingsNotify => 'التنبيه';

  @override
  String get settingsNotifySubtitle => 'ذكّرني إن لم أقرأ وردي من الختمة';

  @override
  String get settingsReminderTime => 'وقت التذكير';

  @override
  String get settingsReminderTimeSubtitle => 'متى نذكّرك إن لم تقرأ';

  @override
  String get settingsShowPageInfo => 'إظهار معلومات الصفحة';

  @override
  String get settingsShowPageInfoSubtitle =>
      'إظهار رقم الصفحة واسم السورة ورقم الجزء أثناء القراءة';

  @override
  String get settingsDisplayMarkerPopups => 'إظهار تنبيهات العلامات';

  @override
  String get settingsDisplayMarkerPopupsSubtitle =>
      'إظهار تنبيه عند بلوغ جزء أو حزب ونحوهما';

  @override
  String get settingsHighlightBookmarks => 'تمييز العلامات المرجعية';

  @override
  String get settingsHighlightBookmarksSubtitle =>
      'تمييز الآيات المعلَّمة أثناء القراءة';

  @override
  String get settingsVolumeKeyNavigation => 'التنقّل بأزرار الصوت';

  @override
  String get settingsVolumeKeyNavigationSubtitle =>
      'التنقّل بين الصفحات باستخدام أزرار الصوت';

  @override
  String get settingsSectionSubacOptions => 'خيارات التسميع الذكي';

  @override
  String get settingsSubacRange => 'النطاق';

  @override
  String get settingsSubacRangeSubtitle =>
      'يُحدَّد مسبقًا عند فتح التسميع الذكي';

  @override
  String get settingsSubacStartFrom => 'البدء من';

  @override
  String get settingsSubacStartFromSubtitle => 'من أين تبدأ الجلسة';

  @override
  String get settingsSubacFirstReciter => 'القارئ الأول';

  @override
  String get settingsSubacFirstReciterSubtitle => 'من يقرأ الآية الأولى';

  @override
  String get settingsSubacFirstReciterDialog => 'القارئ الأول في التسميع الذكي';

  @override
  String get settingsSubacReview => 'المراجعة بعد دورك';

  @override
  String get settingsSubacReviewSubtitle =>
      'إظهار الآية التي قرأتها لمدة 5 ثوانٍ';

  @override
  String get settingsSubacAi => 'الاستماع الذكي';

  @override
  String get settingsSubacAiSubtitle => 'يسمع دورك ويُظهر كل كلمة تقولها صحيحة';

  @override
  String get settingsSubacRules => 'كيف يعمل التسميع الذكي';

  @override
  String get settingsSubacRulesSubtitle => 'القواعد في أسطر قليلة';

  @override
  String get subacRulesTitle => 'كيف يعمل التسميع الذكي';

  @override
  String get subacRulesGotIt => 'فهمت';

  @override
  String get subacRuleListen => 'استمع إلى القارئ وهو يتلو آية.';

  @override
  String get subacRuleRecite =>
      'ثم اقرأ الآية التالية من حفظك. الهاتف يستمع إليك.';

  @override
  String get subacRuleRight => 'كل كلمة تقولها صحيحة تظهر باللون الأخضر.';

  @override
  String get subacRuleWrong =>
      'الكلمة الخاطئة أو الناقصة أو القريبة تبقى مخفية بغطاء أحمر أو أصفر.';

  @override
  String get subacRuleAgain => 'ثم أعد الآية لتصحيح الكلمات المغطاة.';

  @override
  String get subacRuleHint =>
      'ما زالت خاطئة بعد محاولتين؟ تظهر الكلمة كتلميح، ثم تحاول مرة أخيرة.';

  @override
  String get subacSayAgain => 'أعدها مرة أخرى';

  @override
  String subacStatsSummary(int good, int fixed, int hinted) {
    return '$good صحيحة، $fixed صُحّحت في المحاولة الثانية، $hinted احتاجت تلميحًا';
  }

  @override
  String get subacGettingReady => 'جارٍ التجهيز';

  @override
  String get subacWhoReciter => 'القارئ';

  @override
  String get subacWhoYou => 'أنت';

  @override
  String get scrollingModeThuluth => 'الثُّلث';

  @override
  String get scrollingModeJalad => 'المجلّد';

  @override
  String get scrollingModeSedexJuz => 'ثلاثة أجزاء';

  @override
  String get scrollingModeLabaJuz => 'جزءان';

  @override
  String get scrollingModeJuz => 'الجزء';

  @override
  String get scrollingModeXisbi => 'الحزب';

  @override
  String get scrollingModeThuluthDescription =>
      'القرآن مقسّمًا إلى ثلاثة أقسام متساوية';

  @override
  String get scrollingModeJaladDescription =>
      'سبعة مجلدات، لكل يوم من أيام الأسبوع مجلد';

  @override
  String get scrollingModeSedexJuzDescription =>
      'عشر مجموعات، في كل منها ثلاثة أجزاء';

  @override
  String get scrollingModeLabaJuzDescription =>
      'خمس عشرة مجموعة، في كل منها جزءان';

  @override
  String get scrollingModeJuzDescription => 'ثلاثون جزءًا متساويًا من القرآن';

  @override
  String get scrollingModeXisbiDescription => 'ستون حزبًا، حزبان في كل جزء';

  @override
  String scrollingModeNext(String unit) {
    return '$unit التالي';
  }

  @override
  String get downloadAmountPage => 'صفحة';

  @override
  String get downloadAmountSurahs => 'سور';

  @override
  String get downloadAmountJuz => 'جزء';

  @override
  String get mushafPageTypeStandard => 'قياسي';

  @override
  String get subacRangePage => 'صفحة';

  @override
  String get subacRangeSurah => 'سورة';

  @override
  String get subacRangeJuz => 'جزء';

  @override
  String get subacStartCurrentPage => 'الصفحة الحالية';

  @override
  String get subacStartSelectedRange => 'النطاق المحدد';

  @override
  String get subacReviewFiveSeconds => 'مراجعة لمدة 5 ثوانٍ';

  @override
  String get subacReviewSkip => 'تخطي المراجعة';

  @override
  String get subacReviewFiveSecondsShort => 'مراجعة 5ث';

  @override
  String get subacReviewSkipShort => 'تخطٍّ';

  @override
  String indexSurahSubtitle(int count, String type) {
    return '$count آية - $type';
  }

  @override
  String get adkarTitle => 'الأذكار';

  @override
  String get adkarAllDhikr => 'كل الأذكار';

  @override
  String get adkarFavorites => 'المفضلة';

  @override
  String adkarDuasCount(int count) {
    return '$count دعاء';
  }

  @override
  String get adkarNoFavorites => 'لا توجد مفضلات بعد';

  @override
  String get adkarNoFavoritesHint => 'اضغط على النجمة بجانب أي دعاء لحفظه هنا.';

  @override
  String get adkarSearchHint => 'ابحث في الأذكار';

  @override
  String get adkarNoResults => 'لم يُعثر على أدعية';

  @override
  String get adkarBack5Seconds => 'رجوع 5 ثوانٍ';

  @override
  String get adkarFavorite => 'إضافة إلى المفضلة';

  @override
  String get adkarUnfavorite => 'إزالة من المفضلة';

  @override
  String get adkarRestartDuaQuestion => 'إعادة بدء هذا الدعاء؟';

  @override
  String adkarRestartDuaBody(String name) {
    return 'سيؤدي هذا إلى مسح عدّاد كل ذكر في \"$name\".';
  }

  @override
  String get adkarFavoriteThisDua => 'إضافة هذا الدعاء إلى المفضلة';

  @override
  String get adkarShareThisDhikr => 'مشاركة هذا الذكر';

  @override
  String adkarDhikrPosition(int index, int total) {
    return 'الذكر $index من $total';
  }

  @override
  String get adkarRestartDua => 'إعادة بدء هذا الدعاء';

  @override
  String get commonDecreaseTextSize => 'تصغير الخط';

  @override
  String get commonIncreaseTextSize => 'تكبير الخط';

  @override
  String get adkarResetDhikr => 'إعادة تعيين هذا الذكر';

  @override
  String audioSurahsDownloaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count سورة منزَّلة',
      many: '$count سورة منزَّلة',
      few: '$count سور منزَّلة',
      two: 'سورتان منزَّلتان',
      one: 'سورة واحدة منزَّلة',
      zero: 'لم تُنزَّل أي سورة',
    );
    return '$_temp0';
  }

  @override
  String get audioDownloadAllSurahs => 'تنزيل كل السور';

  @override
  String audioDownloadingPercent(int percent) {
    return 'جارٍ التنزيل… $percent%';
  }

  @override
  String get audioAllSurahsDownloaded => 'تم تنزيل كل السور';

  @override
  String get audioDownloadDatabase => 'تنزيل قاعدة البيانات';

  @override
  String get audioDatabase => 'قاعدة بيانات الصوت';

  @override
  String get audioDeleteSurah => 'حذف السورة';

  @override
  String get audioDownloadSurah => 'تنزيل السورة';

  @override
  String get audioPreviousAyah => 'الآية السابقة';

  @override
  String get audioNextAyah => 'الآية التالية';

  @override
  String get audioRepeatInfinite => 'تكرار الآية (∞) — اضغط لمرة واحدة';

  @override
  String audioRepeatCount(int count, String nextCount) {
    return 'تكرار الآية ($count×) — اضغط لـ $nextCount';
  }

  @override
  String get audioRepeatOff => 'تكرار الآية — اضغط لمرتين';

  @override
  String get audioAyahRange => 'نطاق الآيات';

  @override
  String get audioRangeFrom => 'من';

  @override
  String get audioRangeTo => 'إلى';

  @override
  String get audioRangeApply => 'تشغيل';

  @override
  String get audioRangeSetRepeat => 'تكرار النطاق';

  @override
  String get audioRangeEachRepeat => 'تكرار الآية';

  @override
  String get audioRangeSpeed => 'السرعة';

  @override
  String get audioRangeOnly => 'تشغيل الآيات أعلاه فقط';

  @override
  String get subacResume => 'استئناف التسميع الذكي';

  @override
  String get subacPause => 'إيقاف التسميع الذكي مؤقتًا';

  @override
  String get audioSelectReciter => 'اختر قارئًا';

  @override
  String get audioSelectReciterTitle => 'اختر قارئًا';

  @override
  String audioDownloadingProgress(int completed, int total) {
    return 'جارٍ التنزيل $completed/$total';
  }

  @override
  String get audioTapToChooseReciter => 'اضغط لاختيار قارئ';

  @override
  String get audioPlaying => 'قيد التشغيل';

  @override
  String get audioPaused => 'متوقف مؤقتًا';

  @override
  String get audioReadyToPlay => 'جاهز للتشغيل';

  @override
  String get subacStatusPaused => 'التسميع الذكي متوقف مؤقتًا';

  @override
  String get subacStatusListen => 'التسميع الذكي — استمع';

  @override
  String get subacStatusYourTurn => 'التسميع الذكي — دورك';

  @override
  String get subacStatusReview => 'التسميع الذكي — مراجعة';

  @override
  String get subacStatusComplete => 'اكتمل التسميع الذكي';

  @override
  String get subacName => 'التسميع الذكي';

  @override
  String get audioAllReciters => 'كل القراء';

  @override
  String get audioNotDownloaded => 'غير منزَّلة';

  @override
  String tafsirNotAvailableYet(int surah, int ayah) {
    return 'تفسير $surah:$ayah غير متاح بعد.';
  }

  @override
  String get tafsirNoInternet =>
      'لا يوجد اتصال بالإنترنت. اتصل ثم اضغط على التفسير مرة أخرى.';

  @override
  String get tafsirTooSlow =>
      'اتصال الإنترنت بطيء جدًا. حاول مرة أخرى باتصال أفضل.';

  @override
  String get tafsirServerUnavailable => 'خادم التفسير لا يستجيب. حاول لاحقًا.';

  @override
  String get tafsirNotOnServer => 'صوت هذا التفسير غير موجود على الخادم بعد.';

  @override
  String get tafsirInterrupted =>
      'انقطع التنزيل. اضغط على التفسير للمحاولة مرة أخرى.';

  @override
  String get tafsirNoSpace =>
      'لا توجد مساحة كافية على هاتفك. يحتاج كل جزء من التفسير إلى نحو 60 ميغابايت.';

  @override
  String get tafsirDownloadFailed => 'تعذّر تنزيل صوت التفسير. حاول مرة أخرى.';

  @override
  String get tafsirNotInBuild => 'صوت التفسير غير متاح في هذا الإصدار';

  @override
  String get bookmarkSaveFailed =>
      'تعذّر حفظ هذه العلامة المرجعية. يُرجى المحاولة مرة أخرى.';

  @override
  String get bookmarkRemoveFailed =>
      'تعذّرت إزالة هذه العلامة المرجعية. يُرجى المحاولة مرة أخرى.';

  @override
  String get bookmarkClearFailed =>
      'تعذّر مسح علاماتك المرجعية. يُرجى المحاولة مرة أخرى.';

  @override
  String get bookmarkRestoreFailed =>
      'تعذّرت استعادة علاماتك المرجعية. يُرجى المحاولة مرة أخرى.';

  @override
  String get sessionCreateFailed =>
      'تعذّر إنشاء هذه الجلسة. يُرجى المحاولة مرة أخرى.';

  @override
  String get sessionSwitchFailed =>
      'تعذّر التبديل بين جلسات القراءة. يُرجى المحاولة مرة أخرى.';

  @override
  String get sessionRenameFailed =>
      'تعذّرت إعادة تسمية هذه الجلسة. يُرجى المحاولة مرة أخرى.';

  @override
  String get sessionDeleteFailed =>
      'تعذّر حذف هذه الجلسة. يُرجى المحاولة مرة أخرى.';

  @override
  String get tagSaveFailed => 'تعذّر حفظ هذا الوسم. يُرجى المحاولة مرة أخرى.';

  @override
  String get tagDeleteFailed => 'تعذّر حذف هذا الوسم. يُرجى المحاولة مرة أخرى.';

  @override
  String get tagsClearAllBookmarksQuestion => 'مسح كل العلامات المرجعية؟';

  @override
  String tagsClearAllBookmarksBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'سيؤدي هذا إلى إزالة $count علامة مرجعية من كل السور. يمكنك التراجع عن ذلك مباشرة بعده.',
      few:
          'سيؤدي هذا إلى إزالة $count علامات مرجعية من كل السور. يمكنك التراجع عن ذلك مباشرة بعده.',
      two:
          'سيؤدي هذا إلى إزالة علامتين مرجعيتين من كل السور. يمكنك التراجع عن ذلك مباشرة بعده.',
      one:
          'سيؤدي هذا إلى إزالة علامة مرجعية واحدة من كل السور. يمكنك التراجع عن ذلك مباشرة بعده.',
    );
    return '$_temp0';
  }

  @override
  String tagsClearedBookmarks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم مسح $count علامة مرجعية',
      few: 'تم مسح $count علامات مرجعية',
      two: 'تم مسح علامتين مرجعيتين',
      one: 'تم مسح علامة مرجعية واحدة',
    );
    return '$_temp0';
  }

  @override
  String tagsDeleteTagQuestion(String name) {
    return 'حذف \"$name\"؟';
  }

  @override
  String get tagsDeleteTagBody =>
      'سيؤدي هذا إلى حذف الوسم وكل الآيات المحفوظة تحته. لن تتأثر علاماتك المرجعية.';

  @override
  String get tagsNothingSaved => 'لا يوجد شيء محفوظ بعد';

  @override
  String get tagsNothingSavedHint =>
      'ضع علامة مرجعية على صفحة من القارئ، أو اضغط مطولًا على آية وضع لها وسمًا، وستظهر هنا.';

  @override
  String get tagsLastPage => 'آخر صفحة';

  @override
  String get tagsAyahBookmarks => 'علامات الآيات';

  @override
  String get tagsEnterName => 'أدخل اسمًا';

  @override
  String get tagsName => 'الاسم';

  @override
  String get tagsNoAyahsYet => 'لا توجد آيات بعد';

  @override
  String tagsAyahCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count آية',
      few: '$count آيات',
      two: 'آيتان',
      one: 'آية واحدة',
    );
    return '$_temp0';
  }

  @override
  String get tagsNoAyahsTagged => 'لم تُوسَم أي آيات بعد.';

  @override
  String get tagsDeleteTag => 'حذف الوسم';

  @override
  String tagsAyahTitle(String surah, int number) {
    return '$surah — الآية $number';
  }

  @override
  String tagsPageAndAge(int page, String age) {
    return 'صفحة $page · $age';
  }

  @override
  String get tagsRemoveTag => 'إزالة الوسم';

  @override
  String bookmarkAyahJuzAge(int ayah, int juz, String age) {
    return 'الآية $ayah · الجزء $juz · $age';
  }

  @override
  String get bookmarkRemove => 'إزالة العلامة المرجعية';

  @override
  String get sessionsRenameSession => 'إعادة تسمية الجلسة';

  @override
  String get sessionsTitleHint => 'مثال: الجزء اليومي';

  @override
  String sessionsKindTitle(String kind) {
    return 'جلسات $kind';
  }

  @override
  String sessionsNewKindSession(String kind) {
    return 'جلسة $kind جديدة';
  }

  @override
  String get sessionsActive => 'نشطة';

  @override
  String get sessionsHadithUnavailable => 'الحديث غير متاح';

  @override
  String get hadithEmptyChapterTitle => 'لا توجد أحاديث هنا بعد';

  @override
  String get hadithEmptyChapterBody =>
      'لم تُدرج أحاديث هذا الباب ضمن البيانات الحالية.';

  @override
  String get hadithMyFiles => 'ملفاتي';

  @override
  String get hadithNoSavedFiles => 'لا توجد ملفات محفوظة بعد';

  @override
  String get hadithNoSavedFilesHint =>
      'احفظ الأحاديث في مجلدات من قائمة القارئ.';

  @override
  String get hadithNoLongerAvailable => 'هذا الحديث لم يعد متاحًا';

  @override
  String get commonCopied => 'تم النسخ';

  @override
  String get commonFeatureNotAvailable => 'هذه الميزة غير متاحة بعد';

  @override
  String get hadithTableOfContents => 'فهرس الكتاب';

  @override
  String get hadithBaabList => 'الأبواب';

  @override
  String get hadithBeforeFirstBaab => 'أحاديث قبل الباب الأول';

  @override
  String get hadithBaabHeadingOnly => 'عنوان باب بلا حديث';

  @override
  String get hadithGoToNumber => 'التنقل بين أرقام الأحاديث';

  @override
  String hadithSearchInBookHint(String book) {
    return 'البحث في $book';
  }

  @override
  String get commonNoResults => 'لا نتائج';

  @override
  String get hadithNoResultsHint => 'جرّب كلمة أخرى، أو رقم الحديث مباشرة.';

  @override
  String get hadithNavHome => 'الرئيسية';

  @override
  String get hadithNavBooks => 'الكتب';

  @override
  String get hadithNavSearch => 'البحث';

  @override
  String get hadithNavHomeSemantic => 'الكتب التسعة';

  @override
  String get hadithNavBooksSemantic => 'أبواب هذا الكتاب';

  @override
  String get hadithNavSearchSemantic => 'البحث في كتب الحديث';

  @override
  String get hadithNavSessionsSemantic => 'جلسات القراءة';

  @override
  String get hadithNavMoreSemantic => 'مزيد من إجراءات القراءة';

  @override
  String get hadithSearchInThisBook => 'البحث في الكتاب';

  @override
  String get hadithCopyTakhrij => 'نسخ التخريج العلمي';

  @override
  String get hadithShare => 'مشاركة الحديث';

  @override
  String get hadithCreateFolder => 'إنشاء مجلد جديد';

  @override
  String get hadithNoNarratorInfo => 'لا تتوفر ترجمة لهذا الراوي';

  @override
  String get hadithNoNarratorInfoBody =>
      'لم تُجمع تراجم الرواة ضمن البيانات الحالية.';

  @override
  String get hadithListen => 'استماع';

  @override
  String get hadithListenTooltip => 'الاستماع إلى هذا الحديث';

  @override
  String get hadithMeaning => 'المعنى';

  @override
  String get hadithMeaningTooltip => 'الاستماع إلى المعنى';

  @override
  String get hadithTranslate => 'ترجمة';

  @override
  String get hadithTranslateTooltip => 'ترجمة هذا الحديث';

  @override
  String get hadithNoteTooltip => 'إضافة ملاحظة على هذا الحديث';

  @override
  String get hadithTagTooltip => 'وسم هذا الحديث';

  @override
  String get hadithSearchHint =>
      'ابحث في الحديث (بالعربية أو الإنجليزية أو بالرقم)';

  @override
  String get hadithSearchTitle => 'البحث';

  @override
  String get hadithSearchTabHadith => 'الحديث';

  @override
  String get hadithSearchTabNarrators => 'الرواة';

  @override
  String get hadithSearchTabBaabs => 'الأبواب';

  @override
  String get hadithSearchButton => 'ابحث';

  @override
  String get hadithSearchFieldHint => 'اكتب كلمة البحث';

  @override
  String get hadithSearchIntroHadithTitle => 'البحث بحديث';

  @override
  String get hadithSearchIntroHadithBody =>
      'ابدأ بحثك بكتابة الحديث أو جزء منه أو رقمه، وسيعرض البحث الأحاديث التي تطابق كلمة البحث';

  @override
  String get hadithSearchIntroNarratorsTitle => 'البحث بالراوي';

  @override
  String get hadithSearchIntroNarratorsBody =>
      'اكتب اسم الراوي، وسيعرض البحث الأحاديث التي ورد اسمه في سندها';

  @override
  String get hadithSearchIntroBaabsTitle => 'البحث في الأبواب';

  @override
  String get hadithSearchIntroBaabsBody =>
      'اكتب كلمة من عنوان الباب، وسيعرض البحث الأبواب التي تطابقها';

  @override
  String get hadithSearchNoBaabs => 'لم يُعثر على باب';

  @override
  String get hadithNotFound => 'لم يُعثر على حديث';

  @override
  String get hadithNotFoundWords => 'جرّب كلمات أخرى بالعربية أو الإنجليزية.';

  @override
  String get hadithNotFoundNumber => 'لا يوجد حديث بهذا الرقم. جرّب رقمًا آخر.';

  @override
  String hadithNarratedBy(String narrator) {
    return 'رواه $narrator';
  }

  @override
  String get hadithNoTranslation => 'لا تتوفر ترجمة';

  @override
  String get hadithNoTranslationBody =>
      'لا توجد ترجمة إنجليزية مضمّنة لهذا الحديث على هذا الجهاز.';

  @override
  String get hadithNumberNotInBook => 'لا يوجد حديث بهذا الرقم في هذا الكتاب';

  @override
  String hadithNumberNotInBookRange(String range) {
    return 'لا يوجد حديث بهذا الرقم في هذا الكتاب ($range)';
  }

  @override
  String get hadithNumberLabel => 'رقم الحديث';

  @override
  String hadithNumberRangeHint(String range) {
    return 'رقم الحديث ($range)';
  }

  @override
  String get hijriMonth1 => 'محرّم';

  @override
  String get hijriMonth2 => 'صفر';

  @override
  String get hijriMonth3 => 'ربيع الأول';

  @override
  String get hijriMonth4 => 'ربيع الآخر';

  @override
  String get hijriMonth5 => 'جمادى الأولى';

  @override
  String get hijriMonth6 => 'جمادى الآخرة';

  @override
  String get hijriMonth7 => 'رجب';

  @override
  String get hijriMonth8 => 'شعبان';

  @override
  String get hijriMonth9 => 'رمضان';

  @override
  String get hijriMonth10 => 'شوّال';

  @override
  String get hijriMonth11 => 'ذو القعدة';

  @override
  String get hijriMonth12 => 'ذو الحجة';

  @override
  String get gregorianMonth1 => 'يناير';

  @override
  String get gregorianMonth2 => 'فبراير';

  @override
  String get gregorianMonth3 => 'مارس';

  @override
  String get gregorianMonth4 => 'أبريل';

  @override
  String get gregorianMonth5 => 'مايو';

  @override
  String get gregorianMonth6 => 'يونيو';

  @override
  String get gregorianMonth7 => 'يوليو';

  @override
  String get gregorianMonth8 => 'أغسطس';

  @override
  String get gregorianMonth9 => 'سبتمبر';

  @override
  String get gregorianMonth10 => 'أكتوبر';

  @override
  String get gregorianMonth11 => 'نوفمبر';

  @override
  String get gregorianMonth12 => 'ديسمبر';

  @override
  String get weekday1 => 'الاثنين';

  @override
  String get weekdayShort1 => 'اثنين';

  @override
  String get weekday2 => 'الثلاثاء';

  @override
  String get weekdayShort2 => 'ثلاثاء';

  @override
  String get weekday3 => 'الأربعاء';

  @override
  String get weekdayShort3 => 'أربعاء';

  @override
  String get weekday4 => 'الخميس';

  @override
  String get weekdayShort4 => 'خميس';

  @override
  String get weekday5 => 'الجمعة';

  @override
  String get weekdayShort5 => 'جمعة';

  @override
  String get weekday6 => 'السبت';

  @override
  String get weekdayShort6 => 'سبت';

  @override
  String get weekday7 => 'الأحد';

  @override
  String get weekdayShort7 => 'أحد';

  @override
  String get eventIslamicNewYear => 'رأس السنة الهجرية';

  @override
  String get eventIslamicNewYearDescription =>
      'أول أيام محرّم، بداية السنة الهجرية.';

  @override
  String get eventAshura => 'عاشوراء';

  @override
  String get eventAshuraDescription => 'العاشر من محرّم، ويُستحب صيامه.';

  @override
  String get eventMawlid => 'المولد النبوي';

  @override
  String get eventMawlidDescription => 'التاريخ المتعارف عليه لمولد النبي ﷺ.';

  @override
  String get eventRamadanStart => 'بداية رمضان';

  @override
  String get eventRamadanStartDescription => 'أول أيام شهر الصيام.';

  @override
  String get eventLaylatAlQadr => 'ليلة القدر (الشائع تحرّيها)';

  @override
  String get eventLaylatAlQadrDescription =>
      'ليلة القدر — الأشهر تحرّيها ليلة السابع والعشرين من رمضان، مع أنها في إحدى ليالي الوتر من العشر الأواخر وليست محدّدة بتاريخ واحد.';

  @override
  String get eventEidAlFitr => 'عيد الفطر';

  @override
  String get eventEidAlFitrDescription => 'العيد الذي يُختم به شهر رمضان.';

  @override
  String get eventHajjSeason => 'موسم الحج';

  @override
  String get eventHajjSeasonDescription => 'أيام أداء مناسك الحج.';

  @override
  String get eventDayOfArafah => 'يوم عرفة';

  @override
  String get eventDayOfArafahDescription =>
      'التاسع من ذي الحجة، يوم الركن الأعظم في الحج.';

  @override
  String get eventEidAlAdha => 'عيد الأضحى';

  @override
  String get eventEidAlAdhaDescription => 'عيد النحر، في العاشر من ذي الحجة.';

  @override
  String get calendarTitle => 'التقويم الهجري';

  @override
  String calendarHijriDate(int day, String month, int year) {
    return '$day $month $year هـ';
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
    return '$weekday، $date';
  }

  @override
  String calendarEventDates(String hijri, String gregorian) {
    return '$hijri · $gregorian';
  }

  @override
  String calendarInDays(int count) {
    return 'بعد $count ي';
  }

  @override
  String get calendarDisclaimer =>
      'تُحسب التواريخ وفق التقويم الهجري الجدولي، لا وفق رؤية الهلال المؤكدة. قد تأتي الإعلانات المحلية (مثل رمضان أو العيد) قبل ذلك بيوم أو بعده.';

  @override
  String get calendarUpcoming => 'القادمة';

  @override
  String get calendarPreviousMonth => 'الشهر السابق';

  @override
  String get calendarNextMonth => 'الشهر التالي';

  @override
  String get calendarNoteHint => 'أضف تذكيرًا شخصيًا لهذا اليوم…';

  @override
  String get qiblaTitle => 'اتجاه القبلة';

  @override
  String get qiblaServiceOffTitle => 'خدمات الموقع متوقفة';

  @override
  String get qiblaServiceOffBody =>
      'شغّل الموقع من إعدادات جهازك ليتمكن مؤشر البوصلة من تحديد اتجاه القبلة من مكانك.';

  @override
  String get qiblaOpenLocationSettings => 'فتح إعدادات الموقع';

  @override
  String get qiblaPermissionNeededTitle => 'يلزم إذن الوصول إلى الموقع';

  @override
  String get qiblaPermissionNeededBody =>
      'تحتاج بوصلة القبلة إلى موقعك مرة واحدة لتحديد اتجاه الكعبة من مكانك. لا يُرسل أي شيء إلى أي جهة — يتم الحساب بالكامل على هذا الجهاز.';

  @override
  String get qiblaAllowLocation => 'السماح بالوصول إلى الموقع';

  @override
  String get qiblaPermissionDeniedTitle => 'تم رفض إذن الموقع';

  @override
  String get qiblaPermissionDeniedBody =>
      'تم إيقاف الوصول إلى الموقع لهذا التطبيق. فعّله من الإعدادات لاستخدام بوصلة القبلة.';

  @override
  String get qiblaOpenAppSettings => 'فتح إعدادات التطبيق';

  @override
  String get qiblaNoPositionTitle => 'تعذّر تحديد موقعك';

  @override
  String get qiblaNoPositionBody =>
      'تأكد من أن السماء مكشوفة أمامك (أو أنك قرب نافذة) ثم حاول مرة أخرى.';

  @override
  String get qiblaFindingLocation => 'جارٍ تحديد موقعك…';

  @override
  String get qiblaLabel => 'القبلة';

  @override
  String get qiblaHeading => 'الاتجاه';

  @override
  String get qiblaDistance => 'المسافة';

  @override
  String qiblaDistanceKm(String distance) {
    return '$distance كم';
  }

  @override
  String qiblaNoCompass(int degrees) {
    return 'لا يحتوي هذا الجهاز على مستشعر بوصلة. اتجه نحو الشمال، ثم استدر $degrees° باتجاه عقارب الساعة لتواجه الكعبة.';
  }

  @override
  String get qiblaCalibrate =>
      'دقة البوصلة منخفضة. حرّك هاتفك على شكل الرقم 8، بعيدًا عن المعادن أو المغناطيس، لمعايرتها.';

  @override
  String get qiblaFacing => 'أنت تواجه القبلة';

  @override
  String get qiblaTurnAround => 'استدر للخلف';

  @override
  String get qiblaTurnRight => 'استدر يمينًا';

  @override
  String get qiblaTurnLeft => 'استدر يسارًا';

  @override
  String get tasbihTitle => 'التسبيح';

  @override
  String get tasbihChooseDhikr => 'اختر الذكر';

  @override
  String get tasbihLoops => 'الدورات';

  @override
  String get tasbihTotalCount => 'المجموع';

  @override
  String get tasbihVibrate => 'الاهتزاز';

  @override
  String get tasbihSound => 'الصوت';

  @override
  String get tasbihHint => 'اضغط على الدائرة للعدّ · اضغط مطولًا للتراجع';

  @override
  String tasbihLoopComplete(String dhikr, int target) {
    return 'اكتمل $dhikr × $target';
  }

  @override
  String get tasbihResetQuestion => 'إعادة تعيين العدّاد؟';

  @override
  String tasbihResetBody(String dhikr) {
    return 'سيؤدي هذا إلى مسح العدّ والدورات لـ $dhikr.';
  }

  @override
  String tasbihTarget(int target) {
    return 'الهدف $target';
  }

  @override
  String get tasbihAddCustom => 'إضافة ذكر مخصص';

  @override
  String get tasbihVibrateOnTap => 'الاهتزاز عند الضغط';

  @override
  String get tasbihSoundOnTap => 'الصوت عند الضغط';

  @override
  String get tasbihTargetForDhikr => 'الهدف لهذا الذكر';

  @override
  String get tasbihPhrase => 'العبارة';

  @override
  String get tasbihArabicOptional => 'بالعربية (اختياري)';

  @override
  String get tasbihTargetCount => 'العدد المستهدف';

  @override
  String tasbihOfTarget(int target) {
    return 'من $target';
  }

  @override
  String get toolsTitle => 'الأدوات';

  @override
  String get toolsQuickActions => 'إجراءات سريعة';

  @override
  String get toolsOn => 'مفعّل';

  @override
  String get libraryTitle => 'المكتبة';

  @override
  String get libraryLessons => 'الدروس';

  @override
  String get libraryLectures => 'المحاضرات';

  @override
  String get libraryTools => 'الأدوات';

  @override
  String get dailyReminderTitle => 'تذكرة اليوم';

  @override
  String get dailyReminderDua => 'دعاء';

  @override
  String get fiqhTitle => 'فقه الشافعي';

  @override
  String get fiqhNavLabel => 'فقه الشافعي';

  @override
  String get fiqhChooseLevel => 'اختر المستوى';

  @override
  String fiqhLevelNumber(int number) {
    return 'المستوى $number';
  }

  @override
  String get fiqhLevel1Name => 'مرحلة المبتدئين';

  @override
  String get fiqhLevel2Name => 'مرحلة المتوسطين';

  @override
  String get fiqhLevel3Name => 'مرحلة المتمكنين';

  @override
  String get fiqhLevel4Name => 'مرحلة المنتهين والمفتين';

  @override
  String fiqhBookCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count كتاب',
      many: '$count كتابًا',
      few: '$count كتب',
      two: 'كتابان',
      one: 'كتاب واحد',
    );
    return '$_temp0';
  }

  @override
  String get fiqhBookComingSoon => 'نص هذا الكتاب قادم قريبًا';

  @override
  String get wordNoteHint => 'مثال: رحمة، لا غضب';

  @override
  String get translationChangeLanguage => 'تغيير اللغة';

  @override
  String translationDownloadFailed(String name) {
    return 'تعذّر تنزيل $name. تحقّق من اتصالك وحاول مرة أخرى.';
  }

  @override
  String get translationChooseTitle => 'اختر ترجمة';

  @override
  String get translationAvailableToDownload => 'متاحة للتنزيل';

  @override
  String get translationPickerSubtitle =>
      'اقرأ معاني الآيات إلى جانب النص العربي.';

  @override
  String get translationReadingNow => 'تقرأ الآن';

  @override
  String get translationAllTranslations => 'كل الترجمات';

  @override
  String get translationServiceUnreachable =>
      'تعذّر الوصول إلى خدمة الترجمة — يُعرض النص العربي فقط حتى تعود للاتصال.';

  @override
  String get translationNotSavedOffline =>
      'لم تُحفظ هذه الترجمة للقراءة دون اتصال بعد.';

  @override
  String get translationNoteLabel => 'ملاحظة';

  @override
  String translationSurahHeader(String meaning, String revelation, int count) {
    return '$meaning  ·  $revelation  ·  $count آية';
  }

  @override
  String get mushafDownloadTitle => 'القرآن الكريم';

  @override
  String get mushafDownloadDownloading =>
      'جارٍ تنزيل كل الصفحات للقراءة دون اتصال. يحدث هذا مرة واحدة فقط.';

  @override
  String get mushafDownloadProcessing => 'جارٍ المعالجة…';

  @override
  String get mushafDownloadFailed => 'انقطع الاتصال. تم حفظ تقدّمك.';

  @override
  String get mushafDownloadReady => 'جاهز.';

  @override
  String mushafPagesProgress(int done, int total) {
    return '$done / $total صفحة';
  }

  @override
  String mushafPagesChecked(int done, int total) {
    return 'تم فحص $done / $total صفحة';
  }

  @override
  String mushafPagesSavedReconnecting(int done, int total) {
    return 'تم حفظ $done / $total صفحة · جارٍ إعادة الاتصال…';
  }

  @override
  String get readerSubacComplete => 'اكتمل التسميع الذكي — أحسنت التلاوة';

  @override
  String get readerAutoScrollEnd => 'توقف التمرير التلقائي — نهاية المصحف';

  @override
  String get readerSubacUnavailable => 'التسميع الذكي غير متاح في هذه الصفحة';

  @override
  String get readerAiSearchComingSoon => 'البحث الذكي قادم قريبًا';

  @override
  String get readerToggleBars => 'إظهار الأشرطة أو إخفاؤها';

  @override
  String get readerPreviousPage => 'الصفحة السابقة';

  @override
  String get readerNextPage => 'الصفحة التالية';

  @override
  String get readerDecreaseAutoScrollSpeed => 'إبطاء التمرير التلقائي';

  @override
  String get readerIncreaseAutoScrollSpeed => 'تسريع التمرير التلقائي';

  @override
  String get readerAddBookmark => 'إضافة علامة مرجعية';

  @override
  String get ayahCopied => 'تم نسخ الآية';

  @override
  String get noteSaveFailed => 'تعذّر حفظ هذه الملاحظة. حاول مرة أخرى.';

  @override
  String goToPageSurahVerses(String name, int count) {
    return 'سورة $name عدد آياتها $count';
  }

  @override
  String goToPageRange(int firstPage, int lastPage) {
    return 'يجب أن تكون الصفحة بين $firstPage و$lastPage';
  }

  @override
  String get goToPageEnterPageOrSurah => 'أدخل رقم صفحة أو اختر سورة';

  @override
  String get goToPageTitle => 'الانتقال إلى صفحة';

  @override
  String get goToPageVerse => 'الآية';

  @override
  String get readerToggleAudioPlayer => 'إظهار مشغّل الصوت أو إخفاؤه';

  @override
  String get readerPlayRecitation => 'تشغيل التلاوة';

  @override
  String get readerStopAutoScroll => 'إيقاف التمرير التلقائي';

  @override
  String get readerStartAutoScroll => 'بدء التمرير التلقائي';

  @override
  String get readerAutoScroll => 'التمرير التلقائي';

  @override
  String get searchNoMatchingVerses => 'لا توجد آيات مطابقة';

  @override
  String get navQuranSemantic => 'العودة إلى المصحف';

  @override
  String get navFiqhSemantic => 'فقه الشافعي — المستويات والكتب';

  @override
  String get navToolsSemantic => 'الدروس والمحاضرات والأدوات وتذكرة اليوم';

  @override
  String get navSessionsSemantic => 'جلسات القراءة المحفوظة';

  @override
  String get navHadithSemantic => 'الحديث — قريبًا';

  @override
  String get indexTabIndex => 'الفهرس';

  @override
  String get indexTabParts => 'الأجزاء';

  @override
  String get indexTabBookmarks => 'العلامات المرجعية';

  @override
  String get indexSearchSurahNames => 'ابحث في أسماء السور';

  @override
  String get indexNoSurahMatches => 'لا توجد سورة مطابقة';

  @override
  String indexHizbLine(int hizb, String surah, int ayah) {
    return 'الحزب $hizb · $surah: $ayah';
  }

  @override
  String get topBarCloseSearch => 'إغلاق البحث';

  @override
  String get topBarIndexAndMenu => 'الفهرس والقائمة';

  @override
  String get topBarSearchMushaf => 'ابحث في المصحف';

  @override
  String get topBarClearSearch => 'مسح البحث';

  @override
  String get topBarLightMode => 'التبديل إلى الوضع الفاتح';

  @override
  String get topBarDarkMode => 'التبديل إلى الوضع الداكن';

  @override
  String get topBarMoreOptions => 'خيارات أخرى';

  @override
  String get topBarAiSearch => 'البحث الذكي';

  @override
  String get ayahActionTilawa => 'تلاوة';

  @override
  String get ayahActionPlayTooltip => 'تشغيل هذه الآية';

  @override
  String get ayahActionTafsir => 'تفسير';

  @override
  String get ayahActionTafsirTooltip => 'تفسير هذه الآية';

  @override
  String get ayahActionTarjuma => 'ترجمة';

  @override
  String get ayahActionSubacTooltip => 'احفظ بدءًا من هذه الآية';

  @override
  String get ayahActionHifz => 'المعلّم الذكي';

  @override
  String get ayahActionHifzTooltip =>
      'اقرأ بعد المعلّم الذكي وتحقق من هذه الآية';

  @override
  String get hifzStartLesson => 'ابدأ الدرس';

  @override
  String get hifzDoneTurn => 'انتهيت';

  @override
  String get hifzChecking => 'جارٍ التحقق…';

  @override
  String get hifzWellDone => 'أحسنت!';

  @override
  String get hifzListenAgain => 'استمع مرة أخرى';

  @override
  String get hifzMovingOn => 'الآية التالية';

  @override
  String get hifzAudioFailed => 'فشل تنزيل التلاوة';

  @override
  String hifzLessonSummary(int passed, int total) {
    return 'حفظت $passed من $total آيات';
  }

  @override
  String get hifzRepeatWeak => 'أعد الآيات الضعيفة';

  @override
  String get hifzDone => 'تم';

  @override
  String get macalinListen => 'استمع';

  @override
  String macalinListenSub(int ayah) {
    return 'الآية $ayah';
  }

  @override
  String get macalinYourTurn => 'دورك';

  @override
  String macalinYourTurnSub(int ayah) {
    return 'اقرأ الآية $ayah، ثم اضغط «انتهيت»';
  }

  @override
  String get macalinGettingReady => 'جارٍ التحضير…';

  @override
  String get macalinGettingRecitation => 'جارٍ تجهيز التلاوة…';

  @override
  String macalinDownloading(int percent) {
    return 'جارٍ التنزيل $percent٪';
  }

  @override
  String get macalinFirstTimeOnly => 'في المرة الأولى فقط';

  @override
  String get macalinListenThenSay => 'ثم اقرأها مرة أخرى';

  @override
  String get macalinLegendRight => 'صحيح';

  @override
  String get macalinLegendAlmost => 'تقريبًا';

  @override
  String get macalinLegendPractice => 'تدرّب';

  @override
  String get hifzModelNotConfigured => 'لم يُحدَّد مكان النموذج';

  @override
  String get hifzDownloadFailed => 'فشل التنزيل — تحقّق من الاتصال';

  @override
  String get hifzMicDenied => 'اسمح بالميكروفون من الإعدادات';

  @override
  String get hifzGenericError => 'حدث خطأ';

  @override
  String get hifzAttribution => 'نموذج الكلام من Muno459 / Quran-Lab (NPL-1.1)';

  @override
  String get ayahActionShareTooltip => 'مشاركة هذه الآية';

  @override
  String get ayahActionCopyTooltip => 'نسخ هذه الآية';

  @override
  String get ayahActionTagTooltip => 'وسم هذه الآية';

  @override
  String get ayahActionNoteTooltip => 'ملاحظة على هذه الكلمة';

  @override
  String subacEnterPageBetween(int firstPage, int lastPage) {
    return 'أدخل صفحة بين $firstPage و$lastPage';
  }

  @override
  String get subacStepAyahRange => 'نطاق الآيات';

  @override
  String get subacStepWhoStarts => 'من يبدأ';

  @override
  String get subacStepReview => 'المراجعة';

  @override
  String subacSetupTitle(String step) {
    return 'التسميع الذكي — $step';
  }

  @override
  String get subacStart => 'ابدأ التسميع الذكي';

  @override
  String get subacPreparingAudio => 'جارٍ تجهيز الصوت…';

  @override
  String subacDownloadingAudio(int completed, int total) {
    return 'جارٍ تنزيل الصوت — $completed/$total';
  }

  @override
  String get subacFrom => 'من';

  @override
  String get subacTo => 'إلى';

  @override
  String get subacChooseRange => 'اختر نطاق الآيات للمراجعة';

  @override
  String get subacRangeUnit => 'وحدة النطاق';

  @override
  String get subacWhoFirst => 'من يبدأ أولًا؟';

  @override
  String get subacReciterFirstSubtitle => 'يبدأ القارئ، ثم يأتي دورك بعده';

  @override
  String get subacYouFirstSubtitle => 'دورك أولًا، من حفظك';

  @override
  String get subacAfterYourTurn => 'بعد دورك';

  @override
  String get subacListen => 'استمع';

  @override
  String get subacYourTurn => 'دورك';

  @override
  String get subacCheck => 'تحقّق';

  @override
  String get subacDone => 'تم';

  @override
  String subacCountdown(String title, int seconds) {
    return '$title $secondsث';
  }

  @override
  String get subacStop => 'إيقاف التسميع الذكي';

  @override
  String get tafsirDownloadsTitle => 'صوت التفسير';

  @override
  String tafsirPartsDownloaded(int downloaded, int total) {
    return 'تم تنزيل $downloaded من $total جزءًا';
  }

  @override
  String get tafsirDownloadAll => 'تنزيل التفسير كاملًا';

  @override
  String tafsirPartsLeft(int count, String size) {
    return 'بقي $count جزءًا · نحو $size';
  }

  @override
  String get tafsirAllDownloaded => 'تم تنزيل جميع أجزاء التفسير';

  @override
  String tafsirDownloadingPart(int part, int total, int percent) {
    return 'جارٍ تنزيل الجزء $part من $total… $percent%';
  }

  @override
  String tafsirPartTitle(int number) {
    return 'الحزب $number';
  }

  @override
  String get tafsirConfirmTitle => 'تنزيل التفسير كاملًا؟';

  @override
  String tafsirConfirmBody(int count, String size) {
    return 'سيتم تنزيل $count جزءًا، نحو $size. استخدم شبكة Wi-Fi إن أمكن، وأبقِ التطبيق مفتوحًا حتى ينتهي التنزيل. تُتخطّى الأجزاء المنزَّلة مسبقًا.';
  }

  @override
  String get tafsirConfirmDownload => 'تنزيل';

  @override
  String get tafsirStopDownload => 'إيقاف التنزيل';

  @override
  String get tafsirDeleteAll => 'حذف كل صوت التفسير';

  @override
  String tafsirDeleteAllConfirm(String size) {
    return 'حذف كل صوت التفسير المنزَّل ($size)؟ يمكنك تنزيله مرة أخرى لاحقًا.';
  }

  @override
  String tafsirDownloadStoppedBecause(String reason) {
    return 'توقف التنزيل: $reason';
  }

  @override
  String get onboardingLanguageTitle => 'اختر لغتك';

  @override
  String get onboardingLanguageSubtitle =>
      'يغيّر هذا قوائم التطبيق وأزراره. يمكنك تغييرها لاحقًا من الإعدادات.';

  @override
  String get onboardingContinue => 'متابعة';

  @override
  String get onboardingNotificationsTitle => 'السماح بالإشعارات';

  @override
  String get onboardingNotificationsBody =>
      'تعرض الإشعارات أزرار التحكم بالتلاوة وتقدّم التنزيل وتذكير القراءة اليومي، ولا شيء غير ذلك.';

  @override
  String get onboardingNotificationsDenied =>
      'لا بأس. يمكنك تفعيل الإشعارات لاحقًا من إعدادات هاتفك.';

  @override
  String get onboardingAllow => 'السماح';

  @override
  String get onboardingNotNow => 'ليس الآن';

  @override
  String get hifzStopLesson => 'إيقاف';

  @override
  String get macalinListening => 'الهاتف يستمع إليك';
}
