import CoreGraphics
import CoreImage
import UIKit

/// 全 App 共用的图片与绘制工具：统一方向/缩放、高清离屏渲染、渐变与圆角路径。
enum ImageUtil {
    /// Redraw an image upright and shrink it so its longest side is at most `maxSide`.
    /// The returned image always has `scale = 1`, so `size` equals its pixel size.
    static func normalized(_ image: UIImage, maxSide: CGFloat = 2400) -> UIImage {
        let pixelSize = CGSize(width: image.size.width * image.scale, height: image.size.height * image.scale)
        guard pixelSize.width > 0, pixelSize.height > 0 else { return image }
        let factor = min(1, maxSide / max(pixelSize.width, pixelSize.height))
        let target = CGSize(width: max(1, (pixelSize.width * factor).rounded()),
                            height: max(1, (pixelSize.height * factor).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        return renderer.image { context in
            if image.cgImage != nil {
                image.draw(in: CGRect(origin: .zero, size: target))
            } else if let ci = image.ciImage ?? CIImage(image: image) {
                let ciContext = CIContext()
                if let cg = ciContext.createCGImage(ci, from: ci.extent) {
                    UIImage(cgImage: cg, scale: 1, orientation: image.imageOrientation)
                        .draw(in: CGRect(origin: .zero, size: target))
                }
            }
        }
    }

    /// Off-screen render at `scale` (1 = logical size, 2+ = HD export).
    /// Inside the closure everything is drawn in logical coordinates with a top-left origin.
    static func render(size: CGSize, scale: CGFloat = 1, opaque: Bool = true,
                       _ draw: (CGContext, CGSize) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = max(1, scale)
        format.opaque = opaque
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            let ctx = context.cgContext
            draw(ctx, size)
        }
    }

    /// Where a source image lands when aspect-filled into `rect`.
    static func aspectFillRect(source: CGSize, in rect: CGRect) -> CGRect {
        guard source.width > 0, source.height > 0 else { return rect }
        let sourceRatio = source.height / source.width
        let destRatio = rect.height / rect.width
        if sourceRatio > destRatio {
            let height = rect.width * sourceRatio
            return CGRect(x: rect.minX, y: rect.minY - (height - rect.height) / 2,
                          width: rect.width, height: height)
        } else {
            let width = rect.height / sourceRatio
            return CGRect(x: rect.minX - (width - rect.width) / 2, y: rect.minY,
                          width: width, height: rect.height)
        }
    }

    /// Draw `image` so it fills `rect`, clipped to the rounded rectangle when a radius is given.
    static func drawAspectFill(_ ctx: CGContext, image: UIImage, in rect: CGRect, cornerRadius: CGFloat = 0) {
        ctx.saveGState()
        if cornerRadius > 0 {
            let path = UIBezierPath(roundedRect: rect, cornerRadius: min(cornerRadius, min(rect.width, rect.height) / 2))
            ctx.addPath(path.cgPath)
            ctx.clip()
        } else {
            ctx.clip(to: rect)
        }
        let target = aspectFillRect(source: image.size, in: rect)
        image.draw(in: target)
        ctx.restoreGState()
    }

    /// Crop a scale-1, upright image to a pixel rect (clamped to bounds).
    static func crop(_ image: UIImage, to pixelRect: CGRect) -> UIImage? {
        guard let cg = image.cgImage else { return nil }
        let bounds = CGRect(x: 0, y: 0, width: cg.width, height: cg.height)
        let rect = pixelRect.integral.intersection(bounds)
        guard rect.width >= 1, rect.height >= 1, let cut = cg.cropping(to: rect) else { return nil }
        return UIImage(cgImage: cut, scale: 1, orientation: .up)
    }

    static func linearGradient(_ ctx: CGContext, rect: CGRect, colors: [UIColor], locations: [CGFloat]) {
        let cgColors = colors.map { $0.cgColor } as CFArray
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: space, colors: cgColors, locations: locations) else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.drawLinearGradient(gradient,
                               start: CGPoint(x: rect.minX, y: rect.minY),
                               end: CGPoint(x: rect.maxX, y: rect.maxY),
                               options: [])
        ctx.restoreGState()
    }

    static func linearGradient(_ ctx: CGContext, from: CGPoint, to: CGPoint, rect: CGRect,
                               colors: [UIColor], locations: [CGFloat]) {
        let cgColors = colors.map { $0.cgColor } as CFArray
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: space, colors: cgColors, locations: locations) else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.drawLinearGradient(gradient, start: from, end: to, options: [])
        ctx.restoreGState()
    }

    static func radialGlow(_ ctx: CGContext, center: CGPoint, radius: CGFloat, color: UIColor) {
        let cgColors = [color.cgColor, color.withAlphaComponent(0).cgColor] as CFArray
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: space, colors: cgColors, locations: [0, 1]) else { return }
        ctx.saveGState()
        ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                               endCenter: center, endRadius: radius, options: [])
        ctx.restoreGState()
    }

    static func roundedPath(_ rect: CGRect, radius: CGFloat) -> UIBezierPath {
        let r = max(0, min(radius, min(rect.width, rect.height) / 2))
        return UIBezierPath(roundedRect: rect, cornerRadius: r)
    }

    static func fillRounded(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, color: UIColor) {
        ctx.saveGState()
        ctx.setFillColor(color.cgColor)
        ctx.addPath(roundedPath(rect, radius: radius).cgPath)
        ctx.fillPath()
        ctx.restoreGState()
    }

    static func strokeRounded(_ ctx: CGContext, _ rect: CGRect, radius: CGFloat, color: UIColor, lineWidth: CGFloat) {
        ctx.saveGState()
        ctx.setStrokeColor(color.cgColor)
        ctx.setLineWidth(lineWidth)
        ctx.addPath(roundedPath(rect, radius: radius).cgPath)
        ctx.strokePath()
        ctx.restoreGState()
    }

    /// Draw one line of text centred on `y` (text baseline roughly middle) in the current context.
    static func drawText(_ text: String, in ctx: CGContext, x: CGFloat, y: CGFloat, font: UIFont,
                         color: UIColor, align: NSTextAlignment = .left) {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let string = text as NSString
        let size = string.size(withAttributes: attrs)
        var drawX = x
        if align == .center { drawX = x - size.width / 2 }
        else if align == .right { drawX = x - size.width }
        string.draw(at: CGPoint(x: drawX, y: y - size.height / 2), withAttributes: attrs)
    }
}
