import SwiftUI

struct TopDownCarView: View {
    static let spriteAspect: CGFloat = 380.0 / 860.0
    static let rearAspect: CGFloat = 1200.0 / 1100.0
    static let chaseLength: CGFloat = 29.4

    let length: CGFloat
    var category: VehicleCategory = .comfort
    var isChase: Bool = false
    var isRescue: Bool = false

    var body: some View {
        carImage
            .frame(width: length * (isChase ? Self.rearAspect : Self.spriteAspect), height: length)
            .overlay {
                if isRescue {
                    Palette.accent.color.opacity(0.18)
                        .mask(carImage)
                    SupportRoofLight(length: length)
                        .offset(y: -length * 0.08)
                }
            }
            .accessibilityHidden(true)
    }

    private var carImage: some View {
        Image(isChase ? category.rearSpriteName : category.mapSpriteName)
            .resizable()
            .scaledToFit()
            .frame(height: length)
    }
}

enum SupportRoofLightBlink {
    static let period: TimeInterval = 0.8
    static let litFraction: Double = 0.55
    static let litOpacity: Double = 1
    static let darkOpacity: Double = 0.1

    static func opacity(at date: Date, reduceMotion: Bool) -> Double {
        if reduceMotion { return litOpacity }
        let phase = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
        return phase < litFraction ? litOpacity : darkOpacity
    }

    static func lightWidth(length: CGFloat) -> CGFloat {
        length * 0.34
    }

    static func lightHeight(length: CGFloat) -> CGFloat {
        max(4, length * 0.06)
    }
}

private struct SupportRoofLight: View {
    let length: CGFloat

    @Environment(\.voyaReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let opacity = SupportRoofLightBlink.opacity(at: context.date, reduceMotion: reduceMotion)
            Capsule()
                .fill(Color.white)
                .frame(
                    width: SupportRoofLightBlink.lightWidth(length: length),
                    height: SupportRoofLightBlink.lightHeight(length: length)
                )
                .overlay {
                    Capsule()
                        .stroke(Color.black.opacity(0.5), lineWidth: 0.8)
                }
                .shadow(color: .white.opacity(opacity), radius: 6)
                .opacity(opacity)
        }
        .accessibilityHidden(true)
    }
}

struct MapCarAnnotation: View {
    let length: CGFloat
    var category: VehicleCategory = .comfort
    var isChase: Bool = false
    var isRescue: Bool = false
    var bearing: Double = 0

    @State private var appeared = false
    @Environment(\.voyaReduceMotion) private var reduceMotion

    private var carWidth: CGFloat {
        isChase ? length * TopDownCarView.rearAspect : length * TopDownCarView.spriteAspect
    }

    var body: some View {
        ZStack {
            Ellipse()
                .fill(Color.black.opacity(0.25))
                .frame(width: carWidth * 0.72, height: length * 0.1)
                .offset(y: length * (isChase ? 0.42 : 0.3))
                .blur(radius: 3)
                .accessibilityHidden(true)
            TopDownCarView(length: length, category: category, isChase: isChase, isRescue: isRescue)
                .rotationEffect(.degrees(bearing))
        }
        .scaleEffect(appeared || reduceMotion ? 1 : 0.5)
        .opacity(appeared || reduceMotion ? 1 : 0)
        .animation(reduceMotion ? nil : .spring(response: 0.52, dampingFraction: 0.92), value: appeared)
        .onAppear { appeared = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(isRescue ? L10n.emergencySupportCar : L10n.rideCarOnTheWay))
        .accessibilityIdentifier(isRescue ? AccessibilityID.rescueVehicle : "map.vehicle")
    }
}
