import SwiftUI

struct VoyaLogo: View {
    enum Style {
        static let navigationBaseHeight: CGFloat = 24
        static let navigationScale: CGFloat = 1.3
        static let navigationMaximumHeight: CGFloat = 44

        case navigation
        case splash

        var height: CGFloat {
            switch self {
            case .navigation: return min(
                Self.navigationBaseHeight * Self.navigationScale,
                Self.navigationMaximumHeight
            )
            case .splash: return 76
            }
        }
    }

    var style: Style = .navigation

    var body: some View {
        Image("VoyaLogo")
            .resizable()
            .scaledToFit()
            .frame(height: style.height)
            .accessibilityLabel(Text(verbatim: "Voya"))
            .accessibilityIdentifier(AccessibilityID.logo)
    }
}
