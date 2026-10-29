# Sida Quran for Android u xiro bogagga shaashad kasta (technique-ka oo dhammaystiran)

Ilaha: koodhka `quran/quran_android` (`QuranScreenInfo.kt`, `DefaultPageSizeCalculator.kt`,
`QuranFileUtils.kt`, `QuranImagePageLayout.kt`, `HighlightingImageView.java`) iyo
URL-yada ku jira APK-ga la soo saaray telefoonka. Wixii ka baxsan taas waa qiyaas, waana la calaamadeeyay.

## 1. Fikradda guud

Telefoon kasta waxay muujisaa **isla bog Mushaf ah (15 sadar, isla kala jaris)**. Qaabku waa seddex qaybood:

1. **Bog kasta waa sawir go'an** oo kala jarista sadarrada ku jirto. Sidaa darteed aayadaha marna ma kala bixiyaan.
2. **Waxaa jira dhawr ballac oo hore loo sameeyay** (tallaabo kasta wuxuu leeyahay sawirro u gaar ah).
   Telefoon walba waxay soo dejisaa kan ugu dhow shaashaddeeda.
3. **Sawirka waa la ballaadhiyaa si uu u buuxiyo ballaca shaashadda**, dhererkuna wuxuu raacaa saamiga sawirka
   (`adjustViewBounds`). Waa lagu xiraa, marna lama dheerayn.

Aayadda la taabto ama la iftiimiyo waxaa lagu helaa **database coordinate-yo ah** oo ballac kasta leeyahay.

## 2. Doorashada ballaca (koodh dhab ah)

Waxay qaadataa **dhinaca shaashadda ugu dheer** (`max(x, y)`, sidaa darteed wareeg ma beddelo doorashada):

| Dhinaca ugu dheer (px) | Ballaca la soo dejiyo |
|---|---|
| ≤ 320 | 320 |
| ≤ 480 | 480 |
| ≤ 800 | 800 |
| ≤ 1280 | 1024 |
| ka weyn | 1260 |

`1920` waa mid gaar ah oo la xoojin karo (override), ma aha caadi. Shaashadda ka weyn **960 px** waxay
shidaa `isDualPageMode` (laba bog hal mar, tablet).

## 3. Sida loo soo dejiyo

- Server-ku (`files.quran.app`, BunnyCDN) wuxuu leeyahay zip ballac kasta:
  `https://files.quran.app/hafs/madani/zips/images_<ballac>.zip` (800 ≈ 48 MB, 1024 ≈ 63 MB, 1260 ≈ 81 MB, 1920 ≈ 125 MB).
  Bog keliya waxaa sidoo kale laga soo dejin karaa `…/width_<ballac>/<fayl>`.
- Zip-ka waa la furaa, kadibna zip-ka waa la tirtiraa. Haddii laga dhaafo ama la jebiyo, bog kasta waa la soo dejin karaa si gaar ah, hal dib-isku-day ayaa la sameeyaa.
- Folder kasta wuxuu u gaar yahay ballac: `…/width_<ballac>/`. Faylka version-ka ayaa lagu hubiyaa si patch-yada loogu dabaqo (`patches/v<N>`).
- Memory: sawirka waxaa lagu decode-gareeyaa **`ALPHA_8`** (hal byte pixel kasta, madow-cad oo kaliya). Midabka waxaa leh theme-ka, sidaa darteed dark mode iyo midabka bogga waa la beddeli karaa sawir cusub la'aan.

## 4. Sida loo muujiyo (xiritaanka)

```text
ImageView(adjustViewBounds = true, width = match_parent)
  -> sawirku wuxuu ballaca buuxiyaa
  -> dhererku = ballac / saamiga sawirka
  -> haddii dhererku ka weyn yahay shaashadda: scroll (landscape) ama bog oo dhan (portrait)
```

Lama dheerayn, lama cufin. Waxa kaliya ee isbeddela waa **cabbirka isku mid ah ee sawirka**.

## 5. Aayadaha (highlight, taabasho)

- Database-ka `ayahinfo_<ballac>.db` wuxuu leeyahay sanduuq (min/max x,y) bog kasta, sadar kasta iyo aayad kasta, **ballac kasta u gaar**.
- Marka la sawirayo highlight-ka, sanduuqyadaas waxaa lagu dhex dhigaa `imageMatrix` ee sawirka.
  Matrix-kaas ayaa dib u cabbiraya meesha, sidaa darteed highlight-ku wuu raacaa sawirka xitaa haddii la weyneeyay.
- Taabashada (`onSingleTapUp`, `onLongPress`) waxaa la u beddelaa meel sawirka ku taal, kadibna waxaa lagu raadiyaa sanduuqyada.

Sababta labada qaybood u kala maqnaan karin: sanduuqyada ayaa lagu xisaabiyay isla ballaca sawirka.
Haddii database-ka iyo sawirka ay ka kala yimaadaan ballacyo kala duwan, highlight-ku wuu lunayaa.

## 6. Qaabka aan ka qaadan karno (Flutter)

Fikradda ugu fudud ee la qaadan karo `quran_app`-kaaga:

```dart
/// Ballaca la soo dejiyo, sida Quran for Android.
int widthBucketFor(Size physicalDisplay) {
  final longest = math.max(physicalDisplay.width, physicalDisplay.height);
  if (longest <= 320) return 320;
  if (longest <= 480) return 480;
  if (longest <= 800) return 800;
  if (longest <= 1280) return 1024;
  return 1260;
}
```

Fit-ka waa kuwii kuu jiray: `fitPageRect` (`lib/features/quran/presentation/page_fit.dart`) wuxuu horeyba u sameeyaa `min(boxW/pageW, boxH/pageH)`.

### Waxa isbeddelaya haddii aad taas qaadato

| Qaybta | Hadda (`quran_app`) | Hab-cusub |
|---|---|---|
| Ballaca | 768–1440, u kor-qaadan 64, server-ku mar kasta dib u sawiro | 5 tallaabo go'an |
| Server | Dib u sawiraa codsi kasta | Sawirro hore loo sameeyay, CDN fudud |
| Kaydinta | PNG bog kasta oo la soo dejiyay | Zip ballac kasta, mar keliya, kadibna offline |
| Highlight | JSON ereyo ah oo server-ku soo celiyo | `ayahinfo_<ballac>` hore loo diyaariyay |
| Qaabka bogga | Wuu kala duwan yahay (0.396–0.618) | Isku mid, sidaa darteed index 604 qaab looma baahna |

Faa'iido: server fudud (fayl static), degdeg, offline buuxa, kala jaris isku mid ah. Khasaare: qoraalka
waa la ballaadhiyaa ama la yareeyaa (ma aha ballaca saxda ah ee shaashadda), tallaabo kastana waxay u baahan tahay sawirro iyo database u gaar ah.

## 7. Waxa aan hubin

- Qaabka saxda ah ee `ayahinfo_<ballac>.db` (magacyada tiirarka) ma aan akhriyin; waxaa kaliya la xaqiijiyay in ballac kasta uu leeyahay mid u gaar ah.
- Lama baarin koodhka laba-bogga (`TabletView`) oo dhan.
- Ma aanan hubin lahaanshaha (licence) sawirrada iyo xogta aayadaha. Hubi sharciga `quran/quran_android` iyo `files.quran.app` ka hor intaadan u isticmaalin app-kaaga.
