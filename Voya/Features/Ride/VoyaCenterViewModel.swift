import Foundation

enum MusicService: String, CaseIterable, Identifiable, Sendable {
    case appleMusic
    case spotify

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appleMusic: return "Apple Music"
        case .spotify: return "Spotify"
        }
    }

    var icon: String {
        switch self {
        case .appleMusic: return "music.note"
        case .spotify: return "waveform"
        }
    }
}

@MainActor
final class VoyaCenterViewModel: ObservableObject {
    nonisolated static let temperatureRange = 17...25
    nonisolated static let defaultTemperature = 21

    @Published private(set) var temperature = VoyaCenterViewModel.defaultTemperature
    @Published var selectedService: MusicService = .appleMusic
    @Published private(set) var syncedService: MusicService?

    var canIncreaseTemperature: Bool {
        temperature < Self.temperatureRange.upperBound
    }

    var canDecreaseTemperature: Bool {
        temperature > Self.temperatureRange.lowerBound
    }

    func increaseTemperature() {
        guard canIncreaseTemperature else { return }
        temperature += 1
    }

    func decreaseTemperature() {
        guard canDecreaseTemperature else { return }
        temperature -= 1
    }

    func syncPlaylist() {
        syncedService = selectedService
    }

    func reset() {
        temperature = Self.defaultTemperature
        selectedService = .appleMusic
        syncedService = nil
    }
}
