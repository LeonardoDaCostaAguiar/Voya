import SwiftUI

struct DiscountBadge: View {
    let percent: Int

    var body: some View {
        Text(Formatters.discount(percent))
            .font(Typography.captionBold)
            .foregroundStyle(Palette.onSignal.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .background(Capsule().fill(Palette.mint.color))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: "\(Formatters.discount(percent)) \(L10n.rideDiscountApplied.localized)"))
            .accessibilityIdentifier(AccessibilityID.quoteDiscount)
    }
}

struct CategoryRow: View {
    @Environment(\.voyaReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let category: VehicleCategory
    let quote: RideQuote
    let isSelected: Bool
    let onSelect: () -> Void

    private var fareIdentifier: String {
        isSelected ? AccessibilityID.quoteFare : AccessibilityID.categoryFare(category)
    }

    private var originalIdentifier: String {
        isSelected ? AccessibilityID.quoteOriginalFare : AccessibilityID.categoryOriginalFare(category)
    }

    private var carWidth: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 64 : 84
    }

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 8) {
                if dynamicTypeSize.isAccessibilitySize {
                    HStack(spacing: 12) {
                        carImage
                        titleText
                    }
                    priceColumn(alignment: .leading)
                } else {
                    HStack(spacing: 12) {
                        carImage
                        titleText
                        Spacer(minLength: 0)
                        priceColumn(alignment: .trailing)
                    }
                }
                Text(category.subtitle)
                    .font(Typography.caption)
                    .foregroundStyle(Palette.textSecondary.color)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .selectableRowCard(
                isSelected: isSelected,
                selectedTint: Palette.accent.color,
                cornerRadius: Radius.tile,
                unselectedFill: Palette.background.color,
                showsUnselectedBorder: true
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .animation(reduceMotion ? nil : Motion.selection, value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(AccessibilityID.category(category))
    }

    private var carImage: some View {
        ZStack(alignment: .bottom) {
            Ellipse()
                .fill(Color.black.opacity(0.18))
                .frame(width: carWidth * 0.67, height: 7)
                .offset(y: -2)
                .blur(radius: 2)
                .accessibilityHidden(true)
            Image(category.imageName)
                .resizable()
                .scaledToFit()
                .frame(width: carWidth, height: carWidth / category.photoAspect)
                .accessibilityHidden(true)
        }
        .frame(width: carWidth, height: 48, alignment: .bottom)
    }

    private var titleText: some View {
        Text(verbatim: category.title)
            .font(Typography.headline)
            .foregroundStyle(Palette.textPrimary.color)
            .lineLimit(2)
            .minimumScaleFactor(0.85)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func priceColumn(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            if quote.hasDiscount(for: category) {
                DiscountBadge(percent: quote.discountPercent(for: category))
            }
            Text(Formatters.currency(quote.fare(for: category)))
                .font(Typography.headline)
                .foregroundStyle(Palette.textPrimary.color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .accessibilityIdentifier(fareIdentifier)
            if quote.hasDiscount(for: category) {
                Text(Formatters.currency(quote.originalFare(for: category)))
                    .font(Typography.caption)
                    .strikethrough()
                    .foregroundStyle(Palette.textSecondary.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier(originalIdentifier)
            }
        }
        .layoutPriority(1)
    }
}

struct CategorySelector: View {
    @ObservedObject var viewModel: RideViewModel
    let quote: RideQuote

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.rideChooseCategory)
                    .font(Typography.caption)
                    .foregroundStyle(Palette.textSecondary.color)
                Spacer(minLength: 8)
            }
            ForEach(VehicleCategory.allCases) { category in
                CategoryRow(
                    category: category,
                    quote: quote,
                    isSelected: viewModel.category == category
                ) {
                    viewModel.selectCategory(category)
                }
            }
        }
    }
}

struct PaymentCardArtwork: View {
    let method: PaymentMethod

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: [
                        Color(Palette.accent.resolved(for: .light)),
                        Color(Palette.surface.resolved(for: .dark)),
                        Color(Palette.background.resolved(for: .dark))
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(Palette.brandAccent.color.opacity(0.18))
                    .frame(width: width * 0.65)
                    .offset(x: width * 0.65, y: -height * 0.5)
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                            if method.kind == .voyaCard {
                                Image("VoyaLogo")
                                    .resizable()
                                    .scaledToFit()
                                    .environment(\.colorScheme, .dark)
                                    .frame(width: width * 0.3, height: height * 0.14, alignment: .leading)
                            }
                        Spacer(minLength: 0)
                        if method.kind == .creditCard {
                            networkMark(height: height * 0.16)
                        }
                    }
                    Spacer(minLength: 0)
                        if method.kind == .creditCard {
                            RoundedRectangle(cornerRadius: width * 0.012)
                                .fill(Palette.onAccent.color.opacity(0.8))
                                .frame(width: width * 0.11, height: height * 0.14)
                        }
                    Spacer(minLength: 0)
                    Text(verbatim: method.maskedNumber)
                        .font(.system(size: height * 0.105, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Palette.onAccent.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .padding(width * 0.065)
            }
            .clipShape(RoundedRectangle(cornerRadius: width * 0.055, style: .continuous))
        }
        .aspectRatio(1.59, contentMode: .fit)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func networkMark(height: CGFloat) -> some View {
        if method.brand == "Mastercard" {
            HStack(spacing: -height * 0.35) {
                Circle().fill(Color(red: 0.92, green: 0.0, blue: 0.11))
                Circle().fill(Color(red: 1, green: 0.62, blue: 0.0).opacity(0.9))
            }
            .frame(width: height * 1.65, height: height)
        } else {
            Text(verbatim: "VISA")
                .font(.system(size: height * 0.85, weight: .heavy, design: .rounded).italic())
                .foregroundStyle(Palette.onAccent.color)
        }
    }
}

struct PaymentMethodIcon: View {
    let method: PaymentMethod

    var body: some View {
        PaymentCardArtwork(method: method)
            .frame(width: 54, height: 34)
            .accessibilityHidden(true)
    }
}

struct PaymentRow: View {
    let method: PaymentMethod
    let earnedPoints: Int
    let action: () -> Void

    private var pointsText: String {
        PointsText.earned(earnedPoints)
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                PaymentMethodIcon(method: method)
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.ridePayment)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.textSecondary.color)
                    Text(verbatim: method.summaryTitle)
                        .font(Typography.headline)
                        .foregroundStyle(Palette.textPrimary.color)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                    if earnedPoints > 0 {
                        Text(verbatim: pointsText)
                            .font(Typography.caption)
                            .foregroundStyle(Palette.accent.color)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.textSecondary.color)
                    .accessibilityHidden(true)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .flatTile(cornerRadius: Radius.tile)
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .accessibilityIdentifier(AccessibilityID.paymentRow)
    }
}
