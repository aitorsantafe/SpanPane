import XCTest

@MainActor
final class ExternalDeskUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testFullCoreLoopClickThroughAndCapture() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--uitesting-reset"]
        app.launch()

        // 1. S01 Onboarding Step 1 + "Y mucho más" Catalog
        XCTAssertTrue(app.staticTexts["SpanPane"].waitForExistence(timeout: 5))
        saveScreenshot(app, name: "S01_step1")

        let moreButton = app.buttons["Y mucho más"]
        if moreButton.waitForExistence(timeout: 2) {
            moreButton.tap()
            XCTAssertTrue(app.navigationBars["Todo en SpanPane"].waitForExistence(timeout: 3))
            saveScreenshot(app, name: "S01_catalog")
            app.buttons["Cerrar catálogo"].tap()
        }

        // Advance to Step 2 -> Physical mouse -> Step 3 -> Step 4 AssistiveTouch guide
        app.buttons["Empezar"].tap()
        XCTAssertTrue(app.staticTexts["Configuremos los dispositivos de entrada"].waitForExistence(timeout: 3))
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Un ratón físico'")).firstMatch.tap()
        saveScreenshot(app, name: "S01_step2_input")

        app.buttons["Continuar con ratón físico"].tap()
        XCTAssertTrue(app.staticTexts["Conecta tu monitor o televisor"].waitForExistence(timeout: 3))
        app.buttons["Continuar"].tap()

        XCTAssertTrue(app.staticTexts["Guía de configuración del ratón"].waitForExistence(timeout: 3))
        saveScreenshot(app, name: "S01_step4_assistivetouch")
        app.buttons["He aplicado estos ajustes"].tap()

        // 2. S02 Companion Dashboard
        XCTAssertTrue(app.staticTexts["Panel de control"].waitForExistence(timeout: 5))
        saveScreenshot(app, name: "S02_dashboard")

        // 3. Simulated External Desktop (S08 + S09)
        let previewButton = app.buttons["Probar escritorio sin monitor conectado"]
        XCTAssertTrue(previewButton.waitForExistence(timeout: 3))
        previewButton.tap()
        XCTAssertTrue(app.buttons["Escritorio 1"].waitForExistence(timeout: 3))
        saveScreenshot(app, name: "S08_S09_desktop_preview")

        // 4. S03 Trackpad Mode
        app.buttons["Abrir modo Trackpad y Escritorio"].tap()
        XCTAssertTrue(app.buttons["Salir"].waitForExistence(timeout: 3))
        app.buttons["Alternar teclado virtual"].tap()
        saveScreenshot(app, name: "S03_trackpad_keyboard")
        app.buttons["Salir"].tap()

        // 5. S04 Settings & S05 Support
        app.buttons["companion-tab-settings"].tap()
        XCTAssertTrue(app.staticTexts["Fondo de escritorio"].waitForExistence(timeout: 3) || app.collectionViews.firstMatch.waitForExistence(timeout: 3))
        saveScreenshot(app, name: "S04_settings")

        app.buttons["companion-tab-support"].tap()
        XCTAssertTrue(app.staticTexts["Soporte y diagnóstico"].waitForExistence(timeout: 3))
        saveScreenshot(app, name: "S05_support")

        // 6. S06 Paywall
        app.buttons["companion-tab-home"].tap()
        app.buttons["Gestionar suscripción"].tap()
        XCTAssertTrue(app.staticTexts["Desbloquea el escritorio completo"].waitForExistence(timeout: 3))
        saveScreenshot(app, name: "S06_paywall")
        app.buttons["Cerrar"].tap()
    }

    private func saveScreenshot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
