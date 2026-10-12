// Contrast of every text/background pair the app actually paints.
//
// The muted ink used for secondary lines is the easiest thing to regress: it
// is the colour most likely to be nudged for looks, it carries the smallest
// type in the app (13px, which WCAG counts as normal text at 4.5:1), and it
// is the one the design used to get wrong by expressing it as a translucent
// onSurface instead of the scheme's own onSurfaceVariant.

import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/core/theme/app_colors.dart';
import 'package:quran_app/core/theme/app_theme.dart';
import 'package:quran_app/core/theme/app_tokens.dart';
import 'package:quran_app/core/theme/mushaf_colors.dart';
import 'package:quran_app/core/theme/reader_chrome_tokens.dart';
import 'package:quran_app/features/hadith/presentation/hadith_reader_colors.dart';

void main() {
  /// WCAG 2.x relative luminance.
  double luminance(Color color) {
    double channel(double component) => component <= 0.03928
        ? component / 12.92
        : math.pow((component + 0.055) / 1.055, 2.4).toDouble();

    return 0.2126 * channel(color.r) +
        0.7152 * channel(color.g) +
        0.0722 * channel(color.b);
  }

  /// WCAG 2.x contrast ratio, 1..21.
  double contrast(Color foreground, Color background) {
    final a = luminance(foreground);
    final b = luminance(background);
    final (lighter, darker) = a > b ? (a, b) : (b, a);
    return (lighter + 0.05) / (darker + 0.05);
  }

  /// [foreground] laid over [background] at its own alpha — what the eye
  /// actually sees for a tinted chip.
  Color over(Color foreground, Color background) => Color.from(
    alpha: 1,
    red: foreground.r * foreground.a + background.r * (1 - foreground.a),
    green: foreground.g * foreground.a + background.g * (1 - foreground.a),
    blue: foreground.b * foreground.a + background.b * (1 - foreground.a),
  );

  /// Normal-size text: 13px `bodySmall` is the smallest the app sets.
  const double minBodyContrast = 4.5;

  /// A row separator is decoration, not an interface component: the rows are
  /// identified by their own text, so WCAG 1.4.11's 3:1 for non-text content
  /// does not apply to it. It does still have to be *visible*, which a rule
  /// indistinguishable from the surface behind it is not.
  const double minSeparatorContrast = 1.5;

  void expectContrast(
    Color foreground,
    Color background, {
    required String what,
    double minimum = minBodyContrast,
  }) {
    expect(
      contrast(foreground, background),
      greaterThanOrEqualTo(minimum),
      reason: '$what falls below $minimum:1',
    );
  }

  for (final (name, theme, mushaf) in [
    ('light', AppTheme.light, MushafColors.light),
    ('dark', AppTheme.dark, MushafColors.dark),
  ]) {
    group('$name theme', () {
      final scheme = theme.colorScheme;
      // Content is never painted on the sheet — that is the navy frame —
      // but on the white sheet every screen's body sits on (`SheetBody`).
      final sheet = scheme.surface;
      final frame = theme.extension<AppColors>()!;

      test('the navy frame carries its own ink', () {
        expectContrast(frame.onFrame, frame.frame, what: 'an app bar title');
        expectContrast(
          over(frame.onFrameMuted, frame.frame),
          frame.frame,
          what: 'an unselected app bar tab',
        );
        final bar = theme.appBarTheme;
        expect(bar.backgroundColor, frame.frame);
        expect(bar.foregroundColor, frame.onFrame);
        expect(theme.scaffoldBackgroundColor, frame.frame);
      });

      test('primary text is legible on every ground it is painted on', () {
        for (final (ground, where) in [
          (sheet, 'sheet'),
          (mushaf.juzBand, "Juz' band"),
          (mushaf.pageBackground, 'Mushaf page'),
        ]) {
          expectContrast(
            scheme.onSurface,
            ground,
            what: 'onSurface on the $where',
          );
        }
      });

      test('muted text is legible on every ground it is painted on', () {
        for (final (ground, where) in [
          (sheet, 'sheet'),
          (mushaf.juzBand, "Juz' band"),
          // The page margins' Surah / Juz' / folio labels.
          (mushaf.pageBackground, 'Mushaf page'),
          // The search results panel and the reader's ⋮ menu.
          (mushaf.readerBar, 'reader bar'),
        ]) {
          expectContrast(
            scheme.onSurfaceVariant,
            ground,
            what: 'onSurfaceVariant on the $where',
          );
        }
      });

      test('the reader bar carries its own ink', () {
        expectContrast(
          over(mushaf.onReaderBar, mushaf.readerBar),
          mushaf.readerBar,
          what: 'onReaderBar on the reader bar',
        );
      });

      test('the accent is legible as a tab label and as badge numerals', () {
        expectContrast(scheme.primary, sheet, what: 'the selected tab label');

        // IndexBadge: accent numerals over a wash of the same accent.
        final wash = over(
          scheme.primary.withValues(alpha: name == 'dark' ? 0.18 : 0.10),
          sheet,
        );
        expectContrast(scheme.primary, wash, what: 'badge numerals');
      });

      test('the continue-reading card is legible on its own wash', () {
        final card = over(
          scheme.primary.withValues(alpha: name == 'dark' ? 0.16 : 0.09),
          sheet,
        );
        expectContrast(scheme.onSurface, card, what: 'the card title');
        expectContrast(scheme.onSurfaceVariant, card, what: 'the card caption');
        expectContrast(scheme.primary, card, what: 'the card Surah name');
      });

      test('destructive swipe affordances are readable', () {
        expectContrast(
          scheme.onErrorContainer,
          scheme.errorContainer,
          what: 'the bookmark delete background',
        );
      });

      test('the binding rules are visible on the page', () {
        // Same standard as the list divider, and for the same reason: the
        // ruling is decoration, so 1.4.11's 3:1 does not bind it, but a rule
        // the eye cannot separate from the paper is not a rule. Dark mode is
        // where this regresses — the obvious "invert the light value" move
        // lands a hairline that disappears against the near-black page.
        expectContrast(
          mushaf.bindingRule,
          mushaf.pageBackground,
          what: 'the binding rule on the page',
          minimum: minSeparatorContrast,
        );
      });

      test('the list divider is visible against the surface', () {
        expectContrast(
          over(theme.dividerTheme.color!, sheet),
          sheet,
          what: 'the list divider',
          minimum: minSeparatorContrast,
        );
      });

      test('the accent is legible as text on the Mushaf page', () {
        // The translation view's ayah numerals are set in it at 11–13px.
        expectContrast(
          scheme.secondary,
          mushaf.pageBackground,
          what: 'the accent on the Mushaf page',
        );
      });

      test('every container carries its own ink', () {
        final status = theme.extension<AppColors>()!;
        for (final (ink, ground, what) in [
          (scheme.onPrimary, scheme.primary, 'onPrimary'),
          (scheme.onSecondary, scheme.secondary, 'onSecondary'),
          (
            scheme.onPrimaryContainer,
            scheme.primaryContainer,
            'onPrimaryContainer',
          ),
          (
            scheme.onSecondaryContainer,
            scheme.secondaryContainer,
            'onSecondaryContainer',
          ),
          (
            scheme.onTertiaryContainer,
            scheme.tertiaryContainer,
            'onTertiaryContainer',
          ),
          (scheme.onError, scheme.error, 'onError'),
          (scheme.onInverseSurface, scheme.inverseSurface, 'snack bar text'),
          (status.onSuccess, status.success, 'onSuccess'),
          (status.onWarning, status.warning, 'onWarning'),
          (status.onInfo, status.info, 'onInfo'),
          (
            status.onSuccessContainer,
            status.successContainer,
            'onSuccessContainer',
          ),
          (
            status.onWarningContainer,
            status.warningContainer,
            'onWarningContainer',
          ),
          (status.onInfoContainer, status.infoContainer, 'onInfoContainer'),
        ]) {
          expectContrast(ink, ground, what: what);
        }
      });

      test('status colours are legible as text on every surface', () {
        final status = theme.extension<AppColors>()!;
        for (final ground in [
          sheet,
          scheme.surfaceContainerLowest,
          scheme.surfaceContainerHigh,
        ]) {
          for (final (ink, what) in [
            (scheme.error, 'error'),
            (status.success, 'success'),
            (status.warning, 'warning'),
            (status.info, 'info'),
            (scheme.primary, 'primary'),
          ]) {
            expectContrast(ink, ground, what: '$what on $ground');
          }
        }
      });

      test('a tinted StatusPill keeps its label legible', () {
        final wash = name == 'dark'
            ? AppOpacity.accentWashDark
            : AppOpacity.accentWashLight;
        for (final (ink, what) in [
          (scheme.primary, 'primary'),
          (scheme.secondary, 'accent'),
        ]) {
          expectContrast(
            ink,
            over(ink.withValues(alpha: wash), sheet),
            what: '$what pill label',
          );
        }
      });

      test('the reader chrome holds its contrast', () {
        final chrome = name == 'dark'
            ? ReaderChromeColors.dark
            : ReaderChromeColors.light;
        // Icons: WCAG 1.4.11's 3:1 for interface components.
        expectContrast(
          over(chrome.inactive, chrome.surface),
          chrome.surface,
          what: 'an unselected nav icon',
          minimum: 3,
        );
        expectContrast(
          chrome.active,
          chrome.surface,
          what: 'the selected index row',
          minimum: 3,
        );
        expectContrast(
          scheme.primary,
          chrome.surface,
          what: 'the selected nav destination label',
        );
      });

      test('filled controls, washes and the accent stay legible', () {
        final tokens = theme.extension<AppColors>()!;
        expectContrast(
          tokens.onActionFill,
          tokens.actionFill,
          what: 'a filled button label',
        );
        expectContrast(tokens.onAccent, tokens.accent, what: 'a badge');
        for (final (ink, what) in [
          (scheme.onSurface, 'text'),
          (scheme.primary, 'interactive ink'),
        ]) {
          expectContrast(ink, tokens.tint, what: '$what on a selected row');
        }
        // Interactive ink and the selection accent on every surface level.
        for (final (ground, where) in [
          (sheet, 'background'),
          (scheme.surfaceContainerLowest, 'card'),
          (scheme.surfaceContainerHigh, 'elevated sheet'),
        ]) {
          expectContrast(scheme.primary, ground, what: 'primary on $where');
          expectContrast(
            tokens.accent,
            ground,
            what: 'the accent on $where',
            minimum: 3,
          );
        }
      });

      if (name == 'dark') {
        test('the dark surfaces step up: background, card, elevated', () {
          final steps = [
            sheet,
            scheme.surfaceContainerLowest,
            scheme.surfaceContainerHigh,
          ].map(luminance).toList();
          expect(steps[0], lessThan(steps[1]));
          expect(steps[1], lessThan(steps[2]));
          // No pure black anywhere a person reads.
          expect(sheet, isNot(const Color(0xFF000000)));
          expect(mushaf.pageBackground, isNot(const Color(0xFF000000)));
        });
      }

      test('the Mushaf script stays legible under every mark', () {
        for (final (wash, what) in [
          (mushaf.ayahHighlight, 'a selected ayah'),
          (mushaf.playingHighlight, 'the recited ayah'),
        ]) {
          expectContrast(
            mushaf.pageInk,
            over(wash, mushaf.pageBackground),
            what: 'script on $what',
            minimum: 7,
          );
        }
      });

      test('the Hadith reader is legible', () {
        final hadith = name == 'dark'
            ? HadithReaderColors.dark
            : HadithReaderColors.light;
        for (final (ink, ground, what) in [
          (hadith.onSurface, hadith.surface, 'hadith text'),
          (hadith.onSurfaceMuted, hadith.surface, 'hadith secondary text'),
          (hadith.narrator, hadith.surface, 'a narrator'),
          (hadith.companion, hadith.surface, 'the Companion'),
          (hadith.onButtonFill, hadith.buttonFill, 'a sheet button'),
          (hadith.onChipFill, hadith.chipFill, 'a chapter pill'),
        ]) {
          expectContrast(ink, ground, what: what);
        }
      });
    });
  }
}
