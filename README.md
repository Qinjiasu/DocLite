# DocLite

**文件压缩与 PDF 工具 · 指定体积压缩 · 图片转 PDF · PDF 合并与瘦身**：`$0.99` 终身买断的纯本地离线工具 iOS App（免费下载，$0.99 非消耗型内购解锁 Pro）。

| | |
|---|---|
| Bundle ID | `com.qgg.doclite` |
| SKU | `com-qgg-doclite` |
| 显示名称 | DocLite（zh-Hans 商店名 `DocLite - 文件压缩`，en-US `DocLite: PDF & Photo Compress`） |
| 最低系统 | iOS 17.0（仅 iPhone 竖屏） |
| Swift | 5.0（Xcode 26 / `macos-15` runner，`SWIFT_STRICT_CONCURRENCY: minimal`） |
| 工程生成 | XcodeGen（`project.yml`） |
| Team ID | `A24PNS4YTS` |
| ASC App ID | `6849862977` |
| 内购 | `com.qgg.doclite.pro.lifetime`（ASC IAP ID `6849863068`，非消耗型 `$0.99` 终身买断，175 地区，家人共享） |
| 描述文件 | `DocLite AppStore`（`IOS_APP_STORE`，ID `7J3KGW35F2`，UUID `5b2b8ea8-fdf9-4271-99da-72a4adecefde`） |
| 支持邮箱 | gegesuiyuan@gmail.com |
| 常驻入口 | `https://x.com/Qgg1688` |
| 官网（Pages） | <https://qinjiasu.github.io/DocLite/> |

## 功能

- **🎯 指定体积压缩（`PhotoCompressView`）**：`PhotosPicker` 单图选择 + 2 张内置代码绘制高分辨示例扫描件（证件扫描件 / A4 合同页，2133×3017）；4 档预设 `200 KB / 500 KB / 1 MB / 2 MB` + Pro 自定义 KB（50–5000 KB 滑杆 / 数字输入）。`CompressionEngine` 用 `ImageIO` JPEG 编码 + `Core Graphics` 重绘，先在 q=0.95 试压，超标后在 0.32–0.95 之间二分 8 次；质量到下限仍超标则按 0.86 等比微缩长边（最多 16 轮、下限 220px），保证输出 `≤ 目标 KB`。界面展示原图 / 压缩后对比、原大小 → 压缩后大小（节省 %、实际像素、JPEG 质量），保存到相册（`PHPhotoLibrary` add-only，保留压缩后的原始 JPEG 字节）或系统分享 JPEG 文件。Pro 批量导出：一次最多 12 张照片压缩并一键全部存入相册。
- **📑 图片转 PDF（`ImageToPDFView`）**：`PhotosPicker` 多选 + 内置 2 页示例；页面列表可上移 / 下移调序、删除；A4 纵向 / 原图尺寸自适应；页边距无 / 小（18pt）/ 中（36pt）；整份 PDF 体积上限（不限 / 500 KB / 1 MB / 2 MB）。使用 `UIGraphicsPDFRenderer` 原生生成标准多页 `.pdf`，`ShareLink` 导出。免费版最多 3 页，Pro 无限页。设了体积上限时按每页预算调用 `CompressionEngine` 压缩并最多 5 轮逼近目标。
- **🔗 PDF 合并与瘦身（`PDFToolsView`）**：`fileImporter(allowedContentTypes: [.pdf], allowsMultipleSelection: true)` 导入本地多份 `.pdf` + 内置 2 份示例 PDF（由示例扫描件现场生成）；文档可调序 / 删除。**合并**：`PDFDocument` 逐页合并并导出；**合并并瘦身**：`PDFKit` 逐页光栅化（长边 ≤ 2200px）→ JPEG 重采样 → `UIGraphicsPDFRenderer` 重构新 PDF，匹配 `200 KB / 500 KB / 1 MB / 2 MB` 或 Pro 自定义 KB，展示原大小 → 压缩后大小（节省 %、页数、质量）并 `ShareLink` 导出。免费版 2 页内可用，Pro 无限页。
- **⚙️ 设置与付费墙（`SettingsView` / `ProPaywallView`）**：StoreKit 2 购买 / 恢复购买（`com.qgg.doclite.pro.lifetime`）；出厂六件套（白天 / 夜晚 / 跟随系统、中英文实时切换、@Qgg1688 入口、反馈邮箱 `gegesuiyuan@gmail.com`、纯自愿推荐分享含 1080×1350 推荐图、去评分 `requestReview` + App Store 评分页 `id6849862977`）、本机五星评分卡。
- **免费 vs Pro**：免费可用 4 档目标压缩 + 基础图片转 PDF（≤3 页）+ 2 页内 PDF 合并与压缩；Pro（`$0.99` 终身）解锁自定义精确 KB（50–5000 KB）、无限页图片转 PDF、无限页 PDF 合并与逐页重采样瘦身、批量导出（最多 12 张）。
- **隐私**：零联网业务代码、零第三方 SDK、零账号；照片与 PDF 只在内存中处理；`PrivacyInfo.xcprivacy` 声明 UserDefaults（CA92.1）、不收集、不追踪；仅相册读写权限（`NSPhotoLibraryUsageDescription` / `NSPhotoLibraryAddUsageDescription`）；`ITSAppUsesNonExemptEncryption=false`。

## 构建

```bash
brew install xcodegen
cd DocLite
xcodegen generate
open DocLite.xcodeproj        # Signing & Capabilities 里选 Team A24PNS4YTS
```

静态自检（不需要 Xcode）：

```bash
python3 ../_checks/swiftcheck.py $(find Sources -name "*.swift")   # tree-sitter 语法：0 错误
python3 scripts/symbol_check.py                                    # 符号 / 本地化键交叉检查
python3 scripts/make_icon.py                                       # 重新生成 1024 图标
```

云端签名编译走 `Qinjiasu/ValuesCalc` 的 Actions（`scripts/release_all.sh` 已加入 `DocLite`：`com.qgg.doclite` / `DocLite AppStore` / `profiles/DocLite_AppStore.mobileprovision`，并固定构建号 `451`）。把 `scripts/APPS.txt` 改成 `DocLite` 推送即可，跑完复位为 `ValuesCalc`。

## 目录

| 路径 | 内容 |
|---|---|
| `Sources/DocLiteApp.swift` | `@main`、环境注入（Appearance / StoreManager / ToastCenter） |
| `Sources/Support/` | `Theme`、`Appearance`、`L10n`、`ColorHex`、`Haptics`、`AppLinks`、`ImageUtil` |
| `Sources/Services/` | `StoreManager`（StoreKit 2）、`PhotoSaver`（PHPhotoLibrary） |
| `Sources/Models/` | `CompressionEngine`、`PDFEngine`、`SampleDocs`、`SharePosterRenderer` |
| `Sources/Views/` | `ContentView`、`PhotoCompressView`、`ImageToPDFView`、`PDFToolsView`、`SettingsView`、`PaywallView`、`Components` |
| `Resources/` | `Info.plist`、`PrivacyInfo.xcprivacy`、`Assets.xcassets`（AppIcon / AccentColor）、`en.lproj` / `zh-Hans.lproj` |
| `docs/` | GitHub Pages 三页（`index.html` / `privacy-policy.html` / `support.html`）+ `icon.png` + `.nojekyll` |
| `scripts/` | `make_icon.py`、`symbol_check.py` |
