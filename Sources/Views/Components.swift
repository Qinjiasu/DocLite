import SafariServices
import SwiftUI
import UIKit

// MARK: - Toast

/// 底部悬浮提示：导出成功、保存相册之类的小反馈。
@MainActor
final class ToastCenter: ObservableObject {
    static let shared = ToastCenter()

    @Published var message: String?
    private var hideTask: Task<Void, Never>?

    func show(_ text: String) {
        message = text
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            guard !Task.isCancelled else { return }
            self?.message = nil
        }
    }

    func hide() {
        hideTask?.cancel()
        message = nil
    }
}

struct ToastView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color(hex: "FBF7F1"))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Capsule().fill(Color(hex: "181411").opacity(0.94)))
            .shadow(color: Color.black.opacity(0.35), radius: 14, y: 6)
            .padding(.horizontal, 24)
    }
}

// MARK: - Cards & headings

struct SectionCard<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var trailing: String? = nil
    private let content: Content

    init(title: String, subtitle: String? = nil, trailing: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.system(size: 15.5, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                Spacer(minLength: 4)
                if let trailing {
                    Text(trailing)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            content
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).stroke(Theme.line2, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.07), radius: 16, y: 9)
    }
}

struct NoteText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12.5))
            .foregroundStyle(Theme.muted)
            .fixedSize(horizontal: false, vertical: true)
            .lineSpacing(2)
    }
}

struct SheetHeader: View {
    let title: String
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(Theme.ink)
                .lineLimit(1)
            Spacer(minLength: 8)
            Button {
                onClose()
                Haptics.tap()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.ink2)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Theme.fill))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.t("Close"))
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }
}

struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(Theme.line2)
            .frame(height: 1)
    }
}

// MARK: - Buttons & chips

struct ActionButton: View {
    enum Kind { case primary, outline, soft }

    let title: String
    var icon: String? = nil
    var kind: Kind = .outline
    var height: CGFloat = 50
    var fontSize: CGFloat = 15
    var enabled: Bool = true
    let action: () -> Void

    private var foreground: Color {
        switch kind {
        case .primary: return Theme.onAccent
        case .outline, .soft: return Theme.ink
        }
    }

    private var background: AnyShapeStyle {
        switch kind {
        case .primary: return AnyShapeStyle(Theme.accentGradient)
        case .outline, .soft: return AnyShapeStyle(Theme.fill)
        }
    }

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 8) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: fontSize + 1, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: fontSize, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, minHeight: height)
            .padding(.horizontal, 14)
            .foregroundStyle(foreground)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(background))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(enabled ? 1 : 0.38)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct ChipButton: View {
    let title: String
    var selected: Bool = false
    var locked: Bool = false
    var symbol: String? = nil
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 5) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 13, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 13.5, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if locked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 9, weight: .bold))
                        .opacity(0.8)
                }
            }
            .padding(.horizontal, 13)
            .frame(minHeight: 40)
            .foregroundStyle(selected ? Theme.accentDeep : Theme.ink2)
            .background(Capsule().fill(selected ? Theme.accentSoft : Theme.fill))
            .overlay(Capsule().stroke(selected ? Theme.accent : Color.clear, lineWidth: 1.5))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct ProBadge: View {
    var body: some View {
        Text("PRO")
            .font(.system(size: 9.5, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(Theme.accentGradient))
    }
}

/// 设置面板里的一行：图标、标题、副标题、右侧数值与箭头。
struct SettingsRow: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    var arrow: Bool = false
    var tint: Color? = nil
    var badge: String? = nil
    var action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(tint ?? Theme.accent)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.ink)
                        .multilineTextAlignment(.leading)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 6)
                if let badge {
                    ProBadge()
                }
                if let value {
                    Text(value)
                        .font(.system(size: 13.5))
                        .foregroundStyle(Theme.ink2)
                        .lineLimit(1)
                }
                if arrow {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.faint)
                }
            }
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - System sheets

struct ShareItems: Identifiable {
    let id = UUID()
    let items: [Any]
}

/// 系统分享面板：发微信、存相册、发 X 都由用户自己选。
struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct SafariTarget: Identifiable {
    let id = UUID()
    let url: URL
}

struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let configuration = SFSafariViewController.Configuration()
        configuration.entersReaderIfAvailable = false
        configuration.barCollapsingEnabled = true
        let controller = SFSafariViewController(url: url, configuration: configuration)
        controller.preferredControlTintColor = UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? "8AB0FF" : "1F4FD8")
        }
        controller.dismissButtonStyle = .close
        return controller
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

// MARK: - Export helper

/// 把导出数据写到临时文件，方便用系统分享面板 / ShareLink 分享，并生成统一文件名。
enum ExportStore {
    static func write(_ data: Data, fileName: String) -> URL? {
        let safe = fileName.replacingOccurrences(of: "/", with: "_")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(safe)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    static func sanitized(_ name: String, fallback: String) -> String {
        let base = (name as NSString).deletingPathExtension
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = base.unicodeScalars.map { allowed.contains($0) ? String($0) : "_" }.joined()
        let text = String(cleaned).replacingOccurrences(of: "__", with: "_")
        let trimmed = String(text.prefix(40))
        return trimmed.isEmpty ? fallback : trimmed
    }
}
