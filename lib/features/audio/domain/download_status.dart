/// State of one ayah's audio download, for one reciter.
///
/// Stored verbatim as the `status` column's text — see `AudioDownloadTable`.
/// `downloading` exists so a row a worker has picked up is distinguishable
/// from one that has never been tried; [DownloadManager] resets any row still
/// `downloading` back to [pending] at the start of every run, which is what
/// reclaims work a previous crash left stranded.
enum DownloadStatus {
  pending,
  downloading,
  completed,
  failed;

  static DownloadStatus fromWire(String value) => DownloadStatus.values
      .firstWhere((status) => status.name == value, orElse: () => pending);
}
