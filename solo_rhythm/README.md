# SoloRhythm

Music rhythm (spectrum-style) visualizer overlay for the Solo jailbreak tweak.
Position, size, color, style and more are adjustable live from Solo's
Settings → Media page.

- Injected into SpringBoard only; overlay window, touch-through by default.
- Playback state and artwork come from MediaRemote (dlopen, private).
- v1 levels are a simulated spectrum (beat envelope + smoothed waves), not
  real audio data. `SXRhythmLevelProvider` is the seam where a real source
  (libmitsuha6 / AudioSnapshotServer2) can plug in later.
- Settings domain: `com.oakstheawesome.solo`, keys prefixed `sxRhythm`,
  reloaded via Darwin notification `com.oakstheawesome.solo/ReloadPrefs`.

Build: `bash build/build.sh` on macOS with Xcode (arm64+arm64e, iOS 15+,
ldid ad-hoc signed). CI: `.github/workflows/build-solo-rhythm.yml`.
