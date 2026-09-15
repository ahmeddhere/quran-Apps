/// A playback session's state machine.
///
/// `preparing` exists as its own state, distinct from `playing`, so the UI
/// can show a loading indicator for the moment a file is being loaded —
/// including the automatic hop from one ayah's file to the next, and from
/// Bismillah into the ayah it precedes — without that moment reading as
/// "stopped".
enum PlaybackState { stopped, preparing, playing, paused }
