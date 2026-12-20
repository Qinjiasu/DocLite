import SwiftUI

enum DocTab: String, CaseIterable, Identifiable {
    case compress
    case imagePDF
    case pdfTools
    case settings

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .compress: return "Compress"
        case .imagePDF: return "Img → PDF"
        case .pdfTools: return "PDF Tools"
        case .settings: return "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .compress: return "target"
        case .imagePDF: return "photo.on.rectangle.angled"
        case .pdfTools: return "square.on.square"
        case .settings: return "gearshape"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var appearance: AppearanceStore
    @EnvironmentObject private var toast: ToastCenter
    @Environment(\.openURL) private var openURL

    @State private var tab: DocTab = .compress

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            Theme.pageGlow

            VStack(spacing: 0) {
                header
                // 四个页面都留在视图树里，切到别的标签再回来时进度与文件都还在。
                ZStack {
                    PhotoCompressView()
                        .opacity(tab == .compress ? 1 : 0)
                        .allowsHitTesting(tab == .compress)
                        .accessibilityHidden(tab != .compress)
                    ImageToPDFView()
                        .opacity(tab == .imagePDF ? 1 : 0)
                        .allowsHitTesting(tab == .imagePDF)
                        .accessibilityHidden(tab != .imagePDF)
                    PDFToolsView()
                        .opacity(tab == .pdfTools ? 1 : 0)
                        .allowsHitTesting(tab == .pdfTools)
                        .accessibilityHidden(tab != .pdfTools)
                    SettingsView()
                        .opacity(tab == .settings ? 1 : 0)
                        .allowsHitTesting(tab == .settings)
                        .accessibilityHidden(tab != .settings)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                tabBar
            }

            if let message = toast.message {
                VStack {
                    Spacer()
                    ToastView(text: message)
                        .padding(.bottom, 92)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
                .allowsHitTesting(false)
                .zIndex(50)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: toast.message)
    }

    // MARK: - 顶栏

    private var header: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.adaptive(light: "111214", dark: "F3F4F6"))
                .frame(width: 40, height: 40)
                .overlay(
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Color.adaptive(light: "FFFFFF", dark: "111214"))
                )
                .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 5)

            VStack(alignment: .leading, spacing: 1) {
                Text("DocLite")
                    .font(Theme.display(25, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(L10n.t("Compression & PDF · on-device"))
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Spacer(minLength: 4)

            Button {
                if let url = AppLinks.xURL { openURL(url) }
            } label: {
                Text("𝕏")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.ink2)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.fill))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("@Qgg1688")

            ThemeToggleButton(size: 36)

            Button {
                Haptics.tap()
                tab = .settings
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(tab == .settings ? Theme.accent : Theme.ink2)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.fill))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t("Settings"))
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(Theme.paper.opacity(0.9))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.line2).frame(height: 1)
        }
    }

    // MARK: - 底部标签栏

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(DocTab.allCases) { item in
                let on = tab == item
                Button {
                    switchTab(item)
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 19, weight: .semibold))
                        Text(L10n.t(item.titleKey))
                            .font(.system(size: 11, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(on ? Theme.accentDeep : Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .overlay(alignment: .top) {
                        if on {
                            Capsule().fill(Theme.accent).frame(width: 18, height: 3)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isSelected] : [])
            }
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .background(Theme.paper.opacity(0.95).ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(Theme.line2).frame(height: 1)
        }
    }

    private func switchTab(_ next: DocTab) {
        guard next != tab else { return }
        Haptics.tap()
        tab = next
    }
}
