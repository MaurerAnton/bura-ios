// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI
import BuraCore

public struct BuraThemeContext {
    public let isDark: Bool
    public let appColors: AppColors

    public var background: Color {
        isDark ? Color(red: 0.07, green: 0.09, blue: 0.14) : Color(red: 0.95, green: 0.96, blue: 0.98)
    }

    public var cardSurface: Color {
        isDark ? Color(red: 0.12, green: 0.15, blue: 0.21) : Color.white
    }

    public var cardSecondary: Color {
        isDark ? Color(red: 0.17, green: 0.21, blue: 0.29) : Color(red: 0.93, green: 0.95, blue: 0.98)
    }

    public var primaryText: Color {
        isDark ? Color.white : Color(red: 0.09, green: 0.11, blue: 0.16)
    }

    public var secondaryText: Color {
        isDark ? Color(red: 0.72, green: 0.76, blue: 0.84) : Color(red: 0.38, green: 0.42, blue: 0.50)
    }

    public var accent: Color {
        isDark ? Color(red: 0.39, green: 0.71, blue: 0.96) : Color(red: 0.13, green: 0.59, blue: 0.95)
    }

    public var divider: Color {
        isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08)
    }

    public var heroGradient: LinearGradient {
        if isDark {
            return LinearGradient(
                colors: [
                    Color(red: 0.10, green: 0.18, blue: 0.34),
                    Color(red: 0.12, green: 0.15, blue: 0.22)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            return LinearGradient(
                colors: [
                    Color(red: 0.16, green: 0.44, blue: 0.82),
                    Color(red: 0.24, green: 0.60, blue: 0.90)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    public static func from(mode: ThemeMode, colorScheme: ColorScheme) -> BuraThemeContext {
        let resolvedDark: Bool
        switch mode {
        case .dark: resolvedDark = true
        case .light: resolvedDark = false
        case .followSystem: resolvedDark = colorScheme == .dark
        }
        return BuraThemeContext(
            isDark: resolvedDark,
            appColors: resolvedDark ? .forDarkTheme : .forLightTheme
        )
    }
}

public struct BuraCardModifier: ViewModifier {
    let theme: BuraThemeContext
    var padding: CGFloat = 14
    var cornerRadius: CGFloat = 16

    public func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(theme.cardSurface)
                    .shadow(color: Color.black.opacity(theme.isDark ? 0.25 : 0.07), radius: 8, x: 0, y: 3)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(theme.divider, lineWidth: 0.6)
            )
    }
}

extension View {
    public func buraCard(theme: BuraThemeContext, padding: CGFloat = 14, cornerRadius: CGFloat = 16) -> some View {
        modifier(BuraCardModifier(theme: theme, padding: padding, cornerRadius: cornerRadius))
    }
}
