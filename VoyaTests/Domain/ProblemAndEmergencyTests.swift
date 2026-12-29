import XCTest
@testable import Voya

final class ProblemAndEmergencyTests: XCTestCase {
    private func portuguese() throws -> Bundle {
        let path = try XCTUnwrap(Bundle.main.path(forResource: AppLanguage.portugueseBrazil.rawValue, ofType: "lproj"))
        return try XCTUnwrap(Bundle(path: path))
    }

    func testFourCategoriesGroupElevenIssues() {
        XCTAssertEqual(ProblemCategory.allCases, [.access, .location, .cabin, .safety])
        XCTAssertEqual(ProblemIssue.allCases.count, 11)
        XCTAssertEqual(ProblemCategory.allCases.map { $0.issues.count }, [3, 3, 3, 2])
    }

    func testIssuesFollowTheExpectedGrouping() {
        XCTAssertEqual(ProblemCategory.access.issues, [.doorNotUnlocked, .doorOperation, .appOffline])
        XCTAssertEqual(ProblemCategory.location.issues, [.stoppedFar, .unsafeStop, .cannotFindVehicle])
        XCTAssertEqual(ProblemCategory.cabin.issues, [.dirtyInterior, .forgottenItem, .cabinClimate])
        XCTAssertEqual(ProblemCategory.safety.issues, [.vehicleMoved, .unsafeStreet])
    }

    func testEveryIssueBelongsToExactlyOneCategory() {
        for issue in ProblemIssue.allCases {
            let owners = ProblemCategory.allCases.filter { $0.issues.contains(issue) }
            XCTAssertEqual(owners, [issue.category], issue.rawValue)
        }
    }

    func testIssueTextsAreTranslatedAndDistinct() throws {
        let bundle = try portuguese()
        var titles = Set<String>()
        for issue in ProblemIssue.allCases {
            let title = issue.title.localized(in: bundle)
            let detail = issue.detail.localized(in: bundle)
            XCTAssertFalse(title.isEmpty)
            XCTAssertFalse(detail.isEmpty)
            XCTAssertNotEqual(title, issue.title.rawValue)
            XCTAssertNotEqual(detail, issue.detail.rawValue)
            titles.insert(title)
        }
        XCTAssertEqual(titles.count, ProblemIssue.allCases.count)
    }

    func testIssueTextsMatchTheProductWording() throws {
        let bundle = try portuguese()
        XCTAssertEqual(ProblemIssue.dirtyInterior.title.localized(in: bundle), "Interior sujo ou com lixo")
        XCTAssertEqual(ProblemIssue.dirtyInterior.detail.localized(in: bundle), "Há sujeira, resíduos ou líquidos deixados na cabine.")
        XCTAssertEqual(ProblemIssue.cannotFindVehicle.title.localized(in: bundle), "Veículo não localizado")
        XCTAssertEqual(ProblemIssue.unsafeStreet.detail.localized(in: bundle), "O entorno oferece risco ou pressão do trânsito ao entrar.")
        XCTAssertEqual(ProblemCategory.access.title.localized(in: bundle), "Acesso e travas")
        XCTAssertEqual(ProblemCategory.location.title.localized(in: bundle), "Localização e chegada")
        XCTAssertEqual(ProblemCategory.cabin.title.localized(in: bundle), "Cabine e condições do veículo")
    }

    func testEmergencyNatures() throws {
        let bundle = try portuguese()
        XCTAssertEqual(EmergencyNature.allCases, [.medicalOrSafety, .vehicleDanger, .cabinDiscomfort])
        XCTAssertEqual(EmergencyNature.medicalOrSafety.title.localized(in: bundle), "Emergência médica ou risco imediato à segurança")
        XCTAssertEqual(EmergencyNature.vehicleDanger.title.localized(in: bundle), "Comportamento perigoso ou falha do veículo")
        XCTAssertEqual(EmergencyNature.cabinDiscomfort.title.localized(in: bundle), "Desconforto ou situação dentro da cabine")
        XCTAssertTrue(EmergencyNature.allCases.allSatisfy { !$0.icon.isEmpty })
    }

    func testMusicServices() {
        XCTAssertEqual(MusicService.allCases.map(\.title), ["Apple Music", "Spotify"])
    }

    func testAboutLinksPointToTheAuthorProfiles() {
        XCTAssertEqual(AboutLinks.linkedIn.absoluteString, "https://www.linkedin.com/in/leonardocostaaguiar/")
        XCTAssertEqual(AboutLinks.gitHub.absoluteString, "https://github.com/LeonardoDaCostaAguiar/")
    }
}
