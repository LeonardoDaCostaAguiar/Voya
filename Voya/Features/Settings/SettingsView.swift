import SwiftUI

struct SegmentedChoice<Option: Identifiable & Hashable>: View {
    @Environment(\.voyaReduceMotion) private var reduceMotion

    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> Text
    let identifier: (Option) -> String

    private var labelFont: Font {
        options.count > 2 ? Font.sora(.semibold, size: 14, relativeTo: .subheadline) : Typography.button
    }

    var body: some View {
        AdaptiveStack(spacing: 8) {
            ForEach(options) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    title(option)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .buttonStyle(.flat(isSelected ? .primary : .secondary, size: .compact, font: labelFont, horizontalPadding: 6))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier(identifier(option))
            }
        }
        .animation(reduceMotion ? nil : Motion.selection, value: selection)
    }
}

enum AboutLinks {
    static let linkedIn = makeURL(host: "www.linkedin.com", path: "/in/leonardocostaaguiar/")
    static let gitHub = makeURL(host: "github.com", path: "/LeonardoDaCostaAguiar/")

    private static func makeURL(host: String, path: String) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.path = path
        return components.url ?? URL(fileURLWithPath: "/")
    }
}

struct AboutLinkButton: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.voyaReduceMotion) private var reduceMotion

    let title: String
    let icon: String
    let url: URL
    let identifier: String
    var isSelected = false
    var onSelect: (() -> Void)?

    @ScaledMetric(relativeTo: .body) private var scaledIconSize: CGFloat = 22

    private var iconSize: CGFloat {
        min(scaledIconSize, 36)
    }

    var body: some View {
        Button {
            onSelect?()
            openURL(url)
        } label: {
            HStack(spacing: 10) {
                Image(icon)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: iconSize, height: iconSize)
                    .accessibilityHidden(true)
                Text(verbatim: title)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(Typography.caption)
                    .foregroundStyle(Palette.textSecondary.color)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 52)
            .selectableRowCard(
                isSelected: isSelected,
                selectedTint: Palette.accent.color,
                cornerRadius: Radius.tile,
                selectedFill: Palette.background.color,
                unselectedFill: Palette.background.color
            )
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .scaleEffect(isSelected ? 0.97 : 1)
        .opacity(isSelected ? 0.85 : 1)
        .animation(reduceMotion ? nil : Motion.press, value: isSelected)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isLink] : .isLink)
        .accessibilityIdentifier(identifier)
    }
}

struct SettingsSection<Content: View>: View {
    let title: L10n
    var footer: L10n?
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(Typography.headline)
                .foregroundStyle(Palette.textPrimary.color)
                .fixedSize(horizontal: false, vertical: true)
            content
            if let footer {
                Text(footer)
                    .font(Typography.caption)
                    .foregroundStyle(Palette.textSecondary.color)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .flatCard()
    }
}

struct SettingsView: View {
    @ObservedObject var viewModel: SettingsViewModel
    @ObservedObject var settings: AppSettings

    @Environment(\.haptics) private var haptics
    @Environment(\.scenePhase) private var scenePhase
    @State private var showsRewards = false
    @State private var selectedAboutLink: String?

    private var aboutText: AttributedString {
        let text = L10n.aboutCreatedBy.localized
        guard var attributed = try? AttributedString(markdown: text) else {
            return AttributedString(text)
        }
        for run in attributed.runs where run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true {
            attributed[run.range].font = Typography.bodyBold
        }
        return attributed
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SettingsSection(title: .settingsAppearance) {
                    SegmentedChoice(
                        options: AppearanceMode.allCases,
                        selection: $settings.appearance,
                        title: { Text($0.title) },
                        identifier: { AccessibilityID.settingsAppearance($0) }
                    )
                }
                SettingsSection(title: .settingsUnits, footer: .settingsUnitsHint) {
                    SegmentedChoice(
                        options: UnitSystem.allCases,
                        selection: $settings.units,
                        title: { Text($0.title) },
                        identifier: { AccessibilityID.settingsUnits($0) }
                    )
                }
                SettingsSection(title: .settingsHaptics, footer: .settingsHapticsHint) {
                    Toggle(isOn: $settings.hapticsEnabled) {
                        Text(L10n.settingsHapticsToggle)
                            .font(Typography.body)
                            .foregroundStyle(Palette.textPrimary.color)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .tint(Palette.accent.color)
                    .accessibilityIdentifier(AccessibilityID.settingsHaptics)
                    .onChange(of: settings.hapticsEnabled) { _, isOn in
                        if isOn {
                            haptics.play(.selection)
                        }
                    }
                }
                SettingsSection(title: .settingsPayment, footer: .settingsPaymentHint) {
                    VoyaCardButton(identifier: AccessibilityID.settingsVoyaCard) {
                        showsRewards = true
                    }
                    .frame(maxWidth: .infinity)
                    VStack(spacing: 10) {
                        ForEach(PaymentCatalog.methods) { method in
                            PaymentOptionRow(
                                method: method,
                                isSelected: settings.preferredPaymentID == method.id,
                                identifier: AccessibilityID.settingsPayment(method.id)
                            ) {
                                settings.preferredPaymentID = method.id
                                haptics.play(.selection)
                            }
                        }
                    }
                }
                SettingsSection(title: .settingsReports) {
                    UsageReportsView(report: viewModel.report)
                }
                SettingsSection(title: .settingsAbout) {
                    Text(aboutText)
                        .font(Typography.body)
                        .foregroundStyle(Palette.textPrimary.color)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier(AccessibilityID.aboutText)
                    AdaptiveStack(spacing: 12) {
                        AboutLinkButton(
                            title: "LinkedIn",
                            icon: "LinkedInIcon",
                            url: AboutLinks.linkedIn,
                            identifier: AccessibilityID.aboutLinkedIn,
                            isSelected: selectedAboutLink == AccessibilityID.aboutLinkedIn,
                            onSelect: {
                                selectedAboutLink = AccessibilityID.aboutLinkedIn
                                haptics.play(.selection)
                            }
                        )
                        AboutLinkButton(
                            title: "GitHub",
                            icon: "GitHubIcon",
                            url: AboutLinks.gitHub,
                            identifier: AccessibilityID.aboutGitHub,
                            isSelected: selectedAboutLink == AccessibilityID.aboutGitHub,
                            onSelect: {
                                selectedAboutLink = AccessibilityID.aboutGitHub
                                haptics.play(.selection)
                            }
                        )
                    }
                }
            }
            .padding(20)
        }
        .background(SectionBackground())
        .navigationTitle(L10n.settingsTitle.key)
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.visible, for: .navigationBar)
        .accessibilityIdentifier("settings.title")
        .onAppear {
            viewModel.reload()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                selectedAboutLink = nil
            }
        }
        .alert(
            Text(L10n.errorTitle),
            isPresented: Binding(
                get: { viewModel.errorKey != nil },
                set: { isPresented in
                    if !isPresented {
                        Task { @MainActor in viewModel.errorKey = nil }
                    }
                }
            ),
            presenting: viewModel.errorKey,
            actions: { _ in
                Button {
                    viewModel.errorKey = nil
                    viewModel.reload()
                } label: {
                    Text(L10n.errorRetry)
                }
                Button { } label: { Text(L10n.errorOK) }
            },
            message: { key in
                Text(key)
            }
        )
        .sheet(isPresented: $showsRewards) {
            RewardsView(balance: viewModel.pointsBalance) {
                showsRewards = false
            }
        }
    }
}
