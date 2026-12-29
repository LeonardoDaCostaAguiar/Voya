import XCTest

class VoyaUITestCase: XCTestCase {
    static let currentAddress = "Avenida Paulista, 1000, São Paulo"

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func launch(language: String = "pt-BR", locale: String = "pt_BR", dark: Bool = false, extraArguments: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-uitesting", "-AppleLanguages", "(\(language))", "-AppleLocale", locale, "-ApplePersistenceIgnoreState", "YES"]
        app.launchArguments += extraArguments
        if dark {
            app.launchArguments += ["-AppleInterfaceStyle", "Dark"]
        }
        app.launch()
    }

    func relaunch(slowly: Bool = false, discount: Int? = nil) {
        app.terminate()
        var arguments: [String] = []
        if slowly {
            arguments.append("-slow-simulation")
        }
        if let discount {
            arguments += ["-discount-percent", String(discount)]
        }
        launch(extraArguments: arguments)
    }

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    var originField: XCUIElement { app.textFields["ride.origin_field"] }
    var destinationField: XCUIElement { app.textFields["ride.destination_field"] }

    @discardableResult
    func wait(_ element: XCUIElement, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        if element.exists {
            return element
        }
        XCTAssertTrue(element.waitForExistence(timeout: timeout), "Missing element: \(element)", file: file, line: line)
        return element
    }

    func waitForState(_ element: XCUIElement, predicate: String, timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        let parsed = NSPredicate(format: predicate)
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if parsed.evaluate(with: element) {
                return
            }
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTAssertTrue(parsed.evaluate(with: element), "State not reached: \(predicate)", file: file, line: line)
    }

    func type(_ text: String, into field: XCUIElement) {
        let field = wait(field)
        let focus = NSPredicate(format: "hasKeyboardFocus == true")
        waitForState(field, predicate: "isHittable == true")
        waitForStableFrame(field)
        for _ in 0..<4 {
            field.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            let deadline = Date().addingTimeInterval(2)
            while !focus.evaluate(with: field) && Date() < deadline {
                Thread.sleep(forTimeInterval: 0.2)
            }
            if focus.evaluate(with: field) {
                break
            }
        }
        XCTAssertTrue(focus.evaluate(with: field), "Field did not gain keyboard focus: \(field)")
        field.typeText(text)
    }

    func cancelUntilQuoteReturns() {
        let cancel = app.buttons["ride.cancel"]
        let request = app.buttons["ride.request"]
        waitForState(cancel, predicate: "isHittable == true")
        waitForStableFrame(cancel)
        cancel.tap()
        let deadline = Date().addingTimeInterval(15)
        while !request.exists && !app.alerts.firstMatch.exists && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.2)
        }
        XCTAssertFalse(app.alerts.firstMatch.exists, "Cancellation asked for confirmation after a reported problem")
        if !request.exists {
            let treeAttachment = XCTAttachment(string: app.debugDescription)
            treeAttachment.name = "cancel-after-problem-tree"
            treeAttachment.lifetime = .keepAlways
            add(treeAttachment)
            let screenshotAttachment = XCTAttachment(screenshot: app.screenshot())
            screenshotAttachment.name = "cancel-after-problem-screenshot"
            screenshotAttachment.lifetime = .keepAlways
            add(screenshotAttachment)
        }
        XCTAssertTrue(request.exists, "Quote did not return after cancelling: \(request)")
    }

    func chooseDestination(index: Int, text: String = "Pa") {
        type(text, into: destinationField)
        wait(app.buttons["ride.suggestion.\(index)"]).tap()
    }

    func confirmSeatbelt() {
        wait(app.buttons["ride.seatbelt.confirm"], timeout: 10).tap()
    }

    func slideToStart() {
        let control = wait(app.buttons["ride.start"], timeout: 30)
        let start = control.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5))
        let end = control.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5))
        start.press(forDuration: 0.1, thenDragTo: end)
    }

    func requestAndStartTrip(destinationIndex: Int) {
        chooseDestination(index: destinationIndex)
        wait(app.buttons["ride.request"]).tap()
        slideToStart()
        confirmSeatbelt()
        wait(app.buttons["ride.emergency"])
    }

    func finishTrip(destinationIndex: Int) {
        requestAndStartTrip(destinationIndex: destinationIndex)
        wait(app.buttons["ride.feedback.up"], timeout: 45).tap()
        wait(element("summary.price"))
    }

    func triggerEmergencyStop() {
        wait(app.buttons["ride.emergency"]).tap()
        let deadline = Date().addingTimeInterval(15)
        while !element("ride.emergency.stopping").exists && !element("emergency.screen").exists && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.2)
        }
        wait(element("emergency.screen"), timeout: 15)
        wait(app.buttons["emergency.close"]).tap()
        wait(app.buttons["ride.emergency.assistance"])
    }

    func startRouteChange(confirmTitle: String = "Alterar rota") {
        wait(app.buttons["ride.change_route"]).tap()
        wait(app.alerts.firstMatch).buttons[confirmTitle].tap()
    }

    func reportProblem(_ issue: String) {
        wait(app.buttons["ride.problem"]).tap()
        let row = wait(app.buttons["problem.issue.\(issue)"])
        let close = app.buttons["problem.close"]
        wait(close)
        waitForStableFrame(close)
        for _ in 0..<4 {
            guard close.exists else { return }
            scrollRowFullyIntoSheet(row)
            waitForStableFrame(row)
            guard rowFullyVisible(row) else { continue }
            row.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            if waitForSheetToClose(close) { return }
        }
        attachSheetDiagnostics(issue: issue, row: row, close: close)
    }

    func rowFullyVisible(_ row: XCUIElement) -> Bool {
        let window = app.windows.firstMatch.frame
        let frame = row.frame
        return row.exists && row.isHittable
            && frame.minY >= window.minY + 8
            && frame.maxY <= window.maxY - 8
            && frame.minX >= window.minX
            && frame.maxX <= window.maxX
    }

    func scrollRowFullyIntoSheet(_ row: XCUIElement) {
        let sheet = app.scrollViews.firstMatch
        var attempts = 0
        while !rowFullyVisible(row) && attempts < 10 {
            let window = app.windows.firstMatch.frame
            let frame = row.frame
            if sheet.exists {
                if frame.maxY > window.maxY - 8 {
                    let start = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
                    let end = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
                    start.press(forDuration: 0.05, thenDragTo: end)
                } else {
                    let start = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
                    let end = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
                    start.press(forDuration: 0.05, thenDragTo: end)
                }
            } else if frame.maxY > window.maxY - 8 {
                app.swipeUp()
            } else {
                app.swipeDown()
            }
            attempts += 1
            Thread.sleep(forTimeInterval: 0.3)
        }
    }

    func waitForSheetToClose(_ close: XCUIElement) -> Bool {
        let deadline = Date().addingTimeInterval(3)
        while close.exists && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.2)
        }
        return !close.exists
    }

    func attachSheetDiagnostics(issue: String, row: XCUIElement, close: XCUIElement) {
        let summary = """
        issue: \(issue)
        row exists: \(row.exists) isHittable: \(row.isHittable) frame: \(row.frame)
        close exists: \(close.exists) isHittable: \(close.isHittable) frame: \(close.frame)
        window frame: \(app.windows.firstMatch.frame)
        """
        let summaryAttachment = XCTAttachment(string: summary)
        summaryAttachment.name = "problem-sheet-diagnostics-\(issue)"
        summaryAttachment.lifetime = .keepAlways
        add(summaryAttachment)
        let treeAttachment = XCTAttachment(string: app.debugDescription)
        treeAttachment.name = "problem-sheet-tree-\(issue)"
        treeAttachment.lifetime = .keepAlways
        add(treeAttachment)
        let screenshotAttachment = XCTAttachment(screenshot: app.screenshot())
        screenshotAttachment.name = "problem-sheet-screenshot-\(issue)"
        screenshotAttachment.lifetime = .keepAlways
        add(screenshotAttachment)
    }

    func waitForStableFrame(_ element: XCUIElement, timeout: TimeInterval = 5) {
        let deadline = Date().addingTimeInterval(timeout)
        var previous = element.frame
        while Date() < deadline {
            Thread.sleep(forTimeInterval: 0.25)
            let current = element.frame
            if current == previous && element.isHittable {
                return
            }
            previous = current
        }
    }

    func scrollTo(_ element: XCUIElement, maxSwipes: Int = 8) {
        var swipes = 0
        while !element.isHittable && swipes < maxSwipes {
            if element.exists && element.frame.maxY < app.windows.firstMatch.frame.minY {
                app.swipeDown()
            } else {
                app.swipeUp()
            }
            swipes += 1
        }
        XCTAssertTrue(element.isHittable, "Element did not become hittable after \(maxSwipes) swipes: \(element)")
    }

    func scrollUpTo(_ element: XCUIElement, maxSwipes: Int = 8) {
        var swipes = 0
        while !element.isHittable && swipes < maxSwipes {
            app.swipeDown()
            swipes += 1
        }
        XCTAssertTrue(element.isHittable, "Element did not become hittable after \(maxSwipes) swipes down: \(element)")
    }

    func tapWhenHittable(_ element: XCUIElement) {
        wait(element)
        var attempts = 0
        while !element.isHittable && attempts < 4 {
            app.swipeUp()
            attempts += 1
        }
        element.tap()
    }

    func openTab(_ title: String) {
        wait(app.tabBars.buttons[title]).tap()
    }

    func integer(_ text: String) -> Int? {
        Int(text.filter { $0.isNumber })
    }

    func amount(_ text: String) -> Double? {
        let characters = text.filter { $0.isNumber || $0 == "," || $0 == "." }
        let normalized = characters
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: ".")
        return Double(normalized)
    }
}
