import 'prayer_times_calculator.dart';

/// The old one-choice-for-all-five setting. Read only to carry a saved
/// choice over into the per-prayer [PrayerAlertSetting]s.
enum PrayerAlert {
  /// The chosen Aadhan voice plays.
  adhan,

  /// The phone vibrates, no sound.
  vibrate,
}

/// How one prayer's notification gets the reader's attention.
enum PrayerAlertMode {
  /// Shows, nothing else.
  silent,

  /// Vibrates, no sound.
  vibrate,

  /// Sound, no vibration.
  sound,

  /// Sound and vibration.
  soundVibrate;

  bool get hasSound => this == sound || this == soundVibrate;
  bool get hasVibration => this == vibrate || this == soundVibrate;
}

/// What one prayer does at its time — one sound button each: the Aadhan,
/// the phone's short sound, vibration, a silent notification, or nothing.
enum PrayerAlertChoice { adhan, shortSound, vibrate, silent, off }

/// One prayer's notification settings — each prayer has its own.
///
/// [fullAdhan] picks the sound: the Aadhan voice, or the phone's usual
/// short notification sound ("notification only"). It only counts when
/// [mode] has sound.
class PrayerAlertSetting {
  final bool enabled;
  final bool fullAdhan;
  final PrayerAlertMode mode;

  const PrayerAlertSetting({
    this.enabled = true,
    this.fullAdhan = true,
    this.mode = PrayerAlertMode.soundVibrate,
  });

  /// The Aadhan voice actually plays.
  bool get playsAdhan => enabled && fullAdhan && mode.hasSound;

  PrayerAlertSetting copyWith({
    bool? enabled,
    bool? fullAdhan,
    PrayerAlertMode? mode,
  }) => PrayerAlertSetting(
    enabled: enabled ?? this.enabled,
    fullAdhan: fullAdhan ?? this.fullAdhan,
    mode: mode ?? this.mode,
  );

  /// The sound button lit for this prayer.
  PrayerAlertChoice get choice {
    if (!enabled) return PrayerAlertChoice.off;
    return switch (mode) {
      PrayerAlertMode.silent => PrayerAlertChoice.silent,
      PrayerAlertMode.vibrate => PrayerAlertChoice.vibrate,
      PrayerAlertMode.sound || PrayerAlertMode.soundVibrate =>
        fullAdhan ? PrayerAlertChoice.adhan : PrayerAlertChoice.shortSound,
    };
  }

  /// This setting with [c] chosen. A sound keeps the vibration the prayer
  /// had with sound before, and vibrates when it had no sound; "Off" keeps
  /// the rest, so turning the prayer back on brings its old choice back.
  PrayerAlertSetting withChoice(PrayerAlertChoice c) {
    final vibrate = mode.hasSound ? mode.hasVibration : true;
    final soundMode = vibrate
        ? PrayerAlertMode.soundVibrate
        : PrayerAlertMode.sound;
    return switch (c) {
      PrayerAlertChoice.adhan => PrayerAlertSetting(mode: soundMode),
      PrayerAlertChoice.shortSound => PrayerAlertSetting(
        fullAdhan: false,
        mode: soundMode,
      ),
      PrayerAlertChoice.vibrate => const PrayerAlertSetting(
        fullAdhan: false,
        mode: PrayerAlertMode.vibrate,
      ),
      PrayerAlertChoice.silent => const PrayerAlertSetting(
        fullAdhan: false,
        mode: PrayerAlertMode.silent,
      ),
      PrayerAlertChoice.off => copyWith(enabled: false),
    };
  }

  /// The same setting from the old all-prayers choice.
  factory PrayerAlertSetting.fromLegacy(PrayerAlert alert) => switch (alert) {
    PrayerAlert.adhan => const PrayerAlertSetting(),
    PrayerAlert.vibrate => const PrayerAlertSetting(
      fullAdhan: false,
      mode: PrayerAlertMode.vibrate,
    ),
  };

  /// "1,1,soundVibrate" — how it is saved.
  String encode() => '${enabled ? 1 : 0},${fullAdhan ? 1 : 0},${mode.name}';

  /// Null for anything [encode] did not write.
  static PrayerAlertSetting? decode(String? raw) {
    final parts = raw?.split(',');
    if (parts == null || parts.length != 3) return null;
    PrayerAlertMode? mode;
    for (final m in PrayerAlertMode.values) {
      if (m.name == parts[2]) mode = m;
    }
    if (mode == null) return null;
    return PrayerAlertSetting(
      enabled: parts[0] == '1',
      fullAdhan: parts[1] == '1',
      mode: mode,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PrayerAlertSetting &&
      other.enabled == enabled &&
      other.fullAdhan == fullAdhan &&
      other.mode == mode;

  @override
  int get hashCode => Object.hash(enabled, fullAdhan, mode);
}

/// A selectable Aadhan recording, bundled as an Android raw resource
/// `android/app/src/main/res/raw/<rawName>.ogg` — the only kind of file a
/// notification channel can play on its own while the app is closed.
///
/// Settings lists them by [AdhanStyle] (maqam), never by muezzin. Picked for
/// sound quality: 44 kHz sources, little noise, no distortion. The one from
/// Wikimedia Commons carries its licence [credit], shown as the licence
/// asks; the rest have none ('').
///
/// [fajrOnly] recordings include "as-salātu khayrun min an-nawm"; Fajr always
/// plays one, whatever maqam is chosen for the other four prayers.
enum AdhanVoice {
  /// Majed Al-Hamathani.
  makkah('adhan_makkah', AdhanStyle.hijazi),

  /// Hamdan Al-Malki.
  malki('adhan_malki', AdhanStyle.hijazi),

  /// Ibrahim Al-Arkani.
  arkani('adhan_arkani', AdhanStyle.madani),

  /// Masjid an-Nabawi, recorded by ejaz215.
  madinah('adhan_madinah', AdhanStyle.madani, credit: 'ejaz215 · CC BY 3.0'),

  /// Mishary Alafasy.
  mishary('adhan_mishary', AdhanStyle.gulf),

  /// Mansour Az-Zahrani.
  zahrani('adhan_zahrani', AdhanStyle.gulf),

  /// Sabah Fakhri (public domain).
  syria('adhan_syria', AdhanStyle.levantine),

  /// Malek Chebae — Fajr.
  chebaeFajr('adhan_fajr_chebae', AdhanStyle.hijazi, fajrOnly: true);

  final String rawName;
  final AdhanStyle style;
  final String credit;
  final bool fajrOnly;
  const AdhanVoice(
    this.rawName,
    this.style, {
    this.credit = '',
    this.fajrOnly = false,
  });

  /// The voices offered for every prayer, in display order.
  static List<AdhanVoice> get regular => [
    for (final v in values)
      if (!v.fajrOnly) v,
  ];

  /// What Fajr always plays.
  static const AdhanVoice fajr = chebaeFajr;
}

/// The regional style (maqām tradition) an Aadhan is sung in — how the
/// voice list is grouped.
enum AdhanStyle { hijazi, madani, gulf, levantine }

/// Iqamah — the call to stand for congregational prayer — as a fixed number
/// of minutes after each Aadhan.
///
/// Set by the app here, not by the reader: change a number below and every
/// schedule (today, week, month, the countdown) follows.
class IqamahConfig {
  const IqamahConfig._();

  static const Map<Prayer, int> minutesAfterAdhan = {
    Prayer.fajr: 20,
    Prayer.dhuhr: 20,
    Prayer.asr: 20,
    Prayer.maghrib: 10,
    Prayer.isha: 20,
  };

  /// When Iqamah is for [prayer] whose Aadhan is at [adhan]; null for
  /// sunrise, which has none.
  static DateTime? iqamahFor(Prayer prayer, DateTime adhan) {
    final minutes = minutesAfterAdhan[prayer];
    return minutes == null ? null : adhan.add(Duration(minutes: minutes));
  }
}
