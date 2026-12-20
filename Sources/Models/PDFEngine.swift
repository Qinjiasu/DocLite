import PDFKit
import UIKit

enum PDFLayout: String, CaseIterable, Identifiable {
    case a4
    case fitOriginal

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .a4: return "A4 portrait"
        case .fitOriginal: return "Fit original"
        }
    }

    var shortKey: String {
        switch self {
        case .a4: return "A4 portrait"
        case .fitOriginal: return "Fit original"
        }
    }
}

enum PDFMargin: Int, CaseIterable, Identifiable {
    case none = 0
    case small = 18
    case medium = 36

    var id: Int { rawValue }
    var points: CGFloat { CGFloat(rawValue) }

    var titleKey: String {
        switch self {
        case .none: return "None"
        case .small: return "Small"
        case .medium: return "Medium"
        }
    }
}

/// 图片转 PDF 的页面条目。
struct ImagePDFPage: Identifiable {
    let id = UUID()
    let image: UIImage
    let name: String
    let byteSize: Int
    let sampleID: Int?

    var pixelWidth: Int { Int((image.size.width * image.scale).rounded()) }
    var pixelHeight: Int { Int((image.size.height * image.scale).rounded()) }
    var isSample: Bool { sampleID != nil }
    var displayName: String {
        if let sampleID {
            return L10n.t(sampleID == 1 ? "ID scan" : "A4 contract")
        }
        return name
    }
}

/// 一份已导入或内置示例的 PDF 文件。
struct PDFSourceDoc: Identifiable {
    let id = UUID()
    let name: String
    let data: Data
    let pageCount: Int
    let isSample: Bool

    var byteSize: Int { data.count }
    var displayName: String { isSample ? L10n.t(name) : name }
}

struct PDFBuildResult {
    let data: Data
    let pageCount: Int
    let minQuality: CGFloat
    let met: Bool
    let targetKB: Int?
    var byteCount: Int { data.count }
}

/// PDF 原生工具：图片转标准 PDF（UIGraphicsPDFRenderer）、PDFKit 合并、逐页光栅化重采样 + JPEG 压缩重构 PDF。
enum PDFEngine {
    // MARK: - Image pages → PDF

    /// 把一组图片排版生成标准 `.pdf`。
    /// - `targetKB` 为 nil 时用固定高质量（q 0.86，长边 ≤ 2200）；否则按目标总字节数逐页压缩并二分匹配。
    static func build(pages: [UIImage], layout: PDFLayout, margin: PDFMargin, targetKB: Int?) -> PDFBuildResult? {
        guard !pages.isEmpty else { return nil }
        let n = pages.count

        if let targetKB {
            let targetBytes = max(1024, targetKB * 1024)
            let overhead = 5200 + n * 950
            var best: PDFBuildResult? = nil
            for pass in 0..<5 {
                var encoded: [(data: Data, size: CGSize)] = []
                var minQ: CGFloat = 1
                let perPage = Double(targetKB * 1024 - overhead) / Double(n) * pow(0.88, Double(pass))
                let budgetKB = max(10, Int(perPage / 1024))
                var failed = false
                for page in pages {
                    guard let res = CompressionEngine.compress(page, targetKB: budgetKB, maxEdge: 2400) else {
                        failed = true
                        break
                    }
                    encoded.append((res.data, CGSize(width: res.pixelWidth, height: res.pixelHeight)))
                    minQ = min(minQ, res.quality)
                }
                if failed { continue }
                guard let data = renderPDF(encoded: encoded, layout: layout, margin: margin) else { continue }
                let result = PDFBuildResult(data: data, pageCount: n, minQuality: minQ,
                                            met: data.count <= targetBytes, targetKB: targetKB)
                best = result
                if result.met { return result }
            }
            return best
        }

        var encoded: [(data: Data, size: CGSize)] = []
        var minQ: CGFloat = 1
        for page in pages {
            guard let res = CompressionEngine.encode(page, quality: 0.86, maxEdge: 2200) else { return nil }
            encoded.append((res.data, CGSize(width: res.pixelWidth, height: res.pixelHeight)))
            minQ = min(minQ, res.quality)
        }
        guard let data = renderPDF(encoded: encoded, layout: layout, margin: margin) else { return nil }
        return PDFBuildResult(data: data, pageCount: n, minQuality: minQ, met: true, targetKB: nil)
    }

    private static func pageGeometry(pixelSize: CGSize, layout: PDFLayout, margin: PDFMargin)
        -> (pageSize: CGSize, drawRect: CGRect) {
        let iw = max(1, pixelSize.width)
        let ih = max(1, pixelSize.height)
        let pageSize: CGSize
        switch layout {
        case .a4:
            pageSize = CGSize(width: 595.28, height: 841.89)
        case .fitOriginal:
            if iw >= ih {
                pageSize = CGSize(width: 841.89, height: 841.89 * ih / iw)
            } else {
                pageSize = CGSize(width: 841.89 * iw / ih, height: 841.89)
            }
        }
        let m = margin.points
        let availW = max(1, pageSize.width - 2 * m)
        let availH = max(1, pageSize.height - 2 * m)
        let scale = min(availW / iw, availH / ih)
        let dw = iw * scale
        let dh = ih * scale
        let drawRect = CGRect(x: (pageSize.width - dw) / 2, y: (pageSize.height - dh) / 2, width: dw, height: dh)
        return (pageSize, drawRect)
    }

    private static func renderPDF(encoded: [(data: Data, size: CGSize)], layout: PDFLayout, margin: PDFMargin) -> Data? {
        guard !encoded.isEmpty else { return nil }
        let format = UIGraphicsPDFRendererFormat()
        let bounds = CGRect(x: 0, y: 0, width: 595.28, height: 841.89)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds, format: format)
        return renderer.pdfData { ctx in
            for item in encoded {
                guard let image = UIImage(data: item.data) else { continue }
                let geo = pageGeometry(pixelSize: item.size, layout: layout, margin: margin)
                let pageRect = CGRect(origin: .zero, size: geo.pageSize)
                ctx.beginPage(withBounds: pageRect, pageInfo: [:])
                UIColor.white.setFill()
                ctx.cgContext.fill(pageRect)
                image.draw(in: geo.drawRect)
            }
        }
    }

    // MARK: - PDF merge (PDFKit)

    /// 用 PDFKit 把多份 PDF 逐页合并为一份新的 PDF。
    static func merge(docs: [PDFSourceDoc]) -> (data: Data, pageCount: Int)? {
        let output = PDFDocument()
        var count = 0
        for doc in docs {
            guard let source = PDFDocument(data: doc.data) else { continue }
            let pages = (0..<source.pageCount).compactMap { source.page(at: $0) }
            for page in pages {
                output.insert(page, at: output.pageCount)
                count += 1
            }
        }
        guard count > 0, let data = output.dataRepresentation() else { return nil }
        return (data, count)
    }

    /// 把多份 PDF 合并成一份内存里的 PDFDocument（用于继续瘦身）。
    static func mergedDocument(docs: [PDFSourceDoc]) -> (document: PDFDocument, pageCount: Int)? {
        let output = PDFDocument()
        var count = 0
        for doc in docs {
            guard let source = PDFDocument(data: doc.data) else { continue }
            let pages = (0..<source.pageCount).compactMap { source.page(at: $0) }
            for page in pages {
                output.insert(page, at: output.pageCount)
                count += 1
            }
        }
        guard count > 0 else { return nil }
        return (output, count)
    }

    // MARK: - PDF rasterize + shrink (PDFKit + JPEG)

    /// 用 PDFKit 把每一页光栅化成位图（白底，长边 ≤ maxEdge 像素）。
    static func rasterize(document: PDFDocument, maxEdge: CGFloat = 2200) -> [UIImage] {
        var pages: [UIImage] = []
        for index in 0..<document.pageCount {
            guard let page = document.page(at: index) else { continue }
            if let image = rasterize(page: page, maxEdge: maxEdge) {
                pages.append(image)
            }
        }
        return pages
    }

    static func rasterize(page: PDFPage, maxEdge: CGFloat = 2200) -> UIImage? {
        var box = page.bounds(for: .mediaBox)
        if box.width <= 0 || box.height <= 0 {
            box = CGRect(x: 0, y: 0, width: 595.28, height: 841.89)
        }
        let scale = min(3, maxEdge / max(box.width, box.height))
        let targetSize = CGSize(width: max(1, (box.width * scale).rounded()),
                                height: max(1, (box.height * scale).rounded()))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { rc in
            UIColor.white.setFill()
            rc.fill(CGRect(origin: .zero, size: targetSize))
            let cg = rc.cgContext
            cg.saveGState()
            cg.clip(to: CGRect(origin: .zero, size: targetSize))
            cg.translateBy(x: 0, y: targetSize.height)
            cg.scaleBy(x: scale, y: -scale)
            cg.translateBy(x: -box.minX, y: -box.minY)
            page.draw(with: .mediaBox, to: cg)
            cg.restoreGState()
        }
    }

    struct ShrinkOutcome {
        let originalBytes: Int
        let originalPages: Int
        let result: PDFBuildResult
    }

    /// 合并 + 逐页光栅化重采样 + JPEG 压缩重构：二分匹配目标体积（≤ targetKB）。
    static func mergeAndShrink(docs: [PDFSourceDoc], targetKB: Int?) -> ShrinkOutcome? {
        guard let merged = mergedDocument(docs: docs) else { return nil }
        let originalBytes = merged.document.dataRepresentation()?.count ?? docs.reduce(0) { $0 + $1.byteSize }
        let pages = rasterize(document: merged.document)
        guard !pages.isEmpty, let result = build(pages: pages, layout: .fitOriginal, margin: .none, targetKB: targetKB) else {
            return nil
        }
        return ShrinkOutcome(originalBytes: originalBytes, originalPages: merged.pageCount, result: result)
    }

    // MARK: - Built-in sample PDFs

    private static var sampleCache: [PDFSourceDoc]? = nil
    private static let sampleLock = NSLock()

    /// 两份内置示例 PDF（由示例扫描件现场生成），方便本地没有 PDF 文件时直接试手合并与瘦身。
    static func samplePDFs() -> [PDFSourceDoc] {
        sampleLock.lock()
        defer { sampleLock.unlock() }
        if let sampleCache { return sampleCache }
        let samples = SampleDocs.samples()
        var docs: [PDFSourceDoc] = []
        for sample in samples {
            if let built = build(pages: [sample.image], layout: .a4, margin: .small, targetKB: nil) {
                let key = sample.id == 1 ? "ID scan (sample PDF)" : "Contract (sample PDF)"
                docs.append(PDFSourceDoc(name: key, data: built.data, pageCount: built.pageCount, isSample: true))
            }
        }
        sampleCache = docs
        return docs
    }
}
