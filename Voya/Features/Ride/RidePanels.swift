import SwiftUI

struct RidePanel: View {
    @ObservedObject var viewModel: RideViewModel
    @Binding var showsSeatbelt: Bool

    var maxContentHeight: CGFloat = 520

    @Environment(\.unitSystem) private var units
    @Environment(\.voyaReduceMotion) private var reduceMotion

    @State private var showsCancellationAlert = false
    @State private var showsRouteChangeAlert = false
    @State private var showsPayments = false
    @State private var showsProblems = false
    @State private var showsCenter = false
    @State private var showsAssistance = false
    @State private var contentHeight: CGFloat = 0
    @State private var completedReceipt: TripSummary?

    static let panelReservedMapHeight: CGFloat = 240

    static let reportProblemLabelLineLimit = 2
    static let reportProblemIconTint = Palette.coral
    static let approachValueAnimationDuration: TimeInterval = 0.15
    static let vehicleHeaderTitleFont = Font.sora(.semibold, size: 15, relativeTo: .headline)
    static let vehicleHeaderHorizontalPadding: CGFloat = 12

    static func adaptiveMaxContentHeight(screenHeight: CGFloat) -> CGFloat {
        min(520, max(0, screenHeight - panelReservedMapHeight))
    }

    enum QuotePanelState: Equatable {
        case ready
        case quoting
        case failed
    }

    static func quoteState(quote: RideQuote?, isLoading: Bool) -> QuotePanelState {
        if quote != nil {
            return .ready
        }
        if isLoading {
            return .quoting
        }
        return .failed
    }

    private var hasContent: Bool {
        switch viewModel.status {
        case .idle:
            return false
        case .completed:
            return viewModel.awaitingFeedback || completedReceipt != nil || viewModel.completedSummary != nil
        default:
            return true
        }
    }

    private var stack: some View {
        VStack(spacing: 16) {
            content
        }
    }

    var body: some View {
        Group {
            if hasContent {
                ScrollView {
                    stack
                        .background(HeightReader(key: PanelContentHeightKey.self))
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .scrollDisabled(contentHeight <= maxContentHeight)
                .frame(height: contentHeight > 0 ? min(contentHeight, maxContentHeight) : nil)
                .onPreferenceChange(PanelContentHeightKey.self) { contentHeight = $0 }
                .transition(Motion.contentTransition(reduced: reduceMotion))
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity)
                .background(FlatSheetBackground())
                .transition(Motion.panelTransition(reduced: reduceMotion))
            }
        }
        .animation(reduceMotion ? nil : Motion.panel, value: hasContent)
        .animation(reduceMotion ? nil : Motion.panel, value: viewModel.status)
        .animation(reduceMotion ? nil : Motion.panel, value: viewModel.emergencyStage)
        .sheet(isPresented: $showsPayments) {
            PaymentMethodsView(viewModel: viewModel)
        }
        .sheet(isPresented: $showsProblems) {
            ReportProblemView(
                onSelect: { issue in
                    showsProblems = false
                    viewModel.reportProblem(issue)
                },
                onClose: { showsProblems = false }
            )
        }
        .sheet(isPresented: $showsCenter) {
            VoyaCenterView(model: viewModel.center) {
                showsCenter = false
            }
        }
        .sheet(isPresented: $showsAssistance) {
            EmergencyAssistanceView(viewModel: viewModel) {
                showsAssistance = false
            }
        }
        .onChange(of: viewModel.completedSummary) { _, summary in
            if let summary {
                completedReceipt = summary
            }
        }
        .onChange(of: viewModel.status) { _, status in
            if status != .completed {
                completedReceipt = nil
            }
        }
        .onAppear {
            if completedReceipt == nil {
                completedReceipt = viewModel.completedSummary
            }
        }
        .onChange(of: viewModel.emergencyStage) { _, stage in
            showsAssistance = stage == .assistance && viewModel.status == .emergencyStopped
        }
        .onChange(of: viewModel.status) { _, status in
            if status != .emergencyStopped {
                showsAssistance = false
            }
        }
        .alert(
            Text(L10n.rideCancelConfirmTitle),
            isPresented: $showsCancellationAlert,
            actions: {
                Button(role: .cancel) { } label: {
                    Text(L10n.rideCancelKeep)
                }
                Button(role: .destructive) {
                    viewModel.cancelPayingFee()
                } label: {
                    Text(L10n.rideCancelAnyway)
                }
            },
            message: {
                Text(verbatim: cancellationMessage)
            }
        )
        .alert(
            Text(L10n.routeChangeTitle),
            isPresented: $showsRouteChangeAlert,
            actions: {
                Button(role: .cancel) { } label: {
                    Text(L10n.routeChangeKeep)
                }
                Button {
                    viewModel.beginRouteChange()
                } label: {
                    Text(L10n.rideChangeRoute)
                }
            },
            message: {
                Text(L10n.routeChangeMessage)
            }
        )
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.status {
        case .idle:
            EmptyView()
        case .quoted:
            quoted
        case .requesting:
            requesting
        case .vehicleApproaching:
            approaching
        case .vehicleArrived:
            arrived
        case .inTrip:
            inTrip
        case .emergencyStopped:
            emergency
        case .completed:
            completed
        }
    }

    @ViewBuilder
    private var completed: some View {
        if viewModel.awaitingFeedback {
            FeedbackPanelContent(viewModel: viewModel)
        } else if let receipt = completedReceipt ?? viewModel.completedSummary {
            completedReceiptView(receipt)
        }
    }

    private func completedReceiptView(_ summary: TripSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L10n.summaryTitle)
                .font(Typography.caption)
                .foregroundStyle(secondary)
            Text(Formatters.currency(summary.price))
                .font(Typography.fare)
                .foregroundStyle(primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityIdentifier(AccessibilityID.feedbackPrice)
            Text(verbatim: "\(summary.originAddress) → \(summary.destinationName)")
                .font(Typography.body)
                .foregroundStyle(primary)
                .fixedSize(horizontal: false, vertical: true)
            Text(Formatters.dateTime(summary.endedAt))
                .font(Typography.caption)
                .foregroundStyle(secondary)
            Button {
                viewModel.reset()
            } label: {
                Text(L10n.summaryDone)
            }
            .buttonStyle(.flat(.primary))
            .reveal(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .reveal(0)
    }

    private var routeSummary: String? {
        let destination = viewModel.quote?.destination.title ?? viewModel.destination?.title
        guard let destination, !destination.isEmpty else { return nil }
        return "\(viewModel.originText) → \(destination)"
    }

    private var secondary: Color { Palette.textSecondary.color }
    private var primary: Color { Palette.textPrimary.color }

    @ViewBuilder
    private var quoted: some View {
        switch Self.quoteState(quote: viewModel.quote, isLoading: viewModel.isLoading) {
        case .ready:
            if let quote = viewModel.quote {
                quoteContent(quote)
            }
        case .quoting:
            ProgressView {
                Text(L10n.quoteLoading)
            }
            .tint(Palette.accent.color)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .reveal(0)
            cancelButton
        case .failed:
            Text(viewModel.errorKey ?? .errorGeneric)
                .font(Typography.body)
                .foregroundStyle(secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .reveal(0)
            if viewModel.destination != nil {
                Button {
                    Task {
                        if let destination = viewModel.destination {
                            await viewModel.selectDestination(destination)
                        }
                    }
                } label: {
                    Text(L10n.errorRetry)
                }
                .buttonStyle(.flat(.primary))
                .accessibilityIdentifier(AccessibilityID.requestCar)
                .reveal(1)
            }
            cancelButton
        }
    }

    @ViewBuilder
    private func quoteContent(_ quote: RideQuote) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L10n.rideDestination)
                .font(Typography.caption)
                .foregroundStyle(secondary)
            Text(quote.destination.title)
                .font(Typography.headline)
                .foregroundStyle(primary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
            Text(quote.destination.address)
                .font(Typography.body)
                .foregroundStyle(secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .reveal(0)
        CategorySelector(viewModel: viewModel, quote: quote)
            .reveal(1)
        PaymentRow(
            method: viewModel.paymentMethod,
            earnedPoints: viewModel.pointsForCurrentQuote
        ) {
            showsPayments = true
        }
        .reveal(2)
        AdaptiveStack(spacing: 12) {
            StatTile(
                title: .rideDistance,
                value: Formatters.distance(quote.route.distanceMeters, units: units),
                identifier: AccessibilityID.quoteDistance
            )
            StatTile(
                title: .rideTime,
                value: Formatters.duration(quote.route.durationSeconds, minimumMinutes: 1),
                identifier: AccessibilityID.quoteTime
            )
        }
        .reveal(3)
        Button {
            Task { await viewModel.requestCar() }
        } label: {
            Text(L10n.rideRequestCar)
        }
        .buttonStyle(.flat(.primary))
        .accessibilityIdentifier(AccessibilityID.requestCar)
        .reveal(4)
        cancelButton
    }

    @ViewBuilder
    private var requesting: some View {
        if let quote = viewModel.quote {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.rideDestination)
                    .font(Typography.caption)
                    .foregroundStyle(secondary)
                Text(quote.destination.title)
                    .font(Typography.headline)
                    .foregroundStyle(primary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                HStack(spacing: 8) {
                    Text(Formatters.currency(quote.fare))
                        .font(Typography.headline)
                        .foregroundStyle(primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .layoutPriority(1)
                    Text(verbatim: viewModel.category.title)
                        .font(Typography.caption)
                        .foregroundStyle(secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .reveal(0)
        }
        ProgressView()
            .tint(Palette.accent.color)
            .accessibilityLabel(Text(viewModel.isReplacingVehicle ? L10n.rideReplacingCar : L10n.rideFindingCar))
            .reveal(1)
        Text(viewModel.isReplacingVehicle ? L10n.rideReplacingCar : L10n.rideFindingCar)
            .accessibilityIdentifier(viewModel.isReplacingVehicle ? AccessibilityID.replacingVehicle : "ride.finding")
            .font(Typography.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(primary)
            .reveal(2)
        cancelButton
    }

    @ViewBuilder
    private var approaching: some View {
        approachContent(vehicle: viewModel.vehicle, title: .rideCarOnTheWay) {
            approachPrice
        }
        tripTimingTiles(
            durationIdentifier: AccessibilityID.approachDuration,
            arrivalIdentifier: AccessibilityID.approachArrival
        )
        cancelButton
    }

    @ViewBuilder
    private func approachContent<Trailing: View>(vehicle: Vehicle?, title: L10n, isRescue: Bool = false, @ViewBuilder trailing: () -> Trailing) -> some View {
        vehicleHeader(title: title, vehicle: vehicle, isRescue: isRescue, trailing: trailing)
        if vehicle != nil {
            AdaptiveStack(spacing: 12) {
                StatTile(
                    title: .rideArrivesIn,
                    value: Formatters.duration(viewModel.etaSeconds, minimumMinutes: 1),
                    identifier: AccessibilityID.approachEta,
                    valueAnimationDuration: Self.approachValueAnimationDuration
                )
                StatTile(
                    title: .rideDistanceToYou,
                    value: Formatters.distance(viewModel.vehicleDistance, units: units),
                    identifier: AccessibilityID.approachDistance,
                    valueAnimationDuration: Self.approachValueAnimationDuration
                )
            }
            .reveal(1)
        }
    }

    @ViewBuilder
    private var approachPrice: some View {
        if let quote = viewModel.quote {
            VStack(alignment: .trailing, spacing: 2) {
                Text(Formatters.currency(quote.fare))
                    .font(Typography.headline)
                    .foregroundStyle(primary)
                    .accessibilityIdentifier(AccessibilityID.approachFare)
                if quote.hasDiscount {
                    Text(Formatters.currency(quote.originalFare))
                        .font(Typography.caption)
                        .strikethrough()
                        .foregroundStyle(secondary)
                        .accessibilityIdentifier(AccessibilityID.quoteOriginalFare)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
    }

    @ViewBuilder
    private var arrived: some View {
        vehicleHeader(title: .rideCarArrived, vehicle: viewModel.vehicle)
        tripTimingTiles(
            durationIdentifier: AccessibilityID.arrivedDuration,
            arrivalIdentifier: AccessibilityID.arrivedArrival
        )
        AdaptiveStack(spacing: 10) {
            Button {
                showsProblems = true
            } label: {
                horizontalActionLabel(
                    icon: "exclamationmark.triangle.fill",
                    title: .rideReportProblem,
                    iconTint: Self.reportProblemIconTint.color,
                    lineLimit: Self.reportProblemLabelLineLimit
                )
            }
            .buttonStyle(.flat(.secondary, size: .regular))
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text(L10n.rideReportProblem))
            .accessibilityIdentifier(AccessibilityID.reportProblem)

            Button {
                requestCancellation()
            } label: {
                horizontalActionLabel(icon: "xmark.circle", title: .rideCancel)
            }
            .buttonStyle(.flat(.secondary, size: .regular))
            .frame(maxWidth: .infinity)
            .accessibilityLabel(Text(L10n.rideCancel))
            .accessibilityIdentifier(AccessibilityID.cancel)
        }
        .reveal(3)
        SlideToStart {
            showsSeatbelt = true
        }
        .reveal(4)
    }

    private func horizontalActionLabel(icon: String, title: L10n, iconTint: Color? = nil, lineLimit: Int = 1) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(iconTint ?? Palette.textPrimary.color)
                .accessibilityHidden(true)
            Text(title)
                .lineLimit(max(lineLimit, 3))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var inTrip: some View {
        tripHeader
        AdaptiveStack(spacing: 12) {
            StatTile(
                title: .rideSpeed,
                value: Formatters.speed(viewModel.speedKmh),
                identifier: AccessibilityID.tripSpeed,
                animatesValueChange: false
            )
            StatTile(
                title: .rideTimeToDestination,
                value: Formatters.duration(viewModel.timeToDestinationSeconds, minimumMinutes: 1),
                identifier: AccessibilityID.tripTime,
                animatesValueChange: false
            )
        }
        .reveal(1)
        tripTiles(showsFare: false)
            .reveal(2)
        Button {
            showsCenter = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.title3)
                    .accessibilityHidden(true)
                Text(L10n.rideVoyaCenter)
                    .lineLimit(3)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(.flat(.secondary, size: .regular))
        .accessibilityIdentifier(AccessibilityID.voyaCenter)
        .reveal(2)
        if viewModel.isLoading {
            ProgressView()
                .tint(Palette.accent.color)
                .accessibilityHidden(true)
        }
        AdaptiveStack(spacing: 12) {
            Button {
                showsRouteChangeAlert = true
            } label: {
                actionLabel(icon: "arrow.triangle.turn.up.right.diamond", title: .rideChangeRoute)
            }
            .buttonStyle(.flat(.secondary, size: .large))
            .disabled(viewModel.isLoading)
            .accessibilityLabel(Text(L10n.rideChangeRoute))
            .accessibilityIdentifier(AccessibilityID.changeRoute)

            Button {
                viewModel.emergencyStop()
            } label: {
                actionLabel(icon: "exclamationmark.octagon.fill", title: .rideEmergencyStop)
            }
            .buttonStyle(.flat(.alert, size: .large))
            .accessibilityLabel(Text(L10n.rideEmergencyStop))
            .accessibilityIdentifier(AccessibilityID.emergencyStop)
        }
        .reveal(3)
    }

    @ViewBuilder
    private var emergency: some View {
        if viewModel.emergencyStage == .stopping {
            HStack(spacing: 12) {
                ProgressView()
                    .tint(Palette.coral.color)
                Text(L10n.emergencyStoppingTitle)
                    .font(Typography.title)
                    .foregroundStyle(primary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(AccessibilityID.emergencyStopping)
                Spacer(minLength: 0)
            }
            .reveal(0)
            Text(L10n.emergencyStoppingMessage)
                .font(Typography.body)
                .foregroundStyle(secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .reveal(1)
        } else if viewModel.helpOnWay {
            HelpOnWayBanner(nature: viewModel.emergencyNature)
                .reveal(0)
            approachContent(vehicle: viewModel.displayRescueVehicle ?? viewModel.rescueVehicle, title: .emergencyRescueVehicle, isRescue: true) {
                EmptyView()
            }
        } else {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.octagon.fill")
                    .font(.title2)
                    .foregroundStyle(Palette.coral.color)
                    .accessibilityHidden(true)
                Text(L10n.rideEmergencyTitle)
                    .font(Typography.title)
                    .foregroundStyle(primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .reveal(0)
            Text(L10n.rideEmergencyMessage)
                .font(Typography.body)
                .foregroundStyle(secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .reveal(0)
            tripTiles(showsFare: true)
                .reveal(1)
            Button {
                showsAssistance = true
            } label: {
                Text(L10n.emergencyOpenAssistance)
            }
            .buttonStyle(.flat(.secondary, size: .compact))
            .accessibilityIdentifier(AccessibilityID.emergencyOpen)
            .reveal(2)
        }
    }

    private var tripHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(L10n.rideTripInProgress)
                .font(Typography.caption)
                .foregroundStyle(secondary)
            Text(viewModel.destination?.title ?? "")
                .font(Typography.headline)
                .foregroundStyle(primary)
                .lineLimit(3)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            if let routeSummary {
                Text(verbatim: routeSummary)
                    .font(Typography.routeAddress)
                    .foregroundStyle(secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .reveal(0)
    }

    private func tripTiles(showsFare: Bool) -> some View {
        AdaptiveStack(spacing: 12) {
            if showsFare {
                StatTile(
                    title: .rideCurrentFare,
                    value: Formatters.currency(viewModel.currentFare),
                    identifier: AccessibilityID.tripFare,
                    animatesValueChange: false
                )
            }
            StatTile(
                title: .rideTraveled,
                value: Formatters.distance(viewModel.traveledMeters, units: units),
                identifier: AccessibilityID.tripTraveled,
                animatesValueChange: false
            )
            StatTile(
                title: .rideRemaining,
                value: Formatters.distance(viewModel.remainingMeters, units: units),
                identifier: AccessibilityID.tripRemaining,
                animatesValueChange: false
            )
        }
    }

    private func vehicleHeader(title: L10n, vehicle: Vehicle?, isRescue: Bool = false) -> some View {
        vehicleHeader(title: title, vehicle: vehicle, isRescue: isRescue) {
            EmptyView()
        }
    }

    private func vehicleHeader<Trailing: View>(
        title: L10n,
        vehicle: Vehicle?,
        isRescue: Bool = false,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                PanelCarImage(imageName: viewModel.category.panelImageName, isRescue: isRescue)
                vehicleHeaderText(title: title, vehicle: vehicle, isRescue: isRescue)
                Spacer(minLength: 0)
                trailing()
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    PanelCarImage(imageName: viewModel.category.panelImageName, isRescue: isRescue)
                    vehicleHeaderText(title: title, vehicle: vehicle, isRescue: isRescue)
                }
                trailing()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, Self.vehicleHeaderHorizontalPadding)
        .background(Palette.accent.color.opacity(0.10), in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .reveal(0)
    }

    private func vehicleHeaderText(title: L10n, vehicle: Vehicle?, isRescue: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(Self.vehicleHeaderTitleFont)
                .foregroundStyle(primary)
                .lineLimit(3)
                .minimumScaleFactor(isRescue ? 0.7 : 0.75)
                .fixedSize(horizontal: false, vertical: true)
            if let vehicle {
                Text(verbatim: "\(vehicle.model) - \(vehicle.code)")
                    .font(Typography.captionSmall)
                    .foregroundStyle(secondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let routeSummary {
                Text(verbatim: routeSummary)
                    .font(Typography.routeAddress)
                    .foregroundStyle(secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func tripTimingTiles(durationIdentifier: String, arrivalIdentifier: String) -> some View {
        if let quote = viewModel.quote {
            AdaptiveStack(spacing: 12) {
                StatTile(
                    title: .rideTripDuration,
                    value: Formatters.duration(quote.route.durationSeconds, minimumMinutes: 1),
                    identifier: durationIdentifier
                )
                ArrivalTile(viewModel: viewModel, identifier: arrivalIdentifier)
            }
            .reveal(2)
        }
    }

    private var cancellationMessage: String {
        String(
            format: L10n.rideCancelConfirmMessage.localized,
            Formatters.currency(viewModel.cancellationFee)
        )
    }

    private func requestCancellation() {
        if viewModel.requiresCancellationFee {
            showsCancellationAlert = true
        } else {
            viewModel.cancel()
        }
    }

    private func actionLabel(icon: String, title: L10n, iconTint: Color? = nil) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(iconTint ?? Palette.textPrimary.color)
                .accessibilityHidden(true)
            Text(title)
                .font(Typography.caption)
                .minimumScaleFactor(0.85)
                .lineLimit(4)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var cancelButton: some View {
        Button {
            requestCancellation()
        } label: {
            Text(L10n.rideCancel)
        }
        .buttonStyle(.flat(.secondary))
        .accessibilityIdentifier(AccessibilityID.cancel)
        .reveal(0)
    }
}

struct PanelCarImage: View {
    static let rescueTintOpacity: CGFloat = 0.18
    static let width: CGFloat = 96
    static let height: CGFloat = 36

    let imageName: String
    var isRescue: Bool = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var imageWidth: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 72 : Self.width
    }

    private var imageHeight: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 27 : Self.height
    }

    var body: some View {
        carImage
            .frame(width: imageWidth, height: imageHeight)
            .overlay {
                if isRescue {
                    Palette.accent.color.opacity(Self.rescueTintOpacity)
                        .mask(carImage)
                }
            }
            .accessibilityHidden(true)
    }

    private var carImage: some View {
        Image(imageName)
            .resizable()
            .scaledToFit()
            .frame(width: imageWidth, height: imageHeight)
    }
}

struct PanelContentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct SeatbeltView: View {
    static let iconSystemName = "figure.seated.seatbelt"
    static let iconColor = Palette.coral
    static let pulseDelay = 0.5

    let onConfirm: () -> Void

    @Environment(\.voyaReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var pulsing = false

    static func cardSide(for availableWidth: CGFloat) -> CGFloat {
        guard availableWidth.isFinite else { return 0 }
        return min(max(availableWidth - 48, 0), 360)
    }

    @State private var contentHeight: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let side = Self.cardSide(for: proxy.size.width)
            ZStack {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { }
                ScrollView {
                    VStack(spacing: 16) {
                        Image(systemName: Self.iconSystemName)
                            .font(.system(size: dynamicTypeSize.isAccessibilitySize ? 56 : 72))
                            .foregroundStyle(Self.iconColor.color)
                            .scaleEffect(pulsing ? 1.12 : 1)
                            .opacity(pulsing ? 1 : 0.75)
                            .accessibilityHidden(true)
                            .onAppear {
                                guard !reduceMotion, !pulsing else { return }
                                Task { @MainActor in
                                    try? await Task.sleep(for: .seconds(Self.pulseDelay))
                                    withAnimation(Motion.seatbeltPulse) {
                                        pulsing = true
                                    }
                                }
                            }
                        Text(L10n.seatbeltTitle)
                            .font(Typography.title)
                            .foregroundStyle(Palette.textPrimary.color)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(L10n.seatbeltMessage)
                            .font(Typography.body)
                            .foregroundStyle(Palette.textSecondary.color)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            onConfirm()
                        } label: {
                            Text(L10n.seatbeltConfirm)
                        }
                        .buttonStyle(.flat(.primary))
                        .accessibilityIdentifier(AccessibilityID.seatbeltConfirm)
                    }
                    .padding(24)
                    .frame(width: side)
                    .background(HeightReader(key: SheetHeightKey.self))
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(width: side, height: contentHeight > 0 ? min(contentHeight, max(proxy.size.height - 48, 0)) : nil)
                .onPreferenceChange(SheetHeightKey.self) { contentHeight = $0 }
                .flatCard(cornerRadius: Radius.sheet)
                .screenEntrance()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .transition(Motion.panelTransition(reduced: reduceMotion))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.seatbeltScreen)
    }
}

struct SlideToStart: View {
    let action: () -> Void

    @Environment(\.voyaReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .headline) private var scaledTrackHeight: CGFloat = 56
    @State private var offset: CGFloat = 0

    private var trackHeight: CGFloat {
        min(max(scaledTrackHeight, Self.trackHeight), 88)
    }

    private var thumbSize: CGFloat {
        trackHeight - 2 * Self.thumbInset
    }

    static let trackHeight: CGFloat = 56
    static let thumbSize: CGFloat = 52
    static let thumbInset: CGFloat = 2

    static func availableTravel(for width: CGFloat) -> CGFloat {
        max(width - (thumbSize + 2 * thumbInset), 0)
    }

    static func shouldActivate(translation: CGFloat, available: CGFloat) -> Bool {
        available > 0 && translation >= available * 0.7
    }

    static func labelOpacity(offset: CGFloat, available: CGFloat) -> CGFloat {
        guard available > 0 else { return 1 }
        return max(1 - offset / available, 0)
    }

    var body: some View {
        GeometryReader { proxy in
            let available = max(proxy.size.width - (thumbSize + 2 * Self.thumbInset), 0)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Palette.accent.color, Palette.mint.color],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .overlay(Capsule().fill(Color.black.opacity(colorScheme == .dark ? 0.40 : 0.20)))
                    .overlay(Capsule().strokeBorder(Palette.onAccent.color.opacity(0.3), lineWidth: 1))
                Text(L10n.rideStartTrip)
                    .font(Typography.button)
                    .foregroundStyle(Palette.onAccent.color)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, thumbSize + 12)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .opacity(Self.labelOpacity(offset: offset, available: available))
                Image(systemName: "chevron.right.2")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Palette.onSignal.color)
                    .frame(width: thumbSize, height: thumbSize)
                    .background(Circle().fill(Palette.onAccent.color))
                    .offset(x: Self.thumbInset + offset)
            }
            .contentShape(Capsule())
            .gesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { value in
                        offset = min(max(value.translation.width, 0), available)
                    }
                    .onEnded { value in
                        if Self.shouldActivate(translation: value.translation.width, available: available) {
                            action()
                        }
                        withAnimation(reduceMotion ? nil : Motion.selection) {
                            offset = 0
                        }
                    }
            )
        }
        .frame(height: trackHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(L10n.rideStartTrip))
        .accessibilityHint(Text(L10n.rideStartSlide))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
        .accessibilityIdentifier(AccessibilityID.startTrip)
    }
}
