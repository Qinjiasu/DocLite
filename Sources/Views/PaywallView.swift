import SwiftUI

/// 为什么弹出付费墙：碰到自定义 KB、超过免费页数、批量导出时给出对应说明。
enum ProReason {
    case general
    case customKB
    case imagePDFLimit
    case pdfPageLimit
    case batchExport

    var message: String {
        switch self {
        case .general:
            return L10n.t("Unlock custom exact KB, unlimited PDF pages and batch export.")
        case .customKB:
            return L10n.t("Custom exact KB targets (50–5000 KB) are part of DocLite Pro.")
        case .imagePDFLimit:
            return L10n.t("The free plan turns up to 3 images into a PDF. Pro is unlimited.")
        case .pdfPageLimit:
            return L10n.t("The free plan merges and shrinks PDFs up to 2 pages. Pro is unlimited.")
        case .batchExport:
            return L10n.t("Compress and save several photos in one go with Pro.")
        }
    }
}

/// 碰到免费额度或 Pro 功能时弹出来的付费墙：$0.99 一次买断，无订阅。
struct ProPaywallView: View {
    let reason: ProReason

    @EnvironmentObject private var store: StoreManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: L10n.t("DocLite Pro")) { dismiss() }

            ScrollView {
                VStack(spacing: 16) {
                    heroCard
                    featureCard
                    Text(reason.message)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)

                    if let error = store.errorMessage {
                        Text(error)
                            .font(.system(size: 12))
                            .foregroundStyle(Color(hex: "EE857A"))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }

                    VStack(spacing: 10) {
                        Button {
                            Task {
                                let success = await store.purchasePro()
                                if success {
                                    Haptics.success()
                                    dismiss()
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if store.isPurchasing {
                                    ProgressView()
                                        .progressViewStyle(.circular)
                                        .tint(Theme.onGold)
                                } else {
                                    Image(systemName: "crown.fill")
                                        .font(.system(size: 14, weight: .bold))
                                    Text(store.isPro ? L10n.t("Pro unlocked") : L10n.f("Unlock Pro for %@", store.displayPrice))
                                        .font(.system(size: 16, weight: .heavy))
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .foregroundStyle(Theme.onGold)
                            .background(RoundedRectangle(cornerRadius: 15, style: .continuous).fill(Theme.goldGradient))
                            .shadow(color: Theme.proGold.opacity(0.35), radius: 14, y: 6)
                        }
                        .buttonStyle(.plain)
                        .disabled(store.isPurchasing || store.isPro)

                        HStack(spacing: 22) {
                            Button(L10n.t("Restore purchase")) {
                                Task {
                                    await store.restorePurchases()
                                    if store.isPro {
                                        Haptics.success()
                                        dismiss()
                                    }
                                }
                            }
                            Button(L10n.t("Maybe later")) { dismiss() }
                        }
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.ink2)
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 4)

                    Text(L10n.t("One-time purchase, no subscription, family sharing supported. Billed through the App Store."))
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.faint)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 18)
                        .padding(.bottom, 12)
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
            }
        }
        .background(Theme.sheet.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .onAppear { store.clearError() }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("DOCLITE PRO")
                .font(Theme.mono(10.5, weight: .semibold))
                .tracking(2)
                .foregroundStyle(Theme.proGold.opacity(0.9))

            VStack(alignment: .leading, spacing: 4) {
                Text(store.isPro ? L10n.t("Pro unlocked") : L10n.f("%@ · lifetime", store.displayPrice))
                    .font(Theme.display(26, weight: .bold))
                    .foregroundStyle(Theme.proText)
                Text(L10n.t("Lifetime · pay once, keep forever"))
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.proText.opacity(0.75))
            }

            VStack(alignment: .leading, spacing: 7) {
                proLine(L10n.t("Custom exact KB target (50–5000 KB)"))
                proLine(L10n.t("Unlimited pages for image → PDF"))
                proLine(L10n.t("Unlimited PDF merge & page-by-page shrink"))
                proLine(L10n.t("Batch compress & export multiple photos"))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Theme.proGradient)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.proGold.opacity(0.35), lineWidth: 1)
        )
    }

    private func proLine(_ text: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Theme.proGold)
            Text(text)
                .font(.system(size: 13.5))
                .foregroundStyle(Theme.proText.opacity(0.92))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var featureCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            featureRow(icon: "slider.horizontal.3",
                       title: L10n.t("Custom exact KB"),
                       detail: L10n.t("Drag from 50 KB to 5000 KB or type a number — hit a target like 350 KB precisely."))
            featureRow(icon: "doc.on.doc.fill",
                       title: L10n.t("Unlimited image → PDF"),
                       detail: L10n.t("The free plan fits 3 pages. Pro turns as many images as you like into one standard PDF."))
            featureRow(icon: "square.on.square",
                       title: L10n.t("Unlimited PDF merge & shrink"),
                       detail: L10n.t("Merge any number of PDFs and resample every page to match your target size."))
            featureRow(icon: "photo.stack",
                       title: L10n.t("Batch export"),
                       detail: L10n.t("Compress up to 12 photos at once and save them all to Photos in one tap."))
            featureRow(icon: "infinity",
                       title: L10n.t("Free core stays free"),
                       detail: L10n.t("4 presets (200 KB / 500 KB / 1 MB / 2 MB), 3-page image → PDF and 2-page PDF tools are always free."))
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.line2, lineWidth: 1))
    }

    private func featureRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(detail)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
