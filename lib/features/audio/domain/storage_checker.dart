import 'free_space_provider.dart';
import 'insufficient_storage_exception.dart';

/// Whether there is enough free space at [path] before a download starts.
///
/// [safetyMarginBytes] is kept on top of the raw byte count needed: free
/// space is never spent down to the last byte on a real device, since the OS
/// and other apps keep writing too.
class StorageChecker {
  static const int defaultSafetyMarginBytes = 20 * 1024 * 1024; // 20 MB

  final FreeSpaceProvider freeSpaceProvider;
  final String path;
  final int safetyMarginBytes;

  const StorageChecker({
    required this.freeSpaceProvider,
    required this.path,
    this.safetyMarginBytes = defaultSafetyMarginBytes,
  });

  /// Whether [bytesNeeded] plus [safetyMarginBytes] currently fits in the
  /// free space at [path].
  Future<bool> hasEnoughSpace(int bytesNeeded) async {
    final free = await freeSpaceProvider.freeBytesAt(path);
    return free >= bytesNeeded + safetyMarginBytes;
  }

  /// The same check as [hasEnoughSpace], but throws
  /// [InsufficientStorageException] instead of returning false — what a
  /// download strategy calls right before it would otherwise start spending
  /// bytes, so an undersized device gets a clear, catchable error instead of
  /// a download that starts and stalls partway through.
  Future<void> ensureEnoughSpace(int bytesNeeded) async {
    final free = await freeSpaceProvider.freeBytesAt(path);
    if (free < bytesNeeded + safetyMarginBytes) {
      throw InsufficientStorageException(
        bytesNeeded: bytesNeeded,
        bytesAvailable: free,
      );
    }
  }
}
