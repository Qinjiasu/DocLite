import SwiftUI
import UIKit

/// 外观：跟随系统 / 白天 / 晚上。手动选的那一档记在本机，下次打开还是它。
enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return L10n.t("Follow system")
        case .light: return L10n.t("Day")
        case .dark: return L10n.t("Night")
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// 界面语言：中文 / English。设置页一键切换，整页立刻换字。
enum AppLanguage: String {
    case zh
    case en
}

/// 全 App 共用的一份外观与语言状态：改一次，根视图和弹出层立刻换色 / 换字。
@MainActor
final class AppearanceStore: ObservableObject {
    static let shared = AppearanceStore()

    static let defaultsKey = "doclite.appearance"

    private let defaults: UserDefaults

    @Published private(set) var mode: AppAppearance = .system
    @Published private(set) var language: AppLanguage = .zh

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let stored = defaults.string(forKey: Self.defaultsKey) ?? ""
        if let saved = AppAppearance(rawValue: stored) {
            mode = saved
        } else {
            mode = .system
        }
        if let saved = defaults.string(forKey: L10n.languageKey), let lang = AppLanguage(rawValue: saved) {
            language = lang
        } else {
            let preferred = Bundle.main.preferredLocalizations.first
                ?? Locale.preferredLanguages.first
                ?? "zh-Hans"
            language = preferred.lowercased().hasPrefix("zh") ? .zh : .en
        }
    }

    var colorScheme: ColorScheme? { mode.colorScheme }

    var isChinese: Bool { language == .zh }

    func select(_ next: AppAppearance) {
        guard next != mode else { return }
        mode = next
        defaults.set(next.rawValue, forKey: Self.defaultsKey)
    }

    /// 顶栏那颗一键按钮：现在是晚上就切回白天，否则切到晚上。
    func toggle(currentlyDark: Bool) {
        select(currentlyDark ? .light : .dark)
    }

    /// 设置页语言行：立即切换，不必重启 App。
    func toggleLanguage() {
        language = language == .zh ? .en : .zh
        defaults.set(language.rawValue, forKey: L10n.languageKey)
    }

    func selectLanguage(_ next: AppLanguage) {
        guard next != language else { return }
        language = next
        defaults.set(next.rawValue, forKey: L10n.languageKey)
    }
}

/// 把当前外观落到这一层视图上（主界面与各个弹出层共用）。
private struct AppearanceModifier: ViewModifier {
    @EnvironmentObject private var appearance: AppearanceStore

    func body(content: Content) -> some View {
        content.preferredColorScheme(appearance.colorScheme)
    }
}

extension View {
    /// 让这一层（通常是弹出的 sheet）跟主界面同一套明暗。
    func appAppearance() -> some View {
        modifier(AppearanceModifier())
    }
}

/// 顶栏右上角的 ☀️ / 🌙：亮着时显示月亮，暗着时显示太阳，按一下就换。
struct ThemeToggleButton: View {
    var size: CGFloat = 36

    @EnvironmentObject private var appearance: AppearanceStore
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool {
        switch appearance.mode {
        case .dark: return true
        case .light: return false
        case .system: return colorScheme == .dark
        }
    }

    var body: some View {
        Button {
            appearance.toggle(currentlyDark: isDark)
            Haptics.tap()
        } label: {
            Image(systemName: isDark ? "sun.max.fill" : "moon.fill")
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(isDark ? Theme.gold : Theme.ink2)
                .frame(width: size, height: size)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.fill))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.t("Day / night"))
    }
}

/// 设置页里的三段选择：跟随系统 / 白天 / 晚上。
struct AppearancePicker: View {
    @EnvironmentObject private var appearance: AppearanceStore

    var body: some View {
        HStack(spacing: 8) {
            ForEach(AppAppearance.allCases) { mode in
                chip(mode)
            }
        }
    }

    private func chip(_ mode: AppAppearance) -> some View {
        let isOn = appearance.mode == mode
        return Button {
            appearance.select(mode)
            Haptics.select()
        } label: {
            VStack(spacing: 4) {
                Image(systemName: mode.symbol)
                    .font(.system(size: 13, weight: .semibold))
                Text(mode.label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .foregroundStyle(isOn ? Theme.accentDeep : Theme.ink2)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(isOn ? Theme.accentSoft : Theme.fill))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isOn ? Theme.accent : Theme.line, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(mode.label)
    }
}
