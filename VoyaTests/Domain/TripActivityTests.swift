import XCTest
@testable import Voya

final class TripActivityTests: XCTestCase {
    private func state(progress: Double = 0.42, phase: TripActivityPhase = .inTrip) -> TripActivityAttributes.ContentState {
        TripActivityAttributes.ContentState(
            phase: phase,
            statusText: "Em corrida",
            destinationTitle: "Parque Ibirapuera",
            destinationAddress: "Av. Pedro \u{00C1}lvares Cabral, S\u{00E3}o Paulo - SP",
            progress: progress,
            estimatedArrival: Date(timeIntervalSince1970: 1_800_000_000)
        )
    }

    func testProgressPercentIsHiddenWhileApproachingOrArrived() {
        XCTAssertFalse(state(phase: .approaching).showsProgressPercent)
        XCTAssertFalse(state(phase: .arrived).showsProgressPercent)
        XCTAssertTrue(state(phase: .inTrip).showsProgressPercent)
        XCTAssertTrue(state(phase: .paused).showsProgressPercent)
        XCTAssertTrue(state(phase: .rescue).showsProgressPercent)
        XCTAssertTrue(state(phase: .completed).showsProgressPercent)
    }

    func testPercentIsRoundedAndClamped() {
        XCTAssertEqual(state(progress: 0).percent, 0)
        XCTAssertEqual(state(progress: 0.424).percent, 42)
        XCTAssertEqual(state(progress: 0.426).percent, 43)
        XCTAssertEqual(state(progress: 1).percent, 100)
        XCTAssertEqual(state(progress: 1.7).percent, 100)
        XCTAssertEqual(state(progress: -0.3).percent, 0)
    }

    func testStateSurvivesEncodingAndDecoding() throws {
        for phase in [TripActivityPhase.approaching, .arrived, .inTrip, .paused, .rescue, .completed] {
            let original = state(phase: phase)
            let data = try JSONEncoder().encode(original)
            XCTAssertEqual(try JSONDecoder().decode(TripActivityAttributes.ContentState.self, from: data), original)
        }
    }

    func testStateFitsInsideTheLiveActivityPayloadLimit() throws {
        let data = try JSONEncoder().encode(state())
        XCTAssertLessThan(data.count, 4096)
    }

    func testAttributesCompareByTheirTexts() {
        let a = TripActivityAttributes(categoryTitle: "Voya Comfort", arrivalLabel: "Chegada estimada", topCarImageName: "TopCarComfort")
        XCTAssertEqual(a, TripActivityAttributes(categoryTitle: "Voya Comfort", arrivalLabel: "Chegada estimada", topCarImageName: "TopCarComfort"))
        XCTAssertNotEqual(a, TripActivityAttributes(categoryTitle: "Voya Aurora", arrivalLabel: "Chegada estimada", topCarImageName: "TopCarComfort"))
        XCTAssertNotEqual(a, TripActivityAttributes(categoryTitle: "Voya Comfort", arrivalLabel: "Chegada estimada", topCarImageName: "TopCarAurora"))
    }

    func testAttributesSurviveEncodingAndDecoding() throws {
        let original = TripActivityAttributes(categoryTitle: "Voya Aurora", arrivalLabel: "Chegada estimada", topCarImageName: "TopCarAurora")
        let data = try JSONEncoder().encode(original)
        XCTAssertEqual(try JSONDecoder().decode(TripActivityAttributes.self, from: data), original)
    }

    func testAttributesFitInsideTheLiveActivityPayloadLimit() throws {
        let attributes = TripActivityAttributes(categoryTitle: "Voya Comfort", arrivalLabel: "Chegada estimada", topCarImageName: "TopCarComfort")
        let data = try JSONEncoder().encode(attributes)
        XCTAssertLessThan(data.count, 4096)
    }

    func testUpdatesCompareByAttributesAndState() {
        let attributes = TripActivityAttributes(categoryTitle: "Voya Comfort", arrivalLabel: "Chegada estimada", topCarImageName: "TopCarComfort")
        let first = TripActivityUpdate(attributes: attributes, state: state(progress: 0.1))
        XCTAssertEqual(first, TripActivityUpdate(attributes: attributes, state: state(progress: 0.1)))
        XCTAssertNotEqual(first, TripActivityUpdate(attributes: attributes, state: state(progress: 0.2)))
    }


    func testMinimumUpdateIntervalIsHalfSecondForFrequentUpdates() {
        XCTAssertEqual(ActivityKitTripLiveActivity.minimumUpdateInterval, 0.5)
    }

    func testStaleDateIntervalIsNinetySeconds() {
        XCTAssertEqual(ActivityKitTripLiveActivity.staleInterval, 90)
    }

    @MainActor
    func testNoopManagerAcceptsEverything() {
        let manager = NoopTripLiveActivity()
        manager.present(nil)
        manager.present(TripActivityUpdate(
            attributes: TripActivityAttributes(categoryTitle: "Voya Comfort", arrivalLabel: "Chegada estimada", topCarImageName: "TopCarComfort"),
            state: state()
        ))
    }

    func testUpdateGatePushesImmediatelyTheFirstTime() {
        var gate = TripActivityUpdateGate(minimumInterval: 8)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertNil(gate.waitTime(for: .inTrip, at: start))
    }

    func testUpdateGateCoalescesSamePhaseUpdatesInsideTheInterval() {
        var gate = TripActivityUpdateGate(minimumInterval: 8)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertNil(gate.waitTime(for: .inTrip, at: start))
        XCTAssertEqual(gate.waitTime(for: .inTrip, at: start.addingTimeInterval(1)), 7)
        XCTAssertEqual(gate.waitTime(for: .inTrip, at: start.addingTimeInterval(3)), 5)
        XCTAssertNil(gate.waitTime(for: .inTrip, at: start.addingTimeInterval(8)))
    }

    func testUpdateGatePushesImmediatelyWhenThePhaseChanges() {
        var gate = TripActivityUpdateGate(minimumInterval: 8)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertNil(gate.waitTime(for: .approaching, at: start))
        XCTAssertNil(gate.waitTime(for: .arrived, at: start.addingTimeInterval(1)))
        XCTAssertNil(gate.waitTime(for: .inTrip, at: start.addingTimeInterval(2)))
    }

    func testUpdateGateResetAllowsAnImmediatePush() {
        var gate = TripActivityUpdateGate(minimumInterval: 8)
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertNil(gate.waitTime(for: .inTrip, at: start))
        gate.reset()
        XCTAssertNil(gate.waitTime(for: .inTrip, at: start.addingTimeInterval(1)))
    }

    func testActivityTextsAreTranslated() throws {
        for language in AppLanguage.allCases {
            let path = try XCTUnwrap(Bundle.main.path(forResource: language.rawValue, ofType: "lproj"))
            let bundle = try XCTUnwrap(Bundle(path: path))
            for key in [L10n.activityApproaching, .activityArrived, .activityInTrip, .activityPaused] {
                let text = key.localized(in: bundle)
                XCTAssertFalse(text.isEmpty)
                XCTAssertNotEqual(text, key.rawValue)
            }
        }
    }
}
