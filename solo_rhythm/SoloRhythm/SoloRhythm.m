// SoloRhythm — music rhythm (spectrum-style) visualizer overlay for Solo.
// v1: simulated spectrum animation driven by MediaRemote playback state.
// The level provider is intentionally isolated (SXRhythmLevelProvider) so a
// real audio source (libmitsuha6 / AudioSnapshotServer2) can replace the
// simulated levels later without touching rendering or preferences.
//
// Settings live in the Solo prefs domain (com.oakstheawesome.solo) and are
// reloaded live via the Darwin notification com.oakstheawesome.solo/ReloadPrefs.

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <dlfcn.h>
#import <math.h>
#import <stdlib.h>

static NSString *const kSXPrefsDomain = @"com.oakstheawesome.solo";
static NSString *const kSXReloadNotification = @"com.oakstheawesome.solo/ReloadPrefs";

// ---------------------------------------------------------------------------
// Preferences
// ---------------------------------------------------------------------------

@interface SXRhythmPrefs : NSObject
@property (nonatomic) BOOL enabled;
@property (nonatomic) NSInteger style;        // 0 bars, 1 wave, 2 dots
@property (nonatomic) double posX;            // 0-100, center, % of screen width
@property (nonatomic) double posY;            // 0-100, center, % of screen height
@property (nonatomic) double width;           // pt
@property (nonatomic) double height;          // pt
@property (nonatomic) NSInteger bars;         // 8-64
@property (nonatomic, copy) NSString *color;  // preset name or @"custom"/@"artwork"
@property (nonatomic) double colorR;          // 0-255
@property (nonatomic) double colorG;
@property (nonatomic) double colorB;
@property (nonatomic) double opacity;         // 10-100
@property (nonatomic) double sensitivity;     // 10-200
@property (nonatomic) BOOL mirror;
@property (nonatomic) BOOL showWhenPaused;
@property (nonatomic) BOOL draggable;
+ (instancetype)shared;
- (void)reload;
- (void)writePosX:(double)x posY:(double)y;
@end

static id SXCopyPref(NSString *key) {
    return CFBridgingRelease(CFPreferencesCopyAppValue((__bridge CFStringRef)key,
                                                        (__bridge CFStringRef)kSXPrefsDomain));
}
static double SXDoublePref(NSString *key, double fallback) {
    id v = SXCopyPref(key);
    return [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : fallback;
}
static BOOL SXBoolPref(NSString *key, BOOL fallback) {
    id v = SXCopyPref(key);
    return v ? [v boolValue] : fallback;
}
static double SXClamp(double v, double lo, double hi) { return MIN(MAX(v, lo), hi); }

@implementation SXRhythmPrefs
+ (instancetype)shared {
    static SXRhythmPrefs *p;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ p = [SXRhythmPrefs new]; });
    return p;
}
- (void)reload {
    CFPreferencesAppSynchronize((__bridge CFStringRef)kSXPrefsDomain);
    _enabled        = SXBoolPref(@"sxRhythmEnabled", YES);
    _style          = (NSInteger)SXClamp(SXDoublePref(@"sxRhythmStyle", 0), 0, 2);
    _posX           = SXClamp(SXDoublePref(@"sxRhythmPosX", 50), 0, 100);
    _posY           = SXClamp(SXDoublePref(@"sxRhythmPosY", 82), 0, 100);
    _width          = SXClamp(SXDoublePref(@"sxRhythmWidth", 320), 50, 430);
    _height         = SXClamp(SXDoublePref(@"sxRhythmHeight", 64), 20, 200);
    _bars           = (NSInteger)SXClamp(SXDoublePref(@"sxRhythmBars", 32), 8, 64);
    id color        = SXCopyPref(@"sxRhythmColor");
    _color          = [color isKindOfClass:[NSString class]] ? color : @"artwork";
    _colorR         = SXClamp(SXDoublePref(@"sxRhythmColorR", 255), 0, 255);
    _colorG         = SXClamp(SXDoublePref(@"sxRhythmColorG", 255), 0, 255);
    _colorB         = SXClamp(SXDoublePref(@"sxRhythmColorB", 255), 0, 255);
    _opacity        = SXClamp(SXDoublePref(@"sxRhythmOpacity", 90), 10, 100);
    _sensitivity    = SXClamp(SXDoublePref(@"sxRhythmSensitivity", 100), 10, 200);
    _mirror         = SXBoolPref(@"sxRhythmMirror", YES);
    _showWhenPaused = SXBoolPref(@"sxRhythmShowWhenPaused", NO);
    _draggable      = SXBoolPref(@"sxRhythmDraggable", NO);
}
- (void)writePosX:(double)x posY:(double)y {
    _posX = SXClamp(x, 0, 100);
    _posY = SXClamp(y, 0, 100);
    CFPreferencesSetAppValue(CFSTR("sxRhythmPosX"), (__bridge CFNumberRef)@(_posX),
                             (__bridge CFStringRef)kSXPrefsDomain);
    CFPreferencesSetAppValue(CFSTR("sxRhythmPosY"), (__bridge CFNumberRef)@(_posY),
                             (__bridge CFStringRef)kSXPrefsDomain);
    CFPreferencesAppSynchronize((__bridge CFStringRef)kSXPrefsDomain);
}
@end

// ---------------------------------------------------------------------------
// Level provider (simulated in v1; swap for real audio data later)
// ---------------------------------------------------------------------------

@interface SXRhythmLevelProvider : NSObject
@property (nonatomic) BOOL playing;
- (NSArray<NSNumber *> *)levelsForCount:(NSInteger)count time:(CFTimeInterval)t
                            sensitivity:(double)sensitivity;
@end

@implementation SXRhythmLevelProvider {
    NSMutableArray<NSNumber *> *_smoothed;
    NSMutableArray<NSNumber *> *_seeds;
    double _beatPhase;
}
- (instancetype)init {
    if ((self = [super init])) {
        _smoothed = [NSMutableArray array];
        _seeds = [NSMutableArray array];
        for (int i = 0; i < 64; i++) {
            [_smoothed addObject:@0];
            [_seeds addObject:@((double)arc4random_uniform(1000) / 1000.0)];
        }
    }
    return self;
}
- (NSArray<NSNumber *> *)levelsForCount:(NSInteger)count time:(CFTimeInterval)t
                            sensitivity:(double)sensitivity {
    // Beat envelope: ~2.1 Hz pulse with exponential decay, like a kick drum.
    double beatT = fmod(t * 2.1, 1.0);
    double envelope = exp(-beatT * 4.5) * 0.75 + 0.25;
    double scale = sensitivity / 100.0;
    NSMutableArray<NSNumber *> *out = [NSMutableArray arrayWithCapacity:count];
    for (NSInteger i = 0; i < count; i++) {
        double frac = count > 1 ? (double)i / (double)(count - 1) : 0;
        // Low frequencies stronger, highs weaker, like real music spectra.
        double shape = 1.0 - frac * 0.55;
        double seed = _seeds[i % 64].doubleValue;
        double wave = 0.5 + 0.5 * sin(t * (3.0 + seed * 7.0) + seed * 40.0 + frac * 9.0);
        double wave2 = 0.5 + 0.5 * sin(t * (11.0 + seed * 13.0) + frac * 22.0);
        double target = self.playing
            ? SXClamp((0.18 + 0.82 * wave * wave2) * envelope * shape * scale, 0.02, 1.0)
            : 0.0;
        double cur = _smoothed[i % 64].doubleValue;
        // Fast attack, slower release.
        double coeff = target > cur ? 0.55 : 0.18;
        cur += (target - cur) * coeff;
        _smoothed[i % 64] = @(cur);
        [out addObject:@(cur)];
    }
    return out;
}
@end

// ---------------------------------------------------------------------------
// Rendering view
// ---------------------------------------------------------------------------

@interface SXRhythmView : UIView
@property (nonatomic, strong) NSArray<NSNumber *> *levels;
@property (nonatomic, strong) UIColor *barColor;
@property (nonatomic) NSInteger style;
@property (nonatomic) BOOL mirror;
@end

@implementation SXRhythmView
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        _barColor = UIColor.whiteColor;
        _levels = @[];
    }
    return self;
}
- (double)levelAt:(NSInteger)i count:(NSInteger)count {
    NSInteger idx = i;
    if (self.mirror && count > 1) {
        // Symmetric around the center.
        NSInteger half = (count + 1) / 2;
        idx = i < half ? i : (count - 1 - i);
        // Map half-range back onto the full level array for a fuller shape.
        idx = (NSInteger)llround((double)idx / MAX(1, half - 1) * (count - 1));
    }
    idx = MIN(MAX(idx, 0), (NSInteger)self.levels.count - 1);
    return self.levels.count ? self.levels[idx].doubleValue : 0;
}
- (void)drawRect:(CGRect)rect {
    NSInteger count = (NSInteger)self.levels.count;
    if (count == 0) return;
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGFloat w = rect.size.width, h = rect.size.height;
    [self.barColor setFill];
    [self.barColor setStroke];

    if (self.style == 1) { // wave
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
        CGContextSetAlpha(ctx, 0.85);
        [path fill];
        return;
    }

    CGFloat slot = w / count;
    for (NSInteger i = 0; i < count; i++) {
        double level = [self levelAt:i count:count];
        CGFloat cx = slot * i + slot / 2;
        if (self.style == 2) { // dots
            CGFloat r = MAX(1.5, slot * 0.32 * (0.35 + 0.65 * level));
            CGFloat cy = h - (CGFloat)level * (h - r * 2) - r;
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(cx - r, cy - r, r * 2, r * 2)] fill];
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
// Overlay controller
// ---------------------------------------------------------------------------

@interface SXRhythmController : NSObject
+ (instancetype)shared;
- (void)start;
@end

// MediaRemote (private, dlopen'd like Solo does)
typedef void (*SXMRRegisterFn)(dispatch_queue_t);
typedef void (*SXMRGetInfoFn)(dispatch_queue_t, void (^)(CFDictionaryRef));
static SXMRGetInfoFn gMRGetInfo;
static NSString *gMRKeyPlaybackRate;
static NSString *gMRKeyArtworkData;
static NSString *gMRKeyTitle;

static NSString *SXMRStringConstant(void *handle, const char *name, NSString *fallback) {
    CFStringRef *ptr = (CFStringRef *)dlsym(handle, name);
    if (ptr && *ptr) return (__bridge NSString *)*ptr;
    return fallback;
}

@implementation SXRhythmController {
    UIWindow *_window;
    SXRhythmView *_view;
    CADisplayLink *_link;
    SXRhythmLevelProvider *_provider;
    UIColor *_artworkColor;
    NSString *_artworkTitle;
    NSTimer *_pollTimer;
    BOOL _springBoardActive;
}
+ (instancetype)shared {
    static SXRhythmController *c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ c = [SXRhythmController new]; });
    return c;
}

- (void)start {
    _provider = [SXRhythmLevelProvider new];
    _springBoardActive = YES;
    [[SXRhythmPrefs shared] reload];
    [self setupMediaRemote];
    [self setupWindow];

    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(), (__bridge const void *)self,
        SXReloadPrefsCallback, (__bridge CFStringRef)kSXReloadNotification,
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
    [self pollNowPlaying];
    [self applyPrefs];
}

static void SXReloadPrefsCallback(CFNotificationCenterRef center, void *observer,
                                  CFStringRef name, const void *object,
                                  CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[SXRhythmPrefs shared] reload];
        [[SXRhythmController shared] applyPrefs];
    });
}

- (void)setupMediaRemote {
    void *handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote",
                          RTLD_LAZY);
    if (!handle) return;
    SXMRRegisterFn reg = (SXMRRegisterFn)dlsym(handle, "MRMediaRemoteRegisterForNowPlayingNotifications");
    gMRGetInfo = (SXMRGetInfoFn)dlsym(handle, "MRMediaRemoteGetNowPlayingInfo");
    gMRKeyPlaybackRate = SXMRStringConstant(handle, "kMRMediaRemoteNowPlayingInfoPlaybackRate",
                                            @"kMRMediaRemoteNowPlayingInfoPlaybackRate");
    gMRKeyArtworkData = SXMRStringConstant(handle, "kMRMediaRemoteNowPlayingInfoArtworkData",
                                           @"kMRMediaRemoteNowPlayingInfoArtworkData");
    gMRKeyTitle = SXMRStringConstant(handle, "kMRMediaRemoteNowPlayingInfoTitle",
                                     @"kMRMediaRemoteNowPlayingInfoTitle");
    if (reg) reg(dispatch_get_main_queue());
    NSString *infoChanged = SXMRStringConstant(handle, "kMRMediaRemoteNowPlayingInfoDidChangeNotification",
                                               @"kMRMediaRemoteNowPlayingInfoDidChangeNotification");
    NSString *playingChanged = SXMRStringConstant(handle, "kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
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
    // Lift very dark artwork colors so the rhythm stays visible.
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
    _window = scene ? [[UIWindow alloc] initWithWindowScene:scene]
                    : [[UIWindow alloc] initWithFrame:screen];
    _window.frame = screen;
    _window.windowLevel = UIWindowLevelStatusBar + 9000;
    _window.backgroundColor = UIColor.clearColor;
    _window.userInteractionEnabled = NO;

    UIViewController *vc = [UIViewController new];
    vc.view.backgroundColor = UIColor.clearColor;
    vc.view.userInteractionEnabled = NO;
    _window.rootViewController = vc;

    _view = [[SXRhythmView alloc] initWithFrame:CGRectZero];
    [vc.view addSubview:_view];

    UIPanGestureRecognizer *pan =
        [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    [_view addGestureRecognizer:pan];

    _window.hidden = NO;
}

- (UIColor *)resolvedColor {
    SXRhythmPrefs *p = SXRhythmPrefs.shared;
    if ([p.color isEqualToString:@"custom"]) {
        return [UIColor colorWithRed:p.colorR / 255.0 green:p.colorG / 255.0
                                blue:p.colorB / 255.0 alpha:1];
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

- (void)applyPrefs {
    SXRhythmPrefs *p = SXRhythmPrefs.shared;
    CGRect screen = UIScreen.mainScreen.bounds;
    CGFloat w = MIN((CGFloat)p.width, screen.size.width);
    CGFloat h = (CGFloat)p.height;
    CGFloat cx = screen.size.width * (CGFloat)p.posX / 100.0;
    CGFloat cy = screen.size.height * (CGFloat)p.posY / 100.0;
    _view.frame = CGRectMake(cx - w / 2, cy - h / 2, w, h);
    _view.style = p.style;
    _view.mirror = p.mirror;
    _view.alpha = (CGFloat)p.opacity / 100.0;
    _window.userInteractionEnabled = p.draggable;
    _window.rootViewController.view.userInteractionEnabled = p.draggable;
    _view.userInteractionEnabled = p.draggable;
    [self updateVisibility];
}

- (void)updateVisibility {
    SXRhythmPrefs *p = SXRhythmPrefs.shared;
    BOOL shouldShow = p.enabled && _springBoardActive &&
                      (_provider.playing || p.showWhenPaused || p.draggable);
    _window.hidden = !shouldShow;
    _link.paused = !shouldShow;
}

- (void)appWillResignActive { _springBoardActive = NO; [self updateVisibility]; }
- (void)appDidBecomeActive {
    _springBoardActive = YES;
    [self pollNowPlaying];
    [self updateVisibility];
}

- (void)tick:(CADisplayLink *)link {
    SXRhythmPrefs *p = SXRhythmPrefs.shared;
    _view.levels = [_provider levelsForCount:p.bars time:link.timestamp
                                 sensitivity:p.sensitivity];
    if (!_provider.playing && p.showWhenPaused) {
        // Provider returns ~0 when paused; synthesize a small idle wave.
        NSMutableArray *wave = [NSMutableArray array];
        for (NSInteger i = 0; i < p.bars; i++) {
            double v = 0.10 + 0.06 * sin(link.timestamp * 2.0 + i * 0.55);
            [wave addObject:@(v)];
        }
        _view.levels = wave;
    }
    _view.barColor = [self resolvedColor];
    [_view setNeedsDisplay];
    // Playback state may change between polls; keep visibility fresh.
    static CFTimeInterval lastCheck;
    if (link.timestamp - lastCheck > 0.5) {
        lastCheck = link.timestamp;
        [self updateVisibility];
    }
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    if (!SXRhythmPrefs.shared.draggable) return;
    CGPoint translation = [pan translationInView:_window];
    _view.center = CGPointMake(_view.center.x + translation.x,
                               _view.center.y + translation.y);
    [pan setTranslation:CGPointZero inView:_window];
    if (pan.state == UIGestureRecognizerStateEnded ||
        pan.state == UIGestureRecognizerStateCancelled) {
        CGRect screen = UIScreen.mainScreen.bounds;
        double x = _view.center.x / screen.size.width * 100.0;
        double y = _view.center.y / screen.size.height * 100.0;
        [SXRhythmPrefs.shared writePosX:x posY:y];
        [self applyPrefs];
    }
}
@end

// ---------------------------------------------------------------------------
// Entry point
// ---------------------------------------------------------------------------

__attribute__((constructor))
static void SXRhythmInit(void) {
    @autoreleasepool {
        NSString *bundleID = NSBundle.mainBundle.bundleIdentifier;
        if (![bundleID isEqualToString:@"com.apple.springboard"]) return;
        // Give SpringBoard time to finish launching before adding a window.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            [[SXRhythmController shared] start];
        });
    }
}
