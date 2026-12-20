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
        let width = (text as NSString).size(withAttributes: attrs).width
        var drawX = x
        if align == .center { drawX = x - width / 2 }
        else if align == .right { drawX = x - width }
        (text as NSString).draw(at: CGPoint(x: drawX, y: y), withAttributes: attrs)
    }

    private static func letterSpaced(_ text: String, x: CGFloat, y: CGFloat, spacing: CGFloat,
                                     font: UIFont, color: UIColor, in ctx: CGContext) {
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        var cursor = x
        for ch in text {
            let piece = String(ch)
            (piece as NSString).draw(at: CGPoint(x: cursor, y: y), withAttributes: attrs)
            cursor += (piece as NSString).size(withAttributes: attrs).width + spacing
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
        linearFill(ctx, rect: CGRect(x: 0, y: 0, width: w, height: h),
                   colors: [rgb("FBF9F4"), rgb("F6F3EC"), rgb("EFECE4")],
                   locations: [0, 0.5, 1], from: .zero, to: CGPoint(x: w, y: h))
        // 细纸纹颗粒（让 JPEG 体积更接近真实扫描件）
        for _ in 0..<26000 {
            let x = rand() * w
            let y = rand() * h
            let size = 0.6 + rand() * 1.8
            let dark = rand() < 0.5
            let alpha = dark ? (0.03 + rand() * 0.075) : (0.045 + rand() * 0.095)
            let color = dark ? rgb("46423C", alpha) : rgb("FFFFFF", alpha)
            color.setFill()
            ctx.fill(CGRect(x: x, y: y, width: size, height: size))
        }
        for _ in 0..<380 {
            let x1 = rand() * w
            let y1 = rand() * h
            let len = 8 + rand() * 26
            let ang = rand() * CGFloat.pi
            ctx.setStrokeColor(rgb("786E62", 0.025 + rand() * 0.04).cgColor)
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
        ctx.setLineWidth(max(4, r * 0.075))
        ctx.strokeEllipse(in: CGRect(x: -r, y: -r, width: r * 2, height: r * 2))
        ctx.setLineWidth(max(2, r * 0.035))
        ctx.strokeEllipse(in: CGRect(x: -r * 0.82, y: -r * 0.82, width: r * 1.64, height: r * 1.64))
        // 五角星
        let star = UIBezierPath()
        let outer = r * 0.30
        for i in 0..<10 {
            let rr = (i % 2 == 0) ? outer : outer * 0.42
            let ang = -CGFloat.pi / 2 + CGFloat(i) * CGFloat.pi / 5
            let px = cos(ang) * rr
            let py = -r * 0.17 + sin(ang) * rr
            if i == 0 { star.move(to: CGPoint(x: px, y: py)) } else { star.addLine(to: CGPoint(x: px, y: py)) }
        }
        star.close()
        star.fill()
        drawText("示例专用章", x: 0, y: r * 0.28, font: sys(r * 0.25, .bold), color: red, align: .center, in: ctx)
        drawText("SAMPLE SEAL", x: 0, y: r * 0.54, font: mono(r * 0.145, .bold), color: red, align: .center, in: ctx)
        ctx.restoreGState()
    }

    // MARK: - Sample 01 · ID scan

    private static func drawIDScan() -> UIImage? {
        let W: CGFloat = 1240
        let H: CGFloat = 1754
        let SS: CGFloat = 1.72
        let rand = seeded(20261220)
        let format = UIGraphicsImageRendererFormat()
        format.scale = SS
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: format)
        return renderer.image { rc in
            let ctx = rc.cgContext

            paperBase(ctx, w: W, h: H, rand: rand)
            linearFill(ctx, rect: CGRect(x: 0, y: 0, width: W, height: H),
                       colors: [rgb("28344A", 0.10), rgb("28344A", 0)],
                       locations: [0, 0.6], from: .zero, to: CGPoint(x: W * 0.55, y: H * 0.35))

            drawText("身份证扫描件", x: 120, y: 112, font: sys(46, .bold), color: rgb("1A2636"), in: ctx)
            drawText("ID CARD SCAN · 示例文件（由程序绘制，非真实证件）", x: 120, y: 174,
                     font: sys(22, .semibold), color: rgb("6A7380"), in: ctx)
            ctx.setFillColor(rgb("C7CDD6").cgColor)
            ctx.fill(CGRect(x: 120, y: 226, width: W - 240, height: 2))

            // 证件卡片
            let x: CGFloat = 120
            let y: CGFloat = 304
            let cw = W - 240
            let ch = (cw / 1.585).rounded()
            let cardRect = CGRect(x: x, y: y, width: cw, height: ch)
            let cardPath = UIBezierPath(roundedRect: cardRect, cornerRadius: 38)
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: 12), blur: 28, color: rgb("192841", 0.20).cgColor)
            rgb("E3EEFA").setFill()
            cardPath.fill()
            ctx.restoreGState()

            ctx.saveGState()
            cardPath.addClip()
            linearFill(ctx, rect: cardRect, colors: [rgb("ECF4FD"), rgb("D6E6F8"), rgb("E9F2FC")],
                       locations: [0, 0.5, 1], from: CGPoint(x: x, y: y), to: CGPoint(x: x + cw, y: y + ch))
            // 防伪波纹
            for k in 0..<30 {
                let path = UIBezierPath()
                var px: CGFloat = 0
                while px <= cw {
                    let t = px / cw
                    let py = sin(t * .pi * 2 * (1.2 + CGFloat(k) * 0.045) + CGFloat(k) * 0.9) * 26
                        + sin(t * .pi * 2 * 3.1 + CGFloat(k) * 0.4) * 10
                    let pt = CGPoint(x: x + px, y: y + ch / 2 + py + CGFloat(k - 15) * 11)
                    if px == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
                    px += 12
                }
                rgb("376EB9", 0.05 + CGFloat(k % 4) * 0.018).setStroke()
                path.lineWidth = 1.8
                path.stroke()
            }
            for d in 0..<44 {
                ctx.setStrokeColor(rgb("5082C8", 0.045).cgColor)
                ctx.setLineWidth(1)
                ctx.move(to: CGPoint(x: x - 100 + CGFloat(d) * 40, y: y + ch))
                ctx.addLine(to: CGPoint(x: x + CGFloat(d) * 40, y: y))
                ctx.strokePath()
            }
            ctx.restoreGState()
            rgb("3764A5", 0.5).setStroke()
            cardPath.lineWidth = 2.5
            cardPath.stroke()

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
            ctx.fillEllipse(in: CGRect(x: px0 + pw / 2 - pw * 0.48, y: py0 + ph - 40,
                                       width: pw * 0.96, height: 300))
            ctx.fillEllipse(in: CGRect(x: px0 + pw / 2 - 60, y: py0 + 124 - 60, width: 120, height: 120))
            rgb("FFFFFF", 0.22).setFill()
            ctx.fillEllipse(in: CGRect(x: px0 + 10, y: py0 + 30, width: 120, height: 60))
            ctx.restoreGState()
            rgb("3764A5", 0.35).setStroke()
            photoPath.lineWidth = 2
            photoPath.stroke()

            // 字段
            let fx = px0 + pw + 52
            func field(_ label: String, _ value: String, _ yy: CGFloat) {
                drawText(label, x: fx, y: yy, font: sys(26, .bold), color: rgb("4E6A8C"), in: ctx)
                drawText(value, x: fx + 114, y: yy - 3, font: sys(34, .bold), color: rgb("132033"), in: ctx)
            }
            let fy = y + 96
            field("姓名", "示 例 用 户", fy)
            field("性别", "男", fy + 70)
            drawText("民族", x: fx + 256, y: fy + 70, font: sys(26, .bold), color: rgb("4E6A8C"), in: ctx)
            drawText("汉", x: fx + 350, y: fy + 67, font: sys(34, .bold), color: rgb("132033"), in: ctx)
            field("出生", "1990 年 01 月 01 日", fy + 140)
            field("住址", "演示省示例市测试路 100 号", fy + 210)
            drawText("8 栋 2 单元 301 室", x: fx + 114, y: fy + 249, font: sys(34, .bold), color: rgb("132033"), in: ctx)

            let ny = y + ch - 72
            drawText("公民身份号码", x: x + 70, y: ny, font: sys(26, .bold), color: rgb("4E6A8C"), in: ctx)
            letterSpaced("0000  0000  0000  0000", x: x + 296, y: ny - 4, spacing: 1.5,
                         font: mono(40, .heavy), color: rgb("10203A"), in: ctx)

            ImageUtil.fillRounded(ctx, CGRect(x: x + cw - 282, y: y + 70, width: 224, height: 38),
                                  radius: 10, color: rgb("2864A0", 0.58))
            drawText("SAMPLE · 示例证件", x: x + cw - 266, y: y + 76, font: sys(20, .bold), color: rgb("EAF2FB"), in: ctx)
            drawSeal(ctx, cx: x + cw - 140, cy: y + ch - 128, r: 86, rot: -0.22)

            // 条形码
            let bx: CGFloat = 120
            let by = y + ch + 92
            let bw = W - 240
            let bh: CGFloat = 86
            ImageUtil.fillRounded(ctx, CGRect(x: bx - 10, y: by - 26, width: bw + 20, height: bh + 60),
                                  radius: 14, color: .white)
            ImageUtil.strokeRounded(ctx, CGRect(x: bx - 10, y: by - 26, width: bw + 20, height: bh + 60),
                                    radius: 14, color: rgb("3C4655", 0.18), lineWidth: 2)
            var bxx = bx + 8
            while bxx < bx + bw - 8 {
                let wbar = 1 + floor(rand() * 5)
                if bxx + wbar > bx + bw - 8 { break }
                if rand() < 0.55 {
                    ctx.setFillColor(rgb("141A24", 0.88).cgColor)
                    ctx.fill(CGRect(x: bxx, y: by, width: wbar, height: bh))
                }
                bxx += wbar + 1 + floor(rand() * 3)
            }
            letterSpaced("DL-SAMPLE-2026-0000-0000", x: bx + 4, y: by + bh + 12, spacing: 4,
                         font: mono(20, .semibold), color: rgb("5E6875"), in: ctx)

            wrapText("备注：本示例扫描件由 DocLite 在本地实时绘制，仅用于测试「指定体积压缩」效果。画面中的姓名、住址、号码与印章均为虚构示例，不代表任何真实个人或机构。",
                     x: 120, y: by + bh + 78, maxWidth: W - 240, lineHeight: 42, maxLines: 3,
                     font: sys(24, .semibold), color: rgb("4C5663"), in: ctx)

            drawText("DocLite · Canvas Sample 01 · \(Int(2133)) × \(Int(3017)) px", x: 120, y: H - 108,
                     font: sys(20, .medium), color: rgb("9AA2AD"), in: ctx)
            drawText("SAMPLE · NOT A REAL DOCUMENT", x: W - 120, y: H - 108,
                     font: sys(20, .medium), color: rgb("9AA2AD"), align: .right, in: ctx)
        }
    }

    // MARK: - Sample 02 · A4 contract page

    private static func drawContract() -> UIImage? {
        let W: CGFloat = 1240
        let H: CGFloat = 1754
        let SS: CGFloat = 1.72
        let rand = seeded(20261221)
        let format = UIGraphicsImageRendererFormat()
        format.scale = SS
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: W, height: H), format: format)
        return renderer.image { rc in
            let ctx = rc.cgContext

            paperBase(ctx, w: W, h: H, rand: rand)
            // 折痕与左侧装订阴影
            linearFill(ctx, rect: CGRect(x: W / 2 - 46, y: 0, width: 92, height: H),
                       colors: [rgb("000000", 0), rgb("282828", 0.06), rgb("000000", 0)],
                       locations: [0, 0.5, 1], from: CGPoint(x: W / 2 - 46, y: 0), to: CGPoint(x: W / 2 + 46, y: 0))
            linearFill(ctx, rect: CGRect(x: 0, y: 0, width: 90, height: H),
                       colors: [rgb("322D26", 0.14), rgb("322D26", 0)],
                       locations: [0, 1], from: .zero, to: CGPoint(x: 90, y: 0))

            let L: CGFloat = 120
            let R = W - 120
            let cw = R - L
            drawText("服 务 合 同", x: W / 2, y: 110, font: sys(54, .heavy), color: rgb("171A1E"), align: .center, in: ctx)
            letterSpaced("SERVICE AGREEMENT", x: W / 2 - 134, y: 184, spacing: 5,
                         font: mono(21, .bold), color: rgb("6B7078"), in: ctx)
            ctx.setFillColor(rgb("C9CDD3").cgColor)
            ctx.fill(CGRect(x: L, y: 212, width: cw, height: 2.5))
            drawText("合同编号：DL-2026-001（示例）", x: L, y: 244, font: sys(22, .semibold), color: rgb("3B4047"), in: ctx)
            drawText("签订日期：2026 年 12 月 20 日", x: R, y: 244, font: sys(22, .semibold), color: rgb("3B4047"), align: .right, in: ctx)

            drawText("甲方（委托方）：示例科技有限公司", x: L, y: 290, font: sys(26, .heavy), color: rgb("1A1D21"), in: ctx)
            drawText("乙方（服务方）：演示设计工作室", x: L, y: 330, font: sys(26, .heavy), color: rgb("1A1D21"), in: ctx)

            var y = wrapText("甲乙双方本着平等、自愿、诚信的原则，就品牌视觉设计与文档整理服务事宜达成如下条款，共同遵照执行。",
                             x: L, y: 380, maxWidth: cw, lineHeight: 37, font: sys(23, .medium), color: rgb("2B2F35"), in: ctx)

            let clauses: [(String, String)] = [
                ("第一条  服务内容", "乙方按甲方确认的需求清单提供品牌标识设计、版式模板整理及电子文档排版服务，并在约定期限内交付可编辑源文件与最终成品。"),
                ("第二条  交付周期", "本合同签订之日起 15 个工作日内完成初稿，甲方确认后 5 个工作日内交付定稿；因甲方反馈延迟导致的时间顺延，不视为乙方违约。"),
                ("第三条  合同金额", "本合同含税总金额为人民币壹万伍仟陆佰元整（¥15,600.00），分两期支付：签订后支付 50%，验收合格后支付尾款。"),
                ("第四条  知识产权", "甲方付清全部费用后，最终交付成果的著作权归甲方所有；乙方保留在不泄露甲方商业信息前提下的案例展示权。"),
                ("第五条  保密条款", "双方对履行本合同过程中知悉的对方商业资料、客户信息及未公开方案负有保密义务，保密期限不因本合同终止而失效。"),
                ("第六条  争议解决", "因本合同引起的争议，双方应友好协商解决；协商不成的，任何一方可向合同签订地有管辖权的人民法院提起诉讼。")
            ]
            y += 16
            for clause in clauses {
                drawText(clause.0, x: L, y: y, font: sys(25, .heavy), color: rgb("16191D"), in: ctx)
                y = wrapText(clause.1, x: L, y: y + 38, maxWidth: cw, lineHeight: 35,
                             font: sys(22, .medium), color: rgb("2C3036"), in: ctx) + 12
            }

            // 费用表格
            let ty = min(y + 2, H - 520)
            let col: [CGFloat] = [0, 500, 780, cw]
            let rowH: CGFloat = 46
            let tableRect = CGRect(x: L, y: ty, width: cw, height: rowH * 4)
            ctx.setStrokeColor(rgb("282D37", 0.45).cgColor)
            ctx.setLineWidth(2)
            ctx.stroke(tableRect)
            for r in 1..<4 {
                ctx.move(to: CGPoint(x: L, y: ty + CGFloat(r) * rowH))
                ctx.addLine(to: CGPoint(x: R, y: ty + CGFloat(r) * rowH))
            }
            for c in 1..<3 {
                ctx.move(to: CGPoint(x: L + col[c], y: ty))
                ctx.addLine(to: CGPoint(x: L + col[c], y: ty + rowH * 4))
            }
            ctx.strokePath()
            let table: [[String]] = [
                ["项目", "金额（元）", "备注"],
                ["品牌视觉设计", "12,000.00", "含 3 轮修改"],
                ["文档整理与排版", "3,600.00", "共 3 份文件"],
                ["合计", "15,600.00", "含税"]
            ]
            for rr in 0..<4 {
                for cc in 0..<3 {
                    drawText(table[rr][cc], x: L + col[cc] + 18, y: ty + CGFloat(rr) * rowH + 10,
                             font: sys(21, .bold), color: rgb("1B1E22"), in: ctx)
                }
            }
            y = ty + rowH * 4 + 46
            y = wrapText("其他约定：本合同一式两份，甲乙双方各执一份，自双方签字或盖章之日起生效。附件清单、报价明细及验收标准作为本合同不可分割的组成部分。",
                         x: L, y: y, maxWidth: cw, lineHeight: 36, maxLines: 2,
                         font: sys(22, .medium), color: rgb("33373D"), in: ctx)

            // 签署栏
            let sy = min(y + 36, H - 280)
            drawText("甲方（签字／盖章）：", x: L, y: sy, font: sys(23, .bold), color: rgb("1B1E22"), in: ctx)
            drawText("乙方（签字／盖章）：", x: W / 2 + 30, y: sy, font: sys(23, .bold), color: rgb("1B1E22"), in: ctx)
            ctx.setStrokeColor(rgb("1E232D", 0.55).cgColor)
            ctx.setLineWidth(2)
            ctx.move(to: CGPoint(x: L + 252, y: sy + 38))
            ctx.addLine(to: CGPoint(x: L + 502, y: sy + 38))
            ctx.move(to: CGPoint(x: W / 2 + 282, y: sy + 38))
            ctx.addLine(to: CGPoint(x: W / 2 + 522, y: sy + 38))
            ctx.strokePath()
            drawText("日期：2026 年 12 月 20 日", x: L, y: sy + 52, font: sys(21, .medium), color: rgb("3A3F46"), in: ctx)
            drawText("日期：2026 年 12 月 20 日", x: W / 2 + 30, y: sy + 52, font: sys(21, .medium), color: rgb("3A3F46"), in: ctx)

            // 手写签名线
            ctx.saveGState()
            ctx.setStrokeColor(rgb("1E285A", 0.8).cgColor)
            ctx.setLineWidth(3.2)
            ctx.setLineCap(.round)
            let sx0 = W / 2 + 304
            let sy0 = sy + 12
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
            drawSeal(ctx, cx: W / 2 + 416, cy: sy + 24, r: 86, rot: 0.16)

            ctx.setFillColor(rgb("A0A6AE").cgColor)
            ctx.fill(CGRect(x: L, y: H - 118, width: cw, height: 1.5))
            drawText("合同编号 DL-2026-001 · 示例文本", x: L, y: H - 104, font: sys(20, .medium), color: rgb("7A8089"), in: ctx)
            drawText("第 1 页 · 共 3 页", x: R, y: H - 104, font: sys(20, .medium), color: rgb("7A8089"), align: .right, in: ctx)
            drawText("DocLite · Canvas Sample 02 · 2133 × 3017 px · 仅供演示", x: W / 2, y: H - 72,
                     font: sys(20, .medium), color: rgb("7A8089"), align: .center, in: ctx)
        }
    }
}
