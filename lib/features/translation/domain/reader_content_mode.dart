/// What the reader is currently showing: the rasterized Mushaf, or the
/// verse-by-verse translation view.
///
/// Persisted (see `SettingsRepository.saveReaderMode`) so reopening the reader
/// lands in whichever mode was last used. The names are the stored wire format
/// and must stay stable.
enum ReaderContentMode { mushaf, translation }
