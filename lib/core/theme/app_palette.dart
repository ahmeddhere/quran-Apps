import 'package:flutter/material.dart';

/// The raw brand palette — the only file in the app that spells out a hex
/// value for the interface. Everything else resolves a *role* from the theme
/// ([ColorScheme], [AppColors], `MushafColors`, `ReaderChromeColors`,
/// `HadithReaderColors`), and every one of those roles is drawn from here.
///
/// ## Direction: navy and cream paper
///
/// One brand colour — navy `#010736` — and a warm cream paper `#FDF6E7`.
/// The navy is the frame of every screen (status bar, app bar, the ground
/// behind the content) and the colour of every action (buttons, switches,
/// the selected destination). The paper is the content: the sheet each
/// screen's body sits on and every reading page, with cards, menus and
/// dialogs one step lighter so they lift off it. Between them, one slate
/// for secondary text, warm parchment steps for quiet fills, one hairline —
/// all tuned to the paper, so nothing reads as a cold blue-grey on cream.
///
/// No second accent. Gold, green and brown are gone: when every button,
/// chip and selected state is the same navy, the interface reads as one
/// product rather than a set of features each choosing its own colour.
/// Red is kept for errors only.
///
/// Dark mode keeps the navy as the brand ground and lifts the content one
/// step into deeper navies rather than switching to greys.
///
/// Every foreground below has been measured against every ground it is
/// painted on; `test/theme_contrast_test.dart` keeps it that way.
///
/// Widgets never import this file — only the theme layer does.
class AppPalette {
  const AppPalette._();

  /// The brand. Frame, app bars, and every action in the light theme.
  static const Color navy = Color(0xFF010736);

  // ── Light ──────────────────────────────────────────────────────────────

  /// Ink on navy: titles and glyphs on the frame and on filled actions.
  static const Color white = Color(0xFFFFFFFF);

  /// The paper every screen's content sits on — the body sheet and every
  /// reading page (Mushaf, Hadith, Fiqh, Adkar).
  static const Color paper = Color(0xFFFDF6E7);

  /// One step lighter than [paper]: cards, menus, dialogs, the reader's
  /// floating capsules — raised off the page by tone, not by a shadow.
  static const Color paperRaised = Color(0xFFFFFBF3);

  /// Quiet fills on paper — fields, chips, a pressed row — lightest first.
  /// Parchment steps of the paper's own hue rather than blue-grey mists.
  static const Color mistLow = Color(0xFFF9F0DD);
  static const Color mist = Color(0xFFF5EAD3);
  static const Color mistHigh = Color(0xFFEFE2C7);
  static const Color mistHighest = Color(0xFFE8D9BA);

  /// The navy's own tint laid on paper: a selected row, an accent tile, a
  /// selected chip.
  static const Color navyTint = Color(0xFFE7E2DA);

  /// Text: navy-black body ink and slate for every secondary line — the
  /// slate deepened a step so it still clears 4.5:1 on the deepest
  /// parchment fill.
  static const Color ink = Color(0xFF11153A);
  static const Color slate = Color(0xFF53566F);

  /// Control borders, and the hairline between rows (~1.5:1 on paper — the
  /// faintest rule that still reads as one). Warm, to sit in the paper.
  static const Color outline = Color(0xFF878170);
  static const Color hairline = Color(0xFFD6C8AA);

  static const Color error = Color(0xFFB71C1C);
  static const Color errorContainer = Color(0xFFFBE4E4);
  static const Color onErrorContainer = Color(0xFF5C0F0F);

  /// Status colours, kept for the few places that report a status (a
  /// finished download, low storage). Muted so they never compete with navy.
  static const Color success = Color(0xFF1F6B45);
  static const Color successContainer = Color(0xFFE2F1E8);
  static const Color onSuccessContainer = Color(0xFF0B2A1A);
  static const Color warning = Color(0xFF8A5300);
  static const Color warningContainer = Color(0xFFFCEBD2);
  static const Color onWarningContainer = Color(0xFF2E1A00);
  static const Color info = Color(0xFF2E4BB8);
  static const Color infoContainer = Color(0xFFE3E8FA);
  static const Color onInfoContainer = Color(0xFF0D1E5C);

  /// The Hadith isnad's two marks — a narrator in the chain and the
  /// Companion it ends at. Content colours, not interface ones.
  static const Color narrator = Color(0xFF2E4BB8);
  static const Color companion = Color(0xFFA23B32);

  /// A rare word (غريب) in a hadith's text — tap for its meaning.
  static const Color gharib = Color(0xFF7B2FA8);

  /// The Mushaf page and its script: the app's own [paper], the script a
  /// soft navy-black rather than pure black.
  static const Color mushafPage = paper;
  static const Color mushafInk = Color(0xFF0B0E26);

  // ── Dark ───────────────────────────────────────────────────────────────
  //
  // Deep navy, not black and not an inversion of the light theme. Three
  // surfaces in clear steps — background, card, elevated — so depth reads
  // without shadows. The brand navy stays as the app-bar band; on these
  // grounds it is too dark to carry anything, so interactive fills use the
  // lighter [activeNavy], and interactive *ink* (icons, links, numerals) is
  // the warm off-white text colour. Gold marks selection and nothing else.

  /// The app background and the sheet every screen's body sits on.
  static const Color nightBackground = Color(0xFF070B1F);

  /// Cards, menus, list groups, the reader's capsules.
  static const Color nightCard = Color(0xFF11172D);

  /// Bottom sheets, dialogs, the audio controller and mini player — one
  /// step above a card.
  static const Color nightElevated = Color(0xFF171E36);

  /// Borders and dividers, and the deepest fill. One step lighter than the
  /// specified `#293049`, which measured 1.498:1 on the background — just
  /// under the 1.5:1 a rule needs to read as a rule at all.
  static const Color nightBorder = Color(0xFF2A314A);

  /// The brand navy made visible on dark grounds: filled buttons, switches,
  /// a selected chip. A fill only — at 2.8:1 on the background it is not
  /// legible as text or as an icon by itself.
  static const Color activeNavy = Color(0xFF4A568F);

  /// Warm off-white body text (17.7:1 on the background) — not pure white,
  /// which glares over a long reading session.
  static const Color inkNight = Color(0xFFF7F4EA);

  /// Secondary text (10.4:1 on the background, 8.8:1 on an elevated sheet).
  static const Color slateNight = Color(0xFFB9BDCC);

  /// The restrained gold accent: selected indicators, the selected ayah,
  /// narrators in an isnad, small ornaments. 10:1 on the background.
  static const Color gold = Color(0xFFD6B85A);

  static const Color errorNight = Color(0xFFF2B8B5);
  static const Color onErrorNight = Color(0xFF601410);
  static const Color errorContainerNight = Color(0xFF5A1A22);
  static const Color onErrorContainerNight = Color(0xFFF9DEDC);

  static const Color successNight = Color(0xFF8FD2AE);
  static const Color onSuccessNight = Color(0xFF0B2A1A);
  static const Color successContainerNight = Color(0xFF173F2C);
  static const Color onSuccessContainerNight = Color(0xFFCDEFD9);
  static const Color warningNight = Color(0xFFF0C26A);
  static const Color onWarningNight = Color(0xFF3E2800);
  static const Color warningContainerNight = Color(0xFF4F3600);
  static const Color onWarningContainerNight = Color(0xFFFCEBD2);
  static const Color infoNight = Color(0xFFB9BDCC);
  static const Color onInfoNight = nightBackground;
  static const Color infoContainerNight = nightElevated;
  static const Color onInfoContainerNight = inkNight;

  /// The Hadith isnad: narrators in the gold accent, the Companion in a
  /// soft coral that stays clear of both gold and body text.
  static const Color narratorNight = gold;
  static const Color companionNight = Color(0xFFF0A49A);
  static const Color gharibNight = Color(0xFFD2A8F0);

  /// The Mushaf at night: the app background itself, with the warm
  /// off-white script — calm, never pure black or pure white.
  static const Color mushafPageNight = nightBackground;
  static const Color mushafInkNight = inkNight;
}
