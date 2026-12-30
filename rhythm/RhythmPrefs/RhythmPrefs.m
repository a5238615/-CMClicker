// RhythmPrefs — PreferenceBundle for Rhythm (com.suifeng.rhythm).
//
// v1.0.1 fix for the blank settings page: v1.0.0 registered the
// PSListController subclass dynamically and -specifiers only cached the
// loaded array in an associated object. The Preferences framework reads
// its own _specifiers ivar in several places, so the table rendered empty
// even though -specifiers returned the right array.
//
// Now: when the SDK ships the private Preferences framework (build.sh
// checks and defines RH_LINK_PREFERENCES=1), this is a real
// PSListController subclass using the standard Theos pattern — load
// Root.plist once and store it through the framework's own
// setSpecifiers: so _specifiers is populated. If the SDK has no
// Preferences framework, the dynamic-registration fallback does the same
// thing explicitly: setSpecifiers: first, then object_setIvar on the
// _specifiers ivar found by walking the superclass chain, verified after.

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <spawn.h>
#import <stdlib.h>

static NSString *const kRHPrefsDomain = @"com.suifeng.rhythm";
static NSString *const kRHReloadNotification = @"com.suifeng.rhythm/ReloadPrefs";

static void RHPostReload(void) {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kRHReloadNotification,
                                         NULL, NULL, YES);
}

// Restart SpringBoard (best effort; PATH lookup finds killall in the
// jailbreak root without hardcoding its location).
static void RHRespring(UIViewController *controller) {
    pid_t pid;
    const char *argv[] = {"killall", "-9", "SpringBoard", NULL};
    int rc = posix_spawnp(&pid, "killall", NULL, NULL, (char *const *)argv, NULL);
    if (rc != 0) {
        UIAlertController *alert =
            [UIAlertController alertControllerWithTitle:@"注销失败"
                                                message:@"请手动注销（Respring）使设置生效。"
                                         preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"好"
                                                  style:UIAlertActionStyleDefault
                                                handler:nil]];
        [controller presentViewController:alert animated:YES completion:nil];
    }
}

// Clear every key in our prefs domain (defaults from Root.plist apply again).
static void RHResetPrefsValues(void) {
    NSArray<NSString *> *keys = @[
        @"enabled", @"style", @"posX", @"posY", @"width", @"height", @"bars",
        @"color", @"colorR", @"colorG", @"colorB",
        @"gradient", @"color2R", @"color2G", @"color2B",
        @"opacity", @"sensitivity", @"mirror", @"showWhenPaused",
        @"draggable", @"displayScope",
    ];
    for (NSString *key in keys) {
        CFPreferencesSetAppValue((__bridge CFStringRef)key, NULL,
                                 (__bridge CFStringRef)kRHPrefsDomain);
    }
    CFPreferencesAppSynchronize((__bridge CFStringRef)kRHPrefsDomain);
    RHPostReload();
}

#if RH_LINK_PREFERENCES

// Private Preferences framework (declared here, linked by build.sh).
@interface PSListController : UIViewController
@property (nonatomic, retain) NSMutableArray *specifiers;
- (NSMutableArray *)loadSpecifiersFromPlistName:(NSString *)name target:(id)target;
- (void)reloadSpecifiers;
@end

@interface RhythmPrefsController : PSListController
@end

@implementation RhythmPrefsController

- (NSMutableArray *)specifiers {
    // [super specifiers] reads the framework's _specifiers ivar; storing
    // through setSpecifiers: writes it. (self.specifiers here would recurse
    // into this override.)
    NSMutableArray *specs = [super specifiers];
    if (!specs) {
        specs = [self loadSpecifiersFromPlistName:@"Root" target:self];
        if (specs) {
            [self setSpecifiers:specs];
        }
    }
    return specs ?: [NSMutableArray array];
}

- (void)respring {
    RHRespring(self);
}

- (void)resetDefaults {
    RHResetPrefsValues();
    [self setSpecifiers:nil];
    [self reloadSpecifiers];
}

@end

#else // !RH_LINK_PREFERENCES — dynamic registration fallback

static const void *kRHSpecCacheKey = &kRHSpecCacheKey;

// Find PSListController's _specifiers ivar by walking the superclass chain.
static Ivar RHSpecifiersIvar(Class cls) {
    for (Class c = cls; c; c = class_getSuperclass(c)) {
        Ivar ivar = class_getInstanceVariable(c, "_specifiers");
        if (ivar) return ivar;
    }
    return NULL;
}

static id RHStoredSpecifiers(id self) {
    Ivar ivar = RHSpecifiersIvar(object_getClass(self));
    if (ivar) {
        id stored = object_getIvar(self, ivar);
        if (stored) return stored;
    }
    return objc_getAssociatedObject(self, kRHSpecCacheKey);
}

// Store specifiers where the Preferences framework actually looks:
// setSpecifiers: first, then force the _specifiers ivar if it still does
// not hold the array. The associated object keeps a strong reference as
// a backstop either way.
static void RHStoreSpecifiers(id self, id specs) {
    SEL setSel = NSSelectorFromString(@"setSpecifiers:");
    if ([self respondsToSelector:setSel]) {
        ((void (*)(id, SEL, id))objc_msgSend)(self, setSel, specs);
    }
    Ivar ivar = RHSpecifiersIvar(object_getClass(self));
    if (ivar && object_getIvar(self, ivar) != specs) {
        object_setIvar(self, ivar, specs);
    }
    objc_setAssociatedObject(self, kRHSpecCacheKey, specs,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static id RHSpecifiers(id self, SEL _cmd) {
    id stored = RHStoredSpecifiers(self);
    if (stored) return stored;
    SEL loadSel = NSSelectorFromString(@"loadSpecifiersFromPlistName:target:");
    id specs = nil;
    if ([self respondsToSelector:loadSel]) {
        specs = ((id (*)(id, SEL, id, id))objc_msgSend)(self, loadSel, @"Root", self);
    }
    if (specs) RHStoreSpecifiers(self, specs);
    return specs ?: @[];
}

static void RHRespringAction(id self, SEL _cmd) {
    RHRespring((UIViewController *)self);
}

static void RHResetDefaults(id self, SEL _cmd) {
    RHResetPrefsValues();
    RHStoreSpecifiers(self, nil);
    SEL reloadSel = NSSelectorFromString(@"reloadSpecifiers");
    if ([self respondsToSelector:reloadSel]) {
        ((void (*)(id, SEL))objc_msgSend)(self, reloadSel);
    }
}

__attribute__((constructor))
static void RHRegisterPrefsController(void) {
    @autoreleasepool {
        if (objc_getClass("RhythmPrefsController")) return;
        Class parent = objc_getClass("PSListController");
        if (!parent) return;
        Class cls = objc_allocateClassPair(parent, "RhythmPrefsController", 0);
        if (!cls) return;
        class_addMethod(cls, NSSelectorFromString(@"specifiers"),
                        (IMP)RHSpecifiers, "@@:");
        class_addMethod(cls, NSSelectorFromString(@"respring"),
                        (IMP)RHRespringAction, "v@:");
        class_addMethod(cls, NSSelectorFromString(@"resetDefaults"),
                        (IMP)RHResetDefaults, "v@:");
        objc_registerClassPair(cls);
    }
}

#endif // RH_LINK_PREFERENCES
