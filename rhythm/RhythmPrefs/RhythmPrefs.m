// RhythmPrefs — PreferenceBundle for Rhythm (com.suifeng.rhythm).
//
// v1.0.3: settings-page evolution on device —
//   1.0.0 dynamic PSListController subclass: blank page.
//   1.0.1 real PSListController subclass + specifiers: still blank.
//   1.0.2 plain UIViewController + code-drawn UI: CRASH on entry,
//         most likely PreferenceLoader/Preferences sending
//         PSViewController/PSListController-only messages
//         (setSpecifier:, setParentController:, ...) that a plain
//         UIViewController does not respond to.
//   1.0.3 combines both lessons: RhythmPrefsController is again a
//         PSListController subclass (so every framework message is
//         answered), -specifiers returns a stored empty array and
//         Root.plist is never loaded, and the code-drawn settings UI
//         from 1.0.2 runs on the controller's own table view via a
//         separate logic object as data source/delegate (with the
//         controller also overriding the data-source methods and
//         forwarding to the same logic, in case the framework
//         resets the table's data source to the controller).
//         Rows mirror Root.plist (kept in the bundle as a fallback
//         reference only; the UI never reads it).
//   * Preferences are read/written via CFPreferences in the
//     com.suifeng.rhythm domain; every change synchronizes and posts
//     the Darwin notification com.suifeng.rhythm/ReloadPrefs so the
//     tweak applies it immediately.

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <spawn.h>
#import <stdlib.h>
#import <math.h>

static NSString *const kRHPrefsDomain = @"com.suifeng.rhythm";
static NSString *const kRHReloadNotification = @"com.suifeng.rhythm/ReloadPrefs";

// ---------------------------------------------------------------------------
// Preference access
// ---------------------------------------------------------------------------

static id RHCopyPref(NSString *key) {
    return CFBridgingRelease(CFPreferencesCopyAppValue(
        (__bridge CFStringRef)key, (__bridge CFStringRef)kRHPrefsDomain));
}

static BOOL RHBoolPref(NSString *key, BOOL fallback) {
    id v = RHCopyPref(key);
    return [v respondsToSelector:@selector(boolValue)] ? [v boolValue] : fallback;
}

static double RHDoublePref(NSString *key, double fallback) {
    id v = RHCopyPref(key);
    return [v respondsToSelector:@selector(doubleValue)] ? [v doubleValue] : fallback;
}

static NSString *RHStringPref(NSString *key, NSString *fallback) {
    id v = RHCopyPref(key);
    return [v isKindOfClass:[NSString class]] ? v : fallback;
}

static void RHWritePref(NSString *key, id value) {
    if (!key.length || !value) return;
    if (![value isKindOfClass:[NSNumber class]] &&
        ![value isKindOfClass:[NSString class]]) return;
    CFPreferencesSetAppValue((__bridge CFStringRef)key,
                             (__bridge CFPropertyListRef)value,
                             (__bridge CFStringRef)kRHPrefsDomain);
    CFPreferencesAppSynchronize((__bridge CFStringRef)kRHPrefsDomain);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kRHReloadNotification,
                                         NULL, NULL, YES);
}

static NSArray<NSString *> *RHAllKeys(void) {
    return @[
        @"enabled", @"style", @"posX", @"posY", @"width", @"height", @"bars",
        @"color", @"colorR", @"colorG", @"colorB",
        @"gradient", @"color2R", @"color2G", @"color2B",
        @"opacity", @"sensitivity", @"mirror", @"showWhenPaused",
        @"draggable", @"displayScope",
        @"realAudio", @"adaptiveColor", @"islandAvoid",
        @"duoRing", @"duoSize", @"duoPercent", @"duoOffsetX",
        @"duoStyle", @"duoCombined", @"duoOffsetY", @"duoCapsuleSpacing",
        @"duoColor", @"duoChargeColor", @"duoLowColor", @"duoChargeAnim",
        @"duoTapExpand", @"duoShowDots", @"duoShowWifi", @"duoShowNetwork",
    ];
}

// ---------------------------------------------------------------------------
// Row model (mirrors Root.plist exactly: labels, keys, ranges, defaults)
// ---------------------------------------------------------------------------

typedef NS_ENUM(NSInteger, RHRowType) {
    RHRowTypeSwitch,
    RHRowTypeSlider,
    RHRowTypeChoice,
    RHRowTypeButton,
    RHRowTypeStatus,
    RHRowTypePage,
};

@interface RHRow : NSObject
@property (nonatomic) RHRowType type;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *key;        // prefs key (nil for buttons)
@property (nonatomic) BOOL boolDefault;
@property (nonatomic) double minValue, maxValue, doubleDefault;
@property (nonatomic) BOOL integerValue;          // slider writes an integer
@property (nonatomic, copy) NSArray<NSString *> *choiceTitles;
@property (nonatomic, copy) NSArray *choiceValues; // NSNumber or NSString
@property (nonatomic, copy) id choiceDefault;
@property (nonatomic, copy) NSString *actionName;  // buttons: respring/resetDefaults
+ (instancetype)switchRow:(NSString *)title key:(NSString *)key default:(BOOL)d;
+ (instancetype)sliderRow:(NSString *)title key:(NSString *)key
                      min:(double)min max:(double)max default:(double)d
                  integer:(BOOL)integer;
+ (instancetype)choiceRow:(NSString *)title key:(NSString *)key
                   titles:(NSArray<NSString *> *)titles
                   values:(NSArray *)values default:(id)d;
+ (instancetype)buttonRow:(NSString *)title action:(NSString *)action;
+ (instancetype)statusRow:(NSString *)title key:(NSString *)key;
+ (instancetype)pageRow:(NSString *)title;
@end

@implementation RHRow
+ (instancetype)pageRow:(NSString *)title {
    RHRow *r = [RHRow new];
    r.type = RHRowTypePage; r.title = title;
    return r;
}
+ (instancetype)statusRow:(NSString *)title key:(NSString *)key {
    RHRow *r = [RHRow new];
    r.type = RHRowTypeStatus; r.title = title; r.key = key;
    return r;
}
+ (instancetype)switchRow:(NSString *)title key:(NSString *)key default:(BOOL)d {
    RHRow *r = [RHRow new];
    r.type = RHRowTypeSwitch; r.title = title; r.key = key; r.boolDefault = d;
    return r;
}
+ (instancetype)sliderRow:(NSString *)title key:(NSString *)key
                      min:(double)min max:(double)max default:(double)d
                  integer:(BOOL)integer {
    RHRow *r = [RHRow new];
    r.type = RHRowTypeSlider; r.title = title; r.key = key;
    r.minValue = min; r.maxValue = max; r.doubleDefault = d; r.integerValue = integer;
    return r;
}
+ (instancetype)choiceRow:(NSString *)title key:(NSString *)key
                   titles:(NSArray<NSString *> *)titles
                   values:(NSArray *)values default:(id)d {
    RHRow *r = [RHRow new];
    r.type = RHRowTypeChoice; r.title = title; r.key = key;
    r.choiceTitles = titles; r.choiceValues = values; r.choiceDefault = d;
    return r;
}
+ (instancetype)buttonRow:(NSString *)title action:(NSString *)action {
    RHRow *r = [RHRow new];
    r.type = RHRowTypeButton; r.title = title; r.actionName = action;
    return r;
}
@end

@interface RHSection : NSObject
@property (nonatomic, copy) NSString *header;
@property (nonatomic, copy) NSString *footer;
@property (nonatomic, copy) NSArray<RHRow *> *rows;
+ (instancetype)section:(NSString *)header footer:(NSString *)footer
                   rows:(NSArray<RHRow *> *)rows;
@end

@implementation RHSection
+ (instancetype)section:(NSString *)header footer:(NSString *)footer
                   rows:(NSArray<RHRow *> *)rows {
    RHSection *s = [RHSection new];
    s.header = header; s.footer = footer; s.rows = rows;
    return s;
}
@end


// Duo ring sub-page sections (v1.4.0): every row writes a duo* key
// and posts ReloadPrefs, so the ring updates immediately.
static NSArray<RHSection *> *RHBuildDuoSections(void) {
    return @[
        [RHSection section:@"Duo 星环"
                    footer:@"电池星环替换原生信号、Wi-Fi、电池与网络标识。点进去调试样式、颜色、大小位置与动画。"
                      rows:@[
            [RHRow pageRow:@"Duo 星环设置"],
        ]],
        [RHSection section:@"操作" footer:nil rows:@[
            [RHRow buttonRow:@"恢复星环默认" action:@"resetDuoDefaults"],
        ]],
    ];
}

static NSArray<RHSection *> *RHBuildSections(void) {
    return @[
        [RHSection section:@"Rhythm 律动"
                    footer:@"独立律动插件：播放音乐时在屏幕上显示律动动画。所有设置修改后立即生效。"
                      rows:@[
            [RHRow switchRow:@"启用律动" key:@"enabled" default:YES],
        ]],
        [RHSection section:@"种类" footer:nil rows:@[
            [RHRow choiceRow:@"律动种类" key:@"style"
                      titles:@[@"条形", @"波浪", @"圆点", @"环形", @"线条", @"块状", @"胶囊", @"中心扩散"]
                      values:@[@0, @1, @2, @3, @4, @5, @6, @7] default:@0],
        ]],
        [RHSection section:@"位置"
                    footer:@"横向/纵向为律动中心在屏幕上的百分比位置；也可以在主屏幕上直接按住律动任意拖动，松手自动保存。律动以外的区域触摸穿透，不影响点图标和翻页。灵动岛避让开启后，律动与灵动岛重叠时会自动横向滑到岛的左侧或右侧，岛收起后回到设定位置（不改变保存的位置）。"
                      rows:@[
            [RHRow sliderRow:@"横向位置 %" key:@"posX" min:0 max:100 default:50 integer:NO],
            [RHRow sliderRow:@"纵向位置 %" key:@"posY" min:0 max:100 default:82 integer:NO],
            [RHRow switchRow:@"灵动岛避让" key:@"islandAvoid" default:YES],
        ]],
        [RHSection section:@"大小" footer:nil rows:@[
            [RHRow sliderRow:@"宽度" key:@"width" min:50 max:430 default:320 integer:NO],
            [RHRow sliderRow:@"高度" key:@"height" min:20 max:300 default:64 integer:NO],
            [RHRow sliderRow:@"条数" key:@"bars" min:8 max:64 default:32 integer:YES],
        ]],
        [RHSection section:@"颜色"
                    footer:@"跟随封面会取当前歌曲封面的主色；彩虹渐变按位置取色并缓慢流动（选它时双色渐变不生效）；自定义颜色用下面三条 RGB 滑杆调。自适应背景开启后，律动颜色会自动与背景拉开对比并加描边，避免与背景同色看不见。"
                      rows:@[
            [RHRow choiceRow:@"颜色" key:@"color"
                      titles:@[@"跟随封面", @"彩虹渐变", @"自定义 RGB", @"白色", @"黑色", @"红色",
                               @"橙色", @"黄色", @"绿色", @"青色", @"蓝色", @"紫色", @"粉色"]
                      values:@[@"artwork", @"rainbow", @"custom", @"white", @"black", @"red",
                               @"orange", @"yellow", @"green", @"cyan", @"blue",
                               @"purple", @"pink"]
                     default:@"artwork"],
            [RHRow sliderRow:@"自定义 红 R" key:@"colorR" min:0 max:255 default:0 integer:YES],
            [RHRow sliderRow:@"自定义 绿 G" key:@"colorG" min:0 max:255 default:200 integer:YES],
            [RHRow sliderRow:@"自定义 蓝 B" key:@"colorB" min:0 max:255 default:255 integer:YES],
            [RHRow switchRow:@"渐变（主色 → 第二色）" key:@"gradient" default:NO],
            [RHRow sliderRow:@"第二色 红 R" key:@"color2R" min:0 max:255 default:255 integer:YES],
            [RHRow sliderRow:@"第二色 绿 G" key:@"color2G" min:0 max:255 default:45 integer:YES],
            [RHRow sliderRow:@"第二色 蓝 B" key:@"color2B" min:0 max:255 default:149 integer:YES],
            [RHRow switchRow:@"自适应背景" key:@"adaptiveColor" default:YES],
        ]],
        [RHSection section:@"效果"
                    footer:@"真实音频需要 Mitsuha 6 的音频服务（Chariz 源 repo.chariz.com 安装 Mitsuha 6，会自动装 AudioSnapshotServer2 与 libmitsuha6；RootHide 可能需转换）。Mitsuha 自己的显示开关可以全关，不影响 Rhythm。下方状态行显示实际接通情况；未接通时自动用模拟频谱。"
                      rows:@[
            [RHRow switchRow:@"真实音频（需 Mitsuha 6 服务）" key:@"realAudio" default:YES],
            [RHRow statusRow:@"真实音频状态" key:@"realAudioStatus"],
            [RHRow sliderRow:@"不透明度 %" key:@"opacity" min:10 max:100 default:90 integer:NO],
            [RHRow sliderRow:@"灵敏度 %" key:@"sensitivity" min:10 max:200 default:100 integer:NO],
            [RHRow switchRow:@"左右镜像" key:@"mirror" default:YES],
            [RHRow switchRow:@"暂停时也显示" key:@"showWhenPaused" default:NO],
            [RHRow choiceRow:@"显示范围" key:@"displayScope"
                      titles:@[@"仅主屏幕", @"主屏幕 + 锁屏", @"始终显示"]
                      values:@[@0, @1, @2] default:@1],
        ]],
        [RHSection section:@"Duo 星环"
                    footer:@"开启后用电池星环替换原生信号、Wi-Fi、电池与网络标识（5G 等）：圆环弧长是电量，环内是百分比与 Wi-Fi 强度/网络标签，双排圆点是两张 SIM 卡的信号。连接 Wi-Fi 时 Wi-Fi 图标居中、圆点在底部；未连接时圆点居中、底部是 5GA 等网络标签。充电时圆环变绿，低电量变红，低电量模式变黄。关闭立即恢复原生标识。与律动互不干扰，可同时开启。"
                      rows:@[
            [RHRow switchRow:@"启用 Duo 星环" key:@"duoRing" default:YES],
            [RHRow sliderRow:@"星环大小 %" key:@"duoSize" min:70 max:140 default:100 integer:NO],
            [RHRow switchRow:@"显示电量百分比" key:@"duoPercent" default:YES],
            [RHRow sliderRow:@"横向位置微调" key:@"duoOffsetX" min:-30 max:30 default:0 integer:NO],
        ]],
        [RHSection section:@"操作"
                    footer:@"Rhythm 1.4.0 · com.suifeng.rhythm · 真实音频（Mitsuha 6 服务）/模拟兜底 · Duo 星环"
                      rows:@[
            [RHRow buttonRow:@"注销重启（Respring）" action:@"respring"],
            [RHRow buttonRow:@"恢复默认设置" action:@"resetDefaults"],
        ]],
    ];
}

// Current display title for a choice row's stored value.
static NSString *RHChoiceTitle(RHRow *row) {
    if (!row) return @"";
    id current;
    if ([row.choiceDefault isKindOfClass:[NSString class]]) {
        current = RHStringPref(row.key, row.choiceDefault);
    } else {
        double dflt = [row.choiceDefault respondsToSelector:@selector(doubleValue)]
            ? [row.choiceDefault doubleValue] : 0;
        current = @(RHDoublePref(row.key, dflt));
    }
    NSUInteger count = MIN(row.choiceValues.count, row.choiceTitles.count);
    for (NSUInteger i = 0; i < count; i++) {
        id v = row.choiceValues[i];
        BOOL match;
        if ([v isKindOfClass:[NSString class]]) {
            match = [current isKindOfClass:[NSString class]] &&
                    [v isEqualToString:current];
        } else if ([v respondsToSelector:@selector(doubleValue)] &&
                   [current respondsToSelector:@selector(doubleValue)]) {
            match = ([v doubleValue] == [current doubleValue]);
        } else {
            match = NO;
        }
        if (match) return row.choiceTitles[i] ?: @"";
    }
    return @"";
}

static BOOL RHChoiceIsSelected(RHRow *row, NSUInteger index) {
    if (!row || index >= row.choiceTitles.count) return NO;
    return [RHChoiceTitle(row) isEqualToString:row.choiceTitles[index]];
}

// ---------------------------------------------------------------------------
// Cells
// ---------------------------------------------------------------------------

@interface RHSwitchCell : UITableViewCell
@property (nonatomic, strong) UISwitch *toggle;
@property (nonatomic, copy) void (^onChange)(BOOL on);
@end

@implementation RHSwitchCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style
              reuseIdentifier:(NSString *)reuseIdentifier {
    if ((self = [super initWithStyle:UITableViewCellStyleDefault
                      reuseIdentifier:reuseIdentifier])) {
        _toggle = [UISwitch new];
        [_toggle addTarget:self action:@selector(toggled)
          forControlEvents:UIControlEventValueChanged];
        self.accessoryView = _toggle;
        self.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    return self;
}
- (void)toggled {
    if (self.onChange) self.onChange(self.toggle.isOn);
}
- (void)prepareForReuse {
    [super prepareForReuse];
    self.onChange = nil;
}
@end

@interface RHSliderCell : UITableViewCell
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *valueLabel;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, copy) void (^onChange)(double value);
- (void)setValue:(double)value;
@end

@implementation RHSliderCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style
              reuseIdentifier:(NSString *)reuseIdentifier {
    if ((self = [super initWithStyle:UITableViewCellStyleDefault
                      reuseIdentifier:reuseIdentifier])) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _titleLabel = [UILabel new];
        _titleLabel.font = [UIFont systemFontOfSize:17];
        _titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _valueLabel = [UILabel new];
        _valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:15
                                                            weight:UIFontWeightRegular];
        _valueLabel.textColor = UIColor.secondaryLabelColor;
        _valueLabel.textAlignment = NSTextAlignmentRight;
        _valueLabel.translatesAutoresizingMaskIntoConstraints = NO;
        _slider = [UISlider new];
        _slider.translatesAutoresizingMaskIntoConstraints = NO;
        [_slider addTarget:self action:@selector(sliding)
          forControlEvents:UIControlEventValueChanged];
        [self.contentView addSubview:_titleLabel];
        [self.contentView addSubview:_valueLabel];
        [self.contentView addSubview:_slider];
        UILayoutGuide *m = self.contentView.layoutMarginsGuide;
        [NSLayoutConstraint activateConstraints:@[
            [_titleLabel.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
            [_titleLabel.topAnchor constraintEqualToAnchor:self.contentView.topAnchor
                                                  constant:8],
            [_valueLabel.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
            [_valueLabel.centerYAnchor constraintEqualToAnchor:_titleLabel.centerYAnchor],
            [_valueLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:_titleLabel.trailingAnchor
                                                                    constant:12],
            [_slider.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
            [_slider.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
            [_slider.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:2],
            [_slider.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor
                                                 constant:-6],
        ]];
    }
    return self;
}
- (void)prepareForReuse {
    [super prepareForReuse];
    self.onChange = nil;
}
- (void)setValue:(double)value {
    if (!isfinite(value)) value = self.slider.minimumValue;
    value = MIN(MAX(value, (double)self.slider.minimumValue),
                (double)self.slider.maximumValue);
    self.slider.value = (float)value;
    self.valueLabel.text = [NSString stringWithFormat:@"%d", (int)lround(value)];
}
- (void)sliding {
    double value = self.slider.value;
    self.valueLabel.text = [NSString stringWithFormat:@"%d", (int)lround(value)];
    if (self.onChange) self.onChange(value);
}
@end

// ---------------------------------------------------------------------------
// Choice picker (pushed when a choice row is tapped)
// ---------------------------------------------------------------------------

@interface RHChoiceController : UITableViewController
@property (nonatomic, strong) RHRow *row;
@property (nonatomic, copy) void (^onPick)(void);
@end

@implementation RHChoiceController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.row.title ?: @"Rhythm 律动";
    // Presented modally (no navigation stack to pop): offer a Done button.
    if (self.presentingViewController &&
        self.navigationController.viewControllers.firstObject == self) {
        self.navigationItem.rightBarButtonItem =
            [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                          target:self
                                                          action:@selector(rhDismiss)];
    }
}
- (void)rhDismiss {
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.row.choiceTitles.count;
}
- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *const kID = @"choice";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:kID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                      reuseIdentifier:kID];
    }
    cell.textLabel.text = (indexPath.row >= 0 &&
                           (NSUInteger)indexPath.row < self.row.choiceTitles.count)
        ? self.row.choiceTitles[indexPath.row] : @"";
    cell.accessoryType = RHChoiceIsSelected(self.row, (NSUInteger)indexPath.row)
        ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (!self.row || indexPath.row < 0 ||
        (NSUInteger)indexPath.row >= self.row.choiceValues.count) return;
    RHWritePref(self.row.key, self.row.choiceValues[indexPath.row]);
    [tableView reloadData];
    if (self.onPick) self.onPick();
    if (self.navigationController.viewControllers.count > 1) {
        [self.navigationController popViewControllerAnimated:YES];
    } else if (self.presentingViewController) {
        [self dismissViewControllerAnimated:YES completion:nil];
    }
}
@end

// ---------------------------------------------------------------------------
// Settings UI logic (data source/delegate for the host controller's table)
// ---------------------------------------------------------------------------

@class RHSettingsLogic;

// Duo ring sub-page (v1.4.0): pushed from the main page's
// "Duo 星环设置" row; reuses RHSettingsLogic with duo sections.
@interface RHDuoPageController : UITableViewController
@property (nonatomic, strong) RHSettingsLogic *logic;
@end

@interface RHSettingsLogic : NSObject <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, weak) UIViewController *host;
@property (nonatomic, weak) UITableView *tableView;
@property (nonatomic, copy) NSArray<RHSection *> *sections;
- (instancetype)initWithSections:(NSArray<RHSection *> *)sections;
- (void)respring;
- (void)resetDefaults;
- (void)resetDuoDefaults;
@end

@implementation RHSettingsLogic

- (instancetype)init {
    return [self initWithSections:RHBuildSections()];
}
- (instancetype)initWithSections:(NSArray<RHSection *> *)sections {
    if ((self = [super init])) {
        _sections = sections;
    }
    return self;
}

- (RHRow *)rowAtIndexPath:(NSIndexPath *)indexPath {
    if (!indexPath || indexPath.section < 0 || indexPath.row < 0 ||
        (NSUInteger)indexPath.section >= self.sections.count) return nil;
    NSArray<RHRow *> *rows = self.sections[indexPath.section].rows;
    if ((NSUInteger)indexPath.row >= rows.count) return nil;
    return rows[indexPath.row];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (NSInteger)self.sections.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section < 0 || (NSUInteger)section >= self.sections.count) return 0;
    return (NSInteger)self.sections[section].rows.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section < 0 || (NSUInteger)section >= self.sections.count) return nil;
    return self.sections[section].header;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section < 0 || (NSUInteger)section >= self.sections.count) return nil;
    return self.sections[section].footer;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    RHRow *row = [self rowAtIndexPath:indexPath];
    if (row && row.type == RHRowTypeSlider) return 68.0;
    if (row && row.type == RHRowTypeStatus) return 60.0;
    return 44.0;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    RHRow *row = [self rowAtIndexPath:indexPath];
    if (!row) return [UITableViewCell new];
    switch (row.type) {
        case RHRowTypeSwitch: {
            RHSwitchCell *cell =
                [tableView dequeueReusableCellWithIdentifier:@"switch"
                                                forIndexPath:indexPath];
            cell.textLabel.text = row.title;
            cell.toggle.on = RHBoolPref(row.key, row.boolDefault);
            NSString *key = row.key;
            cell.onChange = ^(BOOL on) { RHWritePref(key, @(on)); };
            return cell;
        }
        case RHRowTypeSlider: {
            RHSliderCell *cell =
                [tableView dequeueReusableCellWithIdentifier:@"slider"
                                                forIndexPath:indexPath];
            cell.titleLabel.text = row.title;
            cell.slider.minimumValue = (float)row.minValue;
            cell.slider.maximumValue = (float)row.maxValue;
            [cell setValue:RHDoublePref(row.key, row.doubleDefault)];
            NSString *key = row.key;
            BOOL integer = row.integerValue;
            cell.onChange = ^(double value) {
                if (!isfinite(value)) return;
                RHWritePref(key, integer ? @(lround(value)) : @(value));
            };
            return cell;
        }
        case RHRowTypeChoice: {
            UITableViewCell *cell =
                [tableView dequeueReusableCellWithIdentifier:@"choice"];
            if (!cell) {
                cell = [[UITableViewCell alloc]
                    initWithStyle:UITableViewCellStyleValue1
                  reuseIdentifier:@"choice"];
            }
            cell.textLabel.text = row.title;
            cell.detailTextLabel.text = RHChoiceTitle(row);
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            cell.selectionStyle = UITableViewCellSelectionStyleDefault;
            return cell;
        }
        case RHRowTypeStatus: {
            UITableViewCell *cell =
                [tableView dequeueReusableCellWithIdentifier:@"status"];
            if (!cell) {
                cell = [[UITableViewCell alloc]
                    initWithStyle:UITableViewCellStyleValue1
                  reuseIdentifier:@"status"];
            }
            cell.textLabel.text = row.title;
            CFPreferencesAppSynchronize((__bridge CFStringRef)kRHPrefsDomain);
            cell.detailTextLabel.text =
                RHStringPref(row.key, @"未知（注销后放音乐再看）");
            cell.detailTextLabel.numberOfLines = 0;
            cell.detailTextLabel.font = [UIFont systemFontOfSize:12];
            cell.accessoryType = UITableViewCellAccessoryNone;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            return cell;
        }
        case RHRowTypePage: {
            UITableViewCell *cell =
                [tableView dequeueReusableCellWithIdentifier:@"page"];
            if (!cell) {
                cell = [[UITableViewCell alloc]
                    initWithStyle:UITableViewCellStyleValue1
                  reuseIdentifier:@"page"];
            }
            cell.textLabel.text = row.title;
            cell.detailTextLabel.text =
                RHBoolPref(@"duoRing", YES) ? @"已开启" : @"已关闭";
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            cell.selectionStyle = UITableViewCellSelectionStyleDefault;
            return cell;
        }
        case RHRowTypeButton: {
            UITableViewCell *cell =
                [tableView dequeueReusableCellWithIdentifier:@"button"];
            if (!cell) {
                cell = [[UITableViewCell alloc]
                    initWithStyle:UITableViewCellStyleDefault
                  reuseIdentifier:@"button"];
            }
            cell.textLabel.text = row.title;
            cell.detailTextLabel.text = nil;
            cell.textLabel.textColor = self.host.view.tintColor ?: UIColor.systemBlueColor;
            cell.accessoryType = UITableViewCellAccessoryNone;
            cell.selectionStyle = UITableViewCellSelectionStyleDefault;
            return cell;
        }
    }
    return [UITableViewCell new];
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    RHRow *row = [self rowAtIndexPath:indexPath];
    if (!row) return;
    if (row.type == RHRowTypeChoice) {
        RHChoiceController *picker =
            [[RHChoiceController alloc] initWithStyle:UITableViewStyleInsetGrouped];
        picker.row = row;
        __weak typeof(self) weakSelf = self;
        picker.onPick = ^{ [weakSelf.tableView reloadData]; };
        UINavigationController *nav = self.host.navigationController;
        if (nav) {
            [nav pushViewController:picker animated:YES];
        } else if (self.host) {
            UINavigationController *wrap =
                [[UINavigationController alloc] initWithRootViewController:picker];
            [self.host presentViewController:wrap animated:YES completion:nil];
        }
    } else if (row.type == RHRowTypePage) {
        RHDuoPageController *page =
            [[RHDuoPageController alloc] initWithStyle:UITableViewStyleInsetGrouped];
        UINavigationController *nav = self.host.navigationController;
        if (nav) {
            [nav pushViewController:page animated:YES];
        } else if (self.host) {
            UINavigationController *wrap =
                [[UINavigationController alloc] initWithRootViewController:page];
            [self.host presentViewController:wrap animated:YES completion:nil];
        }
    } else if (row.type == RHRowTypeButton) {
        if ([row.actionName isEqualToString:@"respring"]) {
            [self respring];
        } else if ([row.actionName isEqualToString:@"resetDefaults"]) {
            [self resetDefaults];
        } else if ([row.actionName isEqualToString:@"resetDuoDefaults"]) {
            [self resetDuoDefaults];
        }
    }
}

#pragma mark - Actions

- (void)respring {
    pid_t pid;
    const char *argv[] = {"killall", "-9", "SpringBoard", NULL};
    int rc = posix_spawnp(&pid, "killall", NULL, NULL, (char *const *)argv, NULL);
    if (rc != 0 && self.host && !self.host.presentedViewController) {
        UIAlertController *alert =
            [UIAlertController alertControllerWithTitle:@"注销失败"
                                                message:@"请手动注销（Respring）使设置生效。"
                                         preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"好"
                                                  style:UIAlertActionStyleDefault
                                                handler:nil]];
        [self.host presentViewController:alert animated:YES completion:nil];
    }
}

- (void)resetDefaults {
    for (NSString *key in RHAllKeys()) {
        CFPreferencesSetAppValue((__bridge CFStringRef)key, NULL,
                                 (__bridge CFStringRef)kRHPrefsDomain);
    }
    CFPreferencesAppSynchronize((__bridge CFStringRef)kRHPrefsDomain);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kRHReloadNotification,
                                         NULL, NULL, YES);
    [self.tableView reloadData];
}

- (void)resetDuoDefaults {
    for (NSString *key in RHAllKeys()) {
        if (![key hasPrefix:@"duo"]) continue;
        CFPreferencesSetAppValue((__bridge CFStringRef)key, NULL,
                                 (__bridge CFStringRef)kRHPrefsDomain);
    }
    CFPreferencesAppSynchronize((__bridge CFStringRef)kRHPrefsDomain);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         (__bridge CFStringRef)kRHReloadNotification,
                                         NULL, NULL, YES);
    [self.tableView reloadData];
}

@end

@implementation RHDuoPageController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Duo 星环";
    _logic = [[RHSettingsLogic alloc] initWithSections:RHBuildDuoSections()];
    _logic.host = self;
    _logic.tableView = self.tableView;
    [self.tableView registerClass:[RHSwitchCell class]
           forCellReuseIdentifier:@"switch"];
    [self.tableView registerClass:[RHSliderCell class]
           forCellReuseIdentifier:@"slider"];
    self.tableView.dataSource = _logic;
    self.tableView.delegate = _logic;
    if (self.presentingViewController &&
        self.navigationController.viewControllers.firstObject == self) {
        self.navigationItem.rightBarButtonItem =
            [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                          target:self
                                                          action:@selector(rhDismiss)];
    }
    [self.tableView reloadData];
}
- (void)rhDismiss {
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.tableView reloadData];
}
@end

// ---------------------------------------------------------------------------
// Host setup: attach the logic object to the PSListController's own table
// ---------------------------------------------------------------------------

static const void *kRHLogicKey = &kRHLogicKey;

static RHSettingsLogic *RHLogicForHost(UIViewController *host, BOOL create) {
    RHSettingsLogic *logic = objc_getAssociatedObject(host, kRHLogicKey);
    if (!logic && create) {
        logic = [RHSettingsLogic new];
        logic.host = host;
        objc_setAssociatedObject(host, kRHLogicKey, logic,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return logic;
}

// Find the framework's table view without assuming one exact accessor:
// `table` property, `_table` ivar, then any UITableView subview.
static UITableView *RHFindHostTable(UIViewController *host) {
    if ([host.view isKindOfClass:[UITableView class]]) {
        return (UITableView *)host.view;
    }
    if ([host respondsToSelector:@selector(table)]) {
        id t = ((id (*)(id, SEL))objc_msgSend)(host, @selector(table));
        if ([t isKindOfClass:[UITableView class]]) return t;
    }
    for (Class c = object_getClass(host); c; c = class_getSuperclass(c)) {
        Ivar ivar = class_getInstanceVariable(c, "_table");
        if (ivar) {
            id t = object_getIvar(host, ivar);
            if ([t isKindOfClass:[UITableView class]]) return t;
            break;
        }
    }
    for (UIView *sub in host.view.subviews) {
        if ([sub isKindOfClass:[UITableView class]]) return (UITableView *)sub;
    }
    return nil;
}

static void RHSetupSettingsUI(UIViewController *host) {
    if (!host) return;
    host.title = @"Rhythm 律动";
    RHSettingsLogic *logic = RHLogicForHost(host, YES);
    logic.host = host;

    UITableView *table = RHFindHostTable(host);
    if (!table) {
        // Framework table not found (should not happen): add our own.
        table = [[UITableView alloc] initWithFrame:host.view.bounds
                                             style:UITableViewStyleInsetGrouped];
        table.autoresizingMask =
            UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [host.view addSubview:table];
    }
    logic.tableView = table;
    [table registerClass:[RHSwitchCell class] forCellReuseIdentifier:@"switch"];
    [table registerClass:[RHSliderCell class] forCellReuseIdentifier:@"slider"];
    table.dataSource = logic;
    table.delegate = logic;
    [table reloadData];
}

// Store an empty specifiers array where the framework looks, so it never
// sees nil and never tries to load Root.plist itself.
static NSMutableArray *RHEmptySpecifiers(id host) {
    SEL setSel = NSSelectorFromString(@"setSpecifiers:");
    NSMutableArray *empty = [NSMutableArray array];
    if ([host respondsToSelector:setSel]) {
        ((void (*)(id, SEL, id))objc_msgSend)(host, setSel, empty);
    }
    for (Class c = object_getClass(host); c; c = class_getSuperclass(c)) {
        Ivar ivar = class_getInstanceVariable(c, "_specifiers");
        if (ivar) {
            if (object_getIvar(host, ivar) != empty) {
                object_setIvar(host, ivar, empty);
            }
            break;
        }
    }
    // Keep a strong reference regardless of framework storage semantics.
    objc_setAssociatedObject(host, @selector(specifiers), empty,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return empty;
}

static NSMutableArray *RHStoredSpecifiers(id host) {
    for (Class c = object_getClass(host); c; c = class_getSuperclass(c)) {
        Ivar ivar = class_getInstanceVariable(c, "_specifiers");
        if (ivar) {
            id stored = object_getIvar(host, ivar);
            if ([stored isKindOfClass:[NSMutableArray class]]) return stored;
            break;
        }
    }
    id assoc = objc_getAssociatedObject(host, @selector(specifiers));
    return [assoc isKindOfClass:[NSMutableArray class]] ? assoc : nil;
}

#if RH_LINK_PREFERENCES

// Private Preferences framework (declared here, linked by build.sh).
@interface PSListController : UIViewController
@property (nonatomic, retain) NSMutableArray *specifiers;
@property (nonatomic, retain) UITableView *table;
- (void)reloadSpecifiers;
@end

@interface RhythmPrefsController : PSListController
@end

@implementation RhythmPrefsController

- (NSMutableArray *)specifiers {
    NSMutableArray *specs = RHStoredSpecifiers(self);
    if (!specs) specs = RHEmptySpecifiers(self);
    return specs;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    RHSetupSettingsUI(self);
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    RHSettingsLogic *logic = RHLogicForHost(self, NO);
    [logic.tableView reloadData]; // refresh real-audio status row
}

// Forwarding overrides: if the framework resets the table's data source
// or delegate back to the controller, our UI still renders via the logic
// object instead of the (empty) specifiers list.
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return [RHLogicForHost(self, YES) numberOfSectionsInTableView:tableView];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [RHLogicForHost(self, YES) tableView:tableView numberOfRowsInSection:section];
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return [RHLogicForHost(self, YES) tableView:tableView titleForHeaderInSection:section];
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return [RHLogicForHost(self, YES) tableView:tableView titleForFooterInSection:section];
}
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return [RHLogicForHost(self, YES) tableView:tableView heightForRowAtIndexPath:indexPath];
}
- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    RHSettingsLogic *logic = RHLogicForHost(self, YES);
    logic.host = self;
    logic.tableView = tableView;
    return [logic tableView:tableView cellForRowAtIndexPath:indexPath];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    RHSettingsLogic *logic = RHLogicForHost(self, YES);
    logic.host = self;
    logic.tableView = tableView;
    [logic tableView:tableView didSelectRowAtIndexPath:indexPath];
}

// Root.plist button actions (kept working if ever invoked by framework).
- (void)respring { [RHLogicForHost(self, YES) respring]; }
- (void)resetDefaults { [RHLogicForHost(self, YES) resetDefaults]; }

@end

#else // !RH_LINK_PREFERENCES — dynamic PSListController subclass fallback

static id RHHostSpecifiers(id self, SEL _cmd) {
    NSMutableArray *specs = RHStoredSpecifiers(self);
    if (!specs) specs = RHEmptySpecifiers(self);
    return specs;
}

static void RHHostViewDidLoad(id self, SEL _cmd) {
    Class superCls = class_getSuperclass(object_getClass(self));
    IMP superIMP = superCls ? class_getMethodImplementation(superCls, _cmd) : NULL;
    if (superIMP) ((void (*)(id, SEL))superIMP)(self, _cmd);
    RHSetupSettingsUI((UIViewController *)self);
}

static void RHHostRespring(id self, SEL _cmd) {
    RHSettingsLogic *logic = RHLogicForHost((UIViewController *)self, YES);
    logic.host = (UIViewController *)self;
    [logic respring];
}

static void RHHostResetDefaults(id self, SEL _cmd) {
    RHSettingsLogic *logic = RHLogicForHost((UIViewController *)self, YES);
    logic.host = (UIViewController *)self;
    [logic resetDefaults];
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
                        (IMP)RHHostSpecifiers, "@@:");
        class_addMethod(cls, NSSelectorFromString(@"viewDidLoad"),
                        (IMP)RHHostViewDidLoad, "v@:");
        class_addMethod(cls, NSSelectorFromString(@"respring"),
                        (IMP)RHHostRespring, "v@:");
        class_addMethod(cls, NSSelectorFromString(@"resetDefaults"),
                        (IMP)RHHostResetDefaults, "v@:");
        objc_registerClassPair(cls);
    }
}

#endif // RH_LINK_PREFERENCES

// Keep the principal class reachable for the linker: PreferenceLoader
// looks it up by name (NSPrincipalClass / entry detail), so nothing in
// code references it directly in the fallback path.
__attribute__((visibility("default"), used))
Class RhythmPrefsPrincipalClass(void) {
#if RH_LINK_PREFERENCES
    return [RhythmPrefsController class];
#else
    return objc_getClass("RhythmPrefsController");
#endif
}
