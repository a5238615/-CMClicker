# Rhythm 律动 1.3.8

> 1.2.6 以 1.2.2 为基线继续制作：真实音频接法、模拟层、状态行与
> 颜色自适应背景均恢复 1.2.2 实现，仅小步调优（真实视图尽量条形、
> 增益适度上调、模拟层在真实视图下调淡但不抑制）。版本号高于
> 1.2.5 以便覆盖安装。

独立音乐律动越狱插件（不依赖 Solo），RootHide 原生包 `iphoneos-arm64e`，
适用于 iPhone 15 Pro Max / iOS 17.3.1 / Relaxin。

- 包名 `com.suifeng.rhythm`，设置入口：设置 → Rhythm 律动
- 位置：横向/纵向百分比滑杆 + 主屏幕直接按住律动任意拖动（松手保存）；
  灵动岛避让开关（默认开，键 `islandAvoid`，1.3.6 起，1.3.7 改横向）：
  律动与灵动岛重叠时横向平滑滑到岛的左侧或右侧（选更近一侧，
  纵向位置不变），岛展开时跟随让位，岛收起后回到设定位置，
  不改变保存的位置；律动太宽放不下时贴屏幕边缘停靠；
  拖动时暂停避让，松手重新评估
  律动以外的触摸穿透到主屏幕，不挡点图标/翻页
- 大小：宽度、高度、条数
- 颜色：跟随封面 / 彩虹渐变（按位置取色、缓慢流动，选它时双色渐变不生效）/
  预设色 / 自定义 RGB，渐变开关 + 第二组 RGB；
  自适应背景开关（默认开，键 `adaptiveColor`）：采样律动区域背后的
  壁纸亮度，保留色相把颜色压暗/提亮到对比度 ≥3 并加反差描边光晕，
  避免与背景同色看不见。关掉恢复原色
- 种类（8 种）：条形、波浪、圆点、环形、线条、块状、胶囊、中心扩散
  （1.3.3 起胶囊去掉灰色背景底槽，只显示律动胶囊本身；
  1.3.5 起真实音频视图只在播放且画面确认在动时显示，暂停/无数据时
  不再留下静止灰色柱，模拟律动完整显示；1.3.8 起真实视图从一开始
  就隐藏，Rhythm 把当前颜色推送进 Mitsuha 视图，确认有音频数据且
  画面持续在动后才淡入，开启 Mitsuha 也不再露出灰色柱）
  （中心扩散：律动以中心为源向两边扩散，延迟能量包络承载波纹、
  所有柱都会动，距离越远相位延迟越大，左右镜像对称，无背景底槽；
  真实音频模式下映射为 Mitsuha 条形）
- 不透明度只由设置决定：1.2.8 起模拟层不再在真实视图下调淡，
  100% 即完全不透明、颜色鲜明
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
