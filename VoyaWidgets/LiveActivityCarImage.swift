import Foundation

enum LiveActivityCarImage {
    static func smallName(for spriteName: String) -> String {
        switch spriteName {
        case "TopCarComfort":
            return "TopCarComfortSmall"
        case "TopCarAurora":
            return "TopCarAuroraSmall"
        default:
            return spriteName
        }
    }
}
