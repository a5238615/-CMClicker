// RhythmPrefs — PreferenceBundle for Rhythm (com.suifeng.rhythm).
//
// v1.0.2: the settings page was blank in both 1.0.0 (dynamic
// PSListController subclass) and 1.0.1 (real PSListController subclass
// with setSpecifiers:). Rather than keep debugging the specifiers /
// Root.plist loading chain, this version drops it entirely:
//
//   * RhythmPrefsController is a plain UIViewController subclass.
//     PreferenceLoader only needs to load the bundle, look up the
//     detail class by name, instantiate it and push it — a plain
//     UIViewController satisfies that, with no dependency on the
//     private Preferences framework at all (not linked, not loaded).
//   * The whole settings UI is drawn in code with a UITableView.
//     Rows mirror Root.plist (kept in the bundle as a fallback
//     reference only; the UI never reads it).
//   * Preferences are read/written via CFPreferences in the
//     com.suifeng.rhythm domain; every change synchronizes and posts
//     the Darwin notification com.suifeng.rhythm/ReloadPrefs so the
//     tweak applies it immediately.

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <spawn.h>
#import <stdlib.h>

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
    return v ? [v boolValue] : fallback;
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
@end

@implementation RHRow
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

static NSArray<RHSection *> *RHBuildSections(void) {
    return @[
        [RHSection section:@"Rhythm 律动"
                    footer:@"独立律动插件：播放音乐时在屏幕上显示律动动画。所有设置修改后立即生效。"
                      rows:@[
            [RHRow switchRow:@"启用律动" key:@"enabled" default:YES],
        ]],
        [RHSection section:@"种类" footer:nil rows:@[
            [RHRow choiceRow:@"律动种类" key:@"style"
                      titles:@[@"条形", @"波浪", @"圆点", @"环形", @"线条", @"块状"]
                      values:@[@0, @1, @2, @3, @4, @5] default:@0],
        ]],
        [RHSection section:@"位置"
                    footer:@"横向/纵向为律动中心在屏幕上的百分比位置；也可以打开拖动定位后直接用手指拖到任意位置，松手自动保存。"
                      rows:@[
            [RHRow sliderRow:@"横向位置 %" key:@"posX" min:0 max:100 default:50 integer:NO],
            [RHRow sliderRow:@"纵向位置 %" key:@"posY" min:0 max:100 default:82 integer:NO],
            [RHRow switchRow:@"拖动定位（拖完记得关）" key:@"draggable" default:NO],
        ]],
        [RHSection section:@"大小" footer:nil rows:@[
            [RHRow sliderRow:@"宽度" key:@"width" min:50 max:430 default:320 integer:NO],
            [RHRow sliderRow:@"高度" key:@"height" min:20 max:300 default:64 integer:NO],
            [RHRow sliderRow:@"条数" key:@"bars" min:8 max:64 default:32 integer:YES],
        ]],
        [RHSection section:@"颜色"
                    footer:@"跟随封面会取当前歌曲封面的主色；自定义颜色用下面三条 RGB 滑杆调。"
                      rows:@[
            [RHRow choiceRow:@"颜色" key:@"color"
                      titles:@[@"跟随封面", @"自定义 RGB", @"白色", @"黑色", @"红色",
                               @"橙色", @"黄色", @"绿色", @"青色", @"蓝色", @"紫色", @"粉色"]
                      values:@[@"artwork", @"custom", @"white", @"black", @"red",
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
        ]],
        [RHSection section:@"效果" footer:nil rows:@[
            [RHRow sliderRow:@"不透明度 %" key:@"opacity" min:10 max:100 default:90 integer:NO],
            [RHRow sliderRow:@"灵敏度 %" key:@"sensitivity" min:10 max:200 default:100 integer:NO],
            [RHRow switchRow:@"左右镜像" key:@"mirror" default:YES],
            [RHRow switchRow:@"暂停时也显示" key:@"showWhenPaused" default:NO],
            [RHRow choiceRow:@"显示范围" key:@"displayScope"
                      titles:@[@"仅主屏幕", @"主屏幕 + 锁屏", @"始终显示"]
                      values:@[@0, @1, @2] default:@1],
        ]],
        [RHSection section:@"操作"
                    footer:@"Rhythm 1.0.2 · com.suifeng.rhythm · 模拟频谱动画（非真实音频数据）"
                      rows:@[
            [RHRow buttonRow:@"注销重启（Respring）" action:@"respring"],
            [RHRow buttonRow:@"恢复默认设置" action:@"resetDefaults"],
        ]],
    ];
}

// Current display title for a choice row's stored value.
static NSString *RHChoiceTitle(RHRow *row) {
    id current;
    if ([row.choiceDefault isKindOfClass:[NSString class]]) {
        current = RHStringPref(row.key, row.choiceDefault);
    } else {
        current = @(RHDoublePref(row.key, [row.choiceDefault doubleValue]));
    }
    for (NSUInteger i = 0; i < row.choiceValues.count; i++) {
        id v = row.choiceValues[i];
        BOOL match = [v isKindOfClass:[NSString class]]
            ? [v isEqualToString:current]
            : ([v doubleValue] == [current doubleValue]);
        if (match) return row.choiceTitles[i];
    }
    return @"";
}

static BOOL RHChoiceIsSelected(RHRow *row, NSUInteger index) {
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
- (void)setValue:(double)value {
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
    self.title = self.row.title;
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
    cell.textLabel.text = self.row.choiceTitles[indexPath.row];
    cell.accessoryType = RHChoiceIsSelected(self.row, (NSUInteger)indexPath.row)
        ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    RHWritePref(self.row.key, self.row.choiceValues[indexPath.row]);
    [tableView reloadData];
    if (self.onPick) self.onPick();
    [self.navigationController popViewControllerAnimated:YES];
}
@end

// ---------------------------------------------------------------------------
// Main settings controller (plain UIViewController; no Preferences framework)
// ---------------------------------------------------------------------------

@interface RhythmPrefsController : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, copy) NSArray<RHSection *> *sections;
@end

@implementation RhythmPrefsController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Rhythm 律动";
    self.sections = RHBuildSections();
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds
                                                  style:UITableViewStyleInsetGrouped];
    self.tableView.autoresizingMask =
        UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.tableView registerClass:[RHSwitchCell class]
           forCellReuseIdentifier:@"switch"];
    [self.tableView registerClass:[RHSliderCell class]
           forCellReuseIdentifier:@"slider"];
    [self.view addSubview:self.tableView];
}

- (RHRow *)rowAtIndexPath:(NSIndexPath *)indexPath {
    return self.sections[indexPath.section].rows[indexPath.row];
}

#pragma mark - UITableViewDataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (NSInteger)self.sections.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.sections[section].rows.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.sections[section].header;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return self.sections[section].footer;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    RHRow *row = [self rowAtIndexPath:indexPath];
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
            cell.textLabel.textColor = self.view.tintColor;
            cell.accessoryType = UITableViewCellAccessoryNone;
            return cell;
        }
    }
    return [UITableViewCell new];
}

#pragma mark - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    RHRow *row = [self rowAtIndexPath:indexPath];
    if (row.type == RHRowTypeChoice) {
        RHChoiceController *picker =
            [[RHChoiceController alloc] initWithStyle:UITableViewStyleInsetGrouped];
        picker.row = row;
        __weak typeof(self) weakSelf = self;
        picker.onPick = ^{ [weakSelf.tableView reloadData]; };
        [self.navigationController pushViewController:picker animated:YES];
    } else if (row.type == RHRowTypeButton) {
        if ([row.actionName isEqualToString:@"respring"]) {
            [self respring];
        } else if ([row.actionName isEqualToString:@"resetDefaults"]) {
            [self resetDefaults];
        }
    }
}

#pragma mark - Actions

- (void)respring {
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
        [self presentViewController:alert animated:YES completion:nil];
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

@end

// Keep the principal class reachable for the linker: PreferenceLoader
// looks it up by name (NSPrincipalClass / entry detail), so nothing in
// code references it directly.
__attribute__((visibility("default"), used))
Class RhythmPrefsPrincipalClass(void) {
    return [RhythmPrefsController class];
}
