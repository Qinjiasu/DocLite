import Foundation

/// 单个入口处理所有用户可见文案。
///
/// 英文原文同时就是 `Localizable.strings` 里的键：中文放在 `zh-Hans.lproj`，英文放在 `en.lproj`。
/// 界面语言可以在 App 里一键切换（设置页），保存在 `doclite.lang`；没有手动选过时跟随系统语言。
/// 每次调用都按当前语言去对应的 `.lproj` 里取文案，所以切换后不需要重启。
enum L10n {
    static let languageKey = "doclite.lang"

    /// 当前界面语言是否是中文。
    static var isChinese: Bool {
        if let saved = UserDefaults.standard.string(forKey: languageKey) {
            return saved == "zh"
        }
        let preferred = Bundle.main.preferredLocalizations.first
            ?? Locale.preferredLanguages.first
            ?? "zh-Hans"
        return preferred.lowercased().hasPrefix("zh")
    }

    private static let zhBundle: Bundle? = {
        if let path = Bundle.main.path(forResource: "zh-Hans", ofType: "lproj") {
            return Bundle(path: path)
        }
        return nil
    }()

    private static let enBundle: Bundle? = {
        if let path = Bundle.main.path(forResource: "en", ofType: "lproj") {
            return Bundle(path: path)
        }
        return nil
    }()

    private static var activeBundle: Bundle {
        if isChinese {
            return zhBundle ?? .main
        }
        return enBundle ?? .main
    }

    static func t(_ key: String) -> String {
        activeBundle.localizedString(forKey: key, value: key, table: nil)
    }

    static func f(_ key: String, _ args: CVarArg...) -> String {
        String(format: t(key), arguments: args)
    }
}
