import PDFKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct PDFDisplayResult: Identifiable {
    let id = UUID()
    let originalBytes: Int
    let pageCount: Int
    let result: PDFBuildResult
    let filename: String
}

/// 🔗 PDF 合并与瘦身：导入本地多份 `.pdf`（内置 2 份示例），PDFKit 合并 + 逐页光栅化重采样 + JPEG 压缩重构。
struct PDFToolsView: View {
    static let freePageLimit = 2
    static let presets = [200, 500, 1024, 2048]

    @EnvironmentObject private var store: StoreManager
    @EnvironmentObject private var toast: ToastCenter

    @State private var docs: [PDFSourceDoc] = []
    @State private var targetKB: Int = 500
    @State private var customKB: Int = 350
    @State private var customText: String = "350"
    @State private var showImporter = false
    @State private var busy = false
    @State private var busyText: String = ""
    @State private var outcome: PDFDisplayResult? = nil
    @State private var resultURL: URL? = nil
    @State private var showPaywall = false
    @State private var paywallReason: ProReason = .general
    @State private var didLoad = false

    private var isCustom: Bool { !Self.presets.contains(targetKB) }
    private var targetLabel: String { SizeFormat.targetLabel(targetKB) }
    private var totalPages: Int { docs.reduce(0) { $0 + $1.pageCount } }
    private var totalBytes: Int { docs.reduce(0) { $0 + $1.byteSize } }

    init() {
        let saved = UserDefaults.standard.integer(forKey: "doclite.pdf_target_kb")
        let kb = Self.presets.contains(saved) ? saved : 500
        _targetKB = State(initialValue: kb)
        _customKB = State(initialValue: 350)
        _customText = State(initialValue: "350")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                docsCard
                outputCard
                howCard
                if let outcome {
                    resultCard(outcome)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 26)
        }
        .task {
            guard !didLoad else { return }
            didLoad = true
            let samples = await Task.detached(priority: .userInitiated) { PDFEngine.samplePDFs() }.value
            await MainActor.run {
                if docs.isEmpty && !samples.isEmpty {
                    docs = samples
                }
            }
        }
        .onChange(of: store.isPro) { _, isPro in
            if !isPro && isCustom {
                targetKB = 500
            }
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.pdf], allowsMultipleSelection: true) { result in
            handleImport(result)
        }
        .sheet(isPresented: $showPaywall) {
            ProPaywallView(reason: paywallReason)
                .appAppearance()
        }
    }

    // MARK: - Documents card

    private var docsCard: some View {
        SectionCard(title: L10n.t("PDF documents"),
                    subtitle: L10n.t("Import PDFs from Files, or load the two built-in samples to try merging and shrinking right away."),
                    trailing: L10n.f("%d files", docs.count)) {
            HStack(spacing: 8) {
                Button {
                    Haptics.tap()
                    showImporter = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "folder")
                            .font(.system(size: 13, weight: .semibold))
                        Text(L10n.t("Choose PDF files"))
                            .font(.system(size: 13.5, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.horizontal, 13)
                    .frame(minHeight: 40)
                    .foregroundStyle(Theme.ink2)
                    .background(Capsule().fill(Theme.fill))
                }
                .buttonStyle(.plain)

                ChipButton(title: L10n.t("Load samples"), symbol: "arrow.clockwise") {
                    loadSamples()
                }
            }

            if docs.isEmpty {
                Text(L10n.t("No PDFs yet — tap “Choose PDF files” or “Load samples”."))
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .padding(.horizontal, 10)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(docs.enumerated()), id: \.element.id) { index, doc in
                        docRow(doc, index: index)
                    }
                }
            }

            if !store.isPro {
                NoteText(text: L10n.f("Free plan merges and shrinks PDFs up to %d pages · Pro is unlimited.", Self.freePageLimit))
            }
        }
    }

    private func docRow(_ doc: PDFSourceDoc, index: Int) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Theme.fill2)
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .frame(width: 44, height: 54)

            VStack(alignment: .leading, spacing: 2) {
                Text(doc.displayName)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text("\(SizeFormat.text(doc.byteSize)) · \(L10n.f("%d pages", doc.pageCount))" + (doc.isSample ? " · " + L10n.t("Sample file") : ""))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)

            HStack(spacing: 2) {
                rowIcon("chevron.up", enabled: index > 0, label: L10n.t("Move up")) { moveDoc(index, by: -1) }
                rowIcon("chevron.down", enabled: index < docs.count - 1, label: L10n.t("Move down")) { moveDoc(index, by: 1) }
                rowIcon("trash", enabled: true, label: L10n.t("Remove"), danger: true) { removeDoc(index) }
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))
    }

    private func rowIcon(_ symbol: String, enabled: Bool, label: String, danger: Bool = false,
                         action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(danger ? Theme.danger : Theme.ink2)
                .frame(width: 34, height: 40)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.card))
                .opacity(enabled ? 1 : 0.28)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    // MARK: - Output card

    private var outputCard: some View {
        SectionCard(title: L10n.t("Output settings"), subtitle: L10n.t("Merging and per-page shrinking run on this device with PDFKit."),
                    trailing: L10n.t("Target tier")) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(Self.presets, id: \.self) { kb in
                    ChipButton(title: SizeFormat.targetLabel(kb), selected: targetKB == kb) {
                        selectTarget(kb)
                    }
                }
                ChipButton(title: L10n.t("Custom"), selected: isCustom, locked: !store.isPro) {
                    if store.isPro {
                        selectTarget(customKB)
                    } else {
                        paywallReason = .customKB
                        showPaywall = true
                    }
                }
            }

            if isCustom {
                VStack(spacing: 8) {
                    HStack(spacing: 10) {
                        Slider(value: Binding(get: { Double(customKB) }, set: { newValue in
                            applyCustom(Int(newValue.rounded()))
                        }), in: 50...5000, step: 10)
                        .tint(Theme.accent)
                        TextField("KB", text: $customText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .font(.system(size: 15, weight: .heavy))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 68)
                            .padding(.horizontal, 8)
                            .frame(height: 40)
                            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Theme.fill))
                            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Theme.line, lineWidth: 1))
                            .onChange(of: customText) { _, text in
                                if let value = Int(text), (50...5000).contains(value) {
                                    applyCustom(value, syncText: false)
                                }
                            }
                            .onSubmit { commitCustomText() }
                        Text("KB")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.muted)
                    }
                    HStack {
                        Text("50 KB")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.faint)
                        Spacer()
                        Text("5000 KB")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.faint)
                    }
                    .padding(.horizontal, 2)
                }
            }

            if docs.isEmpty {
                NoteText(text: L10n.t("Add PDFs to see the estimated output."))
            } else {
                estimateBox
            }

            VStack(spacing: 8) {
                ActionButton(title: busy ? busyText : L10n.t("Merge & shrink to target"),
                             icon: "arrow.down.right.and.arrow.up.left", kind: .primary, height: 50,
                             enabled: !busy && !docs.isEmpty) {
                    run(shrink: true)
                }
                ActionButton(title: L10n.t("Merge only (keep original quality)"),
                             icon: "square.on.square", kind: .outline, height: 46,
                             enabled: !busy && !docs.isEmpty) {
                    run(shrink: false)
                }
            }
            .overlay {
                if busy {
                    HStack(spacing: 8) {
                        ProgressView().tint(Theme.accent)
                        Text(busyText)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Theme.card))
                    .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
                }
            }
        }
    }

    private var estimateBox: some View {
        let targetBytes = targetKB * 1024
        let pct = min(100, max(1, Int((Double(targetBytes) / Double(max(1, totalBytes)) * 100).rounded())))
        let parts = SizeFormat.parts(targetBytes)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(parts.num)
                        .font(.system(size: 28, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                    Text(parts.unit)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 4)
                Text(L10n.t("Estimated cap"))
                    .font(.system(size: 11.5, weight: .heavy))
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Theme.fill2))
            }
            HStack(alignment: .top, spacing: 8) {
                metaCell(L10n.t("Files"), "\(docs.count) → 1")
                metaCell(L10n.t("Original total"), SizeFormat.text(totalBytes))
                metaCell(L10n.t("Kept approx."), "\(pct)%")
            }
            NoteText(text: L10n.t("The figure above is the estimated cap for this tier; the final PDF size is shown after export."))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))
    }

    // MARK: - How card

    private var howCard: some View {
        SectionCard(title: L10n.t("How merge & shrink works"), trailing: "PDFKit") {
            VStack(alignment: .leading, spacing: 10) {
                howRow("checkmark.circle.fill", color: Theme.good,
                       text: L10n.t("Merge: every page of every selected PDF is joined in order into one new standard PDF with PDFKit."))
                howRow("checkmark.circle.fill", color: Theme.good,
                       text: L10n.t("Shrink: each page is rasterized by PDFKit, recompressed as JPEG and rebuilt into a new PDF to match the target size."))
                howRow("lock.fill", color: Theme.accent,
                       text: L10n.t("$0.99 one-time DocLite Pro unlocks unlimited PDF pages, custom exact KB and batch processing."))
            }
        }
    }

    private func howRow(_ icon: String, color: Color, text: String) -> some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 18)
            Text(text)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.ink2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Result card

    private func resultCard(_ item: PDFDisplayResult) -> some View {
        let res = item.result
        let saved = item.originalBytes > 0
            ? max(0, Int(((1 - Double(res.byteCount) / Double(item.originalBytes)) * 100).rounded()))
            : 0
        return SectionCard(title: L10n.t("Last export"), trailing: L10n.f("%d pages", res.pageCount)) {
            HStack(alignment: .center, spacing: 10) {
                let parts = SizeFormat.parts(res.byteCount)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(parts.num)
                        .font(.system(size: 32, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                    Text(parts.unit)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 4)
                Text(resultTag(res))
                    .font(.system(size: 11.5, weight: .heavy))
                    .foregroundStyle(res.met ? Theme.good : Theme.gold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(res.met ? Theme.goodSoft : Theme.fill2))
            }

            HStack(alignment: .top, spacing: 8) {
                metaCell(L10n.t("Saved"), "\(saved)%")
                metaCell(L10n.t("Pages"), "\(res.pageCount)")
                metaCell(L10n.t("Quality"), String(format: "q %.2f", res.minQuality))
            }

            Text("\(SizeFormat.text(item.originalBytes)) → \(SizeFormat.text(res.byteCount))")
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Theme.muted)

            if let url = resultURL {
                ShareLink(item: url) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 15, weight: .semibold))
                        Text(L10n.f("Save / Share PDF · %@", item.filename))
                            .font(.system(size: 14, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .padding(.horizontal, 12)
                    .foregroundStyle(Theme.accentDeep)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Theme.accentSoft))
                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(Theme.accentLine, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func resultTag(_ res: PDFBuildResult) -> String {
        if let kb = res.targetKB {
            let state = res.met ? L10n.t("Goal met") : L10n.t("Near target")
            return "≤ \(SizeFormat.targetLabel(kb)) · \(state)"
        }
        return L10n.t("Merged · Original quality")
    }

    private func metaCell(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 13.5, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Actions

    private func selectTarget(_ kb: Int) {
        targetKB = kb
        if !Self.presets.contains(kb) {
            customKB = min(5000, max(50, kb))
            customText = "\(customKB)"
        }
        UserDefaults.standard.set(targetKB, forKey: "doclite.pdf_target_kb")
        outcome = nil
        resultURL = nil
    }

    private func applyCustom(_ kb: Int, syncText: Bool = true) {
        let clamped = min(5000, max(50, kb))
        customKB = clamped
        targetKB = clamped
        if syncText { customText = "\(clamped)" }
        UserDefaults.standard.set(targetKB, forKey: "doclite.pdf_target_kb")
        outcome = nil
        resultURL = nil
    }

    private func commitCustomText() {
        let value = Int(customText) ?? customKB
        let clamped = min(5000, max(50, value))
        customText = "\(clamped)"
        applyCustom(clamped, syncText: false)
    }

    private func loadSamples() {
        guard !busy else { return }
        busy = true
        busyText = L10n.t("Preparing samples…")
        Task { @MainActor in
            let samples = await Task.detached(priority: .userInitiated) { PDFEngine.samplePDFs() }.value
            busy = false
            if samples.isEmpty {
                toast.show(L10n.t("Failed — please try again"))
                return
            }
            docs = samples
            outcome = nil
            resultURL = nil
            toast.show(L10n.t("Loaded 2 sample PDFs"))
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            var added: [PDFSourceDoc] = []
            for url in urls {
                let accessing = url.startAccessingSecurityScopedResource()
                defer { if accessing { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url),
                   let pdf = PDFDocument(data: data), pdf.pageCount > 0 {
                    added.append(PDFSourceDoc(name: url.lastPathComponent, data: data,
                                              pageCount: pdf.pageCount, isSample: false))
                }
            }
            if added.isEmpty {
                toast.show(L10n.t("Please choose .pdf files"))
            } else {
                docs.append(contentsOf: added)
                outcome = nil
                resultURL = nil
                toast.show(L10n.f("Added %d PDFs", added.count))
            }
        case .failure:
            toast.show(L10n.t("Please choose .pdf files"))
        }
    }

    private func moveDoc(_ index: Int, by offset: Int) {
        let target = index + offset
        guard docs.indices.contains(index), docs.indices.contains(target) else { return }
        docs.swapAt(index, target)
        outcome = nil
        resultURL = nil
    }

    private func removeDoc(_ index: Int) {
        guard docs.indices.contains(index) else { return }
        docs.remove(at: index)
        outcome = nil
        resultURL = nil
    }

    private func run(shrink: Bool) {
        guard !docs.isEmpty, !busy else { return }
        if !store.isPro && totalPages > Self.freePageLimit {
            paywallReason = .pdfPageLimit
            showPaywall = true
            return
        }
        let docsCopy = docs
        let target: Int? = shrink ? targetKB : nil
        busy = true
        busyText = shrink ? L10n.t("Merging & shrinking…") : L10n.t("Merging PDFs…")
        outcome = nil
        resultURL = nil
        Task { @MainActor in
            if let target {
                let res = await Task.detached(priority: .userInitiated) {
                    PDFEngine.mergeAndShrink(docs: docsCopy, targetKB: target)
                }.value
                busy = false
                guard let res else {
                    toast.show(L10n.t("Failed — please try again"))
                    return
                }
                let tier = SizeFormat.targetLabel(target).replacingOccurrences(of: " ", with: "")
                let name = "DocLite-merged-\(res.originalPages)p-\(tier).pdf"
                finish(PDFDisplayResult(originalBytes: res.originalBytes, pageCount: res.originalPages,
                                        result: res.result, filename: name))
            } else {
                let res = await Task.detached(priority: .userInitiated) {
                    PDFEngine.merge(docs: docsCopy)
                }.value
                busy = false
                guard let res else {
                    toast.show(L10n.t("Failed — please try again"))
                    return
                }
                let original = docsCopy.reduce(0) { $0 + $1.byteSize }
                let build = PDFBuildResult(data: res.data, pageCount: res.pageCount, minQuality: 1,
                                           met: true, targetKB: nil)
                let name = "DocLite-merged-\(res.pageCount)p.pdf"
                finish(PDFDisplayResult(originalBytes: original, pageCount: res.pageCount,
                                        result: build, filename: name))
            }
        }
    }

    private func finish(_ item: PDFDisplayResult) {
        outcome = item
        resultURL = ExportStore.write(item.result.data, fileName: item.filename)
        toast.show(L10n.t("PDF generated — ready to share"))
    }
}
