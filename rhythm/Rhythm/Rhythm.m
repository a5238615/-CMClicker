// Rhythm — standalone music rhythm (spectrum-style) visualizer overlay.
// v1.5.8: performance pass (lag/heat): frame rate capped at
// 30 fps playing / 15 fps resident (frameRateMode eco: 20/10),
// levels travel as C buffers (no NSNumber boxing), provider
// coefficients + gaussian table cached, palette/glass colors
// cached and indexed directly, glass shapes drawn with CG
// paths (no per-bar UIBezierPath/UIColor allocation), particle
// layer redraws only its dirty rect at 2x scale, spawn capped
// per frame, timers/island/mount/MediaRemote checks throttled.
// Mounting/passthrough/visuals unchanged from v1.5.7.
// v1.5.7: in-app passthrough fix. v1.5.6's higher SpringBoard
// host window restored "always show" inside apps but swallowed
// touches there (same class of problem as the status-bar
// window); the desktop main-window mount passed through fine.
// v1.5.7 keeps home/lock on the main window untouched and,
// only for scope=always with a foreground app, moves the
// container into a dedicated RHPassthroughWindow: hitTest
// returns nil, pointInside returns NO, interaction disabled
// on window/root VC/container/subviews, never made key (shown
// via hidden=NO only), level just below the status bar.
// v1.5.6: "always show" fix. v1.5.5 (UIView container in
// the SpringBoard MAIN window) is verified on device: no
// crash, no touch blocking, home/lock fine — but a
// foreground app scene composites above the main window,
// so display scope "always" was covered inside apps.
// v1.5.6 keeps the main-window mount for home/lock and
// migrates the same non-interactive container to a higher
// full-screen SpringBoard window only while scope=always
// and an app is foreground (status-bar window still
// excluded: it intercepted touches in v1.5.3; no suitable
// high window = fall back to the main window). No own
// UIWindow, no CALayer rendering (v1.5.4 Safe Mode), no
// dragging; mounting guarded/reentrancy-safe.
// v1.5.1: particle window clipped to the screen and rhythmTop /
// rhythmLeft derived from the actual (clipped) window origin.
// Previously a rhythm near the top pushed the particle window
// origin above the screen; the system clamped the window back
// on-screen while the internal offset stayed large, so every
// effect spawned a whole block below the rhythm. The downward
// fall-zone extension is gone (all styles trigger upward).
// v1.5.0: second independent rhythm module (module2Enabled, m2*
// keys, own position/size/style/color/glass/particles/
// avoidance).
// v1.4.7: every particle style except bubbles now triggers
// upward from the rhythm tops (stardust/snow/sparks/meteors/
// hearts/notes rise 2-3x the rhythm height); bubbles unchanged.
// v1.4.6: bubbles rise 3-4x the rhythm height (particle layer
// extended upward); particlesAlways keeps effects resident even
// with no music / rhythm hidden (display scope still applies).
// v1.4.5: particle effects from the rhythm tops, 7 styles
// (stardust / snow / sparks / bubbles / meteors / hearts / notes),
// switch + style + density/size/speed sliders in the effects section.
// v1.4.4: status-bar ring removed entirely (native status items are
// back to system display); liquid-glass material for all 8 styles
// (glass switch, default on, + glassIntensity slider).
// Package com.suifeng.rhythm. Native RootHide (iphoneos-arm64e) build:
// no hardcoded jailbreak root paths anywhere.
// v1.3.8: Mitsuha real view never shows grey columns: it starts
// hidden, Rhythm pushes its own color into it, and it fades in
// only after sustained motion (real audio data) is confirmed.
// v1.3.7: Dynamic Island avoidance is horizontal: when the rhythm
// frame overlaps the island, it slides sideways to the nearer side
// of the island (vertical position unchanged) and returns when the
// island shrinks; saved posX/posY are never changed by avoidance.
// v1.3.6: Dynamic Island avoidance (islandAvoid, default on),
// originally sliding below the island.
// v1.3.5: grey columns were the Mitsuha real view (8 wide static
// bars shown while paused / without audio data); it now shows only
// while playing with confirmed motion, simulation carries the rest.
// v1.3.4: status-bar battery ring feature removed entirely; native
// signal / Wi-Fi / battery / network items are back to stock.
// v1.3.3: capsule style background track removed (grey column
// tracks behind the capsules are gone; fill only, like diffusion).
// v1.2.8: full opacity again (simulation no longer dimmed under the
// real view; final alpha comes only from the user's opacity setting),
// center diffusion reworked so every column moves (delayed energy
// envelope carries the ripple), diffusion background track removed.
// v1.2.7: new style 7 center diffusion (ripples from center outward).
// v1.2.6: back to the v1.2.2 baseline (real-audio wiring, simulation
// underlay, status line, adaptive color) with small safe tuning only:
// bars style + modest gain on the Mitsuha config.
// v1.2.2: adaptive color vs background (see RHAdaptColor) so the
// rhythm never blends into a same-colored wallpaper/background.
// v1.2.1: real audio via libmitsuhaforever (libmitsuha6 pkg) when
// installed (see probeRealAudio); status written to realAudioStatus pref;
// otherwise the v1.1.0 realistic simulated spectrum — separate
// bass/mid/high envelopes, beat transients with random accents and
// occasional fills, slow phrase dynamics, neighbour correlation,
// fast attack / slow release and gravity peak-fall. This is still
// simulation driven by playback state, not real audio sampling.
// Playback state and artwork color come from MediaRemote.
// Settings: prefs domain com.suifeng.rhythm, reloaded live via the Darwin
// notification com.suifeng.rhythm/ReloadPrefs.

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <dlfcn.h>
#import <math.h>
#import <notify.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <mach-o/dyld.h>
#import <stdlib.h>

static NSString *const kRHPrefsDomain = @"com.suifeng.rhythm";
static NSString *const kRHReloadNotification = @"com.suifeng.rhythm/ReloadPrefs";

// ---------------------------------------------------------------------------
// Preferences
// ---------------------------------------------------------------------------

@interface RHPrefs : NSObject
@property (nonatomic) BOOL enabled;
@property (nonatomic) NSInteger style;        // 0 bars 1 wave 2 dots 3 ring 4 line 5 blocks 6 capsule 7 center diffusion
@property (nonatomic) double posX;            // 0-100, center, % of screen width
@property (nonatomic) double posY;            // 0-100, center, % of screen height
@property (nonatomic) double width;           // pt
@property (nonatomic) double height;          // pt
@property (nonatomic) NSInteger bars;         // 8-64
@property (nonatomic, copy) NSString *color;  // preset name or @"custom"/@"artwork"/@"rainbow"
@property (nonatomic) double colorR, colorG, colorB;    // 0-255
@property (nonatomic) BOOL gradient;
@property (nonatomic) double color2R, color2G, color2B; // 0-255
@property (nonatomic) double opacity;         // 10-100
@property (nonatomic) double sensitivity;     // 10-200
@property (nonatomic) BOOL mirror;
@property (nonatomic) BOOL showWhenPaused;
@property (nonatomic) BOOL draggable; // legacy key, kept for compat; dragging removed in v1.5.2
@property (nonatomic) NSInteger displayScope; // 0 home only, 1 home+lock, 2 always
@property (nonatomic) BOOL realAudio; // use libmitsuha6 real audio when available
@property (nonatomic) BOOL adaptiveColor; // keep color contrasting with background
@property (nonatomic) BOOL islandAvoid; // slide sideways around the Dynamic Island when overlapping
@property (nonatomic) BOOL glass;        // liquid-glass material (default on)
@property (nonatomic) double glassIntensity; // 0-100
@property (nonatomic) BOOL particles;    // particle effects (default on)
@property (nonatomic) NSInteger particlesStyle; // 0 stardust 1 snow 2 sparks 3 bubbles 4 meteors 5 hearts 6 notes
@property (nonatomic) double particlesDensity; // 0-100
@property (nonatomic) double particlesSize;    // 50-200 %
@property (nonatomic) double particlesSpeed;   // 50-200 %
@property (nonatomic) BOOL particlesAlways; // effects resident without music (default off)
@property (nonatomic) NSInteger frameRateMode; // 0 smooth 30/15fps, 1 eco 20/10fps (v1.5.8)
// Second rhythm module (v1.5.0), independent core settings.
@property (nonatomic) BOOL module2Enabled;
@property (nonatomic) NSInteger m2Style;
@property (nonatomic) double m2PosX, m2PosY, m2Width, m2Height;
@property (nonatomic) NSInteger m2Bars;
@property (nonatomic, copy) NSString *m2Color;
@property (nonatomic) double m2ColorR, m2ColorG, m2ColorB;
@property (nonatomic) BOOL m2Glass;
@property (nonatomic) BOOL m2Particles;
+ (instancetype)shared;
- (void)reload;
@end

static id RHCopyPref(NSString *key) {
    return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key,
                                                        (__bridge CFStringRef)kRHPrefsDomain));
}
static double RHDoublePref(NSString *key, double fallback) {
    id v = RHCopyPref(key);
    return [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : fallback;
}
static BOOL RHBoolPref(NSString *key, BOOL fallback) {
    id v = RHCopyPref(key);
    return v ? [v boolValue] : fallback;
}
static double RHClamp(double v, double lo, double hi) { return MIN(MAX(v, lo), hi); }

@implementation RHPrefs
+ (instancetype)shared {
    static RHPrefs *p;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ p = [RHPrefs new]; });
    return p;
}
- (void)reload {
    CFPreferencesAppSynchronize((__bridge CFStringRef)kRHPrefsDomain);
    _enabled        = RHBoolPref(@"enabled", YES);
    _style          = (NSInteger)RHClamp(RHDoublePref(@"style", 0), 0, 7);
    _posX           = RHClamp(RHDoublePref(@"posX", 50), 0, 100);
    _posY           = RHClamp(RHDoublePref(@"posY", 82), 0, 100);
    _width          = RHClamp(RHDoublePref(@"width", 320), 50, 430);
    _height         = RHClamp(RHDoublePref(@"height", 64), 20, 300);
    _bars           = (NSInteger)RHClamp(RHDoublePref(@"bars", 32), 8, 64);
    id color        = RHCopyPref(@"color");
    _color          = [color isKindOfClass:[NSString class]] ? color : @"artwork";
    _colorR         = RHClamp(RHDoublePref(@"colorR", 0), 0, 255);
    _colorG         = RHClamp(RHDoublePref(@"colorG", 200), 0, 255);
    _colorB         = RHClamp(RHDoublePref(@"colorB", 255), 0, 255);
    _gradient       = RHBoolPref(@"gradient", NO);
    _color2R        = RHClamp(RHDoublePref(@"color2R", 255), 0, 255);
    _color2G        = RHClamp(RHDoublePref(@"color2G", 45), 0, 255);
    _color2B        = RHClamp(RHDoublePref(@"color2B", 149), 0, 255);
    _opacity        = RHClamp(RHDoublePref(@"opacity", 90), 10, 100);
    _sensitivity    = RHClamp(RHDoublePref(@"sensitivity", 100), 10, 200);
    _mirror         = RHBoolPref(@"mirror", YES);
    _showWhenPaused = RHBoolPref(@"showWhenPaused", NO);
    _draggable      = RHBoolPref(@"draggable", NO);
    _displayScope   = (NSInteger)RHClamp(RHDoublePref(@"displayScope", 1), 0, 2);
    _realAudio      = RHBoolPref(@"realAudio", YES);
    _adaptiveColor  = RHBoolPref(@"adaptiveColor", YES);
    _islandAvoid    = RHBoolPref(@"islandAvoid", YES);
    _glass          = RHBoolPref(@"glass", YES);
    _glassIntensity = RHClamp(RHDoublePref(@"glassIntensity", 70), 0, 100);
    _particles      = RHBoolPref(@"particles", YES);
    _particlesStyle = (NSInteger)RHClamp(RHDoublePref(@"particlesStyle", 0), 0, 6);
    _particlesDensity = RHClamp(RHDoublePref(@"particlesDensity", 50), 0, 100);
    _particlesSize  = RHClamp(RHDoublePref(@"particlesSize", 100), 50, 200);
    _particlesSpeed = RHClamp(RHDoublePref(@"particlesSpeed", 100), 50, 200);
    _particlesAlways = RHBoolPref(@"particlesAlways", NO);
    _frameRateMode = (NSInteger)RHClamp(RHDoublePref(@"frameRateMode", 0), 0, 1);
    _module2Enabled = RHBoolPref(@"module2Enabled", NO);
    _m2Style = (NSInteger)RHClamp(RHDoublePref(@"m2Style", 6), 0, 7);
    _m2PosX = RHClamp(RHDoublePref(@"m2PosX", 50), 0, 100);
    _m2PosY = RHClamp(RHDoublePref(@"m2PosY", 18), 0, 100);
    _m2Width = RHClamp(RHDoublePref(@"m2Width", 240), 50, 430);
    _m2Height = RHClamp(RHDoublePref(@"m2Height", 48), 20, 300);
    _m2Bars = (NSInteger)RHClamp(RHDoublePref(@"m2Bars", 24), 8, 64);
    id m2color = RHCopyPref(@"m2Color");
    _m2Color = [m2color isKindOfClass:[NSString class]] ? m2color : @"cyan";
    _m2ColorR = RHClamp(RHDoublePref(@"m2ColorR", 255), 0, 255);
    _m2ColorG = RHClamp(RHDoublePref(@"m2ColorG", 45), 0, 255);
    _m2ColorB = RHClamp(RHDoublePref(@"m2ColorB", 149), 0, 255);
    _m2Glass = RHBoolPref(@"m2Glass", YES);
    _m2Particles = RHBoolPref(@"m2Particles", YES);
}
@end

// ---------------------------------------------------------------------------
// Level provider (v1.1.0): realistic simulated spectrum.
//
// No audio is sampled. The simulation layers separate bass / mid /
// high envelopes over a beat grid (~115-130 BPM with slight tempo
// drift): kick-like bass transients with random per-beat accents,
// offbeat high-frequency ticks, occasional stronger fill beats and
// slow phrase-level dynamics swells, so it breathes like music
// instead of looping like a sine wave. Neighbouring bands are
// correlated (real spectra are smooth across frequency), then each
// bar runs fast attack / slow release with a peak-hold that falls
// under gravity. All output is clamped to 0-1.
// ---------------------------------------------------------------------------

@interface RHLevelProvider : NSObject
@property (nonatomic) BOOL playing;
- (const double *)levelsBufferForCount:(NSInteger)count time:(CFTimeInterval)t
                            sensitivity:(double)sensitivity;
@end

static double RHGauss(double x) {
    // exp(-x^2) via a 0.05-step table; x beyond 3 is ~0.
    static double table[61];
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        for (int i = 0; i <= 60; i++) {
            double v = i * 0.05;
            table[i] = exp(-v * v);
        }
    });
    double ax = fabs(x);
    if (ax >= 3.0) return 0;
    return table[(NSInteger)(ax * 20.0 + 0.5)];
}
@implementation RHLevelProvider {
    // v1.4.7 perf: plain C buffers, no NSNumber boxing per band.
    double _smoothed[64];
    double _peaks[64];
    double _seeds[64];
    double _outBuf[64]; // reused output, no NSNumber boxing (v1.5.8)
    // Cached per-count coefficients (v1.5.8): recomputed only
    // when the bar count changes, not every frame.
    NSInteger _coefCount;
    double _bassK[64], _snareK[64], _midK[64], _midPhase[64];
    double _highK[64], _highPhase[64], _jitterPhase[64];
    double _beatPhase;      // 0-1 within the current beat
    double _beatInterval;   // seconds per beat, drifts slowly
    double _beatAccent;     // random strength of the current beat
    NSInteger _beatCount;
    double _dynamics;       // slow phrase swell, ~0.65-1.15
    double _dynamicsTarget;
    CFTimeInterval _nextDynamicsAt;
    double _noteCenter;     // wandering melodic bump centre (0-1)
    double _noteStrength;   // current note envelope
    CFTimeInterval _nextNoteAt;
    double _snare;          // snare/clap burst on beats 2 and 4
    CFTimeInterval _lastT;
}
- (instancetype)init {
    if ((self = [super init])) {
        for (int i = 0; i < 64; i++) {
            _smoothed[i] = 0;
            _peaks[i] = 0;
            _seeds[i] = (double)arc4random_uniform(1000) / 1000.0;
        }
        _beatInterval = 0.49; // ~122 BPM
        _beatAccent = 1.0;
        _dynamics = 0.9;
        _dynamicsTarget = 0.9;
        _noteCenter = 0.42;
        _noteStrength = 0;
    }
    return self;
}

- (const double *)levelsBufferForCount:(NSInteger)count time:(CFTimeInterval)t
                            sensitivity:(double)sensitivity {
    count = MIN(MAX(count, 1), 64);
    if (!isfinite(sensitivity)) sensitivity = 100;
    double scale = RHClamp(sensitivity, 10, 200) / 100.0;
    double dt = _lastT > 0 ? MIN(MAX(t - _lastT, 0.0), 0.1) : 0.016;
    _lastT = t;

    double beat = 0, offbeat = 0;
    if (self.playing) {
        // Beat grid with per-beat random accent; every ~16 beats a
        // stronger fill, and the tempo drifts a little over time.
        _beatPhase += dt / _beatInterval;
        if (_beatPhase >= 1.0) {
            _beatPhase -= floor(_beatPhase);
            _beatCount++;
            _beatAccent = 0.55 + (double)arc4random_uniform(700) / 1000.0;
            if (_beatCount % 16 == 15) _beatAccent *= 1.35; // fill
            if (_beatCount % 32 == 0) {
                _beatInterval = 0.46 + (double)arc4random_uniform(60) / 1000.0;
            }
        }
        // Kick: very sharp transient, then a short sub tail.
        beat = (exp(-_beatPhase * 11.0) * 1.15 +
                exp(-_beatPhase * 3.5) * 0.35) * _beatAccent;
        double offbeatPhase = fmod(_beatPhase + 0.5, 1.0);
        offbeat = exp(-offbeatPhase * 10.0) * 0.5;
        // Snare/clap on beats 2 and 4 of the bar: mid-high burst.
        BOOL snareBeat = (_beatCount % 4 == 1 || _beatCount % 4 == 3);
        _snare = snareBeat ? exp(-_beatPhase * 8.0) * (0.55 + 0.3 * _beatAccent) : 0;
        // Melodic notes: discrete events at random-walk pitch, each
        // with its own decay, instead of continuous sine wandering.
        if (t >= _nextNoteAt) {
            _nextNoteAt = t + 0.12 + (double)arc4random_uniform(380) / 1000.0;
            _noteCenter = RHClamp(_noteCenter +
                ((double)arc4random_uniform(1000) / 1000.0 - 0.5) * 0.45,
                0.12, 0.88);
            _noteStrength = 0.45 + (double)arc4random_uniform(650) / 1000.0;
        }
        _noteStrength *= exp(-dt * 5.5);
        // Phrase dynamics: ease toward a new swell target every
        // few seconds so verses/choruses feel different.
        if (t >= _nextDynamicsAt) {
            _nextDynamicsAt = t + 3.0 + (double)arc4random_uniform(4000) / 1000.0;
            // Occasional breakdown (quiet) or chorus (loud) sections.
            double roll = (double)arc4random_uniform(1000) / 1000.0;
            _dynamicsTarget = roll < 0.15 ? 0.38 + roll
                            : roll > 0.85 ? 1.15 + (roll - 0.85)
                            : 0.65 + (double)arc4random_uniform(500) / 1000.0;
        }
        _dynamics += (_dynamicsTarget - _dynamics) * MIN(dt * 0.35, 1.0);
    }

    if (_coefCount != count) {
        _coefCount = count;
        for (NSInteger i = 0; i < count; i++) {
            double frac = count > 1 ? (double)i / (double)(count - 1) : 0;
            double seed = _seeds[i % 64];
            _bassK[i] = exp(-frac * 3.4);
            _snareK[i] = RHGauss((frac - 0.58) / 0.26);
            _midK[i] = RHGauss((frac - 0.42) / 0.30);
            _midPhase[i] = seed * 31.0;
            _highK[i] = pow(frac, 1.6);
            _highPhase[i] = frac * 26.0 + seed * 7.0;
            _jitterPhase[i] = seed * 91.0;
            (void)seed;
        }
    }
    double targets[64];
    for (NSInteger i = 0; i < count; i++) {
        double frac = count > 1 ? (double)i / (double)(count - 1) : 0;
        double seed = _seeds[i % 64];
        double bass = _bassK[i] * (0.22 + 0.95 * beat);
        double snare = _snareK[i] * _snare;
        double note = RHGauss((frac - _noteCenter) / 0.13) * _noteStrength;
        double harmonic = RHGauss((frac - MIN(_noteCenter + 0.22, 0.97)) / 0.09)
                          * _noteStrength * 0.35;
        double mid = _midK[i] *
                     (0.16 + 0.22 * (0.5 + 0.5 * sin(t * (2.2 + seed * 3.0) + _midPhase[i])));
        double high = _highK[i] *
                      (0.14 + 0.65 * offbeat) *
                      (0.5 + 0.5 * sin(t * (9.0 + seed * 11.0) + _highPhase[i]));
        double jitter = 0.05 * sin(t * (23.0 + seed * 29.0) + _jitterPhase[i]);
        double v = self.playing
            ? RHClamp((bass + snare + note + harmonic + mid + high + jitter)
                      * 0.68 * _dynamics * scale, 0.015, 1.0)
            : 0.0;
        targets[i] = v;
    }
    // Neighbour correlation: real spectra are smooth across bands.
    double raw[64];
    for (NSInteger i = 0; i < count; i++) {
        double v = targets[i] * 0.62;
        if (i > 0) v += targets[i - 1] * 0.19;
        if (i + 1 < count) v += targets[i + 1] * 0.19;
        raw[i] = RHClamp(v, 0.0, 1.0);
    }
    // Fast attack, slow release, peak-hold with gravity fall.
    // Coefficients are dt-based (v1.5.8) so motion looks the
    // same at 30/20 fps as it did at 60: 0.78/0.16 per 1/60s
    // frame == rates ~90.8/s and ~10.5/s.
    double attackK = 1.0 - exp(-dt * 90.8);
    double releaseK = 1.0 - exp(-dt * 10.5);
    double peakFall = dt * 60.0;
    for (NSInteger i = 0; i < count; i++) {
        double target = raw[i];
        double cur = _smoothed[i % 64];
        double coeff = target > cur ? attackK : releaseK;
        cur += (target - cur) * coeff;
        if (!isfinite(cur)) cur = 0;
        cur = RHClamp(cur, 0.0, 1.0);
        _smoothed[i % 64] = cur;
        double peak = _peaks[i % 64];
        peak = MAX(cur, peak - (0.012 + peak * 0.03) * peakFall);
        if (!isfinite(peak)) peak = cur;
        peak = RHClamp(peak, 0.0, 1.0);
        _peaks[i % 64] = peak;
        _outBuf[i] = RHClamp(MAX(cur, peak * 0.92), 0.0, 1.0);
    }
    return _outBuf;
}
@end

// ---------------------------------------------------------------------------
// Rendering view — styles: 0 bars, 1 wave, 2 dots, 3 ring, 4 line,
// 5 blocks, 6 capsule, 7 center diffusion (v1.2.7)
// ---------------------------------------------------------------------------


// ---------------------------------------------------------------------------
// Adaptive color (v1.2.2): keep the user's hue, push brightness away
// from the background until the WCAG contrast ratio is >= 3 (large
// graphics), plus a contrasting halo/outline as a safety net. The
// controller samples the wallpaper luminance behind the rhythm frame
// (see sampleBackgroundLuminance); -1 means unknown, in which case we
// assume a mid background and still add the outline.
// ---------------------------------------------------------------------------

static double RHLinearChannel(double c) {
    c = RHClamp(c, 0, 1);
    return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4);
}
static double RHLuminanceRGB(double r, double g, double b) {
    return 0.2126 * RHLinearChannel(r) + 0.7152 * RHLinearChannel(g) +
           0.0722 * RHLinearChannel(b);
}
static double RHContrastRatio(double lumA, double lumB) {
    double hi = MAX(lumA, lumB), lo = MIN(lumA, lumB);
    return (hi + 0.05) / (lo + 0.05);
}
static UIColor *RHAdaptColor(UIColor *color, double bgLuminance) {
    if (!color) return color;
    double bg = bgLuminance < 0 ? 0.18 : RHClamp(bgLuminance, 0, 1);
    CGFloat r, g, b, a;
    if (![color getRed:&r green:&g blue:&b alpha:&a]) return color;
    if (RHContrastRatio(RHLuminanceRGB(r, g, b), bg) >= 3.0) return color;
    CGFloat hue, sat, bri;
    if (![color getHue:&hue saturation:&sat brightness:&bri alpha:&a]) return color;
    // Push brightness away from the background: colors already
    // brighter than the background get brighter, darker ones get
    // darker (keeps saturated colors vivid on mid backgrounds). If
    // that direction cannot reach the target, try the other way.
    // Brightening desaturates a little at the top end so dark
    // saturated colors can actually reach the contrast target.
    BOOL firstDarken = RHLuminanceRGB(r, g, b) < bg;
    for (int attempt = 0; attempt < 2; attempt++) {
        BOOL darken = attempt == 0 ? firstDarken : !firstDarken;
        double lo = darken ? 0.0 : bri, hi = darken ? bri : 1.0;
        UIColor *best = nil;
        for (int i = 0; i < 24; i++) {
            double mid = (lo + hi) / 2.0;
            double s2 = sat;
            if (!darken && mid > 0.85) s2 = sat * (1.0 - (mid - 0.85) / 0.15 * 0.55);
            UIColor *cand = [UIColor colorWithHue:hue saturation:s2
                                       brightness:mid alpha:a];
            CGFloat cr, cg, cb, ca;
            [cand getRed:&cr green:&cg blue:&cb alpha:&ca];
            BOOL ok = RHContrastRatio(RHLuminanceRGB(cr, cg, cb), bg) >= 3.0;
            if (ok) {
                best = cand;
                if (darken) lo = mid; else hi = mid;
            } else {
                if (darken) hi = mid; else lo = mid;
            }
        }
        if (best) return best;
    }
    // Extreme fallback: near-black on light bg, near-white on dark bg,
    // keeping a hint of the original hue.
    return bg >= 0.10 ? [UIColor colorWithHue:hue saturation:MIN(sat, 0.6)
                                   brightness:0.08 alpha:a]
                      : [UIColor colorWithHue:hue saturation:sat * 0.35
                                   brightness:1.0 alpha:a];
}
static UIColor *RHOutlineColor(double bgLuminance) {
    double bg = bgLuminance < 0 ? 0.18 : RHClamp(bgLuminance, 0, 1);
    return bg >= 0.10 ? [UIColor colorWithWhite:0 alpha:0.55]
                      : [UIColor colorWithWhite:1 alpha:0.55];
}

@interface RHView : UIView
- (void)setLevelBuffer:(const double *)buf count:(NSInteger)count;
@property (nonatomic, strong) UIColor *primaryColor;
@property (nonatomic, strong) UIColor *secondaryColor;
@property (nonatomic) BOOL gradient;
@property (nonatomic) BOOL rainbow;   // hue-wheel colors; overrides gradient
@property (nonatomic) double huePhase; // 0-1, slowly advances for rainbow flow
@property (nonatomic) NSInteger style;
@property (nonatomic) BOOL mirror;
@property (nonatomic) BOOL adaptiveColor;   // contrast vs background (v1.2.2)
@property (nonatomic) double bgLuminance;   // 0-1, -1 = unknown
@property (nonatomic) BOOL glass;           // liquid-glass material (v1.4.4)
@property (nonatomic) double glassIntensity; // 0-100
@end

// Add a rounded rect to the current CG path (no allocation).
static void RHAddRoundedRect(CGContextRef ctx, CGRect r, CGFloat radius) {
    radius = MIN(radius, MIN(r.size.width, r.size.height) / 2);
    CGFloat x = r.origin.x, y = r.origin.y;
    CGFloat w = r.size.width, h = r.size.height;
    CGContextMoveToPoint(ctx, x + radius, y);
    CGContextAddLineToPoint(ctx, x + w - radius, y);
    CGContextAddArc(ctx, x + w - radius, y + radius, radius,
                    -M_PI_2, 0, 0);
    CGContextAddLineToPoint(ctx, x + w, y + h - radius);
    CGContextAddArc(ctx, x + w - radius, y + h - radius, radius,
                    0, M_PI_2, 0);
    CGContextAddLineToPoint(ctx, x + radius, y + h);
    CGContextAddArc(ctx, x + radius, y + h - radius, radius,
                    M_PI_2, M_PI, 0);
    CGContextAddLineToPoint(ctx, x, y + radius);
    CGContextAddArc(ctx, x + radius, y + radius, radius,
                    M_PI, M_PI * 1.5, 0);
    CGContextClosePath(ctx);
}
@implementation RHView {
    // Level history for center diffusion (style 7): snapshots of the
    // spectrum with timestamps, so columns farther from the center
    // can replay the center's motion with a distance-based delay —
    // a drum hit jumps at the center first, then the ripple travels
    // outward to both sides with natural attenuation.
    // Diffusion history as a C ring (v1.5.8, no dict/NSNumber).
    struct { double t; double levels[64]; NSInteger count; } _hist[48];
    NSInteger _histHead;  // next write slot
    NSInteger _histCount;
    double _levelBuf[64];
    NSInteger _levelCount;
    // Cached glass colors, rebuilt with the palette (v1.5.8).
    UIColor *_glassEdge, *_glassRed, *_glassCyan, *_glassBottom;
    UIColor *_glassGlow, *_glassTop, *_glassCore;
    double _energyCache[48];
    double _energyStamp[48];
    // v1.4.7 perf: 17-step color palette + parallel glass palette,
    // rebuilt only when colors/flags/hue-step actually change.
    NSArray<UIColor *> *_palette;
    NSArray<UIColor *> *_glassPalette;
    UIColor *_palPrimary, *_palSecondary;
    NSInteger _palStamp;
    NSInteger _paletteVersion;
    CGGradientRef _waveGradient;
    NSInteger _waveGradientVersion;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        _primaryColor = UIColor.whiteColor;
        _secondaryColor = UIColor.systemPinkColor;
        _bgLuminance = -1;
        _glass = YES;
        _glassIntensity = 70;
    }
    return self;
}
- (void)setLevelBuffer:(const double *)buf count:(NSInteger)count {
    count = MIN(MAX(count, 0), 64);
    _levelCount = count;
    if (buf && count) memcpy(_levelBuf, buf, sizeof(double) * count);
    if (self.style != 7 || !count) return;
    CFTimeInterval now = CACurrentMediaTime();
    NSInteger last = (_histHead + 47) % 48;
    if (_histCount && now - _hist[last].t < 0.012) {
        _hist[last].t = now;
        _hist[last].count = count;
        memcpy(_hist[last].levels, _levelBuf, sizeof(double) * count);
    } else {
        _hist[_histHead].t = now;
        _hist[_histHead].count = count;
        memcpy(_hist[_histHead].levels, _levelBuf, sizeof(double) * count);
        _histHead = (_histHead + 1) % 48;
        if (_histCount < 48) _histCount++;
    }
    // Drop entries older than the max ripple delay window.
    while (_histCount > 2) {
        NSInteger oldest = (_histHead - _histCount + 96) % 48;
        if (now - _hist[oldest].t <= 0.7) break;
        _histCount--;
    }
}
// Center-diffusion level for column i (v1.2.8 rework). The v1.2.7
// version weighted the local spectrum bin too heavily: edge columns
// mapped to near-silent treble bins and the plain weighted-average
// energy was too weak, so only the center column visibly reacted.
// Now the ripple is carried by a delayed overall energy envelope
// (peak + bass-weighted average of the delayed snapshot, gained up),
// with the mirrored local bin as a smaller component. Delay grows
// with distance from the center (0.28 s at the edges), so a drum
// hit jumps at the center first and travels outward; attenuation is
// mild (edges keep ~78%) so every column moves. Mirror on = strict
// symmetry; mirror off = slight left/right delay asymmetry.
- (double)diffusionLevelAt:(NSInteger)i count:(NSInteger)count {
    if (!count || !_levelCount) return 0;
    double frac = count > 1 ? (double)i / (double)(count - 1) : 0.5;
    double dist = fabs(frac - 0.5) * 2.0;
    double side = frac < 0.5 ? (self.mirror ? 1.0 : 0.88)
                             : (self.mirror ? 1.0 : 1.12);
    double delay = dist * 0.28 * side;
    CFTimeInterval target = CACurrentMediaTime() - delay;
    const double *snap = _levelBuf;
    NSInteger snapCount = _levelCount;
    // Oldest-to-newest scan; energy envelope cached per snapshot
    // slot in static arrays keyed by (slot,time) so the per-column
    // cost is O(1) amortized instead of O(count) (v1.5.8).
    double energy = -1;
    for (NSInteger k = 0; k < _histCount; k++) {
        NSInteger slot = (_histHead - _histCount + k + 96) % 48;
        if (_hist[slot].t <= target) {
            snap = _hist[slot].levels;
            snapCount = _hist[slot].count;
            if (_energyStamp[slot] == _hist[slot].t) {
                energy = _energyCache[slot];
            } else {
                double peak = 0, sum = 0, weight = 0;
                NSInteger n = snapCount;
                for (NSInteger j = 0; j < n; j++) {
                    double jf = n > 1 ? (double)j / (double)(n - 1) : 0;
                    double v = snap[j];
                    peak = MAX(peak, v * (1.0 - 0.35 * jf));
                    double wgt = 1.0 - 0.6 * jf;
                    sum += v * wgt;
                    weight += wgt;
                }
                double avg = weight > 0 ? sum / weight : 0;
                energy = RHClamp(0.78 * peak + 0.55 * avg, 0.0, 1.0);
                _energyCache[slot] = energy;
                _energyStamp[slot] = _hist[slot].t;
            }
        } else break;
    }
    if (energy < 0) { // no snapshot old enough: use current levels
        double peak = 0, sum = 0, weight = 0;
        NSInteger n = _levelCount;
        for (NSInteger j = 0; j < n; j++) {
            double jf = n > 1 ? (double)j / (double)(n - 1) : 0;
            double v = _levelBuf[j];
            peak = MAX(peak, v * (1.0 - 0.35 * jf));
            double wgt = 1.0 - 0.6 * jf;
            sum += v * wgt;
            weight += wgt;
        }
        double avg = weight > 0 ? sum / weight : 0;
        energy = RHClamp(0.78 * peak + 0.55 * avg, 0.0, 1.0);
        snap = _levelBuf;
        snapCount = _levelCount;
    }
    NSInteger n = snapCount;
    NSInteger idx = (NSInteger)llround(dist * 0.65 * (double)(n - 1));
    idx = MIN(MAX(idx, 0), n - 1);
    double local = snap[idx];
    double atten = 1.0 - 0.22 * dist;
    double v = (0.72 * energy + 0.32 * local) * atten;
    if (!isfinite(v)) v = 0;
    return RHClamp(v, 0.0, 1.0);
}
- (double)levelAt:(NSInteger)i count:(NSInteger)count {
    NSInteger idx = i;
    if (self.mirror && count > 1) {
        NSInteger half = (count + 1) / 2;
        idx = i < half ? i : (count - 1 - i);
        idx = (NSInteger)llround((double)idx / MAX(1, half - 1) * (count - 1));
    }
    idx = MIN(MAX(idx, 0), _levelCount - 1);
    return _levelCount ? _levelBuf[idx] : 0;
}
- (void)ensurePalette {
    NSInteger stamp = (self.rainbow ? 1 : 0) | (self.gradient ? 2 : 0) |
        (self.adaptiveColor ? 4 : 0) |
        ((NSInteger)llround(RHClamp(self.bgLuminance, -1, 1) * 50) << 3) |
        ((NSInteger)llround(self.huePhase * 36) << 10) |
        ((NSInteger)llround([self glassK] * 20) << 18);
    if (_palette && stamp == _palStamp &&
        _palPrimary == self.primaryColor && _palSecondary == self.secondaryColor)
        return;
    _palStamp = stamp;
    _palPrimary = self.primaryColor;
    _palSecondary = self.secondaryColor;
    NSMutableArray<UIColor *> *pal = [NSMutableArray arrayWithCapacity:17];
    NSMutableArray<UIColor *> *gpal = [NSMutableArray arrayWithCapacity:17];
    for (int i = 0; i <= 16; i++) {
        UIColor *c = [self computeColorAtFrac:i / 16.0];
        [pal addObject:c];
        [gpal addObject:[self glassFillColor:c]];
    }
    _palette = pal;
    _glassPalette = gpal;
    double k = [self glassK];
    _glassEdge = [UIColor colorWithWhite:1 alpha:0.25 + 0.60 * k];
    _glassRed = [UIColor colorWithRed:1 green:0.25 blue:0.35 alpha:0.38 * k];
    _glassCyan = [UIColor colorWithRed:0.2 green:0.9 blue:1 alpha:0.38 * k];
    _glassBottom = [UIColor colorWithWhite:1 alpha:0.30 * k];
    _glassGlow = [UIColor colorWithWhite:1 alpha:0.28 * k];
    _glassTop = [UIColor colorWithWhite:1 alpha:0.45 * k];
    _glassCore = [UIColor colorWithWhite:1 alpha:0.65 * k];
    _paletteVersion++;
}
// Direct palette index; caller must have run ensurePalette once
// for this draw (v1.5.8: no per-bar stamp recomputation).
- (UIColor *)paletteColorAtFrac:(double)frac {
    return _palette[(NSInteger)llround(RHClamp(frac, 0, 1) * 16)];
}
- (UIColor *)glassPaletteColorAtFrac:(double)frac {
    return _glassPalette[(NSInteger)llround(RHClamp(frac, 0, 1) * 16)];
}
- (UIColor *)colorAtFrac:(double)frac {
    [self ensurePalette];
    NSInteger idx = (NSInteger)llround(RHClamp(frac, 0, 1) * 16);
    return _palette[idx];
}
- (UIColor *)computeColorAtFrac:(double)frac {
    UIColor *base;
    if (self.rainbow) {
        double hue = frac + self.huePhase;
        hue -= floor(hue);
        base = [UIColor colorWithHue:hue saturation:0.85 brightness:1.0 alpha:1];
    } else if (!self.gradient) {
        base = self.primaryColor;
    } else {
        CGFloat r1, g1, b1, a1, r2, g2, b2, a2;
        if (![self.primaryColor getRed:&r1 green:&g1 blue:&b1 alpha:&a1] ||
            ![self.secondaryColor getRed:&r2 green:&g2 blue:&b2 alpha:&a2]) {
            base = self.primaryColor;
        } else {
            double f = RHClamp(frac, 0, 1);
            base = [UIColor colorWithRed:r1 + (r2 - r1) * f
                                   green:g1 + (g2 - g1) * f
                                    blue:b1 + (b2 - b1) * f alpha:1];
        }
    }
    return self.adaptiveColor ? RHAdaptColor(base, self.bgLuminance) : base;
}
- (void)fillGradientInPath:(UIBezierPath *)path rect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [self ensurePalette];
    if (!_waveGradient || _waveGradientVersion != _paletteVersion) {
        if (_waveGradient) CGGradientRelease(_waveGradient);
        static CGColorSpaceRef space;
        static dispatch_once_t once;
        dispatch_once(&once, ^{ space = CGColorSpaceCreateDeviceRGB(); });
        NSArray *colors;
        if (self.rainbow) {
            NSMutableArray *stops = [NSMutableArray arrayWithCapacity:7];
            for (int i = 0; i <= 6; i++)
                [stops addObject:(id)[self colorAtFrac:i / 6.0].CGColor];
            colors = stops;
        } else {
            colors = @[(id)[self colorAtFrac:0].CGColor,
                       (id)[self colorAtFrac:1].CGColor];
        }
        _waveGradient = CGGradientCreateWithColors(space, (__bridge CFArrayRef)colors, NULL);
        _waveGradientVersion = _paletteVersion;
    }
    CGContextSaveGState(ctx);
    [path addClip];
    CGContextDrawLinearGradient(ctx, _waveGradient, CGPointMake(rect.origin.x, 0),
                                CGPointMake(rect.origin.x + rect.size.width, 0), 0);
    CGContextRestoreGState(ctx);
}

// --- Liquid glass material (v1.4.5) ----------------------------------
// Simulated with gradients/strokes only (no per-frame background
// blur): translucent hue-preserving fill, white top highlight,
// inner glow, bottom refraction bright edge, red/cyan dispersion
// edge offsets and a soft shadow. glassIntensity scales every
// effect; the user's opacity (container alpha) still multiplies
// on top, so 100% keeps the glass texture without going grey.
- (double)glassK { return RHClamp(self.glassIntensity, 0, 100) / 100.0; }
- (UIColor *)glassFillColor:(UIColor *)color {
    double k = [self glassK];
    CGFloat hue, sat, bri, a;
    if ([color getHue:&hue saturation:&sat brightness:&bri alpha:&a]) {
        // Keep the hue, ease saturation a little and lift brightness
        // so the fill reads as tinted glass, not flat paint.
        return [UIColor colorWithHue:hue
                          saturation:sat * (1.0 - 0.25 * k)
                          brightness:MIN(1.0, bri + 0.12 * k)
                               alpha:1.0 - 0.42 * k];
    }
    return [color colorWithAlphaComponent:1.0 - 0.42 * k];
}
- (CGGradientRef)glassHighlightGradient {
    static CGGradientRef grad;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
        NSArray *colors = @[(id)[UIColor colorWithWhite:1 alpha:1].CGColor,
                            (id)[UIColor colorWithWhite:1 alpha:0].CGColor];
        grad = CGGradientCreateWithColors(space, (__bridge CFArrayRef)colors, NULL);
        CGColorSpaceRelease(space);
    });
    return grad;
}
// Draw one closed shape as liquid glass. simple=YES (tiny repeated
// shapes like LED blocks) skips dispersion/gradient passes.
// v1.5.8: CG paths + cached colors only; zero allocation per bar.
// Caller must have run ensurePalette (glass colors cached there).
// glassColor is the palette glass fill for this column.
- (void)drawGlassRect:(CGRect)rect radius:(CGFloat)radius
           glassColor:(UIColor *)glassColor simple:(BOOL)simple {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    double k = [self glassK];
    if (!simple && k > 0.03) {
        CGFloat off = MAX(0.6, MIN(2.0, rect.size.width * 0.06)) * k;
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, -off, 0);
        [_glassRed setStroke];
        CGContextSetLineWidth(ctx, 1.0);
        CGContextBeginPath(ctx);
        RHAddRoundedRect(ctx, rect, radius);
        CGContextStrokePath(ctx);
        CGContextRestoreGState(ctx);
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, off, 0);
        [_glassCyan setStroke];
        CGContextSetLineWidth(ctx, 1.0);
        CGContextBeginPath(ctx);
        RHAddRoundedRect(ctx, rect, radius);
        CGContextStrokePath(ctx);
        CGContextRestoreGState(ctx);
    }
    [glassColor setFill];
    CGContextBeginPath(ctx);
    RHAddRoundedRect(ctx, rect, radius);
    CGContextFillPath(ctx);
    CGContextSaveGState(ctx);
    CGContextBeginPath(ctx);
    RHAddRoundedRect(ctx, rect, radius);
    CGContextClip(ctx);
    if (!simple) {
        CGContextSetAlpha(ctx, 0.55 * k);
        CGContextDrawLinearGradient(ctx, [self glassHighlightGradient],
            CGPointMake(rect.origin.x, rect.origin.y),
            CGPointMake(rect.origin.x, rect.origin.y + rect.size.height * 0.55), 0);
        CGContextSetAlpha(ctx, 1);
        CGFloat bh = MAX(2.0, rect.size.height * 0.16);
        [_glassBottom setFill];
        CGContextFillRect(ctx, CGRectMake(rect.origin.x,
                                          CGRectGetMaxY(rect) - bh,
                                          rect.size.width, bh));
        [_glassGlow setStroke];
        CGContextSetLineWidth(ctx, MAX(2.0, MIN(5.0, rect.size.width * 0.35)));
        CGContextBeginPath(ctx);
        RHAddRoundedRect(ctx, rect, radius);
        CGContextStrokePath(ctx);
    } else {
        CGFloat th = MAX(1.0, rect.size.height * 0.32);
        [_glassTop setFill];
        CGContextFillRect(ctx, CGRectMake(rect.origin.x, rect.origin.y,
                                          rect.size.width, th));
    }
    CGContextRestoreGState(ctx);
    [_glassEdge setStroke];
    CGContextSetLineWidth(ctx, 1.0);
    CGContextBeginPath(ctx);
    RHAddRoundedRect(ctx, rect, radius);
    CGContextStrokePath(ctx);
}
// Stroke one segment as a glass tube (line/ring styles).
- (void)strokeGlassSegmentFrom:(CGPoint)p0 to:(CGPoint)p1
                         width:(CGFloat)width glassColor:(UIColor *)glassColor {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    double k = [self glassK];
    CGContextSetLineCap(ctx, kCGLineCapRound);
    // v1.4.7 perf: dispersion ghosts only when segments are few.
    if (k > 0.03 && _levelCount <= 20) {
        CGFloat off = MAX(0.6, width * 0.18) * k;
        [_glassRed setStroke];
        CGContextSetLineWidth(ctx, width);
        CGContextBeginPath(ctx);
        CGContextMoveToPoint(ctx, p0.x - off, p0.y);
        CGContextAddLineToPoint(ctx, p1.x - off, p1.y);
        CGContextStrokePath(ctx);
        [_glassCyan setStroke];
        CGContextBeginPath(ctx);
        CGContextMoveToPoint(ctx, p0.x + off, p0.y);
        CGContextAddLineToPoint(ctx, p1.x + off, p1.y);
        CGContextStrokePath(ctx);
    }
    [glassColor setStroke];
    CGContextSetLineWidth(ctx, width);
    CGContextBeginPath(ctx);
    CGContextMoveToPoint(ctx, p0.x, p0.y);
    CGContextAddLineToPoint(ctx, p1.x, p1.y);
    CGContextStrokePath(ctx);
    // White specular core, offset toward the light (up-left).
    [_glassCore setStroke];
    CGContextSetLineWidth(ctx, MAX(1.0, width * 0.34));
    CGContextBeginPath(ctx);
    CGContextMoveToPoint(ctx, p0.x - width * 0.14, p0.y - width * 0.14);
    CGContextAddLineToPoint(ctx, p1.x - width * 0.14, p1.y - width * 0.14);
    CGContextStrokePath(ctx);
}

- (void)drawRect:(CGRect)rect {
    NSInteger count = _levelCount;
    if (count == 0) return;
    [self ensurePalette]; // once per draw; loops index directly
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGFloat w = rect.size.width, h = rect.size.height;
    // No context shadow (v1.4.7), no per-bar allocation (v1.5.8).

    if (self.style == 1) { // wave (filled)
        UIBezierPath *path = [UIBezierPath bezierPath];
        [path moveToPoint:CGPointMake(0, h)];
        double prevLevel = [self levelAt:0 count:count];
        for (NSInteger i = 0; i < count; i++) {
            CGFloat x = count > 1 ? w * i / (count - 1) : w / 2;
            double lv = [self levelAt:i count:count];
            CGFloat y = h - (CGFloat)lv * h;
            if (i == 0) [path addLineToPoint:CGPointMake(x, y)];
            else {
                CGFloat px = w * (i - 1) / (count - 1);
                CGFloat py = h - (CGFloat)prevLevel * h;
                [path addQuadCurveToPoint:CGPointMake(x, y)
                             controlPoint:CGPointMake((px + x) / 2, py)];
            }
            prevLevel = lv;
        }
        [path addLineToPoint:CGPointMake(w, h)];
        [path closePath];
        if (self.glass) {
            CGContextSaveGState(ctx);
            CGContextSetAlpha(ctx, 1.0 - 0.42 * [self glassK]);
            [self fillGradientInPath:path rect:rect];
            CGContextRestoreGState(ctx);
            [path addClip];
            CGContextSetAlpha(ctx, 0.40 * [self glassK]);
            CGContextDrawLinearGradient(ctx, [self glassHighlightGradient],
                CGPointMake(0, 0), CGPointMake(0, h * 0.6), 0);
            CGContextSetAlpha(ctx, 1);
            [_glassEdge setStroke];
            path.lineWidth = 1.0;
            [path stroke];
        } else {
            [self fillGradientInPath:path rect:rect];
        }
        return;
    }

    if (self.style == 4) { // line
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextSetLineJoin(ctx, kCGLineJoinRound);
        CGFloat lineW = MAX(2.0, h * 0.045);
        CGContextSetLineWidth(ctx, lineW);
        double prevLevel = [self levelAt:0 count:count];
        for (NSInteger i = 1; i < count; i++) {
            CGFloat x0 = w * (i - 1) / (count - 1);
            CGFloat y0 = h - (CGFloat)prevLevel * (h - 4) - 2;
            double lv = [self levelAt:i count:count];
            CGFloat x1 = w * i / (count - 1);
            CGFloat y1 = h - (CGFloat)lv * (h - 4) - 2;
            double frac = (double)i / (count - 1);
            if (self.glass) {
                [self strokeGlassSegmentFrom:CGPointMake(x0, y0)
                                          to:CGPointMake(x1, y1)
                                       width:lineW
                                  glassColor:[self glassPaletteColorAtFrac:frac]];
            } else {
                [[self paletteColorAtFrac:frac] setStroke];
                CGContextBeginPath(ctx);
                CGContextMoveToPoint(ctx, x0, y0);
                CGContextAddLineToPoint(ctx, x1, y1);
                CGContextStrokePath(ctx);
            }
            prevLevel = lv;
        }
        return;
    }

    if (self.style == 3) { // ring
        CGPoint center = CGPointMake(w / 2, h / 2);
        CGFloat maxR = MIN(w, h) / 2;
        CGFloat baseR = maxR * 0.45;
        CGFloat amp = maxR * 0.52;
        CGFloat ringW = MAX(2.0, (2 * M_PI * baseR / count) * 0.55);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        for (NSInteger i = 0; i < count; i++) {
            double level = [self levelAt:i count:count];
            CGFloat angle = (CGFloat)(i / (double)count * 2 * M_PI - M_PI_2);
            CGFloat r2 = baseR + MAX(2.0, (CGFloat)level * amp);
            double frac = (double)i / count;
            CGPoint rp0 = CGPointMake(center.x + cos(angle) * baseR,
                                      center.y + sin(angle) * baseR);
            CGPoint rp1 = CGPointMake(center.x + cos(angle) * r2,
                                      center.y + sin(angle) * r2);
            if (self.glass) {
                [self strokeGlassSegmentFrom:rp0 to:rp1 width:ringW
                                  glassColor:[self glassPaletteColorAtFrac:frac]];
            } else {
                [[self paletteColorAtFrac:frac] setStroke];
                CGContextSetLineWidth(ctx, ringW);
                CGContextBeginPath(ctx);
                CGContextMoveToPoint(ctx, rp0.x, rp0.y);
                CGContextAddLineToPoint(ctx, rp1.x, rp1.y);
                CGContextStrokePath(ctx);
            }
        }
        return;
    }

    CGFloat slot = w / count;
    BOOL simple = count > 16;
    for (NSInteger i = 0; i < count; i++) {
        BOOL diffusion = (self.style == 7);
        double level = diffusion ? [self diffusionLevelAt:i count:count]
                                 : [self levelAt:i count:count];
        CGFloat cx = slot * i + slot / 2;
        double colorFrac = diffusion
            ? fabs((count > 1 ? (double)i / (double)(count - 1) : 0.5) - 0.5) * 2.0
            : (count > 1 ? (double)i / (double)(count - 1) : 0);
        if (diffusion || self.style == 6) { // centered capsules
            CGFloat bw = MAX(3.0, slot * 0.58);
            CGFloat fh = MAX(bw, (CGFloat)level * (h - 2));
            CGRect fill = CGRectMake(cx - bw / 2, (h - fh) / 2, bw, fh);
            if (self.glass) {
                [self drawGlassRect:fill radius:bw / 2
                         glassColor:[self glassPaletteColorAtFrac:colorFrac]
                             simple:simple];
            } else {
                [[self paletteColorAtFrac:colorFrac] setFill];
                CGContextBeginPath(ctx);
                RHAddRoundedRect(ctx, fill, bw / 2);
                CGContextFillPath(ctx);
            }
        } else if (self.style == 2) { // dots
            CGFloat r = MAX(1.5, slot * 0.32 * (0.35 + 0.65 * level));
            CGFloat cy = h - (CGFloat)level * (h - r * 2) - r;
            CGRect dot = CGRectMake(cx - r, cy - r, r * 2, r * 2);
            if (self.glass) {
                [self drawGlassRect:dot radius:r
                         glassColor:[self glassPaletteColorAtFrac:colorFrac]
                             simple:simple];
            } else {
                [[self paletteColorAtFrac:colorFrac] setFill];
                CGContextFillEllipseInRect(ctx, dot);
            }
        } else if (self.style == 5) { // blocks
            NSInteger rows = 10;
            CGFloat bw = MAX(2.0, slot * 0.72);
            CGFloat rowH = h / rows;
            CGFloat bh = MAX(2.0, rowH * 0.68);
            NSInteger lit = MAX(1, (NSInteger)llround(level * rows));
            CGFloat radius = MIN(3.0, bh / 2);
            // One batched CG path per column (fill/highlight/edge).
            if (self.glass) {
                [[self glassPaletteColorAtFrac:colorFrac] setFill];
            } else {
                [[self paletteColorAtFrac:colorFrac] setFill];
            }
            CGContextBeginPath(ctx);
            for (NSInteger row = 0; row < lit; row++) {
                CGFloat y = h - (row + 1) * rowH + (rowH - bh) / 2;
                RHAddRoundedRect(ctx, CGRectMake(cx - bw / 2, y, bw, bh), radius);
            }
            CGContextFillPath(ctx);
            if (self.glass) {
                CGContextSaveGState(ctx);
                CGContextBeginPath(ctx);
                for (NSInteger row = 0; row < lit; row++) {
                    CGFloat y = h - (row + 1) * rowH + (rowH - bh) / 2;
                    RHAddRoundedRect(ctx, CGRectMake(cx - bw / 2, y, bw, bh), radius);
                }
                CGContextClip(ctx);
                [_glassTop setFill];
                CGFloat th = MAX(1.0, bh * 0.32);
                for (NSInteger row = 0; row < lit; row++) {
                    CGFloat y = h - (row + 1) * rowH + (rowH - bh) / 2;
                    CGContextFillRect(ctx, CGRectMake(cx - bw / 2, y, bw, th));
                }
                CGContextRestoreGState(ctx);
                [_glassEdge setStroke];
                CGContextSetLineWidth(ctx, 1.0);
                CGContextBeginPath(ctx);
                for (NSInteger row = 0; row < lit; row++) {
                    CGFloat y = h - (row + 1) * rowH + (rowH - bh) / 2;
                    RHAddRoundedRect(ctx, CGRectMake(cx - bw / 2, y, bw, bh), radius);
                }
                CGContextStrokePath(ctx);
            }
        } else { // bars
            CGFloat bw = MAX(2.0, slot * 0.62);
            CGFloat bh = MAX(2.0, (CGFloat)level * h);
            CGRect bar = CGRectMake(cx - bw / 2, h - bh, bw, bh);
            if (self.glass) {
                [self drawGlassRect:bar radius:bw / 2
                         glassColor:[self glassPaletteColorAtFrac:colorFrac]
                             simple:simple];
            } else {
                [[self paletteColorAtFrac:colorFrac] setFill];
                CGContextBeginPath(ctx);
                RHAddRoundedRect(ctx, bar, bw / 2);
                CGContextFillPath(ctx);
            }
        }
    }
}
@end


// ---------------------------------------------------------------------------
// Particle effects (v1.4.5-v1.4.7): a touch-transparent sibling
// layer under the rhythm view, extended upward 3.4x the rhythm
// height (rhythmTop = upward extension) so every style can rise
// 2-3x the rhythm height (bubbles 3-4x); window clipped to the
// screen with offsets derived from the clipped origin (v1.5.1).
// Same displayLink frame (controller calls setNeedsDisplay in
// tick:), pooled particles capped at 100, no extra timers.
// 7 styles, all triggered upward from the rhythm tops:
// 0 stardust rising, 1 snow floating up, 2 sparks spraying up,
// 3 bubbles rising, 4 meteors streaking up, 5 hearts floating
// up, 6 music notes floating up. Density/size/speed sliders
// apply to all; color follows the rhythm color.
// ---------------------------------------------------------------------------

@interface RHParticleView : UIView
- (void)setLevelBuffer:(const double *)buf count:(NSInteger)count;
- (void)invalidateParticles;
@property (nonatomic, strong) UIColor *primaryColor;
@property (nonatomic, strong) UIColor *secondaryColor;
@property (nonatomic) BOOL gradient;
@property (nonatomic) BOOL rainbow;
@property (nonatomic) double huePhase;
@property (nonatomic) NSInteger style;
@property (nonatomic) BOOL mirror;
@property (nonatomic) BOOL adaptiveColor;
@property (nonatomic) double bgLuminance;
@property (nonatomic) BOOL glass;
@property (nonatomic) BOOL particlesEnabled;
@property (nonatomic) NSInteger particlesStyle;
@property (nonatomic) double particlesDensity; // 0-100
@property (nonatomic) double particlesSize;    // 50-200
@property (nonatomic) double particlesSpeed;   // 50-200
@property (nonatomic) BOOL playing;
@property (nonatomic) BOOL constantRate;       // resident mode, no music: moderate steady spawn
@property (nonatomic) CGFloat rhythmHeight;    // rhythm height within the layer
@property (nonatomic) CGFloat rhythmWidth;     // rhythm width within the layer
@property (nonatomic) CGFloat rhythmTop;       // y of rhythm top within the layer
@property (nonatomic) CGFloat rhythmLeft;      // x of rhythm left within the layer
- (void)clearParticles;
- (BOOL)hasParticles;
@end

static double RHRand(void) { return (double)arc4random() / 4294967295.0; }

// v1.4.7 perf: particles are plain C structs in a fixed array —
// no NSDictionary/NSNumber boxing per particle per frame.
typedef struct {
    double x, y, vx, vy, age, life, size, frac, bright, phase, rot, vr;
} RHParticle;
#define RH_MAX_PARTICLES 100

@implementation RHParticleView {
    RHParticle _pool[RH_MAX_PARTICLES];
    NSInteger _poolCount;
    CFTimeInterval _lastTime;
    double _spawnAcc;
    NSInteger _lastStyle;
    NSArray<UIColor *> *_palette;
    UIColor *_palPrimary, *_palSecondary;
    NSInteger _palStamp;
    double _levelBuf[64];
    NSInteger _levelCount;
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        // Soft particles rasterize fine at 2x (v1.5.8): the layer
        // is large (rhythm + 340pt up), 3x redraw was a heat source.
        self.contentScaleFactor = MIN(UIScreen.mainScreen.scale, 2.0);
        _primaryColor = UIColor.whiteColor;
        _secondaryColor = UIColor.systemPinkColor;
        _bgLuminance = -1;
        _particlesEnabled = YES;
        _particlesDensity = 50;
        _particlesSize = 100;
        _particlesSpeed = 100;
        _lastStyle = -1;
    }
    return self;
}
- (void)clearParticles { _poolCount = 0; _spawnAcc = 0; }
- (void)setLevelBuffer:(const double *)buf count:(NSInteger)count {
    count = MIN(MAX(count, 0), 64);
    _levelCount = count;
    if (buf && count) memcpy(_levelBuf, buf, sizeof(double) * count);
}
// Redraw only the particles' bounding box (+ spawn strip), not
// the whole tall layer (v1.5.8).
- (void)invalidateParticles {
    if (!_poolCount) {
        [self setNeedsDisplayInRect:CGRectMake(
            self.rhythmLeft, self.rhythmTop,
            self.rhythmWidth, self.rhythmHeight)];
        return;
    }
    double minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9;
    for (NSInteger i = 0; i < _poolCount; i++) {
        double m = _pool[i].size * 3.0 + 28.0;
        minX = MIN(minX, _pool[i].x - m);
        minY = MIN(minY, _pool[i].y - m);
        maxX = MAX(maxX, _pool[i].x + m);
        maxY = MAX(maxY, _pool[i].y + m);
    }
    CGRect dirty = CGRectMake(minX, minY, maxX - minX, maxY - minY);
    dirty = CGRectUnion(dirty, CGRectMake(self.rhythmLeft, self.rhythmTop,
                                          self.rhythmWidth, self.rhythmHeight));
    [self setNeedsDisplayInRect:CGRectIntersection(dirty, self.bounds)];
}
- (BOOL)hasParticles { return _poolCount > 0; }
- (double)levelAt:(NSInteger)i count:(NSInteger)count {
    NSInteger idx = i;
    if (self.mirror && count > 1) {
        NSInteger half = (count + 1) / 2;
        idx = i < half ? i : (count - 1 - i);
        idx = (NSInteger)llround((double)idx / MAX(1, half - 1) * (count - 1));
    }
    idx = MIN(MAX(idx, 0), _levelCount - 1);
    return _levelCount ? _levelBuf[idx] : 0;
}
- (void)ensurePalette {
    NSInteger stamp = (self.rainbow ? 1 : 0) | (self.gradient ? 2 : 0) |
        (self.adaptiveColor ? 4 : 0) |
        ((NSInteger)llround(RHClamp(self.bgLuminance, -1, 1) * 50) << 3) |
        ((NSInteger)llround(self.huePhase * 36) << 10);
    if (!_palette || stamp != _palStamp ||
        _palPrimary != self.primaryColor || _palSecondary != self.secondaryColor) {
        _palStamp = stamp;
        _palPrimary = self.primaryColor;
        _palSecondary = self.secondaryColor;
        NSMutableArray<UIColor *> *pal = [NSMutableArray arrayWithCapacity:17];
        for (int i = 0; i <= 16; i++) [pal addObject:[self computeColorAtFrac:i / 16.0]];
        _palette = pal;
    }
}
- (UIColor *)paletteColorAtFrac:(double)frac {
    return _palette[(NSInteger)llround(RHClamp(frac, 0, 1) * 16)];
}
- (UIColor *)computeColorAtFrac:(double)frac {
    UIColor *base;
    if (self.rainbow) {
        double hue = frac + self.huePhase;
        hue -= floor(hue);
        base = [UIColor colorWithHue:hue saturation:0.85 brightness:1.0 alpha:1];
    } else if (!self.gradient) {
        base = self.primaryColor;
    } else {
        CGFloat r1, g1, b1, a1, r2, g2, b2, a2;
        if (![self.primaryColor getRed:&r1 green:&g1 blue:&b1 alpha:&a1] ||
            ![self.secondaryColor getRed:&r2 green:&g2 blue:&b2 alpha:&a2]) {
            base = self.primaryColor;
        } else {
            double f = RHClamp(frac, 0, 1);
            base = [UIColor colorWithRed:r1 + (r2 - r1) * f
                                   green:g1 + (g2 - g1) * f
                                    blue:b1 + (b2 - b1) * f alpha:1];
        }
    }
    return self.adaptiveColor ? RHAdaptColor(base, self.bgLuminance) : base;
}
// Top point of one rhythm element (spawn origin), per style geometry.
- (CGPoint)topPointForIndex:(NSInteger)i count:(NSInteger)count
                      width:(CGFloat)w height:(CGFloat)h level:(double)level {
    if (self.style == 3) { // ring: outer tip
        CGPoint center = CGPointMake(w / 2, h / 2);
        CGFloat maxR = MIN(w, h) / 2;
        CGFloat r2 = maxR * 0.45 + MAX(2.0, (CGFloat)level * maxR * 0.52);
        CGFloat angle = (CGFloat)(i / (double)count * 2 * M_PI - M_PI_2);
        return CGPointMake(center.x + cos(angle) * r2, center.y + sin(angle) * r2);
    }
    if (self.style == 1 || self.style == 4) { // wave / line contour
        CGFloat x = count > 1 ? w * i / (count - 1) : w / 2;
        return CGPointMake(x, h - (CGFloat)level * (h - 4) - 2);
    }
    CGFloat slot = w / count;
    CGFloat cx = slot * i + slot / 2;
    if (self.style == 6 || self.style == 7) { // capsule / diffusion: centered
        CGFloat fh = MAX(3.0, (CGFloat)level * (h - 2));
        return CGPointMake(cx, (h - fh) / 2);
    }
    if (self.style == 2) { // dots
        CGFloat r = MAX(1.5, slot * 0.32 * (0.35 + 0.65 * level));
        return CGPointMake(cx, h - (CGFloat)level * (h - r * 2) - r * 2);
    }
    // bars / blocks
    return CGPointMake(cx, h - MAX(2.0, (CGFloat)level * h));
}
- (void)spawnOneWidth:(CGFloat)w height:(CGFloat)h energy:(double)energy {
    NSInteger count = _levelCount;
    if (!count) return;
    // Favour loud columns: best of 3 random picks (drum hits shed more).
    NSInteger best = 0; double bestLevel = -1;
    for (int t = 0; t < 3; t++) {
        NSInteger i = (NSInteger)(RHRand() * count) % count;
        double lv = [self levelAt:i count:count];
        if (lv > bestLevel) { bestLevel = lv; best = i; }
    }
    double frac = count > 1 ? (double)best / (double)(count - 1) : 0.5;
    if (self.style == 7) frac = fabs(frac - 0.5) * 2.0;
    CGPoint top = [self topPointForIndex:best count:count width:w height:h level:bestLevel];
    top.x += self.rhythmLeft;
    top.y += self.rhythmTop;
    double speedK = RHClamp(self.particlesSpeed, 50, 200) / 100.0;
    double sizeK = RHClamp(self.particlesSize, 50, 200) / 100.0;
    double x = top.x, y = top.y, vx = (RHRand() - 0.5) * 16, vy = -(30 + RHRand() * 30);
    double size = (1.6 + RHRand() * 2.2 + bestLevel * 1.6) * sizeK;
    double life = (2.2 + RHRand() * 1.4) / speedK;
    // v1.4.7: every style except bubbles triggers upward. Rise
    // target 2-3x the rhythm height, capped by the upward room
    // above the spawn point; vy back-solved from rise/life/gravity
    // (gravity values mirror drawRect). speedK scales vy+gravity
    // and divides life, so the rise distance is speed-invariant.
    double rise = MIN(MAX(190.0, (2.0 + RHRand() * 0.9) * (double)h),
                      MAX(60.0, y - 18.0));
    switch (self.particlesStyle) {
        case 1: // snow: floats up, slow sway, bigger flakes
            life = (3.4 + RHRand() * 1.8) / speedK;
            vy = -(rise / life) + 4.0 * speedK * life; // gravity -8
            size = (2.2 + RHRand() * 3.0) * sizeK;
            break;
        case 2: // sparks: spray upward, decelerate, no plummet
            vx = (RHRand() - 0.5) * 210;
            vy = -(240 + RHRand() * 180) * speedK;
            size = (1.2 + RHRand() * 1.6) * sizeK;
            life = (0.65 + RHRand() * 0.55) / speedK;
            break;
        case 3: { // bubbles: rise from rhythm bottom, 3-4x rhythm height (unchanged)
            y = self.rhythmTop + h - RHRand() * 6;
            double bubbleRise = MAX(320.0, 3.6 * (double)h);
            life = (4.2 + RHRand() * 1.8) / speedK;
            // vy chosen so vy*life + gravity term ~= rise (gravity -6).
            double v0 = (bubbleRise / speedK - 3.0 * life * life * speedK) / life;
            vy = -MAX(26.0, v0) * speedK;
            size = (3.0 + RHRand() * 4.5) * sizeK;
            break;
        }
        case 4: // meteors: diagonal streaks upward from the rhythm top
            vx = (RHRand() < 0.5 ? -1 : 1) * (110 + RHRand() * 110) * speedK;
            vy = -(200 + RHRand() * 120) * speedK;
            size = (1.8 + RHRand() * 1.8) * sizeK;
            life = (0.8 + RHRand() * 0.5) / speedK;
            break;
        case 5: // hearts: gentle rotating float up
            life = (3.0 + RHRand() * 1.6) / speedK;
            vy = -(rise / life) + 6.0 * speedK * life; // gravity -12
            size = (4.5 + RHRand() * 4.0) * sizeK;
            break;
        case 6: // notes: gentle rotating float up
            life = (3.0 + RHRand() * 1.6) / speedK;
            vy = -(rise / life) + 6.0 * speedK * life; // gravity -12
            size = (7.0 + RHRand() * 6.0) * sizeK;
            break;
        default: // stardust rising
            vy = -(rise / life) + 9.0 * speedK * life; // gravity -18
            break;
    }
    if (_poolCount >= RH_MAX_PARTICLES) return;
    RHParticle *pt = &_pool[_poolCount++];
    pt->x = x; pt->y = y; pt->vx = vx; pt->vy = vy;
    pt->age = 0; pt->life = life; pt->size = size; pt->frac = frac;
    pt->bright = 0.55 + 0.45 * MAX(bestLevel, energy);
    pt->phase = RHRand() * 6.283;
    pt->rot = (RHRand() - 0.5) * 0.8;
    pt->vr = (RHRand() - 0.5) * 2.4;
}
- (void)drawRect:(CGRect)rect {
    if (!self.particlesEnabled) { [self clearParticles]; return; }
    if (_lastStyle != self.particlesStyle) { // style switch: fresh field
        _lastStyle = self.particlesStyle;
        [self clearParticles];
    }
    CFTimeInterval now = CACurrentMediaTime();
    double dt = _lastTime ? MIN(0.05, MAX(0.0, now - _lastTime)) : 0.016;
    _lastTime = now;
    // Spawn geometry uses the rhythm's own width (the layer is
    // wider: side room for sparks/meteors), offset by rhythmLeft.
    CGFloat w = self.rhythmWidth > 0 ? self.rhythmWidth : rect.size.width;
    CGFloat h = self.rhythmHeight > 0 ? self.rhythmHeight : rect.size.height;
    double speedK = RHClamp(self.particlesSpeed, 50, 200) / 100.0;
    // Spawn while playing (rate scales with density and energy), or
    // at a moderate constant rate in resident mode without music.
    [self ensurePalette];
    if (self.playing && _levelCount) {
        double peak = 0, sum = 0;
        for (NSInteger i = 0; i < _levelCount; i++) {
            peak = MAX(peak, _levelBuf[i]); sum += _levelBuf[i];
        }
        double energy = RHClamp(0.6 * peak + 0.4 * sum / _levelCount, 0, 1);
        double rate = self.constantRate
            ? (self.particlesDensity / 100.0) * 26
            : (self.particlesDensity / 100.0) * (12 + energy * 58);
        if (self.particlesStyle == 4) rate *= 0.45; // meteors stay sparse
        if (self.particlesStyle == 5 || self.particlesStyle == 6) rate *= 0.6;
        _spawnAcc += dt * rate;
        NSInteger spawned = 0;
        while (_spawnAcc >= 1.0 && spawned < 4) { // per-frame cap
            _spawnAcc -= 1.0;
            spawned++;
            if (_poolCount < RH_MAX_PARTICLES) [self spawnOneWidth:w height:h energy:energy];
        }
        if (_spawnAcc > 4.0) _spawnAcc = 4.0;
    }
    if (!_poolCount) return;
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    double gravity = 0, sway = 0;
    switch (self.particlesStyle) {
        case 1: gravity = -8; sway = 30; break;    // snow floats up
        case 2: gravity = 300; sway = 0; break;    // sparks decelerate, stay up
        case 3: gravity = -6; sway = 22; break;   // bubbles accelerate up, long rise
        case 4: gravity = 40; sway = 0; break;     // meteors mostly ballistic up
        case 5: case 6: gravity = -12; sway = 20; break; // hearts/notes float up
        default: gravity = -18; sway = 9; break;   // stardust rising
    }
    for (NSInteger pi = _poolCount - 1; pi >= 0; pi--) {
        RHParticle *pt = &_pool[pi];
        double age = pt->age + dt;
        double life = pt->life;
        double vx = pt->vx;
        double vy = pt->vy + gravity * speedK * dt;
        if (self.particlesStyle == 1) vy = MAX(vy, -64 * speedK); // snow upward terminal
        double x = pt->x + vx * dt + sin(age * 2.6 + pt->phase) * sway * dt;
        double y = pt->y + vy * dt;
        double rot = pt->rot + pt->vr * dt;
        pt->age = age; pt->x = x; pt->y = y; pt->vy = vy; pt->rot = rot;
        if (age >= life || y > rect.size.height + 14 || y < -30 ||
            x < -90 || x > rect.size.width + 90) {
            _pool[pi] = _pool[--_poolCount]; // swap-remove
            continue;
        }
        double fade = sin(M_PI * RHClamp(age / life, 0, 1));
        double alpha = fade * pt->bright;
        if (alpha <= 0.01) continue;
        double size = pt->size;
        UIColor *col = [self paletteColorAtFrac:pt->frac];
        if (self.particlesStyle == 1) // snow: white
            col = UIColor.whiteColor;
        if (self.particlesStyle == 5) { // hearts: pink unless a color is set
            CGFloat r, g, b, a;
            if ([col getRed:&r green:&g blue:&b alpha:&a] && r > 0.9 && g > 0.9 && b > 0.9)
                col = UIColor.systemPinkColor;
        }
        CGContextSaveGState(ctx);
        if (self.particlesStyle == 2 || self.particlesStyle == 4) {
            // Trail opposite the velocity (sparks short, meteors long).
            double trail = self.particlesStyle == 4 ? 0.16 : 0.045;
            CGContextSetLineCap(ctx, kCGLineCapRound);
            CGContextSetAlpha(ctx, alpha * 0.55); [col setStroke];
            CGContextSetLineWidth(ctx, MAX(1.0, size * 0.8));
            CGContextBeginPath(ctx);
            CGContextMoveToPoint(ctx, x - vx * trail, y - vy * trail);
            CGContextAddLineToPoint(ctx, x, y);
            CGContextStrokePath(ctx);
            CGContextSetAlpha(ctx, alpha); [col setFill];
            CGContextFillEllipseInRect(ctx, CGRectMake(x - size / 2, y - size / 2, size, size));
        } else if (self.particlesStyle == 3) {
            // Bubble: grows while rising, glassy ring + highlight, pops at end.
            double grow = 0.7 + 0.6 * (age / life);
            double r = size * grow;
            CGContextSetAlpha(ctx, alpha * 0.16); [col setFill];
            CGContextFillEllipseInRect(ctx, CGRectMake(x - r, y - r, r * 2, r * 2));
            CGContextSetAlpha(ctx, alpha * 0.85); [col setStroke];
            CGContextSetLineWidth(ctx, 1.2);
            CGContextStrokeEllipseInRect(ctx, CGRectMake(x - r, y - r, r * 2, r * 2));
            CGContextSetAlpha(ctx, alpha * 0.9); [UIColor.whiteColor setFill];
            CGContextFillEllipseInRect(ctx, CGRectMake(x - r * 0.55, y - r * 0.62,
                                                       r * 0.36, r * 0.36));
        } else if (self.particlesStyle == 5) {
            // Heart: cached unit path, scaled via CTM.
            static UIBezierPath *heartUnit;
            static dispatch_once_t heartOnce;
            dispatch_once(&heartOnce, ^{
                heartUnit = [UIBezierPath bezierPath];
                [heartUnit moveToPoint:CGPointMake(0, 3.2)];
                [heartUnit addCurveToPoint:CGPointMake(-5.2, -1.4)
                             controlPoint1:CGPointMake(-2.6, 0.6)
                             controlPoint2:CGPointMake(-5.2, 0.4)];
                [heartUnit addCurveToPoint:CGPointMake(0, -3.4)
                             controlPoint1:CGPointMake(-5.2, -4.2)
                             controlPoint2:CGPointMake(-1.8, -4.6)];
                [heartUnit addCurveToPoint:CGPointMake(5.2, -1.4)
                             controlPoint1:CGPointMake(1.8, -4.6)
                             controlPoint2:CGPointMake(5.2, -4.2)];
                [heartUnit addCurveToPoint:CGPointMake(0, 3.2)
                             controlPoint1:CGPointMake(5.2, 0.4)
                             controlPoint2:CGPointMake(2.6, 0.6)];
                [heartUnit closePath];
            });
            CGContextTranslateCTM(ctx, x, y);
            CGContextRotateCTM(ctx, rot);
            double s = size / 10.0;
            CGContextScaleCTM(ctx, s, s);
            CGContextSetAlpha(ctx, alpha); [col setFill];
            [heartUnit fill];
            if (self.glass) {
                CGContextSetAlpha(ctx, alpha * 0.55); [UIColor.whiteColor setFill];
                CGContextFillEllipseInRect(ctx, CGRectMake(-2.6, -3.4, 2.0, 1.4));
            }
        } else if (self.particlesStyle == 6) {
            // Music note: cached shape path (head+stem+flag),
            // no per-frame text layout.
            static UIBezierPath *noteUnit;
            static dispatch_once_t noteOnce;
            dispatch_once(&noteOnce, ^{
                noteUnit = [UIBezierPath bezierPath];
                [noteUnit appendPath:[UIBezierPath bezierPathWithOvalInRect:
                    CGRectMake(-4.6, 1.2, 6.4, 4.8)]];
                [noteUnit appendPath:[UIBezierPath bezierPathWithRect:
                    CGRectMake(0.9, -6.4, 1.5, 8.6)]];
                UIBezierPath *flag = [UIBezierPath bezierPath];
                [flag moveToPoint:CGPointMake(0.9, -6.4)];
                [flag addQuadCurveToPoint:CGPointMake(5.4, -3.2)
                             controlPoint:CGPointMake(4.4, -6.2)];
                [flag addQuadCurveToPoint:CGPointMake(2.4, -1.6)
                             controlPoint:CGPointMake(4.2, -3.4)];
                [flag addLineToPoint:CGPointMake(2.4, -4.6)];
                [flag addQuadCurveToPoint:CGPointMake(0.9, -5.2)
                             controlPoint:CGPointMake(1.8, -5.0)];
                [flag closePath];
                [noteUnit appendPath:flag];
            });
            CGContextTranslateCTM(ctx, x, y);
            CGContextRotateCTM(ctx, rot);
            double ns = size / 7.0;
            CGContextScaleCTM(ctx, ns, ns);
            CGContextSetAlpha(ctx, alpha); [col setFill];
            [noteUnit fill];
        } else {
            // Stardust / snow: glow halo + core (+ glass highlight).
            double r = size / 2;
            CGContextSetAlpha(ctx, alpha * 0.18); [col setFill];
            CGContextFillEllipseInRect(ctx, CGRectMake(x - r * 2.6, y - r * 2.6,
                                                       r * 5.2, r * 5.2));
            CGContextSetAlpha(ctx, alpha); [col setFill];
            CGContextFillEllipseInRect(ctx, CGRectMake(x - r, y - r, r * 2, r * 2));
            if (self.glass || self.particlesStyle == 1) {
                CGContextSetAlpha(ctx, alpha * 0.85); [UIColor.whiteColor setFill];
                CGContextFillEllipseInRect(ctx, CGRectMake(x - r * 0.45, y - r * 0.55,
                                                           r * 0.7, r * 0.7));
            }
        }
        CGContextRestoreGState(ctx);
    }
}
@end

// ---------------------------------------------------------------------------
// Mounting (v1.5.7): home/lock keep the v1.5.5 mount — a
// plain non-interactive UIView container in the SpringBoard
// MAIN window, device-verified for passthrough; do not
// change that path. Scope=always with a foreground app
// needs a host above the app scene: v1.5.3's status-bar
// window and v1.5.6's higher SpringBoard window both
// swallowed touches inside apps despite interaction being
// disabled, and pure CALayer rendering (v1.5.4) crashed
// SpringBoard into Safe Mode. So only that one state uses
// Rhythm's own dedicated passthrough window (below):
// hitTest -> nil, pointInside -> NO, interaction disabled
// at every level, never made key, shown with hidden=NO
// only, level just below the status bar so it composites
// above the app scene but under system status items. The
// single container migrates between the main window and
// this window; the passthrough window is hidden whenever
// it is not the host. See -mainHostWindow,
// -passthroughWindowWithScene: and -ensureMounted. No
// dragging; sliders set the position.
// ---------------------------------------------------------------------------

// Dedicated passthrough window, used ONLY while
// scope=always and an app is foreground. It must never
// take a touch: hit testing is refused outright, not
// merely disabled, and it is never made key.
@interface RHPassthroughWindow : UIWindow
@end

@implementation RHPassthroughWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    return nil;
}
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    return NO;
}
@end

// ---------------------------------------------------------------------------
// Overlay controller
// ---------------------------------------------------------------------------

typedef NS_ENUM(NSInteger, RHDisplayState) {
    RHDisplayStateHome, // home screen, no foreground app, no lock screen
    RHDisplayStateLock, // lock screen / cover sheet lock session
    RHDisplayStateApp,  // another app in the foreground
};

@interface RHController : NSObject
+ (instancetype)shared;
- (void)start;
- (void)applyPrefs;
- (void)updateVisibility;
- (void)noteFrontDisplay:(id)display;
- (void)noteCoverSheetVisible:(BOOL)visible controller:(id)controller;
- (void)noteLockStateChanged;
@end

// ---------------------------------------------------------------------------
// Display-state tracking (v1.0.5): the old visibility logic keyed off
// UIApplicationWillResignActive/DidBecomeActive, but inside SpringBoard
// those barely fire when apps open or the device locks, so
// _springBoardActive stayed YES and every display-scope setting behaved
// the same. Instead: hook SpringBoard's frontDisplayDidChange: for the
// foreground app, hook the cover sheet's appear/disappear for the lock
// screen session, read SBLockScreenManager isUILocked + the lockstate
// notify token for the locked state, and reconcile by polling
// _accessibilityFrontMostApplication. Every private class/selector is
// resolved at runtime with respondsToSelector + @try/@catch guards.
// ---------------------------------------------------------------------------

static IMP gRHOrigFrontDisplayDidChange;
static IMP gRHOrigCoverWillAppear;
static IMP gRHOrigCoverWillDisappear;

static void RHFrontDisplayDidChange(id self, SEL _cmd, id display) {
    if (gRHOrigFrontDisplayDidChange) {
        ((void (*)(id, SEL, id))gRHOrigFrontDisplayDidChange)(self, _cmd, display);
    }
    @try { [[RHController shared] noteFrontDisplay:display]; } @catch (__unused NSException *e) {}
}
static void RHCoverWillAppear(id self, SEL _cmd, BOOL animated) {
    if (gRHOrigCoverWillAppear) {
        ((void (*)(id, SEL, BOOL))gRHOrigCoverWillAppear)(self, _cmd, animated);
    }
    @try { [[RHController shared] noteCoverSheetVisible:YES controller:self]; }
    @catch (__unused NSException *e) {}
}
static void RHCoverWillDisappear(id self, SEL _cmd, BOOL animated) {
    if (gRHOrigCoverWillDisappear) {
        ((void (*)(id, SEL, BOOL))gRHOrigCoverWillDisappear)(self, _cmd, animated);
    }
    @try { [[RHController shared] noteCoverSheetVisible:NO controller:self]; }
    @catch (__unused NSException *e) {}
}

// Swizzle that is safe when the method is inherited: class_addMethod
// installs our IMP on the subclass only (never touches the superclass
// implementation other classes rely on); the stored original IMP is
// then the inherited one. If the class implements it directly,
// class_addMethod fails and we replace that implementation in place.
static BOOL RHSwizzle(Class cls, SEL sel, IMP newIMP, IMP *origOut) {
    if (!cls || !sel || !newIMP || !origOut) return NO;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) return NO;
    *origOut = method_getImplementation(m);
    if (class_addMethod(cls, sel, newIMP, method_getTypeEncoding(m))) return YES;
    method_setImplementation(m, newIMP);
    return YES;
}

// MediaRemote (private, dlopen'd)
typedef void (*RHMRRegisterFn)(dispatch_queue_t);
typedef void (*RHMRGetInfoFn)(dispatch_queue_t, void (^)(CFDictionaryRef));
static RHMRGetInfoFn gMRGetInfo;
static NSString *gMRKeyPlaybackRate;
static NSString *gMRKeyArtworkData;
static NSString *gMRKeyTitle;

static NSString *RHMRStringConstant(void *handle, const char *name, NSString *fallback) {
    CFStringRef *ptr = (CFStringRef *)dlsym(handle, name);
    if (ptr && *ptr) return (__bridge NSString *)*ptr;
    return fallback;
}

@implementation RHController {
    UIView *_container; // non-interactive; host switches by state (v1.5.7)
    RHPassthroughWindow *_passthroughWindow; // scope=always + app only
    NSString *_mountDiag; // last diagnostic written to mountStatus
    NSInteger _lastMountState; // v1.5.8 mount-scan cache
    NSInteger _lastMountScope;
    CFTimeInterval _lastMountScan;
    BOOL _pollInFlight;        // MediaRemote query coalescing
    CFTimeInterval _lastRealColorPush;
    double _lastAdaptiveLum;
    BOOL _mounting; // reentrancy guard for -ensureMounted
    __weak UIWindow *_hostWindow;
    CGRect _currentFrame;  // rhythm frame in screen coordinates
    RHView *_view;
    RHParticleView *_particleView;
    id _mshfConfig;        // MSHFConfig (libmitsuha6), if installed
    UIView *_mshfView;     // its real-audio view, embedded when active
    BOOL _mshfProbed;
    BOOL _mshfStarted;
    NSUInteger _mshfHash;          // layer-geometry hash (motion check)
    CFTimeInterval _mshfStaticSince;
    CFTimeInterval _mshfStartTime;
    BOOL _mshfMotionConfirmed;
    BOOL _mshfColorPushed;         // Rhythm color written into MSHF view/config
    BOOL _mshfShown;               // real view currently faded in
    CFTimeInterval _mshfMotionSince;
    NSInteger _mshfHashChanges;
    NSString *_realStatus;
    CADisplayLink *_link;
    RHLevelProvider *_provider;
    UIColor *_artworkColor;
    NSString *_artworkTitle;
    NSTimer *_pollTimer;
    NSTimer *_visibilityTimer;
    BOOL _springBoardActive; // fallback only; see currentDisplayState
    int _lockStateToken;
    NSString *_frontBundleID; // nil = no foreground app (home screen)
    BOOL _frontKnown;
    CFTimeInterval _lastFrontPoll;
    BOOL _coverVisible;
    BOOL _coverIsLockSession;
    __weak UIViewController *_coverVC;
    double _bgLuminance;       // sampled wallpaper luminance, -1 unknown
    CFTimeInterval _bgSampleTime;
    CGRect _bgSampleFrame;
    NSInteger _bgSampleState;
    CGRect _baseFrame;          // user-set frame (posX/posY), no avoidance
    CGFloat _islandOffsetX;     // current temporary horizontal avoidance offset
    CGFloat _islandTargetX;     // last animated avoidance target
    BOOL _islandAvoiding;       // hysteresis state
    NSInteger _islandSide;      // sticky side while avoiding: -1 left, +1 right, 0 none
    CFTimeInterval _lastIslandCheck;
    CGRect _cachedIslandRect;
    CFTimeInterval _cachedIslandTime;
    CGSize _lastScreenSize;
    UIColor *_cachedPrimary, *_cachedSecondary; // v1.4.7 perf
    NSString *_cachedColorName;
    double _cachedRGB[6];
    UIColor *_cachedArtwork;
    // Second module (v1.5.0): own views/avoidance, same container.
    CGRect _currentFrame2;
    RHView *_view2;
    RHParticleView *_particleView2;
    RHLevelProvider *_provider2;
    CGRect _baseFrame2;
    CGFloat _islandOffsetX2, _islandTargetX2;
    BOOL _islandAvoiding2;
    NSInteger _islandSide2;
    UIColor *_cachedPrimary2;
    NSString *_cachedColorName2;
    double _cachedRGB2[3];
}
+ (instancetype)shared {
    static RHController *c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ c = [RHController new]; });
    return c;
}

- (void)start {
    _provider = [RHLevelProvider new];
    _provider2 = [RHLevelProvider new];
    _bgLuminance = -1;
    _bgSampleState = -1;
    _lastMountState = -1;
    _lastMountScope = -1;
    _lastAdaptiveLum = -999;
    _springBoardActive = YES;
    _lockStateToken = -1;
    notify_register_check("com.apple.springboard.lockstate", &_lockStateToken);
    [[RHPrefs shared] reload];
    [self setupMediaRemote];
    [self setupViews];

    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(), (__bridge const void *)self,
        RHReloadPrefsCallback, (__bridge CFStringRef)kRHReloadNotification,
        NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
    // Re-evaluate visibility when the device locks/unlocks.
    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(), (__bridge const void *)self,
        RHLockStateCallback, CFSTR("com.apple.springboard.lockstate"),
        NULL, CFNotificationSuspensionBehaviorDeliverImmediately);

    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self selector:@selector(appWillResignActive)
               name:UIApplicationWillResignActiveNotification object:nil];
    [nc addObserver:self selector:@selector(appDidBecomeActive)
               name:UIApplicationDidBecomeActiveNotification object:nil];

    _link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick:)];
    _link.preferredFramesPerSecond = 30; // v1.5.8 cap (was 60)
    [_link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];

    _pollTimer = [NSTimer scheduledTimerWithTimeInterval:2.0 target:self
                                                selector:@selector(pollNowPlaying)
                                                userInfo:nil repeats:YES];
    // Always-on re-evaluation so a missed hook event can never leave
    // the overlay stuck shown/hidden (the display link pauses while
    // hidden, so it cannot serve as the only check).
    _visibilityTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self
                                                      selector:@selector(visibilityTimerFired:)
                                                      userInfo:nil repeats:YES];
    [self installStateHooks];
    // Seed state: hooks may install after the cover sheet already
    // appeared (e.g. respring straight to the lock screen).
    if ([self uiLocked]) {
        _coverVisible = YES;
        _coverIsLockSession = YES;
    }
    BOOL known = NO;
    NSString *front = [self polledFrontBundleID:&known];
    if (known) { _frontBundleID = front; _frontKnown = YES; }
    [self pollNowPlaying];
    [self applyPrefs];
}

static void RHReloadPrefsCallback(CFNotificationCenterRef center, void *observer,
                                  CFStringRef name, const void *object,
                                  CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[RHPrefs shared] reload];
        [[RHController shared] applyPrefs];
    });
}
static void RHLockStateCallback(CFNotificationCenterRef center, void *observer,
                                CFStringRef name, const void *object,
                                CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[RHController shared] noteLockStateChanged];
    });
}

- (BOOL)isLocked {
    if (_lockStateToken < 0) return NO;
    uint64_t state = 0;
    if (notify_get_state(_lockStateToken, &state) != NOTIFY_STATUS_OK) return NO;
    return state != 0;
}

- (BOOL)uiLocked {
    if ([self isLocked]) return YES;
    @try {
        Class cls = objc_getClass("SBLockScreenManager");
        if (!cls) return NO;
        id mgr = nil;
        if ([cls respondsToSelector:@selector(sharedInstanceIfExists)]) {
            mgr = ((id (*)(id, SEL))objc_msgSend)(cls, @selector(sharedInstanceIfExists));
        }
        if (!mgr && [cls respondsToSelector:@selector(sharedInstance)]) {
            mgr = ((id (*)(id, SEL))objc_msgSend)(cls, @selector(sharedInstance));
        }
        if (mgr && [mgr respondsToSelector:@selector(isUILocked)]) {
            return ((BOOL (*)(id, SEL))objc_msgSend)(mgr, @selector(isUILocked));
        }
    } @catch (__unused NSException *e) {}
    return NO;
}

// Foreground app bundle ID via SpringBoard's accessibility accessor.
// *known is NO only when the accessor is unavailable/throws; a nil
// return with *known YES means no foreground app (home screen).
- (NSString *)polledFrontBundleID:(BOOL *)known {
    *known = NO;
    @try {
        UIApplication *app = UIApplication.sharedApplication;
        SEL sel = @selector(_accessibilityFrontMostApplication);
        if (![app respondsToSelector:sel]) return nil;
        id front = ((id (*)(id, SEL))objc_msgSend)(app, sel);
        *known = YES;
        if (!front) return nil;
        if ([front respondsToSelector:@selector(bundleIdentifier)]) {
            id bid = ((id (*)(id, SEL))objc_msgSend)(front, @selector(bundleIdentifier));
            if ([bid isKindOfClass:[NSString class]] && [bid length]) return bid;
        }
        return @"<unknown-app>";
    } @catch (__unused NSException *e) {
        *known = NO;
        return nil;
    }
}

- (RHDisplayState)currentDisplayState {
    BOOL locked = [self uiLocked];
    // Reconcile a possibly stale cover-sheet flag against the actual
    // view hierarchy (only when we hold the controller; a seeded flag
    // without a controller clears via the disappear hook instead).
    if (_coverVC && _coverVisible) {
        UIView *v = _coverVC.view;
        if (!v.window || v.hidden) {
            _coverVisible = NO;
            _coverIsLockSession = NO;
        }
    }
    if (locked) {
        if (_coverVisible) _coverIsLockSession = YES;
        return RHDisplayStateLock;
    }
    // Face ID authenticated but still sitting on the lock screen:
    // the cover sheet lock session has not been dismissed yet.
    if (_coverVisible && _coverIsLockSession) return RHDisplayStateLock;
    // Foreground app: hook-tracked value, reconciled by a throttled
    // poll so a missed frontDisplayDidChange: self-heals.
    CFTimeInterval now = CACurrentMediaTime();
    if (now - _lastFrontPoll > 0.8) {
        _lastFrontPoll = now;
        BOOL known = NO;
        NSString *polled = [self polledFrontBundleID:&known];
        if (known) { _frontBundleID = polled; _frontKnown = YES; }
    }
    if (_frontKnown) {
        if (_frontBundleID.length &&
            ![_frontBundleID isEqualToString:@"com.apple.springboard"]) {
            return RHDisplayStateApp;
        }
        return RHDisplayStateHome;
    }
    // Private APIs unavailable: fall back to the pre-1.0.5 signal.
    return _springBoardActive ? RHDisplayStateHome : RHDisplayStateApp;
}

- (void)installStateHooks {
    @try {
        Class sb = objc_getClass("SpringBoard");
        RHSwizzle(sb, @selector(frontDisplayDidChange:),
                  (IMP)RHFrontDisplayDidChange, &gRHOrigFrontDisplayDidChange);
    } @catch (__unused NSException *e) {}
    @try {
        Class cover = objc_getClass("CSCoverSheetViewController");
        if (!cover) cover = objc_getClass("SBCoverSheetSlidingViewController");
        if (cover) {
            RHSwizzle(cover, @selector(viewWillAppear:),
                      (IMP)RHCoverWillAppear, &gRHOrigCoverWillAppear);
            RHSwizzle(cover, @selector(viewWillDisappear:),
                      (IMP)RHCoverWillDisappear, &gRHOrigCoverWillDisappear);
        }
    } @catch (__unused NSException *e) {}
}

- (void)noteFrontDisplay:(id)display {
    if (!display) {
        _frontBundleID = nil;
    } else {
        NSString *bid = nil;
        @try {
            if ([display respondsToSelector:@selector(bundleIdentifier)]) {
                id v = ((id (*)(id, SEL))objc_msgSend)(display, @selector(bundleIdentifier));
                if ([v isKindOfClass:[NSString class]] && [v length]) bid = v;
            }
        } @catch (__unused NSException *e) {}
        _frontBundleID = bid ?: @"<unknown-app>";
    }
    _frontKnown = YES;
    _lastFrontPoll = CACurrentMediaTime();
    [self updateVisibility];
}

- (void)noteCoverSheetVisible:(BOOL)visible controller:(id)controller {
    if ([controller isKindOfClass:[UIViewController class]]) {
        _coverVC = controller;
    }
    if (visible) {
        _coverVisible = YES;
        // A cover sheet that appears while locked is the lock screen;
        // one that appears unlocked is Notification Center, which
        // keeps the underlying home/app classification.
        if ([self uiLocked]) _coverIsLockSession = YES;
    } else {
        _coverVisible = NO;
        _coverIsLockSession = NO;
    }
    [self updateVisibility];
    // Lock state can settle a beat after the transition starts.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{ [self updateVisibility]; });
}

- (void)noteLockStateChanged {
    if ([self isLocked] && _coverVisible) _coverIsLockSession = YES;
    [self updateVisibility];
}

// v1.5.8 frame-rate cap: smooth 30 playing / 15 resident,
// eco 20 / 10. One displayLink drives both modules.
- (NSInteger)desiredFPS {
    BOOL eco = RHPrefs.shared.frameRateMode == 1;
    if (_provider.playing) return eco ? 20 : 30;
    return eco ? 10 : 15;
}
- (void)visibilityTimerFired:(NSTimer *)timer {
    [self updateVisibility];
    [self updateIslandAvoidanceAnimated:YES];
    // Background may change (wallpaper/app) while visible; the
    // sampler itself is throttled/cached.
    if (!_view.hidden && RHPrefs.shared.adaptiveColor) {
        [self applyAdaptiveAppearance];
    }
}

- (void)setupMediaRemote {
    void *handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote",
                          RTLD_LAZY);
    if (!handle) return;
    RHMRRegisterFn reg = (RHMRRegisterFn)dlsym(handle, "MRMediaRemoteRegisterForNowPlayingNotifications");
    gMRGetInfo = (RHMRGetInfoFn)dlsym(handle, "MRMediaRemoteGetNowPlayingInfo");
    gMRKeyPlaybackRate = RHMRStringConstant(handle, "kMRMediaRemoteNowPlayingInfoPlaybackRate",
                                            @"kMRMediaRemoteNowPlayingInfoPlaybackRate");
    gMRKeyArtworkData = RHMRStringConstant(handle, "kMRMediaRemoteNowPlayingInfoArtworkData",
                                           @"kMRMediaRemoteNowPlayingInfoArtworkData");
    gMRKeyTitle = RHMRStringConstant(handle, "kMRMediaRemoteNowPlayingInfoTitle",
                                     @"kMRMediaRemoteNowPlayingInfoTitle");
    if (reg) reg(dispatch_get_main_queue());
    NSString *infoChanged = RHMRStringConstant(handle, "kMRMediaRemoteNowPlayingInfoDidChangeNotification",
                                               @"kMRMediaRemoteNowPlayingInfoDidChangeNotification");
    NSString *playingChanged = RHMRStringConstant(handle, "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
                                                  @"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification");
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(pollNowPlaying)
                                               name:infoChanged object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(pollNowPlaying)
                                               name:playingChanged object:nil];
}

- (void)pollNowPlaying {
    if (!gMRGetInfo || _pollInFlight) return;
    _pollInFlight = YES;
    __weak typeof(self) weakSelf = self;
    gMRGetInfo(dispatch_get_main_queue(), ^(CFDictionaryRef infoRef) {
        typeof(self) self = weakSelf;
        if (!self) return;
        self->_pollInFlight = NO;
        NSDictionary *info = (__bridge NSDictionary *)infoRef;
        NSNumber *rate = info[gMRKeyPlaybackRate];
        BOOL wasPlaying = self->_provider.playing;
        self->_provider.playing = rate && rate.doubleValue > 0;
        if (wasPlaying != self->_provider.playing)
            self->_cachedIslandTime = 0; // island expands/shrinks with playback
        NSString *title = info[gMRKeyTitle];
        NSData *artwork = info[gMRKeyArtworkData];
        if (artwork.length && ![title isEqualToString:self->_artworkTitle]) {
            self->_artworkTitle = title;
            self->_artworkColor = [self averageColorOfImageData:artwork];
        }
        [self updateVisibility];
    });
}

- (UIColor *)averageColorOfImageData:(NSData *)data {
    UIImage *image = [UIImage imageWithData:data];
    if (!image) return nil;
    unsigned char pixel[4] = {0, 0, 0, 0};
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(pixel, 1, 1, 8, 4, space,
                                             kCGImageAlphaPremultipliedLast);
    if (!ctx) { CGColorSpaceRelease(space); return nil; }
    CGContextDrawImage(ctx, CGRectMake(0, 0, 1, 1), image.CGImage);
    CGContextRelease(ctx);
    CGColorSpaceRelease(space);
    CGFloat r = pixel[0] / 255.0, g = pixel[1] / 255.0, b = pixel[2] / 255.0;
    CGFloat maxC = MAX(MAX(r, g), b);
    if (maxC > 0.01 && maxC < 0.45) {
        CGFloat f = 0.45 / maxC;
        r = MIN(1, r * f); g = MIN(1, g * f); b = MIN(1, b * f);
    }
    return [UIColor colorWithRed:r green:g blue:b alpha:1];
}

- (void)setupViews {
    if (_container) return; // build once; re-entry must not stack views
    // One non-interactive container holding both modules'
    // particle + rhythm views, mounted by -ensureMounted
    // (main window; dedicated passthrough window only for
    // always+app).
    _container = [[UIView alloc] initWithFrame:UIScreen.mainScreen.bounds];
    _container.backgroundColor = UIColor.clearColor;
    _container.userInteractionEnabled = NO;
    _container.autoresizingMask =
        UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _particleView = [[RHParticleView alloc] initWithFrame:CGRectZero];
    _particleView.userInteractionEnabled = NO;
    [_container addSubview:_particleView];
    _view = [[RHView alloc] initWithFrame:CGRectZero];
    _view.userInteractionEnabled = NO;
    [_container addSubview:_view];
    _particleView2 = [[RHParticleView alloc] initWithFrame:CGRectZero];
    _particleView2.userInteractionEnabled = NO;
    _particleView2.hidden = YES;
    [_container addSubview:_particleView2];
    _view2 = [[RHView alloc] initWithFrame:CGRectZero];
    _view2.userInteractionEnabled = NO;
    _view2.hidden = YES;
    [_container addSubview:_view2];
    [self ensureMounted];
}

// The SpringBoard main window: the lowest-level full-screen
// window, excluding the status-bar window (v1.5.3: its
// touch routing intercepted taps), the system aperture
// (Dynamic Island), keyboard/input and debug windows, and
// Rhythm's own passthrough window. This is the v1.5.5
// home/lock mount, device-verified for passthrough; do
// not change this selection. Falls back to the key window
// only if no full-screen candidate exists.
- (UIWindow *)mainHostWindow {
    CGRect screen = UIScreen.mainScreen.bounds;
    if (screen.size.width <= 0 || screen.size.height <= 0) return nil;
    UIWindow *main = nil, *key = nil;
    @try {
        for (UIWindow *win in UIApplication.sharedApplication.windows) {
            if (!win || win.hidden || win.alpha < 0.01) continue;
            if ([win isKindOfClass:RHPassthroughWindow.class]) continue;
            NSString *cls = NSStringFromClass(win.class);
            if ([cls containsString:@"SystemAperture"]) continue;
            if ([cls containsString:@"StatusBar"]) continue;
            if ([cls containsString:@"Keyboard"]) continue;
            if ([cls containsString:@"TextEffects"]) continue;
            if ([cls containsString:@"Debug"]) continue;
            BOOL fullScreen =
                win.bounds.size.width >= screen.size.width * 0.9 &&
                win.bounds.size.height >= screen.size.height * 0.8;
            if (!fullScreen) continue;
            if (win.isKeyWindow) key = win;
            if (!main || win.windowLevel < main.windowLevel)
                main = win;
        }
    } @catch (__unused NSException *e) {}
    return main ?: key;
}

// Lazily create (once) the dedicated passthrough window for
// scope=always + foreground app. Bound to the main host's
// window scene when available so it lives in SpringBoard's
// scene; frame-based otherwise. Level sits just below the
// status bar: above the foreground app scene, under system
// status items. Interaction is disabled on the window and
// its root view controller's view, and the window class
// itself refuses hit testing. It is NEVER made key; the
// caller shows/hides it via the hidden flag only. Returns
// nil on any failure so the caller can fall back to the
// main window (passthrough / no crash first).
- (RHPassthroughWindow *)passthroughWindowWithScene:(UIWindowScene *)scene {
    if (_passthroughWindow) return _passthroughWindow;
    @try {
        RHPassthroughWindow *win = nil;
        if (scene &&
            [RHPassthroughWindow instancesRespondToSelector:
                @selector(initWithWindowScene:)]) {
            win = [[RHPassthroughWindow alloc] initWithWindowScene:scene];
        }
        if (!win) {
            win = [[RHPassthroughWindow alloc]
                initWithFrame:UIScreen.mainScreen.bounds];
        }
        if (!win) return nil;
        win.frame = UIScreen.mainScreen.bounds;
        win.windowLevel = UIWindowLevelStatusBar - 1;
        win.backgroundColor = UIColor.clearColor;
        win.opaque = NO;
        win.userInteractionEnabled = NO;
        UIViewController *root = [[UIViewController alloc] init];
        root.view.backgroundColor = UIColor.clearColor;
        root.view.opaque = NO;
        root.view.userInteractionEnabled = NO;
        root.view.autoresizingMask =
            UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        win.rootViewController = root;
        win.hidden = YES; // shown by -ensureMounted, never made key
        _passthroughWindow = win;
        return win;
    } @catch (__unused NSException *e) {
        return nil;
    }
}

// (Re)mount the container for the current state/scope.
// Called from updateVisibility (0.5s timer + state hooks +
// prefs reload), so entering/leaving an app, locking, or
// changing the display scope migrates the single container
// promptly; it is only moved when the host actually
// changes, so there is never a duplicate and no flicker
// from re-adding.
//
// Home/lock (and every non-"always" scope): the v1.5.5
// main-window mount, untouched. Only scope=always with a
// foreground app moves the container into the dedicated
// passthrough window (above the app scene, refuses all
// touches); if that window cannot be created, fall back
// to the main window. The passthrough window is hidden
// whenever it is not the host. Child frames are in screen
// coordinates; both hosts are full-screen with origin
// zero, so container coordinates match the screen.
// Guarded against re-entry and exceptions: a failed mount
// keeps the previous one and retries next tick, it must
// never take SpringBoard down. Also writes the mount
// diagnostic pref (host class + state + mode) whenever it
// changes, so a Settings screenshot shows which host/state
// is really active.
- (void)ensureMounted {
    if (!_container || _mounting) return;
    _mounting = YES;
    @try {
        RHDisplayState state = [self currentDisplayState];
        NSInteger scope = RHPrefs.shared.displayScope;
        // v1.5.8: same state/scope and container already in a
        // window -> skip the window scan (full rescan every 5s
        // so a replaced host still self-heals). Mount choice
        // itself is unchanged.
        CFTimeInterval mountNow = CACurrentMediaTime();
        if ((NSInteger)state == _lastMountState &&
            scope == _lastMountScope &&
            _container.superview && _container.window &&
            mountNow - _lastMountScan < 5.0) {
            _mounting = NO;
            return;
        }
        _lastMountState = (NSInteger)state;
        _lastMountScope = scope;
        _lastMountScan = mountNow;
        BOOL wantPassthrough =
            (scope == 2 && state == RHDisplayStateApp);
        UIWindow *main = [self mainHostWindow];
        UIWindow *host = nil;
        UIView *target = nil;
        NSString *mode = @"主窗口";
        if (wantPassthrough) {
            UIWindowScene *scene = nil;
            @try { scene = main.windowScene; }
            @catch (__unused NSException *e) {}
            RHPassthroughWindow *pass =
                [self passthroughWindowWithScene:scene];
            if (pass && pass.rootViewController.view) {
                host = pass;
                target = pass.rootViewController.view;
                mode = @"App穿透窗";
            } else {
                host = main;
                target = main;
                mode = @"回退主窗口";
            }
        } else {
            host = main;
            target = main;
        }
        if (host && target) { // nil host: keep previous mount, retry
            if (_container.superview != target) {
                [_container removeFromSuperview];
                [target addSubview:_container];
            }
            _hostWindow = host;
            _container.frame = target.bounds;
            _container.userInteractionEnabled = NO;
            for (UIView *sub in _container.subviews)
                sub.userInteractionEnabled = NO;
            if (_mshfView) _mshfView.userInteractionEnabled = NO;
            if (target.subviews.lastObject != _container)
                [target bringSubviewToFront:_container];
            if (_passthroughWindow) {
                _passthroughWindow.userInteractionEnabled = NO;
                _passthroughWindow.rootViewController.view
                    .userInteractionEnabled = NO;
                // Show only while it hosts the container; never
                // makeKeyAndVisible.
                _passthroughWindow.hidden = (host != _passthroughWindow);
            }
            NSString *stateName =
                state == RHDisplayStateApp ? @"App" :
                state == RHDisplayStateLock ? @"锁屏" : @"主屏幕";
            NSString *diag = [NSString stringWithFormat:
                @"视图渲染 · 挂载 %@ · %@ · %@",
                NSStringFromClass(host.class), stateName, mode];
            if (![_mountDiag isEqualToString:diag]) {
                _mountDiag = diag;
                CFPreferencesSetAppValue(CFSTR("mountStatus"),
                    (__bridge CFStringRef)diag, CFSTR("com.suifeng.rhythm"));
                CFPreferencesAppSynchronize(CFSTR("com.suifeng.rhythm"));
            }
        }
    } @catch (__unused NSException *e) {}
    _mounting = NO;
}
// Rhythm frame in screen coordinates (= container coordinates).
- (CGRect)rhythmScreenFrame {
    return _currentFrame;
}
- (void)setRhythmScreenFrame:(CGRect)frame {
    if (!isfinite(frame.origin.x) || !isfinite(frame.origin.y) ||
        !isfinite(frame.size.width) || !isfinite(frame.size.height))
        return;
    _currentFrame = frame;
    _view.frame = frame;
    [self syncParticleFrame];
}
- (CGRect)rhythmScreenFrame2 {
    return _currentFrame2;
}
- (void)setRhythmScreenFrame2:(CGRect)frame {
    if (!isfinite(frame.origin.x) || !isfinite(frame.origin.y) ||
        !isfinite(frame.size.width) || !isfinite(frame.size.height))
        return;
    _currentFrame2 = frame;
    _view2.frame = frame;
    [self syncParticleFrame2];
}

- (UIColor *)resolvedColor {
    RHPrefs *p = RHPrefs.shared;
    return [self resolvedColorForName:p.color r:p.colorR g:p.colorG b:p.colorB];
}
- (UIColor *)resolvedColorForName:(NSString *)name r:(double)r g:(double)g b:(double)b {
    if ([name isEqualToString:@"custom"]) {
        return [UIColor colorWithRed:r / 255.0 green:g / 255.0
                                blue:b / 255.0 alpha:1];
    }
    if ([name isEqualToString:@"rainbow"]) {
        return UIColor.whiteColor;
    }
    if ([name isEqualToString:@"artwork"]) {
        return _artworkColor ?: UIColor.whiteColor;
    }
    static NSDictionary<NSString *, UIColor *> *presets;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        presets = @{
            @"white": UIColor.whiteColor, @"black": UIColor.blackColor,
            @"red": UIColor.systemRedColor, @"orange": UIColor.systemOrangeColor,
            @"yellow": UIColor.systemYellowColor, @"green": UIColor.systemGreenColor,
            @"cyan": UIColor.systemCyanColor, @"blue": UIColor.systemBlueColor,
            @"purple": UIColor.systemPurpleColor, @"pink": UIColor.systemPinkColor,
        };
    });
    return presets[name] ?: UIColor.whiteColor;
}

// --- Real audio via libmitsuha6 package (Mitsuha 6) when installed ---
// AudioSnapshotServer2/libmitsuha6 have no public source, so they are
// not bundled; Rhythm probes the library at runtime and embeds its
// MSHFConfig view. v1.2.1 fixes the v1.2.0 probe, which never
// connected on device:
//  * The library file is libmitsuhaforever.dylib (the libmitsuha6
//    package name is not the file name); v1.2.0 dlopen'd a wrong name.
//  * The view must be created via initializeViewWithFrame: when
//    config.view is nil (that is how MitsuhaSix's own UI layer does
//    it); v1.2.0 only read config.view and gave up.
//  * config.enabled follows the user's Mitsuha per-surface switches,
//    which we told the user to turn off; Rhythm now uses its own
//    appName first and force-enables its own config instance.
//  * The view needs explicit start/stop with playback/visibility.
// Every step is guarded; any failure falls back to simulation and
// the reason is written to the realAudioStatus pref for Settings.
- (void)writeRealStatus:(NSString *)status {
    if (!status.length || [status isEqualToString:_realStatus]) return;
    _realStatus = [status copy];
    CFPreferencesSetAppValue(CFSTR("realAudioStatus"),
                             (__bridge CFStringRef)status,
                             (__bridge CFStringRef)kRHPrefsDomain);
    CFPreferencesSetAppValue(CFSTR("realAudioStatusTime"),
                             (__bridge CFNumberRef)@([NSDate date].timeIntervalSince1970),
                             (__bridge CFStringRef)kRHPrefsDomain);
    CFPreferencesAppSynchronize((__bridge CFStringRef)kRHPrefsDomain);
}

- (BOOL)loadMitsuhaLibrary {
    if (objc_getClass("MSHFConfig")) return YES; // already in SpringBoard
    // A Mitsuha dylib may already be mapped under a jbroot path.
    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; i++) {
        const char *name = _dyld_get_image_name(i);
        if (!name) continue;
        NSString *path = @(name);
        if ([path.lowercaseString containsString:@"mitsuha"] &&
            dlopen(name, RTLD_LAZY) && objc_getClass("MSHFConfig")) return YES;
    }
    NSMutableArray<NSString *> *dirs = [NSMutableArray arrayWithObjects:
        @"", @"/usr/lib/", @"/var/jb/usr/lib/",
        @"/Library/MobileSubstrate/DynamicLibraries/",
        @"/var/jb/Library/MobileSubstrate/DynamicLibraries/", nil];
    // RootHide jbroot: /var/containers/Bundle/Application/.jbroot-*/
    NSString *base = @"/var/containers/Bundle/Application";
    for (NSString *entry in [NSFileManager.defaultManager
             contentsOfDirectoryAtPath:base error:nil] ?: @[]) {
        if ([entry hasPrefix:@".jbroot"]) {
            NSString *jb = [base stringByAppendingPathComponent:entry];
            [dirs addObject:[jb stringByAppendingString:@"/usr/lib/"]];
            [dirs addObject:[jb stringByAppendingString:
                @"/Library/MobileSubstrate/DynamicLibraries/"]];
        }
    }
    for (NSString *dir in dirs) {
        for (NSString *file in @[@"libmitsuhaforever.dylib",
                                  @"libmitsuha6.dylib"]) {
            NSString *path = [dir stringByAppendingString:file];
            if (dlopen(path.UTF8String, RTLD_LAZY) &&
                objc_getClass("MSHFConfig")) return YES;
        }
    }
    return objc_getClass("MSHFConfig") != nil;
}

- (void)forceEnableConfig:(id)config {
    // Only Rhythm's own config instance; user Mitsuha switches and
    // prefs files are untouched. All keys guarded.
    for (NSString *key in @[@"enabled", @"keepServerActive",
                             @"alwaysActive", @"serverAlwaysActive"]) {
        @try {
            if ([config respondsToSelector:
                    NSSelectorFromString([NSString stringWithFormat:
                        @"set%@%@:", [key substringToIndex:1].uppercaseString,
                        [key substringFromIndex:1]])]) {
                [config setValue:@YES forKey:key];
            }
        } @catch (__unused NSException *e) {}
    }
}


// Small safe tuning (v1.2.6): bars style + modest gain, guarded KVC
// only; unknown keys are skipped, nothing here can hide the view.
- (void)tuneRealConfig:(id)config {
    NSDictionary<NSString *, NSNumber *> *tuning = @{
        @"style": @1,   // bars
        @"gain": @70,   // Mitsuha default is 50
    };
    for (NSString *key in tuning) {
        @try {
            SEL setter = NSSelectorFromString([NSString stringWithFormat:
                @"set%@%@:", [key substringToIndex:1].uppercaseString,
                [key substringFromIndex:1]]);
            if ([config respondsToSelector:setter]) {
                [config setValue:tuning[key] forKey:key];
            }
        } @catch (__unused NSException *e) {}
    }
}

// Push Rhythm's current color into the Mitsuha view/config (v1.3.8).
// Evidence from MitsuhaSix's open UI layer: MSHFPreviewView colors
// its MSHFView via -updateWaveColor:subwaveColor: (CGColors), and
// the SpringBoard playback coordinator pushes artwork color via
// config.artworkColor with config.colorMode == 0 (artwork mode;
// 1 = Siri, 2 = custom). Our config is not registered with that
// coordinator, so nobody ever pushed a color and the bars rendered
// in Mitsuha's default grey. All calls guarded; returns YES only
// if at least one known color interface accepted the color.
- (BOOL)pushRealColor {
    if (!_mshfView && !_mshfConfig) { _mshfColorPushed = NO; return NO; }
    RHPrefs *p = RHPrefs.shared;
    UIColor *primary, *secondary;
    if ([p.color isEqualToString:@"rainbow"]) {
        primary = [UIColor colorWithHue:0.55 saturation:0.85 brightness:1 alpha:1];
        secondary = [UIColor colorWithHue:0.85 saturation:0.85 brightness:1 alpha:1];
    } else if ([p.color isEqualToString:@"artwork"] && !_artworkColor) {
        // No cover color yet: vivid cyan, never Mitsuha's grey.
        primary = secondary =
            [UIColor colorWithHue:0.52 saturation:0.85 brightness:1 alpha:1];
    } else {
        primary = [[self resolvedColor] colorWithAlphaComponent:1];
        // Boost a washed-out artwork average so bars stay vivid.
        if ([p.color isEqualToString:@"artwork"]) {
            CGFloat h, sat, bri, a;
            if ([primary getHue:&h saturation:&sat brightness:&bri alpha:&a] &&
                sat < 0.30) {
                primary = [UIColor colorWithHue:h saturation:0.55
                                     brightness:MAX(bri, 0.75) alpha:1];
            }
        }
        secondary = p.gradient
            ? [UIColor colorWithRed:p.color2R / 255.0 green:p.color2G / 255.0
                               blue:p.color2B / 255.0 alpha:1]
            : primary;
    }
    BOOL ok = NO;
    @try {
        SEL sel = NSSelectorFromString(@"updateWaveColor:subwaveColor:");
        if ([_mshfView respondsToSelector:sel]) {
            ((void (*)(id, SEL, CGColorRef, CGColorRef))objc_msgSend)(
                _mshfView, sel, primary.CGColor, secondary.CGColor);
            ok = YES;
        } else {
            SEL sel3 = NSSelectorFromString(
                @"updateWaveColor:subwaveColor:subSubwaveColor:");
            if ([_mshfView respondsToSelector:sel3]) {
                ((void (*)(id, SEL, CGColorRef, CGColorRef, CGColorRef))objc_msgSend)(
                    _mshfView, sel3, primary.CGColor, secondary.CGColor,
                    secondary.CGColor);
                ok = YES;
            }
        }
    } @catch (__unused NSException *e) {}
    @try {
        if ([_mshfConfig respondsToSelector:
                NSSelectorFromString(@"setArtworkColor:")]) {
            [_mshfConfig setValue:primary forKey:@"artworkColor"];
            ok = YES;
        }
        if ([_mshfConfig respondsToSelector:
                NSSelectorFromString(@"setColorMode:")]) {
            [_mshfConfig setValue:@0 forKey:@"colorMode"]; // artwork mode
        }
    } @catch (__unused NSException *e) {}
    _mshfColorPushed = ok;
    return ok;
}

- (UIView *)viewFromConfig:(id)config {
    @try {
        SEL viewSel = NSSelectorFromString(@"view");
        if ([config respondsToSelector:viewSel]) {
            id v = ((id (*)(id, SEL))objc_msgSend)(config, viewSel);
            if ([v isKindOfClass:[UIView class]]) return v;
        }
        SEL initSel = NSSelectorFromString(@"initializeViewWithFrame:");
        if ([config respondsToSelector:initSel]) {
            id v = ((id (*)(id, SEL, CGRect))objc_msgSend)(
                config, initSel, _view.bounds);
            if ([v isKindOfClass:[UIView class]]) return v;
        }
    } @catch (__unused NSException *e) {}
    return nil;
}

- (void)probeRealAudio {
    if (_mshfProbed) return;
    _mshfProbed = YES;
    @try {
        if (![self loadMitsuhaLibrary]) {
            [self writeRealStatus:@"未检测到服务（模拟中）：未找到 libmitsuhaforever 库，请确认 Mitsuha 6 已安装并注销"];
            return;
        }
        Class cls = objc_getClass("MSHFConfig");
        if (!cls) {
            [self writeRealStatus:@"检测到库但未找到 MSHFConfig 类（模拟中）"];
            return;
        }
        SEL initSel = NSSelectorFromString(@"initWithAppName:");
        if (![cls instancesRespondToSelector:initSel]) {
            [self writeRealStatus:@"检测到服务但接口不兼容（模拟中）：无 initWithAppName:"];
            return;
        }
        // Own appName first so the user's disabled Mitsuha surfaces
        // cannot switch Rhythm's config off; known names as fallback.
        for (NSString *appName in @[@"Rhythm", @"Springboard", @"HomeScreen"]) {
            id config = ((id (*)(id, SEL, id))objc_msgSend)(
                [cls alloc], initSel, appName);
            if (!config) continue;
            [self forceEnableConfig:config];
            [self tuneRealConfig:config];
            UIView *view = [self viewFromConfig:config];
            if (!view) continue;
            _mshfConfig = config;
            _mshfView = view;
            _mshfView.userInteractionEnabled = NO;
            // v1.3.8: hidden from the very start; fades in only after
            // color push + sustained motion confirm real audio data.
            _mshfView.alpha = 0;
            _mshfView.hidden = YES;
            _mshfShown = NO;
            _mshfMotionConfirmed = NO;
            _mshfView.frame = _view.bounds;
            _mshfView.autoresizingMask =
                UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
            [_view addSubview:_mshfView];
            if ([self pushRealColor]) {
                [self writeRealStatus:@"已接通：等待真实音频数据（模拟中，真实视图已隐藏）"];
            } else {
                [self writeRealStatus:@"已接通但颜色推送失败（模拟中）：真实视图已隐藏，避免灰柱"];
            }
            return;
        }
        [self writeRealStatus:@"检测到服务但视图创建失败（模拟中）"];
    } @catch (__unused NSException *e) {
        _mshfConfig = nil;
        [_mshfView removeFromSuperview];
        _mshfView = nil;
        [self writeRealStatus:@"检测到服务但激活异常（模拟中）"];
    }
}
- (BOOL)realAudioActive {
    return RHPrefs.shared.realAudio && _mshfView != nil;
}
// The Mitsuha view only animates between start/stop; drive it from
// playback + overlay visibility, exactly once per transition.
//
// v1.3.5: the grey columns the user kept seeing are this view. Its
// bars style defaults to 8 wide points, and the view used to stay
// visible whenever the real-audio switch was on — paused or with no
// audio data feeding it, that is a row of static grey columns over
// the (colored, moving) simulation. The simulation drawRect has no
// background track in any style. So the real view is now shown only
// while actually playing AND its layer geometry is changing (motion
// confirmed by hashing sublayer frames/paths — no rendering, the
// view itself is never touched). A short grace period after start
// lets it begin updating; if it stays static (service not feeding
// data on this device) it hides and the simulation carries the
// overlay alone, exactly the look the user approved. It keeps
// running while hidden and reappears if motion resumes.
// v1.3.8: the grace-period reveal still flashed grey columns when
// Mitsuha was enabled, so there is no grace reveal anymore: hidden
// from the start, Rhythm color pushed in (pushRealColor), fade in
// only after sustained motion confirms real audio data.
- (NSUInteger)mshfLayerHash:(CALayer *)layer depth:(NSInteger)depth {
    if (!layer || depth > 4) return 0;
    CALayer *p = layer.presentationLayer ?: layer;
    NSUInteger h = (NSUInteger)(p.frame.origin.x * 4) * 31 +
                   (NSUInteger)(p.frame.origin.y * 4);
    h = h * 31 + (NSUInteger)(p.frame.size.width * 4);
    h = h * 31 + (NSUInteger)(p.frame.size.height * 4);
    h = h * 31 + (NSUInteger)(p.bounds.size.width * 4);
    h = h * 31 + (NSUInteger)(p.bounds.size.height * 4);
    h = h * 31 + (NSUInteger)(p.opacity * 1000);
    if ([p isKindOfClass:[CAShapeLayer class]]) {
        CGPathRef path = ((CAShapeLayer *)p).path;
        if (path) {
            CGRect bb = CGPathGetBoundingBox(path);
            h = h * 31 + (NSUInteger)(bb.size.width * 4);
            h = h * 31 + (NSUInteger)(bb.size.height * 4);
            h = h * 31 + (NSUInteger)(bb.origin.y * 4);
        }
    }
    for (CALayer *sub in layer.sublayers) {
        h = h * 31 + [self mshfLayerHash:sub depth:depth + 1];
    }
    return h;
}
- (void)checkRealAudioMotion {
    if (!_mshfView || !_mshfStarted) return;
    CFTimeInterval now = CACurrentMediaTime();
    NSUInteger hash = 0;
    @try { hash = [self mshfLayerHash:_mshfView.layer depth:0]; }
    @catch (__unused NSException *e) { return; }
    if (now - _lastRealColorPush > 4.0) { // throttled (v1.5.8)
        _lastRealColorPush = now;
        [self pushRealColor];
    }
    if (hash != _mshfHash) {
        _mshfHash = hash;
        _mshfStaticSince = now;
        if (_mshfHashChanges == 0) _mshfMotionSince = now;
        _mshfHashChanges++;
        // Sustained motion only: at least 2 geometry changes spanning
        // ~0.8s, so a single layout jitter never reveals grey bars.
        if (!_mshfMotionConfirmed && _mshfHashChanges >= 2 &&
            now - _mshfMotionSince >= 0.8) {
            _mshfMotionConfirmed = YES;
            [self writeRealStatus:_mshfColorPushed
                ? @"已接通：真实音频律动显示中"
                : @"已接通但颜色推送失败（模拟中）：真实视图已隐藏，避免灰柱"];
        }
    } else if (now - _mshfStaticSince > 2.5) {
        _mshfMotionConfirmed = NO;
        _mshfHashChanges = 0;
        [self writeRealStatus:@"已接通但无音频数据（模拟中）：真实视图静止已隐藏"];
    }
    [self refreshRealAudioVisibility];
}
- (void)refreshRealAudioVisibility {
    if (!_mshfView) return;
    // v1.3.8: no grace-period reveal. The real view stays hidden
    // until playback + sustained motion + successful color push all
    // hold, then fades in; any condition dropping hides it at once.
    BOOL show = _mshfStarted && _mshfMotionConfirmed && _mshfColorPushed;
    if (show && !_mshfShown) {
        _mshfShown = YES;
        _mshfView.hidden = NO;
        _mshfView.alpha = 0;
        [UIView animateWithDuration:0.25 animations:^{
            self->_mshfView.alpha = 1.0;
        }];
    } else if (!show && _mshfShown) {
        _mshfShown = NO;
        [_mshfView.layer removeAllAnimations];
        _mshfView.hidden = YES;
        _mshfView.alpha = 0;
    } else if (!show) {
        _mshfView.hidden = YES;
        _mshfView.alpha = 0;
    }
}
- (void)updateRealAudioPlayback {
    if (!_mshfView) return;
    // Real view only while actually playing; paused (showWhenPaused)
    // shows the simulation wave alone, no static grey bars.
    BOOL want = [self realAudioActive] && !_view.hidden && _provider.playing;
    if (want != _mshfStarted) {
        _mshfStarted = want;
        if (want) {
            _mshfStartTime = CACurrentMediaTime();
            _mshfStaticSince = _mshfStartTime;
            _mshfHash = 0;
            _mshfHashChanges = 0;
            _mshfMotionConfirmed = NO;
            _mshfShown = NO;
            _mshfView.hidden = YES; // hidden until motion+color confirm
            _mshfView.alpha = 0;
            [self pushRealColor];
        } else {
            _mshfMotionConfirmed = NO;
            _mshfHashChanges = 0;
        }
        @try {
            SEL sel = NSSelectorFromString(want ? @"start" : @"stop");
            if ([_mshfView respondsToSelector:sel]) {
                ((void (*)(id, SEL))objc_msgSend)(_mshfView, sel);
            }
        } @catch (__unused NSException *e) {}
    }
    [self refreshRealAudioVisibility];
}


// --- Background luminance sampling (v1.2.2) ---
// Average luminance of the wallpaper behind the rhythm frame, via
// SBWallpaperController's image (all private access guarded). Falls
// back to the interface style; the outline halo covers the rest.
- (UIImage *)wallpaperImageForState:(RHDisplayState)state {
    @try {
        Class cls = objc_getClass("SBWallpaperController");
        if (!cls) return nil;
        id mgr = nil;
        if ([cls respondsToSelector:@selector(sharedInstanceIfExists)]) {
            mgr = ((id (*)(id, SEL))objc_msgSend)(cls, @selector(sharedInstanceIfExists));
        }
        if (!mgr && [cls respondsToSelector:@selector(sharedInstance)]) {
            mgr = ((id (*)(id, SEL))objc_msgSend)(cls, @selector(sharedInstance));
        }
        if (!mgr) return nil;
        // Variant: 0 = lock screen, 1 = home screen (best effort).
        NSInteger variant = (state == RHDisplayStateLock) ? 0 : 1;
        for (NSString *name in @[@"wallpaperImageForVariant:",
                                 @"_wallpaperImageForVariant:"]) {
            SEL sel = NSSelectorFromString(name);
            if ([mgr respondsToSelector:sel]) {
                id img = ((id (*)(id, SEL, NSInteger))objc_msgSend)(mgr, sel, variant);
                if ([img isKindOfClass:[UIImage class]]) return img;
            }
        }
        for (NSString *name in @[(state == RHDisplayStateLock
                                      ? @"lockScreenWallpaperImage"
                                      : @"homeScreenWallpaperImage"),
                                 @"wallpaperImage"]) {
            SEL sel = NSSelectorFromString(name);
            if ([mgr respondsToSelector:sel]) {
                id img = ((id (*)(id, SEL))objc_msgSend)(mgr, sel);
                if ([img isKindOfClass:[UIImage class]]) return img;
            }
        }
    } @catch (__unused NSException *e) {}
    return nil;
}

- (double)sampleBackgroundLuminance {
    RHPrefs *p = RHPrefs.shared;
    if (!p.adaptiveColor) return -1;
    RHDisplayState state = [self currentDisplayState];
    CFTimeInterval now = CACurrentMediaTime();
    CGRect frame = [self rhythmScreenFrame];
    BOOL frameMoved = fabs(frame.origin.x - _bgSampleFrame.origin.x) > 8 ||
                      fabs(frame.origin.y - _bgSampleFrame.origin.y) > 8 ||
                      fabs(frame.size.width - _bgSampleFrame.size.width) > 8 ||
                      fabs(frame.size.height - _bgSampleFrame.size.height) > 8;
    if (_bgLuminance >= 0 && !frameMoved &&
        state == (RHDisplayState)_bgSampleState && now - _bgSampleTime < 20.0) {
        return _bgLuminance;
    }
    _bgSampleTime = now;
    _bgSampleFrame = frame;
    _bgSampleState = state;
    double lum = -1;
    @try {
        UIImage *image = [self wallpaperImageForState:state];
        if (image.CGImage) {
            // Downsample the whole wallpaper, then average only the
            // pixels behind the rhythm frame.
            const int W = 36, H = 80;
            unsigned char *pixels = calloc(W * H * 4, 1);
            if (pixels) {
                CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
                CGContextRef ctx = CGBitmapContextCreate(
                    pixels, W, H, 8, W * 4, space,
                    kCGImageAlphaPremultipliedLast);
                if (ctx) {
                    CGContextDrawImage(ctx, CGRectMake(0, 0, W, H),
                                       image.CGImage);
                    CGRect screen = UIScreen.mainScreen.bounds;
                    int x0 = (int)RHClamp(frame.origin.x / screen.size.width * W, 0, W - 1);
                    int x1 = (int)RHClamp((frame.origin.x + frame.size.width) /
                                          screen.size.width * W, x0 + 1, W);
                    // Bitmap row 0 is the image bottom in CG coords.
                    int yTop = (int)RHClamp(frame.origin.y / screen.size.height * H, 0, H - 1);
                    int yBot = (int)RHClamp((frame.origin.y + frame.size.height) /
                                            screen.size.height * H, yTop + 1, H);
                    double sum = 0;
                    int n = 0;
                    for (int y = yTop; y < yBot; y++) {
                        int row = H - 1 - y;
                        for (int x = x0; x < x1; x++) {
                            unsigned char *px = pixels + (row * W + x) * 4;
                            sum += RHLuminanceRGB(px[0] / 255.0, px[1] / 255.0,
                                                  px[2] / 255.0);
                            n++;
                        }
                    }
                    if (n > 0) lum = sum / n;
                    CGContextRelease(ctx);
                }
                CGColorSpaceRelease(space);
                free(pixels);
            }
        }
    } @catch (__unused NSException *e) { lum = -1; }
    if (lum < 0) {
        // No wallpaper image: estimate from interface style.
        UIUserInterfaceStyle style =
            (_hostWindow ?: (UIWindow *)_view.window).traitCollection.userInterfaceStyle;
        lum = (style == UIUserInterfaceStyleDark) ? 0.03 : 0.85;
    }
    _bgLuminance = lum;
    return lum;
}

- (void)applyAdaptiveAppearance {
    RHPrefs *p = RHPrefs.shared;
    double lum = p.adaptiveColor ? [self sampleBackgroundLuminance] : -1;
    _view.adaptiveColor = p.adaptiveColor;
    _view.bgLuminance = lum;
    _particleView.adaptiveColor = p.adaptiveColor;
    _particleView.bgLuminance = lum;
    _view2.adaptiveColor = p.adaptiveColor;
    _view2.bgLuminance = lum;
    _particleView2.adaptiveColor = p.adaptiveColor;
    _particleView2.bgLuminance = lum;
    if (_mshfView) {
        CALayer *layer = _mshfView.layer;
        if (layer.shadowOpacity != 0) layer.shadowOpacity = 0;
        if (layer.shadowRadius != 0) layer.shadowRadius = 0;
        layer.masksToBounds = NO;
    }
    // v1.5.8: no forced redraw every timer tick; only when the
    // sampled luminance actually moved and the view is visible.
    if (!_view.hidden && fabs(lum - _lastAdaptiveLum) > 0.01) {
        _lastAdaptiveLum = lum;
        [_view setNeedsDisplay];
    }
}


// ---------------------------------------------------------------------------
// Dynamic Island avoidance (v1.3.6, horizontal since v1.3.7)
//
// The user-set position (posX/posY -> _baseFrame) is the baseline.
// When that frame overlaps the Dynamic Island, the view slides
// horizontally to the nearer side of the island (rhythm center
// left of the island center goes left, right goes right, dead
// center picks the roomier side), keeping an 8pt gap and its
// vertical position; as the island expands it keeps following
// sideways, and when the island shrinks back (or avoidance is
// switched off) it returns. A rhythm too wide to fit beside the
// island docks against the screen edge, as far from the island
// as the screen allows, never sliding off-screen. The offset is
// temporary only — saved posX/posY never change.
// pauses avoidance (release re-evaluates).
//
// Island rect detection: scan SpringBoard's windows for the system
// aperture window (SBSystemApertureWindow) and take the union of
// plausible aperture/island element views inside it (top area,
// pill-sized, roughly centered), all guarded. If nothing plausible
// is found, fall back to an estimate: the stock island pill
// (126x37 at the top center), widened while music is playing
// (compact Live Activity). Devices without a tall top safe area
// get no fallback, so notch-less phones are unaffected.
// ---------------------------------------------------------------------------

- (void)collectIslandCandidates:(UIView *)view depth:(NSInteger)depth
                          into:(NSMutableArray<NSValue *> *)out
                         count:(NSInteger *)count {
    if (!view || depth > 6 || *count > 400) return;
    (*count)++;
    @try {
        if (!view.hidden && view.alpha > 0.01 && view.window) {
            NSString *cls = NSStringFromClass(view.class);
            if ([cls containsString:@"Aperture"] ||
                [cls containsString:@"DynamicIsland"]) {
                CGRect r = [view convertRect:view.bounds toView:nil];
                CGRect screen = UIScreen.mainScreen.bounds;
                CGFloat cx = CGRectGetMidX(r);
                if (r.size.width >= 40 && r.size.width <= screen.size.width * 0.95 &&
                    r.size.height >= 20 && r.size.height <= 130 &&
                    r.origin.y >= -10 && r.origin.y <= 140 &&
                    cx >= screen.size.width * 0.22 &&
                    cx <= screen.size.width * 0.78) {
                    [out addObject:[NSValue valueWithCGRect:r]];
                }
            }
        }
        for (UIView *sub in view.subviews) {
            [self collectIslandCandidates:sub depth:depth + 1 into:out count:count];
        }
    } @catch (__unused NSException *e) {}
}

- (CGRect)dynamicIslandRect {
    CGRect screen = UIScreen.mainScreen.bounds;
    @try {
        NSMutableArray<NSValue *> *candidates = [NSMutableArray array];
        for (UIWindow *win in UIApplication.sharedApplication.windows) {
            NSString *cls = NSStringFromClass(win.class);
            if (![cls containsString:@"SystemAperture"]) continue;
            if (win.hidden || win.alpha < 0.01) continue;
            NSInteger count = 0;
            [self collectIslandCandidates:win depth:0 into:candidates count:&count];
        }
        if (candidates.count) {
            // v1.4.9: prefer the widest pill-like candidate (height
            // 28-64, near the top, roughly centred). Picking the
            // smallest >=90pt element could latch onto an inner
            // indicator narrower than the real pill, underestimating
            // the island and docking the rhythm over its edge.
            CGRect pill = CGRectNull;
            for (NSValue *v in candidates) {
                CGRect r = v.CGRectValue;
                CGFloat dcx = fabs(CGRectGetMidX(r) - screen.size.width / 2);
                if (r.size.width >= 110 && r.size.width <= 360 &&
                    r.size.height >= 28 && r.size.height <= 64 &&
                    r.origin.y >= -4 && r.origin.y <= 40 &&
                    dcx <= screen.size.width * 0.18) {
                    if (CGRectIsNull(pill) || r.size.width > pill.size.width)
                        pill = r;
                }
            }
            if (!CGRectIsNull(pill)) return CGRectInset(pill, -3, -2);
            // Smallest plausible pill wins over big containers: start
            // from the candidate with the least area, then union in
            // neighbours that overlap it (split-island elements).
            // Prefer a pill-sized candidate (>=90pt wide) over tiny
            // inner indicators; among those, the smallest area is
            // the pill itself rather than a container.
            CGRect best = CGRectNull;
            for (NSValue *v in candidates) {
                CGRect r = v.CGRectValue;
                if (r.size.width < 90) continue;
                if (CGRectIsNull(best) ||
                    r.size.width * r.size.height < best.size.width * best.size.height) {
                    best = r;
                }
            }
            if (CGRectIsNull(best)) {
                best = candidates.firstObject.CGRectValue;
                for (NSValue *v in candidates) {
                    CGRect r = v.CGRectValue;
                    if (r.size.width * r.size.height < best.size.width * best.size.height) {
                        best = r;
                    }
                }
            }
            CGRect uni = best;
            for (NSValue *v in candidates) {
                CGRect r = v.CGRectValue;
                CGRect grown = CGRectInset(uni, -70, -30);
                if (CGRectIntersectsRect(grown, r) &&
                    r.size.width <= 320 && r.size.height <= 80) {
                    uni = CGRectUnion(uni, r);
                }
            }
            if (uni.size.height <= 150 && uni.origin.y <= 140)
                return CGRectInset(uni, -3, -2);
        }
    } @catch (__unused NSException *e) {}
    // Fallback estimate (island devices have a tall top safe area).
    CGFloat safeTop = 0;
    @try {
        // v1.4.9: the rhythm window is shrunk to the overlay, so
        // its own safeAreaInsets.top is often 0 away from the top
        // of the screen and the fallback estimate silently never
        // fired. Take the largest top inset among all windows.
        for (UIWindow *win in UIApplication.sharedApplication.windows)
            safeTop = MAX(safeTop, win.safeAreaInsets.top);
    } @catch (__unused NSException *e) {}
    if (safeTop < 50) return CGRectNull;
    CGFloat w = _provider.playing ? 196 : 126;
    CGFloat h = _provider.playing ? 50 : 37;
    return CGRectMake((screen.size.width - w) / 2, 11, w, h);
}

- (CGRect)dynamicIslandRectCached {
    CFTimeInterval now = CACurrentMediaTime();
    if (_cachedIslandTime > 0 && now - _cachedIslandTime < 0.5)
        return _cachedIslandRect;
    _cachedIslandRect = [self dynamicIslandRect];
    _cachedIslandTime = now;
    return _cachedIslandRect;
}

// Shared avoidance target for both modules. avoiding/side carry
// the hysteresis + sticky-side state per module.
- (CGFloat)avoidanceTargetForBase:(CGRect)base
                         avoiding:(BOOL *)avoidingPtr
                             side:(NSInteger *)sidePtr {
    RHPrefs *p = RHPrefs.shared;
    CGRect screen = UIScreen.mainScreen.bounds;
    BOOL avoiding = *avoidingPtr;
    NSInteger sideState = *sidePtr;
    CGFloat target = 0;
    if (p.islandAvoid && p.enabled) {
        // Only bother when the baseline is anywhere near the island.
        if (base.origin.y < 280 || avoiding) {
            CGRect island = [self dynamicIslandRectCached];
            if (!CGRectIsNull(island) && !CGRectIsEmpty(island)) {
                BOOL yOverlap = CGRectGetMaxY(base) > CGRectGetMinY(island) &&
                                CGRectGetMinY(base) < CGRectGetMaxY(island);
                // Horizontal intrusion of the baseline into the island.
                CGFloat overlapW = MIN(CGRectGetMaxX(base), CGRectGetMaxX(island)) -
                                   MAX(CGRectGetMinX(base), CGRectGetMinX(island));
                // Clearance when already beside the island.
                CGFloat clearance = MAX(CGRectGetMinX(island) - CGRectGetMaxX(base),
                                        CGRectGetMinX(base) - CGRectGetMaxX(island));
                if (yOverlap) {
                    if (!avoiding && overlapW > 0) avoiding = YES;
                    if (avoiding && clearance >= 2) {
                        avoiding = NO;
                        sideState = 0;
                    }
                    if (avoiding) {
                        CGFloat w = base.size.width;
                        // Docked origins on each chosenSide, 8pt clear of
                        // the island, clamped onto the screen (a
                        // too-wide rhythm docks at the edge).
                        CGFloat maxOriginX = MAX(0, screen.size.width - w);
                        CGFloat leftOrigin = MIN(MAX(CGRectGetMinX(island) - 8 - w, 0),
                                                 maxOriginX);
                        CGFloat rightOrigin = MIN(MAX(CGRectGetMaxX(island) + 8, 0),
                                                  maxOriginX);
                        CGFloat leftOffset = leftOrigin - base.origin.x;
                        CGFloat rightOffset = rightOrigin - base.origin.x;
                        // Remaining overlap with the island per chosenSide.
                        CGFloat leftOverlap = MIN(leftOrigin + w, CGRectGetMaxX(island)) -
                                              MAX(leftOrigin, CGRectGetMinX(island));
                        CGFloat rightOverlap = MIN(rightOrigin + w, CGRectGetMaxX(island)) -
                                               MAX(rightOrigin, CGRectGetMinX(island));
                        // Preferred chosenSide: by center, dead center
                        // picks the roomier chosenSide. Sticky while
                        // avoiding so a shifting island cannot
                        // flip the rhythm back and forth.
                        NSInteger chosenSide = sideState;
                        if (chosenSide == 0) {
                            CGFloat dc = CGRectGetMidX(base) - CGRectGetMidX(island);
                            if (dc < -1) chosenSide = -1;
                            else if (dc > 1) chosenSide = 1;
                            else chosenSide = (CGRectGetMinX(island) >=
                                         screen.size.width - CGRectGetMaxX(island)) ? -1 : 1;
                        }
                        // If the preferred chosenSide cannot clear the
                        // island but the other chosenSide can, switch.
                        // If neither can (too wide), take the chosenSide
                        // with less remaining overlap.
                        CGFloat prefOverlap = chosenSide < 0 ? leftOverlap : rightOverlap;
                        CGFloat otherOverlap = chosenSide < 0 ? rightOverlap : leftOverlap;
                        if (prefOverlap > 0 && otherOverlap <= 0) {
                            chosenSide = -chosenSide;
                        } else if (prefOverlap > 0 && otherOverlap > 0 &&
                                   otherOverlap < prefOverlap - 1) {
                            chosenSide = -chosenSide;
                        }
                        sideState = chosenSide;
                        target = chosenSide < 0 ? leftOffset : rightOffset;
                    }
                } else {
                    avoiding = NO;
                    sideState = 0;
                }
            } else {
                avoiding = NO;
                sideState = 0;
            }
        } else {
            avoiding = NO;
            sideState = 0;
        }
    } else {
        avoiding = NO;
        sideState = 0;
    }
    // Never slide the rhythm off either edge of the screen.
    CGFloat minOffset = -base.origin.x;
    CGFloat maxOffset = screen.size.width - CGRectGetMaxX(base);
    if (maxOffset < minOffset) maxOffset = minOffset;
    target = MIN(MAX(target, minOffset), maxOffset);
    *avoidingPtr = avoiding;
    *sidePtr = sideState;
    return target;
}

- (void)updateIslandAvoidanceAnimated:(BOOL)animated {
    if (!_view || CGRectIsEmpty(_baseFrame)) return;
    CGRect screen = UIScreen.mainScreen.bounds;
    if (!CGSizeEqualToSize(_lastScreenSize, CGSizeZero) &&
        !CGSizeEqualToSize(_lastScreenSize, screen.size)) {
        _lastScreenSize = screen.size;
        _cachedIslandTime = 0;
        [self applyPrefs];
        return;
    }
    _lastScreenSize = screen.size;
    CGFloat target = [self avoidanceTargetForBase:_baseFrame
                                         avoiding:&_islandAvoiding
                                             side:&_islandSide];
    CGRect frame = _baseFrame;
    frame.origin.x += target;
    CGRect current = [self rhythmScreenFrame];
    if (fabs(target - _islandTargetX) < 1 &&
        fabs(frame.origin.x - current.origin.x) < 1 &&
        fabs(frame.origin.y - current.origin.y) < 1) {
        _islandOffsetX = target;
        return;
    }
    _islandTargetX = target;
    if (animated && !_view.hidden) {
        [UIView animateWithDuration:0.32 delay:0
             usingSpringWithDamping:0.86 initialSpringVelocity:0.4
                            options:UIViewAnimationOptionBeginFromCurrentState |
                                    UIViewAnimationOptionAllowUserInteraction
                         animations:^{ [self setRhythmScreenFrame:frame]; }
                         completion:^(BOOL finished) {
                             if (finished && fabs(self->_islandTargetX - target) < 0.5)
                                 [self setRhythmScreenFrame:frame];
                         }];
    } else {
        [self setRhythmScreenFrame:frame];
    }
    _islandOffsetX = target;
    _bgSampleTime = 0;
}

- (void)updateIslandAvoidance2Animated:(BOOL)animated {
    if (!_view2 || CGRectIsEmpty(_baseFrame2)) return;
    if (!RHPrefs.shared.module2Enabled) return;
    CGFloat target = [self avoidanceTargetForBase:_baseFrame2
                                         avoiding:&_islandAvoiding2
                                             side:&_islandSide2];
    CGRect frame = _baseFrame2;
    frame.origin.x += target;
    CGRect current = [self rhythmScreenFrame2];
    if (fabs(target - _islandTargetX2) < 1 &&
        fabs(frame.origin.x - current.origin.x) < 1 &&
        fabs(frame.origin.y - current.origin.y) < 1) {
        _islandOffsetX2 = target;
        return;
    }
    _islandTargetX2 = target;
    if (animated && !_view2.hidden) {
        [UIView animateWithDuration:0.32 delay:0
             usingSpringWithDamping:0.86 initialSpringVelocity:0.4
                            options:UIViewAnimationOptionBeginFromCurrentState |
                                    UIViewAnimationOptionAllowUserInteraction
                         animations:^{ [self setRhythmScreenFrame2:frame]; }
                         completion:^(BOOL finished) {
                             if (finished && fabs(self->_islandTargetX2 - target) < 0.5)
                                 [self setRhythmScreenFrame2:frame];
                         }];
    } else {
        [self setRhythmScreenFrame2:frame];
    }
    _islandOffsetX2 = target;
}

// Particle layer follows the rhythm frame, extended upward by
// 3.4x the rhythm height (min 340pt) so bubbles can rise 3-4x,
// sideways by 72pt for sparks/meteors, and only 12pt below the
// rhythm bottom (every style triggers upward; the old 1.8x
// downward fall zone is gone).
//
// v1.5.1 alignment fix: the particle frame is CLIPPED to the screen and
// rhythmTop/rhythmLeft are derived from the clipped origin.
// Before, a rhythm near the top (e.g. in the status bar) gave
// the frame a negative origin; the system clamped the window
// back on-screen but rhythmTop stayed at the full upward
// extension, so every particle spawned that far BELOW the
// rhythm — a whole block of effects under it, over the buttons.
- (void)syncParticleView:(RHParticleView *)pv
                  rhythm:(CGRect)r {
    if (!pv) return;
    CGRect screen = UIScreen.mainScreen.bounds;
    CGFloat up = MAX(r.size.height * 3.4, 340);
    CGFloat side = 72;
    CGFloat x0 = MAX(screen.origin.x, r.origin.x - side);
    CGFloat x1 = MIN(screen.origin.x + screen.size.width,
                     r.origin.x + r.size.width + side);
    CGFloat y0 = MAX(screen.origin.y, r.origin.y - up);
    CGFloat y1 = MIN(screen.origin.y + screen.size.height,
                     r.origin.y + r.size.height + 12);
    if (x1 <= x0 || y1 <= y0) { // rhythm fully off-screen: degenerate
        x0 = r.origin.x; x1 = r.origin.x + r.size.width;
        y0 = r.origin.y; y1 = r.origin.y + r.size.height;
    }
    pv.frame = CGRectMake(x0, y0, x1 - x0, y1 - y0);
    pv.rhythmTop = r.origin.y - y0;
    pv.rhythmLeft = r.origin.x - x0;
    pv.rhythmWidth = r.size.width;
    pv.rhythmHeight = r.size.height;
    // Decorative only: never claim a touch, in any mode.
    pv.userInteractionEnabled = NO;
}
- (void)syncParticleFrame {
    if (!_particleView || !_view) return;
    [self syncParticleView:_particleView
                    rhythm:[self rhythmScreenFrame]];
}
- (void)syncParticleFrame2 {
    if (!_particleView2 || !_view2) return;
    [self syncParticleView:_particleView2
                    rhythm:[self rhythmScreenFrame2]];
}
- (void)applyPrefs {
    RHPrefs *p = RHPrefs.shared;
    CGRect screen = UIScreen.mainScreen.bounds;
    CGFloat w = MIN((CGFloat)p.width, screen.size.width);
    CGFloat h = (CGFloat)p.height;
    CGFloat cx = screen.size.width * (CGFloat)p.posX / 100.0;
    CGFloat cy = screen.size.height * (CGFloat)p.posY / 100.0;
    _baseFrame = CGRectMake(cx - w / 2, cy - h / 2, w, h);
    _lastScreenSize = screen.size;
    _islandAvoiding = NO; _islandSide = 0;
    _cachedIslandTime = 0; // settings changed: re-detect the island now
    [self setRhythmScreenFrame:CGRectOffset(_baseFrame, _islandOffsetX, 0)];
    _view.style = p.style;
    _view.mirror = p.mirror;
    _view.rainbow = [p.color isEqualToString:@"rainbow"];
    _view.gradient = p.gradient && !_view.rainbow;
    _view.alpha = (CGFloat)p.opacity / 100.0;
    _view.glass = p.glass;
    _view.glassIntensity = p.glassIntensity;
    _particleView.style = p.style;
    _particleView.mirror = p.mirror;
    _particleView.rainbow = _view.rainbow;
    _particleView.gradient = _view.gradient;
    _particleView.alpha = _view.alpha;
    _particleView.glass = p.glass;
    _particleView.particlesEnabled = p.particles;
    _particleView.particlesStyle = p.particlesStyle;
    _particleView.particlesDensity = p.particlesDensity;
    _particleView.particlesSize = p.particlesSize;
    _particleView.particlesSpeed = p.particlesSpeed;
    if (!p.particles) [_particleView clearParticles];
    [self syncParticleFrame];
    // Second module (v1.5.0): independent core settings; particle
    // style/density/size/speed, glass intensity, opacity, mirror,
    // sensitivity and display scope follow module 1.
    {
        CGFloat w2 = MIN((CGFloat)p.m2Width, screen.size.width);
        CGFloat h2 = (CGFloat)p.m2Height;
        CGFloat cx2 = screen.size.width * (CGFloat)p.m2PosX / 100.0;
        CGFloat cy2 = screen.size.height * (CGFloat)p.m2PosY / 100.0;
        _baseFrame2 = CGRectMake(cx2 - w2 / 2, cy2 - h2 / 2, w2, h2);
        _islandAvoiding2 = NO; _islandSide2 = 0;
        [self setRhythmScreenFrame2:CGRectOffset(_baseFrame2, _islandOffsetX2, 0)];
        _view2.style = p.m2Style;
        _view2.mirror = p.mirror;
        _view2.rainbow = [p.m2Color isEqualToString:@"rainbow"];
        _view2.gradient = p.gradient && !_view2.rainbow;
        _view2.alpha = _view.alpha;
        _view2.glass = p.m2Glass;
        _view2.glassIntensity = p.glassIntensity;
        _particleView2.style = p.m2Style;
        _particleView2.mirror = p.mirror;
        _particleView2.rainbow = _view2.rainbow;
        _particleView2.gradient = _view2.gradient;
        _particleView2.alpha = _view.alpha;
        _particleView2.glass = p.m2Glass;
        _particleView2.particlesEnabled = p.m2Particles;
        _particleView2.particlesStyle = p.particlesStyle;
        // Split the particle budget when both modules emit.
        double densityK = p.module2Enabled ? 0.7 : 1.0;
        _particleView.particlesDensity = p.particlesDensity * densityK;
        _particleView2.particlesDensity = p.particlesDensity * densityK;
        _particleView2.particlesSize = p.particlesSize;
        _particleView2.particlesSpeed = p.particlesSpeed;
        if (!p.m2Particles || !p.module2Enabled) [_particleView2 clearParticles];
        [self syncParticleFrame2];
        _particleView2.userInteractionEnabled = NO;
        _view2.userInteractionEnabled = NO;
    }
    [self probeRealAudio];
    if (!p.realAudio) {
        [self writeRealStatus:@"真实音频开关已关（模拟中）"];
    } else if (_mshfView && _realStatus &&
               [_realStatus hasPrefix:@"真实音频开关已关"]) {
        [self writeRealStatus:@"已接通：等待真实音频数据（模拟中，真实视图已隐藏）"];
    }
    if (_mshfView) {
        [self pushRealColor]; // color settings may have changed
        _mshfView.frame = _view.bounds;
        _mshfView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self refreshRealAudioVisibility];
    }
    // Fully touch-transparent in every mode (main-window
    // mount, or the dedicated passthrough window in-app).
    _container.userInteractionEnabled = NO;
    _particleView.userInteractionEnabled = NO;
    _view.userInteractionEnabled = NO;
    if (_mshfView) _mshfView.userInteractionEnabled = NO;
    [self applyAdaptiveAppearance];
    [self updateVisibility];
    [self updateRealAudioPlayback];
    [self updateIslandAvoidanceAnimated:YES];
    [self updateIslandAvoidance2Animated:YES];
}

- (void)updateVisibility {
    [self ensureMounted];
    if (!_view || !_particleView || !_view2 || !_particleView2) return;
    RHPrefs *p = RHPrefs.shared;
    RHDisplayState state = [self currentDisplayState];
    BOOL inScope;
    switch (p.displayScope) {
        case 0:  inScope = (state == RHDisplayStateHome); break; // home only
        case 2:  inScope = YES; break;                           // always
        default: inScope = (state != RHDisplayStateApp); break;  // home + lock
    }
    BOOL rhythmShow = p.enabled && inScope &&
                      (_provider.playing || p.showWhenPaused);
    // Resident effects: particles keep spawning at the rhythm's
    // position even with no music and the rhythm itself hidden;
    // display scope still applies.
    BOOL particleShow = p.enabled && p.particles && inScope &&
                        (_provider.playing || p.showWhenPaused ||
                         p.particlesAlways);
    _view.hidden = !rhythmShow;
    _particleView.hidden = !particleShow;
    BOOL rhythm2Show = rhythmShow && p.module2Enabled;
    BOOL particle2Show = p.enabled && p.module2Enabled && p.m2Particles &&
                         inScope && (_provider.playing || p.showWhenPaused ||
                                     p.particlesAlways);
    _view2.hidden = !rhythm2Show;
    _particleView2.hidden = !particle2Show;
    _link.paused = !(rhythmShow || particleShow || rhythm2Show || particle2Show);
    NSInteger fps = [self desiredFPS];
    if (_link.preferredFramesPerSecond != fps)
        _link.preferredFramesPerSecond = fps;
    [self updateRealAudioPlayback];
}

- (void)appWillResignActive { _springBoardActive = NO; [self updateVisibility]; }
- (void)appDidBecomeActive {
    _springBoardActive = YES;
    [self pollNowPlaying];
    [self updateVisibility];
}

- (void)tick:(CADisplayLink *)link {
    RHPrefs *p = RHPrefs.shared;
    NSInteger fps = [self desiredFPS];
    if (link.preferredFramesPerSecond != fps)
        link.preferredFramesPerSecond = fps;
    _view.huePhase = fmod(link.timestamp * 0.05, 1.0);
    // Module 1: skip all level/color work when both its views
    // are hidden (e.g. only module 2 showing).
    if (!_view.hidden || !_particleView.hidden) {
        const double *buf = [_provider levelsBufferForCount:p.bars
                                                       time:link.timestamp
                                                sensitivity:p.sensitivity];
        double wave[64];
        if (!_provider.playing && (p.showWhenPaused || p.particlesAlways)) {
            for (NSInteger i = 0; i < p.bars; i++)
                wave[i] = 0.10 + 0.06 * sin(link.timestamp * 2.0 + i * 0.55);
            buf = wave;
        }
        [_view setLevelBuffer:buf count:p.bars];
        if (!_cachedPrimary || ![p.color isEqualToString:_cachedColorName] ||
            _cachedArtwork != _artworkColor ||
            _cachedRGB[0] != p.colorR || _cachedRGB[1] != p.colorG ||
            _cachedRGB[2] != p.colorB || _cachedRGB[3] != p.color2R ||
            _cachedRGB[4] != p.color2G || _cachedRGB[5] != p.color2B) {
            _cachedColorName = p.color;
            _cachedRGB[0] = p.colorR; _cachedRGB[1] = p.colorG;
            _cachedRGB[2] = p.colorB; _cachedRGB[3] = p.color2R;
            _cachedRGB[4] = p.color2G; _cachedRGB[5] = p.color2B;
            _cachedArtwork = _artworkColor;
            _cachedPrimary = [self resolvedColor];
            _cachedSecondary = [UIColor colorWithRed:p.color2R / 255.0
                                               green:p.color2G / 255.0
                                                blue:p.color2B / 255.0 alpha:1];
            _view.primaryColor = _cachedPrimary;
            _view.secondaryColor = _cachedSecondary;
            _particleView.primaryColor = _cachedPrimary;
            _particleView.secondaryColor = _cachedSecondary;
        }
        if (!_view.hidden) [_view setNeedsDisplay];
        [_particleView setLevelBuffer:buf count:p.bars];
        _particleView.huePhase = _view.huePhase;
        _particleView.playing = _provider.playing || p.particlesAlways;
        _particleView.constantRate = !_provider.playing && p.particlesAlways;
        if (!_particleView.hidden &&
            (_particleView.playing || [_particleView hasParticles]))
            [_particleView invalidateParticles];
    }
    // Second module: own provider, same displayLink.
    if (p.module2Enabled && (!_view2.hidden || !_particleView2.hidden)) {
        _provider2.playing = _provider.playing;
        const double *buf2 = [_provider2 levelsBufferForCount:p.m2Bars
                                                         time:link.timestamp
                                                  sensitivity:p.sensitivity];
        double wave2[64];
        if (!_provider.playing && (p.showWhenPaused || p.particlesAlways)) {
            for (NSInteger i = 0; i < p.m2Bars; i++)
                wave2[i] = 0.10 + 0.06 * sin(link.timestamp * 2.0 + i * 0.55 + 1.3);
            buf2 = wave2;
        }
        [_view2 setLevelBuffer:buf2 count:p.m2Bars];
        _view2.huePhase = _view.huePhase;
        if (!_cachedPrimary2 || ![p.m2Color isEqualToString:_cachedColorName2] ||
            _cachedRGB2[0] != p.m2ColorR || _cachedRGB2[1] != p.m2ColorG ||
            _cachedRGB2[2] != p.m2ColorB ||
            ([p.m2Color isEqualToString:@"artwork"] &&
             _view2.primaryColor != _artworkColor)) {
            _cachedColorName2 = p.m2Color;
            _cachedRGB2[0] = p.m2ColorR; _cachedRGB2[1] = p.m2ColorG;
            _cachedRGB2[2] = p.m2ColorB;
            _cachedPrimary2 = [self resolvedColorForName:p.m2Color
                                                       r:p.m2ColorR g:p.m2ColorG b:p.m2ColorB];
            _view2.primaryColor = _cachedPrimary2;
            _view2.secondaryColor = _cachedSecondary;
            _particleView2.primaryColor = _cachedPrimary2;
            _particleView2.secondaryColor = _cachedSecondary;
        }
        if (!_view2.hidden) [_view2 setNeedsDisplay];
        [_particleView2 setLevelBuffer:buf2 count:p.m2Bars];
        _particleView2.huePhase = _view.huePhase;
        _particleView2.playing = _provider.playing || p.particlesAlways;
        _particleView2.constantRate = !_provider.playing && p.particlesAlways;
        if (!_particleView2.hidden &&
            (_particleView2.playing || [_particleView2 hasParticles]))
            [_particleView2 invalidateParticles];
    }
    // Island avoidance re-check 4x/s (was ~16x/s); the island
    // rect itself is cached 0.5s and cleared on playback change.
    if (link.timestamp - _lastIslandCheck > 0.25) {
        _lastIslandCheck = link.timestamp;
        [self updateIslandAvoidanceAnimated:YES];
        [self updateIslandAvoidance2Animated:YES];
    }
    static CFTimeInterval lastCheck;
    if (link.timestamp - lastCheck > 1.0) {
        lastCheck = link.timestamp;
        [self updateVisibility];
        [self updateRealAudioPlayback];
        [self checkRealAudioMotion];
    }
}

@end

// ---------------------------------------------------------------------------
// Entry point
// ---------------------------------------------------------------------------

__attribute__((constructor))
static void RHInit(void) {
    @autoreleasepool {
        NSString *bundleID = NSBundle.mainBundle.bundleIdentifier;
        if (![bundleID isEqualToString:@"com.apple.springboard"]) return;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [[RHController shared] start];
        });
    }
}
