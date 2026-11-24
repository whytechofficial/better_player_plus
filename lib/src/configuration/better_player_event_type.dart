///Supported event types
enum BetterPlayerEventType {
  initialized,
  preRollEnded,
  play,
  pause,
  seekTo,
  openFullscreen,
  hideFullscreen,
  setVolume,
  progress,
  finished,
  exception,
  controlsVisible,
  controlsHiddenStart,
  controlsHiddenEnd,
  setSpeed,
  changedSubtitles,
  changedTrack,
  changedAudioTrack,
  changedPlayerVisibility,
  changedResolution,
  pipStart,
  pipStop,
  setupDataSource,
  bufferingStart,
  bufferingUpdate,
  bufferingEnd,
  changedPlaylistItem,

  /// A batch of network bytes the player downloaded. Parameters: `bytes`, the
  /// batch, and `totalBytes`, everything counted so far.
  networkUsage,

  /// The native track mapping proved no video track can render for this
  /// source (tracks discovered, nothing selected), so no frame can ever
  /// arrive. Live TV ends the stall with "channel unavailable" instead
  /// of spinning.
  noPlayableVideoTrack,
}
