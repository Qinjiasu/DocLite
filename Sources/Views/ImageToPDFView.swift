import PhotosUI
import SwiftUI
import UIKit

/// 📑 图片转 PDF：多选图片、上下调序、删除，A4 纵向 / 原图自适应、页边距与整份体积上限。
struct ImageToPDFView: View {
    static let freePageLimit = 3

    @EnvironmentObject private var store: StoreManager
    @EnvironmentObject private var toast: ToastCenter

    @State private var samples: [SampleImage] = []
    @State private var pages: [ImagePDFPage] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var layout: PDFLayout = .a4
    @State private var margin: PDFMargin = .small
    @State private var targetKB: Int = 1024
    @State private var busy = false
    @State private var result: PDFBuildResult? = nil
    @State private var resultURL: URL? = nil
    @State private var resultFileName: String = "DocLite.pdf"
    @State private var showPaywall = false
    @State private var paywallReason: ProReason = .general
    @State private var didLoad = false
    @State private var didWarnLimit = false

    private var pageCountText: String {
        L10n.f("%d pages", pages.count)
    }

    private var optionSubtitle: String {
        let layoutText = L10n.t(layout.titleKey)
        let limitText = targetKB > 0 ? "≤ \(SizeFormat.targetLabel(targetKB))" : L10n.t("No limit")
        return "\(layoutText) · \(limitText)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                pagesCard
                optionsCard
                if let result {
                    resultCard(result)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 26)
        }
        .task {
            guard !didLoad else { return }
            didLoad = true
            let loaded = await Task.detached(priority: .userInitiated) { SampleDocs.samples() }.value
            await MainActor.run {
                samples = loaded
                if pages.isEmpty && !loaded.isEmpty {
                    resetSamples(silent: true)
                }
            }
        }
        .onChange(of: pickerItems) { _, items in
            addPicked(items)
        }
        .onChange(of: store.isPro) { _, isPro in
            if isPro { didWarnLimit = false }
        }
        .sheet(isPresented: $showPaywall) {
            ProPaywallView(reason: paywallReason)
                .appAppearance()
        }
    }

    // MARK: - Pages card

    private var pagesCard: some View {
        SectionCard(title: L10n.t("Pages"), subtitle: L10n.t("Pick several photos at once; reorder or remove them. Two sample pages are preloaded."),
                    trailing: pageCountText) {
            HStack(spacing: 8) {
                PhotosPicker(selection: $pickerItems, maxSelectionCount: 30, matching: .images) {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .semibold))
                        Text(L10n.t("Add images"))
                            .font(.system(size: 13.5, weight: .bold))
                    }
                    .padding(.horizontal, 13)
                    .frame(minHeight: 40)
                    .foregroundStyle(Theme.ink2)
                    .background(Capsule().fill(Theme.fill))
                }
                .buttonStyle(.plain)

                ChipButton(title: L10n.t("Reset samples"), symbol: "photo.on.rectangle") {
                    resetSamples(silent: false)
                }
            }

            if pages.isEmpty {
                Text(L10n.t("No pages yet — tap “Add images” or “Reset samples”."))
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(pages.enumerated()), id: \.element.id) { index, page in
                        pageRow(page, index: index)
                    }
                }
            }

            if !store.isPro {
                NoteText(text: L10n.f("Free plan holds up to %d pages · Pro is unlimited.", Self.freePageLimit))
            }
        }
    }

    private func pageRow(_ page: ImagePDFPage, index: Int) -> some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Theme.fill2)
                Image(uiImage: page.image)
                    .resizable()
                    .scaledToFill()
            }
            .frame(width: 46, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.f("%d. %@", index + 1, page.displayName))
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Text("\(page.pixelWidth)×\(page.pixelHeight) px · \(SizeFormat.text(page.byteSize))")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)

            HStack(spacing: 2) {
                iconButton("chevron.up", enabled: index > 0, label: L10n.t("Move up")) {
                    move(index, by: -1)
                }
                iconButton("chevron.down", enabled: index < pages.count - 1, label: L10n.t("Move down")) {
                    move(index, by: 1)
                }
                iconButton("trash", enabled: true, label: L10n.t("Remove"), danger: true) {
                    remove(index)
                }
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))
    }

    private func iconButton(_ symbol: String, enabled: Bool, label: String, danger: Bool = false,
                            action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(danger ? Theme.danger : Theme.ink2)
                .frame(width: 36, height: 40)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.card))
                .opacity(enabled ? 1 : 0.28)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    // MARK: - Options card

    private var optionsCard: some View {
        SectionCard(title: L10n.t("Layout & size"), subtitle: L10n.t("Builds a standard PDF natively on this device — fully offline."),
                    trailing: optionSubtitle) {
            VStack(alignment: .leading, spacing: 12) {
                fieldLabel(L10n.t("Page layout"))
                HStack(spacing: 8) {
                    ForEach(PDFLayout.allCases) { item in
                        ChipButton(title: L10n.t(item.titleKey), selected: layout == item) {
                            layout = item
                            result = nil
                            resultURL = nil
                        }
                    }
                }

                fieldLabel(L10n.t("Margin"))
                HStack(spacing: 8) {
                    ForEach(PDFMargin.allCases) { item in
                        ChipButton(title: L10n.t(item.titleKey), selected: margin == item) {
                            margin = item
                            result = nil
                            resultURL = nil
                        }
                    }
                }

                fieldLabel(L10n.t("PDF size limit"))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], alignment: .leading, spacing: 8) {
                    ChipButton(title: L10n.t("No limit"), selected: targetKB == 0) {
                        targetKB = 0
                        result = nil
                        resultURL = nil
                    }
                    ForEach([500, 1024, 2048], id: \.self) { kb in
                        ChipButton(title: SizeFormat.targetLabel(kb), selected: targetKB == kb) {
                            targetKB = kb
                            result = nil
                            resultURL = nil
                        }
                    }
                }
            }

            ActionButton(title: busy ? L10n.t("Generating…") : L10n.t("Generate & export PDF"),
                         icon: "doc.richtext", kind: .primary, height: 50,
                         enabled: !busy && !pages.isEmpty) {
                generate()
            }
            .overlay(alignment: .trailing) {
                if busy {
                    ProgressView()
                        .tint(Theme.onAccent)
                        .padding(.trailing, 16)
                }
            }
        }
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Theme.muted)
    }

    // MARK: - Result card

    private func resultCard(_ res: PDFBuildResult) -> some View {
        SectionCard(title: L10n.t("Last export"), trailing: L10n.f("%d pages", res.pageCount)) {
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
                metaCell(L10n.t("Pages"), "\(res.pageCount)")
                metaCell(L10n.t("Quality"), String(format: "q %.2f", res.minQuality))
                metaCell(L10n.t("Layout"), L10n.t(layout.titleKey))
            }

            if let url = resultURL {
                ShareLink(item: url) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 15, weight: .semibold))
                        Text(L10n.f("Save / Share PDF · %@", resultFileName))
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
        return L10n.t("Original quality")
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

    private func resetSamples(silent: Bool) {
        let list = samples.isEmpty ? SampleDocs.samples() : samples
        guard !list.isEmpty else { return }
        pages = list.map { sample in
            ImagePDFPage(image: sample.image, name: L10n.t(sample.nameKey),
                         byteSize: sample.byteCount, sampleID: sample.id)
        }
        result = nil
        resultURL = nil
        if !silent {
            toast.show(L10n.t("Restored 2 sample pages"))
        }
    }

    private func addPicked(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        Task { @MainActor in
            var newPages: [ImagePDFPage] = []
            var limited = false
            var index = pages.count
            let currentCount = pages.count
            let isPro = store.isPro
            for item in items {
                if !isPro && currentCount + newPages.count >= Self.freePageLimit {
                    limited = true
                    break
                }
                guard let data = try? await item.loadTransferable(type: Data.self),
                      let raw = UIImage(data: data) else { continue }
                let image = ImageUtil.normalized(raw, maxSide: 2000)
                index += 1
                newPages.append(ImagePDFPage(image: image, name: L10n.f("Photo %d", index),
                                             byteSize: data.count, sampleID: nil))
            }
            if !newPages.isEmpty {
                pages.append(contentsOf: newPages)
                result = nil
                resultURL = nil
                toast.show(L10n.f("Added %d pages", newPages.count))
            }
            pickerItems = []
            if limited && !didWarnLimit {
                didWarnLimit = true
                paywallReason = .imagePDFLimit
                showPaywall = true
            }
        }
    }

    private func move(_ index: Int, by offset: Int) {
        let target = index + offset
        guard pages.indices.contains(index), pages.indices.contains(target) else { return }
        pages.swapAt(index, target)
        result = nil
        resultURL = nil
    }

    private func remove(_ index: Int) {
        guard pages.indices.contains(index) else { return }
        pages.remove(at: index)
        result = nil
        resultURL = nil
    }

    private func generate() {
        guard !pages.isEmpty, !busy else { return }
        if !store.isPro && pages.count > Self.freePageLimit {
            paywallReason = .imagePDFLimit
            showPaywall = true
            return
        }
        busy = true
        result = nil
        resultURL = nil
        let images = pages.map { $0.image }
        let count = pages.count
        let chosenLayout = layout
        let chosenMargin = margin
        let chosenTarget: Int? = targetKB > 0 ? targetKB : nil
        Task { @MainActor in
            let built = await Task.detached(priority: .userInitiated) {
                PDFEngine.build(pages: images, layout: chosenLayout, margin: chosenMargin, targetKB: chosenTarget)
            }.value
            busy = false
            guard let built else {
                toast.show(L10n.t("Failed — please try again"))
                return
            }
            result = built
            let mode = chosenLayout == .a4 ? "A4" : "Auto"
            let suffix = chosenTarget.map { "-\($0)KB" } ?? ""
            let name = "DocLite-\(count)p-\(mode)\(suffix).pdf"
            resultFileName = name
            resultURL = ExportStore.write(built.data, fileName: name)
            toast.show(L10n.t("PDF generated — ready to share"))
        }
    }
}
