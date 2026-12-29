import Foundation

struct Place: Equatable, Hashable, Identifiable, Sendable {
    let id: String
    let title: String
    let address: String
    let coordinate: Coordinate
}

struct PlaceSuggestion: Equatable, Hashable, Identifiable, Sendable {
    let id: String
    let primaryText: String
    let secondaryText: String

    var fullText: String {
        secondaryText.isEmpty ? primaryText : "\(primaryText), \(secondaryText)"
    }
}
