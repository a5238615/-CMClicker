# Rhythm 律动 1.2.5

独立音乐律动越狱插件（不依赖 Solo），RootHide 原生包 `iphoneos-arm64e`，
适用于 iPhone 15 Pro Max / iOS 17.3.1 / Relaxin。

- 包名 `com.suifeng.rhythm`，设置入口：设置 → Rhythm 律动
- 位置：横向/纵向百分比滑杆 + 主屏幕直接按住律动任意拖动（松手保存）；
  律动以外的触摸穿透到主屏幕，不挡点图标/翻页
- 大小：宽度、高度、条数
- 颜色：跟随封面 / 彩虹渐变（按位置取色、缓慢流动，选它时双色渐变不生效）/
  预设色 / 自定义 RGB，渐变开关 + 第二组 RGB；
  自适应背景开关（默认开，键 `adaptiveColor`）：采样律动区域背后的
  壁纸亮度，保留色相把颜色压暗/提亮到对比度 ≥3 并加反差描边光晕，
  避免与背景同色看不见；真实音频视图用 layer 阴影描边。关掉恢复原色
- 种类：条形、波浪、圆点、环形、线条、块状、胶囊
- 其它：启用开关、不透明度、灵敏度、左右镜像、暂停时显示、
  显示范围（仅主屏幕 / 主屏幕+锁屏 / 始终显示）、注销重启、恢复默认
- 律动为模拟频谱动画（由播放状态驱动），非真实音频采样；
  1.2.1 大幅改进真实感：低/中/高分频段包络、鼓点瞬态（随机重音 +
  每 16 拍 fill）、节拍速度微漂移、乐句级动态起伏、邻频相关、
  快攻慢放与峰值重力回落。真实音频采样未包含在本版中

构建：GitHub Actions macOS runner 执行 `rhythm/build.sh`（arm64+arm64e，
ldid 签名优先、codesign 兜底，python3 打 deb），产物发布到 Release。

设置页修复历程：1.0.0/1.0.1 的 PSListController + specifiers
路线在真机上整页空白；1.0.2 改 plain UIViewController + 代码绘制
界面后点击进入闪退（疑似框架专有消息无响应）。1.0.3 两者结合：
控制器改回 PSListController 子类应答框架消息，specifiers 返回
空数组、不加载 Root.plist（保留在包内作兜底参考），代码绘制的
设置界面跑在控制器自带 table 上。

1.0.5 修复显示范围不生效：旧逻辑靠 SpringBoard 的
ResignActive/BecomeActive 通知判断是否在主屏幕，但打开 App/锁屏时
该通知基本不发，三档行为相同。新逻辑 hook
`frontDisplayDidChange:` 跟踪前台 App、hook cover sheet
出现/消失跟踪锁屏会话，结合 `SBLockScreenManager isUILocked` 与
lockstate 通知判断锁定，并轮询 `_accessibilityFrontMostApplication`
兜底对账；三档严格为仅主屏幕 / 主屏幕+锁屏 / 始终显示。

## 真实音频（1.2.1 修复接通）

1.2.0 探测的库文件名写错（实际为 libmitsuhaforever.dylib）、未调用 initializeViewWithFrame: 创建视图、且受 Mitsuha 显示开关影响，真实音频从未接上。1.2.1 修复全部三处并在设置页「效果」分区显示真实音频状态（已接通/未检测到及失败环节）。Mitsuha 自己的显示开关可以全关。

MitsuhaSix 本体为 MIT 开源（github.com/ryannair05/MitsuhaSix），但真正采集音频的 AudioSnapshotServer2 与 libmitsuha6 无公开源码，无法随包源码编译集成，也不捆绑第三方预编译二进制。Rhythm 改为运行时探测 libmitsuha6：装有 Mitsuha 6（Chariz 源 https://repo.chariz.com，依赖会自动装齐；RootHide 可能需 RootHide Patcher 转换 rootless 包）时嵌入其真实音频律动视图，位置/大小/拖动/显示范围仍由 Rhythm 控制；未装时自动回退模拟频谱。设置页「真实音频」开关可关。

1.2.3 灵动岛风格调优：此前真实视图用 Mitsuha 默认参数（波浪样式、
FFT 关、8 点、30fps、增益 50、不透明度 0.7），且模拟动画还在下层
继续绘制，看起来假。1.2.3 改为条形样式（种类映射：波浪/圆点/线条
对应 Mitsuha 同名样式，其余为条形）、FFT 频段模式、60fps、增益约
90/灵敏度约 1.35（随 Rhythm 灵敏度缩放）、点数跟随条数（上限 32）、
颜色跟随 Rhythm 设置（彩虹映射 Siri 动态色）。无已知电平数据接口可驱动自有绘制，故用 Mitsuha 视图调参。

1.2.4 紧急修复律动不显示：1.2.3 用 initWithDictionary: recipe 创建
config 且完全抑制模拟层，真机上真实视图空白、律动整体消失。1.2.4
回退 1.2.2 已验证的 initWithAppName: 接法（调参保留），并加保底
看门狗：真实视图确认实际画出像素后才抑制模拟层；确认前模拟调淡
保底显示；真实视图持续空白则自动恢复模拟并每 30 秒重试，状态行
同步显示实际模式。律动不会再完全不显示。

1.2.5 修复真实条形满格静止：此前用未知 appName 创建 config 且只
直接 start，音频数据从未喂入。1.2.5 改用 Mitsuha 已知 surface
（HomeScreen/Springboard/LockScreen）、向其播放协调器报告 surface
可见性（由协调器按播放状态 start/stop）、移除快照看门狗与风险
调参（只保留条形样式+增益）、模拟层全强度保底直到图层运动检测
确认真实视图在动；静止则隐藏真实视图恢复模拟并每 30 秒重试。
