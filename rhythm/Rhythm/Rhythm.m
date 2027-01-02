// Rhythm — standalone music rhythm (spectrum-style) visualizer overlay.
// v1.5.1: particle window clipped to the screen and rhythmTop /
// rhythmLeft derived from the actual (clipped) window origin.
// Previously a rhythm near the top pushed the particle window
// origin above the screen; the system clamped the window back
// on-screen while the internal offset stayed large, so every
// effect spawned a whole block below the rhythm. The downward
// fall-zone extension is gone (all styles trigger upward).
// v1.5.0: second independent rhythm module (module2Enabled, m2*
// keys, own position/size/style/color/glass/particles/drag/
// avoidance); avoidance no longer fights dragging (paused while
// dragging, dropped visible position becomes the new baseline).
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
@property (nonatomic) BOOL draggable; // legacy key, kept for compat; dragging is always on (v1.0.4)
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
- (void)writePosX:(double)x posY:(double)y;
- (void)writeM2PosX:(double)x posY:(double)y;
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
- (void)writePosX:(double)x posY:(double)y {
    _posX = RHClamp(x, 0, 100);
    _posY = RHClamp(y, 0, 100);
    CFPreferencesSetAppValue(CFSTR("posX"), (__bridge CFNumberRef)@(_posX),
                             (__bridge CFStringRef)kRHPrefsDomain);
    CFPreferencesSetAppValue(CFSTR("posY"), (__bridge CFNumberRef)@(_posY),
                             (__bridge CFStringRef)kRHPrefsDomain);
    CFPreferencesAppSynchronize((__bridge CFStringRef)kRHPrefsDomain);
}
- (void)writeM2PosX:(double)x posY:(double)y {
    _m2PosX = RHClamp(x, 0, 100);
    _m2PosY = RHClamp(y, 0, 100);
    CFPreferencesSetAppValue(CFSTR("m2PosX"), (__bridge CFNumberRef)@(_m2PosX),
                             (__bridge CFStringRef)kRHPrefsDomain);
    CFPreferencesSetAppValue(CFSTR("m2PosY"), (__bridge CFNumberRef)@(_m2PosY),
                             (__bridge CFStringRef)kRHPrefsDomain);
    CFPreferencesAppSynchronize((__bridge CFStringRef)kRHPrefsDomain);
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
- (NSArray<NSNumber *> *)levelsForCount:(NSInteger)count time:(CFTimeInterval)t
                            sensitivity:(double)sensitivity;
@end

@implementation RHLevelProvider {
    // v1.4.7 perf: plain C buffers, no NSNumber boxing per band.
    double _smoothed[64];
    double _peaks[64];
    double _seeds[64];
    NSMutableArray<NSNumber *> *_out; // reused output array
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
        _out = [NSMutableArray array];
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

- (NSArray<NSNumber *> *)levelsForCount:(NSInteger)count time:(CFTimeInterval)t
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

    double targets[64];
    for (NSInteger i = 0; i < count; i++) {
        double frac = count > 1 ? (double)i / (double)(count - 1) : 0;
        double seed = _seeds[i % 64];
        // Bass: kick transient concentrated at the low end.
        double bass = exp(-frac * 3.4) * (0.22 + 0.95 * beat);
        // Snare body around the upper mids.
        double snare = exp(-pow((frac - 0.58) / 0.26, 2)) * _snare;
        // Melody: discrete note bump + a quieter harmonic above it.
        double note = exp(-pow((frac - _noteCenter) / 0.13, 2)) * _noteStrength;
        double harmonic = exp(-pow((frac - MIN(_noteCenter + 0.22, 0.97)) / 0.09, 2))
                          * _noteStrength * 0.35;
        // Mid body: slow swell, much weaker than the note events.
        double mid = exp(-pow((frac - 0.42) / 0.30, 2)) *
                     (0.16 + 0.22 * (0.5 + 0.5 * sin(t * (2.2 + seed * 3.0) + seed * 31.0)));
        // High: hats on the offbeat plus fast shimmer.
        double high = pow(frac, 1.6) *
                      (0.14 + 0.65 * offbeat) *
                      (0.5 + 0.5 * sin(t * (9.0 + seed * 11.0) + frac * 26.0));
        // Per-band jitter: real spectra are never perfectly smooth.
        double jitter = 0.05 * sin(t * (23.0 + seed * 29.0) + seed * 91.0);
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
    if ((NSInteger)_out.count != count) {
        [_out removeAllObjects];
        for (NSInteger i = 0; i < count; i++) [_out addObject:@0];
    }
    for (NSInteger i = 0; i < count; i++) {
        double target = raw[i];
        double cur = _smoothed[i % 64];
        double coeff = target > cur ? 0.78 : 0.16;
        cur += (target - cur) * coeff;
        if (!isfinite(cur)) cur = 0;
        cur = RHClamp(cur, 0.0, 1.0);
        _smoothed[i % 64] = cur;
        double peak = _peaks[i % 64];
        peak = MAX(cur, peak - 0.012 - peak * 0.03);
        if (!isfinite(peak)) peak = cur;
        peak = RHClamp(peak, 0.0, 1.0);
        _peaks[i % 64] = peak;
        _out[i] = @(RHClamp(MAX(cur, peak * 0.92), 0.0, 1.0));
    }
    return _out;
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
@property (nonatomic, strong) NSArray<NSNumber *> *levels;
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

@implementation RHView {
    // Level history for center diffusion (style 7): snapshots of the
    // spectrum with timestamps, so columns farther from the center
    // can replay the center's motion with a distance-based delay —
    // a drum hit jumps at the center first, then the ripple travels
    // outward to both sides with natural attenuation.
    NSMutableArray<NSDictionary *> *_history;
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
        _levels = @[];
        _bgLuminance = -1;
        _glass = YES;
        _glassIntensity = 70;
        _history = [NSMutableArray array];
    }
    return self;
}
- (void)setLevels:(NSArray<NSNumber *> *)levels {
    // v1.4.7 perf: no copy and no history bookkeeping unless the
    // diffusion style actually replays snapshots.
    if (self.style != 7) { _levels = levels; return; }
    _levels = [levels copy];
    if (!_levels.count) return;
    CFTimeInterval now = CACurrentMediaTime();
    NSDictionary *last = _history.lastObject;
    if (last && now - [last[@"t"] doubleValue] < 0.012) {
        _history[_history.count - 1] = @{@"t": @(now), @"levels": _levels};
    } else {
        [_history addObject:@{@"t": @(now), @"levels": _levels}];
    }
    while (_history.count > 2 &&
           now - [_history.firstObject[@"t"] doubleValue] > 0.7) {
        [_history removeObjectAtIndex:0];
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
    if (!count || !self.levels.count) return 0;
    double frac = count > 1 ? (double)i / (double)(count - 1) : 0.5;
    double dist = fabs(frac - 0.5) * 2.0; // 0 center, 1 edge
    double side = frac < 0.5 ? (self.mirror ? 1.0 : 0.88)
                             : (self.mirror ? 1.0 : 1.12);
    double delay = dist * 0.28 * side;
    CFTimeInterval target = CACurrentMediaTime() - delay;
    NSArray<NSNumber *> *snap = self.levels;
    for (NSDictionary *entry in _history) {
        if ([entry[@"t"] doubleValue] <= target) snap = entry[@"levels"];
        else break;
    }
    if (!snap.count) snap = self.levels;
    NSInteger n = (NSInteger)snap.count;
    // Delayed energy envelope: peak (mildly bass-weighted) plus the
    // bass-weighted average, gained so the ripple reaches the edges.
    double peak = 0, energy = 0, weight = 0;
    for (NSInteger j = 0; j < n; j++) {
        double jf = n > 1 ? (double)j / (double)(n - 1) : 0;
        double v = snap[j].doubleValue;
        peak = MAX(peak, v * (1.0 - 0.35 * jf));
        double wgt = 1.0 - 0.6 * jf;
        energy += v * wgt;
        weight += wgt;
    }
    energy = weight > 0 ? energy / weight : 0;
    energy = RHClamp(0.78 * peak + 0.55 * energy, 0.0, 1.0);
    // Mirrored local bin, compressed toward the mids so edge columns
    // are not mapped onto silent extreme-treble bins.
    NSInteger idx = (NSInteger)llround(dist * 0.65 * (double)(n - 1));
    idx = MIN(MAX(idx, 0), n - 1);
    double local = snap[idx].doubleValue;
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
    idx = MIN(MAX(idx, 0), (NSInteger)self.levels.count - 1);
    return self.levels.count ? self.levels[idx].doubleValue : 0;
}
- (void)ensurePalette {
    NSInteger stamp = (self.rainbow ? 1 : 0) | (self.gradient ? 2 : 0) |
        (self.adaptiveColor ? 4 : 0) |
        ((NSInteger)llround(RHClamp(self.bgLuminance, -1, 1) * 50) << 3) |
        ((NSInteger)llround(self.huePhase * 90) << 10) |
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
    _paletteVersion++;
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
- (UIColor *)cachedGlassColor:(UIColor *)color {
    [self ensurePalette];
    NSUInteger idx = [_palette indexOfObjectIdenticalTo:color];
    return idx == NSNotFound ? [self glassFillColor:color] : _glassPalette[idx];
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
- (void)drawGlassPath:(UIBezierPath *)path rect:(CGRect)rect
                color:(UIColor *)color simple:(BOOL)simple {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    double k = [self glassK];
    if (!simple && k > 0.03) {
        // Chromatic dispersion: red/cyan edge ghosts offset sideways.
        CGFloat off = MAX(0.6, MIN(2.0, rect.size.width * 0.06)) * k;
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, -off, 0);
        [[UIColor colorWithRed:1 green:0.25 blue:0.35 alpha:0.38 * k] setStroke];
        path.lineWidth = 1.0;
        [path stroke];
        CGContextRestoreGState(ctx);
        CGContextSaveGState(ctx);
        CGContextTranslateCTM(ctx, off, 0);
        [[UIColor colorWithRed:0.2 green:0.9 blue:1 alpha:0.38 * k] setStroke];
        path.lineWidth = 1.0;
        [path stroke];
        CGContextRestoreGState(ctx);
    }
    // Translucent tinted fill (hue preserved, palette-cached).
    [[self cachedGlassColor:color] setFill];
    [path fill];
    CGContextSaveGState(ctx);
    [path addClip];
    if (!simple) {
        // Top specular highlight fading down the upper half.
        CGContextSetAlpha(ctx, 0.55 * k);
        CGContextDrawLinearGradient(ctx, [self glassHighlightGradient],
            CGPointMake(rect.origin.x, rect.origin.y),
            CGPointMake(rect.origin.x, rect.origin.y + rect.size.height * 0.55), 0);
        CGContextSetAlpha(ctx, 1);
        // Bottom refraction bright edge.
        CGFloat bh = MAX(2.0, rect.size.height * 0.16);
        [[UIColor colorWithWhite:1 alpha:0.30 * k] setFill];
        CGContextFillRect(ctx, CGRectMake(rect.origin.x,
                                          CGRectGetMaxY(rect) - bh,
                                          rect.size.width, bh));
        // Inner glow: thick soft stroke clipped to the inside.
        [[UIColor colorWithWhite:1 alpha:0.28 * k] setStroke];
        path.lineWidth = MAX(2.0, MIN(5.0, rect.size.width * 0.35));
        [path stroke];
    } else {
        // Tiny shapes: a bright top sliver is enough.
        CGFloat th = MAX(1.0, rect.size.height * 0.32);
        [[UIColor colorWithWhite:1 alpha:0.45 * k] setFill];
        CGContextFillRect(ctx, CGRectMake(rect.origin.x, rect.origin.y,
                                          rect.size.width, th));
    }
    CGContextRestoreGState(ctx);
    // Crisp glass edge.
    [[UIColor colorWithWhite:1 alpha:0.25 + 0.60 * k] setStroke];
    path.lineWidth = 1.0;
    [path stroke];
}
// Stroke one segment as a glass tube (line/ring styles).
- (void)strokeGlassSegmentFrom:(CGPoint)p0 to:(CGPoint)p1
                         width:(CGFloat)width color:(UIColor *)color {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    double k = [self glassK];
    CGContextSetLineCap(ctx, kCGLineCapRound);
    // v1.4.7 perf: dispersion ghosts only when segments are few.
    if (k > 0.03 && self.levels.count <= 20) {
        CGFloat off = MAX(0.6, width * 0.18) * k;
        [[UIColor colorWithRed:1 green:0.25 blue:0.35 alpha:0.35 * k] setStroke];
        CGContextSetLineWidth(ctx, width);
        CGContextBeginPath(ctx);
        CGContextMoveToPoint(ctx, p0.x - off, p0.y);
        CGContextAddLineToPoint(ctx, p1.x - off, p1.y);
        CGContextStrokePath(ctx);
        [[UIColor colorWithRed:0.2 green:0.9 blue:1 alpha:0.35 * k] setStroke];
        CGContextBeginPath(ctx);
        CGContextMoveToPoint(ctx, p0.x + off, p0.y);
        CGContextAddLineToPoint(ctx, p1.x + off, p1.y);
        CGContextStrokePath(ctx);
    }
    [[self cachedGlassColor:color] setStroke];
    CGContextSetLineWidth(ctx, width);
    CGContextBeginPath(ctx);
    CGContextMoveToPoint(ctx, p0.x, p0.y);
    CGContextAddLineToPoint(ctx, p1.x, p1.y);
    CGContextStrokePath(ctx);
    // White specular core, offset toward the light (up-left).
    [[UIColor colorWithWhite:1 alpha:0.65 * k] setStroke];
    CGContextSetLineWidth(ctx, MAX(1.0, width * 0.34));
    CGContextBeginPath(ctx);
    CGContextMoveToPoint(ctx, p0.x - width * 0.14, p0.y - width * 0.14);
    CGContextAddLineToPoint(ctx, p1.x - width * 0.14, p1.y - width * 0.14);
    CGContextStrokePath(ctx);
}

- (void)drawRect:(CGRect)rect {
    NSInteger count = (NSInteger)self.levels.count;
    if (count == 0) return;
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    // v1.2.8: simulation always draws fully opaque. The only alpha
    // in the whole overlay is the container view's, driven by the
    // user's opacity setting (100% = completely opaque). Dimming
    // the simulation under the real view (v1.2.6/1.2.7) made every
    // style look washed out even at 100% opacity.
    CGFloat w = rect.size.width, h = rect.size.height;
    // v1.4.7 perf: no CGContext shadow here. A context shadow is
    // re-rendered for every fill/stroke (dozens per frame) and was
    // the single biggest draw cost; glass edge/highlight and the
    // adaptive color contrast carry the separation instead.

    if (self.style == 1) { // wave (filled)
        UIBezierPath *path = [UIBezierPath bezierPath];
        [path moveToPoint:CGPointMake(0, h)];
        for (NSInteger i = 0; i < count; i++) {
            CGFloat x = count > 1 ? w * i / (count - 1) : w / 2;
            CGFloat y = h - (CGFloat)[self levelAt:i count:count] * h;
            if (i == 0) [path addLineToPoint:CGPointMake(x, y)];
            else {
                CGFloat px = w * (i - 1) / (count - 1);
                CGFloat py = h - (CGFloat)[self levelAt:i - 1 count:count] * h;
                [path addQuadCurveToPoint:CGPointMake(x, y)
                             controlPoint:CGPointMake((px + x) / 2, py)];
            }
        }
        [path addLineToPoint:CGPointMake(w, h)];
        [path closePath];
        if (self.glass) {
            // Glass wave: translucent gradient body + specular top edge.
            CGContextSaveGState(ctx);
            CGContextSetAlpha(ctx, 1.0 - 0.42 * [self glassK]);
            [self fillGradientInPath:path rect:rect];
            CGContextRestoreGState(ctx);
            [path addClip];
            CGContextSetAlpha(ctx, 0.40 * [self glassK]);
            CGContextDrawLinearGradient(ctx, [self glassHighlightGradient],
                CGPointMake(0, 0), CGPointMake(0, h * 0.6), 0);
            CGContextSetAlpha(ctx, 1);
            [[UIColor colorWithWhite:1 alpha:0.25 + 0.60 * [self glassK]] setStroke];
            path.lineWidth = 1.0;
            [path stroke];
        } else {
            [self fillGradientInPath:path rect:rect];
        }
        return;
    }

    if (self.style == 4) { // line (stroked polyline, gradient per segment)
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextSetLineJoin(ctx, kCGLineJoinRound);
        CGContextSetLineWidth(ctx, MAX(2.0, h * 0.045));
        for (NSInteger i = 1; i < count; i++) {
            CGFloat x0 = w * (i - 1) / (count - 1);
            CGFloat y0 = h - (CGFloat)[self levelAt:i - 1 count:count] * (h - 4) - 2;
            CGFloat x1 = w * i / (count - 1);
            CGFloat y1 = h - (CGFloat)[self levelAt:i count:count] * (h - 4) - 2;
            UIColor *segCol = [self colorAtFrac:(double)i / (count - 1)];
            if (self.glass) {
                [self strokeGlassSegmentFrom:CGPointMake(x0, y0)
                                          to:CGPointMake(x1, y1)
                                       width:MAX(2.0, h * 0.045) color:segCol];
            } else {
                [segCol setStroke];
                CGContextBeginPath(ctx);
                CGContextMoveToPoint(ctx, x0, y0);
                CGContextAddLineToPoint(ctx, x1, y1);
                CGContextStrokePath(ctx);
            }
        }
        return;
    }

    if (self.style == 3) { // ring (radial bars around a circle)
        CGPoint center = CGPointMake(w / 2, h / 2);
        CGFloat maxR = MIN(w, h) / 2;
        CGFloat baseR = maxR * 0.45;
        CGFloat amp = maxR * 0.52;
        CGContextSetLineCap(ctx, kCGLineCapRound);
        for (NSInteger i = 0; i < count; i++) {
            double level = [self levelAt:i count:count];
            CGFloat angle = (CGFloat)(i / (double)count * 2 * M_PI - M_PI_2);
            CGFloat r1 = baseR;
            CGFloat r2 = baseR + MAX(2.0, (CGFloat)level * amp);
            UIColor *ringCol = [self colorAtFrac:(double)i / count];
            CGFloat ringW = MAX(2.0, (2 * M_PI * baseR / count) * 0.55);
            CGPoint rp0 = CGPointMake(center.x + cos(angle) * r1, center.y + sin(angle) * r1);
            CGPoint rp1 = CGPointMake(center.x + cos(angle) * r2, center.y + sin(angle) * r2);
            if (self.glass) {
                [self strokeGlassSegmentFrom:rp0 to:rp1 width:ringW color:ringCol];
            } else {
                [ringCol setStroke];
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
    for (NSInteger i = 0; i < count; i++) {
        BOOL diffusion = (self.style == 7);
        double level = diffusion ? [self diffusionLevelAt:i count:count]
                                 : [self levelAt:i count:count];
        CGFloat cx = slot * i + slot / 2;
        // Diffusion colors radiate by distance from the center too
        // (rainbow/gradient spread outward with the ripple).
        double colorFrac = diffusion
            ? fabs((count > 1 ? (double)i / (double)(count - 1) : 0.5) - 0.5) * 2.0
            : (count > 1 ? (double)i / (double)(count - 1) : 0);
        UIColor *col = [self colorAtFrac:colorFrac];
        [col setFill];
        if (diffusion) { // center diffusion: centered capsules, no background track (v1.2.8)
            CGFloat bw = MAX(3.0, slot * 0.58);
            CGFloat fh = MAX(bw, (CGFloat)level * (h - 2));
            CGRect fill = CGRectMake(cx - bw / 2, (h - fh) / 2, bw, fh);
            UIBezierPath *shape = [UIBezierPath bezierPathWithRoundedRect:fill cornerRadius:bw / 2];
            if (self.glass) [self drawGlassPath:shape rect:fill color:col simple:count > 16];
            else { [col setFill]; [shape fill]; }
        } else if (self.style == 6) { // capsule: centered capsule fill, no background track (v1.3.3)
            CGFloat bw = MAX(3.0, slot * 0.58);
            CGFloat fh = MAX(bw, (CGFloat)level * (h - 2));
            CGRect fill = CGRectMake(cx - bw / 2, (h - fh) / 2, bw, fh);
            UIBezierPath *shape = [UIBezierPath bezierPathWithRoundedRect:fill cornerRadius:bw / 2];
            if (self.glass) [self drawGlassPath:shape rect:fill color:col simple:count > 16];
            else { [col setFill]; [shape fill]; }
        } else if (self.style == 2) { // dots
            CGFloat r = MAX(1.5, slot * 0.32 * (0.35 + 0.65 * level));
            CGFloat cy = h - (CGFloat)level * (h - r * 2) - r;
            CGRect dot = CGRectMake(cx - r, cy - r, r * 2, r * 2);
            UIBezierPath *shape = [UIBezierPath bezierPathWithOvalInRect:dot];
            if (self.glass) [self drawGlassPath:shape rect:dot color:col simple:count > 16];
            else { [col setFill]; [shape fill]; }
        } else if (self.style == 5) { // blocks (LED-style pixel segments)
            NSInteger rows = 10;
            CGFloat bw = MAX(2.0, slot * 0.72);
            CGFloat rowH = h / rows;
            CGFloat bh = MAX(2.0, rowH * 0.68);
            NSInteger lit = MAX(1, (NSInteger)llround(level * rows));
            // v1.4.7 perf: one batched path per column (fill +
            // highlight + edge once) instead of per-block passes.
            UIBezierPath *shape = [UIBezierPath bezierPath];
            UIBezierPath *tops = self.glass ? [UIBezierPath bezierPath] : nil;
            for (NSInteger row = 0; row < lit; row++) {
                CGFloat y = h - (row + 1) * rowH + (rowH - bh) / 2;
                CGRect blk = CGRectMake(cx - bw / 2, y, bw, bh);
                [shape appendPath:[UIBezierPath bezierPathWithRoundedRect:blk
                                                              cornerRadius:MIN(3.0, bh / 2)]];
                if (tops) {
                    CGFloat th = MAX(1.0, bh * 0.32);
                    [tops appendPath:[UIBezierPath bezierPathWithRect:
                        CGRectMake(blk.origin.x, blk.origin.y, bw, th)]];
                }
            }
            if (self.glass) {
                [[self cachedGlassColor:col] setFill];
                [shape fill];
                CGContextSaveGState(ctx);
                [shape addClip];
                [[UIColor colorWithWhite:1 alpha:0.45 * [self glassK]] setFill];
                [tops fill];
                CGContextRestoreGState(ctx);
                [[UIColor colorWithWhite:1 alpha:0.25 + 0.60 * [self glassK]] setStroke];
                shape.lineWidth = 1.0;
                [shape stroke];
            } else {
                [col setFill];
                [shape fill];
            }
        } else { // bars
            CGFloat bw = MAX(2.0, slot * 0.62);
            CGFloat bh = MAX(2.0, (CGFloat)level * h);
            CGRect bar = CGRectMake(cx - bw / 2, h - bh, bw, bh);
            UIBezierPath *shape = [UIBezierPath bezierPathWithRoundedRect:bar cornerRadius:bw / 2];
            if (self.glass) [self drawGlassPath:shape rect:bar color:col simple:count > 16];
            else { [col setFill]; [shape fill]; }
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
@property (nonatomic, strong) NSArray<NSNumber *> *levels;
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
}
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        _primaryColor = UIColor.whiteColor;
        _secondaryColor = UIColor.systemPinkColor;
        _levels = @[];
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
- (BOOL)hasParticles { return _poolCount > 0; }
- (double)levelAt:(NSInteger)i count:(NSInteger)count {
    NSInteger idx = i;
    if (self.mirror && count > 1) {
        NSInteger half = (count + 1) / 2;
        idx = i < half ? i : (count - 1 - i);
        idx = (NSInteger)llround((double)idx / MAX(1, half - 1) * (count - 1));
    }
    idx = MIN(MAX(idx, 0), (NSInteger)self.levels.count - 1);
    return self.levels.count ? self.levels[idx].doubleValue : 0;
}
- (UIColor *)colorAtFrac:(double)frac {
    NSInteger stamp = (self.rainbow ? 1 : 0) | (self.gradient ? 2 : 0) |
        (self.adaptiveColor ? 4 : 0) |
        ((NSInteger)llround(RHClamp(self.bgLuminance, -1, 1) * 50) << 3) |
        ((NSInteger)llround(self.huePhase * 90) << 10);
    if (!_palette || stamp != _palStamp ||
        _palPrimary != self.primaryColor || _palSecondary != self.secondaryColor) {
        _palStamp = stamp;
        _palPrimary = self.primaryColor;
        _palSecondary = self.secondaryColor;
        NSMutableArray<UIColor *> *pal = [NSMutableArray arrayWithCapacity:17];
        for (int i = 0; i <= 16; i++) [pal addObject:[self computeColorAtFrac:i / 16.0]];
        _palette = pal;
    }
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
    NSInteger count = (NSInteger)self.levels.count;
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
    if (self.playing && self.levels.count) {
        double peak = 0, sum = 0;
        for (NSNumber *n in self.levels) { peak = MAX(peak, n.doubleValue); sum += n.doubleValue; }
        double energy = RHClamp(0.6 * peak + 0.4 * sum / self.levels.count, 0, 1);
        double rate = self.constantRate
            ? (self.particlesDensity / 100.0) * 26
            : (self.particlesDensity / 100.0) * (12 + energy * 58);
        if (self.particlesStyle == 4) rate *= 0.45; // meteors stay sparse
        if (self.particlesStyle == 5 || self.particlesStyle == 6) rate *= 0.6;
        _spawnAcc += dt * rate;
        while (_spawnAcc >= 1.0) {
            _spawnAcc -= 1.0;
            if (_poolCount < RH_MAX_PARTICLES) [self spawnOneWidth:w height:h energy:energy];
        }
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
        UIColor *col = [self colorAtFrac:pt->frac];
        if (self.particlesStyle == 1) // snow: white with a hint of rhythm color
            col = [UIColor colorWithWhite:1 alpha:1];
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
            [[col colorWithAlphaComponent:alpha * 0.55] setStroke];
            CGContextSetLineWidth(ctx, MAX(1.0, size * 0.8));
            CGContextBeginPath(ctx);
            CGContextMoveToPoint(ctx, x - vx * trail, y - vy * trail);
            CGContextAddLineToPoint(ctx, x, y);
            CGContextStrokePath(ctx);
            [[col colorWithAlphaComponent:alpha] setFill];
            CGContextFillEllipseInRect(ctx, CGRectMake(x - size / 2, y - size / 2, size, size));
        } else if (self.particlesStyle == 3) {
            // Bubble: grows while rising, glassy ring + highlight, pops at end.
            double grow = 0.7 + 0.6 * (age / life);
            double r = size * grow;
            [[col colorWithAlphaComponent:alpha * 0.16] setFill];
            CGContextFillEllipseInRect(ctx, CGRectMake(x - r, y - r, r * 2, r * 2));
            [[col colorWithAlphaComponent:alpha * 0.85] setStroke];
            CGContextSetLineWidth(ctx, 1.2);
            CGContextStrokeEllipseInRect(ctx, CGRectMake(x - r, y - r, r * 2, r * 2));
            [[UIColor colorWithWhite:1 alpha:alpha * 0.9] setFill];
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
            [[col colorWithAlphaComponent:alpha] setFill];
            [heartUnit fill];
            if (self.glass) {
                [[UIColor colorWithWhite:1 alpha:alpha * 0.55] setFill];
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
            [[col colorWithAlphaComponent:alpha] setFill];
            [noteUnit fill];
        } else {
            // Stardust / snow: glow halo + core (+ glass highlight).
            double r = size / 2;
            [[col colorWithAlphaComponent:alpha * 0.18] setFill];
            CGContextFillEllipseInRect(ctx, CGRectMake(x - r * 2.6, y - r * 2.6,
                                                       r * 5.2, r * 5.2));
            [[col colorWithAlphaComponent:alpha] setFill];
            CGContextFillEllipseInRect(ctx, CGRectMake(x - r, y - r, r * 2, r * 2));
            if (self.glass || self.particlesStyle == 1) {
                [[UIColor colorWithWhite:1 alpha:alpha * 0.85] setFill];
                CGContextFillEllipseInRect(ctx, CGRectMake(x - r * 0.45, y - r * 0.55,
                                                           r * 0.7, r * 0.7));
            }
        }
        CGContextRestoreGState(ctx);
    }
}
@end

// ---------------------------------------------------------------------------
// Overlay window with touch passthrough: only touches that land on the
// rhythm view itself are captured (for direct dragging on the home
// screen); everything else returns nil from hitTest so icons, paging
// swipes etc. reach SpringBoard underneath. (v1.0.4: previously the
// full-screen window swallowed every touch while dragging was enabled,
// leaving the home screen unusable.)
// ---------------------------------------------------------------------------

@interface RHWindow : UIWindow
@property (nonatomic, weak) UIView *rhythmView;
@property (nonatomic) BOOL dragEnabled;
@end

@implementation RHWindow
// v1.4.8: the window itself is now only as large as the rhythm
// (+14pt grab margin) and the particle layer lives in its own
// interaction-disabled window, so touches outside the rhythm never
// reach this window at all. hitTest/pointInside stay as a second
// line of defence: claim only the rhythm, pass everything else.
- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    if (!self.dragEnabled || self.hidden || !self.rhythmView ||
        self.rhythmView.hidden || self.rhythmView.alpha < 0.01) {
        return NO;
    }
    // v1.4.9: only a narrow central drag handle claims touches.
    // Taps and swipes anywhere else on the rhythm body pass
    // straight through to the icons/buttons behind it; dragging
    // is long-press-then-move on the handle (see setupWindow).
    CGFloat handleW = MIN(CGRectGetWidth(self.bounds), 72.0);
    CGRect handle = CGRectMake((CGRectGetWidth(self.bounds) - handleW) / 2,
                               0, handleW, CGRectGetHeight(self.bounds));
    return CGRectContainsPoint(handle, point);
}
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (![self pointInside:point withEvent:event]) return nil;
    return self.rhythmView;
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

@interface RHController : NSObject <UIGestureRecognizerDelegate>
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
    RHWindow *_window;
    UIWindow *_particleWindow; // v1.4.8: interaction-disabled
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
    BOOL _dragging;
    BOOL _dragArmed; // long press recognised; pan may move the rhythm
    CFTimeInterval _lastIslandCheck;
    CGRect _cachedIslandRect;
    CFTimeInterval _cachedIslandTime;
    CGSize _lastScreenSize;
    UIColor *_cachedPrimary, *_cachedSecondary; // v1.4.7 perf
    NSString *_cachedColorName;
    double _cachedRGB[6];
    UIColor *_cachedArtwork;
    // Second module (v1.5.0): own windows/views/avoidance/drag.
    RHWindow *_window2;
    UIWindow *_particleWindow2;
    RHView *_view2;
    RHParticleView *_particleView2;
    RHLevelProvider *_provider2;
    CGRect _baseFrame2;
    CGFloat _islandOffsetX2, _islandTargetX2;
    BOOL _islandAvoiding2;
    NSInteger _islandSide2;
    BOOL _dragging2, _dragArmed2;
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
    _springBoardActive = YES;
    _lockStateToken = -1;
    notify_register_check("com.apple.springboard.lockstate", &_lockStateToken);
    [[RHPrefs shared] reload];
    [self setupMediaRemote];
    [self setupWindow];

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
    _link.preferredFramesPerSecond = 60;
    [_link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];

    _pollTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self
                                                selector:@selector(pollNowPlaying)
                                                userInfo:nil repeats:YES];
    // Always-on re-evaluation so a missed hook event can never leave
    // the overlay stuck shown/hidden (the display link pauses while
    // hidden, so it cannot serve as the only check).
    _visibilityTimer = [NSTimer scheduledTimerWithTimeInterval:0.5 target:self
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
    if (now - _lastFrontPoll > 0.4) {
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

- (void)visibilityTimerFired:(NSTimer *)timer {
    [self updateVisibility];
    [self updateIslandAvoidanceAnimated:YES];
    // Background may change (wallpaper/app) while visible; the
    // sampler itself is throttled/cached.
    if (!_window.hidden && RHPrefs.shared.adaptiveColor) {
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
    if (!gMRGetInfo) return;
    __weak typeof(self) weakSelf = self;
    gMRGetInfo(dispatch_get_main_queue(), ^(CFDictionaryRef infoRef) {
        typeof(self) self = weakSelf;
        if (!self) return;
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

- (void)setupWindow {
    CGRect screen = UIScreen.mainScreen.bounds;
    UIWindowScene *scene = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if ([s isKindOfClass:[UIWindowScene class]]) { scene = (UIWindowScene *)s; break; }
    }
    // v1.4.8 touch passthrough: particles get their own window with
    // interaction fully disabled, so the large particle area can
    // never swallow home-screen/App touches. The rhythm window is
    // shrunk to the rhythm frame + 14pt grab margin (set in
    // setRhythmScreenFrame:), so buttons behind/around it stay
    // tappable; only the rhythm itself claims touches for dragging.
    _particleWindow = scene ? [[UIWindow alloc] initWithWindowScene:scene]
                            : [[UIWindow alloc] initWithFrame:screen];
    _particleWindow.frame = screen;
    _particleWindow.windowLevel = UIWindowLevelStatusBar + 8999;
    _particleWindow.backgroundColor = UIColor.clearColor;
    _particleWindow.userInteractionEnabled = NO;
    UIViewController *pvc = [UIViewController new];
    pvc.view.backgroundColor = UIColor.clearColor;
    pvc.view.userInteractionEnabled = NO;
    _particleWindow.rootViewController = pvc;
    _particleView = [[RHParticleView alloc] initWithFrame:CGRectZero];
    _particleView.userInteractionEnabled = NO; // touches pass through
    [pvc.view addSubview:_particleView];

    _window = scene ? [[RHWindow alloc] initWithWindowScene:scene]
                    : [[RHWindow alloc] initWithFrame:CGRectZero];
    _window.frame = CGRectZero;
    _window.windowLevel = UIWindowLevelStatusBar + 9000;
    _window.backgroundColor = UIColor.clearColor;
    _window.userInteractionEnabled = YES;
    _window.dragEnabled = YES;
    UIViewController *vc = [UIViewController new];
    vc.view.backgroundColor = UIColor.clearColor;
    vc.view.userInteractionEnabled = NO; // only _view claims touches
    _window.rootViewController = vc;
    _view = [[RHView alloc] initWithFrame:CGRectZero];
    _view.userInteractionEnabled = YES;
    [vc.view addSubview:_view];
    _window.rhythmView = _view;

    // v1.4.9: drag = long-press (0.22s) then move, on the central
    // handle only. A plain tap or swipe never moves the rhythm
    // and, outside the handle, never even reaches this window.
    UILongPressGestureRecognizer *press =
        [[UILongPressGestureRecognizer alloc] initWithTarget:self
                                                      action:@selector(handleLongPress:)];
    press.minimumPressDuration = 0.22;
    press.allowableMovement = 14;
    press.delegate = self;
    [_view addGestureRecognizer:press];
    UIPanGestureRecognizer *pan =
        [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    pan.delegate = self;
    [_view addGestureRecognizer:pan];

    // Second module windows (v1.5.0), same touch rules.
    _particleWindow2 = scene ? [[UIWindow alloc] initWithWindowScene:scene]
                             : [[UIWindow alloc] initWithFrame:screen];
    _particleWindow2.frame = screen;
    _particleWindow2.windowLevel = UIWindowLevelStatusBar + 8998;
    _particleWindow2.backgroundColor = UIColor.clearColor;
    _particleWindow2.userInteractionEnabled = NO;
    UIViewController *pvc2 = [UIViewController new];
    pvc2.view.backgroundColor = UIColor.clearColor;
    pvc2.view.userInteractionEnabled = NO;
    _particleWindow2.rootViewController = pvc2;
    _particleView2 = [[RHParticleView alloc] initWithFrame:CGRectZero];
    _particleView2.userInteractionEnabled = NO;
    [pvc2.view addSubview:_particleView2];

    _window2 = scene ? [[RHWindow alloc] initWithWindowScene:scene]
                     : [[RHWindow alloc] initWithFrame:CGRectZero];
    _window2.frame = CGRectZero;
    _window2.windowLevel = UIWindowLevelStatusBar + 8999;
    _window2.backgroundColor = UIColor.clearColor;
    _window2.userInteractionEnabled = YES;
    _window2.dragEnabled = NO;
    UIViewController *vc2 = [UIViewController new];
    vc2.view.backgroundColor = UIColor.clearColor;
    vc2.view.userInteractionEnabled = NO;
    _window2.rootViewController = vc2;
    _view2 = [[RHView alloc] initWithFrame:CGRectZero];
    _view2.userInteractionEnabled = YES;
    [vc2.view addSubview:_view2];
    _window2.rhythmView = _view2;
    UILongPressGestureRecognizer *press2 =
        [[UILongPressGestureRecognizer alloc] initWithTarget:self
                                                      action:@selector(handleLongPress:)];
    press2.minimumPressDuration = 0.22;
    press2.allowableMovement = 14;
    press2.delegate = self;
    [_view2 addGestureRecognizer:press2];
    UIPanGestureRecognizer *pan2 =
        [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    pan2.delegate = self;
    [_view2 addGestureRecognizer:pan2];

    _particleWindow.hidden = NO;
    _window.hidden = NO;
    _particleWindow2.hidden = YES;
    _window2.hidden = YES;
}
// Rhythm frame in screen coordinates (window frame minus margin).
- (CGRect)rhythmScreenFrame {
    return CGRectInset(_window.frame, 8, 8);
}
- (void)setRhythmScreenFrame:(CGRect)frame {
    _window.frame = CGRectInset(frame, -8, -8);
    _view.frame = CGRectMake(8, 8, frame.size.width, frame.size.height);
    [self syncParticleFrame];
}
- (CGRect)rhythmScreenFrame2 {
    return CGRectInset(_window2.frame, 8, 8);
}
- (void)setRhythmScreenFrame2:(CGRect)frame {
    _window2.frame = CGRectInset(frame, -8, -8);
    _view2.frame = CGRectMake(8, 8, frame.size.width, frame.size.height);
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
    NSUInteger h = NSStringFromCGRect(p.frame).hash;
    h = h * 31 + NSStringFromCGRect(p.bounds).hash;
    h = h * 31 + (NSUInteger)(p.opacity * 1000);
    if ([p isKindOfClass:[CAShapeLayer class]]) {
        CGPathRef path = ((CAShapeLayer *)p).path;
        if (path) h = h * 31 + NSStringFromCGRect(CGPathGetBoundingBox(path)).hash;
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
    [self pushRealColor]; // keep color fresh (artwork/settings change)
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
    BOOL want = [self realAudioActive] && !_window.hidden && _provider.playing;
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
        state == (RHDisplayState)_bgSampleState && now - _bgSampleTime < 8.0) {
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
            _window.traitCollection.userInterfaceStyle;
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
        // v1.3.5: no layer shadow on the real view — a black/white
        // halo around its wide bars read as grey columns.
        CALayer *layer = _mshfView.layer;
        layer.shadowOpacity = 0;
        layer.shadowRadius = 0;
        layer.masksToBounds = NO;
    }
    [_view setNeedsDisplay];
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
// temporary only — saved posX/posY never change, and dragging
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
    if (_cachedIslandTime > 0 && now - _cachedIslandTime < 0.15)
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
    // v1.5.0: never fight the user's drag. Previously tick kept
    // re-running avoidance while dragging, resetting avoiding and
    // animating the window back to the baseline mid-drag, so after
    // avoidance had engaged, dragging on the home screen failed.
    if (_dragging) return;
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
    if (animated && !_window.hidden) {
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
    if (!_view2 || CGRectIsEmpty(_baseFrame2) || _dragging2) return;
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
    if (animated && !_window2.hidden) {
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
// v1.5.1 alignment fix: the window is CLIPPED to the screen and
// rhythmTop/rhythmLeft are derived from the clipped origin.
// Before, a rhythm near the top (e.g. in the status bar) gave
// the window a negative origin; the system clamped the window
// back on-screen but rhythmTop stayed at the full upward
// extension, so every particle spawned that far BELOW the
// rhythm — a whole block of effects under it, over the buttons.
- (void)syncParticleWindow:(UIWindow *)win
                      view:(RHParticleView *)pv
                    rhythm:(CGRect)r {
    if (!win || !pv) return;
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
    win.frame = CGRectMake(x0, y0, x1 - x0, y1 - y0);
    pv.frame = win.bounds;
    pv.rhythmTop = r.origin.y - y0;
    pv.rhythmLeft = r.origin.x - x0;
    pv.rhythmWidth = r.size.width;
    pv.rhythmHeight = r.size.height;
    // Decorative only: never claim a touch, in any mode.
    win.userInteractionEnabled = NO;
    win.rootViewController.view.userInteractionEnabled = NO;
    pv.userInteractionEnabled = NO;
}
- (void)syncParticleFrame {
    if (!_particleView || !_view || !_particleWindow) return;
    [self syncParticleWindow:_particleWindow
                        view:_particleView
                      rhythm:[self rhythmScreenFrame]];
}
- (void)syncParticleFrame2 {
    if (!_particleView2 || !_view2 || !_particleWindow2) return;
    [self syncParticleWindow:_particleWindow2
                        view:_particleView2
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
    if (!_dragging) { _islandAvoiding = NO; _islandSide = 0; }
    _cachedIslandTime = 0; // settings/drag end: re-detect the island now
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
        if (!_dragging2) { _islandAvoiding2 = NO; _islandSide2 = 0; }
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
        _window2.userInteractionEnabled = YES;
        _window2.rootViewController.view.userInteractionEnabled = NO;
        _particleWindow2.userInteractionEnabled = NO;
        _particleView2.userInteractionEnabled = NO;
        _view2.userInteractionEnabled = YES;
        _window2.dragEnabled = p.enabled && p.module2Enabled;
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
    // Always directly draggable on the home screen (no settings toggle
    // needed); RHWindow hitTest passes all other touches through.
    _window.userInteractionEnabled = YES;
    _window.rootViewController.view.userInteractionEnabled = NO;
    _particleWindow.userInteractionEnabled = NO;
    _particleView.userInteractionEnabled = NO;
    _view.userInteractionEnabled = YES;
    _window.dragEnabled = p.enabled;
    [self applyAdaptiveAppearance];
    [self updateVisibility];
    [self updateRealAudioPlayback];
    [self updateIslandAvoidanceAnimated:YES];
    [self updateIslandAvoidance2Animated:YES];
}

- (void)updateVisibility {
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
    // v1.4.8: resident-effects-only hides the rhythm window
    // entirely, so every touch passes through.
    _window.hidden = !rhythmShow;
    _window.dragEnabled = rhythmShow;
    _particleWindow.hidden = !particleShow;
    BOOL rhythm2Show = rhythmShow && p.module2Enabled;
    BOOL particle2Show = p.enabled && p.module2Enabled && p.m2Particles &&
                         inScope && (_provider.playing || p.showWhenPaused ||
                                     p.particlesAlways);
    _view2.hidden = !rhythm2Show;
    _particleView2.hidden = !particle2Show;
    _window2.hidden = !rhythm2Show;
    _window2.dragEnabled = rhythm2Show;
    _particleWindow2.hidden = !particle2Show;
    _link.paused = !(rhythmShow || particleShow || rhythm2Show || particle2Show);
    // v1.4.7 perf: 60 fps only while music plays; resident/paused
    // ambient animation runs at 30 fps (half the draw cost).
    NSInteger fps = _provider.playing ? 60 : 30;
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
    // v1.4.7 perf: frame rate follows playback (60 playing,
    // 30 resident/paused); hidden state pauses the link entirely
    // in updateVisibility.
    NSInteger fps = _provider.playing ? 60 : 30;
    if (link.preferredFramesPerSecond != fps)
        link.preferredFramesPerSecond = fps;
    // Simulation keeps animating underneath the real-audio view, so
    // a blank real view can never freeze the overlay.
    _view.levels = [_provider levelsForCount:p.bars time:link.timestamp
                                 sensitivity:p.sensitivity];
    if (!_provider.playing && (p.showWhenPaused || p.particlesAlways)) {
        // Reuse the provider's array shape: overwrite in place.
        NSMutableArray *wave = [NSMutableArray arrayWithCapacity:p.bars];
        for (NSInteger i = 0; i < p.bars; i++) {
            double v = 0.10 + 0.06 * sin(link.timestamp * 2.0 + i * 0.55);
            [wave addObject:@(v)];
        }
        _view.levels = wave;
    }
    _view.huePhase = fmod(link.timestamp * 0.05, 1.0);
    // Colors cached: rebuilt only when the color setting or the
    // artwork color actually changes (stable pointers also keep
    // the views' palette caches valid).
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
    _particleView.levels = _view.levels;
    _particleView.huePhase = _view.huePhase;
    _particleView.playing = _provider.playing || p.particlesAlways;
    _particleView.constantRate = !_provider.playing && p.particlesAlways;
    // Only redraw the particle layer when it can show something.
    if (!_particleView.hidden &&
        (_particleView.playing || [_particleView hasParticles]))
        [_particleView setNeedsDisplay];
    // Second module (v1.5.0): own level provider so bar counts
    // and smoothing stay independent.
    if (p.module2Enabled && (!_view2.hidden || !_particleView2.hidden)) {
        _provider2.playing = _provider.playing;
        _view2.levels = [_provider2 levelsForCount:p.m2Bars time:link.timestamp
                                       sensitivity:p.sensitivity];
        if (!_provider.playing && (p.showWhenPaused || p.particlesAlways)) {
            NSMutableArray *wave2 = [NSMutableArray arrayWithCapacity:p.m2Bars];
            for (NSInteger i = 0; i < p.m2Bars; i++) {
                double v = 0.10 + 0.06 * sin(link.timestamp * 2.0 + i * 0.55 + 1.3);
                [wave2 addObject:@(v)];
            }
            _view2.levels = wave2;
        }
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
        _particleView2.levels = _view2.levels;
        _particleView2.huePhase = _view.huePhase;
        _particleView2.playing = _provider.playing || p.particlesAlways;
        _particleView2.constantRate = !_provider.playing && p.particlesAlways;
        if (!_particleView2.hidden &&
            (_particleView2.playing || [_particleView2 hasParticles]))
            [_particleView2 setNeedsDisplay];
    }
    if (link.timestamp - _lastIslandCheck > 0.06) {
        _lastIslandCheck = link.timestamp;
        [self updateIslandAvoidanceAnimated:YES];
        [self updateIslandAvoidance2Animated:YES];
    }
    static CFTimeInterval lastCheck;
    if (link.timestamp - lastCheck > 0.5) {
        lastCheck = link.timestamp;
        [self updateVisibility];
        [self updateRealAudioPlayback];
        [self checkRealAudioMotion];
    }
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer
    shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return YES; // long press + pan together make one drag
}

- (void)finishDragForModule2:(BOOL)m2 {
    CGRect screen = UIScreen.mainScreen.bounds;
    // v1.5.0: the dropped VISIBLE position becomes the new
    // baseline. Subtracting the avoidance offset here (old code)
    // shifted the baseline back toward the island, so avoidance
    // then judged the wrong frame and appeared to stop working
    // after a drag. Reset avoidance state and re-evaluate from
    // the dropped frame: overlapping the island slides away,
    // clear of it stays put, repeated drags do not drift.
    if (m2) {
        _dragging2 = NO; _dragArmed2 = NO;
        double x = _window2.center.x / screen.size.width * 100.0;
        double y = _window2.center.y / screen.size.height * 100.0;
        _islandOffsetX2 = 0; _islandTargetX2 = 0;
        _islandAvoiding2 = NO; _islandSide2 = 0;
        [RHPrefs.shared writeM2PosX:x posY:y];
    } else {
        _dragging = NO; _dragArmed = NO;
        double x = _window.center.x / screen.size.width * 100.0;
        double y = _window.center.y / screen.size.height * 100.0;
        _islandOffsetX = 0; _islandTargetX = 0;
        _islandAvoiding = NO; _islandSide = 0;
        [RHPrefs.shared writePosX:x posY:y];
    }
    _cachedIslandTime = 0;
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        (__bridge CFStringRef)kRHReloadNotification, NULL, NULL, YES);
    _bgSampleTime = 0;
    [self applyPrefs];
}

- (void)handleLongPress:(UILongPressGestureRecognizer *)press {
    if (!RHPrefs.shared.enabled) return;
    BOOL m2 = (press.view == _view2);
    if (m2 && !RHPrefs.shared.module2Enabled) return;
    if (press.state == UIGestureRecognizerStateBegan) {
        if (m2) {
            _dragArmed2 = YES; _dragging2 = YES;
            [_window2.layer removeAllAnimations];
        } else {
            _dragArmed = YES; _dragging = YES;
            [_window.layer removeAllAnimations];
        }
    } else if (press.state == UIGestureRecognizerStateEnded ||
               press.state == UIGestureRecognizerStateCancelled ||
               press.state == UIGestureRecognizerStateFailed) {
        if (m2 ? _dragArmed2 : _dragArmed) [self finishDragForModule2:m2];
    }
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    if (!RHPrefs.shared.enabled) return;
    BOOL m2 = (pan.view == _view2);
    if (m2 ? !_dragArmed2 : !_dragArmed) return;
    CGPoint translation = [pan translationInView:nil];
    if (m2) {
        _window2.center = CGPointMake(_window2.center.x + translation.x,
                                      _window2.center.y + translation.y);
        [self syncParticleFrame2];
    } else {
        _window.center = CGPointMake(_window.center.x + translation.x,
                                     _window.center.y + translation.y);
        [self syncParticleFrame];
    }
    [pan setTranslation:CGPointZero inView:nil];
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
