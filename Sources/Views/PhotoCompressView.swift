import PhotosUI
import SwiftUI
import UIKit

struct SourceImage {
    let image: UIImage
    let originalData: Data
    let name: String
    let sampleID: Int?

    var originalBytes: Int { originalData.count }
}

struct BatchCompressItem: Identifiable {
    let id = UUID()
    let name: String
    let originalBytes: Int
    let result: CompressResult
}

/// 🎯 指定体积压缩：把照片精准压到 200 KB / 500 KB / 1 MB / 2 MB 或 Pro 自定义 KB。
struct PhotoCompressView: View {
    static let presets = [200, 500, 1024, 2048]

    @EnvironmentObject private var store: StoreManager
    @EnvironmentObject private var toast: ToastCenter

    @State private var samples: [SampleImage] = []
    @State private var source: SourceImage? = nil
    @State private var targetKB: Int
    @State private var customKB: Int
    @State private var customText: String
    @State private var result: CompressResult? = nil
    @State private var resultURL: URL? = nil
    @State private var resultFileName: String = "DocLite.jpg"
    @State private var busy = false
    @State private var photoItem: PhotosPickerItem? = nil

    @State private var batchItems: [PhotosPickerItem] = []
    @State private var batchResults: [BatchCompressItem] = []
    @State private var batchBusy = false

    @State private var showPaywall = false
    @State private var paywallReason: ProReason = .general

    @State private var jobID = UUID()
    @State private var compressTask: Task<Void, Never>? = nil
    @State private var didLoad = false

    init() {
        let saved = UserDefaults.standard.integer(forKey: "doclite.target_kb")
        let kb = (50...5000).contains(saved) ? saved : 200
        _targetKB = State(initialValue: kb)
        let custom = Self.presets.contains(kb) ? 350 : kb
        _customKB = State(initialValue: custom)
        _customText = State(initialValue: "\(custom)")
    }

    private var isCustom: Bool { !Self.presets.contains(targetKB) }
    private var targetLabel: String { SizeFormat.targetLabel(targetKB) }
    private var targetBytes: Int { targetKB * 1024 }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                previewCard
                pickCard
                targetCard
                batchCard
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
                if source == nil, let first = loaded.first {
                    source = SourceImage(image: first.image, originalData: first.jpegData,
                                         name: L10n.t(first.nameKey), sampleID: first.id)
                    scheduleCompress(debounce: false)
                }
            }
        }
        .onChange(of: photoItem) { _, item in
            loadPicked(item)
        }
        .onChange(of: batchItems) { _, items in
            runBatch(items)
        }
        .onChange(of: store.isPro) { _, isPro in
            if !isPro && isCustom {
                targetKB = 200
                saveTarget()
                scheduleCompress(debounce: true)
            }
        }
        .sheet(isPresented: $showPaywall) {
            ProPaywallView(reason: paywallReason)
                .appAppearance()
        }
        .onDisappear {
            compressTask?.cancel()
        }
    }

    // MARK: - Preview card

    private var sourceSubtitle: String {
        guard let source else { return L10n.t("Pick a sample or upload") }
        if let sid = source.sampleID {
            return L10n.t("Sample · ") + L10n.t(sid == 1 ? "ID scan" : "A4 contract")
        }
        return source.name
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L10n.t("Before / after"))
                    .font(.system(size: 15.5, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 4)
                Text(sourceSubtitle)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }

            HStack(spacing: 10) {
                previewColumn(title: L10n.t("Original"), image: source?.image,
                              sizeText: source.map { SizeFormat.text($0.originalBytes) } ?? "—", good: false)
                previewColumn(title: L10n.t("Compressed"), image: result?.image,
                              sizeText: result.map { SizeFormat.text($0.byteCount) } ?? "—",
                              good: result != nil && (result?.byteCount ?? Int.max) <= targetBytes)
            }

            resultBox
        }
        .padding(15)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).fill(Theme.card)
                if busy {
                    RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                        .fill(Theme.card.opacity(0.72))
                    HStack(spacing: 10) {
                        ProgressView().tint(Theme.accent)
                        Text(L10n.t("Compressing…"))
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(Theme.ink2)
                    }
                }
            }
        )
        .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).stroke(Theme.line2, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.07), radius: 16, y: 9)
    }

    private func previewColumn(title: String, image: UIImage?, sizeText: String, good: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.fill2)
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .padding(4)
                } else {
                    Text(L10n.t("Waiting"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                }
            }
            .frame(height: 168)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                Text(sizeText)
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(good ? Theme.good : Theme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.horizontal, 2)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.fill))
    }

    private var resultBox: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 10) {
                if let result {
                    let parts = SizeFormat.parts(result.byteCount)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(parts.num)
                            .font(.system(size: 32, weight: .heavy))
                            .foregroundStyle(Theme.ink)
                        Text(parts.unit)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(Theme.muted)
                    }
                } else {
                    Text("—")
                        .font(.system(size: 32, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                }
                Spacer(minLength: 4)
                tagView
            }

            HStack(alignment: .top, spacing: 8) {
                if let result, let source {
                    metaCell(L10n.t("Saved"), "\(savedPercent(result: result, source: source))%")
                    metaCell(L10n.t("Pixels"), "\(result.pixelWidth)×\(result.pixelHeight)")
                    metaCell(L10n.t("JPEG quality"), String(format: "q %.2f", result.quality))
                } else {
                    metaCell(L10n.t("Original"), source.map { SizeFormat.text($0.originalBytes) } ?? "—")
                    metaCell(L10n.t("Target"), "≤ \(targetLabel)")
                    metaCell(L10n.t("JPEG quality"), "—")
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.fill))
    }

    private var tagView: some View {
        let text: String
        let color: Color
        if let result, let source {
            let met = result.byteCount <= targetBytes
            let alreadySmall = source.originalBytes <= targetBytes
            text = "≤ \(targetLabel) · " + (met ? (alreadySmall ? L10n.t("Original already fits") : L10n.t("Goal met")) : L10n.t("Near target"))
            color = met ? Theme.good : Theme.gold
        } else {
            text = busy ? L10n.t("Compressing…") : L10n.t("Ready")
            color = Theme.muted
        }
        return Text(text)
            .font(.system(size: 11.5, weight: .heavy))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(result != nil && (result?.byteCount ?? Int.max) <= targetBytes ? Theme.goodSoft : Theme.fill2))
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

    private func savedPercent(result: CompressResult, source: SourceImage) -> Int {
        guard source.originalBytes > 0 else { return 0 }
        return max(0, Int(((1 - Double(result.byteCount) / Double(source.originalBytes)) * 100).rounded()))
    }

    // MARK: - Pick card

    private var pickCard: some View {
        SectionCard(title: L10n.t("Choose an image"),
                    subtitle: L10n.t("Pick a sample or upload from library")) {
            HStack(spacing: 8) {
                ForEach(samples) { sample in
                    ChipButton(title: L10n.t(sample.nameKey), selected: source?.sampleID == sample.id) {
                        chooseSample(sample)
                    }
                }
                PhotosPicker(selection: $photoItem, matching: .images) {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .semibold))
                        Text(L10n.t("Upload image"))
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
            }
            NoteText(text: L10n.t("Everything runs on this device — images never leave your iPhone."))
        }
    }

    // MARK: - Target card

    private var targetCard: some View {
        SectionCard(title: L10n.t("Target size"),
                    subtitle: L10n.t("Binary-searches JPEG qualities and only downscales when needed — highest quality within the target size."),
                    trailing: "≤ \(targetLabel)") {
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

            HStack(spacing: 8) {
                ActionButton(title: L10n.t("Recompress"), icon: "arrow.clockwise", kind: .outline,
                             height: 48, enabled: source != nil && !busy) {
                    scheduleCompress(debounce: false)
                }
                ActionButton(title: L10n.t("Save to Photos"), icon: "square.and.arrow.down", kind: .primary,
                             height: 48, enabled: result != nil && !busy) {
                    saveResult()
                }
            }

            if let url = resultURL {
                ShareLink(item: url) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 15, weight: .semibold))
                        Text(L10n.f("Share JPEG file · %@", resultFileName))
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

    // MARK: - Batch card

    private var batchCard: some View {
        SectionCard(title: L10n.t("Batch export"),
                    subtitle: L10n.t("Compress several photos at once to the current target and save them all to Photos.")) {
            if store.isPro {
                PhotosPicker(selection: $batchItems, maxSelectionCount: 12, matching: .any(of: [.images])) {
                    HStack(spacing: 8) {
                        Image(systemName: "photo.stack")
                            .font(.system(size: 15, weight: .semibold))
                        Text(L10n.t("Choose photos (up to 12)"))
                            .font(.system(size: 14, weight: .bold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .foregroundStyle(Theme.ink)
                    .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Theme.fill))
                }
                .buttonStyle(.plain)

                if batchBusy {
                    HStack(spacing: 8) {
                        ProgressView().tint(Theme.accent)
                        Text(L10n.t("Compressing…"))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }

                if !batchResults.isEmpty {
                    let totalOrig = batchResults.reduce(0) { $0 + $1.originalBytes }
                    let totalNew = batchResults.reduce(0) { $0 + $1.result.byteCount }
                    VStack(spacing: 8) {
                        ForEach(batchResults) { item in
                            HStack(spacing: 10) {
                                Image(uiImage: item.result.image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 38, height: 38)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.name)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(1)
                                    Text("\(SizeFormat.text(item.originalBytes)) → \(SizeFormat.text(item.result.byteCount))")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(Theme.muted)
                                }
                                Spacer(minLength: 4)
                                Text("\(item.result.pixelWidth)×\(item.result.pixelHeight)")
                                    .font(Theme.mono(10.5, weight: .medium))
                                    .foregroundStyle(Theme.faint)
                            }
                            .padding(8)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.fill))
                        }
                        Text(L10n.f("Total: %@ → %@", SizeFormat.text(totalOrig), SizeFormat.text(totalNew)))
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(Theme.ink2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        ActionButton(title: L10n.t("Save all to Photos"), icon: "square.and.arrow.down",
                                     kind: .primary, height: 46) {
                            saveBatch()
                        }
                    }
                }
            } else {
                ActionButton(title: L10n.t("Batch compress & save"), icon: "lock.fill", kind: .outline, height: 46) {
                    paywallReason = .batchExport
                    showPaywall = true
                }
            }
        }
    }

    // MARK: - Actions

    private func chooseSample(_ sample: SampleImage) {
        compressTask?.cancel()
        source = SourceImage(image: sample.image, originalData: sample.jpegData,
                             name: L10n.t(sample.nameKey), sampleID: sample.id)
        result = nil
        resultURL = nil
        scheduleCompress(debounce: false)
    }

    private func loadPicked(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task { @MainActor in
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                toast.show(L10n.t("Couldn't read this image — try another"))
                photoItem = nil
                return
            }
            compressTask?.cancel()
            source = SourceImage(image: image, originalData: data, name: L10n.t("Photo"), sampleID: nil)
            result = nil
            resultURL = nil
            photoItem = nil
            scheduleCompress(debounce: false)
        }
    }

    private func selectTarget(_ kb: Int) {
        targetKB = kb
        if !Self.presets.contains(kb) {
            customKB = min(5000, max(50, kb))
            customText = "\(customKB)"
        }
        saveTarget()
        scheduleCompress(debounce: true)
    }

    private func applyCustom(_ kb: Int, syncText: Bool = true) {
        let clamped = min(5000, max(50, kb))
        customKB = clamped
        targetKB = clamped
        if syncText { customText = "\(clamped)" }
        saveTarget()
        scheduleCompress(debounce: true)
    }

    private func commitCustomText() {
        let value = Int(customText) ?? customKB
        let clamped = min(5000, max(50, value))
        customText = "\(clamped)"
        applyCustom(clamped, syncText: false)
    }

    private func saveTarget() {
        UserDefaults.standard.set(targetKB, forKey: "doclite.target_kb")
    }

    private func scheduleCompress(debounce: Bool) {
        guard let source else { return }
        let kb = targetKB
        let token = UUID()
        jobID = token
        busy = true
        result = nil
        resultURL = nil
        compressTask?.cancel()
        compressTask = Task { @MainActor in
            if debounce {
                try? await Task.sleep(nanoseconds: 220_000_000)
            }
            if Task.isCancelled { return }
            let res = await Task.detached(priority: .userInitiated) {
                CompressionEngine.compress(source.image, targetKB: kb, maxEdge: 2500)
            }.value
            guard jobID == token else { return }
            busy = false
            if let res {
                result = res
                let fname = fileName(for: source, result: res)
                resultFileName = fname
                resultURL = ExportStore.write(res.data, fileName: fname)
            } else {
                toast.show(L10n.t("Compression failed — try another image"))
            }
        }
    }

    private func fileName(for source: SourceImage, result: CompressResult) -> String {
        let base: String
        if let sid = source.sampleID {
            base = "doclite-sample-\(sid)"
        } else {
            base = ExportStore.sanitized(source.name, fallback: "image")
        }
        let tier = SizeFormat.targetLabel(targetKB).replacingOccurrences(of: " ", with: "")
        return "\(base)-\(tier)-\(result.pixelWidth)x\(result.pixelHeight).jpg"
    }

    private func saveResult() {
        guard let result, let source else { return }
        let name = fileName(for: source, result: result)
        PhotoSaver.save(data: result.data, fileName: name) { ok in
            toast.show(ok ? L10n.t("Saved to Photos") : L10n.t("Couldn't save to Photos. Check photo access in Settings."))
        }
    }

    private func runBatch(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else { return }
        batchBusy = true
        batchResults = []
        let kb = targetKB
        Task { @MainActor in
            var collected: [BatchCompressItem] = []
            for (index, item) in items.enumerated() {
                guard let data = try? await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else { continue }
                let res = await Task.detached(priority: .userInitiated) {
                    CompressionEngine.compress(image, targetKB: kb, maxEdge: 2500)
                }.value
                if let res {
                    collected.append(BatchCompressItem(name: L10n.f("Photo %d", index + 1),
                                                       originalBytes: data.count, result: res))
                }
            }
            batchResults = collected
            batchBusy = false
            batchItems = []
            if !collected.isEmpty {
                toast.show(L10n.f("Compressed %d photos", collected.count))
            }
        }
    }

    private func saveBatch() {
        guard !batchResults.isEmpty else { return }
        let items: [(data: Data, fileName: String)] = batchResults.enumerated().map { index, item in
            let name = "doclite-batch-\(index + 1)-\(SizeFormat.targetLabel(targetKB).replacingOccurrences(of: " ", with: "")).jpg"
            return (item.result.data, name)
        }
        let total = items.count
        PhotoSaver.saveAll(items) { saved in
            if saved == total {
                toast.show(L10n.f("Saved %d photos to Photos", saved))
            } else {
                toast.show(L10n.t("Couldn't save to Photos. Check photo access in Settings."))
            }
        }
    }
}
