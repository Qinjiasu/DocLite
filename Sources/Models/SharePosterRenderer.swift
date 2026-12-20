import UIKit

/// 纯自愿的推荐图（1080×1350）：夜蓝渐变 + 文件插画 + 四个卖点 + $0.99 买断说明。
/// 只是分享时的一张海报，不挂任何解锁条件。
enum SharePosterRenderer {
    private static func c(_ hex: String, _ alpha: CGFloat = 1) -> UIColor {
        UIColor(hex: hex, alpha: alpha)
    }

    private static func font(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: weight)
    }

    private static func serif(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        if let descriptor = base.fontDescriptor.withDesign(.serif) {
            return UIFont(descriptor: descriptor, size: size)
        }
        return base
    }

    static func render() -> UIImage {
        let size = CGSize(width: 1080, height: 1350)
        let chinese = L10n.isChinese
        return ImageUtil.render(size: size, scale: 1) { ctx, _ in
            let full = CGRect(x: 0, y: 0, width: 1080, height: 1350)
            ImageUtil.linearGradient(ctx, rect: full, colors: [c("0E1117"), c("141A26"), c("0B0D12")],
                                     locations: [0, 0.55, 1])
            ImageUtil.radialGlow(ctx, center: CGPoint(x: 1080 * 0.84, y: 1350 * 0.12), radius: 1080 * 0.72,
                                 color: c("5482FF", 0.55))
            ImageUtil.radialGlow(ctx, center: CGPoint(x: 1080 * 0.08, y: 1350 * 0.94), radius: 1080 * 0.6,
                                 color: c("FFCD78", 0.20))

            // 文件插画
            ctx.saveGState()
            ctx.translateBy(x: 806, y: 468)
            ctx.rotate(by: -0.09)
            ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 42, color: c("000000", 0.45).cgColor)
            ImageUtil.fillRounded(ctx, CGRect(x: -172, y: -222, width: 344, height: 444), radius: 28, color: c("FAF7F0"))
            ctx.setShadow(offset: .zero, blur: 0, color: nil)
            ImageUtil.fillRounded(ctx, CGRect(x: -132, y: -172, width: 112, height: 16), radius: 8, color: c("1F4FD8"))
            ImageUtil.drawText(chinese ? "合同扫描件" : "Contract scan", in: ctx, x: -132, y: -108 + 15,
                               font: font(30, .heavy), color: c("20242B"))
            for i in 0..<5 {
                let width: CGFloat = i == 4 ? 150 : 264
                ImageUtil.fillRounded(ctx, CGRect(x: -132, y: -66 + CGFloat(i) * 32, width: width, height: 10),
                                      radius: 5, color: c("282D37", 0.26))
            }
            ImageUtil.fillRounded(ctx, CGRect(x: -132, y: 104, width: 196, height: 60), radius: 30, color: c("111214"))
            ImageUtil.drawText("≤ 200 KB", in: ctx, x: -110, y: 134, font: font(30, .heavy), color: .white)
            ctx.restoreGState()

            // 品牌
            ImageUtil.drawText("DocLite", in: ctx, x: 80, y: 112 + 24, font: serif(46, .heavy), color: .white)
            ImageUtil.drawText(chinese ? "文件压缩 · PDF 工具" : "File compression · PDF tools", in: ctx,
                               x: 82, y: 154 + 13, font: font(25, .semibold), color: c("FFFFFF", 0.62))

            // 大标题
            let lines = chinese ? ["把文件压到", "指定大小"] : ["Compress to", "the exact size"]
            ImageUtil.drawText(lines[0], in: ctx, x: 80, y: 660 + 45, font: font(78, .heavy), color: .white)
            ImageUtil.drawText(lines[1], in: ctx, x: 80, y: 752 + 45, font: font(78, .heavy), color: c("9DBCFF"))

            let bullets: [String] = chinese
                ? ["指定体积压缩：200 KB / 500 KB / 1 MB / 2 MB",
                   "多图一键转标准 PDF",
                   "PDF 合并与瘦身，逐页重采样",
                   "100% 本地离线 · $0.99 一次买断，无订阅"]
                : ["Target compression: 200 KB / 500 KB / 1 MB / 2 MB",
                   "Turn images into a standard multi-page PDF",
                   "Merge & shrink PDFs, page by page",
                   "100% on-device · $0.99 one-time, no subscription"]
            for (index, line) in bullets.enumerated() {
                let by = 866 + CGFloat(index) * 64
                ctx.setFillColor(c("6E9BFF").cgColor)
                ctx.fillEllipse(in: CGRect(x: 92 - 7, y: by - 10 - 7, width: 14, height: 14))
                ImageUtil.drawText(line, in: ctx, x: 116, y: by, font: font(29, .semibold), color: c("FFFFFF", 0.9))
            }

            ctx.setFillColor(c("FFFFFF", 0.14).cgColor)
            ctx.fill(CGRect(x: 80, y: 1350 - 148, width: 1080 - 160, height: 1.5))
            ImageUtil.drawText("@Qgg1688 · x.com/Qgg1688", in: ctx, x: 82, y: 1350 - 88,
                               font: font(30, .bold), color: c("FFFFFF", 0.86))
            ImageUtil.drawText("DocLite 1.0", in: ctx, x: 1080 - 82, y: 1350 - 88,
                               font: font(24, .semibold), color: c("FFFFFF", 0.5), align: .right)
        }
    }
}
