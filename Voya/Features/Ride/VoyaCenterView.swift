import SwiftUI

struct VoyaCenterView: View {
    @ObservedObject var model: VoyaCenterViewModel
    let onClose: () -> Void

    @Environment(\.unitSystem) private var units
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.voyaReduceMotion) private var reduceMotion
    @State private var showsScanner = false
    @ScaledMetric(relativeTo: .caption) private var scaledBadgeSize: CGFloat = 24

    private var badgeSize: CGFloat {
        min(scaledBadgeSize, 40)
    }

    private var steps: [L10n] {
        [.centerPairStep1, .centerPairStep2, .centerPairStep3, .centerPairStep4]
    }

    private var rangeText: String {
        let range = VoyaCenterViewModel.temperatureRange
        return String(
            format: L10n.centerClimateRange.localized,
            Formatters.temperature(Double(range.lowerBound), units: units),
            Formatters.temperature(Double(range.upperBound), units: units)
        )
    }

    var body: some View {
        FittedSheet {
            VStack(spacing: 16) {
                HStack(alignment: .top) {
                    Text(L10n.rideVoyaCenter)
                        .font(Typography.largeTitle)
                        .foregroundStyle(Palette.textPrimary.color)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 12)
                    CircleCloseButton(identifier: AccessibilityID.centerClose, action: onClose)
                }
                pairing
                climate
                music
            }
            .padding(20)
        }
        .screenEntrance()
        .fullScreenCover(isPresented: $showsScanner) {
            QRScannerView {
                showsScanner = false
            }
        }
    }

    private var pairing: some View {
        SettingsSection(title: .centerPairTitle) {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: 12) {
                        Text(verbatim: String(index + 1))
                            .font(Typography.captionBold)
                            .foregroundStyle(colorScheme == .dark ? Palette.onSignal.color : Palette.onAccent.color)
                            .frame(width: badgeSize, height: badgeSize)
                            .background(Circle().fill(Palette.accent.color))
                            .accessibilityHidden(true)
                        Text(step)
                            .font(Typography.body)
                            .foregroundStyle(Palette.textPrimary.color)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            Button {
                showsScanner = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.title3)
                        .accessibilityHidden(true)
                    Text(L10n.centerScan)
                }
            }
            .buttonStyle(.flat(.primary, size: .regular))
            .accessibilityIdentifier(AccessibilityID.centerScan)
        }
    }

    private var climate: some View {
        SettingsSection(title: .centerClimateTitle) {
            HStack(spacing: 16) {
                Button {
                    model.decreaseTemperature()
                } label: {
                    Image(systemName: "minus")
                        .font(.title3.weight(.semibold))
                }
                .buttonStyle(.flat(.secondary, size: .regular))
                .frame(width: 72)
                .disabled(!model.canDecreaseTemperature)
                .accessibilityLabel(Text(L10n.centerTempDown))
                .accessibilityHint(Text(model.canDecreaseTemperature ? "" : L10n.centerTempMinReached.localized))
                .accessibilityIdentifier(AccessibilityID.centerTemperatureDown)
                Text(Formatters.temperature(Double(model.temperature), units: units))
                    .font(Typography.fare)
                    .foregroundStyle(Palette.textPrimary.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                    .animation(reduceMotion ? nil : Motion.selection, value: model.temperature)
                    .frame(maxWidth: .infinity)
                    .accessibilityIdentifier(AccessibilityID.centerTemperature)
                Button {
                    model.increaseTemperature()
                } label: {
                    Image(systemName: "plus")
                        .font(.title3.weight(.semibold))
                }
                .buttonStyle(.flat(.secondary, size: .regular))
                .frame(width: 72)
                .disabled(!model.canIncreaseTemperature)
                .accessibilityLabel(Text(L10n.centerTempUp))
                .accessibilityHint(Text(model.canIncreaseTemperature ? "" : L10n.centerTempMaxReached.localized))
                .accessibilityIdentifier(AccessibilityID.centerTemperatureUp)
            }
            Text(verbatim: rangeText)
                .font(Typography.caption)
                .foregroundStyle(Palette.textSecondary.color)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var music: some View {
        SettingsSection(title: .centerMusicTitle) {
            SegmentedChoice(
                options: MusicService.allCases,
                selection: $model.selectedService,
                title: { service in Text(verbatim: service.title) },
                identifier: { AccessibilityID.centerMusic($0) }
            )
            Button {
                model.syncPlaylist()
            } label: {
                Text(L10n.centerMusicSync)
            }
            .buttonStyle(.flat(.secondary, size: .regular))
            .accessibilityIdentifier(AccessibilityID.centerSync)
            if let service = model.syncedService {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Palette.mint.color)
                        .accessibilityHidden(true)
                    Text(verbatim: String(format: L10n.centerMusicSynced.localized, service.title))
                        .font(Typography.caption)
                        .foregroundStyle(Palette.textPrimary.color)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier(AccessibilityID.centerSyncStatus)
                }
                MusicWaveform()
                    .frame(height: 32)
                    .accessibilityHidden(true)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(reduceMotion ? nil : Motion.content, value: model.syncedService)
    }
}

struct MusicWaveform: View {
    @Environment(\.voyaReduceMotion) private var reduceMotion

    static func level(index: Int, time: TimeInterval, reduceMotion: Bool) -> CGFloat {
        let phase = reduceMotion ? 0 : time * 3
        return 0.25 + 0.75 * abs(sin(phase + Double(index) * 0.7))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            HStack(alignment: .center, spacing: 4) {
                ForEach(0..<21, id: \.self) { index in
                    Capsule()
                        .fill(Palette.accent.color.opacity(0.65 + 0.35 * Double(index % 2)))
                        .frame(width: 4, height: 28 * Self.level(
                            index: index,
                            time: context.date.timeIntervalSinceReferenceDate,
                            reduceMotion: reduceMotion
                        ))
                }
            }
            .frame(maxWidth: .infinity)
        }
    }
}
