// RhythmPrefs — PreferenceBundle for Rhythm (com.suifeng.rhythm).
// The Preferences private framework is not in the public SDK, so the
// PSListController subclass is registered dynamically at bundle load time
// instead of linking the private framework. The bundle's NSPrincipalClass
// is RhythmPrefsController, created below before Preferences looks it up.

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <spawn.h>
#import <stdlib.h>

static NSString *const kRHPrefsDomain = @"com.suifeng.rhythm";
static NSString *const kRHReloadNotification = @"com.suifeng.rhythm/ReloadPrefs";
static const void *kRHSpecCacheKey = &kRHSpecCacheKey;

static void RHPostReload(void) {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kRHReloadNotification,
                                         NULL, NULL, YES);
}

// -specifiers : load Root.plist via PSListController, cached in associated object.
static id RHSpecifiers(id self, SEL _cmd) {
    id cached = objc_getAssociatedObject(self, kRHSpecCacheKey);
    if (cached) return cached;
    SEL loadSel = NSSelectorFromString(@"loadSpecifiersFromPlistName:target:");
    id specs = nil;
    if ([self respondsToSelector:loadSel]) {
        specs = ((id (*)(id, SEL, id, id))objc_msgSend)(self, loadSel, @"Root", self);
    }
    if (specs) objc_setAssociatedObject(self, kRHSpecCacheKey, specs, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return specs ?: @[];
}

// -respring : restart SpringBoard (best effort; PATH lookup finds killall
// in the jailbreak root without hardcoding its location).
static void RHRespring(id self, SEL _cmd) {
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
        [(UIViewController *)self presentViewController:alert animated:YES completion:nil];
    }
}

// -resetDefaults : clear every key in our prefs domain, then refresh UI.
static void RHResetDefaults(id self, SEL _cmd) {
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
    objc_setAssociatedObject(self, kRHSpecCacheKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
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
                        (IMP)RHRespring, "v@:");
        class_addMethod(cls, NSSelectorFromString(@"resetDefaults"),
                        (IMP)RHResetDefaults, "v@:");
        objc_registerClassPair(cls);
    }
}
