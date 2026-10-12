/// Thrown when a download would need more free space than the device has.
///
/// Carries both figures so a caller can build a clear user-facing message
/// (e.g. a snackbar in a future download screen) without re-deriving them.
class InsufficientStorageException implements Exception {
  final int bytesNeeded;
  final int bytesAvailable;

  const InsufficientStorageException({
    required this.bytesNeeded,
    required this.bytesAvailable,
  });

  /// For logs. What the user sees is built, in the interface language, by
  /// `audioDownloadErrorMessage`.
  String get message =>
      'Not enough storage to download this audio: needs '
      '${formatMegabytes(bytesNeeded)}, only '
      '${formatMegabytes(bytesAvailable)} free.';

  /// e.g. "61.2 MB".
  static String formatMegabytes(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  String toString() => 'InsufficientStorageException: $message';
}
