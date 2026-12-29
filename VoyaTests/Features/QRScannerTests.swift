import XCTest
@testable import Voya

@MainActor
final class QRScannerTests: XCTestCase {
    func testValidVoyaCodesAreAccepted() {
        XCTAssertTrue(VoyaQRCode.isValid("voya://pair/7F3K9Q"))
        XCTAssertTrue(VoyaQRCode.isValid("voya://pair/abc"))
        XCTAssertTrue(VoyaQRCode.isValid("VOYA://pair/7F3K9Q"))
        XCTAssertTrue(VoyaQRCode.isValid("  voya://pair/abc  "))
    }

    func testNonVoyaCodesAreRejected() {
        XCTAssertFalse(VoyaQRCode.isValid("https://example.com"))
        XCTAssertFalse(VoyaQRCode.isValid("https://voya.example.com/pair/abc"))
        XCTAssertFalse(VoyaQRCode.isValid("VOYA-123456"))
        XCTAssertFalse(VoyaQRCode.isValid("voya:/pair/abc"))
        XCTAssertFalse(VoyaQRCode.isValid("voya://"))
        XCTAssertFalse(VoyaQRCode.isValid("voya://   "))
        XCTAssertFalse(VoyaQRCode.isValid(""))
        XCTAssertFalse(VoyaQRCode.isValid("   "))
    }

    func testScannerStartsInCheckingState() {
        let scanner = QRScannerModel()
        XCTAssertEqual(scanner.availability, .checking)
        XCTAssertNil(scanner.scannedCode)
    }
}
