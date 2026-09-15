/// Rough average size of one EveryAyah/data ayah clip, used only to plan a
/// download's storage footprint before it starts.
///
/// Per-ayah files vary hugely — a two-word ayah and a hundred-word ayah are
/// not the same number of bytes — so this is a deliberately simple,
/// conservative average rather than a per-file prediction. See
/// `GappedDownloadStrategy.estimatedBytesRequired`.
const int estimatedBytesPerAyahFile = 60 * 1024; // ~60 KB
