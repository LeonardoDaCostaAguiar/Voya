import SwiftUI

struct MapPlaceholderView: View {
    let state: MapState
    var insets = MapInsets()

    @Environment(\.voyaReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Palette.background.color
            Canvas { context, size in
                drawGrid(context: &context, size: size)
                let points = plottedCoordinates
                guard !points.isEmpty else { return }
                if state.route.count > 1 {
                    let path = path(for: state.route, in: size)
                    context.stroke(path, with: .color(Palette.surface.color), style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
                    context.stroke(path, with: .color(Palette.accent.color), style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                }
                if state.approachRoute.count > 1 {
                    let path = path(for: state.approachRoute, in: size)
                    context.stroke(path, with: .color(Palette.accent.color.opacity(0.7)), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [1, 8]))
                }
                if let origin = state.origin {
                    drawOrigin(context: &context, at: point(for: origin, in: size))
                }
                if let destination = state.destination {
                    drawDestination(context: &context, at: point(for: destination, in: size))
                }
                if let user = state.user {
                    drawUser(context: &context, at: point(for: user, in: size))
                }
                if let vehicle = state.vehicle {
                    drawVehicle(context: &context, at: point(for: vehicle.coordinate, in: size), bearing: vehicle.bearing)
                }
                if let rescue = state.rescueVehicle {
                    drawVehicle(context: &context, at: point(for: rescue.coordinate, in: size), bearing: rescue.bearing, isRescue: true, roofLightOpacity: CGFloat(SupportRoofLightBlink.opacity(at: Date(), reduceMotion: reduceMotion)))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier(AccessibilityID.mapPlaceholder)
        .accessibilityValue(accessibilityState)
    }

    private var plottedCoordinates: [Coordinate] {
        var points = state.route + state.approachRoute
        points.append(contentsOf: [state.origin, state.destination, state.user, state.vehicle?.coordinate, state.rescueVehicle?.coordinate].compactMap { $0 })
        return points
    }

    private var fittedCoordinates: [Coordinate] {
        state.cameraTargets.isEmpty ? plottedCoordinates : state.cameraTargets
    }

    private func drawGrid(context: inout GraphicsContext, size: CGSize) {
        let spacing: CGFloat = 48
        var path = Path()
        var x: CGFloat = 0
        while x < size.width {
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: size.height))
            x += spacing
        }
        var y: CGFloat = 0
        while y < size.height {
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
            y += spacing
        }
        context.stroke(path, with: .color(Palette.divider.color.opacity(0.6)), lineWidth: 1)
    }

    static func visibleRect(for size: CGSize, insets: MapInsets) -> CGRect {
        let fractions = insets.fractions(forHeight: Double(size.height))
        let top = fractions.top * Double(size.height)
        let bottom = fractions.bottom * Double(size.height)
        let height = max(Double(size.height) - top - bottom, 1)
        return CGRect(x: 0, y: top, width: Double(size.width), height: height)
    }

    static func projectedPoint(for coordinate: Coordinate, fitting points: [Coordinate], in rect: CGRect) -> CGPoint {
        guard
            let minLatitude = points.map(\.latitude).min(),
            let maxLatitude = points.map(\.latitude).max(),
            let minLongitude = points.map(\.longitude).min(),
            let maxLongitude = points.map(\.longitude).max()
        else {
            return CGPoint(x: rect.midX, y: rect.midY)
        }
        let latitudeSpan = max(maxLatitude - minLatitude, 0.002)
        let longitudeSpan = max(maxLongitude - minLongitude, 0.002)
        let padding: CGFloat = 28
        let usableWidth = max(rect.width - padding * 2, 1)
        let usableHeight = max(rect.height - padding * 2, 1)
        let scale = min(usableWidth / CGFloat(longitudeSpan), usableHeight / CGFloat(latitudeSpan))
        let contentWidth = CGFloat(longitudeSpan) * scale
        let contentHeight = CGFloat(latitudeSpan) * scale
        let originX = rect.minX + (rect.width - contentWidth) / 2
        let originY = rect.minY + (rect.height - contentHeight) / 2
        let x = originX + CGFloat(coordinate.longitude - minLongitude) * scale
        let y = originY + CGFloat(maxLatitude - coordinate.latitude) * scale
        return CGPoint(x: x, y: y)
    }

    private func point(for coordinate: Coordinate, in size: CGSize) -> CGPoint {
        Self.projectedPoint(for: coordinate, fitting: fittedCoordinates, in: Self.visibleRect(for: size, insets: insets))
    }

    private func path(for route: [Coordinate], in size: CGSize) -> Path {
        var path = Path()
        for (index, coordinate) in route.enumerated() {
            let point = point(for: coordinate, in: size)
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        return path
    }

    private func drawOrigin(context: inout GraphicsContext, at center: CGPoint) {
        context.fill(Path(ellipseIn: CGRect(x: center.x - 15, y: center.y - 15, width: 30, height: 30)), with: .color(Palette.mint.color.opacity(0.25)))
        context.fill(Path(ellipseIn: CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)), with: .color(Palette.mint.color))
        context.stroke(Path(ellipseIn: CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)), with: .color(.white), lineWidth: 3)
    }

    private func drawDestination(context: inout GraphicsContext, at center: CGPoint) {
        context.fill(Path(ellipseIn: CGRect(x: center.x - 13, y: center.y - 13, width: 26, height: 26)), with: .color(Palette.coral.color))
        context.stroke(Path(ellipseIn: CGRect(x: center.x - 13, y: center.y - 13, width: 26, height: 26)), with: .color(.white), lineWidth: 2.5)
        var triangle = Path()
        triangle.move(to: CGPoint(x: center.x - 5, y: center.y + 11))
        triangle.addLine(to: CGPoint(x: center.x + 5, y: center.y + 11))
        triangle.addLine(to: CGPoint(x: center.x, y: center.y + 19))
        triangle.closeSubpath()
        context.fill(triangle, with: .color(Palette.coral.color))
    }

    private func drawUser(context: inout GraphicsContext, at center: CGPoint) {
        context.fill(Path(ellipseIn: CGRect(x: center.x - 15, y: center.y - 15, width: 30, height: 30)), with: .color(Palette.accent.color.opacity(0.25)))
        context.fill(Path(ellipseIn: CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)), with: .color(Palette.accent.color))
        context.stroke(Path(ellipseIn: CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)), with: .color(.white), lineWidth: 3)
    }

    private func drawVehicle(context: inout GraphicsContext, at center: CGPoint, bearing: Double, isRescue: Bool = false, roofLightOpacity: CGFloat = 1) {
        if isRescue {
            context.stroke(Path(ellipseIn: CGRect(x: center.x - 17, y: center.y - 17, width: 34, height: 34)), with: .color(Palette.accent.color.opacity(0.5)), lineWidth: 2.5)
        }
        var transform = CGAffineTransform(translationX: center.x, y: center.y)
            .rotated(by: CGFloat(bearing * .pi / 180))
        context.concatenate(transform)
        let body = Path(roundedRect: CGRect(x: -5, y: -11, width: 10, height: 22), cornerRadius: 5)
        context.fill(body, with: .color(Palette.accent.color))
        if isRescue {
            context.fill(body, with: .color(.white.opacity(0.22)))
        }
        context.stroke(body, with: .color(.white), lineWidth: 1.5)
        if isRescue {
            let lightOpacity = roofLightOpacity
            context.fill(Path(ellipseIn: CGRect(x: -4.3, y: -7.8, width: 3.6, height: 3.6)), with: .color(.white.opacity(lightOpacity)))
            context.fill(Path(ellipseIn: CGRect(x: 0.7, y: -7.8, width: 3.6, height: 3.6)), with: .color(.white.opacity(lightOpacity)))
        }
        transform = transform.inverted()
        context.concatenate(transform)
    }

    var accessibilityState: String {
        var parts: [String] = []
        if state.rescueVehicle != nil {
            parts.append(L10n.emergencySupportCar.localized)
        } else if state.vehicle != nil {
            parts.append(L10n.rideCarOnTheWay.localized)
        }
        if state.chase != nil {
            parts.append(L10n.rideTripInProgress.localized)
        } else if !state.route.isEmpty {
            parts.append(L10n.rideDestination.localized)
        }
        if parts.isEmpty {
            parts.append(L10n.rideCurrentLocation.localized)
        }
        return parts.joined(separator: ", ")
    }
}
