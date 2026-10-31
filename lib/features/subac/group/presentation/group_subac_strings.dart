import 'package:flutter/widgets.dart';

import '../group_subac_rooms_client.dart';

/// Group Subac's UI text in English, Somali and Arabic.
///
/// Kept here rather than in the ARB files only while those carry another
/// piece of work in progress: move these into `app_*.arb` once that lands.
class GroupSubacStrings {
  final String _lang;

  const GroupSubacStrings._(this._lang);

  static GroupSubacStrings of(BuildContext context) => GroupSubacStrings._(
    Localizations.maybeLocaleOf(context)?.languageCode ?? 'en',
  );

  String _t(String en, String so, String ar) => switch (_lang) {
    'so' => so,
    'ar' => ar,
    _ => en,
  };

  String get title => _t('Subac together', 'Subac wadajir', 'السُّبع جماعةً');
  String get yourName => _t('Your name', 'Magacaaga', 'اسمك');
  String get nameNeeded => _t(
    'Enter your name first.',
    'Marka hore magacaaga geli.',
    'أدخل اسمك أولًا.',
  );
  String get code => _t('Code', 'Code-ka', 'الرمز');
  String get join => _t('Join', 'Gal', 'انضم');
  String get joining => _t('Joining…', 'Waa la galayaa…', 'جارٍ الانضمام…');

  String error(GroupSubacRoomsError error) => switch (error) {
    GroupSubacRoomsError.notFound => _t(
      'No session has that code.',
      'Ma jiro Subac code-kaas leh.',
      'لا توجد جلسة بهذا الرمز.',
    ),
    GroupSubacRoomsError.full => _t(
      'That session is full (${GroupSubacRoomsClient.maxMembers} people).',
      'Subac-kaas wuu buuxaa (${GroupSubacRoomsClient.maxMembers} qof).',
      'الجلسة ممتلئة (${GroupSubacRoomsClient.maxMembers} أشخاص).',
    ),
    GroupSubacRoomsError.offline => _t(
      'Could not reach the server. Check your connection.',
      'Server-ka lama gaarin. Hubi internet-kaaga.',
      'تعذّر الوصول إلى الخادم. تحقّق من اتصالك.',
    ),
    GroupSubacRoomsError.server => _t(
      'Something went wrong on the server. Try again.',
      'Server-ka ayaa khalad ka dhacay. Isku day mar kale.',
      'حدث خطأ في الخادم. حاول مرة أخرى.',
    ),
  };

  String get creating => _t(
    'Creating the room…',
    'Qolka waa la samaynayaa…',
    'جارٍ إنشاء الغرفة…',
  );
  String get connecting => _t(
    'Joining the call…',
    'Wicitaanka waa la galayaa…',
    'جارٍ الانضمام إلى المكالمة…',
  );
  String get callFailed => _t(
    'Could not join the call. Try again.',
    'Wicitaanka lama gelin. Isku day mar kale.',
    'تعذّر الانضمام إلى المكالمة. حاول مرة أخرى.',
  );

  String get shareCode => _t(
    'Share this code so others can join',
    'La wadaag code-kan si dadku u soo galaan',
    'شارك هذا الرمز لينضمّ الآخرون',
  );
  String get copy => _t('Copy', 'Koobi', 'نسخ');
  String get copied =>
      _t('Code copied', 'Code-ka waa la koobiyay', 'نُسخ الرمز');
  String get share => _t('Share', 'Wadaag', 'مشاركة');
  String shareText(String code) => _t(
    'Join my Subac in the Quran app with code $code',
    "Igu soo biir Subac-ka app-ka Qur'aanka, code: $code",
    'انضم إلى سُبعي في تطبيق القرآن بالرمز $code',
  );

  String members(int n, int capacity) => _t(
    'People ($n/$capacity)',
    'Dadka ($n/$capacity)',
    'المشاركون ($n/$capacity)',
  );
  String get aloneHint => _t(
    'Just you and the reciter, taking turns.',
    'Adiga iyo qaariga oo kaliya, idinkoo isku beddelaya.',
    'أنت والقارئ وحدكما، بالتناوب.',
  );
  String togetherHint(int n) => _t(
    'A room for $n people in different places, hearing one another.',
    'Qol $n qof ah oo meelo kala duwan jooga, isna maqlaya.',
    'غرفة لـ$n أشخاص في أماكن مختلفة، يسمع بعضهم بعضًا.',
  );
  String get next => _t('Continue', 'Sii wad', 'متابعة');
  String get haveCode =>
      _t('Have a code? Join', 'Code ma haysaa? Gal', 'لديك رمز؟ انضم');
  String get createRoom => _t('Create a room', 'Samee qol', 'أنشئ غرفة');
  String get byJuz => _t('Juz', 'Juz', 'الجزء');
  String get bySurah => _t('Surah', 'Suurad', 'السورة');
  String get from => _t('From', 'Laga bilaabo', 'من');
  String get to => _t('To', 'Ilaa', 'إلى');
  String get howMany => _t('How many people', 'Immisa qof', 'عدد المشاركين');
  String people(int n) => _t('$n people', '$n qof', '$n أشخاص');
  String get host => _t('Host', 'Host', 'المضيف');
  String get you => _t('you', 'adiga', 'أنت');
  String get start => _t('Start', 'Bilow', 'ابدأ');
  String get needTwo => _t(
    'Waiting for at least one more person.',
    'Waxaa la sugayaa ugu yaraan hal qof oo kale.',
    'بانتظار شخص آخر على الأقل.',
  );
  String get waitingForHost => _t(
    'Waiting for the host to start.',
    'Waxaa la sugayaa in host-ku bilaabo.',
    'بانتظار أن يبدأ المضيف.',
  );

  String get yourTurn => _t('Your turn', 'Turn-kaaga', 'دورك');
  String turnOf(String name) =>
      _t("$name's turn", 'Turn-ka $name', 'دور $name');
  String ayah(String surah, int ayah) =>
      _t('$surah, ayah $ayah', '$surah, aayadda $ayah', '$surah، الآية $ayah');
  String get done => _t('Done', 'Dhammeeyay', 'انتهيت');
  String get listening =>
      _t('Listening…', 'Waa la dhageysanayaa…', 'جارٍ الاستماع…');
  String get sayAgain => _t('Say it again', 'Mar kale dheh', 'أعِدها مرة أخرى');
  String get openMushaf => _t('Open the Mushaf', 'Fur Mushafka', 'افتح المصحف');
  String get skip => _t('Skip', 'Ka bood', 'تخطَّ');
  String get micOn => _t('Mute microphone', 'Xidh mic-ka', 'أغلق الميكروفون');
  String get micOff => _t('Unmute microphone', 'Fur mic-ka', 'افتح الميكروفون');

  String get finished => _t('Finished', 'Waa la dhammeeyay', 'انتهت الجلسة');
  String summary(int good, int fixed, int hinted) => _t(
    '$good right · $fixed fixed · $hinted needed a hint',
    '$good sax · $fixed la saxay · $hinted hint u baahday',
    '$good صحيحة · $fixed صُحّحت · $hinted احتاجت تلميحًا',
  );
  String get close => _t('Close', 'Xidh', 'إغلاق');

  String get leaveTitle =>
      _t('Leave the session?', 'Ka bax Subac-ka?', 'مغادرة الجلسة؟');
  String get leaveBody => _t(
    'The others carry on without you.',
    "Kuwa kale way sii wadayaan adiga la'aan.",
    'سيكمل الآخرون دونك.',
  );
  String get leave => _t('Leave', 'Ka bax', 'مغادرة');
  String get stop => _t('Stop Subac', 'Jooji Subac-ka', 'أوقف السُّبع');
  String get stopTitle =>
      _t('Stop the Subac?', 'Ma joojinaysaa Subac-ka?', 'إيقاف السُّبع؟');
  String get stopBody => _t(
    'It ends for everyone in the room.',
    'Qof kasta oo qolka ku jira wuu u dhammaanayaa.',
    'ينتهي لكل من في الغرفة.',
  );
  String get leaveTwoBody => _t(
    'With fewer than two left, the Subac ends for the other too.',
    'Haddii laba qof ka yaraadaan, Subac-ku qofka kalena wuu u dhammaanayaa.',
    'إذا بقي أقل من اثنين، ينتهي السُّبع للآخر أيضًا.',
  );
  String get stay => _t('Stay', 'Joog', 'البقاء');
}
