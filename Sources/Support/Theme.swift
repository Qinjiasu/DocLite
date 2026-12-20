import SwiftUI
import UIKit

/// DocLite 的「档案纸 × 墨水蓝」配色，与已验收的 Mini-App 一一对应。
/// 白天是冷调纸面 + 墨黑文字 + 档案蓝主色；夜里是同一张桌灯关掉：深炭底 + 柔和亮蓝。
enum Theme {
    // 背景
    static var paper: Color { .adaptive(light: "F5F6F8", dark: "0F1013") }
    static var card: Color { .adaptive(light: "FFFFFF", dark: "1A1C21") }
    static var fill: Color { .adaptive(light: "F0F2F5", dark: "FFFFFF", lightAlpha: 1, darkAlpha: 0.065) }
    static var fill2: Color { .adaptive(light: "E4E7EC", dark: "FFFFFF", lightAlpha: 1, darkAlpha: 0.12) }
    static var sheet: Color { .adaptive(light: "FFFFFF", dark: "1A1C21") }
    static var stage: Color { .adaptive(light: "F0F2F5", dark: "FFFFFF", lightAlpha: 1, darkAlpha: 0.065) }

    // 墨色
    static var ink: Color { .adaptive(light: "111214", dark: "F3F4F6") }
    static var ink2: Color { .adaptive(light: "3C4048", dark: "D3D6DC") }
    static var muted: Color { .adaptive(light: "666B73", dark: "AEB3BD") }
    static var faint: Color { .adaptive(light: "959BA4", dark: "7C828E") }
    static var line: Color { .adaptive(light: "111214", dark: "F3F4F6", lightAlpha: 0.08, darkAlpha: 0.10) }
    static var line2: Color { .adaptive(light: "111214", dark: "F3F4F6", lightAlpha: 0.05, darkAlpha: 0.06) }

    // 主色：档案蓝
    static var accent: Color { .adaptive(light: "1F4FD8", dark: "8AB0FF") }
    static var accentDeep: Color { .adaptive(light: "173CA8", dark: "B3CCFF") }
    static var accentSoft: Color { .adaptive(light: "1F4FD8", dark: "8AB0FF", lightAlpha: 0.10, darkAlpha: 0.15) }
    static var accentLine: Color { .adaptive(light: "1F4FD8", dark: "8AB0FF", lightAlpha: 0.55, darkAlpha: 0.55) }
    static var onAccent: Color { .adaptive(light: "FFFFFF", dark: "0E1730") }

    // 语义色
    static var danger: Color { .adaptive(light: "C4352A", dark: "FF7A7A") }
    static var good: Color { .adaptive(light: "0F7A4A", dark: "4ADE9B") }
    static var goodSoft: Color { .adaptive(light: "0F7A4A", dark: "4ADE9B", lightAlpha: 0.10, darkAlpha: 0.12) }
    static var gold: Color { .adaptive(light: "B07A12", dark: "F2B84B") }
    static var proGold: Color { .adaptive(light: "D99A1E", dark: "F2B84B") }
    static var onGold: Color { .fixed("241D14") }
    static var proText: Color { .fixed("FFF8F5") }

    static var accentGradient: LinearGradient {
        LinearGradient(colors: [Color(hex: "2A5CE6"), Color(hex: "173CA8")],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var accentGradientDark: LinearGradient {
        LinearGradient(colors: [Color(hex: "9DBEFF"), Color(hex: "6C9BFF")],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    /// 付费墙英雄卡：夜蓝到档案蓝的深色渐变。
    static var proGradient: LinearGradient {
        LinearGradient(colors: [Color(hex: "0E1117"), Color(hex: "141A26"), Color(hex: "1E2F6B")],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var goldGradient: LinearGradient {
        LinearGradient(colors: [Color(hex: "F5C25B"), Color(hex: "DE9A24")],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static let corner: CGFloat = 22

    /// 标题衬线（New York），取编辑感的档案气质。
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }

    static func text(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }

    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    /// 首页背后的柔光（与 Mini-App 的纸面光感一致）。
    static var pageGlow: some View {
        ZStack {
            RadialGradient(colors: [Theme.accentSoft, .clear], center: UnitPoint(x: 0.9, y: 0.0),
                           startRadius: 10, endRadius: 320)
            RadialGradient(colors: [Theme.accentSoft, .clear], center: UnitPoint(x: 0.0, y: 0.9),
                           startRadius: 10, endRadius: 300)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
