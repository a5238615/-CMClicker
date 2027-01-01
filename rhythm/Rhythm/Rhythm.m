// Rhythm — standalone music rhythm (spectrum-style) visualizer overlay.
// Package com.suifeng.rhythm. Native RootHide (iphoneos-arm64e) build:
// no hardcoded jailbreak root paths anywhere.
// v1.4.3: Duo ring feature parity pass (own implementation):
// percentage position/flow, capsule text time/date/lunar, per-element
// colors/transparency/outline, VPN indicator, SIM selection, network
// icon geometry, hide-by-screen, return/reveal animations, island
// overflow modes, signal overrides and diagnostics (in prefs).
// v1.4.0: Duo ring gets its own settings sub-page with style
// (Orbit/Capsule), combined toggle, colors, charge animation,
// tap-to-expand and per-element visibility — all our own code.
// v1.3.9: our own Duo battery ring restored (from v1.3.2, now
// default on) with more thorough native-item hiding and tighter
// right-edge alignment; no third-party code.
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
// v1.3.4: status-bar battery ring removed (restored in v1.3.9).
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
#import <CoreTelephony/CTTelephonyNetworkInfo.h>
#import <ifaddrs.h>
#import <string.h>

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
@property (nonatomic) BOOL duoRing;      // Duo battery ring replaces status items (default on)
@property (nonatomic) double duoSize;    // 70-140, % of base ring size
@property (nonatomic) BOOL duoPercent;  // show battery % inside ring
@property (nonatomic) double duoOffsetX; // -30..30 pt horizontal nudge
@property (nonatomic) NSInteger duoStyle; // 0 Orbit ring, 1 Capsule
@property (nonatomic) BOOL duoCombined;   // combined icon vs separate signal/battery
@property (nonatomic) double duoOffsetY;  // -30..30 pt vertical nudge
@property (nonatomic) double duoCapsuleSpacing; // 0-20 capsule inner spacing
@property (nonatomic, copy) NSString *duoColor;       // system/white/black/cyan/...
@property (nonatomic, copy) NSString *duoChargeColor; // green/cyan/yellow/white
@property (nonatomic, copy) NSString *duoLowColor;    // red/orange/pink/white
@property (nonatomic) BOOL duoChargeAnim; // breathing pulse while charging
@property (nonatomic) BOOL duoTapExpand;  // tap ring to expand detail
@property (nonatomic) BOOL duoShowDots;
@property (nonatomic) BOOL duoShowWifi;
@property (nonatomic) BOOL duoShowNetwork;
+ (instancetype)shared;
- (void)reload;
- (void)writePosX:(double)x posY:(double)y;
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
static NSString *RHStringPref(NSString *key, NSString *fallback) {
    id v = RHCopyPref(key);
    return [v isKindOfClass:[NSString class]] ? v : fallback;
}
static UIColor *RHDuoNamedColor(NSString *name, UIColor *fallback) {
    if ([name isEqualToString:@"white"]) return UIColor.whiteColor;
    if ([name isEqualToString:@"black"]) return UIColor.blackColor;
    if ([name isEqualToString:@"red"]) return UIColor.systemRedColor;
    if ([name isEqualToString:@"orange"]) return UIColor.systemOrangeColor;
    if ([name isEqualToString:@"yellow"]) return UIColor.systemYellowColor;
    if ([name isEqualToString:@"green"]) return UIColor.systemGreenColor;
    if ([name isEqualToString:@"cyan"]) return UIColor.systemCyanColor;
    if ([name isEqualToString:@"purple"]) return UIColor.systemPurpleColor;
    if ([name isEqualToString:@"pink"]) return UIColor.systemPinkColor;
    return fallback;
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
    _duoRing        = RHBoolPref(@"duoRing", YES);
    _duoSize        = RHClamp(RHDoublePref(@"duoSize", 100), 70, 140);
    _duoPercent     = RHBoolPref(@"duoPercent", YES);
    _duoOffsetX     = RHClamp(RHDoublePref(@"duoOffsetX", 0), -30, 30);
    _duoStyle       = (NSInteger)RHClamp(RHDoublePref(@"duoStyle", 0), 0, 1);
    _duoCombined    = RHBoolPref(@"duoCombined", YES);
    _duoOffsetY     = RHClamp(RHDoublePref(@"duoOffsetY", 0), -30, 30);
    _duoCapsuleSpacing = RHClamp(RHDoublePref(@"duoCapsuleSpacing", 6), 0, 20);
    _duoColor       = RHStringPref(@"duoColor", @"system");
    _duoChargeColor = RHStringPref(@"duoChargeColor", @"green");
    _duoLowColor    = RHStringPref(@"duoLowColor", @"red");
    _duoChargeAnim  = RHBoolPref(@"duoChargeAnim", YES);
    _duoTapExpand   = RHBoolPref(@"duoTapExpand", YES);
    _duoShowDots    = RHBoolPref(@"duoShowDots", YES);
    _duoShowWifi    = RHBoolPref(@"duoShowWifi", YES);
    _duoShowNetwork = RHBoolPref(@"duoShowNetwork", YES);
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
    NSMutableArray<NSNumber *> *_smoothed;
    NSMutableArray<NSNumber *> *_peaks;
    NSMutableArray<NSNumber *> *_seeds;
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
        _smoothed = [NSMutableArray array];
        _peaks = [NSMutableArray array];
        _seeds = [NSMutableArray array];
        for (int i = 0; i < 64; i++) {
            [_smoothed addObject:@0];
            [_peaks addObject:@0];
            [_seeds addObject:@((double)arc4random_uniform(1000) / 1000.0)];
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

    NSMutableArray<NSNumber *> *targets = [NSMutableArray arrayWithCapacity:count];
    for (NSInteger i = 0; i < count; i++) {
        double frac = count > 1 ? (double)i / (double)(count - 1) : 0;
        double seed = _seeds[i % 64].doubleValue;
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
        [targets addObject:@(v)];
    }
    // Neighbour correlation: real spectra are smooth across bands.
    NSMutableArray<NSNumber *> *raw = [NSMutableArray arrayWithCapacity:count];
    for (NSInteger i = 0; i < count; i++) {
        double v = targets[i].doubleValue * 0.62;
        if (i > 0) v += targets[i - 1].doubleValue * 0.19;
        if (i + 1 < count) v += targets[i + 1].doubleValue * 0.19;
        [raw addObject:@(RHClamp(v, 0.0, 1.0))];
    }
    // Fast attack, slow release, peak-hold with gravity fall.
    NSMutableArray<NSNumber *> *out = [NSMutableArray arrayWithCapacity:count];
    for (NSInteger i = 0; i < count; i++) {
        double target = raw[i].doubleValue;
        double cur = _smoothed[i % 64].doubleValue;
        double coeff = target > cur ? 0.78 : 0.16;
        cur += (target - cur) * coeff;
        if (!isfinite(cur)) cur = 0;
        cur = RHClamp(cur, 0.0, 1.0);
        _smoothed[i % 64] = @(cur);
        double peak = _peaks[i % 64].doubleValue;
        peak = MAX(cur, peak - 0.012 - peak * 0.03);
        if (!isfinite(peak)) peak = cur;
        peak = RHClamp(peak, 0.0, 1.0);
        _peaks[i % 64] = @(peak);
        [out addObject:@(RHClamp(MAX(cur, peak * 0.92), 0.0, 1.0))];
    }
    return out;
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
@end

@implementation RHView {
    // Level history for center diffusion (style 7): snapshots of the
    // spectrum with timestamps, so columns farther from the center
    // can replay the center's motion with a distance-based delay —
    // a drum hit jumps at the center first, then the ripple travels
    // outward to both sides with natural attenuation.
    NSMutableArray<NSDictionary *> *_history;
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
        _history = [NSMutableArray array];
    }
    return self;
}
- (void)setLevels:(NSArray<NSNumber *> *)levels {
    _levels = [levels copy];
    if (!_levels.count) return;
    CFTimeInterval now = CACurrentMediaTime();
    // Throttle snapshots to ~60 Hz and keep just over the maximum
    // diffusion delay (0.28 s) of history.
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
- (UIColor *)colorAtFrac:(double)frac {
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
    CGContextSaveGState(ctx);
    [path addClip];
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    NSArray *colors;
    if (self.rainbow) {
        NSMutableArray *stops = [NSMutableArray array];
        for (int i = 0; i <= 6; i++) {
            [stops addObject:(id)[self colorAtFrac:i / 6.0].CGColor];
        }
        colors = stops;
    } else {
        colors = @[(id)[self colorAtFrac:0].CGColor,
                   (id)[self colorAtFrac:1].CGColor];
    }
    CGGradientRef grad = CGGradientCreateWithColors(space, (__bridge CFArrayRef)colors, NULL);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(rect.origin.x, 0),
                                CGPointMake(rect.origin.x + rect.size.width, 0), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(space);
    CGContextRestoreGState(ctx);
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
    if (self.adaptiveColor) {
        // Contrasting halo so shapes stay visible even where the
        // background is busy / multi-colored.
        CGContextSetShadowWithColor(ctx, CGSizeZero, 3.0,
                                    RHOutlineColor(self.bgLuminance).CGColor);
    }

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
        [self fillGradientInPath:path rect:rect];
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
            [[self colorAtFrac:(double)i / (count - 1)] setStroke];
            CGContextBeginPath(ctx);
            CGContextMoveToPoint(ctx, x0, y0);
            CGContextAddLineToPoint(ctx, x1, y1);
            CGContextStrokePath(ctx);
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
            [[self colorAtFrac:(double)i / count] setStroke];
            CGContextSetLineWidth(ctx, MAX(2.0, (2 * M_PI * baseR / count) * 0.55));
            CGContextBeginPath(ctx);
            CGContextMoveToPoint(ctx, center.x + cos(angle) * r1, center.y + sin(angle) * r1);
            CGContextAddLineToPoint(ctx, center.x + cos(angle) * r2, center.y + sin(angle) * r2);
            CGContextStrokePath(ctx);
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
            [col setFill];
            [[UIBezierPath bezierPathWithRoundedRect:fill cornerRadius:bw / 2] fill];
        } else if (self.style == 6) { // capsule: centered capsule fill, no background track (v1.3.3)
            CGFloat bw = MAX(3.0, slot * 0.58);
            CGFloat fh = MAX(bw, (CGFloat)level * (h - 2));
            CGRect fill = CGRectMake(cx - bw / 2, (h - fh) / 2, bw, fh);
            [col setFill];
            [[UIBezierPath bezierPathWithRoundedRect:fill cornerRadius:bw / 2] fill];
        } else if (self.style == 2) { // dots
            CGFloat r = MAX(1.5, slot * 0.32 * (0.35 + 0.65 * level));
            CGFloat cy = h - (CGFloat)level * (h - r * 2) - r;
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(cx - r, cy - r, r * 2, r * 2)] fill];
        } else if (self.style == 5) { // blocks (LED-style pixel segments)
            NSInteger rows = 10;
            CGFloat bw = MAX(2.0, slot * 0.72);
            CGFloat rowH = h / rows;
            CGFloat bh = MAX(2.0, rowH * 0.68);
            NSInteger lit = MAX(1, (NSInteger)llround(level * rows));
            for (NSInteger row = 0; row < lit; row++) {
                CGFloat y = h - (row + 1) * rowH + (rowH - bh) / 2;
                [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(cx - bw / 2, y, bw, bh)
                                            cornerRadius:1.5] fill];
            }
        } else { // bars
            CGFloat bw = MAX(2.0, slot * 0.62);
            CGFloat bh = MAX(2.0, (CGFloat)level * h);
            CGRect bar = CGRectMake(cx - bw / 2, h - bh, bw, bh);
            [[UIBezierPath bezierPathWithRoundedRect:bar cornerRadius:bw / 2] fill];
        }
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
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (!self.dragEnabled || self.hidden || !self.rhythmView ||
        self.rhythmView.hidden || self.rhythmView.alpha < 0.01) {
        return nil;
    }
    CGRect frame = [self convertRect:self.rhythmView.frame
                            fromView:self.rhythmView.superview];
    // Slightly expand the grab area so the rhythm is easy to catch.
    if (CGRectContainsPoint(CGRectInset(frame, -14, -14), point)) {
        return self.rhythmView;
    }
    return nil;
}
@end

// ---------------------------------------------------------------------------
// Duo battery ring (restored v1.3.9, two-state layout from v1.3.2): our own take on the Duo status
// ring — an open ring whose arc is the battery level, percentage
// inside, Wi-Fi strength arcs or a 5G/4G label under it, and cellular
// signal dots. When enabled it replaces the native
// signal / Wi-Fi / battery / network-label status items: those views
// are hooked (layoutSubviews) to capture their bar counts, frame and
// foreground color, then faded to alpha 0 (layout space kept, ring
// drawn over the same spot). Turning the switch off restores alpha 1
// on every view we touched. The ring lives in its own touch-through
// window, independent of the rhythm overlay, so both can run together
// and the ring stays up even when the rhythm is hidden/paused.
// All private class/selector access is objc_getClass +
// respondsToSelector/KVC + @try/@catch guarded; anything not captured
// is hidden rather than faked (no fake full bars).
// ---------------------------------------------------------------------------

@interface RHStatusRingView : UIView
@property (nonatomic) double batteryLevel;   // 0-1, -1 unknown
@property (nonatomic) BOOL charging;
@property (nonatomic) BOOL lowPower;
@property (nonatomic) BOOL showPercent;
@property (nonatomic, strong) UIColor *foregroundColor;
@property (nonatomic) NSInteger wifiBars;    // -1 unknown/hidden, 0-3
@property (nonatomic) BOOL wifiConnected;
@property (nonatomic) NSInteger cellularBars; // -1 unknown, 0-4 (SIM 1)
@property (nonatomic) NSInteger cellularBars2; // -1 unknown, 0-4 (SIM 2)
@property (nonatomic, copy) NSString *networkLabel; // @"5G"/@"4G"/... or nil
@property (nonatomic) NSInteger style;       // 0 Orbit, 1 Capsule
@property (nonatomic) BOOL combined;         // combined vs separate display
@property (nonatomic) double capsuleSpacing; // pt, capsule inner spacing
@property (nonatomic, strong) UIColor *chargeColor;
@property (nonatomic, strong) UIColor *lowColor;
@property (nonatomic) BOOL showDots;
@property (nonatomic) BOOL showWifi;
@property (nonatomic) BOOL showNetwork;
@property (nonatomic) BOOL expanded;         // tap-to-expand detail
@property (nonatomic, copy) NSDictionary *duoPrefs; // snapshot of duo* keys
@property (nonatomic) BOOL vpnActive;
@property (nonatomic) double flowPhase;      // 0-1 battery flow animation
- (BOOL)db:(NSString *)k default:(BOOL)d;
- (double)dd:(NSString *)k default:(double)d;
- (NSString *)ds:(NSString *)k default:(NSString *)d;
- (UIColor *)elementColor:(NSString *)key fallback:(UIColor *)fb;
- (UIColor *)vpnTinted:(UIColor *)base;
- (NSString *)capsuleText;
@end

// Duo window: touch-through everywhere except the ring itself when
// tap-to-expand is on (v1.4.0).
@interface RHDuoWindow : UIWindow
@property (nonatomic, weak) UIView *ringView;
@property (nonatomic) BOOL tapEnabled;
@end
@implementation RHDuoWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (!self.tapEnabled || self.hidden || !self.ringView) return nil;
    CGRect frame = [self.ringView convertRect:self.ringView.bounds toView:self];
    if (CGRectContainsPoint(CGRectInset(frame, -10, -10), point)) {
        return self.ringView;
    }
    return nil;
}
@end

@implementation RHStatusRingView
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        _batteryLevel = -1;
        _wifiBars = -1;
        _cellularBars = -1;
        _cellularBars2 = -1;
        _foregroundColor = UIColor.whiteColor;
        _chargeColor = UIColor.systemGreenColor;
        _lowColor = UIColor.systemRedColor;
        _showDots = YES; _showWifi = YES; _showNetwork = YES;
        _combined = YES; _capsuleSpacing = 6;
    }
    return self;
}
- (BOOL)db:(NSString *)k default:(BOOL)d {
    id v = self.duoPrefs[k];
    return [v respondsToSelector:@selector(boolValue)] ? [v boolValue] : d;
}
- (double)dd:(NSString *)k default:(double)d {
    id v = self.duoPrefs[k];
    return [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : d;
}
- (NSString *)ds:(NSString *)k default:(NSString *)d {
    id v = self.duoPrefs[k];
    return [v isKindOfClass:[NSString class]] ? v : d;
}
- (UIColor *)elementColor:(NSString *)key fallback:(UIColor *)fb {
    if (![self db:@"duoCustomColors" default:NO]) return fb;
    NSString *name = [self ds:key default:@"system"];
    if ([name isEqualToString:@"system"]) return fb;
    return RHDuoNamedColor(name, fb);
}
- (UIColor *)vpnTinted:(UIColor *)base {
    BOOL active = self.vpnActive;
    if ([self db:@"duoVpnReverse" default:NO]) active = !active;
    if (!active || ![self db:@"duoVpnIndicator" default:YES]) return base;
    return RHDuoNamedColor([self ds:@"duoVpnColor" default:@"cyan"], UIColor.systemCyanColor);
}
- (NSString *)capsuleText {
    NSString *tpl = [self ds:@"duoContentText" default:@""];
    if (!tpl.length) return nil;
    NSDate *now = [NSDate date];
    NSDateFormatter *f = [NSDateFormatter new];
    NSString *clockFmt = [self ds:@"duoClockFormat" default:@""];
    f.dateFormat = clockFmt.length ? clockFmt : @"HH:mm";
    NSString *time = [f stringFromDate:now];
    NSString *dateFmt = [self ds:@"duoDateFormat" default:@"MM.dd"];
    f.dateFormat = dateFmt.length ? dateFmt : @"MM.dd";
    NSString *date = [f stringFromDate:now];
    NSCalendar *cal = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierChinese];
    NSDateComponents *comp = [cal components:NSCalendarUnitMonth | NSCalendarUnitDay fromDate:now];
    NSArray *months = @[@"正",@"二",@"三",@"四",@"五",@"六",@"七",@"八",@"九",@"十",@"冬",@"腊"];
    NSArray *days = @[@"初一",@"初二",@"初三",@"初四",@"初五",@"初六",@"初七",@"初八",@"初九",@"初十",
                      @"十一",@"十二",@"十三",@"十四",@"十五",@"十六",@"十七",@"十八",@"十九",@"二十",
                      @"廿一",@"廿二",@"廿三",@"廿四",@"廿五",@"廿六",@"廿七",@"廿八",@"廿九",@"三十"];
    NSString *lm = (comp.month >= 1 && comp.month <= 12) ? months[comp.month - 1] : @"";
    NSString *ld = (comp.day >= 1 && comp.day <= 30) ? days[comp.day - 1] : @"";
    NSInteger mode = (NSInteger)[self dd:@"duoLunarDisplay" default:0];
    NSString *lunar = mode == 1 ? [lm stringByAppendingString:@"月"]
                    : mode == 2 ? ld
                    : [NSString stringWithFormat:@"%@月%@", lm, ld];
    NSString *out = [[tpl stringByReplacingOccurrencesOfString:@"{time}" withString:time]
        stringByReplacingOccurrencesOfString:@"{date}" withString:date];
    out = [out stringByReplacingOccurrencesOfString:@"{lunar}" withString:lunar];
    out = [out stringByReplacingOccurrencesOfString:@"\\n" withString:@"\n"];
    return out;
}
- (void)drawRect:(CGRect)rect {
    // Reference style (v1.3.2): thick ring with a fixed opening at the
    // top, battery percentage nested in the opening. Two layouts:
    // Wi-Fi connected -> Wi-Fi symbol in the middle, dual-row signal
    // dots at the bottom; no Wi-Fi -> dots in the middle, network
    // label (5GA...) at the bottom. Remaining charge is the
    // white/colored arc starting at
    // the top-left edge of the opening and running counter-clockwise
    // (left side first); the used portion continues as a grey arc to
    // the top-right edge. No background fill.
    CGFloat D = MIN(rect.size.width, rect.size.height);
    if (D < 8) return;
    CGPoint c = CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
    UIColor *fg = self.foregroundColor ?: UIColor.whiteColor;
    CGFloat lw = MAX(1.2, D * 0.105 * (CGFloat)[self dd:@"duoOutlineWidth" default:100] / 100.0);
    CGFloat radius = (D - lw) / 2.0 - 0.5;
    double level = self.batteryLevel < 0 ? 0 : RHClamp(self.batteryLevel, 0, 1);
    UIColor *batteryBase = [self elementColor:@"duoColor" fallback:fg];
    UIColor *arcColor = batteryBase;
    if (self.charging) {
        arcColor = [self db:@"duoSystemColorCharging" default:NO]
            ? UIColor.systemGreenColor
            : ([self db:@"duoCustomColors" default:NO]
               ? [self elementColor:@"duoChargeColor" fallback:UIColor.systemGreenColor]
               : (self.chargeColor ?: UIColor.systemGreenColor));
    }
    else if (level <= 0.20) arcColor = [self db:@"duoCustomColors" default:NO]
        ? [self elementColor:@"duoLowColor" fallback:UIColor.systemRedColor]
        : (self.lowColor ?: UIColor.systemRedColor);
    else if (self.lowPower) arcColor = UIColor.systemYellowColor;
    if (self.style == 1) {
        [self drawCapsuleInRect:rect foreground:fg arcColor:arcColor level:level];
        return;
    }
    // Fixed ~64-degree opening centered at the top; drawable = 296 deg.
    CGFloat gap = 64.0 * M_PI / 180.0;
    CGFloat drawable = M_PI * 2 - gap;
    CGFloat leftEdge = -M_PI_2 - gap / 2.0;   // top-left opening edge
    CGFloat whiteSweep = (CGFloat)level * drawable;
    // Used portion: grey arc from end of white arc to top-right edge.
    if (whiteSweep < drawable - 0.01) {
        UIBezierPath *grey = [UIBezierPath bezierPathWithArcCenter:c radius:radius
            startAngle:leftEdge - whiteSweep
            endAngle:leftEdge - drawable clockwise:NO];
        grey.lineWidth = lw;
        grey.lineCapStyle = kCGLineCapRound;
        [[fg colorWithAlphaComponent:[self db:@"duoBatteryTrackTransparent" default:NO] ? 0.0 : 0.32] setStroke];
        [grey stroke];
    }
    // Remaining charge: solid arc, left side first.
    if (whiteSweep > 0.01) {
        UIBezierPath *arc = [UIBezierPath bezierPathWithArcCenter:c radius:radius
            startAngle:leftEdge endAngle:leftEdge - whiteSweep clockwise:NO];
        arc.lineWidth = lw;
        arc.lineCapStyle = kCGLineCapRound;
        [arcColor setStroke];
        [arc stroke];
    }
    // Battery flow: a bright segment travelling along the arc.
    BOOL flowOn = ([self db:@"duoChargeFlow" default:YES] && self.charging) ||
                  [self db:@"duoAlwaysFlow" default:NO];
    if (flowOn && whiteSweep > 0.2) {
        UIColor *flowColor = arcColor;
        if (!self.charging && (NSInteger)[self dd:@"duoFlowColorMode" default:0] == 1)
            flowColor = level <= 0.2 ? UIColor.systemRedColor
                      : level <= 0.5 ? UIColor.systemYellowColor
                      : UIColor.systemGreenColor;
        CGFloat seg = drawable * 0.16;
        CGFloat start = leftEdge - fmod(self.flowPhase, 1.0) * whiteSweep;
        UIBezierPath *flow = [UIBezierPath bezierPathWithArcCenter:c radius:radius
            startAngle:start endAngle:MAX(start - seg, leftEdge - whiteSweep)
            clockwise:NO];
        flow.lineWidth = lw;
        flow.lineCapStyle = kCGLineCapRound;
        [[flowColor colorWithAlphaComponent:0.85] setStroke];
        [flow stroke];
    }
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGFloat top = c.y - D / 2.0;
    // Percentage nested in the top opening (opening stays if hidden;
    // a bolt shows there while charging with percent off).
    if (self.showPercent || self.expanded) {
        NSString *text = self.batteryLevel < 0 ? @"--"
            : [NSString stringWithFormat:@"%d",
               (int)lround(RHClamp(self.batteryLevel, 0, 1) * 100)];
        NSInteger pos = (NSInteger)[self dd:@"duoPercentPos" default:1];
        CGFloat scale = pos == 1
            ? (CGFloat)[self dd:@"duoTopPercentScale" default:100] / 100.0 : 1.0;
        UIFont *font = [UIFont systemFontOfSize:D * 0.29 * scale
                                         weight:UIFontWeightBold];
        NSDictionary *attrs = @{NSFontAttributeName: font,
                                NSForegroundColorAttributeName: arcColor};
        CGSize size = [text sizeWithAttributes:attrs];
        CGPoint pt = pos == 0
            ? CGPointMake(rect.origin.x - size.width - 4, c.y - size.height / 2)
            : pos == 2
            ? CGPointMake(CGRectGetMaxX(rect) + 4, c.y - size.height / 2)
            : CGPointMake(c.x - size.width / 2, top + D * 0.185 - size.height / 2);
        [text drawAtPoint:pt withAttributes:attrs];
    } else if (self.charging) {
        UIImage *bolt = [UIImage systemImageNamed:@"bolt.fill"];
        if (bolt) {
            CGFloat bs = D * 0.26;
            UIImage *tinted = [bolt imageWithTintColor:UIColor.systemGreenColor
                renderingMode:UIImageRenderingModeAlwaysOriginal];
            [tinted drawInRect:CGRectMake(c.x - bs / 2,
                top + D * 0.185 - bs / 2, bs, bs)];
        }
    }
    // Two-state layout (v1.3.2, per the reference shots):
    //   Wi-Fi connected: Wi-Fi symbol middle, signal dots bottom.
    //   No Wi-Fi:        signal dots middle, network label bottom.
    // Percentage stays nested in the top opening in both states.
    // Switching is automatic: wifiConnected is refreshed on the
    // update timer and drawRect re-runs, so no stale overlap.
    BOOL wifi = self.wifiConnected && (self.showWifi || self.expanded);
    // Signal dots: two rows of 4 (dual SIM). Second row only when a
    // second SIM's bars were actually captured; with a single SIM
    // captured, one row centered between the two row positions.
    // No mirrored/fake second row.
    if (self.cellularBars >= 0 && self.combined && (self.showDots || self.expanded)) {
        CGFloat spacing = D * 0.135;
        CGFloat dr = MAX(1.1, D * 0.040);
        CGFloat x0 = c.x - spacing * 1.5;
        BOOL dual = self.cellularBars2 >= 0;
        NSInteger rows = dual ? 2 : 1;
        for (NSInteger row = 0; row < rows; row++) {
            NSInteger bars = row == 0 ? self.cellularBars : self.cellularBars2;
            // Wi-Fi state: dots move to the bottom (rows at
            // 0.675/0.775, single row 0.725). No-Wi-Fi: middle
            // (0.425/0.545, single row 0.485).
            CGFloat frac = wifi ? (dual ? (row == 0 ? 0.675 : 0.775) : 0.725)
                                : (dual ? (row == 0 ? 0.425 : 0.545) : 0.485);
            CGFloat y = top + D * frac;
            UIColor *simColor = [self elementColor:(row == 0 ? @"duoSim1Color" : @"duoSim2Color")
                                          fallback:[self elementColor:@"duoCellularColor" fallback:fg]];
            if (![self db:@"duoVpnKeepCellular" default:NO])
                simColor = [self vpnTinted:simColor];
            for (NSInteger i = 0; i < 4; i++) {
                UIColor *col = i < bars ? simColor
                    : [simColor colorWithAlphaComponent:
                        [self db:@"duoCellularInactiveTransparent" default:NO] ? 0.0 : 0.32];
                [col setFill];
                CGContextFillEllipseInRect(ctx,
                    CGRectMake(x0 + spacing * i - dr, y - dr, dr * 2, dr * 2));
            }
        }
    }
    if (wifi) {
        // Middle: Wi-Fi symbol (strength arcs when captured, plain
        // symbol otherwise — never fake full strength).
        CGFloat netScale = (CGFloat)[self dd:@"duoNetworkIconScale" default:100] / 100.0;
        CGFloat netX = (CGFloat)[self dd:@"duoOrbitNetworkX" default:0];
        CGFloat netY = (CGFloat)[self dd:@"duoOrbitNetworkY" default:0];
        CGFloat midY = top + D * 0.465 + netY;
        if (self.wifiBars >= 0) {
            CGFloat baseY = midY + D * 0.085;
            for (NSInteger i = 0; i < 3; i++) {
                CGFloat r = D * (0.060 + 0.052 * i) * netScale;
                UIBezierPath *fan = [UIBezierPath bezierPathWithArcCenter:
                    CGPointMake(c.x + netX, baseY) radius:r
                    startAngle:-M_PI * 0.78 endAngle:-M_PI * 0.22 clockwise:YES];
                fan.lineWidth = MAX(1.0, D * 0.052 * (CGFloat)[self dd:@"duoWifiStroke" default:100] / 100.0);
                fan.lineCapStyle = kCGLineCapRound;
                UIColor *wifiColor = [self elementColor:@"duoWifiColor" fallback:fg];
                if ([self db:@"duoNetworkUseVpnColor" default:NO])
                    wifiColor = [self vpnTinted:wifiColor];
                UIColor *col = i < self.wifiBars ? wifiColor
                    : [wifiColor colorWithAlphaComponent:
                        [self db:@"duoWifiInactiveTransparent" default:NO] ? 0.0 : 0.32];
                [col setStroke];
                [fan stroke];
            }
            UIColor *wifiDot = [self elementColor:@"duoWifiColor" fallback:fg];
            [[wifiDot colorWithAlphaComponent:self.wifiBars > 0 ? 1 :
                ([self db:@"duoWifiInactiveTransparent" default:NO] ? 0.0 : 0.32)] setFill];
            CGFloat dr = MAX(1.1, D * 0.036);
            CGContextFillEllipseInRect(ctx, CGRectMake(c.x + netX - dr, baseY - dr,
                                                       dr * 2, dr * 2));
        } else {
            UIImage *wifiImg = [UIImage systemImageNamed:@"wifi"];
            if (wifiImg) {
                CGFloat w = D * 0.30 * netScale;
                UIImage *tinted = [wifiImg imageWithTintColor:fg
                    renderingMode:UIImageRenderingModeAlwaysOriginal];
                [tinted drawInRect:CGRectMake(c.x + netX - w / 2, midY - w / 2, w, w)];
            }
        }
    } else if (self.networkLabel.length && self.combined &&
               (self.showNetwork || self.expanded)) {
        // Bottom: network label (5GA/5G/4G... captured value).
        CGFloat netScale2 = (CGFloat)[self dd:@"duoNetworkIconScale" default:100] / 100.0;
        CGFloat bottomY = top + D * 0.745 + (CGFloat)[self dd:@"duoOrbitNetworkY" default:0];
        UIFont *font = [UIFont systemFontOfSize:D * 0.235 * netScale2
                                         weight:UIFontWeightBold];
        UIColor *netColor = [self elementColor:@"duoCellularColor" fallback:fg];
        if ([self db:@"duoNetworkUseVpnColor" default:NO])
            netColor = [self vpnTinted:netColor];
        NSDictionary *attrs = @{NSFontAttributeName: font,
                                NSForegroundColorAttributeName: netColor};
        CGSize size = [self.networkLabel sizeWithAttributes:attrs];
        [self.networkLabel drawAtPoint:CGPointMake(
            c.x + (CGFloat)[self dd:@"duoOrbitNetworkX" default:0] - size.width / 2,
            bottomY - size.height / 2)
                        withAttributes:attrs];
    }
}
- (void)drawCapsuleInRect:(CGRect)rect foreground:(UIColor *)fg
                 arcColor:(UIColor *)arcColor level:(double)level {
    // Capsule style (v1.4.0): horizontal capsule, battery fill runs
    // left-to-right, inside: percentage, dual-row signal dots and
    // Wi-Fi symbol / network label, separated by capsuleSpacing.
    CGRect box = CGRectInset(rect, 1, 1);
    CGFloat radius = box.size.height / 2.0;
    UIBezierPath *outline = [UIBezierPath bezierPathWithRoundedRect:box
                                                       cornerRadius:radius];
    [[fg colorWithAlphaComponent:
        [self db:@"duoBatteryTrackTransparent" default:NO] ? 0.0 : 0.16] setFill];
    [outline fill];
    if (level > 0.01) {
        CGContextRef ctx = UIGraphicsGetCurrentContext();
        CGContextSaveGState(ctx);
        [outline addClip];
        [[arcColor colorWithAlphaComponent:0.45] setFill];
        CGContextFillRect(ctx, CGRectMake(box.origin.x, box.origin.y,
                                          box.size.width * (CGFloat)level,
                                          box.size.height));
        CGContextRestoreGState(ctx);
    }
    if (![self db:@"duoCapsuleHideOutline" default:NO]) {
        outline.lineWidth = MAX(0.8, box.size.height * 0.07 *
            (CGFloat)[self dd:@"duoOutlineWidth" default:100] / 100.0);
        [arcColor setStroke];
        [outline stroke];
    }
    // Battery flow highlight travelling across the capsule fill.
    BOOL capFlow = ([self db:@"duoChargeFlow" default:YES] && self.charging) ||
                   [self db:@"duoAlwaysFlow" default:NO];
    if (capFlow && level > 0.02) {
        CGContextRef fctx = UIGraphicsGetCurrentContext();
        CGContextSaveGState(fctx);
        [outline addClip];
        CGFloat fx = box.origin.x + box.size.width * (CGFloat)level *
                     (CGFloat)fmod(self.flowPhase, 1.0);
        [[arcColor colorWithAlphaComponent:0.55] setFill];
        CGContextFillRect(fctx, CGRectMake(fx - 5, box.origin.y, 10, box.size.height));
        CGContextRestoreGState(fctx);
    }
    CGFloat H = box.size.height;
    CGFloat spacing = (CGFloat)self.capsuleSpacing;
    CGFloat x = box.origin.x + H * 0.32;
    CGFloat midY = CGRectGetMidY(box);
    NSString *capText = [self capsuleText];
    if (capText.length) {
        double weightPct = [self dd:@"duoTextFontWeight" default:0];
        UIFontWeight fw = weightPct > 66 ? UIFontWeightBold
                        : weightPct > 33 ? UIFontWeightSemibold
                        : UIFontWeightRegular;
        CGFloat fs = H * 0.40 * (CGFloat)[self dd:@"duoTextFontScale" default:100] / 100.0;
        UIColor *tc = [self db:@"duoTextInverted" default:NO]
            ? ([fg isEqual:UIColor.whiteColor] ? UIColor.blackColor : UIColor.whiteColor)
            : fg;
        NSArray<NSString *> *lines = [capText componentsSeparatedByString:@"\n"];
        if (lines.count > 2) lines = [lines subarrayWithRange:NSMakeRange(0, 2)];
        for (NSInteger li = 0; li < (NSInteger)lines.count; li++) {
            NSString *line = lines[li];
            CGFloat useFs = fs;
            NSDictionary *attrs = @{NSFontAttributeName:
                [UIFont systemFontOfSize:useFs weight:fw],
                NSForegroundColorAttributeName: tc};
            CGSize size = [line sizeWithAttributes:attrs];
            if ([self db:@"duoTextAutoFit" default:YES]) {
                while (size.width > box.size.width * 0.55 && useFs > 6) {
                    useFs -= 1;
                    attrs = @{NSFontAttributeName:
                        [UIFont systemFontOfSize:useFs weight:fw],
                        NSForegroundColorAttributeName: tc};
                    size = [line sizeWithAttributes:attrs];
                }
            }
            NSInteger align = (NSInteger)[self dd:@"duoTextAlignment" default:0];
            CGFloat tx = align == 1 ? box.origin.x + H * 0.30
                       : align == 2 ? CGRectGetMaxX(box) - H * 0.30 - size.width
                       : CGRectGetMidX(box) - size.width / 2;
            tx += (CGFloat)[self dd:@"duoTextXOffset" default:0];
            CGFloat ty = lines.count == 1 ? midY - size.height / 2
                : midY + (li == 0 ? -size.height : 0);
            [line drawAtPoint:CGPointMake(tx, ty) withAttributes:attrs];
        }
        return; // text mode replaces percent/dots/network inside capsule
    }
    if (self.showPercent || self.expanded) {
        NSString *text = self.batteryLevel < 0 ? @"--"
            : [NSString stringWithFormat:@"%d%%",
               (int)lround(RHClamp(self.batteryLevel, 0, 1) * 100)];
        UIFont *font = [UIFont systemFontOfSize:H * 0.42 * (CGFloat)[self dd:@"duoTopPercentScale" default:100] / 100.0
                                         weight:UIFontWeightBold];
        NSDictionary *attrs = @{NSFontAttributeName: font,
                                NSForegroundColorAttributeName: fg};
        CGSize size = [text sizeWithAttributes:attrs];
        [text drawAtPoint:CGPointMake(x, midY - size.height / 2)
           withAttributes:attrs];
        x += size.width + spacing;
    }
    if (self.combined && (self.showDots || self.expanded) &&
        self.cellularBars >= 0) {
        CGFloat dr = MAX(1.1, H * 0.075);
        CGFloat gap = dr * 2.6;
        BOOL dual = self.cellularBars2 >= 0;
        NSInteger rows = dual ? 2 : 1;
        for (NSInteger row = 0; row < rows; row++) {
            NSInteger bars = row == 0 ? self.cellularBars : self.cellularBars2;
            CGFloat y = dual ? midY + (row == 0 ? -dr * 1.7 : dr * 1.7) : midY;
            UIColor *simColor = [self elementColor:(row == 0 ? @"duoSim1Color" : @"duoSim2Color")
                                          fallback:[self elementColor:@"duoCellularColor" fallback:fg]];
            if (![self db:@"duoVpnKeepCellular" default:NO])
                simColor = [self vpnTinted:simColor];
            for (NSInteger i = 0; i < 4; i++) {
                UIColor *col = i < bars ? simColor
                    : [simColor colorWithAlphaComponent:
                        [self db:@"duoCellularInactiveTransparent" default:NO] ? 0.0 : 0.32];
                [col setFill];
                CGContextFillEllipseInRect(UIGraphicsGetCurrentContext(),
                    CGRectMake(x + gap * i - dr, y - dr, dr * 2, dr * 2));
            }
        }
        x += gap * 3 + dr * 2 + spacing;
    }
    if (self.combined && self.wifiConnected &&
        ![self db:@"duoCapsuleHideNetwork" default:NO] &&
        (self.showWifi || self.expanded)) {
        UIImage *wifiImg = [UIImage systemImageNamed:@"wifi"];
        if (wifiImg) {
            CGFloat w = H * 0.52 * (CGFloat)[self dd:@"duoNetworkIconScale" default:100] / 100.0;
            UIImage *tinted = [wifiImg imageWithTintColor:fg
                renderingMode:UIImageRenderingModeAlwaysOriginal];
            UIColor *capWifi = [self elementColor:@"duoWifiColor" fallback:fg];
            if ([self db:@"duoNetworkUseVpnColor" default:NO])
                capWifi = [self vpnTinted:capWifi];
            tinted = [wifiImg imageWithTintColor:capWifi
                renderingMode:UIImageRenderingModeAlwaysOriginal];
            [tinted drawInRect:CGRectMake(
                x + (CGFloat)[self dd:@"duoCapsuleNetworkX" default:0],
                midY - w / 2 + (CGFloat)[self dd:@"duoCapsuleNetworkY" default:0], w, w)];
        }
    } else if (self.combined && self.networkLabel.length &&
               ![self db:@"duoCapsuleHideNetwork" default:NO] &&
               (self.showNetwork || self.expanded)) {
        UIFont *font = [UIFont systemFontOfSize:H * 0.40 *
            (CGFloat)[self dd:@"duoNetworkIconScale" default:100] / 100.0
                                         weight:UIFontWeightBold];
        UIColor *netColor = [self elementColor:@"duoCellularColor" fallback:fg];
        if ([self db:@"duoNetworkUseVpnColor" default:NO])
            netColor = [self vpnTinted:netColor];
        NSDictionary *attrs = @{NSFontAttributeName: font,
                                NSForegroundColorAttributeName: netColor};
        CGSize size = [self.networkLabel sizeWithAttributes:attrs];
        [self.networkLabel drawAtPoint:CGPointMake(
            x + (CGFloat)[self dd:@"duoCapsuleNetworkX" default:0],
            midY - size.height / 2 + (CGFloat)[self dd:@"duoCapsuleNetworkY" default:0])
                        withAttributes:attrs];
    }
}
@end

// Captured native status-item state (written by the layout hooks).
static __weak UIView *gRHDuoBatteryView;
static __weak UIView *gRHDuoCellularView;
static __weak UIView *gRHDuoCellularView2; // second SIM, same window
static __weak UIView *gRHDuoWifiView;
static NSInteger gRHDuoCellularBars = -1;
static NSInteger gRHDuoCellularBars2 = -1;
static NSInteger gRHDuoWifiBars = -1;
static BOOL gRHDuoWifiPresent;      // wifi item exists & system-visible
static NSString *gRHDuoNetworkLabel;
static UIColor *gRHDuoForeground;
static CGRect gRHDuoBatteryFrame;   // screen coords, CGRectZero unknown
static CGFloat gRHDuoRightEdge;     // rightmost native item edge (screen coords), 0 unknown
static NSHashTable<UIView *> *gRHDuoHiddenViews; // views we faded out

static BOOL RHViewSystemVisible(UIView *view) {
    // Visible per the system, ignoring the alpha we set ourselves.
    if (!view || !view.window || view.window.hidden) return NO;
    for (UIView *v = view; v; v = v.superview) {
        if (v.hidden) return NO;
    }
    return YES;
}

static NSNumber *RHNumberForKeys(id obj, NSArray<NSString *> *keys) {
    for (NSString *key in keys) {
        @try {
            id v = [obj valueForKey:key];
            if ([v respondsToSelector:@selector(integerValue)]) return v;
        } @catch (__unused NSException *e) {}
    }
    // Ivar scan fallback: names mentioning active/current bars.
    // Walk the superclass chain too — the bar count ivar may live on
    // _UIStatusBarSignalView while the instance is a cellular/wifi
    // subclass. Total/maximum counts are excluded (not strength).
    @try {
        NSNumber *found = nil;
        for (Class cls = [obj class]; cls && !found;
             cls = class_getSuperclass(cls)) {
        unsigned int count = 0;
        Ivar *ivars = class_copyIvarList(cls, &count);
        for (unsigned int i = 0; i < count && !found; i++) {
            const char *name = ivar_getName(ivars[i]);
            if (!name) continue;
            NSString *n = [@(name) lowercaseString];
            if ([n containsString:@"bar"] &&
                ([n containsString:@"active"] ||
                 [n containsString:@"current"] ||
                 [n containsString:@"signal"] ||
                 [n containsString:@"strength"] ||
                 [n containsString:@"display"]) &&
                ![n containsString:@"total"] &&
                ![n containsString:@"max"]) {
                @try {
                    const char *type = ivar_getTypeEncoding(ivars[i]);
                    if (type && type[0] == '@') {
                        id v = object_getIvar(obj, ivars[i]);
                        if ([v respondsToSelector:@selector(integerValue)]) found = v;
                    } else if (type && (type[0] == 'q' || type[0] == 'l' ||
                                        type[0] == 'i' || type[0] == 'Q' ||
                                        type[0] == 'I')) {
                        NSInteger v = *(NSInteger *)((char *)(__bridge void *)obj +
                                                     ivar_getOffset(ivars[i]));
                        if (v >= 0 && v <= 8) found = @(v);
                    }
                } @catch (__unused NSException *e) {}
            }
        }
        if (ivars) free(ivars);
        }
        return found;
    } @catch (__unused NSException *e) { return nil; }
}

static UIColor *RHStatusForegroundColor(UIView *view) {
    @try {
        id v = [view valueForKey:@"foregroundColor"];
        if ([v isKindOfClass:[UIColor class]]) {
            CGFloat a = 0;
            if ([(UIColor *)v getRed:NULL green:NULL blue:NULL alpha:&a] && a > 0.05)
                return v;
        }
    } @catch (__unused NSException *e) {}
    UIColor *tint = view.tintColor;
    if (tint) {
        CGFloat r, g, b, a;
        // Only trust near-grayscale tints (status bar fg is white/black;
        // a saturated tint here is some other control's accent color).
        if ([tint getRed:&r green:&g blue:&b alpha:&a] && a > 0.05 &&
            fabs(r - g) < 0.08 && fabs(g - b) < 0.08) return tint;
    }
    return nil;
}

static NSString *RHStringViewText(UIView *view) {
    for (NSString *key in @[@"text", @"attributedText"]) {
        @try {
            id v = [view valueForKey:key];
            if ([v isKindOfClass:[NSString class]] && [v length]) return v;
            if ([v isKindOfClass:[NSAttributedString class]] &&
                [[v string] length]) return [v string];
        } @catch (__unused NSException *e) {}
    }
    return nil;
}

static BOOL RHIsNetworkLabel(NSString *text) {
    if (!text.length) return NO;
    NSString *t = [[text stringByTrimmingCharactersInSet:
        NSCharacterSet.whitespaceCharacterSet] uppercaseString];
    static NSSet<NSString *> *labels;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        labels = [NSSet setWithArray:@[@"5G", @"5GA", @"5G+", @"5GE", @"4G", @"LTE",
            @"3G", @"2G", @"E", @"G", @"EDGE", @"GPRS", @"1X", @"EVDO",
            @"UMTS", @"HSPA", @"HSDPA", @"HSUPA", @"CDMA", @"SOS"]];
    });
    return [labels containsObject:t];
}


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
- (void)noteStatusItemView:(UIView *)view;
- (void)updateDuoRing;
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

// Status-item layout hook (Duo ring): capture + fade native items.
static NSMutableDictionary<NSString *, NSValue *> *gRHDuoOrigLayout;
static void RHDuoLayoutSubviews(id self, SEL _cmd) {
    IMP orig = NULL;
    for (Class c = [self class]; c && !orig; c = class_getSuperclass(c)) {
        NSValue *v = gRHDuoOrigLayout[NSStringFromClass(c)];
        if (v) orig = (IMP)[v pointerValue];
    }
    if (orig) ((void (*)(id, SEL))orig)(self, _cmd);
    @try { [[RHController shared] noteStatusItemView:self]; }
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
    RHView *_view;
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
    CFTimeInterval _lastIslandCheck;
    RHDuoWindow *_duoWindow;
    RHStatusRingView *_duoView;
    CTTelephonyNetworkInfo *_telephonyInfo;
    CFTimeInterval _duoLastScan;
    BOOL _duoWasEnabled;
    BOOL _duoExpanded;
    NSTimer *_duoAnimTimer;
    NSInteger _duoPrevState;
    BOOL _duoWasVisible;
}
+ (instancetype)shared {
    static RHController *c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ c = [RHController new]; });
    return c;
}

- (void)start {
    _provider = [RHLevelProvider new];
    _bgLuminance = -1;
    _bgSampleState = -1;
    _springBoardActive = YES;
    _lockStateToken = -1;
    notify_register_check("com.apple.springboard.lockstate", &_lockStateToken);
    [[RHPrefs shared] reload];
    [self setupMediaRemote];
    [self setupWindow];
    [self setupDuoWindow];
    UIDevice.currentDevice.batteryMonitoringEnabled = YES;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateDuoRing)
               name:UIDeviceBatteryLevelDidChangeNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateDuoRing)
               name:UIDeviceBatteryStateDidChangeNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateDuoRing)
               name:NSProcessInfoPowerStateDidChangeNotification object:nil];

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
    [self updateDuoRing];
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
        self->_provider.playing = rate && rate.doubleValue > 0;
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
    _window = scene ? [[RHWindow alloc] initWithWindowScene:scene]
                    : [[RHWindow alloc] initWithFrame:screen];
    _window.frame = screen;
    _window.windowLevel = UIWindowLevelStatusBar + 9000;
    _window.backgroundColor = UIColor.clearColor;
    // Interaction stays enabled so hitTest can claim touches on the
    // rhythm view; RHWindow returns nil everywhere else (passthrough).
    _window.userInteractionEnabled = YES;
    _window.dragEnabled = YES;

    UIViewController *vc = [UIViewController new];
    vc.view.backgroundColor = UIColor.clearColor;
    vc.view.userInteractionEnabled = YES;
    _window.rootViewController = vc;

    _view = [[RHView alloc] initWithFrame:CGRectZero];
    _view.userInteractionEnabled = YES;
    [vc.view addSubview:_view];
    _window.rhythmView = _view;

    UIPanGestureRecognizer *pan =
        [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    [_view addGestureRecognizer:pan];

    _window.hidden = NO;
}

- (UIColor *)resolvedColor {
    RHPrefs *p = RHPrefs.shared;
    if ([p.color isEqualToString:@"custom"]) {
        return [UIColor colorWithRed:p.colorR / 255.0 green:p.colorG / 255.0
                                blue:p.colorB / 255.0 alpha:1];
    }
    if ([p.color isEqualToString:@"rainbow"]) {
        return UIColor.whiteColor; // per-position hue colors come from RHView
    }
    if ([p.color isEqualToString:@"artwork"]) {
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
    return presets[p.color] ?: UIColor.whiteColor;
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
    CGRect frame = _view.frame;
    BOOL frameMoved = fabs(frame.origin.x - _bgSampleFrame.origin.x) > 8 ||
                      fabs(frame.origin.y - _bgSampleFrame.origin.y) > 8 ||
                      fabs(frame.size.width - _bgSampleFrame.size.width) > 8 ||
                      fabs(frame.size.height - _bgSampleFrame.size.height) > 8;
    if (_bgLuminance >= 0 && !frameMoved &&
        state == (RHDisplayState)_bgSampleState && now - _bgSampleTime < 3.0) {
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
            if (uni.size.height <= 150 && uni.origin.y <= 140) return uni;
        }
    } @catch (__unused NSException *e) {}
    // Fallback estimate (island devices have a tall top safe area).
    CGFloat safeTop = 0;
    @try { safeTop = _window.safeAreaInsets.top; } @catch (__unused NSException *e) {}
    if (safeTop < 50) return CGRectNull;
    CGFloat w = _provider.playing ? 196 : 126;
    CGFloat h = _provider.playing ? 50 : 37;
    return CGRectMake((screen.size.width - w) / 2, 11, w, h);
}

- (void)updateIslandAvoidanceAnimated:(BOOL)animated {
    if (!_view || CGRectIsEmpty(_baseFrame)) return;
    RHPrefs *p = RHPrefs.shared;
    CGRect screen = UIScreen.mainScreen.bounds;
    CGFloat target = 0;
    if (p.islandAvoid && p.enabled && !_dragging) {
        // Only bother when the baseline is anywhere near the island.
        if (_baseFrame.origin.y < 280 || _islandAvoiding) {
            CGRect island = [self dynamicIslandRect];
            if (!CGRectIsNull(island) && !CGRectIsEmpty(island)) {
                BOOL yOverlap = CGRectGetMaxY(_baseFrame) > CGRectGetMinY(island) + 4 &&
                                CGRectGetMinY(_baseFrame) < CGRectGetMaxY(island) - 4;
                // Horizontal intrusion of the baseline into the island.
                CGFloat overlapW = MIN(CGRectGetMaxX(_baseFrame), CGRectGetMaxX(island)) -
                                   MAX(CGRectGetMinX(_baseFrame), CGRectGetMinX(island));
                // Clearance when already beside the island.
                CGFloat clearance = MAX(CGRectGetMinX(island) - CGRectGetMaxX(_baseFrame),
                                        CGRectGetMinX(_baseFrame) - CGRectGetMaxX(island));
                if (yOverlap) {
                    if (!_islandAvoiding && overlapW > 2) _islandAvoiding = YES;
                    if (_islandAvoiding && clearance >= 6) {
                        _islandAvoiding = NO;
                        _islandSide = 0;
                    }
                    if (_islandAvoiding) {
                        CGFloat w = _baseFrame.size.width;
                        // Docked origins on each side, 8pt clear of
                        // the island, clamped onto the screen (a
                        // too-wide rhythm docks at the edge).
                        CGFloat maxOriginX = MAX(0, screen.size.width - w);
                        CGFloat leftOrigin = MIN(MAX(CGRectGetMinX(island) - 8 - w, 0),
                                                 maxOriginX);
                        CGFloat rightOrigin = MIN(MAX(CGRectGetMaxX(island) + 8, 0),
                                                  maxOriginX);
                        CGFloat leftOffset = leftOrigin - _baseFrame.origin.x;
                        CGFloat rightOffset = rightOrigin - _baseFrame.origin.x;
                        // Remaining overlap with the island per side.
                        CGFloat leftOverlap = MIN(leftOrigin + w, CGRectGetMaxX(island)) -
                                              MAX(leftOrigin, CGRectGetMinX(island));
                        CGFloat rightOverlap = MIN(rightOrigin + w, CGRectGetMaxX(island)) -
                                               MAX(rightOrigin, CGRectGetMinX(island));
                        // Preferred side: by center, dead center
                        // picks the roomier side. Sticky while
                        // avoiding so a shifting island cannot
                        // flip the rhythm back and forth.
                        NSInteger side = _islandSide;
                        if (side == 0) {
                            CGFloat dc = CGRectGetMidX(_baseFrame) - CGRectGetMidX(island);
                            if (dc < -1) side = -1;
                            else if (dc > 1) side = 1;
                            else side = (CGRectGetMinX(island) >=
                                         screen.size.width - CGRectGetMaxX(island)) ? -1 : 1;
                        }
                        // If the preferred side cannot clear the
                        // island but the other side can, switch.
                        // If neither can (too wide), take the side
                        // with less remaining overlap.
                        CGFloat prefOverlap = side < 0 ? leftOverlap : rightOverlap;
                        CGFloat otherOverlap = side < 0 ? rightOverlap : leftOverlap;
                        if (prefOverlap > 0 && otherOverlap <= 0) {
                            side = -side;
                        } else if (prefOverlap > 0 && otherOverlap > 0 &&
                                   otherOverlap < prefOverlap - 1) {
                            side = -side;
                        }
                        _islandSide = side;
                        target = side < 0 ? leftOffset : rightOffset;
                    }
                } else {
                    _islandAvoiding = NO;
                    _islandSide = 0;
                }
            } else {
                _islandAvoiding = NO;
                _islandSide = 0;
            }
        } else {
            _islandAvoiding = NO;
            _islandSide = 0;
        }
    } else {
        _islandAvoiding = NO;
        _islandSide = 0;
    }
    // Never slide the rhythm off either edge of the screen.
    CGFloat minOffset = -_baseFrame.origin.x;
    CGFloat maxOffset = screen.size.width - CGRectGetMaxX(_baseFrame);
    if (maxOffset < minOffset) maxOffset = minOffset;
    target = MIN(MAX(target, minOffset), maxOffset);
    if (fabs(target - _islandTargetX) < 1 && fabs(target - _islandOffsetX) < 1) return;
    _islandTargetX = target;
    CGRect frame = _baseFrame;
    frame.origin.x += target;
    if (animated && !_window.hidden) {
        [UIView animateWithDuration:0.32 delay:0
             usingSpringWithDamping:0.86 initialSpringVelocity:0.4
                            options:UIViewAnimationOptionBeginFromCurrentState |
                                    UIViewAnimationOptionAllowUserInteraction
                         animations:^{ self->_view.frame = frame; }
                         completion:nil];
    } else {
        _view.frame = frame;
    }
    _islandOffsetX = target;
    _bgSampleTime = 0; // background changed under the rhythm; resample
}
// --- Duo battery ring (restored v1.3.9) ---

- (void)setupDuoWindow {
    CGRect screen = UIScreen.mainScreen.bounds;
    UIWindowScene *scene = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if ([s isKindOfClass:[UIWindowScene class]]) { scene = (UIWindowScene *)s; break; }
    }
    _duoWindow = scene ? [[RHDuoWindow alloc] initWithWindowScene:scene]
                       : [[RHDuoWindow alloc] initWithFrame:screen];
    _duoWindow.frame = screen;
    _duoWindow.windowLevel = UIWindowLevelStatusBar + 100;
    _duoWindow.backgroundColor = UIColor.clearColor;
    // Touch-through except the ring itself when tap-to-expand is on
    // (RHDuoWindow hitTest); never blocks status bar / app taps.
    _duoWindow.userInteractionEnabled = YES;
    UIViewController *vc = [UIViewController new];
    vc.view.backgroundColor = UIColor.clearColor;
    vc.view.userInteractionEnabled = NO;
    _duoWindow.rootViewController = vc;
    _duoView = [[RHStatusRingView alloc] initWithFrame:CGRectZero];
    [vc.view addSubview:_duoView];
    _duoWindow.ringView = _duoView;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc]
        initWithTarget:self action:@selector(duoRingTapped)];
    [_duoView addGestureRecognizer:tap];
    UILongPressGestureRecognizer *press = [[UILongPressGestureRecognizer alloc]
        initWithTarget:self action:@selector(duoRingLongPressed:)];
    [_duoView addGestureRecognizer:press];
    _duoWindow.hidden = YES; // shown by updateDuoRing when enabled
}

- (void)installDuoHooks {
    if (!gRHDuoOrigLayout) gRHDuoOrigLayout = [NSMutableDictionary dictionary];
    if (!gRHDuoHiddenViews) gRHDuoHiddenViews = [NSHashTable weakObjectsHashTable];
    for (NSString *name in @[@"_UIStatusBarCellularSignalView",
                              @"_UIStatusBarSecondaryCellularSignalView",
                              @"_UIStatusBarWifiSignalView",
                              @"_UIStatusBarBatteryView",
                              @"_UIStatusBarStringView"]) {
        if (gRHDuoOrigLayout[name]) continue;
        @try {
            Class cls = objc_getClass(name.UTF8String);
            if (!cls) continue;
            IMP orig = NULL;
            if (RHSwizzle(cls, @selector(layoutSubviews),
                          (IMP)RHDuoLayoutSubviews, &orig) && orig) {
                gRHDuoOrigLayout[name] = [NSValue valueWithPointer:(void *)orig];
            }
        } @catch (__unused NSException *e) {}
    }
}

// Called from the status-item layout hooks and the hierarchy scan.
// Captures bars/frame/color, then fades the native item out while
// the ring is enabled (alpha, not hidden, so layout does not shift).
- (void)noteStatusItemView:(UIView *)view {
    if (![view isKindOfClass:[UIView class]]) return;
    NSString *cls = NSStringFromClass([view class]);
    // Name-contains matching: dual-SIM secondary items and subclass
    // variants of the signal views must classify too, not only the
    // exact primary class names.
    BOOL isBattery = [cls containsString:@"Battery"] &&
                     [cls containsString:@"StatusBar"];
    BOOL isCellular = [cls containsString:@"Cellular"] &&
                      [cls containsString:@"Signal"];
    BOOL isWifi = ([cls containsString:@"Wifi"] ||
                   [cls containsString:@"WiFi"]) &&
                  [cls containsString:@"Signal"];
    BOOL isString = [cls isEqualToString:@"_UIStatusBarStringView"];
    if (!isBattery && !isCellular && !isWifi && !isString) return;
    BOOL visible = RHViewSystemVisible(view);
    if (visible && (isBattery || isCellular || isWifi || isString)) {
        // v1.3.9: track the rightmost native item edge so the ring
        // aligns with the status bar's right edge, not just battery.
        CGRect rf = [view convertRect:view.bounds toView:nil];
        rf.origin.x += view.window.frame.origin.x;
        CGFloat screenW = UIScreen.mainScreen.bounds.size.width;
        if (CGRectGetMaxX(rf) > screenW * 0.5 &&
            CGRectGetMaxX(rf) <= screenW + 2) {
            gRHDuoRightEdge = MAX(gRHDuoRightEdge, CGRectGetMaxX(rf));
        }
    }
    UIColor *fg = RHStatusForegroundColor(view);
    if (fg && visible) gRHDuoForeground = fg;
    BOOL shouldFade = NO;
    if (isBattery) {
        if (visible) {
            gRHDuoBatteryView = view;
            CGRect f = [view convertRect:view.bounds toView:nil];
            f.origin.x += view.window.frame.origin.x;
            f.origin.y += view.window.frame.origin.y;
            if (f.size.width > 4 && f.size.height > 4) gRHDuoBatteryFrame = f;
        }
        shouldFade = YES;
    } else if (isCellular) {
        if (visible) {
            // Each cellular view is one SIM line: dual SIM shows two
            // stacked native items (upper = data line, lower = other
            // line); captured separately below by position so the
            // ring's two dot rows are the two SIMs, never mirrored.
            NSNumber *bars = RHNumberForKeys(view, @[@"numberOfActiveBars",
                @"activeBars", @"signalStrengthBars", @"currentBars",
                @"displayedBars", @"signalBars"]);
            NSInteger b = bars ? (NSInteger)RHClamp(bars.integerValue, 0, 4) : -1;
            if (view == gRHDuoCellularView2) {
                if (b >= 0) gRHDuoCellularBars2 = b;
            } else if (gRHDuoCellularView && view != gRHDuoCellularView &&
                       gRHDuoCellularView.window == view.window &&
                       RHViewSystemVisible(gRHDuoCellularView)) {
                // A second cellular item in the same status bar: dual SIM.
                CGRect f1 = [gRHDuoCellularView convertRect:gRHDuoCellularView.bounds toView:nil];
                CGRect f2 = [view convertRect:view.bounds toView:nil];
                if (fabs(CGRectGetMidX(f1) - CGRectGetMidX(f2)) > 3 ||
                    fabs(CGRectGetMidY(f1) - CGRectGetMidY(f2)) > 3) {
                    // Top row = the upper/left item for stable ordering.
                    if (CGRectGetMidY(f2) < CGRectGetMidY(f1) - 3 ||
                        (fabs(CGRectGetMidY(f2) - CGRectGetMidY(f1)) <= 3 &&
                         CGRectGetMidX(f2) < CGRectGetMidX(f1))) {
                        gRHDuoCellularView2 = gRHDuoCellularView;
                        gRHDuoCellularBars2 = gRHDuoCellularBars;
                        gRHDuoCellularView = view;
                        if (b >= 0) gRHDuoCellularBars = b;
                    } else {
                        gRHDuoCellularView2 = view;
                        if (b >= 0) gRHDuoCellularBars2 = b;
                    }
                } else {
                    gRHDuoCellularView = view;
                    if (b >= 0) gRHDuoCellularBars = b;
                }
            } else {
                gRHDuoCellularView = view;
                if (b >= 0) gRHDuoCellularBars = b;
                if (gRHDuoCellularView2 &&
                    gRHDuoCellularView2.window != view.window) {
                    gRHDuoCellularView2 = nil;
                    gRHDuoCellularBars2 = -1;
                }
            }
        }
        shouldFade = YES;
    } else if (isWifi) {
        gRHDuoWifiPresent = visible;
        if (visible) {
            gRHDuoWifiView = view;
            NSNumber *bars = RHNumberForKeys(view, @[@"numberOfActiveBars",
                @"activeBars", @"signalStrengthBars", @"currentBars",
                @"displayedBars", @"signalBars"]);
            if (bars) gRHDuoWifiBars = (NSInteger)RHClamp(bars.integerValue, 0, 3);
        }
        shouldFade = YES;
    } else if (isString) {
        NSString *text = RHStringViewText(view);
        if ([[text uppercaseString] isEqualToString:@"VPN"] &&
            RHBoolPref(@"duoHideVpn", NO)) {
            shouldFade = YES;
        } else if (RHIsNetworkLabel(text)) {
            if (visible) {
                gRHDuoNetworkLabel =
                    [[text stringByTrimmingCharactersInSet:
                        NSCharacterSet.whitespaceCharacterSet] uppercaseString];
            }
            shouldFade = YES;
        } else if (text.length && ![text containsString:@":"]) {
            // Carrier name etc. on the right side; the clock (with a
            // colon, on the left) and other left items stay untouched.
            CGRect f = [view convertRect:view.bounds toView:nil];
            CGFloat screenW = UIScreen.mainScreen.bounds.size.width;
            if (f.origin.x > screenW * 0.55) shouldFade = YES;
        }
    }
    if (!shouldFade) return;
    // Separate display (duoCombined off): only the battery/network
    // items are replaced; native signal/Wi-Fi stay visible.
    if (!RHPrefs.shared.duoCombined && (isCellular || isWifi)) {
        if ([gRHDuoHiddenViews containsObject:view]) {
            view.alpha = 1;
            [gRHDuoHiddenViews removeObject:view];
        }
        return;
    }
    if (RHPrefs.shared.duoRing) {
        if (!gRHDuoHiddenViews) gRHDuoHiddenViews = [NSHashTable weakObjectsHashTable];
        [gRHDuoHiddenViews addObject:view];
        view.alpha = 0; // unconditional: no residual native icon (v1.3.9)
    } else if ([gRHDuoHiddenViews containsObject:view]) {
        view.alpha = 1;
        [gRHDuoHiddenViews removeObject:view];
    }
}

- (void)scanStatusItemViewsIn:(UIView *)root depth:(NSInteger)depth {
    if (!root || depth > 14) return;
    [self noteStatusItemView:root];
    for (UIView *sub in root.subviews) {
        [self scanStatusItemViewsIn:sub depth:depth + 1];
    }
}

- (void)scanStatusWindows {
    // Only status-bar-ish windows: scanning all of SpringBoard every
    // tick would walk the whole icon hierarchy. The layout hooks do
    // the steady-state work; this scan seeds capture on enable and
    // re-seeds if the status items were recreated.
    NSMutableArray<UIWindow *> *windows = [NSMutableArray array];
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            [windows addObjectsFromArray:((UIWindowScene *)scene).windows];
        }
    }
    if (!windows.count) {
        @try { [windows addObjectsFromArray:UIApplication.sharedApplication.windows]; }
        @catch (__unused NSException *e) {}
    }
    BOOL scanned = NO;
    for (UIWindow *w in windows) {
        if (w == _window || w == _duoWindow) continue;
        NSString *cls = NSStringFromClass([w class]);
        if ([cls containsString:@"StatusBar"] ||
            (w.windowLevel >= UIWindowLevelStatusBar &&
             w.windowLevel < UIWindowLevelStatusBar + 9000)) {
            [self scanStatusItemViewsIn:w depth:0];
            scanned = YES;
        }
    }
    if (!scanned) {
        // Fallback: one full scan (enable-time only, throttled by caller).
        for (UIWindow *w in windows) {
            if (w == _window || w == _duoWindow) continue;
            [self scanStatusItemViewsIn:w depth:0];
        }
    }
}

- (NSString *)duoNetworkLabelFromTelephony {
    @try {
        if (!_telephonyInfo) _telephonyInfo = [CTTelephonyNetworkInfo new];
        NSDictionary<NSString *, NSString *> *tech =
            _telephonyInfo.serviceCurrentRadioAccessTechnology;
        for (NSString *value in tech.allValues) {
            if (![value isKindOfClass:[NSString class]]) continue;
            if ([value containsString:@"NR"]) return @"5G";
            if ([value containsString:@"LTE"]) return @"4G";
            if ([value containsString:@"WCDMA"] ||
                [value containsString:@"HSDPA"] ||
                [value containsString:@"HSUPA"] ||
                [value containsString:@"EVDO"] ||
                [value containsString:@"eHRPD"]) return @"3G";
            if ([value containsString:@"GPRS"] ||
                [value containsString:@"Edge"] ||
                [value containsString:@"CDMA1x"]) return @"2G";
        }
    } @catch (__unused NSException *e) {}
    return nil;
}

- (BOOL)duoWifiAssociated {
    if (gRHDuoWifiPresent) return YES;
    @try {
        Class cls = objc_getClass("SBWiFiManager");
        if (!cls) return NO;
        id mgr = nil;
        if ([cls respondsToSelector:@selector(sharedInstance)]) {
            mgr = ((id (*)(id, SEL))objc_msgSend)(cls, @selector(sharedInstance));
        }
        if (!mgr) return NO;
        for (NSString *name in @[@"isAssociated", @"isWiFiAssociated",
                                  @"isWifiAssociated"]) {
            SEL sel = NSSelectorFromString(name);
            if ([mgr respondsToSelector:sel]) {
                return ((BOOL (*)(id, SEL))objc_msgSend)(mgr, sel);
            }
        }
        if ([mgr respondsToSelector:@selector(currentNetworkName)]) {
            id ssid = ((id (*)(id, SEL))objc_msgSend)(mgr,
                        @selector(currentNetworkName));
            return [ssid isKindOfClass:[NSString class]] && [ssid length] > 0;
        }
    } @catch (__unused NSException *e) {}
    return NO;
}

- (void)restoreDuoHiddenViews {
    for (UIView *view in [gRHDuoHiddenViews allObjects]) {
        view.alpha = 1;
    }
    [gRHDuoHiddenViews removeAllObjects];
}

- (void)duoRingTapped {
    if (!RHPrefs.shared.duoTapExpand) return;
    _duoExpanded = !_duoExpanded;
    [self updateDuoRing];
}

- (void)duoAnimTimerFired:(NSTimer *)timer {
    _duoView.flowPhase = fmod(CACurrentMediaTime() * 0.45, 1.0);
    [_duoView setNeedsDisplay];
    if (RHPrefs.shared.duoChargeAnim && _duoView.charging) {
        CGFloat phase = (CGFloat)(0.5 + 0.5 * sin(CACurrentMediaTime() * 3.2));
        CGFloat scale = 1.0 + phase * 0.07;
        _duoView.transform = CGAffineTransformMakeScale(scale, scale);
        _duoView.alpha = 0.78 + phase * 0.22;
    } else {
        _duoView.transform = CGAffineTransformIdentity;
        _duoView.alpha = 1.0;
    }
}

- (void)duoRingLongPressed:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    if (!RHBoolPref(@"duoLongPressCompat", NO)) return;
    _duoExpanded = !_duoExpanded;
    [self updateDuoRing];
}
- (BOOL)duoVpnActive {
    struct ifaddrs *list = NULL;
    if (getifaddrs(&list) != 0) return NO;
    BOOL found = NO;
    for (struct ifaddrs *it = list; it; it = it->ifa_next) {
        if (!it->ifa_name) continue;
        NSString *name = @(it->ifa_name);
        if ([name hasPrefix:@"utun"] || [name hasPrefix:@"ipsec"] ||
            [name hasPrefix:@"ppp"] || [name hasPrefix:@"tap"] ||
            [name hasPrefix:@"tun"]) { found = YES; break; }
    }
    if (list) freeifaddrs(list);
    return found;
}
- (NSDictionary *)duoPrefsSnapshot {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    for (NSString *k in @[@"duoRing", @"duoStyle", @"duoCombined", @"duoSize", @"duoOffsetX", @"duoOffsetY", @"duoOrbitScale", @"duoOrbitOffsetX", @"duoOrbitOffsetY", @"duoCapsuleScale", @"duoCapsuleWidthAdj", @"duoCapsuleHeightAdj", @"duoCapsuleOffsetX", @"duoCapsuleOffsetY", @"duoCapsuleSpacing", @"duoCapsuleHideOutline", @"duoCapsuleHideNetwork", @"duoPercent", @"duoPercentPos", @"duoTopPercentScale", @"duoChargeFlow", @"duoAlwaysFlow", @"duoFlowColorMode", @"duoChargeAnim", @"duoLongPressCompat", @"duoTapExpand", @"duoClockFormat", @"duoDateFormat", @"duoLunarDisplay", @"duoContentText", @"duoTextAlignment", @"duoTextXOffset", @"duoTextFontWeight", @"duoTextFontScale", @"duoTextAutoFit", @"duoTextInverted", @"duoBatteryTrackTransparent", @"duoCellularInactiveTransparent", @"duoWifiInactiveTransparent", @"duoOutlineWidth", @"duoCustomColors", @"duoColorAdaptive", @"duoSystemColorCharging", @"duoColor", @"duoChargeColor", @"duoLowColor", @"duoWifiColor", @"duoCellularColor", @"duoSim1Color", @"duoSim2Color", @"duoShowDots", @"duoShowWifi", @"duoShowNetwork", @"duoSignalSim", @"duoNetworkIconScale", @"duoWifiStroke", @"duoOrbitNetworkX", @"duoOrbitNetworkY", @"duoCapsuleNetworkX", @"duoCapsuleNetworkY", @"duoHideVpn", @"duoVpnIndicator", @"duoVpnColor", @"duoVpnReverse", @"duoVpnKeepCellular", @"duoNetworkUseVpnColor", @"duoHideHome", @"duoHideLock", @"duoHideControlCenter", @"duoShowLock", @"duoUnlockAnim", @"duoCcAnim", @"duoRevealMode", @"duoIslandAvoid", @"duoIslandOverflow", @"duoNarrowKeepIcons", @"duoWifiOverride", @"duoWifiOverrideValue", @"duoCellOverride", @"duoCellOverrideValue", @"duo5GAOverride"]) {
        id v = RHCopyPref(k);
        if (v) d[k] = v;
    }
    return d;
}
- (void)updateDuoRing {
    RHPrefs *p = RHPrefs.shared;
    if (!_duoWindow) return;
    if (!p.duoRing) {
        _duoWasEnabled = NO;
        _duoExpanded = NO;
        [_duoAnimTimer invalidate]; _duoAnimTimer = nil;
        _duoView.transform = CGAffineTransformIdentity;
        _duoView.alpha = 1.0;
        _duoWindow.hidden = YES;
        [self restoreDuoHiddenViews]; // native items back at once
        return;
    }
    [self installDuoHooks];
    if (!_duoWasEnabled) { _duoWasEnabled = YES; _duoLastScan = 0; }
    CFTimeInterval now = CACurrentMediaTime();
    // Re-scan status windows periodically while the ring is on:
    // seeds capture on enable and keeps both dual-SIM cellular
    // views (and battery/wifi) captured even if a layout hook was
    // missed or the status items were recreated. The scan walks
    // status-bar windows only and noteStatusItemView ignores
    // non-visible items for capture, so this stays cheap.
    if (now - _duoLastScan > 2.0) {
        _duoLastScan = now;
        [self scanStatusWindows];
    }
    // Status bar hidden (fullscreen video etc.): ring hides with it.
    BOOL statusVisible = YES;
    if (gRHDuoBatteryView) {
        statusVisible = RHViewSystemVisible(gRHDuoBatteryView) &&
                        gRHDuoBatteryView.window.alpha > 0.05;
        CGRect f = gRHDuoBatteryFrame;
        if (!CGRectIsEmpty(f) &&
            (f.origin.y < -20 ||
             f.origin.y > UIScreen.mainScreen.bounds.size.height)) {
            statusVisible = NO;
        }
    }
    NSDictionary *snap = [self duoPrefsSnapshot];
    _duoView.duoPrefs = snap;
    RHDisplayState dstate = [self currentDisplayState];
    BOOL hideHere = (dstate == RHDisplayStateHome &&
                     RHBoolPref(@"duoHideHome", NO)) ||
                    (dstate == RHDisplayStateLock &&
                     (RHBoolPref(@"duoHideLock", NO) ||
                      !RHBoolPref(@"duoShowLock", YES))) ||
                    (_coverVisible && !_coverIsLockSession &&
                     RHBoolPref(@"duoHideControlCenter", NO));
    if (hideHere) statusVisible = NO;
    BOOL wasVisible = _duoWasVisible;
    _duoWindow.hidden = !statusVisible;
    _duoWasVisible = statusVisible;
    if (!statusVisible) { _duoPrevState = dstate; return; }
    // Return/reveal animations on lock->home and CC->back transitions.
    BOOL returning = wasVisible == NO ||
        (_duoPrevState == RHDisplayStateLock && dstate != RHDisplayStateLock);
    if (returning && ((dstate != RHDisplayStateLock &&
                       RHBoolPref(@"duoUnlockAnim", YES)) ||
                      RHBoolPref(@"duoCcAnim", YES))) {
        NSInteger mode = (NSInteger)RHDoublePref(@"duoRevealMode", 0);
        _duoView.alpha = 0;
        _duoView.transform = mode == 1
            ? CGAffineTransformMakeScale(0.6, 0.6)
            : CGAffineTransformMakeTranslation(18, 0);
        [UIView animateWithDuration:0.38 delay:0
            usingSpringWithDamping:0.82 initialSpringVelocity:0.4
            options:UIViewAnimationOptionBeginFromCurrentState
            animations:^{
                self->_duoView.alpha = 1;
                self->_duoView.transform = CGAffineTransformIdentity;
            } completion:nil];
    }
    _duoPrevState = dstate;
    UIDevice *device = UIDevice.currentDevice;
    device.batteryMonitoringEnabled = YES;
    _duoView.batteryLevel = device.batteryLevel; // -1 unknown
    UIDeviceBatteryState state = device.batteryState;
    _duoView.charging = state == UIDeviceBatteryStateCharging ||
                        state == UIDeviceBatteryStateFull;
    _duoView.lowPower = NSProcessInfo.processInfo.lowPowerModeEnabled;
    _duoView.showPercent = p.duoPercent;
    _duoView.style = p.duoStyle;
    _duoView.combined = p.duoCombined;
    _duoView.capsuleSpacing = p.duoCapsuleSpacing;
    _duoView.showDots = p.duoShowDots;
    _duoView.showWifi = p.duoShowWifi;
    _duoView.showNetwork = p.duoShowNetwork;
    _duoView.expanded = _duoExpanded && p.duoTapExpand;
    _duoView.chargeColor = RHDuoNamedColor(p.duoChargeColor,
                                           UIColor.systemGreenColor);
    _duoView.lowColor = RHDuoNamedColor(p.duoLowColor,
                                        UIColor.systemRedColor);
    _duoWindow.tapEnabled = p.duoTapExpand;
    _duoView.userInteractionEnabled = p.duoTapExpand;
    _duoView.vpnActive = [self duoVpnActive];
    _duoView.cellularBars = gRHDuoCellularBars;
    _duoView.cellularBars2 = gRHDuoCellularBars2;
    NSInteger simSel = (NSInteger)RHDoublePref(@"duoSignalSim", 0);
    if (simSel == 1) _duoView.cellularBars2 = -1;
    else if (simSel == 2) {
        _duoView.cellularBars = gRHDuoCellularBars2;
        _duoView.cellularBars2 = -1;
    }
    if (RHBoolPref(@"duoCellOverride", NO)) {
        NSInteger v = (NSInteger)RHClamp(RHDoublePref(@"duoCellOverrideValue", 4), 0, 4);
        _duoView.cellularBars = v;
        if (simSel == 0 && gRHDuoCellularBars2 >= 0) _duoView.cellularBars2 = v;
    }
    if (gRHDuoWifiView) gRHDuoWifiPresent = RHViewSystemVisible(gRHDuoWifiView);
    if (gRHDuoCellularView && !RHViewSystemVisible(gRHDuoCellularView)) {
        gRHDuoCellularBars = -1; // e.g. airplane mode: hide dots
        _duoView.cellularBars = -1;
    }
    if (gRHDuoCellularView2 &&
        (!RHViewSystemVisible(gRHDuoCellularView2) ||
         gRHDuoCellularView2.window != gRHDuoCellularView.window)) {
        gRHDuoCellularBars2 = -1;
        _duoView.cellularBars2 = -1;
    }
    BOOL wifi = [self duoWifiAssociated];
    _duoView.wifiConnected = wifi;
    _duoView.wifiBars = wifi ? gRHDuoWifiBars : -1; // -1: symbol only
    if (wifi && RHBoolPref(@"duoWifiOverride", NO))
        _duoView.wifiBars = (NSInteger)RHClamp(RHDoublePref(@"duoWifiOverrideValue", 3), 0, 3);
    if (!wifi) gRHDuoWifiBars = -1; // no stale Wi-Fi strength after disconnect
    _duoView.networkLabel = gRHDuoNetworkLabel ?:
                            [self duoNetworkLabelFromTelephony];
    if (RHBoolPref(@"duo5GAOverride", NO) &&
        [_duoView.networkLabel hasPrefix:@"5G"])
        _duoView.networkLabel = @"5GA";
    if (![p.duoColor isEqualToString:@"system"]) {
        _duoView.foregroundColor =
            RHDuoNamedColor(p.duoColor, UIColor.whiteColor);
    } else if (gRHDuoForeground) {
        _duoView.foregroundColor = gRHDuoForeground;
    } else {
        UIUserInterfaceStyle style = _duoWindow.traitCollection.userInterfaceStyle;
        _duoView.foregroundColor = style == UIUserInterfaceStyleDark
            ? UIColor.whiteColor : UIColor.blackColor;
    }
    // Geometry: 34pt base ring (reference proportion), right edge aligned with the native
    // battery item when captured, else a fixed top-right fallback.
    CGRect screen = UIScreen.mainScreen.bounds;
    CGFloat styleScale = p.duoStyle == 1
        ? (CGFloat)RHDoublePref(@"duoCapsuleScale", 100)
        : (CGFloat)RHDoublePref(@"duoOrbitScale", 100);
    CGFloat D = 34.0 * (CGFloat)p.duoSize / 100.0 * styleScale / 100.0;
    if (_duoView.expanded) D *= 1.55; // tap-to-expand detail
    CGFloat ringW = p.duoStyle == 1 ? D * 1.9 : D;
    CGFloat ringH = p.duoStyle == 1 ? D * 0.66 : D;
    if (p.duoStyle == 1) {
        ringW = MAX(30, ringW + (CGFloat)RHDoublePref(@"duoCapsuleWidthAdj", 0));
        ringH = MAX(14, MIN(ringW, ringH +
            (CGFloat)RHDoublePref(@"duoCapsuleHeightAdj", 0)));
    }
    CGFloat styleOffX = p.duoStyle == 1
        ? (CGFloat)RHDoublePref(@"duoCapsuleOffsetX", 0)
        : (CGFloat)RHDoublePref(@"duoOrbitOffsetX", 0);
    CGFloat styleOffY = p.duoStyle == 1
        ? (CGFloat)RHDoublePref(@"duoCapsuleOffsetY", 0)
        : (CGFloat)RHDoublePref(@"duoOrbitOffsetY", 0);
    CGFloat centerX, centerY;
    CGRect bf = gRHDuoBatteryFrame;
    if (!CGRectIsEmpty(bf) && bf.origin.x > screen.size.width * 0.4) {
        // v1.3.9: align ring right edge with the rightmost native
        // item (battery is normally rightmost; fall back to it).
        CGFloat rightEdge = MAX(CGRectGetMaxX(bf), gRHDuoRightEdge);
        centerX = rightEdge - ringW / 2.0 + (CGFloat)p.duoOffsetX + styleOffX;
        centerY = CGRectGetMidY(bf) + (CGFloat)p.duoOffsetY + styleOffY;
    } else {
        centerX = screen.size.width - 16.0 - ringW / 2.0 + (CGFloat)p.duoOffsetX + styleOffX;
        centerY = (screen.size.width > screen.size.height ? 20.0 : 30.0) +
                  (CGFloat)p.duoOffsetY + styleOffY;
    }
    if (RHBoolPref(@"duoIslandAvoid", YES)) {
        CGRect island = [self dynamicIslandRect];
        CGRect proposed = CGRectMake(centerX - ringW / 2, centerY - ringH / 2,
                                     ringW, ringH);
        if (!CGRectIsNull(island) && CGRectIntersectsRect(proposed, island)) {
            NSInteger overflow = (NSInteger)RHDoublePref(@"duoIslandOverflow", 0);
            if (overflow == 0) {
                _duoWindow.hidden = YES;
                _duoWasVisible = NO;
                return;
            }
            // Narrow: shrink width to fit right of the island.
            CGFloat avail = screen.size.width - CGRectGetMaxX(island) - 12;
            CGFloat minW = RHBoolPref(@"duoNarrowKeepIcons", YES) ? D * 0.9 : D * 0.55;
            if (avail < minW) {
                _duoWindow.hidden = YES;
                _duoWasVisible = NO;
                return;
            }
            ringW = MIN(ringW, avail);
            centerX = CGRectGetMaxX(island) + 6 + ringW / 2;
        }
    }
    centerX = RHClamp(centerX, ringW / 2.0, screen.size.width - ringW / 2.0);
    centerY = RHClamp(centerY, ringH / 2.0, screen.size.height - ringH / 2.0);
    _duoWindow.frame = screen;
    _duoView.frame = CGRectMake(centerX - ringW / 2.0,
                                centerY - ringH / 2.0, ringW, ringH);
    [_duoView setNeedsDisplay];
    // Charge breathing animation timer (only while charging).
    BOOL wantAnim = statusVisible &&
        ((p.duoChargeAnim && _duoView.charging) ||
         (RHBoolPref(@"duoChargeFlow", YES) && _duoView.charging) ||
         RHBoolPref(@"duoAlwaysFlow", NO) ||
         (p.duoStyle == 1 &&
          [RHStringPref(@"duoContentText", @"") length] > 0));
    if (wantAnim && !_duoAnimTimer) {
        _duoAnimTimer = [NSTimer scheduledTimerWithTimeInterval:0.05
            target:self selector:@selector(duoAnimTimerFired:)
            userInfo:nil repeats:YES];
    } else if (!wantAnim && _duoAnimTimer) {
        [_duoAnimTimer invalidate];
        _duoAnimTimer = nil;
        _duoView.transform = CGAffineTransformIdentity;
        _duoView.alpha = 1.0;
    }
}

- (void)applyPrefs {
    RHPrefs *p = RHPrefs.shared;
    CGRect screen = UIScreen.mainScreen.bounds;
    CGFloat w = MIN((CGFloat)p.width, screen.size.width);
    CGFloat h = (CGFloat)p.height;
    CGFloat cx = screen.size.width * (CGFloat)p.posX / 100.0;
    CGFloat cy = screen.size.height * (CGFloat)p.posY / 100.0;
    _baseFrame = CGRectMake(cx - w / 2, cy - h / 2, w, h);
    _view.frame = CGRectOffset(_baseFrame, _islandOffsetX, 0);
    _view.style = p.style;
    _view.mirror = p.mirror;
    _view.rainbow = [p.color isEqualToString:@"rainbow"];
    _view.gradient = p.gradient && !_view.rainbow;
    _view.alpha = (CGFloat)p.opacity / 100.0;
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
    _window.rootViewController.view.userInteractionEnabled = YES;
    _view.userInteractionEnabled = YES;
    _window.dragEnabled = p.enabled;
    [self applyAdaptiveAppearance];
    [self updateVisibility];
    [self updateRealAudioPlayback];
    [self updateIslandAvoidanceAnimated:YES];
    [self updateDuoRing];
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
    BOOL shouldShow = p.enabled && inScope &&
                      (_provider.playing || p.showWhenPaused);
    _window.hidden = !shouldShow;
    _link.paused = !shouldShow;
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
    // Simulation keeps animating underneath the real-audio view, so
    // a blank real view can never freeze the overlay.
    _view.levels = [_provider levelsForCount:p.bars time:link.timestamp
                                 sensitivity:p.sensitivity];
    if (!_provider.playing && p.showWhenPaused) {
        NSMutableArray *wave = [NSMutableArray array];
        for (NSInteger i = 0; i < p.bars; i++) {
            double v = 0.10 + 0.06 * sin(link.timestamp * 2.0 + i * 0.55);
            [wave addObject:@(v)];
        }
        _view.levels = wave;
    }
    _view.huePhase = fmod(link.timestamp * 0.05, 1.0);
    _view.primaryColor = [self resolvedColor];
    _view.secondaryColor = [UIColor colorWithRed:p.color2R / 255.0 green:p.color2G / 255.0
                                            blue:p.color2B / 255.0 alpha:1];
    [_view setNeedsDisplay];
    if (link.timestamp - _lastIslandCheck > 0.06) {
        _lastIslandCheck = link.timestamp;
        [self updateIslandAvoidanceAnimated:YES];
    }
    static CFTimeInterval lastCheck;
    if (link.timestamp - lastCheck > 0.5) {
        lastCheck = link.timestamp;
        [self updateVisibility];
        [self updateRealAudioPlayback];
        [self checkRealAudioMotion];
    }
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    if (!RHPrefs.shared.enabled) return;
    if (pan.state == UIGestureRecognizerStateBegan) {
        _dragging = YES; // avoidance pauses while dragging
        [_view.layer removeAllAnimations];
    }
    CGPoint translation = [pan translationInView:_window];
    _view.center = CGPointMake(_view.center.x + translation.x,
                               _view.center.y + translation.y);
    [pan setTranslation:CGPointZero inView:_window];
    if (pan.state == UIGestureRecognizerStateEnded ||
        pan.state == UIGestureRecognizerStateCancelled) {
        _dragging = NO;
        CGRect screen = UIScreen.mainScreen.bounds;
        // Save the baseline position: subtract the temporary
        // horizontal avoidance offset so repeated drags cannot
        // drift sideways.
        double x = (_view.center.x - _islandOffsetX) / screen.size.width * 100.0;
        double y = _view.center.y / screen.size.height * 100.0;
        [RHPrefs.shared writePosX:x posY:y];
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            (__bridge CFStringRef)kRHReloadNotification, NULL, NULL, YES);
        _bgSampleTime = 0; // resample background at the new position
        [self applyPrefs];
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
