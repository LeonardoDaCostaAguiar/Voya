import SwiftUI

enum SoraWeight: CaseIterable {
    case regular
    case medium
    case semibold
    case bold

    var fontName: String {
        switch self {
        case .regular: return "Sora-Regular"
        case .medium: return "Sora-Medium"
        case .semibold: return "Sora-SemiBold"
        case .bold: return "Sora-Bold"
        }
    }

    var fileName: String {
        fontName + ".ttf"
    }
}

extension Font {
    static func sora(_ weight: SoraWeight, size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        .custom(weight.fontName, size: size, relativeTo: style)
    }
}

enum Typography {
    static let largeTitle = Font.sora(.bold, size: 30, relativeTo: .largeTitle)
    static let title = Font.sora(.bold, size: 22, relativeTo: .title2)
    static let fare = Font.sora(.bold, size: 26, relativeTo: .title)
    static let headline = Font.sora(.semibold, size: 17, relativeTo: .headline)
    static let body = Font.sora(.regular, size: 16, relativeTo: .body)
    static let bodyBold = Font.sora(.bold, size: 16, relativeTo: .body)
    static let button = Font.sora(.semibold, size: 16, relativeTo: .headline)
    static let caption = Font.sora(.medium, size: 12, relativeTo: .caption)
    static let captionBold = Font.sora(.bold, size: 12, relativeTo: .caption)
    static let captionSmall = Font.sora(.medium, size: 11, relativeTo: .caption)
    static let routeAddress = Font.sora(.medium, size: 14, relativeTo: .subheadline)
    static let activityStatus = Font.sora(.semibold, size: 14, relativeTo: .subheadline)
}
