import SwiftUI

struct RideView: View {
    @ObservedObject var viewModel: RideViewModel
    let usesMapPlaceholder: Bool

    @Environment(\.voyaReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var panelHeight: CGFloat = 0
    @State private var topHeight: CGFloat = 0
    @State private var showsSeatbelt = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                map(insets: MapInsets(
                    top: proxy.safeAreaInsets.top + topHeight,
                    bottom: panelHeight > 0 ? proxy.safeAreaInsets.bottom + panelHeight : MapInsets.fallbackBottom * proxy.size.height
                ))
                .ignoresSafeArea()
                .accessibilityHidden(showsSeatbelt)
                VStack(spacing: 0) {
                    topArea
                        .background(HeightReader(key: TopHeightKey.self))
                    Spacer(minLength: 0)
                    RidePanel(viewModel: viewModel, showsSeatbelt: $showsSeatbelt, maxContentHeight: RidePanel.adaptiveMaxContentHeight(screenHeight: proxy.size.height))
                        .background(HeightReader(key: PanelHeightKey.self))
                }
                .offset(y: entranceOffset)
                .opacity(viewModel.isIdentifyingAddress ? 0 : 1)
                .accessibilityHidden(showsSeatbelt)
                .animation(reduceMotion ? nil : Motion.panel, value: viewModel.status)
                .animation(reduceMotion ? nil : Motion.panel, value: viewModel.isChangingRoute)
                .animation(reduceMotion ? nil : Motion.landing, value: viewModel.isIdentifyingAddress)
                if showsSeatbelt {
                    SeatbeltView {
                        showsSeatbelt = false
                        viewModel.startTrip()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
                }
            }
            .animation(reduceMotion ? nil : Motion.panel, value: showsSeatbelt)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onPreferenceChange(TopHeightKey.self) { topHeight = $0 }
        .onPreferenceChange(PanelHeightKey.self) { panelHeight = $0 }
        .background(Palette.background.color)
        .task { await viewModel.loadLocation() }
        .onAppear {
            viewModel.setDisplayActive(scenePhase == .active)
        }
        .onChange(of: scenePhase) { _, phase in
            viewModel.setDisplayActive(phase == .active)
            if phase == .active, viewModel.userLocation == nil, viewModel.status == .idle {
                Task { await viewModel.loadLocation() }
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
                if let retry = errorRetryAction {
                    Button { retry() } label: { Text(L10n.errorRetry) }
                }
                Button { } label: { Text(L10n.errorOK) }
            },
            message: { key in
                Text(key)
            }
        )
    }

    @ViewBuilder
    private func map(insets: MapInsets) -> some View {
        if usesMapPlaceholder {
            MapPlaceholderView(state: viewModel.mapState, insets: insets)
        } else {
            AppleMapView(state: viewModel.mapState, insets: insets)
        }
    }

    private var errorRetryAction: (() -> Void)? {
        guard viewModel.status == .idle || viewModel.status == .quoted else { return nil }
        if viewModel.status == .quoted, viewModel.quote != nil {
            return { Task { await viewModel.requestCar() } }
        }
        if let destination = viewModel.destination {
            return { Task { await viewModel.selectDestination(destination) } }
        }
        return nil
    }

    private var entranceOffset: CGFloat {
        if reduceMotion || !viewModel.isIdentifyingAddress { return 0 }
        return 24
    }

    @ViewBuilder
    private var topArea: some View {
        switch viewModel.status {
        case .idle:
            RouteFieldsView(viewModel: viewModel)
                .transition(Motion.topTransition(reduced: reduceMotion))
        case .inTrip where viewModel.isChangingRoute:
            RouteChangeView(viewModel: viewModel)
                .transition(Motion.topTransition(reduced: reduceMotion))
        default:
            EmptyView()
        }
    }
}

struct PanelHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct TopHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

struct HeightReader<Key: PreferenceKey>: View where Key.Value == CGFloat {
    let key: Key.Type

    var body: some View {
        GeometryReader { proxy in
            Color.clear.preference(key: key, value: proxy.size.height)
        }
    }
}
