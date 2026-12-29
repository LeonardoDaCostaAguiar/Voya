import UIKit

enum Appearance {
    @MainActor
    static func configure() {
        let tabBar = UITabBarAppearance()
        tabBar.configureWithOpaqueBackground()
        tabBar.backgroundColor = Palette.surface.uiColor
        let baseFont = UIFont(name: SoraWeight.medium.fontName, size: 11)
            ?? UIFont.systemFont(ofSize: 11, weight: .medium)
        let font = UIFontMetrics.default.scaledFont(for: baseFont)
        let layouts: [UITabBarItemAppearance] = [
            tabBar.stackedLayoutAppearance,
            tabBar.inlineLayoutAppearance,
            tabBar.compactInlineLayoutAppearance
        ]
        for layout in layouts {
            layout.normal.iconColor = Palette.textSecondary.uiColor
            layout.normal.titleTextAttributes = [
                .foregroundColor: Palette.textSecondary.uiColor,
                .font: font
            ]
            layout.selected.iconColor = Palette.accent.uiColor
            layout.selected.titleTextAttributes = [
                .foregroundColor: Palette.accent.uiColor,
                .font: font
            ]
        }
        UITabBar.appearance().standardAppearance = tabBar
        UITabBar.appearance().scrollEdgeAppearance = tabBar

        let navigationBar = UINavigationBarAppearance()
        navigationBar.configureWithTransparentBackground()
        let baseTitleFont = UIFont(name: SoraWeight.bold.fontName, size: 17)
            ?? UIFont.systemFont(ofSize: 17, weight: .bold)
        let titleFont = UIFontMetrics.default.scaledFont(for: baseTitleFont)
        navigationBar.titleTextAttributes = [
            .foregroundColor: Palette.textPrimary.uiColor,
            .font: titleFont
        ]
        UINavigationBar.appearance().standardAppearance = navigationBar
        UINavigationBar.appearance().scrollEdgeAppearance = navigationBar
        UINavigationBar.appearance().compactAppearance = navigationBar
        UINavigationBar.appearance().tintColor = Palette.textPrimary.uiColor
    }
}
