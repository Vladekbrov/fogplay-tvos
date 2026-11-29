import XCTest

/// UI-тест tvOS: тап по карточке каталога открывает экран игры.
///
/// Это ровно тот баг, который пользователь видел на устройстве
/// («не открывается карточка игры»). Приложение запускается с аргументом
/// `-StubCatalog` — отладочная заглушка каталога без входа по SMS
/// (`SessionController.installStubCatalogIfRequested()`).
final class CatalogNavigationUITests: XCTestCase {

    func testGameCardOpensGameScreen() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-StubCatalog"]
        app.launch()

        // 1. Каталог с заглушкой: карточка доступна по имени игры
        //    (accessibilityLabel карточки = название игры).
        let firstCard = app.buttons["Stub Game One"]
        XCTAssertTrue(firstCard.waitForExistence(timeout: 30),
                      "карточка каталога не появилась")

        // 2. Тап по карточке.
        firstCard.tap()

        // 3. Экран игры открылся: заголовок навигации = имя игры.
        let gameScreen = app.navigationBars["Stub Game One"]
        XCTAssertTrue(gameScreen.waitForExistence(timeout: 15),
                      "экран игры не открылся по тапу на карточку")

        // 4. На экране игры есть секция авто-подбора.
        let autoPick = app.staticTexts["Автоподбор"]
        XCTAssertTrue(autoPick.waitForExistence(timeout: 10),
                      "на экране игры нет секции <Автоподбор>")
    }
}