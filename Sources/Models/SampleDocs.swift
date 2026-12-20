import CoreGraphics
import UIKit

/// 内置示例扫描件：两页由代码在本地实时绘制的高分辨率「证件扫描件 / A4 合同页」。
/// 画面中的姓名、住址、号码与印章均为虚构示例，不代表任何真实个人或机构。
struct SampleImage: Identifiable {
    let id: Int
    let nameKey: String
    let image: UIImage
    let jpegData: Data

    var byteCount: Int { jpegData.count }
}

enum SampleDocs {
    private static var cache: [Int: SampleImage] = [:]
    private static let lock = NSLock()

    /// 同步拿到两张示例扫描件（第一次调用时绘制，耗时约一秒；建议先放到后台线程）。
    static func samples() -> [SampleImage] {
        lock.lock()
        defer { lock.unlock() }
        if cache.isEmpty {
            for id in 1...2 {
                if let s = buildSample(id: id) {
                    cache[id] = s
                }
            }
        }
        return [1, 2].compactMap { cache[$0] }
    }

    static func sample(id: Int) -> SampleImage? {
        samples().first { $0.id == id }
    }

    private static func buildSample(id: Int) -> SampleImage? {
        let ui: UIImage?
        if id == 1 {
            ui = drawIDScan()
        } else {
            ui = drawContract()
        }
        guard let ui, let cg = ui.cgImage,
              let data = CompressionEngine.jpegData(cgImage: cg, quality: 0.95),
              let decoded = UIImage(data: data) else { return nil }
        return SampleImage(id: id, nameKey: id == 1 ? "ID scan" : "A4 contract",
                           image: decoded, jpegData: data)
    }

    // MARK: - Drawing helpers

    private static func sys(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: weight)
    }

    private static func mono(_ size: CGFloat, _ weight: UIFont.Weight = .bold) -> UIFont {
        UIFont.monospacedSystemFont(ofSize: size, weight: weight)
    }

    private static func rgb(_ hex: String, _ alpha: CGFloat = 1) -> UIColor {
        UIColor(hex: hex, alpha: alpha)
    }

    private static func seeded(_ seed: UInt32) -> () -> CGFloat {
        var s = seed
        return {
            s = s &* 1664525 &+ 1013904223
            return CGFloat(s) / 4294967296.0
        }
    }

    private static func drawText(_ text: String, x: CGFloat, y: CGFloat, font: UIFont, color: UIColor,
                                 align: NSTextAlignment = .left, in ctx: CGContext) {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let ns = text as NSString
        let width = ns.size(withAttributes: attrs).width
        var drawX = x
        if align == .center { drawX = x - width / 2 }
        else if align == .right { drawX = x - width }
        ns.draw(at: CGPoint(x: drawX, y: y), withAttributes: attrs)
    }

    private static func letterSpaced(_ text: String, x: CGFloat, y: CGFloat, spacing: CGFloat,
                                     font: UIFont, color: UIColor, in ctx: CGContext) {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        var cursor = x
        for ch in text {
            let piece = String(ch) as NSString
            piece.draw(at: CGPoint(x: cursor, y: y), withAttributes: attrs)
            cursor += piece.size(withAttributes: attrs).width + spacing
        }
    }

    @discardableResult
    private static func wrapText(_ text: String, x: CGFloat, y: CGFloat, maxWidth: CGFloat,
                                 lineHeight: CGFloat, maxLines: Int = 0, font: UIFont, color: UIColor,
                                 in ctx: CGContext) -> CGFloat {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        var line = ""
        var cursorY = y
        var lines = 0
        for ch in text {
            if ch == "\n" {
                (line as NSString).draw(at: CGPoint(x: x, y: cursorY), withAttributes: attrs)
                cursorY += lineHeight
                line = ""
                lines += 1
                if maxLines > 0 && lines >= maxLines { return cursorY }
                continue
            }
            let candidate = line + String(ch)
            if (candidate as NSString).size(withAttributes: attrs).width > maxWidth {
                (line as NSString).draw(at: CGPoint(x: x, y: cursorY), withAttributes: attrs)
                cursorY += lineHeight
                line = String(ch)
                lines += 1
                if maxLines > 0 && lines >= maxLines { return cursorY }
            } else {
                line = candidate
            }
        }
        if !line.isEmpty {
            (line as NSString).draw(at: CGPoint(x: x, y: cursorY), withAttributes: attrs)
            cursorY += lineHeight
        }
        return cursorY
    }

    private static func linearFill(_ ctx: CGContext, rect: CGRect, colors: [UIColor],
                                   locations: [CGFloat], from: CGPoint, to: CGPoint) {
        let cgColors = colors.map { $0.cgColor } as CFArray
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: space, colors: cgColors, locations: locations) else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.drawLinearGradient(gradient, start: from, end: to, options: [])
        ctx.restoreGState()
    }

    private static func paperBase(_ ctx: CGContext, w: CGFloat, h: CGFloat, rand: () -> CGFloat) {
        let full = CGRect(x: 0, y: 0, width: w, height: h)
        linearFill(ctx, rect: full, colors: [rgb("FBF9F4"), rgb("F6F3EC"), rgb("EFECE4")],
                   locations: [0, 0.5, 1], from: .zero, to: CGPoint(x: w, y: h))
        for _ in 0..<26000 {
            let gx: CGFloat = rand() * w
            let gy: CGFloat = rand() * h
            let size: CGFloat = 0.6 + rand() * 1.8
            let dark: Bool = rand() < 0.5
            let alpha: CGFloat = dark ? (0.03 + rand() * 0.075) : (0.045 + rand() * 0.095)
            let color: UIColor = dark ? rgb("46423C", alpha) : rgb("FFFFFF", alpha)
            color.setFill()
            ctx.fill(CGRect(x: gx, y: gy, width: size, height: size))
        }
        for _ in 0..<380 {
            let x1: CGFloat = rand() * w
            let y1: CGFloat = rand() * h
            let len: CGFloat = 8 + rand() * 26
            let ang: CGFloat = rand() * CGFloat.pi
            let stroke = rgb("786E62", 0.025 + rand() * 0.04)
            ctx.setStrokeColor(stroke.cgColor)
            ctx.setLineWidth(0.8)
            ctx.move(to: CGPoint(x: x1, y: y1))
            ctx.addLine(to: CGPoint(x: x1 + cos(ang) * len, y: y1 + sin(ang) * len))
            ctx.strokePath()
        }
    }

    private static func drawSeal(_ ctx: CGContext, cx: CGFloat, cy: CGFloat, r: CGFloat, rot: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: cx, y: cy)
        ctx.rotate(by: rot)
        ctx.setAlpha(0.78)
        let red = rgb("C2332B")
        ctx.setStrokeColor(red.cgColor)
        ctx.setFillColor(red.cgColor)
        let w1 = max(4, r * 0.075)
        ctx.setLineWidth(w1)
        ctx.strokeEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
        let w2 = max(2, r * 0.035)
        let inner = r * 0.82
        ctx.setLineWidth(w2)
        ctx.strokeEllipse(in: CGRect(x: -inner, y: -inner, width: inner * 2, height: inner * 2))

        let star = UIBezierPath()
        let outer = r * 0.30
        let centerY: CGFloat = -r * 0.17
        for i in 0..<10 {
            let rr: CGFloat = (i % 2 == 0) ? outer : outer * 0.42
            let ang: CGFloat = -CGFloat.pi / 2 + CGFloat(i) * CGFloat.pi / 5
            let px = cos(ang) * rr
            let py = centerY + sin(ang) * rr
            if i == 0 { star.move(to: CGPoint(x: px, y: py)) } else { star.addLine(to: CGPoint(x: px, y: py)) }
        }
        star.close()
        star.fill()

        let f1 = sys(r * 0.25, .bold)
        let f2 = mono(r * 0.145, .bold)
        drawText("示例专用章", x: 0, y: r * 0.28, font: f1, color: red, align: .center, in: ctx)
        drawText("SAMPLE SEAL", x: 0, y: r * 0.54, font: f2, color: red, align: .center, in: ctx)
        ctx.restoreGState()
    }

    // MARK: - Sample 01 · ID scan (2133 × 3017)

    private static func drawIDScan() -> UIImage? {
        let W: CGFloat = 1240
        let H: CGFloat = 1754
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.72
        format.opaque = true
        let rand = seeded(20261220)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: format)
        return renderer.image { rc in
            let ctx = rc.cgContext
            paperBase(ctx, w: W, h: H, rand: rand)
            idHeader(ctx, w: W)
            let card = idCardRect(w: W)
            idCardBody(ctx, card: card, rand: rand)
            idFields(ctx, card: card)
            idBarcode(ctx, card: card, w: W, h: H, rand: rand)
        }
    }

    private static func idHeader(_ ctx: CGContext, w: CGFloat) {
        let shade = UIColor(hex: "28344A", alpha: 0.10)
        let clear = UIColor(hex: "28344A", alpha: 0)
        let topRect = CGRect(x: 0, y: 0, width: w, height: 614)
        linearFill(ctx, rect: topRect, colors: [shade, clear], locations: [0, 0.6],
                   from: .zero, to: CGPoint(x: w * 0.55, y: 614))
        let dark = rgb("1A2636")
        let grey = rgb("6A7380")
        let titleFont = sys(46, .bold)
        let subFont = sys(22, .semibold)
        drawText("身份证扫描件", x: 120, y: 112, font: titleFont, color: dark, in: ctx)
        drawText("ID CARD SCAN · 示例文件（由程序绘制，非真实证件）", x: 120, y: 174,
                 font: subFont, color: grey, in: ctx)
        ctx.setFillColor(rgb("C7CDD6").cgColor)
        ctx.fill(CGRect(x: 120, y: 226, width: w - 240, height: 2))
    }

    private static func idCardRect(w: CGFloat) -> CGRect {
        let x: CGFloat = 120
        let y: CGFloat = 304
        let cw: CGFloat = w - 240
        let ch: CGFloat = (cw / 1.585).rounded()
        return CGRect(x: x, y: y, width: cw, height: ch)
    }

    private static func idCardBody(_ ctx: CGContext, card: CGRect, rand: () -> CGFloat) {
        let cardPath = UIBezierPath(roundedRect: card, cornerRadius: 38)
        ctx.saveGState()
        let shadowColor = rgb("192841", 0.20)
        ctx.setShadow(offset: CGSize(width: 0, height: 12), blur: 28, color: shadowColor.cgColor)
        rgb("E3EEFA").setFill()
        cardPath.fill()
        ctx.restoreGState()

        ctx.saveGState()
        cardPath.addClip()
        let gx = card.minX
        let gy = card.minY
        let cw = card.width
        let ch = card.height
        linearFill(ctx, rect: card, colors: [rgb("ECF4FD"), rgb("D6E6F8"), rgb("E9F2FC")],
                   locations: [0, 0.5, 1], from: CGPoint(x: gx, y: gy), to: CGPoint(x: gx + cw, y: gy + ch))
        idCardWaves(ctx, card: card)
        ctx.restoreGState()

        rgb("3764A5", 0.5).setStroke()
        cardPath.lineWidth = 2.5
        cardPath.stroke()
        _ = rand
    }

    private static func idCardWaves(_ ctx: CGContext, card: CGRect) {
        let x = card.minX
        let y = card.minY
        let cw = card.width
        let ch = card.height
        for k in 0..<30 {
            let path = UIBezierPath()
            let fk = CGFloat(k)
            var px: CGFloat = 0
            while px <= cw {
                let t = px / cw
                let partA = sin(t * .pi * 2 * (1.2 + fk * 0.045) + fk * 0.9) * 26
                let partB = sin(t * .pi * 2 * 3.1 + fk * 0.4) * 10
                let py = partA + partB
                let offset = CGFloat(k - 15) * 11
                let pt = CGPoint(x: x + px, y: y + ch / 2 + py + offset)
                if px == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                px += 12
            }
            let alpha: CGFloat = 0.05 + CGFloat(k % 4) * 0.018
            rgb("376EB9", alpha).setStroke()
            path.lineWidth = 1.8
            path.stroke()
        }
        for d in 0..<44 {
            ctx.setStrokeColor(rgb("5082C8", 0.045).cgColor)
            ctx.setLineWidth(1)
            let offset = CGFloat(d) * 40
            ctx.move(to: CGPoint(x: x - 100 + offset, y: y + ch))
            ctx.addLine(to: CGPoint(x: x + offset, y: y))
            ctx.strokePath()
        }
    }

    private static func idFields(_ ctx: CGContext, card: CGRect) {
        let x = card.minX
        let y = card.minY
        let cw = card.width
        let ch = card.height

        // 头像框
        let pw: CGFloat = 250
        let ph: CGFloat = 318
        let px0 = x + 52
        let py0 = y + 56
        let photoRect = CGRect(x: px0, y: py0, width: pw, height: ph)
        let photoPath = UIBezierPath(roundedRect: photoRect, cornerRadius: 16)
        rgb("CBDDF1").setFill()
        photoPath.fill()
        ctx.saveGState()
        photoPath.addClip()
        linearFill(ctx, rect: photoRect, colors: [rgb("D7E6F6"), rgb("B4CBE5")],
                   locations: [0, 1], from: CGPoint(x: px0, y: py0), to: CGPoint(x: px0, y: py0 + ph))
        rgb("8AA5C2").setFill()
        let bodyW = pw * 0.96
        let bodyH: CGFloat = 300
        let bodyX = px0 + pw / 2 - bodyW / 2
        let bodyY = py0 + ph - 40
        ctx.fillEllipse(in: CGRect(x: bodyX, y: bodyY, width: bodyW, height: bodyH))
        let headX = px0 + pw / 2 - 60
        let headY = py0 + 64
        ctx.fillEllipse(in: CGRect(x: headX, y: headY, width: 120, height: 120))
        rgb("FFFFFF", 0.22).setFill()
        ctx.fillEllipse(in: CGRect(x: px0 + 10, y: py0 + 30, width: 120, height: 60))
        ctx.restoreGState()
        rgb("3764A5", 0.35).setStroke()
        photoPath.lineWidth = 2
        photoPath.stroke()

        // 文字字段
        let fx = px0 + pw + 52
        let fy = y + 96
        let labelColor = rgb("4E6A8C")
        let valueColor = rgb("132033")
        let labelFont = sys(26, .bold)
        let valueFont = sys(34, .bold)
        drawText("姓名", x: fx, y: fy, font: labelFont, color: labelColor, in: ctx)
        drawText("示 例 用 户", x: fx + 114, y: fy - 3, font: valueFont, color: valueColor, in: ctx)
        drawText("性别", x: fx, y: fy + 70, font: labelFont, color: labelColor, in: ctx)
        drawText("男", x: fx + 114, y: fy + 67, font: valueFont, color: valueColor, in: ctx)
        drawText("民族", x: fx + 256, y: fy + 70, font: labelFont, color: labelColor, in: ctx)
        drawText("汉", x: fx + 350, y: fy + 67, font: valueFont, color: valueColor, in: ctx)
        drawText("出生", x: fx, y: fy + 140, font: labelFont, color: labelColor, in: ctx)
        drawText("1990 年 01 月 01 日", x: fx + 114, y: fy + 137, font: valueFont, color: valueColor, in: ctx)
        drawText("住址", x: fx, y: fy + 210, font: labelFont, color: labelColor, in: ctx)
        drawText("演示省示例市测试路 100 号", x: fx + 114, y: fy + 207, font: valueFont, color: valueColor, in: ctx)
        drawText("8 栋 2 单元 301 室", x: fx + 114, y: fy + 249, font: valueFont, color: valueColor, in: ctx)

        // 公民身份号码
        let ny = y + ch - 72
        drawText("公民身份号码", x: x + 70, y: ny, font: labelFont, color: labelColor, in: ctx)
        letterSpaced("0000  0000  0000  0000", x: x + 296, y: ny - 4, spacing: 1.5,
                     font: mono(40, .heavy), color: rgb("10203A"), in: ctx)

        // SAMPLE 角标
        let tagRect = CGRect(x: x + cw - 282, y: y + 70, width: 224, height: 38)
        ImageUtil.fillRounded(ctx, tagRect, radius: 10, color: rgb("2864A0", 0.58))
        drawText("SAMPLE · 示例证件", x: x + cw - 266, y: y + 76, font: sys(20, .bold),
                 color: rgb("EAF2FB"), in: ctx)

        drawSeal(ctx, cx: x + cw - 140, cy: y + ch - 128, r: 86, rot: -0.22)
    }

    private static func idBarcode(_ ctx: CGContext, card: CGRect, w: CGFloat, h: CGFloat, rand: () -> CGFloat) {
        let x = card.minX
        let bx: CGFloat = 120
        let by = card.maxY + 92
        let bw: CGFloat = w - 240
        let bh: CGFloat = 86
        let outer = CGRect(x: bx - 10, y: by - 26, width: bw + 20, height: bh + 60)
        ImageUtil.fillRounded(ctx, outer, radius: 14, color: .white)
        ImageUtil.strokeRounded(ctx, outer, radius: 14, color: rgb("3C4655", 0.18), lineWidth: 2)

        var bxx: CGFloat = bx + 8
        let limit = bx + bw - 8
        while bxx < limit {
            let wbar: CGFloat = 1 + floor(rand() * 5)
            if bxx + wbar > limit { break }
            if rand() < 0.55 {
                ctx.setFillColor(rgb("141A24", 0.88).cgColor)
                ctx.fill(CGRect(x: bxx, y: by, width: wbar, height: bh))
            }
            bxx += wbar + 1 + floor(rand() * 3)
        }
        letterSpaced("DL-SAMPLE-2026-0000-0000", x: bx + 4, y: by + bh + 12, spacing: 4,
                     font: mono(20, .semibold), color: rgb("5E6875"), in: ctx)

        let note = "备注：本示例扫描件由 DocLite 在本地实时绘制，仅用于测试「指定体积压缩」效果。画面中的姓名、住址、号码与印章均为虚构示例，不代表任何真实个人或机构。"
        wrapText(note, x: 120, y: by + bh + 78, maxWidth: w - 240, lineHeight: 42, maxLines: 3,
                 font: sys(24, .semibold), color: rgb("4C5663"), in: ctx)

        let footerColor = rgb("9AA2AD")
        let footerFont = sys(20, .medium)
        drawText("DocLite · Canvas Sample 01 · 2133 × 3017 px", x: 120, y: h - 108,
                 font: footerFont, color: footerColor, in: ctx)
        drawText("SAMPLE · NOT A REAL DOCUMENT", x: w - 120, y: h - 108,
                 font: footerFont, color: footerColor, align: .right, in: ctx)
        _ = x
    }

    // MARK: - Sample 02 · A4 contract page (2133 × 3017)

    private static func drawContract() -> UIImage? {
        let W: CGFloat = 1240
        let H: CGFloat = 1754
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.72
        format.opaque = true
        let rand = seeded(20261221)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: format)
        return renderer.image { rc in
            let ctx = rc.cgContext
            contractPaper(ctx, w: W, h: H, rand: rand)
            contractHeader(ctx, w: W)
            var y = contractIntro(ctx, w: W)
            y = contractClauses(ctx, startY: y, w: W)
            y = contractTable(ctx, startY: y, w: W, h: H)
            contractSignatures(ctx, startY: y, w: W, h: H)
            contractFooter(ctx, w: W, h: H)
        }
    }

    private static func contractPaper(_ ctx: CGContext, w: CGFloat, h: CGFloat, rand: () -> CGFloat) {
        paperBase(ctx, w: w, h: h, rand: rand)
        let foldLeft = w / 2 - 46
        let fold = CGRect(x: foldLeft, y: 0, width: 92, height: h)
        let clear = rgb("000000", 0)
        let shade = rgb("282828", 0.06)
        linearFill(ctx, rect: fold, colors: [clear, shade, clear], locations: [0, 0.5, 1],
                   from: CGPoint(x: foldLeft, y: 0), to: CGPoint(x: foldLeft + 92, y: 0))
        let bind = CGRect(x: 0, y: 0, width: 90, height: h)
        linearFill(ctx, rect: bind, colors: [rgb("322D26", 0.14), rgb("322D26", 0)],
                   locations: [0, 1], from: .zero, to: CGPoint(x: 90, y: 0))
    }

    private static func contractHeader(_ ctx: CGContext, w: CGFloat) {
        let L: CGFloat = 120
        let R: CGFloat = w - 120
        let cw = R - L
        drawText("服 务 合 同", x: w / 2, y: 110, font: sys(54, .heavy), color: rgb("171A1E"),
                 align: .center, in: ctx)
        letterSpaced("SERVICE AGREEMENT", x: w / 2 - 134, y: 184, spacing: 5,
                     font: mono(21, .bold), color: rgb("6B7078"), in: ctx)
        ctx.setFillColor(rgb("C9CDD3").cgColor)
        ctx.fill(CGRect(x: L, y: 212, width: cw, height: 2.5))
        let metaFont = sys(22, .semibold)
        let metaColor = rgb("3B4047")
        drawText("合同编号：DL-2026-001（示例）", x: L, y: 244, font: metaFont, color: metaColor, in: ctx)
        drawText("签订日期：2026 年 12 月 20 日", x: R, y: 244, font: metaFont, color: metaColor,
                 align: .right, in: ctx)
        let partyFont = sys(26, .heavy)
        let partyColor = rgb("1A1D21")
        drawText("甲方（委托方）：示例科技有限公司", x: L, y: 290, font: partyFont, color: partyColor, in: ctx)
        drawText("乙方（服务方）：演示设计工作室", x: L, y: 330, font: partyFont, color: partyColor, in: ctx)
    }

    private static func contractIntro(_ ctx: CGContext, w: CGFloat) -> CGFloat {
        let L: CGFloat = 120
        let cw: CGFloat = w - 240
        let intro = "甲乙双方本着平等、自愿、诚信的原则，就品牌视觉设计与文档整理服务事宜达成如下条款，共同遵照执行。"
        return wrapText(intro, x: L, y: 380, maxWidth: cw, lineHeight: 37,
                        font: sys(23, .medium), color: rgb("2B2F35"), in: ctx)
    }

    private static func contractClauses(_ ctx: CGContext, startY: CGFloat, w: CGFloat) -> CGFloat {
        let L: CGFloat = 120
        let cw: CGFloat = w - 240
        let clauses: [(String, String)] = [
            ("第一条  服务内容", "乙方按甲方确认的需求清单提供品牌标识设计、版式模板整理及电子文档排版服务，并在约定期限内交付可编辑源文件与最终成品。"),
            ("第二条  交付周期", "本合同签订之日起 15 个工作日内完成初稿，甲方确认后 5 个工作日内交付定稿；因甲方反馈延迟导致的时间顺延，不视为乙方违约。"),
            ("第三条  合同金额", "本合同含税总金额为人民币壹万伍仟陆佰元整（¥15,600.00），分两期支付：签订后支付 50%，验收合格后支付尾款。"),
            ("第四条  知识产权", "甲方付清全部费用后，最终交付成果的著作权归甲方所有；乙方保留在不泄露甲方商业信息前提下的案例展示权。"),
            ("第五条  保密条款", "双方对履行本合同过程中知悉的对方商业资料、客户信息及未公开方案负有保密义务，保密期限不因本合同终止而失效。"),
            ("第六条  争议解决", "因本合同引起的争议，双方应友好协商解决；协商不成的，任何一方可向合同签订地有管辖权的人民法院提起诉讼。")
        ]
        var y = startY + 16
        let headFont = sys(25, .heavy)
        let headColor = rgb("16191D")
        let bodyFont = sys(22, .medium)
        let bodyColor = rgb("2C3036")
        for clause in clauses {
            drawText(clause.0, x: L, y: y, font: headFont, color: headColor, in: ctx)
            y = wrapText(clause.1, x: L, y: y + 38, maxWidth: cw, lineHeight: 35,
                         font: bodyFont, color: bodyColor, in: ctx) + 12
        }
        return y
    }

    private static func contractTable(_ ctx: CGContext, startY: CGFloat, w: CGFloat, h: CGFloat) -> CGFloat {
        let L: CGFloat = 120
        let R: CGFloat = w - 120
        let cw: CGFloat = R - L
        let ty: CGFloat = min(startY + 2, h - 520)
        let cols: [CGFloat] = [0, 500, 780, cw]
        let rowH: CGFloat = 46
        let tableRect = CGRect(x: L, y: ty, width: cw, height: rowH * 4)
        ctx.setStrokeColor(rgb("282D37", 0.45).cgColor)
        ctx.setLineWidth(2)
        ctx.stroke(tableRect)
        for r in 1..<4 {
            let yy: CGFloat = ty + CGFloat(r) * rowH
            ctx.move(to: CGPoint(x: L, y: yy))
            ctx.addLine(to: CGPoint(x: R, y: yy))
        }
        for c in 1..<3 {
            let xx: CGFloat = L + cols[c]
            ctx.move(to: CGPoint(x: xx, y: ty))
            ctx.addLine(to: CGPoint(x: xx, y: ty + rowH * 4))
        }
        ctx.strokePath()
        let table: [[String]] = [
            ["项目", "金额（元）", "备注"],
            ["品牌视觉设计", "12,000.00", "含 3 轮修改"],
            ["文档整理与排版", "3,600.00", "共 3 份文件"],
            ["合计", "15,600.00", "含税"]
        ]
        let cellFont = sys(21, .bold)
        let cellColor = rgb("1B1E22")
        for rr in 0..<4 {
            let yy: CGFloat = ty + CGFloat(rr) * rowH + 10
            for cc in 0..<3 {
                let xx: CGFloat = L + cols[cc] + 18
                drawText(table[rr][cc], x: xx, y: yy, font: cellFont, color: cellColor, in: ctx)
            }
        }
        let after: CGFloat = ty + rowH * 4 + 46
        let extra = "其他约定：本合同一式两份，甲乙双方各执一份，自双方签字或盖章之日起生效。附件清单、报价明细及验收标准作为本合同不可分割的组成部分。"
        return wrapText(extra, x: L, y: after, maxWidth: cw, lineHeight: 36, maxLines: 2,
                        font: sys(22, .medium), color: rgb("33373D"), in: ctx)
    }

    private static func contractSignatures(_ ctx: CGContext, startY: CGFloat, w: CGFloat, h: CGFloat) {
        let L: CGFloat = 120
        let sy: CGFloat = min(startY + 36, h - 280)
        let signFont = sys(23, .bold)
        let signColor = rgb("1B1E22")
        drawText("甲方（签字／盖章）：", x: L, y: sy, font: signFont, color: signColor, in: ctx)
        drawText("乙方（签字／盖章）：", x: w / 2 + 30, y: sy, font: signFont, color: signColor, in: ctx)
        ctx.setStrokeColor(rgb("1E232D", 0.55).cgColor)
        ctx.setLineWidth(2)
        let lineY: CGFloat = sy + 38
        ctx.move(to: CGPoint(x: L + 252, y: lineY))
        ctx.addLine(to: CGPoint(x: L + 502, y: lineY))
        ctx.move(to: CGPoint(x: w / 2 + 282, y: lineY))
        ctx.addLine(to: CGPoint(x: w / 2 + 522, y: lineY))
        ctx.strokePath()
        let dateFont = sys(21, .medium)
        let dateColor = rgb("3A3F46")
        drawText("日期：2026 年 12 月 20 日", x: L, y: sy + 52, font: dateFont, color: dateColor, in: ctx)
        drawText("日期：2026 年 12 月 20 日", x: w / 2 + 30, y: sy + 52, font: dateFont, color: dateColor, in: ctx)

        // 手写签名线
        ctx.saveGState()
        ctx.setStrokeColor(rgb("1E285A", 0.8).cgColor)
        ctx.setLineWidth(3.2)
        ctx.setLineCap(.round)
        let sx0: CGFloat = w / 2 + 304
        let sy0: CGFloat = sy + 12
        ctx.move(to: CGPoint(x: sx0, y: sy0))
        ctx.addCurve(to: CGPoint(x: sx0 + 52, y: sy0 - 4),
                     control1: CGPoint(x: sx0 + 18, y: sy0 - 28),
                     control2: CGPoint(x: sx0 + 32, y: sy0 + 12))
        ctx.addCurve(to: CGPoint(x: sx0 + 104, y: sy0 + 2),
                     control1: CGPoint(x: sx0 + 70, y: sy0 - 32),
                     control2: CGPoint(x: sx0 + 82, y: sy0 + 8))
        ctx.addCurve(to: CGPoint(x: sx0 + 150, y: sy0 - 8),
                     control1: CGPoint(x: sx0 + 118, y: sy0 - 20),
                     control2: CGPoint(x: sx0 + 132, y: sy0 + 2))
        ctx.strokePath()
        ctx.restoreGState()
        drawSeal(ctx, cx: w / 2 + 416, cy: sy + 24, r: 86, rot: 0.16)
    }

    private static func contractFooter(_ ctx: CGContext, w: CGFloat, h: CGFloat) {
        let L: CGFloat = 120
        let R: CGFloat = w - 120
        let cw: CGFloat = R - L
        ctx.setFillColor(rgb("A0A6AE").cgColor)
        ctx.fill(CGRect(x: L, y: h - 118, width: cw, height: 1.5))
        let footFont = sys(20, .medium)
        let footColor = rgb("7A8089")
        drawText("合同编号 DL-2026-001 · 示例文本", x: L, y: h - 104, font: footFont, color: footColor, in: ctx)
        drawText("第 1 页 · 共 3 页", x: R, y: h - 104, font: footFont, color: footColor,
                 align: .right, in: ctx)
        drawText("DocLite · Canvas Sample 02 · 2133 × 3017 px · 仅供演示", x: w / 2, y: h - 72,
                 font: footFont, color: footColor, align: .center, in: ctx)
    }
}
