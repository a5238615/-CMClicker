# Rhythm 律动 1.0.1

独立音乐律动越狱插件（不依赖 Solo），RootHide 原生包 `iphoneos-arm64e`，
适用于 iPhone 15 Pro Max / iOS 17.3.1 / Relaxin。

- 包名 `com.suifeng.rhythm`，设置入口：设置 → Rhythm 律动
- 位置：横向/纵向百分比滑杆 + 拖动定位（松手保存）
- 大小：宽度、高度、条数
- 颜色：跟随封面 / 预设色 / 自定义 RGB，渐变开关 + 第二组 RGB
- 种类：条形、波浪、圆点、环形、线条、块状
- 其它：启用开关、不透明度、灵敏度、左右镜像、暂停时显示、
  显示范围（仅主屏幕 / 主屏幕+锁屏 / 始终显示）、注销重启、恢复默认
- v1 为模拟频谱动画（由播放状态驱动），非真实音频数据

构建：GitHub Actions macOS runner 执行 `rhythm/build.sh`（arm64+arm64e，
ldid 签名优先、codesign 兜底，python3 打 deb），产物发布到 Release。

1.0.1 修复设置页空白：偏好包改用真正的 PSListController 子类并把
specifiers 写回框架的 _specifiers（SDK 无 Preferences 私有框架时用
修复后的动态注册兜底）。
