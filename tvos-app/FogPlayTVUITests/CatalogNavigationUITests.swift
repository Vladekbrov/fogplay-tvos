import XCTest

/// UI-тест tvOS: тап по карточке каталога открывает экран игры.
///
/// Это ровно тот баг, который пользователь видел на устройстве
/// («не открывается карточка игры»). Приложение запускается с аргументом
/// `-StubCatalog` — отладочная заглушка каталога без входа по SMS
/// (`SessionController.installStubCatalogIfRequested()`).
///
/// На tvOS нет тач-событий: `XCUIElement.tap()` недоступен, выделение
/// двигается кнопками пульта (`XCUIRemote`), а выбор — кнопкой Select.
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

        // Диагностика раскладки каталога: рамки всех элементов, включая
        // панель вкладок. Печатается всегда — по ней проверяем, что
        // пилюля вкладок видна и отступы не съезжают.
        print("UITEST-CATALOG-TREE-BEGIN")
        print(app.debugDescription)
        print("UITEST-CATALOG-TREE-END")

        // 2. Фокус на первую карточку: с панели вкладок один <Вниз>
        //    уводит выделение в сетку каталога.
        if !firstCard.hasFocus {
            XCUIRemote.shared.press(.down, forDuration: 0.1)
        }
        XCTAssertTrue(firstCard.hasFocus,
                      "фокус не встал на первую карточку каталога")

        // 3. Select на пульте = тап по выделенной карточке.
        XCUIRemote.shared.press(.select, forDuration: 0.1)

        // 4. Экран игры открылся: заголовок навигации = имя игры.
        let gameScreen = app.navigationBars["Stub Game One"]
        XCTAssertTrue(gameScreen.waitForExistence(timeout: 15),
                      "экран игры не открылся по тапу на карточку")

        // Диагностика раскладки экрана игры: проверяем, что контент не
        // срезан сверху и секции на месте.
        print("UITEST-GAME-TREE-BEGIN")
        print(app.debugDescription)
        print("UITEST-GAME-TREE-END")

        // 5. На экране игры отрисован контент: секция быстрого выбора
        //    (заголовок + карточки авто-подбора).
        let autoPick = app.staticTexts["Быстрый выбор"]
        if !autoPick.waitForExistence(timeout: 10) {
            print("UITEST-TREE-BEGIN")
            print(app.debugDescription)
            print("UITEST-TREE-END")
        }
        XCTAssertTrue(autoPick.exists,
                      "на экране игры нет секции <Быстрый выбор>")

        // 6. Карточки авто-подбора на месте (заголовки в верхнем регистре,
        //    как на сайте: textAllCaps).
        XCTAssertTrue(app.staticTexts["ЛУЧШАЯ ЦЕНА"].waitForExistence(timeout: 5),
                      "на экране игры нет карточки <Лучшая цена>")

        // 7. Настройки экрана: переключатель Steam (как на сайте).
        XCTAssertTrue(app.staticTexts["Свой аккаунт Steam"].waitForExistence(timeout: 5),
                      "на экране игры нет переключателя <Свой аккаунт Steam>")
    }
}