import '../../../l10n/l10n.dart';
import '../domain/hijri_date.dart';
import '../domain/islamic_event.dart';

/// Month, weekday and occasion names for the calendar, in the interface
/// language. The domain keeps its own English and Arabic lists for the
/// calendar arithmetic's sake; what is put on screen comes from here.
extension CalendarNames on AppLocalizations {
  /// [month] 1 (Muharram) through 12 (Dhu al-Hijjah).
  String hijriMonthName(int month) => switch (month) {
    1 => hijriMonth1,
    2 => hijriMonth2,
    3 => hijriMonth3,
    4 => hijriMonth4,
    5 => hijriMonth5,
    6 => hijriMonth6,
    7 => hijriMonth7,
    8 => hijriMonth8,
    9 => hijriMonth9,
    10 => hijriMonth10,
    11 => hijriMonth11,
    _ => hijriMonth12,
  };

  /// [month] 1 (January) through 12 (December).
  String gregorianMonthName(int month) => switch (month) {
    1 => gregorianMonth1,
    2 => gregorianMonth2,
    3 => gregorianMonth3,
    4 => gregorianMonth4,
    5 => gregorianMonth5,
    6 => gregorianMonth6,
    7 => gregorianMonth7,
    8 => gregorianMonth8,
    9 => gregorianMonth9,
    10 => gregorianMonth10,
    11 => gregorianMonth11,
    _ => gregorianMonth12,
  };

  /// [weekday] in [HijriDate.weekday]'s convention: 0 (Monday) through 6.
  String weekdayName(int weekday) => switch (weekday) {
    0 => weekday1,
    1 => weekday2,
    2 => weekday3,
    3 => weekday4,
    4 => weekday5,
    5 => weekday6,
    _ => weekday7,
  };

  /// The calendar grid's column header for [weekday] (0 = Monday).
  String weekdayShortName(int weekday) => switch (weekday) {
    0 => weekdayShort1,
    1 => weekdayShort2,
    2 => weekdayShort3,
    3 => weekdayShort4,
    4 => weekdayShort5,
    5 => weekdayShort6,
    _ => weekdayShort7,
  };

  /// e.g. "12 Rajab 1446 AH".
  String hijriDate(HijriDate date) =>
      calendarHijriDate(date.day, hijriMonthName(date.month), date.year);

  /// e.g. "January 12, 2025".
  String gregorianDate(DateTime date) => calendarGregorianDate(
    gregorianMonthName(date.month),
    date.day,
    date.year,
  );

  String eventName(IslamicEvent event) => switch (event.id) {
    'islamic_new_year' => eventIslamicNewYear,
    'ashura' => eventAshura,
    'mawlid' => eventMawlid,
    'ramadan_start' => eventRamadanStart,
    'laylat_al_qadr' => eventLaylatAlQadr,
    'eid_al_fitr' => eventEidAlFitr,
    'hajj_season' => eventHajjSeason,
    'day_of_arafah' => eventDayOfArafah,
    'eid_al_adha' => eventEidAlAdha,
    _ => event.name,
  };

  String eventDescription(IslamicEvent event) => switch (event.id) {
    'islamic_new_year' => eventIslamicNewYearDescription,
    'ashura' => eventAshuraDescription,
    'mawlid' => eventMawlidDescription,
    'ramadan_start' => eventRamadanStartDescription,
    'laylat_al_qadr' => eventLaylatAlQadrDescription,
    'eid_al_fitr' => eventEidAlFitrDescription,
    'hajj_season' => eventHajjSeasonDescription,
    'day_of_arafah' => eventDayOfArafahDescription,
    'eid_al_adha' => eventEidAlAdhaDescription,
    _ => event.description,
  };
}
