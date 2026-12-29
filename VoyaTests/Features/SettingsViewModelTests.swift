import XCTest
@testable import Voya

@MainActor
final class SettingsViewModelTests: XCTestCase {
    func testReloadBuildsReportFromSavedTrips() throws {
        let repository = InMemoryTripRepository()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var comfort = makeSummary(price: 20, endedAt: now)
        comfort.savedAmount = 5
        var aurora = makeSummary(price: 40, endedAt: now)
        aurora.category = .aurora
        try repository.save(comfort)
        try repository.save(aurora)
        let sut = SettingsViewModel(settings: AppSettings.ephemeral(), repository: repository, now: { now })
        XCTAssertTrue(sut.report.isEmpty)
        sut.reload()
        XCTAssertEqual(sut.report.totalTrips, 2)
        XCTAssertEqual(sut.report.totalSpent, 60, accuracy: 0.0001)
        XCTAssertEqual(sut.report.totalSaved, 5, accuracy: 0.0001)
        XCTAssertEqual(sut.report.shares.first { $0.category == .aurora }?.percent ?? 0, 50, accuracy: 0.0001)
        XCTAssertEqual(sut.report.monthly.reduce(0) { $0 + $1.trips }, 2)
    }

    func testAboutLinksAreValidURLs() {
        XCTAssertEqual(AboutLinks.linkedIn.host, "www.linkedin.com")
        XCTAssertEqual(AboutLinks.linkedIn.path, "/in/leonardocostaaguiar")
        XCTAssertEqual(AboutLinks.gitHub.host, "github.com")
        XCTAssertEqual(AboutLinks.gitHub.path, "/LeonardoDaCostaAguiar")
    }

    func testReloadReflectsNewTrips() throws {
        let repository = InMemoryTripRepository()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let sut = SettingsViewModel(settings: AppSettings.ephemeral(), repository: repository, now: { now })
        sut.reload()
        XCTAssertTrue(sut.report.isEmpty)
        try repository.save(makeSummary(endedAt: now))
        sut.reload()
        XCTAssertEqual(sut.report.totalTrips, 1)
    }

    func testReloadFailureShowsAnError() {
        let sut = SettingsViewModel(settings: AppSettings.ephemeral(), repository: FailingTripRepository())
        sut.reload()
        XCTAssertEqual(sut.errorKey, .errorGeneric)
    }

    func testViewModelExposesTheSharedSettings() {
        let settings = AppSettings.ephemeral()
        let sut = SettingsViewModel(settings: settings, repository: InMemoryTripRepository())
        sut.settings.units = .imperial
        XCTAssertEqual(settings.units, .imperial)
    }

    func testPointsBalanceIsReadFromTheStoreAndSurvivesEmptyHistory() throws {
        let store = InMemoryPointsStore(balance: 1_250)
        let repository = InMemoryTripRepository()
        try repository.save(makeSummary())
        let sut = SettingsViewModel(settings: AppSettings.ephemeral(), repository: repository, points: store)
        XCTAssertEqual(sut.pointsBalance, 1_250)
        try repository.deleteAll()
        sut.reload()
        XCTAssertTrue(sut.report.isEmpty)
        XCTAssertEqual(sut.pointsBalance, 1_250)
        store.add(50)
        sut.reload()
        XCTAssertEqual(sut.pointsBalance, 1_300)
    }
}
