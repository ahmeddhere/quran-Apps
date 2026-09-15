import 'package:disk_capacity/disk_capacity.dart';
import 'package:flutter/foundation.dart';

import '../domain/free_space_provider.dart';

/// [FreeSpaceProvider] backed by `disk_capacity`.
///
/// Android and iOS only — the plugin has no Windows/macOS/Linux/web
/// implementation. Anywhere it cannot answer — an unsupported platform, the
/// path not existing yet, or the platform call itself failing — this reports
/// free space as unlimited rather than throwing, so `StorageChecker`
/// degrades to "skip the check" on a platform it cannot verify instead of
/// blocking every download there.
class DeviceFreeSpaceProvider implements FreeSpaceProvider {
  /// Reported when free space could not be determined — large enough that
  /// [StorageChecker]'s own margin never rejects a download over it.
  static const int _unknownFreeSpaceBytes = 1 << 62;

  static const int _bytesPerMegabyte = 1024 * 1024;

  final DiskCapacity _diskSpace;

  DeviceFreeSpaceProvider({DiskCapacity? diskSpace})
    : _diskSpace = diskSpace ?? DiskCapacity();

  @override
  Future<int> freeBytesAt(String path) async {
    try {
      final megabytes = await _diskSpace.getFreeDiskSpaceForPath(path);
      return (megabytes * _bytesPerMegabyte).round();
    } on Object catch (error) {
      debugPrint('DeviceFreeSpaceProvider: could not read free space ($error)');
      return _unknownFreeSpaceBytes;
    }
  }
}
