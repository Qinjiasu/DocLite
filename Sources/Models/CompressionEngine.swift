import CoreGraphics
import ImageIO
import UIKit

/// 一次压缩的结果：字节、可预览图片、实际质量、像素尺寸。
struct CompressResult {
    let data: Data
    let image: UIImage
    let quality: CGFloat
    let pixelWidth: Int
    let pixelHeight: Int

    var byteCount: Int { data.count }
}

/// 指定体积压缩内核：先用二分迭代 JPEG 质量 q，质量低到下限仍超标时再等比微缩长边。
/// 全程用 ImageIO 编码 + Core Graphics 绘制，纯本地、可在后台线程执行。
enum CompressionEngine {
    /// 质量下限：低于此值不再继续压 q，而是等比微缩，观感更干净。
    static let minQuality: CGFloat = 0.32
    static let maxQuality: CGFloat = 0.95

    // MARK: - Public

    /// 将图片压缩到不超过 `targetKB` KB（1 KB = 1024 字节），尽量保留最高画质。
    static func compress(_ image: UIImage, targetKB: Int, maxEdge: CGFloat = 2500) -> CompressResult? {
        let targetBytes = max(1024, targetKB * 1024)
        guard let base = normalizedCGImage(image, maxEdge: maxEdge) else { return nil }
        var w = base.width
        var h = base.height
        var smallest: CompressResult? = nil

        for _ in 0..<16 {
            guard let work = scaledCGImage(base, width: w, height: h) else { break }

            // 1) 最高质量就达标
            if let hi = jpegData(cgImage: work, quality: maxQuality), hi.count <= targetBytes {
                return CompressResult(data: hi, image: UIImage(cgImage: work, scale: 1, orientation: .up),
                                      quality: maxQuality, pixelWidth: w, pixelHeight: h)
            }

            // 2) 质量下限能达标 → 在 [minQuality, 0.95] 里二分 8 次
            if let lo = jpegData(cgImage: work, quality: minQuality), lo.count <= targetBytes {
                var a = minQuality
                var b = maxQuality
                var bestData = lo
                var bestQ = minQuality
                for _ in 0..<8 {
                    let mid = (a + b) / 2
                    if let mb = jpegData(cgImage: work, quality: mid), mb.count <= targetBytes {
                        a = mid
                        bestData = mb
                        bestQ = mid
                    } else {
                        b = mid
                    }
                }
                return CompressResult(data: bestData, image: UIImage(cgImage: work, scale: 1, orientation: .up),
                                      quality: bestQ, pixelWidth: w, pixelHeight: h)
            } else if let lo = jpegData(cgImage: work, quality: minQuality) {
                smallest = CompressResult(data: lo, image: UIImage(cgImage: work, scale: 1, orientation: .up),
                                          quality: minQuality, pixelWidth: w, pixelHeight: h)
            }

            // 3) 等比微缩长边再试
            if min(w, h) <= 220 { break }
            w = max(1, Int((Double(w) * 0.86).rounded()))
            h = max(1, Int((Double(h) * 0.86).rounded()))
        }
        return smallest
    }

    /// 按固定质量编码一张 JPEG（可选限制长边），用于不设体积上限的 PDF 与分享图。
    static func encode(_ image: UIImage, quality: CGFloat, maxEdge: CGFloat = 2400) -> CompressResult? {
        guard let cg = normalizedCGImage(image, maxEdge: maxEdge),
              let data = jpegData(cgImage: cg, quality: quality) else { return nil }
        return CompressResult(data: data, image: UIImage(cgImage: cg, scale: 1, orientation: .up),
                              quality: quality, pixelWidth: cg.width, pixelHeight: cg.height)
    }

    /// 把 UIImage 合法地转正、铺白底、限制长边，得到 scale = 1 的 CGImage。
    static func normalizedCGImage(_ image: UIImage, maxEdge: CGFloat) -> CGImage? {
        let pixelW = image.size.width * image.scale
        let pixelH = image.size.height * image.scale
        guard pixelW > 0, pixelH > 0 else { return nil }
        let factor = min(1, maxEdge / max(pixelW, pixelH))
        let w = max(1, Int((pixelW * factor).rounded()))
        let h = max(1, Int((pixelH * factor).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: format)
        let out = renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            image.draw(in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return out.cgImage
    }

    // MARK: - Helpers

    static func scaledCGImage(_ base: CGImage, width: Int, height: Int) -> CGImage? {
        if width == base.width && height == base.height { return base }
        return drawCGImage(base, width: width, height: height)
    }

    static func drawCGImage(_ base: CGImage, width: Int, height: Int) -> CGImage? {
        guard width > 0, height > 0 else { return nil }
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: colorSpace,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.setFillColor(UIColor.white.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.draw(base, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage()
    }

    static func jpegData(cgImage: CGImage, quality: CGFloat) -> Data? {
        let output = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(output, "public.jpeg" as CFString, 1, nil) else {
            return nil
        }
        let options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: max(0, min(1, quality))]
        CGImageDestinationAddImage(dest, cgImage, options as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return output as Data
    }
}

/// 体积格式化小工具（与 Mini-App 口径一致）。
enum SizeFormat {
    static func text(_ bytes: Int) -> String {
        let value = max(0, bytes)
        if value >= 1_048_576 {
            return String(format: "%.2f MB", Double(value) / 1_048_576)
        }
        if value >= 1024 {
            return "\(Int((Double(value) / 1024).rounded())) KB"
        }
        return "\(value) B"
    }

    static func parts(_ bytes: Int) -> (num: String, unit: String) {
        let value = max(0, bytes)
        if value >= 1_048_576 {
            return (String(format: "%.2f", Double(value) / 1_048_576), "MB")
        }
        if value >= 1024 {
            return ("\(Int((Double(value) / 1024).rounded()))", "KB")
        }
        return ("\(value)", "B")
    }

    static func targetLabel(_ kb: Int) -> String {
        if kb == 1024 { return "1 MB" }
        if kb == 2048 { return "2 MB" }
        return "\(kb) KB"
    }
}
