/// The deterministic state machine one Subac (alternating recitation)
/// session steps through, ayah by ayah:
///
/// ```
/// reciterPlaying → userReading → [userReview] → reciterPlaying → …
///   → completed
/// ```
///
/// The reciter recites an ayah once, then the very next ayah is the user's to
/// recall — no pause between the two. [userReview] is optional (Subac
/// Settings) and sits between a user ayah and the next reciter ayah. Without
/// it, a user ayah is followed straight by the next reciter ayah, the reciter
/// simply beginning being its own cue.
///
/// [paused] is not a phase of its own — a session is paused *within*
/// whichever of these it is on, and resumes into the same one. See
/// `SubacController.isPaused`.
enum SubacPhase {
  /// The reciter's own recorded audio is playing this ayah; the ordinary
  /// playing-ayah highlight tracks it.
  reciterPlaying,

  /// No audio. It is the user's turn to recite this ayah aloud from memory —
  /// their ayah stays hidden under the curtain throughout. Lasts as long as
  /// the ayah's own recitation would, divided by the current playback speed.
  userReading,

  /// No audio. The user's turn is over and their ayah has now been revealed;
  /// the session holds here for a fixed five seconds so the reader can check
  /// what they recited against the text before the next ayah begins. Only
  /// reached when Subac Settings' review option is set to review (not skip),
  /// and never on the range's very last ayah.
  userReview,

  /// Every ayah in the range has been taken. Nothing is playing or pending.
  completed,
}
