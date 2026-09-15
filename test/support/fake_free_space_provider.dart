import 'package:quran_app/features/audio/domain/free_space_provider.dart';

/// In-memory [FreeSpaceProvider] — no disk involved.
class FakeFreeSpaceProvider implements FreeSpaceProvider {
  int freeBytes;

  FakeFreeSpaceProvider(this.freeBytes);

  @override
  Future<int> freeBytesAt(String path) async => freeBytes;
}
