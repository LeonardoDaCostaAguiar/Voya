import MapKit
import SwiftUI

struct AppleMapView: View {
    let state: MapState
    var insets = MapInsets()

    @State private var position: MapCameraPosition = .automatic
    @State private var latitudeDelta = 0.03
    @State private var chasing = false
    @Environment(\.voyaReduceMotion) private var reduceMotion
    @Environment(\.unitSystem) private var unitSystem

    private static let chaseDistance = 1250.0
    private static let chasePitch = 70.0
    private static let chaseCarLength: CGFloat = TopDownCarView.chaseLength

    var body: some View {
        GeometryReader { proxy in
            map
                .onChange(of: state.cameraToken, initial: true) {
                    if state.chase == nil {
                        frameCamera(size: proxy.size, animated: true)
                    }
                }
                .onChange(of: insets) {
                    if state.chase == nil {
                        frameCamera(size: proxy.size, animated: false)
                    } else {
                        followCar(state.chase, height: proxy.size.height)
                    }
                }
                .onChange(of: state.chase) { _, chase in
                    followCar(chase, height: proxy.size.height)
                }
        }
    }

    private var map: some View {
        Map(position: $position, interactionModes: [.pan, .zoom]) {
            if let user = state.user {
                Annotation(L10n.rideCurrentLocation.localized, coordinate: user.clCoordinate, anchor: .center) {
                    UserDotView()
                }
            }
            if state.route.count > 1 {
                let routeCoordinates = state.route.map { $0.clCoordinate }
                MapPolyline(coordinates: routeCoordinates)
                    .stroke(Palette.surface.color, style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                MapPolyline(coordinates: routeCoordinates)
                    .stroke(Palette.accent.color, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
            }
            if state.approachRoute.count > 1 {
                MapPolyline(coordinates: state.approachRoute.map { $0.clCoordinate })
                    .stroke(
                        Palette.accent.color.opacity(0.7),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [1, 8])
                    )
            }
            if let origin = state.origin {
                Annotation(L10n.summaryOrigin.localized, coordinate: origin.clCoordinate, anchor: .center) {
                    OriginPinView()
                }
            }
            if let destination = state.destination {
                Annotation(L10n.rideDestination.localized, coordinate: destination.clCoordinate, anchor: .bottom) {
                    DestinationPinView()
                }
            }
            if let vehicle = state.vehicle {
                Annotation(vehicleAnnotationTitle, coordinate: vehicle.coordinate.clCoordinate, anchor: .center) {
                    MapCarAnnotation(
                        length: state.chase == nil ? CarPinScale.length(forLatitudeDelta: latitudeDelta) : Self.chaseCarLength,
                        category: vehicle.category,
                        isChase: state.chase != nil,
                        bearing: state.chase == nil ? vehicle.bearing : 0
                    )
                }
            }
            if let vehicle = state.rescueVehicle {
                Annotation(L10n.emergencySupportCar.localized, coordinate: vehicle.coordinate.clCoordinate, anchor: .center) {
                    MapCarAnnotation(
                        length: CarPinScale.length(forLatitudeDelta: latitudeDelta),
                        category: vehicle.category,
                        isRescue: true,
                        bearing: vehicle.bearing
                    )
                }
            }
        }
        .mapStyle(state.chase == nil ? MapAppearance.style : MapAppearance.chaseStyle)
        .mapControlVisibility(state.chase == nil ? .hidden : .visible)
        .accessibilityIdentifier("map.live")
        .accessibilityLabel(Text(mapAccessibilityLabel))
        .accessibilityValue(mapAccessibilityValue)
        .onMapCameraChange { context in
            guard state.chase == nil else { return }
            let delta = context.region.span.latitudeDelta
            if latitudeDelta == 0 || abs(delta - latitudeDelta) / latitudeDelta > 0.005 {
                latitudeDelta = delta
            }
        }
    }

    var vehicleAnnotationTitle: String {
        ""
    }

    private var mapAccessibilityLabel: String {
        if state.rescueVehicle != nil {
            return L10n.emergencySupportCar.localized
        }
        if state.vehicle != nil {
            return L10n.rideCarOnTheWay.localized
        }
        if state.destination != nil {
            return L10n.rideDestination.localized
        }
        return L10n.rideCurrentLocation.localized
    }

    private var mapAccessibilityValue: String {
        var parts: [String] = []
        if let distance = vehicleDistanceText {
            parts.append("\(L10n.rideDistanceToYou.localized): \(distance)")
        }
        if state.chase != nil {
            parts.append(L10n.rideTripInProgress.localized)
        }
        return parts.joined(separator: ", ")
    }

    private var vehicleDistanceText: String? {
        guard let vehicle = state.vehicle else { return nil }
        guard let target = state.user ?? state.origin else { return nil }
        return Formatters.distance(vehicle.coordinate.distance(to: target), units: unitSystem)
    }

    private func followCar(_ chase: ChaseCamera?, height: CGFloat) {
        guard let chase else {
            chasing = false
            return
        }
        let behindMeters = ChaseFraming.behindMeters(bottomInset: insets.bottom, height: Double(height))
        let center = chase.coordinate.offset(distanceMeters: behindMeters, bearingDegrees: chase.heading + 180)
        let camera = MapCamera(
            centerCoordinate: center.clCoordinate,
            distance: Self.chaseDistance,
            heading: chase.heading,
            pitch: Self.chasePitch
        )
        if chasing {
            position = .camera(camera)
        } else {
            chasing = true
            withAnimation(reduceMotion ? nil : Motion.camera) {
                position = .camera(camera)
            }
        }
    }

    private func frameCamera(size: CGSize, animated: Bool) {
        let fractions = insets.fractions(forHeight: Double(size.height))
        let aspect = size.height > 0 ? Double(size.width / size.height) : MapFraming.defaultAspectRatio
        guard let frame = MapFraming.frame(for: state.cameraTargets, topInset: fractions.top, bottomInset: fractions.bottom, aspectRatio: aspect) else { return }
        if animated {
            withAnimation(reduceMotion ? nil : Motion.camera) {
                position = .region(frame.region)
            }
        } else {
            position = .region(frame.region)
        }
    }
}

struct UserDotView: View {
    var body: some View {
        ZStack {
            PulseRing(color: Palette.accent.color, size: 30)
            Circle()
                .fill(Palette.accent.color.opacity(0.25))
                .frame(width: 30, height: 30)
            Circle()
                .fill(Palette.accent.color)
                .frame(width: 16, height: 16)
                .overlay(Circle().stroke(Color.white, lineWidth: 3))
        }
        .accessibilityLabel(Text(L10n.rideCurrentLocation))
    }
}

struct OriginPinView: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(Palette.mint.color.opacity(0.25))
                .frame(width: 30, height: 30)
            Circle()
                .fill(Palette.mint.color)
                .frame(width: 16, height: 16)
                .overlay(Circle().stroke(Color.white, lineWidth: 3))
        }
        .accessibilityLabel(Text(L10n.summaryOrigin))
    }
}

struct DestinationPinView: View {
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                PulseRing(color: Palette.coral.color, size: 26)
                Circle()
                    .fill(Palette.coral.color)
                    .frame(width: 26, height: 26)
                    .overlay(Circle().stroke(Color.white, lineWidth: 2.5))
                    .breathing()
                Image(systemName: "mappin")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Palette.onSignal.color)
            }
            Image(systemName: "triangle.fill")
                .font(.system(size: 10))
                .foregroundStyle(Palette.coral.color)
                .offset(y: -2)
        }
        .accessibilityLabel(Text(L10n.rideDestination))
    }
}
