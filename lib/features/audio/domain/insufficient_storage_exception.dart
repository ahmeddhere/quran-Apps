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

  /// Human-readable, ready to show to the user as-is.
  String get message =>
      'Not enough storage to download this audio: needs '
      '${_megabytes(bytesNeeded)}, only ${_megabytes(bytesAvailable)} free.';

  static String _megabytes(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

  @override
  String toString() => 'InsufficientStorageException: $message';
}
