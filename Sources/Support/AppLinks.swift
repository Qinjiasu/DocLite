import Foundation

/// 应用里所有对外的地址，集中一处，方便核对。
enum AppLinks {
    static let xProfile = "https://x.com/Qgg1688"
    static let site = "https://qinjiasu.github.io/DocLite/"
    static let privacy = "https://qinjiasu.github.io/DocLite/privacy-policy.html"
    static let support = "https://qinjiasu.github.io/DocLite/support.html"
    static let mail = "gegesuiyuan@gmail.com"

    /// App Store 上的数字 ID（App Store Connect 建档后填入）。
    static let appStoreID = "6849862977"

    static var mailto: URL? {
        URL(string: "mailto:\(mail)?subject=DocLite%20Feedback")
    }

    static var xURL: URL? { URL(string: xProfile) }
    static var siteURL: URL? { URL(string: site) }
    static var privacyURL: URL? { URL(string: privacy) }
    static var supportURL: URL? { URL(string: support) }
    static var ratingURL: URL? {
        URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")
    }
    static var storeURL: URL? {
        URL(string: "https://apps.apple.com/app/id\(appStoreID)")
    }
}

/// 推荐给朋友的固定文案：讲清 App 能做什么，附作者的 𝕏。
/// 分享永远是自愿的：不分享也照旧能用全部功能。
enum Invite {
    static var message: String {
        if L10n.isChinese {
            return """
            DocLite 文件压缩与 PDF 工具：照片精准压到 200 KB / 500 KB / 1 MB / 2 MB，多图一键转标准 PDF，PDF 合并与逐页瘦身，全程本地离线不上传。iOS 版 $0.99 一次买断，无订阅。
            作者 𝕏 @Qgg1688：https://x.com/Qgg1688
            """
        }
        return """
        DocLite — compress photos to an exact target size (200 KB / 500 KB / 1 MB / 2 MB), turn images into a standard multi-page PDF, merge and shrink PDFs, 100% on-device and offline. $0.99 one-time on iOS, no subscription.
        By @Qgg1688 on X: https://x.com/Qgg1688
        """
    }
}
