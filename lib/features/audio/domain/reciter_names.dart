import '../../../l10n/app_localizations.dart';

/// [name] — a reciter's or Tafsiir Sheikh's catalog name, as `Reciter.name`
/// and `TafsirReciter.name` carry it — in the language the app is showing.
///
/// Arabic gets the Sheikh's own spelling; every other language, and any name
/// not listed, keeps the catalog name. The catalog name stays the identity
/// (ids, folders, saved choices); this only changes what is displayed, so it
/// follows a language change at once.
String reciterDisplayName(String name, AppLocalizations l10n) =>
    l10n.localeName == 'ar' ? (_arabicOf(name) ?? name) : name;

/// Every name that can be shown for [name] — the catalog one and, if there is
/// one, the Arabic — so a search finds a reciter in either script.
Iterable<String> reciterSearchNames(String name) sync* {
  yield name;
  final arabic = _arabicOf(name);
  if (arabic != null) yield arabic;
}

/// Arabic spellings given by the server's audio catalog, by catalog name —
/// set with `AudioCatalog.current`, and read before the ones below, so a
/// reciter added from the server has his and a spelling can be corrected.
Map<String, String> catalogArabicNames = const {};

String? _arabicOf(String name) =>
    catalogArabicNames[name] ?? _arabicNames[name];

const Map<String, String> _arabicNames = {
  // EveryAyahReciters
  'Abdul Basit Abdul Samad': 'عبد الباسط عبد الصمد',
  'Abdullah Basfar': 'عبد الله بصفر',
  'Abdullah Matroud': 'عبد الله مطرود',
  'Abdurrahmaan As-Sudais': 'عبد الرحمن السديس',
  'Abu Bakr Ash-Shaatree': 'أبو بكر الشاطري',
  'Ahmed ibn Ali Al-Ajamy': 'أحمد بن علي العجمي',
  'Ahmed Neana': 'أحمد نعينع',
  'Akram AlAlaqimy': 'أكرم العلاقمي',
  'Ali Al-Hudhaify': 'علي الحذيفي',
  'Ali Hajjaj Al-Suesy': 'علي حجاج السويسي',
  'Ali Jaber': 'علي جابر',
  'Ayman Sowaid': 'أيمن سويد',
  'Aziz Alili': 'عزيز العليلي',
  'Fares Abbad': 'فارس عباد',
  'Hani Rifai': 'هاني الرفاعي',
  'Ibrahim Akhdar': 'إبراهيم الأخضر',
  'Karim Mansoori': 'كريم منصوري',
  'Khaalid Abdullaah Al-Qahtaanee': 'خالد عبد الله القحطاني',
  'Khalefa Al-Tunaiji': 'خليفة الطنيجي',
  'Maher Al Muaiqly': 'ماهر المعيقلي',
  'Mahmoud Ali Al-Banna': 'محمود علي البنا',
  'Mahmoud Khalil Al-Husary': 'محمود خليل الحصري',
  'Mishary Rashid Alafasy': 'مشاري راشد العفاسي',
  'Mohammad Al-Tablaway': 'محمد الطبلاوي',
  'Muhammad AbdulKareem': 'محمد عبد الكريم',
  'Muhammad Ayyoub': 'محمد أيوب',
  'Muhammad Jibreel': 'محمد جبريل',
  'Minshawi Mujawwad': 'المنشاوي مجود',
  'Muhsin Al-Qasim': 'محسن القاسم',
  'Mustafa Ismail': 'مصطفى إسماعيل',
  "Nabil Rifa'i": 'نبيل الرفاعي',
  'Nasser Alqatami': 'ناصر القطامي',
  'Parhizgar': 'شهريار برهيزكار',
  'Saad Al-Ghamdi': 'سعد الغامدي',
  'Sahl Yassin': 'سهل ياسين',
  'Salaah AbdulRahman Bukhatir': 'صلاح عبد الرحمن بوخاطر',
  'Salah Al-Budair': 'صلاح البدير',
  'Saood Ash-Shuraym': 'سعود الشريم',
  'Yaser Salamah': 'ياسر سلامة',
  'Yasser Ad-Dussary': 'ياسر الدوسري',
  // GaplessReciters
  'Abdullah Awad Al-Juhany': 'عبد الله عواد الجهني',
  'Abdulaziz Az-Zahrani': 'عبد العزيز الزهراني',
  'Abdur-Rashid Sufi': 'عبد الرشيد صوفي',
  'Minshawi Murattal': 'المنشاوي مرتل',
  'Badr Al-Turki': 'بدر التركي',
  "Tawfeeq As-Sawa'igh": 'توفيق الصايغ',
  'Alijon Qari': 'علي جان قاري',
  'Ahmad Tahoun': 'أحمد طاهون',
  'Raad Al-Kurdi': 'رعد محمد الكردي',
  'Abdulrahman Al-Shahat': 'عبد الرحمن الشحات',
  'Bandar Baleela': 'بندر بليلة',
  'Farman Shawani': 'فرمان شواني',
  'Peshawa Al-Kurdi': 'بيشوا قادر الكردي',
  // Tafsiir Shuyuukh
  'Sheekh Abdiqani Cayni': 'الشيخ عبد الغني عيني',
  'Sheekh Mohamed Dirir': 'الشيخ محمد ديرير',
  'Sheekh Umar Faruq': 'الشيخ عمر فاروق',
  'Sheekh Hassan Gaab': 'الشيخ حسن غاب',
  'Sheekh Mohamed Abdi Umal': 'الشيخ محمد عبدي أومال',
  'Sheekh Mohamed Moallim Hassan': 'الشيخ محمد معلم حسن',
  'Sheekh Nuur Ali Jama': 'الشيخ نور علي جامع',
  'Sh. Dr. Ali Mohamed Salah': 'الشيخ الدكتور علي محمد صالح',
};
