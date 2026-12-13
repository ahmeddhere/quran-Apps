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
  String get settingsSectionSubacOptions => 'خيارات التسميع الآلي';

  @override
  String get settingsSubacRange => 'النطاق';

  @override
  String get settingsSubacRangeSubtitle =>
      'يُحدَّد مسبقًا عند فتح التسميع الآلي';

  @override
  String get settingsSubacStartFrom => 'البدء من';

  @override
  String get settingsSubacStartFromSubtitle => 'من أين تبدأ الجلسة';

  @override
  String get settingsSubacFirstReciter => 'القارئ الأول';

  @override
  String get settingsSubacFirstReciterSubtitle => 'من يقرأ الآية الأولى';

  @override
  String get settingsSubacFirstReciterDialog => 'القارئ الأول في التسميع الآلي';

  @override
  String get subacGettingReady => 'جارٍ التجهيز';

  @override
  String get subacWhoReciter => 'القارئ';

  @override
  String get subacWhoYou => 'أنت';

  @override
  String get scrollingModeContinuous => 'متواصل';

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
  String get scrollingModeContinuousDescription =>
      'قراءة متصلة دون توقف، من جزء أو حزب إلى ما بعده';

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
  String get mushafPageTypeClassic => 'المصحف الكلاسيكي';

  @override
  String get mushafPageTypeMadani => 'مصحف المدينة';

  @override
  String get mushafPageTypeClassicDetail => 'سطرًا بسطر، مثبّت مع التطبيق';

  @override
  String get mushafPageTypeMadaniDetail => 'طبعة مجمع الملك فهد، 1441هـ';

  @override
  String get mushafPageTypeIntro =>
      'اختر المصحف الذي تُعرض منه صفحاتك. يبقى موضعك وعلاماتك وملاحظاتك كما هي.';

  @override
  String get mushafPageTypeInUse => 'قيد الاستخدام';

  @override
  String get mushafPageTypeUse => 'استخدم هذا المصحف';

  @override
  String get mushafPageTypeDownload => 'تنزيل';

  @override
  String mushafPageTypeDownloadSize(String size) {
    return 'تنزيل ($size)';
  }

  @override
  String mushafPageTypeDownloading(int percent) {
    return 'جارٍ التنزيل $percent٪';
  }

  @override
  String get mushafPageTypeChecking => 'جارٍ فحص الصفحات…';

  @override
  String get mushafPageTypeFailed => 'توقف التنزيل. اضغط للمحاولة مجددًا.';

  @override
  String get mushafPageTypeCancel => 'إلغاء التنزيل';

  @override
  String get mushafPageTypePreviewUnavailable => 'المعاينة تحتاج إلى اتصال';

  @override
  String mushafPageTypeUpdating(int percent) {
    return 'جارٍ تنزيل الطبعة الجديدة $percent٪ — تابع القراءة';
  }

  @override
  String get mushafPageTypeUpdateFailed => 'توقف تنزيل الطبعة الجديدة.';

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
  String indexSurahSubtitle(int count, String type) {
    return '$count آية - $type';
  }

  @override
  String get adkarTitle => 'حصن المسلم';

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
  String get adkarSearchHint => 'ابحث في حصن المسلم';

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
  String adkarRepeatTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مرة',
      many: '$count مرة',
      few: '$count مرات',
      two: 'مرتان',
      one: 'مرة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get adhkarMorning => 'الصباح';

  @override
  String get adhkarEvening => 'المساء';

  @override
  String get adhkarSource => 'من حصن المسلم';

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
  String audioDownloadedMbOfSurah(String done, String total, int surah) {
    return 'تم تنزيل $done م.ب / $total م.ب من السورة $surah';
  }

  @override
  String get audioDatabaseDownloaded => 'تم تنزيل قاعدة البيانات';

  @override
  String get audioDatabaseHint => 'توقيتات الآيات للتظليل';

  @override
  String get audioDeleteSurah => 'حذف السورة';

  @override
  String get audioDownloadSurah => 'تنزيل السورة';

  @override
  String get audioDownloadQueued => 'في انتظار التنزيل — اضغط للإلغاء';

  @override
  String get audioDownloadTapToRetry => 'توقّف التنزيل — اضغط لإعادة المحاولة';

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
  String get subacResume => 'استئناف التسميع الآلي';

  @override
  String get subacPause => 'إيقاف التسميع الآلي مؤقتًا';

  @override
  String get audioSelectReciter => 'اختر قارئًا';

  @override
  String get audioSelectReciterTitle => 'اختر قارئًا';

  @override
  String get audioDownloadAndPlay => 'تنزيل وتشغيل';

  @override
  String get audioPickBeforeDownload =>
      'هذا الصوت غير موجود على هاتفك بعد. اختر الشيخ أولًا، ولن يُنزَّل إلا صوته.';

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
  String get subacStatusPaused => 'التسميع الآلي متوقف مؤقتًا';

  @override
  String get subacStatusListen => 'التسميع الآلي — استمع';

  @override
  String get subacStatusYourTurn => 'التسميع الآلي — دورك';

  @override
  String get subacStatusComplete => 'اكتمل التسميع الآلي';

  @override
  String get subacName => 'التسميع الآلي';

  @override
  String get audioAllReciters => 'كل القراء';

  @override
  String get audioNotDownloaded => 'غير منزَّلة';

  @override
  String get audioSearchReciters => 'ابحث عن قارئ';

  @override
  String get audioCurrentReciter => 'القارئ الحالي';

  @override
  String get audioOnThisPhone => 'على هذا الهاتف';

  @override
  String get audioSavedTag => 'محفوظ';

  @override
  String get audioNewTag => 'جديد';

  @override
  String get audioNewReciters => 'قراء جدد';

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
  String get hadithBookmarksEmptyTitle => 'لا توجد أحاديث محفوظة بعد';

  @override
  String get hadithBookmarksEmptyHint =>
      'اضغط زر العلامة المرجعية أثناء قراءة حديث لحفظه هنا.';

  @override
  String get hadithRecentSearches => 'عمليات البحث الأخيرة';

  @override
  String get hadithNavSaved => 'المحفوظة';

  @override
  String get hadithSavedTitle => 'الأحاديث المحفوظة';

  @override
  String get hadithClearAllSavedQuestion => 'مسح كل الأحاديث المحفوظة؟';

  @override
  String hadithClearAllBookmarksBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count من الأحاديث المحفوظة',
      one: 'حديث محفوظ واحد',
    );
    return 'سيؤدي هذا إلى حذف $_temp0. يمكنك التراجع مباشرة بعد ذلك.';
  }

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
  String get hadithStartOver => 'البدء من البداية';

  @override
  String get hadithStartOverMessage =>
      'هل تريد نسيان الحديث الذي كنت تقرؤه؟ سيفتح قسم الحديث على قائمة الكتب حتى تقرأ حديثًا آخر.';

  @override
  String get hadithStartOverConfirm => 'ابدأ من جديد';

  @override
  String get hadithStartOverDone => 'تم مسح موضع القراءة.';

  @override
  String get hadithNavBooks => 'الكتب';

  @override
  String get hadithNavSearch => 'البحث';

  @override
  String get hadithNavHomeSemantic => 'كتب الحديث';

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
  String get hadithAudioListen => 'استمع إلى هذا الحديث';

  @override
  String hadithAudioTrackTitle(String book, String number) {
    return '$book، الحديث $number';
  }

  @override
  String get hadithTextAudio => 'نص الحديث';

  @override
  String get hadithExplanationSheikh => 'الشيخ عبد الله علي جيلي';

  @override
  String get hadithExplanationNotOnServer =>
      'شرح هذا الحديث غير متوفر على الخادم بعد.';

  @override
  String get hadithAudioPlayThis => 'شغّل الحديث المعروض';

  @override
  String get hadithAudioLoading => 'جارٍ تحميل الصوت…';

  @override
  String get hadithAudioNotRecorded => 'لم يُسجَّل هذا الحديث صوتيًا بعد.';

  @override
  String get hadithAudioNoInternet =>
      'لا يوجد اتصال بالإنترنت. اتصل ثم حاول مرة أخرى.';

  @override
  String get hadithAudioServerUnavailable =>
      'خادم الصوت لا يستجيب. حاول لاحقًا.';

  @override
  String get hadithAudioNoSpace =>
      'لا توجد مساحة كافية على هاتفك لتحميل هذا الصوت.';

  @override
  String hadithAudioBackSeconds(int seconds) {
    return 'رجوع $seconds ثانية';
  }

  @override
  String hadithAudioForwardSeconds(int seconds) {
    return 'تقديم $seconds ثانية';
  }

  @override
  String hadithAudioNumber(String number) {
    return 'حديث رقم $number';
  }

  @override
  String get hadithAudioPrevious => 'الحديث السابق';

  @override
  String get hadithAudioNext => 'الحديث التالي';

  @override
  String get hadithAudioRange => 'نطاق الأحاديث';

  @override
  String get hadithAudioRangeEachRepeat => 'تكرار الحديث';

  @override
  String get hadithAudioRangeOnly => 'تشغيل الأحاديث أعلاه فقط';

  @override
  String get hadithAudioRepeatInfinite => 'تكرار الحديث (∞) — اضغط لمرة واحدة';

  @override
  String hadithAudioRepeatCount(int count, String nextCount) {
    return 'تكرار الحديث ($count×) — اضغط لـ $nextCount';
  }

  @override
  String get hadithAudioRepeatOff => 'تكرار الحديث — اضغط لمرتين';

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
  String get tasbihMilestones => 'المحطات';

  @override
  String get tasbihLifetimeTotal => 'إجمالي الأذكار';

  @override
  String tasbihMilestoneNext(String remaining, String milestone) {
    return 'تبقّى $remaining للوصول إلى $milestone';
  }

  @override
  String tasbihMilestoneReached(String count) {
    return 'بلغتَ $count ذكر';
  }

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
  String get tasbihVibrateOnTap => 'الاهتزاز عند بلوغ الهدف';

  @override
  String get tasbihSoundOnTap => 'الصوت عند بلوغ الهدف';

  @override
  String get tasbihTargetForDhikr => 'الهدف لهذا الذكر';

  @override
  String get tasbihPhrase => 'العبارة';

  @override
  String get tasbihArabicOptional => 'بالعربية (اختياري)';

  @override
  String get tasbihTargetCount => 'العدد المستهدف';

  @override
  String get tasbihCountPerTap => 'العدّ لكل نقرة';

  @override
  String get tasbihCountPerTapHint =>
      'مقدار ما تضيفه كل نقرة، مثلًا ١٠ عند العدّ بالأصابع العشر معًا.';

  @override
  String get tasbihCustomStep => 'مخصّص';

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
  String get mushafPageLoadFailed => 'تعذّر تحميل هذه الصفحة.';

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
  String get readerSubacComplete => 'اكتمل التسميع الآلي — أحسنت التلاوة';

  @override
  String get readerAutoScrollEnd => 'توقف التمرير التلقائي — نهاية المصحف';

  @override
  String get readerSubacUnavailable => 'التسميع الآلي غير متاح في هذه الصفحة';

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
  String readerSectionHizb(int hizb) {
    return 'الحزب $hizb';
  }

  @override
  String readerSectionHizbQuarter(String fraction, int hizb) {
    return '$fraction الحزب $hizb';
  }

  @override
  String readerSectionSemantics(String section, String juz) {
    return 'الموضع الحالي: $section، $juz';
  }

  @override
  String get topBarCloseSearch => 'إغلاق البحث';

  @override
  String get topBarIndexAndMenu => 'الفهرس والقائمة';

  @override
  String get topBarSearchMushaf => 'ابحث في المصحف';

  @override
  String get topBarSearchMushafOrPage =>
      'ابحث في الآيات أو برقم الصفحة (١–٦٠٤)';

  @override
  String get topBarClearSearch => 'مسح البحث';

  @override
  String get topBarLightMode => 'التبديل إلى الوضع الفاتح';

  @override
  String get topBarDarkMode => 'التبديل إلى الوضع الداكن';

  @override
  String get topBarMoreOptions => 'خيارات أخرى';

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
  String subacSetupTitle(String step) {
    return 'التسميع الآلي — $step';
  }

  @override
  String get subacStart => 'ابدأ التسميع الآلي';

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
  String get subacListen => 'استمع';

  @override
  String get subacYourTurn => 'دورك';

  @override
  String get subacDone => 'تم';

  @override
  String subacCountdown(String title, int seconds) {
    return '$title $secondsث';
  }

  @override
  String get subacStop => 'إيقاف التسميع الآلي';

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
  String tafsirSurahsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'بقيت $count سورة',
      few: 'بقيت $count سور',
      two: 'بقيت سورتان',
      one: 'بقيت سورة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get tafsirAllSurahsDownloaded => 'تم تنزيل جميع سور التفسير';

  @override
  String tafsirConfirmSurahsBody(int count) {
    return 'سيتم تنزيل $count سورة، بملف لكل آية، لذا قد يكون الحجم كبيرًا. استخدم شبكة Wi-Fi إن أمكن، وأبقِ التطبيق مفتوحًا حتى ينتهي التنزيل. تُتخطّى الآيات المنزَّلة مسبقًا.';
  }

  @override
  String get audioRecitationsTitle => 'تلاوة القرآن';

  @override
  String audioRecitersCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قارئ',
      few: '$count قراء',
      two: 'قارئان',
      one: 'قارئ واحد',
    );
    return '$_temp0';
  }

  @override
  String get tafsirSheikhsTitle => 'التفسير';

  @override
  String tafsirSheikhsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شيخ',
      few: '$count شيوخ',
      two: 'شيخان',
      one: 'شيخ واحد',
    );
    return '$_temp0';
  }

  @override
  String tafsirAyahsDownloaded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count آية منزَّلة',
      few: '$count آيات منزَّلة',
      two: 'آيتان منزَّلتان',
      one: 'آية واحدة منزَّلة',
      zero: 'لم تُنزَّل أي آية',
    );
    return '$_temp0';
  }

  @override
  String tafsirSurahAyahsDownloaded(int downloaded, int total) {
    return 'تم تنزيل $downloaded من $total آية';
  }

  @override
  String tafsirDeleteSurahConfirm(String surah) {
    return 'حذف التفسير المنزَّل لسورة $surah؟';
  }

  @override
  String tafsirDownloadingPart(int part, int total, int percent) {
    return 'جارٍ تنزيل الجزء $part من $total… $percent%';
  }

  @override
  String tafsirPartTitle(int number) {
    return 'الحزب $number';
  }

  @override
  String tafsirLessonTitle(int number) {
    return 'الدرس $number';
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

  @override
  String get commonHelp => 'المساعدة';

  @override
  String get helpIntro => 'اضغط على أي موضوع لترى طريقة استخدامه خطوة بخطوة.';

  @override
  String helpStepNumber(int number) {
    return 'الخطوة $number';
  }

  @override
  String get helpReadingTitle => 'قراءة المصحف';

  @override
  String get helpReadingStep1 =>
      'اسحب الصفحة، أو اضغط على طرفها الأيمن أو الأيسر، لتقليب الصفحات.';

  @override
  String get helpReadingStep2 =>
      'اضغط على وسط الصفحة لإظهار الشريطين العلوي والسفلي أو إخفائهما.';

  @override
  String get helpReadingStep3 =>
      'يفتح التطبيق حيث توقفت آخر مرة، لتكمل القراءة.';

  @override
  String get helpReadingStep4 =>
      'اضغط على زر الشمس أو القمر في الأعلى للتبديل بين الوضع الفاتح والداكن.';

  @override
  String get helpFindTitle => 'البحث عن سورة أو صفحة';

  @override
  String get helpFindStep1 =>
      'اضغط ☰ في الأعلى لفتح الفهرس. اختر سورة من «الفهرس»، أو جزءًا أو حزبًا من «الأجزاء»، أو صفحة محفوظة من «العلامات المرجعية».';

  @override
  String get helpFindStep2 =>
      'اضغط على شريط البحث في الأعلى واكتب كلمة للبحث في المصحف. اضغط على نتيجة للانتقال إلى صفحتها.';

  @override
  String get helpFindStep3 =>
      'اضغط ⋮ ثم «الانتقال إلى صفحة». اكتب رقم الصفحة، أو اختر سورة وآية، ثم اضغط «انتقال».';

  @override
  String get helpBookmarksTitle => 'العلامات المرجعية';

  @override
  String get helpBookmarksStep1 =>
      'اضغط على زر العلامة المرجعية في الأعلى لحفظ الصفحة التي أنت عليها.';

  @override
  String get helpBookmarksStep2 => 'اضغط عليه مرة أخرى لإزالة العلامة.';

  @override
  String get helpBookmarksStep3 =>
      'تجد كل علاماتك في الفهرس، تحت «العلامات المرجعية».';

  @override
  String get helpAyahTitle => 'خيارات الآية';

  @override
  String get helpAyahStep1 =>
      'اضغط مطولًا على آية لتحديدها، فتظهر قائمة الخيارات.';

  @override
  String get helpAyahStep2 =>
      '«تلاوة» تشغّل الآية، و«تفسير» يشرحها، و«ترجمة» تعرض معناها بالترجمة التي تختارها.';

  @override
  String get helpAyahStep3 =>
      '«التسميع الآلي» و«المعلّم الذكي» يساعدانك على الحفظ بدءًا من هذه الآية.';

  @override
  String get helpAyahStep4 =>
      '«مشاركة» و«نسخ» لإرسال نص الآية، و«وسم» لإضافتها إلى مجموعة آيات، و«ملاحظة» لكتابة ملاحظة على الكلمة التي ضغطت عليها.';

  @override
  String get helpAudioTitle => 'الاستماع إلى التلاوة';

  @override
  String get helpAudioStep1 =>
      'اضغط زر التشغيل أسفل الصفحة لسماع التلاوة من الصفحة التي أنت عليها.';

  @override
  String get helpAudioStep2 =>
      'استخدم شريط المشغّل للإيقاف المؤقت أو الاستئناف، واضغط على اسم القارئ فيه لاختيار قارئ آخر.';

  @override
  String get helpAudioStep3 => 'تتبع الصفحة التلاوة وتُبرز الآية التي تُقرأ.';

  @override
  String get helpAudioStep4 =>
      'للاستماع دون إنترنت، نزّل قارئًا من الإعدادات ← إدارة الصوتيات.';

  @override
  String get helpAutoScrollTitle => 'التمرير التلقائي';

  @override
  String get helpAutoScrollStep1 =>
      'اضغط زر التمرير التلقائي في الأسفل لتتحرك الصفحة وحدها.';

  @override
  String get helpAutoScrollStep2 =>
      'استخدم زر السرعة بجانبه للقراءة بسرعة أكبر أو أبطأ.';

  @override
  String get helpAutoScrollStep3 =>
      'اضغط زر التمرير التلقائي مرة أخرى للإيقاف.';

  @override
  String get helpAutoScrollStep4 =>
      'يتوقف عند نهاية وردك اليومي. اضغط زر «التالي» للمتابعة.';

  @override
  String get helpWirdTitle => 'الورد اليومي والتذكير';

  @override
  String get helpWirdStep1 =>
      'افتح الإعدادات واضغط «الختمة (التمرير)» لاختيار وردك: الثُّلث، أو المجلّد، أو ثلاثة أجزاء، أو جزءان، أو الجزء، أو الحزب.';

  @override
  String get helpWirdStep2 =>
      'تتوقف القراءة عند آخر صفحة من وردك. اضغط زر «التالي» لبدء الورد التالي.';

  @override
  String get helpWirdStep3 =>
      'التنبيه مفعّل افتراضيًا. إن لم تقرأ اليوم، يصلك تذكير قبل الساعة 6:00 مساءً، ويكون أبكر كلما طال الورد (5:30 مساءً للجزء، و4:00 مساءً للمجلّد). أما للثُّلث فيصل الساعة 6:00 صباحًا.';

  @override
  String get helpWirdStep4 =>
      'أوقف «التنبيه» من الإعدادات إن كنت لا تريد التذكير.';

  @override
  String get helpSubacTitle => 'التسميع الآلي — الحفظ بالتناوب';

  @override
  String get helpSubacStep1 =>
      'اضغط مطولًا على الآية التي تريد البدء منها، ثم اضغط «التسميع الآلي».';

  @override
  String get helpSubacStep2 =>
      'يقرأ القارئ آية، ثم تُخفى الآية التالية: اقرأها بصوت مسموع من حفظك. تظهر كل كلمة باللون الأخضر حين تنطقها صحيحة.';

  @override
  String get helpSubacStep3 =>
      'عند الانتهاء، اسكت لحظة أو اضغط ✓. إن نقصت كلمات فأعد القراءة، وبعدها تحصل على تلميح. وفي النهاية ترى عدد الآيات التي أصبت فيها.';

  @override
  String get helpSubacStep4 =>
      'استخدم زرّي الإيقاف المؤقت و✕ في الشريط العائم الصغير، واسحبه إن غطّى الصفحة.';

  @override
  String get helpSubacStep5 =>
      'اختر النطاق ونقطة البدء ومن يقرأ أولًا من الإعدادات ← خيارات التسميع الآلي.';

  @override
  String get helpMacalinTitle => 'المعلّم الذكي — التسميع على المعلّم';

  @override
  String get helpMacalinStep1 =>
      'اضغط مطولًا على آية، ثم اضغط «المعلّم الذكي».';

  @override
  String get helpMacalinStep2 => 'استمع إلى المعلّم وهو يتلو الآية.';

  @override
  String get helpMacalinStep3 =>
      'عندما يظهر «دورك»، اقرأ الآية بصوت مسموع ثم اضغط «تم».';

  @override
  String get helpMacalinStep4 =>
      'تُلوَّن كلماتك على الصفحة: الأخضر صحيح، والأصفر قريب، والأحمر يحتاج إلى تدريب.';

  @override
  String get helpMacalinStep5 =>
      'في المرة الأولى يطلب التطبيق إذن الميكروفون وينزّل ما يحتاجه لسماعك.';

  @override
  String get helpTranslationTitle => 'الترجمة';

  @override
  String get helpTranslationStep1 => 'اضغط مطولًا على آية، ثم اضغط «ترجمة».';

  @override
  String get helpTranslationStep2 =>
      'اختر لغة أو مترجمًا من القائمة. الترجمات التي نزّلتها تعمل دون إنترنت أيضًا.';

  @override
  String get helpTranslationStep3 =>
      'اقرأ الآية ومعناها تحتها، وتابع التمرير إلى الآيات التي تليها.';

  @override
  String get helpSessionsTitle => 'الجلسات';

  @override
  String get helpSessionsStep1 =>
      'اضغط «الجلسات» في الشريط السفلي لترى مواضع قراءتك المحفوظة.';

  @override
  String get helpSessionsStep2 =>
      'اضغط + لبدء جلسة جديدة، مثلًا جلسة لجزئك اليومي.';

  @override
  String get helpSessionsStep3 =>
      'اضغط على جلسة للعودة إلى حيث توقفت. يُحفظ موضعك أثناء القراءة.';

  @override
  String get helpSessionsStep4 =>
      'اسحب الجلسة جانبًا، أو اضغط عليها مطولًا، لحذفها.';

  @override
  String get helpHadithTitle => 'الحديث';

  @override
  String get helpHadithStep1 =>
      'اضغط «الحديث» في الشريط السفلي واختر أحد كتب الحديث.';

  @override
  String get helpHadithStep2 =>
      'استخدم «الكتب» لتصفّح الأبواب، و«البحث» لإيجاد حديث بكلماته أو رقمه أو راويه أو بابه.';

  @override
  String get helpHadithStep3 =>
      'تحت كل حديث يمكنك الاستماع إليه، وسماع معناه، وترجمته، وإضافة ملاحظة أو وسم.';

  @override
  String get helpHadithStep4 =>
      'احفظ الأحاديث في مجلدات، وتجدها مجددًا في «ملفاتي».';

  @override
  String get helpFiqhTitle => 'فقه الشافعي';

  @override
  String get helpFiqhStep1 => 'اضغط «فقه الشافعي» في الشريط السفلي.';

  @override
  String get helpFiqhStep2 =>
      'اختر مستوى، من المبتدئين إلى المتقدمين، ثم افتح كتابًا.';

  @override
  String get helpFiqhStep3 => 'بعض الكتب لا تزال قيد الإضافة وستتوفر قريبًا.';

  @override
  String get helpLibraryTitle => 'المكتبة';

  @override
  String get helpLibraryStep1 => 'اضغط «المكتبة» في الشريط السفلي.';

  @override
  String get helpLibraryStep2 => '«تذكرة اليوم» تعرض تذكيرًا قصيرًا لليوم.';

  @override
  String get helpLibraryStep3 =>
      '«الدروس» و«المحاضرات» قريبًا. اضغط «الأدوات» للتسبيح وحصن المسلم والتقويم الهجري والقبلة.';

  @override
  String get helpToolsTitle => 'الأدوات';

  @override
  String get helpToolsStep1 =>
      'التسبيح: اضغط على الدائرة للعدّ، واضغط مطولًا للتراجع. اختر ذكرًا، وحدّد هدفًا، وشغّل الصوت أو الاهتزاز أو أوقفهما.';

  @override
  String get helpToolsStep2 =>
      'حصن المسلم: افتح قسمًا واضغط على كل ذكر لعدّه. اضغط النجمة لحفظ الدعاء في المفضلة.';

  @override
  String get helpToolsStep3 =>
      'التقويم الهجري: اطّلع على الأشهر الهجرية والمناسبات القادمة. اضغط على يوم لعرضه وإضافة ملاحظة.';

  @override
  String get helpToolsStep4 =>
      'القبلة: اسمح بالوصول إلى الموقع، ثم أدر هاتفك حتى يظهر أنك تواجه القبلة.';

  @override
  String get helpSettingsTitle => 'الإعدادات';

  @override
  String get helpSettingsStep1 => 'افتح الإعدادات من ⋮ في أعلى الشاشة.';

  @override
  String get helpSettingsStep2 =>
      '«اللغة» و«الوضع الداكن» يغيّران مظهر التطبيق، واختيار أيٍّ منهما يعيدك مباشرة إلى صفحتك.';

  @override
  String get helpSettingsStep3 =>
      '«البث» و«مقدار التنزيل» و«إدارة الصوتيات» تتحكم في تشغيل التلاوات وتنزيلها.';

  @override
  String get helpSettingsStep4 =>
      '«الختمة (التمرير)» و«التنبيه» يحددان وردك اليومي وتذكيره.';

  @override
  String get helpSettingsStep5 =>
      '«إظهار معلومات الصفحة» و«إظهار تنبيهات العلامات» و«تمييز العلامات المرجعية» و«التنقّل بأزرار الصوت» تغيّر شكل الصفحات وطريقة تقليبها.';

  @override
  String get helpSettingsStep6 =>
      '«خيارات التسميع الآلي» تحدد النطاق ونقطة البدء ومن يقرأ أولًا.';

  @override
  String get helpWhatItIs => 'ما هي';

  @override
  String get helpHowToUse => 'طريقة الاستخدام';

  @override
  String get helpGroupReading => 'قراءة القرآن';

  @override
  String get helpGroupListening => 'الاستماع والحفظ';

  @override
  String get helpGroupKeepingUp => 'المداومة على القراءة';

  @override
  String get helpGroupMore => 'المزيد في التطبيق';

  @override
  String get helpSearchHint => 'ابحث في المساعدة';

  @override
  String helpNoMatch(String query) {
    return 'لا شيء في المساعدة يطابق «$query»';
  }

  @override
  String get helpNoMatchHint => 'جرّب كلمة أقصر أو مختلفة.';

  @override
  String get helpReadingAbout =>
      'المصحف هو الشاشة الرئيسية في التطبيق: القرآن معروضًا صفحة صفحة كالنسخة المطبوعة، من اليمين إلى اليسار.';

  @override
  String get helpFindAbout =>
      'طرق للوصول سريعًا إلى أي موضع في القرآن: بالسورة، أو بالجزء والحزب، أو برقم الصفحة، أو بالبحث عن كلمات.';

  @override
  String get helpBookmarksAbout =>
      'العلامة المرجعية تحفظ صفحة لتعود إليها لاحقًا بضغطة واحدة.';

  @override
  String get helpAyahAbout =>
      'لكل آية قائمة خاصة بها: استمع إليها، أو اقرأ تفسيرها أو معناها، أو احفظها، أو شاركها، أو دوّن عليها ملاحظاتك.';

  @override
  String get helpAudioAbout =>
      'استمع إلى القرآن بصوت القارئ الذي تختاره، بينما تتابع الصفحة الآية التي تُقرأ.';

  @override
  String get helpAutoScrollAbout =>
      'التمرير التلقائي يحرّك المصحف ببطء من تلقاء نفسه، لتقرأ دون لمس الهاتف.';

  @override
  String get helpWirdAbout =>
      'وردك هو الجزء الذي تقرؤه من القرآن كل يوم، كجزء واحد مثلًا. يوقفك التطبيق عند نهايته ويذكّرك إن لم تقرأ بعد.';

  @override
  String get helpSubacAbout =>
      'التسميع الآلي يساعدك على الحفظ بالتناوب مع القارئ: يقرأ القارئ آية، ثم تقرأ أنت التي تليها من حفظك والهاتف يستمع إليك.';

  @override
  String get helpMacalinAbout =>
      'المعلّم الذكي كالتسميع على معلّم: تسمع الآية، ثم تعيدها، فيستمع التطبيق ويُظهر الكلمات التي أصبت فيها.';

  @override
  String get helpTranslationAbout =>
      'اقرأ معنى الآية بلغتك، من ترجمات أعدّها مترجمون موثوقون.';

  @override
  String get helpSessionsAbout =>
      'الجلسة موضع محفوظ في قراءتك. خصّص جلسة لكل هدف: جزء يومي، أو ختمة، أو حفظ.';

  @override
  String get helpHadithAbout =>
      'كتب الحديث، بأبوابها والبحث فيها، مع أدوات للاستماع إلى الأحاديث وترجمتها وحفظها.';

  @override
  String get helpFiqhAbout =>
      'منهج لدراسة الفقه الشافعي، مرتّب في مستويات من المبتدئين إلى العلماء، ولكل مستوى كتبه.';

  @override
  String get helpLibraryAbout =>
      'المكتبة تجمع الدروس والمحاضرات والأدوات اليومية وتذكرة اليوم في مكان واحد.';

  @override
  String get helpToolsAbout =>
      'أدوات يومية للعبادة: عدّاد للذكر، وحصن المسلم، والتقويم الهجري، واتجاه القبلة.';

  @override
  String get helpSettingsAbout =>
      'تتيح لك الإعدادات تغيير اللغة ومظهر التطبيق والصوت ووردك اليومي وسلوك الصفحات.';

  @override
  String get subacSayAgain => 'أعدها مرة أخرى';

  @override
  String subacStatsSummary(int good, int fixed, int hinted) {
    return '$good صحيحة، $fixed صُحّحت في المحاولة الثانية، $hinted احتاجت تلميحًا';
  }

  @override
  String get tasmeeName => 'تسميع';

  @override
  String get ayahActionTasmeeTooltip =>
      'سمّع هذه الآية من حفظك ويتحقق منها المعلّم الذكي';

  @override
  String get tasmeeStart => 'ابدأ التسميع';

  @override
  String tasmeeReciteFromMemory(int ayah) {
    return 'سمّع الآية $ayah من حفظك';
  }

  @override
  String get tasmeeFixedResult => 'صحيحة بعد محاولة أخرى';

  @override
  String get tasmeeHintedResult => 'احتاجت تلميحًا — كرّرها لتثبت';

  @override
  String get tasmeeRepeatAyah => 'كرّر';

  @override
  String get tasmeeFinish => 'إنهاء';

  @override
  String tasmeeProgress(int current, int total) {
    return 'الآية $current من $total';
  }

  @override
  String get tasbihPeriodNone => 'بدون إعادة';

  @override
  String get tasbihPeriodDaily => 'يومي';

  @override
  String get tasbihPeriodWeekly => 'أسبوعي';

  @override
  String get tasbihPeriodMonthly => 'شهري';

  @override
  String get tasbihResetSchedule => 'جدول إعادة العدّ';

  @override
  String get tasbihResetsTonight => 'يُعاد الليلة';

  @override
  String tasbihResetsInDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'يُعاد بعد $count أيام',
      one: 'يُعاد ليلة الغد',
    );
    return '$_temp0';
  }

  @override
  String get tasbihMyAdhkar => 'أذكارك';

  @override
  String get tasbihEditDhikr => 'تعديل الذكر';

  @override
  String get tasbihDeleteDhikr => 'حذف الذكر';

  @override
  String tasbihDeleteDhikrBody(String dhikr) {
    return 'سيُحذف $dhikr. تبقى أيامه السابقة في تقاريرك.';
  }

  @override
  String get tasbihPeriodNoneHint => 'فقط عندما تعيده بنفسك';

  @override
  String get tasbihPeriodDailyHint => 'يبدأ من جديد كل ليلة عند منتصف الليل';

  @override
  String get tasbihPeriodWeeklyHint => 'يبدأ من جديد كل ليلة جمعة';

  @override
  String get tasbihPeriodMonthlyHint => 'يبدأ من جديد في نهاية كل شهر';

  @override
  String tasbihDoneTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'اكتمل $count مرات',
      one: 'اكتمل مرة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get tasbihPickerHint => 'انقر للاختيار · اضغط مطولًا للتعديل';

  @override
  String get libraryReports => 'التقارير';

  @override
  String get toolsReport => 'التقرير';

  @override
  String get activityTitle => 'تقرير النشاط';

  @override
  String get activityTabOverview => 'نظرة عامة';

  @override
  String get activityTabQuran => 'القرآن';

  @override
  String get activityTabKhatma => 'الختمة';

  @override
  String get activityTabRoutines => 'الصباح والمساء';

  @override
  String get activityTabHadith => 'الحديث';

  @override
  String get activityTabAdkar => 'حصن المسلم';

  @override
  String get activityTabTasbih => 'التسبيح';

  @override
  String get activityPeriodDay => 'يوم';

  @override
  String get activityPeriodWeek => 'أسبوع';

  @override
  String get activityPeriodMonth => 'شهر';

  @override
  String get activityToday => 'اليوم';

  @override
  String get activityThisWeek => 'هذا الأسبوع';

  @override
  String get activityThisMonth => 'هذا الشهر';

  @override
  String get activityPrevious => 'السابق';

  @override
  String get activityNext => 'التالي';

  @override
  String get activityCurrentStreak => 'السلسلة الحالية';

  @override
  String get activityBestStreak => 'أطول سلسلة';

  @override
  String get activityConsistency => 'الانتظام';

  @override
  String get activityActiveDays => 'أيام النشاط';

  @override
  String get activityAllTime => 'منذ البداية';

  @override
  String get activityPages => 'الصفحات';

  @override
  String get activityAyahs => 'الآيات';

  @override
  String get activitySurahs => 'السور';

  @override
  String get activityJuz => 'الأجزاء';

  @override
  String get activityDailyAverage => 'المعدل اليومي';

  @override
  String get activityTopSurahs => 'السور الأكثر قراءة';

  @override
  String get activityHadithRead => 'الأحاديث المقروءة';

  @override
  String get activityBooks => 'الكتب';

  @override
  String get activityByBook => 'حسب الكتاب';

  @override
  String get activityRepetitions => 'التكرارات';

  @override
  String get activityDuasCompleted => 'الأدعية المكتملة';

  @override
  String get activityDuasPractised => 'الأدعية المقروءة';

  @override
  String get activityTodayProgress => 'تقدم اليوم';

  @override
  String get activityMostRecited => 'الأكثر ترديدًا';

  @override
  String get activityMorning => 'الصباح';

  @override
  String get activityEvening => 'المساء';

  @override
  String get activityBothDone => 'اكتمل الاثنان';

  @override
  String get activityCompletionRate => 'نسبة الإكمال';

  @override
  String get activityDone => 'مكتمل';

  @override
  String get activityNotYet => 'لم يكتمل بعد';

  @override
  String get activityTargetsReached => 'الأهداف المحققة';

  @override
  String get activityDhikrCounted => 'الأذكار المعدودة';

  @override
  String get activityByDhikr => 'حسب الذكر';

  @override
  String get activityCurrentTarget => 'الهدف الحالي';

  @override
  String get activityKhatmaCurrent => 'الختمة الحالية';

  @override
  String get activityKhatmaStarted => 'بدأت';

  @override
  String get activityKhatmaPace => 'الوتيرة';

  @override
  String get activityKhatmaForecast => 'الإتمام المتوقع';

  @override
  String get activityKhatmaCompleted => 'الختمات المكتملة';

  @override
  String get activityKhatmaSurahsDone => 'السور المكتملة';

  @override
  String get activityKhatmaByJuz => 'حسب الجزء';

  @override
  String get activityKhatmaNotStarted =>
      'تبدأ ختمتك من الصفحة التالية التي تقرؤها.';

  @override
  String get activityKhatmaRestart => 'ابدأ ختمة جديدة';

  @override
  String get activityKhatmaRestartConfirm =>
      'ستُمسح صفحات هذه الختمة المقروءة، وتبقى الختمات المكتملة.';

  @override
  String get activityKhatmaNone => 'لم تكتمل أي ختمة بعد.';

  @override
  String get activityLastRead => 'آخر صفحة مقروءة';

  @override
  String get activityEmptyTitle => 'لم يُسجَّل شيء بعد';

  @override
  String get activityEmptyPeriod => 'لا يوجد نشاط في هذه الفترة.';

  @override
  String get activityEmptyHint =>
      'اقرأ القرآن أو حديثًا، أو قل أذكارك أو سبّح، وسيظهر ذلك هنا.';

  @override
  String get activityAcrossApp => 'في التطبيق كله';

  @override
  String get activityCalendar => 'التقويم';

  @override
  String get activityAchievements => 'الإنجازات';

  @override
  String get activityAchFirstPage => 'الصفحة الأولى';

  @override
  String get activityAchPages100 => 'مئة صفحة';

  @override
  String get activityAchFirstKhatma => 'الختمة الأولى';

  @override
  String get activityAchStreak7 => 'سبعة أيام متتالية';

  @override
  String get activityAchStreak30 => 'ثلاثون يومًا متتالية';

  @override
  String get activityAchRoutines7 => 'أسبوع من أذكار الصباح والمساء';

  @override
  String get activityAchHadith100 => 'مئة حديث';

  @override
  String get activityAchTasbih1000 => 'ألف تسبيحة';

  @override
  String get activityLess => 'أقل';

  @override
  String get activityMore => 'أكثر';

  @override
  String get activityCountingNote =>
      'تُحسب الصفحة مقروءة بعد ٤٠ ثانية على الشاشة، والحديث بعد ٢٠ ثانية. الأيام السابقة لإضافة هذا التقرير غير مشمولة.';

  @override
  String activityDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count يومًا',
      few: '$count أيام',
      two: 'يومان',
      one: 'يوم واحد',
    );
    return '$_temp0';
  }

  @override
  String activityPagesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صفحة',
      few: '$count صفحات',
      two: 'صفحتان',
      one: 'صفحة واحدة',
    );
    return '$_temp0';
  }

  @override
  String activityOfTotal(String value, String total) {
    return '$value من $total';
  }

  @override
  String activityPerDay(String value) {
    return '$value يوميًا';
  }

  @override
  String activityPageNumber(String page) {
    return 'صفحة $page';
  }

  @override
  String get prayerTimesTitle => 'جدول الصلاة';

  @override
  String get prayerFajr => 'الفجر';

  @override
  String get prayerSunrise => 'الشروق';

  @override
  String get prayerDhuhr => 'الظهر';

  @override
  String get prayerAsr => 'العصر';

  @override
  String get prayerMaghrib => 'المغرب';

  @override
  String get prayerIsha => 'العشاء';

  @override
  String get prayerTimesNext => 'الصلاة القادمة';

  @override
  String prayerTimesIn(String duration) {
    return 'بعد $duration';
  }

  @override
  String prayerTimesHoursMinutes(String hours, String minutes) {
    return '$hours س $minutes د';
  }

  @override
  String prayerTimesMinutes(String minutes) {
    return '$minutes دقيقة';
  }

  @override
  String get prayerTimesToday => 'اليوم';

  @override
  String get prayerTimesMethod => 'طريقة الحساب';

  @override
  String get prayerAsrStandard => 'الجمهور (الشافعي والمالكي والحنبلي)';

  @override
  String get prayerAsrHanafi => 'الحنفي';

  @override
  String get prayerMethodMwl => 'رابطة العالم الإسلامي';

  @override
  String get prayerMethodEgyptian => 'الهيئة المصرية العامة للمساحة';

  @override
  String get prayerMethodUmmAlQura => 'أم القرى، مكة المكرمة';

  @override
  String get prayerMethodKarachi => 'جامعة العلوم الإسلامية، كراتشي';

  @override
  String get prayerMethodIsna => 'الجمعية الإسلامية لأمريكا الشمالية';

  @override
  String get prayerMethodGulf => 'منطقة الخليج';

  @override
  String get prayerMethodKuwait => 'الكويت';

  @override
  String get prayerMethodQatar => 'قطر';

  @override
  String get prayerMethodSingapore => 'سنغافورة';

  @override
  String get prayerMethodTurkey => 'تركيا (رئاسة الشؤون الدينية)';

  @override
  String get prayerTimesServiceOffBody =>
      'فعّل خدمة الموقع من إعدادات جهازك لحساب مواقيت الصلاة في مكانك.';

  @override
  String get prayerTimesPermissionBody =>
      'يحتاج جدول الصلاة إلى موقعك مرة واحدة لحساب مواقيت اليوم هنا. لا يُرسل شيء إلى أي مكان، فالحساب يجري على هذا الجهاز وحده.';

  @override
  String get prayerTimesPermissionDeniedBody =>
      'أُوقف الوصول إلى الموقع لهذا التطبيق. فعّله من الإعدادات لعرض مواقيت الصلاة في مكانك.';

  @override
  String get prayerTimesNote =>
      'تُحسب المواقيت على هذا الجهاز، وقد تختلف عن تقويم مسجدك ببضع دقائق.';

  @override
  String get prayerSetupTitle => 'كيف تُحسب مواقيت الصلاة؟';

  @override
  String get prayerSetupBody =>
      'اختر الطريقة التي يتبعها مسجدك. يمكنك تغييرها في أي وقت.';

  @override
  String get prayerSetupSuggested => 'مقترحة لمنطقتك';

  @override
  String get prayerSetupConfirm => 'عرض مواقيت الصلاة';

  @override
  String get prayerAsrHanafiHint => 'عصر متأخر، حين يصير ظل الشيء مثليه';

  @override
  String get prayerRegionMwl => 'أوروبا والشرق الأقصى وأجزاء من الأمريكتين';

  @override
  String get prayerRegionEgyptian => 'أفريقيا وسوريا والعراق ولبنان';

  @override
  String get prayerRegionUmmAlQura => 'السعودية واليمن';

  @override
  String get prayerRegionKarachi => 'باكستان والهند وبنغلاديش وأفغانستان';

  @override
  String get prayerRegionIsna => 'الولايات المتحدة وكندا';

  @override
  String get prayerRegionGulf => 'الإمارات وعُمان والبحرين';

  @override
  String get prayerRegionKuwait => 'الكويت';

  @override
  String get prayerRegionQatar => 'قطر';

  @override
  String get prayerRegionSingapore => 'سنغافورة وماليزيا وإندونيسيا';

  @override
  String get prayerRegionTurkey => 'تركيا والبلقان';

  @override
  String get prayerSettingsTitle => 'إعدادات الصلاة';

  @override
  String get prayerSettingsMadhab => 'المذهب الفقهي';

  @override
  String get prayerSettingsPreferences => 'التفضيلات';

  @override
  String get prayerNotifyTitle => 'تنبيهات الصلاة';

  @override
  String get prayerNotifyBody => 'تنبيه عند دخول وقت كل صلاة';

  @override
  String get prayerAutoLocationTitle => 'تحديد الموقع تلقائيًا';

  @override
  String get prayerAutoLocationBody => 'استخدام GPS لمواقيت أدق';

  @override
  String get prayerSettingsSave => 'حفظ الإعدادات';

  @override
  String prayerNotificationBody(String prayer) {
    return 'حان الآن وقت صلاة $prayer.';
  }

  @override
  String get prayerTimesWeek => 'هذا الأسبوع';

  @override
  String get prayerTimesMonth => 'هذا الشهر';

  @override
  String get prayerScheduleFilter => 'عرض الجدول لـ';

  @override
  String get prayerScheduleDay => 'التاريخ';

  @override
  String prayerIqamahAt(String time) {
    return 'الإقامة $time';
  }

  @override
  String prayerIqamahIn(String duration) {
    return 'الإقامة بعد $duration';
  }

  @override
  String get prayerVoiceTitle => 'صوت الأذان';

  @override
  String get prayerVoiceMakkah => 'مكة المكرمة · المسجد الحرام';

  @override
  String get prayerVoiceMadinah => 'المدينة المنورة · المسجد النبوي';

  @override
  String get prayerVoicePreview => 'تشغيل مقطع';

  @override
  String get prayerVoiceStop => 'إيقاف';

  @override
  String get prayerVoiceMissing => 'صوت هذا المؤذن غير موجود في التطبيق بعد.';

  @override
  String get prayerAlertsTitle => 'طريقة التنبيه';

  @override
  String get prayerAlertsHint => 'نفس الطريقة للصلوات الخمس.';

  @override
  String get prayerAlertAdhan => 'صوت الأذان';

  @override
  String get prayerAlertVibrate => 'اهتزاز فقط';

  @override
  String prayerChannelAdhan(String voice) {
    return 'الأذان · $voice';
  }

  @override
  String get prayerChannelVibrate => 'مواقيت الصلاة · اهتزاز';

  @override
  String get prayerVoiceHargeisa => 'هرجيسا · مسجد علي مطان';

  @override
  String get prayerVoiceSyria => 'صباح فخري · سوريا';

  @override
  String get prayerVoiceAaqib => 'عاقب عزيز';

  @override
  String get prayerVoiceArkani => 'إبراهيم الأركاني';

  @override
  String get prayerVoiceQatami => 'ناصر القطامي';

  @override
  String get prayerVoiceKhatba => 'صهيب خطبا';

  @override
  String get prayerVoiceChebae => 'مالك شيبة';

  @override
  String get prayerStyleHijazi => 'مكي';

  @override
  String get prayerStyleMadani => 'مدني';

  @override
  String get prayerStyleGulf => 'خليجي';

  @override
  String get prayerStyleLevantine => 'شامي';

  @override
  String get prayerStyleOther => 'أخرى';

  @override
  String get prayerFajrVoiceTitle => 'أذان الفجر';

  @override
  String get prayerFajrVoiceHint =>
      'يُرفع لصلاة الفجر دائمًا أذانها الخاص، وفيه «الصلاة خير من النوم».';

  @override
  String get prayerFajrSame => 'نفس صوت باقي الصلوات';

  @override
  String get prayerSectionCalculation => 'الحساب';

  @override
  String get prayerSectionAadhan => 'الأذان';

  @override
  String get prayerSectionLocation => 'الموقع';

  @override
  String get prayerVoiceUse => 'اختر هذا الصوت';

  @override
  String get prayerVoiceTapToHear => 'اضغط على صوت لسماعه';

  @override
  String get prayerAsrStandardShort => 'الجمهور';

  @override
  String get prayerMaqamTitle => 'المقام';

  @override
  String get prayerColumnAdhan => 'الأذان';

  @override
  String get prayerColumnIqamah => 'الإقامة';

  @override
  String get prayerAlertOff => 'متوقف';

  @override
  String get prayerModeSilent => 'صامت';

  @override
  String get prayerModeVibrate => 'اهتزاز فقط';

  @override
  String get prayerModeSound => 'صوت فقط';

  @override
  String get prayerModeSoundVibrate => 'صوت واهتزاز';

  @override
  String get prayerStopAdhan => 'إيقاف الأذان';

  @override
  String get prayerStopAdhanHint =>
      'لإيقاف الأذان: اضغط على الإشعار، أو على «إيقاف الأذان»، أو على أحد زرّي الصوت. ويُسمع بمستوى صوت المنبّه، حتى في وضع الاهتزاز أو الصامت.';

  @override
  String get prayerExactTitle => 'الأذان في وقته تمامًا';

  @override
  String get prayerExactBody =>
      'قد يؤخّر أندرويد الأذان حتى ساعة. لسماعه في وقته، فعّل «المنبّهات والتذكيرات» لهذا التطبيق في الصفحة التالية.';

  @override
  String get prayerBlockedTitle => 'الأذان محظور على هذا الهاتف';

  @override
  String get prayerBlockedBody =>
      'الهاتف يمنع إشعارات هذا التطبيق، فلا يمكن تشغيل الأذان.';

  @override
  String get prayerOffTitle => 'الأذان متوقف';

  @override
  String get prayerOffBody => 'لن يصلك تنبيه لأي صلاة.';

  @override
  String get prayerAlertsTurnOn => 'تشغيل';

  @override
  String get prayerMethodAll => 'كل الطرق';

  @override
  String get prayerSegAdhan => 'أذان';

  @override
  String get prayerSegSound => 'نغمة';

  @override
  String get prayerSegVibrate => 'اهتزاز';

  @override
  String get prayerSegSilent => 'صامت';

  @override
  String get settingsSectionAdvanced => 'متقدم';

  @override
  String get advancedOptionsTitle => 'الخيارات المتقدمة';

  @override
  String get advancedOptionsSubtitle => 'نسخ بياناتك احتياطيًا واستعادتها';

  @override
  String get backupSectionTitle => 'النسخ الاحتياطي';

  @override
  String get backupExportTitle => 'تصدير';

  @override
  String get backupExportSubtitle =>
      'حفظ العلامات والملاحظات والوسوم والجلسات والتسبيح وغيرها في ملف نسخة احتياطية';

  @override
  String get backupExportCsvTitle => 'تصدير كجدول بيانات';

  @override
  String get backupExportCsvSubtitle => 'حفظ العلامات كجدول بيانات (تصدير فقط)';

  @override
  String get backupImportTitle => 'استيراد';

  @override
  String get backupImportSubtitle => 'استعادة بياناتك من ملف نسخة احتياطية';

  @override
  String backupExported(String path) {
    return 'تم تصدير البيانات إلى $path';
  }

  @override
  String get backupExportError => 'حدث خطأ أثناء تصدير البيانات';

  @override
  String backupImportConfirm(int bookmarks, int tags) {
    return 'إذا استوردت هذا الملف، فسيستبدل جميع علاماتك بـ $bookmarks علامة و$tags وسم. هل تريد الاستيراد؟';
  }

  @override
  String get backupImportAction => 'استيراد';

  @override
  String get backupImportInvalid =>
      'ملف النسخة الاحتياطية غير صالح (أو تعذّرت قراءته).';

  @override
  String get backupImportPermission =>
      'تعذّرت قراءة ملف النسخة الاحتياطية بسبب خطأ في الأذونات.';

  @override
  String get backupImportDone => 'تم الاستيراد';

  @override
  String get backupImportConfirmExtras =>
      'وسيستبدل أيضًا ملاحظاتك، ووسوم الآيات والأحاديث، وعلامات الأحاديث، وجلسات القراءة، والتسبيح، وملاحظات التقويم، وحصن المسلم، وسجل النشاط بما في هذا الملف.';

  @override
  String get backupImportRestart =>
      'تم الاستيراد. سيُغلق التطبيق الآن، فافتحه مرة أخرى لترى كل بياناتك المستعادة.';
}
