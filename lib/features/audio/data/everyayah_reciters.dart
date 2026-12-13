import '../domain/reciter.dart';
import 'audio_catalog.dart';

/// Reciter catalog served from EveryAyah.com's `/data/` folder — the app's
/// default (and, for now, only) source of ayah-by-ayah recitation audio.
///
/// Each [Reciter.baseUrl] is that reciter's own subfolder under
/// [dataBaseUrl]; appending a zero-padded `SSSAAA.mp3` filename (surah then
/// ayah number, three digits each) to it is what EveryAyah expects for a
/// single-ayah file. Every entry here is gapped by construction — EveryAyah
/// only hosts one file per ayah — so [Reciter.isGapless] is always false.
///
/// One entry per reciter: where EveryAyah hosts more than one recording of
/// the same person (different recitation styles, at different bitrates),
/// only their highest-bitrate recording is listed — e.g. Abdul Basit Abdul
/// Samad's Mujawwad recording (128kbps) is dropped in favour of his
/// Murattal one (192kbps). A reciter whose name once carried a style
/// qualifier for this reason (`(Murattal)`, `(Mujawwad)`, ...) no longer
/// does, once they are the only entry left under that name.
///
/// [all] is ordered A-Z by [Reciter.name] for display, and [Reciter.id] is
/// exactly that position (the first entry is 1, the last is [all]'s
/// length) — deliberately, so a glance at either tells you the other.
///
/// [Reciter.id] is also reused as this device's on-disk download folder
/// name (see `reciterAudioDirectory`) and in [AppSettings]'s saved "last
/// reciter", so inserting, removing, or renaming an entry in a way that
/// shifts anyone's alphabetical position changes their id too — which
/// would orphan an already-downloaded reciter's files, or silently switch
/// a device's saved "last reciter" to a different one, on any install that
/// already has one. Harmless before this catalog ever ships downloaded
/// audio to a real device; something to check again the moment it does.
class EveryAyahReciters {
  const EveryAyahReciters._();

  static const String dataBaseUrl = 'https://everyayah.com/data/';

  /// The gapped reciters on offer: [bundled], plus any the server's audio
  /// catalog adds or hides (see `AudioCatalog`).
  static List<Reciter> get all => AudioCatalog.current.gapped;

  /// The reciters this build ships with — the catalog's offline fallback.
  static const List<Reciter> bundled = [
    Reciter(
      id: 1,
      name: 'Abdul Basit Abdul Samad',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Abdul_Basit_Murattal_192kbps/',
      isGapless: false,
      hasGaplessAlternative: true,
    ),
    Reciter(
      id: 2,
      name: 'Abdullah Basfar',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Abdullah_Basfar_192kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 3,
      name: 'Abdullah Matroud',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Abdullah_Matroud_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 4,
      name: 'Abdurrahmaan As-Sudais',
      baseUrl:
          '${EveryAyahReciters.dataBaseUrl}Abdurrahmaan_As-Sudais_192kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 5,
      name: 'Abu Bakr Ash-Shaatree',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Abu_Bakr_Ash-Shaatree_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 6,
      name: 'Ahmed ibn Ali Al-Ajamy',
      baseUrl:
          '${EveryAyahReciters.dataBaseUrl}Ahmed_ibn_Ali_al-Ajamy_128kbps_ketaballah.net/',
      isGapless: false,
    ),
    Reciter(
      id: 7,
      name: 'Ahmed Neana',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Ahmed_Neana_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 8,
      name: 'Akram AlAlaqimy',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Akram_AlAlaqimy_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 9,
      name: 'Ali Al-Hudhaify',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Hudhaify_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 10,
      name: 'Ali Hajjaj Al-Suesy',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Ali_Hajjaj_AlSuesy_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 11,
      name: 'Ali Jaber',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Ali_Jaber_64kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 12,
      name: 'Ayman Sowaid',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Ayman_Sowaid_64kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 13,
      name: 'Aziz Alili',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}aziz_alili_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 14,
      name: 'Fares Abbad',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Fares_Abbad_64kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 15,
      name: 'Hani Rifai',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Hani_Rifai_192kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 16,
      name: 'Ibrahim Akhdar',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Ibrahim_Akhdar_32kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 17,
      name: 'Karim Mansoori',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Karim_Mansoori_40kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 18,
      name: 'Khaalid Abdullaah Al-Qahtaanee',
      baseUrl:
          '${EveryAyahReciters.dataBaseUrl}Khaalid_Abdullaah_al-Qahtaanee_192kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 19,
      name: 'Khalefa Al-Tunaiji',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}khalefa_al_tunaiji_64kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 20,
      name: 'Maher Al Muaiqly',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}MaherAlMuaiqly128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 21,
      name: 'Mahmoud Ali Al-Banna',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}mahmoud_ali_al_banna_32kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 22,
      name: 'Mahmoud Khalil Al-Husary',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Husary_128kbps/',
      isGapless: false,
      hasGaplessAlternative: true,
    ),
    Reciter(
      id: 23,
      name: 'Mishary Rashid Alafasy',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Alafasy_128kbps/',
      isGapless: false,
      hasGaplessAlternative: true,
    ),
    Reciter(
      id: 24,
      name: 'Mohammad Al-Tablaway',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Mohammad_al_Tablaway_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 25,
      name: 'Muhammad AbdulKareem',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Muhammad_AbdulKareem_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 26,
      name: 'Muhammad Ayyoub',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Muhammad_Ayyoub_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 27,
      name: 'Muhammad Jibreel',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Muhammad_Jibreel_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 28,
      name: 'Minshawi Mujawwad',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Minshawy_Mujawwad_192kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 29,
      name: 'Muhsin Al-Qasim',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Muhsin_Al_Qasim_192kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 30,
      name: 'Mustafa Ismail',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Mustafa_Ismail_48kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 31,
      name: "Nabil Rifa'i",
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Nabil_Rifa3i_48kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 32,
      name: 'Nasser Alqatami',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Nasser_Alqatami_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 33,
      name: 'Parhizgar',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Parhizgar_48kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 34,
      name: 'Saad Al-Ghamdi',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Ghamadi_40kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 35,
      name: 'Sahl Yassin',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Sahl_Yassin_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 36,
      name: 'Salaah AbdulRahman Bukhatir',
      baseUrl:
          '${EveryAyahReciters.dataBaseUrl}Salaah_AbdulRahman_Bukhatir_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 37,
      name: 'Salah Al-Budair',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Salah_Al_Budair_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 38,
      name: 'Saood Ash-Shuraym',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Saood_ash-Shuraym_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 39,
      name: 'Yaser Salamah',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Yaser_Salamah_128kbps/',
      isGapless: false,
    ),
    Reciter(
      id: 40,
      name: 'Yasser Ad-Dussary',
      baseUrl: '${EveryAyahReciters.dataBaseUrl}Yasser_Ad-Dussary_128kbps/',
      isGapless: false,
    ),
  ];
}
