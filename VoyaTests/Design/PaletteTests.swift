import XCTest
import UIKit
@testable import Voya

final class PaletteTests: XCTestCase {
    func testLightPalette() {
        XCTAssertEqual(Palette.background.light, 0xF4F7FA)
        XCTAssertEqual(Palette.surface.light, 0xFFFFFF)
        XCTAssertEqual(Palette.textPrimary.light, 0x0A1E2E)
        XCTAssertEqual(Palette.textSecondary.light, 0x4E6B80)
        XCTAssertEqual(Palette.accent.light, 0x2F5D8A)
        XCTAssertEqual(Palette.brandAccent.light, 0x46739E)
        XCTAssertEqual(Palette.accentSoft.light, 0xE2ECF5)
        XCTAssertEqual(Palette.mint.light, 0x3E8FA3)
        XCTAssertEqual(Palette.coral.light, 0xA85A4E)
        XCTAssertEqual(Palette.divider.light, 0xCFDCE8)
    }

    func testDarkPalette() {
        XCTAssertEqual(Palette.background.dark, 0x0A1219)
        XCTAssertEqual(Palette.surface.dark, 0x101C26)
        XCTAssertEqual(Palette.textPrimary.dark, 0xF4F7FA)
        XCTAssertEqual(Palette.textSecondary.dark, 0x9DB4C6)
        XCTAssertEqual(Palette.accent.dark, 0x6F9AC8)
        XCTAssertEqual(Palette.brandAccent.dark, 0x8FB4D8)
        XCTAssertEqual(Palette.accentSoft.dark, 0x14273A)
        XCTAssertEqual(Palette.mint.dark, 0x6FBED3)
        XCTAssertEqual(Palette.coral.dark, 0xD98A7C)
        XCTAssertEqual(Palette.divider.dark, 0x24394A)
    }

    func testSignalColorsUseDistinctLightAndDarkValues() {
        XCTAssertNotEqual(Palette.mint.light, Palette.mint.dark)
        XCTAssertNotEqual(Palette.coral.light, Palette.coral.dark)
        XCTAssertEqual(Palette.onSignal.light, Palette.onSignal.dark)
    }

    func testResolvedColorsFollowInterfaceStyle() {
        assertColor(Palette.background.resolved(for: .light), equals: 0xF4F7FA)
        assertColor(Palette.background.resolved(for: .dark), equals: 0x0A1219)
        assertColor(Palette.surface.resolved(for: .light), equals: 0xFFFFFF)
        assertColor(Palette.surface.resolved(for: .dark), equals: 0x101C26)
        assertColor(Palette.textPrimary.resolved(for: .light), equals: 0x0A1E2E)
        assertColor(Palette.textPrimary.resolved(for: .dark), equals: 0xF4F7FA)
        assertColor(Palette.accent.resolved(for: .light), equals: 0x2F5D8A)
        assertColor(Palette.accent.resolved(for: .dark), equals: 0x6F9AC8)
        assertColor(Palette.brandAccent.resolved(for: .light), equals: 0x46739E)
        assertColor(Palette.brandAccent.resolved(for: .dark), equals: 0x8FB4D8)
    }

    func testTextColorsMeetContrast() {
        XCTAssertGreaterThanOrEqual(contrast(0xFFFFFF, Palette.accent.light), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(Palette.onSignal.dark, Palette.accent.dark), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(0xFFFFFF, Palette.brandAccent.light), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(0xFFFFFF, Palette.coral.light), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(Palette.accent.light, Palette.surface.light), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(Palette.textSecondary.light, Palette.surface.light), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(Palette.textSecondary.dark, Palette.surface.dark), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(Palette.textPrimary.light, Palette.surface.light), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(Palette.textPrimary.dark, Palette.surface.dark), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(Palette.coral.dark, Palette.surface.dark), 4.5)
        XCTAssertGreaterThanOrEqual(contrast(Palette.mint.dark, Palette.surface.dark), 4.5)
    }

    func testHexInitializer() {
        assertColor(UIColor(hex: 0x2DD4BF), equals: 0x2DD4BF)
    }

    func testSeatbeltGateUsesSystemSymbolInWarningRed() {
        XCTAssertEqual(SeatbeltView.iconSystemName, "figure.seated.seatbelt")
        XCTAssertEqual(SeatbeltView.iconColor, Palette.coral)
        XCTAssertEqual(SeatbeltView.iconColor.light, 0xA85A4E)
        XCTAssertEqual(SeatbeltView.iconColor.dark, 0xD98A7C)
    }

    func testSeatbeltCardSideStaysFiniteAndWithinAvailableWidth() {
        XCTAssertEqual(SeatbeltView.cardSide(for: .nan), 0)
        XCTAssertEqual(SeatbeltView.cardSide(for: .infinity), 0)
        XCTAssertEqual(SeatbeltView.cardSide(for: -1), 0)
        XCTAssertEqual(SeatbeltView.cardSide(for: 0), 0)
        XCTAssertEqual(SeatbeltView.cardSide(for: 48), 0)
        XCTAssertEqual(SeatbeltView.cardSide(for: 248), 200)
        XCTAssertEqual(SeatbeltView.cardSide(for: 500), 360)
    }

    func testSeatbeltCardIsCenteredAndNeverWiderThan360() {
        XCTAssertEqual(SeatbeltView.cardSide(for: 390), 342)
        XCTAssertEqual(SeatbeltView.cardSide(for: 1000), 360)
        XCTAssertEqual(SeatbeltView.cardSide(for: 430), 360)
    }

    func testSoraFontNames() {
        XCTAssertEqual(SoraWeight.allCases.map(\.fontName), ["Sora-Regular", "Sora-Medium", "Sora-SemiBold", "Sora-Bold"])
        XCTAssertEqual(SoraWeight.bold.fileName, "Sora-Bold.ttf")
    }

    private func contrast(_ first: UInt32, _ second: UInt32) -> Double {
        func luminance(_ hex: UInt32) -> Double {
            func linear(_ channel: UInt32) -> Double {
                let value = Double(channel) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear((hex >> 16) & 0xFF) + 0.7152 * linear((hex >> 8) & 0xFF) + 0.0722 * linear(hex & 0xFF)
        }
        let firstLuminance = luminance(first)
        let secondLuminance = luminance(second)
        return (max(firstLuminance, secondLuminance) + 0.05) / (min(firstLuminance, secondLuminance) + 0.05)
    }

    private func assertColor(_ color: UIColor, equals hex: UInt32, file: StaticString = #filePath, line: UInt = #line) {
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        XCTAssertEqual(red * 255, CGFloat((hex >> 16) & 0xFF), accuracy: 0.6, file: file, line: line)
        XCTAssertEqual(green * 255, CGFloat((hex >> 8) & 0xFF), accuracy: 0.6, file: file, line: line)
        XCTAssertEqual(blue * 255, CGFloat(hex & 0xFF), accuracy: 0.6, file: file, line: line)
    }
}
