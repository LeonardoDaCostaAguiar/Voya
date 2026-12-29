import SwiftUI

struct FlatCard: ViewModifier {
    let cornerRadius: CGFloat
    let showsBorder: Bool

    init(cornerRadius: CGFloat, showsBorder: Bool = true) {
        self.cornerRadius = cornerRadius
        self.showsBorder = showsBorder
    }

    func body(content: Content) -> some View {
        content.background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Palette.surface.color)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(showsBorder ? Palette.divider.color : .clear, lineWidth: 1)
                )
        )
    }
}

struct FlatTile: ViewModifier {
    let cornerRadius: CGFloat
    let showsBorder: Bool

    init(cornerRadius: CGFloat, showsBorder: Bool = true) {
        self.cornerRadius = cornerRadius
        self.showsBorder = showsBorder
    }

    func body(content: Content) -> some View {
        content.background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Palette.background.color)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(showsBorder ? Palette.divider.color : .clear, lineWidth: 1)
                )
        )
    }
}

struct FlatSheetBackground: View {
    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: Radius.sheet, topTrailingRadius: Radius.sheet, style: .continuous)
            .fill(Palette.surface.color)
            .ignoresSafeArea(edges: .bottom)
    }
}

struct CircleCloseButton: View {
    let identifier: String
    let action: () -> Void

    @ScaledMetric(relativeTo: .headline) private var scaledSize: CGFloat = 44

    private var size: CGFloat {
        min(scaledSize, 64)
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.headline)
                .foregroundStyle(Palette.textPrimary.color)
                .frame(width: size, height: size)
                .background(
                    Circle()
                        .fill(Palette.background.color)
                        .overlay(Circle().strokeBorder(Palette.divider.color, lineWidth: 1))
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(L10n.commonClose))
        .accessibilityIdentifier(identifier)
    }
}

extension View {
    func flatCard(cornerRadius: CGFloat = Radius.card, showsBorder: Bool = true) -> some View {
        modifier(FlatCard(cornerRadius: cornerRadius, showsBorder: showsBorder))
    }

    func flatTile(cornerRadius: CGFloat = Radius.tile, showsBorder: Bool = true) -> some View {
        modifier(FlatTile(cornerRadius: cornerRadius, showsBorder: showsBorder))
    }

    func selectableRowCard(
        isSelected: Bool,
        selectedTint: Color,
        cornerRadius: CGFloat = Radius.card,
        selectedFill: Color? = nil,
        unselectedFill: Color = Palette.surface.color,
        showsUnselectedBorder: Bool = true
    ) -> some View {
        SelectableRowCard(
            isSelected: isSelected,
            selectedTint: selectedTint,
            cornerRadius: cornerRadius,
            selectedFill: selectedFill,
            unselectedFill: unselectedFill,
            showsUnselectedBorder: showsUnselectedBorder
        ) { self }
    }

}

struct PressFeedbackButtonStyle: ButtonStyle {
    @Environment(\.voyaReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.78 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(reduceMotion ? nil : Motion.press, value: configuration.isPressed)
    }
}

struct SelectableRowCard<Content: View>: View {
    let isSelected: Bool
    let selectedTint: Color
    let cornerRadius: CGFloat
    let selectedFill: Color?
    let unselectedFill: Color
    let showsUnselectedBorder: Bool
    @ViewBuilder let content: Content

    init(
        isSelected: Bool,
        selectedTint: Color,
        cornerRadius: CGFloat = Radius.card,
        selectedFill: Color? = nil,
        unselectedFill: Color = Palette.surface.color,
        showsUnselectedBorder: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.isSelected = isSelected
        self.selectedTint = selectedTint
        self.cornerRadius = cornerRadius
        self.selectedFill = selectedFill
        self.unselectedFill = unselectedFill
        self.showsUnselectedBorder = showsUnselectedBorder
        self.content = content()
    }

    var body: some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isSelected ? (selectedFill ?? selectedTint.opacity(Opacity.selectedFill)) : unselectedFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(isSelected ? selectedTint : (showsUnselectedBorder ? Palette.divider.color : .clear), lineWidth: isSelected ? 2 : 1)
            )
    }
}

enum FlatButtonKind {
    case primary
    case confirm
    case secondary
    case alert
}

enum FlatButtonSize: CGFloat {
    case compact = 48
    case regular = 56
    case large = 80
}

struct FlatButtonStyle: ButtonStyle {
    var kind: FlatButtonKind = .primary
    var size: FlatButtonSize = .regular
    var showsBorder: Bool = true
    var font: Font = Typography.button
    var horizontalPadding: CGFloat = 10

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.haptics) private var haptics
    @Environment(\.voyaReduceMotion) private var reduceMotion

    private var fill: Color {
        switch kind {
        case .primary: return Palette.accent.color
        case .confirm: return Palette.mint.color
        case .secondary: return Palette.background.color
        case .alert: return Palette.coral.color
        }
    }

    private var foreground: Color {
        switch kind {
        case .primary: return colorScheme == .dark ? Palette.onSignal.color : Palette.onAccent.color
        case .confirm: return Palette.onSignal.color
        case .alert: return colorScheme == .dark ? Palette.onSignal.color : Palette.onAccent.color
        case .secondary: return Palette.textPrimary.color
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(font)
            .foregroundStyle(foreground)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: size.rawValue)
            .padding(.horizontal, horizontalPadding)
            .background(
                RoundedRectangle(cornerRadius: Radius.tile, style: .continuous)
                    .fill(fill)
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.tile, style: .continuous)
                            .strokeBorder(kind == .secondary && showsBorder ? Palette.divider.color : .clear, lineWidth: 1)
                    )
            )
            .opacity(configuration.isPressed ? 0.78 : (isEnabled ? 1 : 0.45))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(reduceMotion ? nil : Motion.press, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed {
                    haptics.play(.light)
                }
            }
    }
}

extension ButtonStyle where Self == FlatButtonStyle {
    static func flat(_ kind: FlatButtonKind = .primary, size: FlatButtonSize = .regular, showsBorder: Bool = true, font: Font = Typography.button, horizontalPadding: CGFloat = 10) -> FlatButtonStyle {
        FlatButtonStyle(kind: kind, size: size, showsBorder: showsBorder, font: font, horizontalPadding: horizontalPadding)
    }
}

struct StatTile: View {
    static let defaultValueAnimationDuration: TimeInterval = 0.2

    let title: L10n
    let value: String
    let identifier: String
    let showsBorder: Bool
    let animatesValueChange: Bool
    let valueAnimationDuration: TimeInterval

    init(title: L10n, value: String, identifier: String, showsBorder: Bool = true, animatesValueChange: Bool = true, valueAnimationDuration: TimeInterval = Self.defaultValueAnimationDuration) {
        self.title = title
        self.value = value
        self.identifier = identifier
        self.showsBorder = showsBorder
        self.animatesValueChange = animatesValueChange
        self.valueAnimationDuration = valueAnimationDuration
    }

    @Environment(\.voyaReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Typography.caption)
                .foregroundStyle(Palette.textSecondary.color)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Text(value)
                .font(Typography.headline)
                .monospacedDigit()
                .foregroundStyle(Palette.textPrimary.color)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(animatesValueChange ? .numericText() : .identity)
                .animation(animatesValueChange && !reduceMotion ? .easeInOut(duration: valueAnimationDuration) : nil, value: value)
                .accessibilityIdentifier(identifier)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .flatTile(cornerRadius: Radius.tile, showsBorder: showsBorder)
    }
}

struct SectionBackground: View {
    var body: some View {
        Palette.background.color.ignoresSafeArea()
    }
}

struct SheetHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct FittedSheet<Content: View>: View {
    var maximumHeight: CGFloat = 760
    @ViewBuilder let content: Content

    @State private var height: CGFloat = 0

    var body: some View {
        ScrollView {
            content
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: SheetHeightKey.self, value: proxy.size.height)
                    }
                )
        }
        .scrollBounceBehavior(.basedOnSize)
        .onPreferenceChange(SheetHeightKey.self) { height = $0 }
        .presentationDetents(height > 0 ? [.height(min(height + 28, maximumHeight))] : [.medium])
        .presentationDragIndicator(.visible)
        .background(SectionBackground())
    }
}

struct AdaptiveStack<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: spacing) {
                content
            }
        } else {
            HStack(spacing: spacing) {
                content
            }
        }
    }
}
