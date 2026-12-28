# TapTipFree 免费网页连点器

这是可直接用 Xcode 打开的完整 iOS 工程，无内购、无会员代码。应用只在内置 WKWebView 网页中连点，不能点击其他 App 或游戏。

## 方法一：GitHub Actions 云端打包（不需要 Mac）

1. 在 GitHub 新建一个仓库。
2. 把本压缩包解压后的**全部内容**上传到仓库根目录。注意 `.github/workflows/build-ipa.yml` 必须位于仓库根目录的 `.github` 文件夹中。
3. 打开仓库的 **Actions** 页面，选择 **Build unsigned IPA**，点击 **Run workflow**。
4. 构建完成后，在该次运行页面底部的 **Artifacts** 下载 `TapTipFree-unsigned-ipa`，里面就是 `TapTipFree-unsigned.ipa`。

推送到 `main` 分支时也会自动构建。

## 方法二：在 Mac 上打包

需要 Xcode 15 或更新版本。在本目录运行：

```bash
chmod +x build-ipa.sh
./build-ipa.sh
```

生成的是 `TapTipFree-unsigned.ipa`。

也可以直接用 Xcode 打开 `TapTipFree.xcodeproj`，选择自己的开发团队和真机后运行。

## 安装说明

云端生成的是**未签名 IPA**，iPhone 不能直接安装。需要用你自己的 Apple ID 通过 AltStore、SideStore 或 Sideloadly 等工具签名安装；免费 Apple ID 签名的应用通常 7 天后需要重新签名。若有付费 Apple Developer 账号，也可以在 Xcode 中配置签名后导出或通过 TestFlight 分发。

不要把 Apple ID 密码、证书私钥或描述文件发给不可信的人或网站。

## 功能

- 内置网页浏览器，支持打开和刷新网页
- 点击网页添加多个带编号的点位标记
- “添加点位 / 操作网页”两种模式，避免添加点位时误点网页链接
- 单点、循环、随机、同时四种模式
- 0.1–10 秒点击间隔
- 可设置点击次数，0 表示不限
- 实时显示累计点击数，达到次数后自动停止
- 最低系统：iOS 17.0
- Bundle Identifier：`app.taptip.free`（签名工具可能会自动修改）

## 限制

- 只能点击应用内打开的网页，不能跨 App 或在游戏中点击。
- 有些网页按钮不响应 DOM 合成点击事件，或有验证码、限流和自动化检测，可能无法正常连点。
- 请遵守目标网站的服务条款，不要用于刷量、作弊或侵犯他人权益。
