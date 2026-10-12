import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Flutter ships Material, Cupertino and Widgets localizations for most
/// languages, but not for Somali — and a locale with no [MaterialLocalizations]
/// behind it breaks every back button, dialog and text field in the app.
///
/// These delegates fill that gap for `so`: Widgets and Cupertino fall back to
/// Flutter's English defaults (both are left-to-right, as Somali is), and
/// Material gets [SomaliMaterialLocalizations] — English defaults with the
/// strings this app actually puts on screen translated.
///
/// Listed after `GlobalMaterialLocalizations.delegates` in `MaterialApp`; they
/// only claim `so`, so every other language still resolves to Flutter's own.
const List<LocalizationsDelegate<dynamic>> somaliFallbackDelegates = [
  _SomaliMaterialLocalizationsDelegate(),
  _SomaliCupertinoLocalizationsDelegate(),
  _SomaliWidgetsLocalizationsDelegate(),
];

bool _isSomali(Locale locale) => locale.languageCode == 'so';

class _SomaliMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _SomaliMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => _isSomali(locale);

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture<MaterialLocalizations>(
        const SomaliMaterialLocalizations(),
      );

  @override
  bool shouldReload(_SomaliMaterialLocalizationsDelegate old) => false;
}

class _SomaliCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _SomaliCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => _isSomali(locale);

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      DefaultCupertinoLocalizations.load(locale);

  @override
  bool shouldReload(_SomaliCupertinoLocalizationsDelegate old) => false;
}

class _SomaliWidgetsLocalizationsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const _SomaliWidgetsLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => _isSomali(locale);

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      DefaultWidgetsLocalizations.load(locale);

  @override
  bool shouldReload(_SomaliWidgetsLocalizationsDelegate old) => false;
}

/// Flutter's English Material strings, with the ones this app shows —
/// navigation tooltips, dialog buttons, the text-selection toolbar and the
/// Khatma reminder's time picker — in Somali.
class SomaliMaterialLocalizations extends DefaultMaterialLocalizations {
  const SomaliMaterialLocalizations();

  @override
  String get backButtonTooltip => 'Dib u noqo';

  @override
  String get closeButtonTooltip => 'Xir';

  @override
  String get closeButtonLabel => 'Xir';

  @override
  String get clearButtonTooltip => 'Tirtir';

  @override
  String get cancelButtonLabel => 'Jooji';

  @override
  String get okButtonLabel => 'Haye';

  @override
  String get continueButtonLabel => 'Sii wad';

  @override
  String get copyButtonLabel => 'Koobiyee';

  @override
  String get cutButtonLabel => 'Jar';

  @override
  String get pasteButtonLabel => 'Dhig';

  @override
  String get selectAllButtonLabel => 'Dooro dhammaan';

  @override
  String get lookUpButtonLabel => 'Raadi';

  @override
  String get searchWebButtonLabel => 'Ka raadi internetka';

  @override
  String get shareButtonLabel => 'La wadaag';

  @override
  String get searchFieldLabel => 'Raadi';

  @override
  String get deleteButtonTooltip => 'Tirtir';

  @override
  String get moreButtonTooltip => 'Wax kale';

  @override
  String get showMenuTooltip => 'Muuji liiska';

  @override
  String get timePickerDialHelpText => 'Dooro waqtiga';

  @override
  String get timePickerInputHelpText => 'Geli waqtiga';

  @override
  String get timePickerHourLabel => 'Saac';

  @override
  String get timePickerMinuteLabel => 'Daqiiqad';

  @override
  String get inputTimeModeButtonLabel => 'U beddel qoraal';

  @override
  String get dialModeButtonLabel => 'U beddel saacad';

  @override
  String get invalidTimeLabel => 'Geli waqti sax ah';

  @override
  String get anteMeridiemAbbreviation => 'GH';

  @override
  String get postMeridiemAbbreviation => 'GD';

  @override
  String get modalBarrierDismissLabel => 'Xir';

  @override
  String get dialogLabel => 'Wada-hadal';

  @override
  String get alertDialogLabel => 'Digniin';

  @override
  String get bottomSheetLabel => 'Xaashida hoose';

  @override
  String get scrimLabel => 'Daboolka';
}
