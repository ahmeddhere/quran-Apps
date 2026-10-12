/// Why a GPS fix couldn't be obtained — drives which message and which
/// recovery action (retry vs. open Settings) [QiblaProvider] shows.
enum QiblaLocationFailureReason {
  /// The device's location service (GPS) itself is switched off.
  serviceDisabled,

  /// Permission was denied but can still be asked for again this session.
  permissionDenied,

  /// Permission was denied "don't ask again" (Android) or previously
  /// refused (iOS) — only the system Settings screen can change it now.
  permissionDeniedForever,

  /// The platform reported some other failure obtaining a fix (timeout,
  /// no provider available, etc).
  positionUnavailable,
}

/// The result of asking [QiblaLocationSource] for a fix: either a coordinate
/// pair, or why one couldn't be obtained.
sealed class QiblaLocationResult {
  const QiblaLocationResult();
}

class QiblaLocationSuccess extends QiblaLocationResult {
  final double latitude;
  final double longitude;

  const QiblaLocationSuccess({required this.latitude, required this.longitude});
}

class QiblaLocationFailure extends QiblaLocationResult {
  final QiblaLocationFailureReason reason;

  const QiblaLocationFailure(this.reason);
}
