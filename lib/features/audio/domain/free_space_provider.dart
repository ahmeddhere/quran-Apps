/// Reports how much free space is available at a filesystem path.
///
/// The only thing [StorageChecker] knows about how free space is actually
/// measured. This app has no disk-space plugin wired in yet — the
/// composition root supplies a real, platform-backed implementation when it
/// does; tests hand [StorageChecker] a fake that returns a fixed number,
/// with no disk involved.
abstract class FreeSpaceProvider {
  Future<int> freeBytesAt(String path);
}
