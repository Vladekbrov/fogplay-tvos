import XCTest
@testable import FogPlayCore

/// Тесты парсинга моделей данных по живым ответам сервера.
///
/// Зачем: именно на парсинге терялся session id (порте падал с «сервер не
/// вернул session id», деньги списывались). Живой сервер отвечает смесью
/// camelCase и snake_case — проверяем оба варианта по реальным телам ответов.
final class ModelParsingTests: XCTestCase {

    // MARK: - CreateOrderBody

    /// Живой ответ order/create (журнал с устройства): session id в поле
    /// `url`, ошибки — в snake_case.
    func testCreateOrderBodyLiveResponse() throws {
        let json = try JSONParser.parse(
            #"{"orderId":36377391,"paymentUrl":"","paymentAmount":"35,00","status":3,"useSubscribeQr":false,"pay_error":"","pay_error_description":"","service_fee":0}"#
        )
        let body = CreateOrderBody.parse(json)
        XCTAssertEqual(body.orderId, 36377391)
        XCTAssertEqual(body.paymentAmount, "35,00")
        XCTAssertEqual(body.status, 3)
        XCTAssertEqual(body.useSubscribeQR, false)
        XCTAssertEqual(body.serviceFee, "0")
        XCTAssertEqual(body.payError, "")
        XCTAssertEqual(body.payErrorDescription, "")
        XCTAssertNil(body.url, "в этом ответе сервер не отдал session id")
    }

    /// Сессия выделена: `url` — session id для STOMP.
    func testCreateOrderBodyWithSession() throws {
        let json = try JSONParser.parse(
            #"{"orderId":1,"url":"abc123session","status":2,"paymentUrl":null}"#
        )
        let body = CreateOrderBody.parse(json)
        XCTAssertEqual(body.url, "abc123session")
        XCTAssertEqual(body.status, 2)
    }

    /// Полностью snake_case-ответ — как шлёт сервер в других ручках.
    func testCreateOrderBodySnakeCase() throws {
        let json = try JSONParser.parse(
            #"{"order_id":42,"payment_url":"https://pay","payment_amount":"35,00","has_booked":1,"this_computer_already_booked":false,"use_qr":false,"use_subscribe_qr":false,"timeout_minute":30,"merchant_id":"m","request_key":"k","service_fee":"0.5","pay_error":"e","pay_error_description":"d","error_system":"s","error_code":"c"}"#
        )
        let body = CreateOrderBody.parse(json)
        XCTAssertEqual(body.orderId, 42)
        XCTAssertEqual(body.paymentURL, "https://pay")
        XCTAssertEqual(body.paymentAmount, "35,00")
        XCTAssertEqual(body.hasBooked, 1)
        XCTAssertEqual(body.thisComputerAlreadyBooked, false)
        XCTAssertEqual(body.useQR, false)
        XCTAssertEqual(body.useSubscribeQR, false)
        XCTAssertEqual(body.timeoutMinute, 30)
        XCTAssertEqual(body.merchantId, "m")
        XCTAssertEqual(body.requestKey, "k")
        XCTAssertEqual(body.serviceFee, "0.5")
        XCTAssertEqual(body.payError, "e")
        XCTAssertEqual(body.payErrorDescription, "d")
        XCTAssertEqual(body.errorSystem, "s")
        XCTAssertEqual(body.errorCode, "c")
    }

    // MARK: - OrderStatusResponse

    func testOrderStatusResponseParsing() throws {
        let json = try JSONParser.parse(
            #"{"id":36377391,"status":2,"hash":"h123","remainSeconds":120,"foundCancel":false}"#
        )
        let status = OrderStatusResponse.parse(json)
        XCTAssertEqual(status.id, 36377391)
        XCTAssertEqual(status.status, 2)
        XCTAssertEqual(status.hash, "h123")
        XCTAssertEqual(status.remainSeconds, 120)
        XCTAssertEqual(status.foundCancel, false)
    }

    func testOrderStatusResponseSnakeCase() throws {
        let json = try JSONParser.parse(
            #"{"order_id":7,"remain_seconds":30,"found_cancel":true,"url":"sess9"}"#
        )
        let status = OrderStatusResponse.parse(json)
        XCTAssertEqual(status.id, 7)
        XCTAssertEqual(status.remainSeconds, 30)
        XCTAssertEqual(status.foundCancel, true)
        XCTAssertEqual(status.url, "sess9")
    }

    // MARK: - FogplayComputer

    /// Живой ответ computers (журнал с устройства).
    func testComputerParsingLiveResponse() throws {
        let json = try JSONParser.parse(
            #"{"computers":[{"id":"40988","name":"c549X7","discount":0,"price":28,"price_with_discount":"35","tariff_id":"49754","cpu":"AMD Ryzen 5 7500F 6-Core Processor","gpu":"NVIDIA GeForce RTX 3070","ping":{"turn-msk3_remoteplay_mts_ru":33,"turn-nsk1_remoteplay_mts_ru":35,"turn-msk1_remoteplay_mts_ru":36,"dead":32767},"game_id":{"steam":"171;175"},"save_support":"175;182;521","need_steam_account":true,"is_compatible_version":true}]}"#
        )
        let list = FogplayComputer.parseArray(json)
        XCTAssertEqual(list.count, 1)
        let c = list[0]
        XCTAssertEqual(c.id, 40988)
        XCTAssertEqual(c.name, "c549X7")
        XCTAssertEqual(c.tariffId, 49754)
        XCTAssertEqual(c.price, 28)
        XCTAssertEqual(c.priceWithDiscount, 35)
        XCTAssertEqual(c.displayPrice, 35)
        XCTAssertEqual(c.bestPing, 33, "32767 — мёртвый сервер, не должен считаться пингом")
        XCTAssertTrue(c.needSteamAccount)
        XCTAssertTrue(c.isCompatibleVersion)
        XCTAssertTrue(c.supportsSaves(gameId: 175))
        XCTAssertFalse(c.supportsSaves(gameId: 999))
    }

    func testComputerParsingArrayRoot() throws {
        let json = try JSONParser.parse(
            #"[{"id":"1","tariff_id":"2","name":"a","price":10}]"#
        )
        let list = FogplayComputer.parseArray(json)
        XCTAssertEqual(list.count, 1)
        XCTAssertEqual(list[0].id, 1)
        XCTAssertNil(list[0].bestPing, "без ping — nil, а не 0")
    }

    // MARK: - AutoCandidates (три плитки)

    func testAutoCandidatesParsing() throws {
        let json = try JSONParser.parse(
            #"{"minPrice":[{"id":44532,"price":"42","tariffId":16972}],"optimum":[{"id":55915,"price":"45","tariffId":59879}],"maxPower":[{"id":40031,"price":"60","tariffId":59839}]}"#
        )
        let auto = AutoCandidates.parse(json)
        XCTAssertEqual(auto.minPrice.count, 1)
        XCTAssertEqual(auto.minPrice[0].computerId, 44532)
        XCTAssertEqual(auto.minPrice[0].tariffId, 16972)
        XCTAssertEqual(auto.minPrice[0].price, "42")
        XCTAssertEqual(auto.optimum[0].computerId, 55915)
        XCTAssertEqual(auto.maxPower[0].tariffId, 59839)
    }

    // MARK: - FogplaySession

    func testSessionParsing() throws {
        let json = try JSONParser.parse(
            #"[{"hash":"abc123def456","computer_name":"c549X7"}]"#
        )
        let list = FogplaySession.parseArray(json)
        XCTAssertEqual(list.count, 1)
        XCTAssertEqual(list[0].hash, "abc123def456")
        XCTAssertEqual(list[0].computerName, "c549X7")
        XCTAssertEqual(list[0].id, "abc123def456")
    }

    func testSessionParsingEmpty() throws {
        let json = try JSONParser.parse(#"[]"#)
        XCTAssertTrue(FogplaySession.parseArray(json).isEmpty)
    }
}