import Foundation

// MARK: - Общие

/// Ответ сервера с полем `success` (logout и т.п.).
public struct SuccessResponse: Equatable {
    public let success: Bool

    public init(success: Bool) { self.success = success }

    public static func parse(_ json: JSON) -> SuccessResponse {
        SuccessResponse(success: json["success"]?.boolValue ?? false)
    }
}

// MARK: - Авторизация

/// `POST /api/login/mts-phone/` (`ru.mts.fogplay.api.ktx.auth.data.PhoneSubmitRequest`).
public struct PhoneSubmitRequest: Equatable {
    public let phone: String
    public let appId: String
    public let deviceId: String
    public let agreement: Bool
    public let subscribe: Bool

    public init(phone: String, appId: String, deviceId: String, agreement: Bool = true, subscribe: Bool = true) {
        self.phone = phone
        self.appId = appId
        self.deviceId = deviceId
        self.agreement = agreement
        self.subscribe = subscribe
    }

    public func json() -> JSON {
        .object([
            ("phone", .string(phone)),
            ("appId", .string(appId)),
            ("deviceId", .string(deviceId)),
            ("agreement", .bool(agreement)),
            ("subscribe", .bool(subscribe))
        ])
    }
}

/// Ответ на `mts-phone/`: что показывать дальше — OTP или капчу.
public struct PhoneSubmitResponse: Equatable {
    /// `"otp"`, `"captcha"` или `nil` (успех/ошибка).
    public let form: String?
    public let invalidCount: Int?
    public let phones: [String]?
    /// data:image капчи (если сервер сразу прислал).
    public let image: String?

    public init(form: String?, invalidCount: Int?, phones: [String]?, image: String?) {
        self.form = form
        self.invalidCount = invalidCount
        self.phones = phones
        self.image = image
    }

    public static func parse(_ json: JSON) -> PhoneSubmitResponse {
        PhoneSubmitResponse(
            form: json["form"]?.stringValue,
            invalidCount: json["invalidCount"]?.intValue,
            phones: json["phone"]?.arrayValue?.compactMap { $0.stringValue },
            image: json["image"]?.stringValue
        )
    }
}

/// `POST /api/login/mts-otp/` (`OtpSubmitRequest`).
public struct OtpSubmitRequest: Equatable {
    public let code: String
    public let deviceId: String
    /// "Manufacturer-DEVICE" (`Build.MANUFACTURER + "-" + Build.DEVICE`).
    public let deviceName: String
    public let appId: String

    public init(code: String, deviceId: String, deviceName: String, appId: String) {
        self.code = code
        self.deviceId = deviceId
        self.deviceName = deviceName
        self.appId = appId
    }

    public func json() -> JSON {
        .object([
            ("code", .string(code)),
            ("deviceId", .string(deviceId)),
            ("deviceName", .string(deviceName)),
            ("appId", .string(appId))
        ])
    }
}

/// Ответ на `mts-otp/`: токен для `Authorization: Basic base64(token)`.
public struct OtpSubmitResponse: Equatable {
    public let success: Bool
    public let token: String?
    public let form: String?
    public let image: String?
    public let invalidCount: Int?

    public init(success: Bool, token: String?, form: String?, image: String?, invalidCount: Int?) {
        self.success = success
        self.token = token
        self.form = form
        self.image = image
        self.invalidCount = invalidCount
    }

    public static func parse(_ json: JSON) -> OtpSubmitResponse {
        OtpSubmitResponse(
            success: json["success"]?.boolValue ?? false,
            token: json["token"]?.stringValue,
            form: json["form"]?.stringValue,
            image: json["image"]?.stringValue,
            invalidCount: json["invalidCount"]?.intValue
        )
    }
}

/// `POST /api/login/mts-captcha/` (`CaptchaSubmitRequest`).
public struct CaptchaSubmitRequest: Equatable {
    public let code: String
    public let deviceId: String
    public let appId: String

    public init(code: String, deviceId: String, appId: String) {
        self.code = code
        self.deviceId = deviceId
        self.appId = appId
    }

    public func json() -> JSON {
        .object([
            ("code", .string(code)),
            ("deviceId", .string(deviceId)),
            ("appId", .string(appId))
        ])
    }
}

public struct LogoutRequest: Equatable {
    public let deviceId: String
    public let appId: String

    public init(deviceId: String, appId: String) {
        self.deviceId = deviceId
        self.appId = appId
    }

    public func json() -> JSON {
        .object([("deviceId", .string(deviceId)), ("appId", .string(appId))])
    }
}

// MARK: - Каталог

/// Игра (`FogplayGame`).
public struct FogplayGame: Equatable, Hashable, Identifiable {
    public let id: Int
    public let name: String
    public let minPrice: Double?
    public let description: String?
    public let images: [String]
    public let metacriticScore: Int?
    /// "1" — игра поддерживает геймпад.
    public let gamepad: String?
    public let savesOnline: String?

    public init(id: Int, name: String, minPrice: Double?, description: String?, images: [String],
                metacriticScore: Int?, gamepad: String?, savesOnline: String?) {
        self.id = id
        self.name = name
        self.minPrice = minPrice
        self.description = description
        self.images = images
        self.metacriticScore = metacriticScore
        self.gamepad = gamepad
        self.savesOnline = savesOnline
    }

    public static func parse(_ json: JSON) -> FogplayGame? {
        guard let id = json["id"]?.intValue, let name = json["name"]?.stringValue else { return nil }
        return FogplayGame(
            id: id,
            name: name,
            minPrice: json["min_price"]?.doubleValue,
            description: json["description"]?.stringValue,
            images: json["images"]?.arrayValue?.compactMap { $0.stringValue } ?? [],
            metacriticScore: json["metacritic_score"]?.intValue,
            gamepad: json["gamepad"]?.stringValue,
            savesOnline: json["saves_online"]?.stringValue
        )
    }

    public static func parseArray(_ json: JSON) -> [FogplayGame] {
        guard case .array(let items) = json else { return [] }
        return items.compactMap { parse($0) }
    }
}

/// `POST /api/order/create/` — query-параметры (`CreateOrderRequest`).
/// Компьютер из `GET /api/content/computer/` (`ComputersResponse.computers[]`).
///
/// Поля сверены с живым ответом сервера (журнал order/create).
public struct FogplayComputer: Equatable, Identifiable {
    public let id: Int
    public let name: String
    /// Цена за час без скидки.
    public let price: Double?
    /// Цена со скидкой (`price_with_discount`).
    public let priceWithDiscount: Double?
    public let tariffId: Int
    public let cpu: String?
    public let gpu: String?
    /// Игры, для которых на этом компе есть облачные сейвы: "175;182;..." (`save_support`).
    public let saveSupport: String?
    /// Комп требует привязанный Steam-аккаунт пользователя.
    public let needSteamAccount: Bool
    public let isCompatibleVersion: Bool
    /// Пинги до turn-серверов: `{turn-msk3_remoteplay_mts_ru: 33, ...}`.
    public let pings: [String: Int]

    public init(id: Int, name: String, price: Double?, priceWithDiscount: Double?,
                tariffId: Int, cpu: String?, gpu: String?, saveSupport: String?,
                needSteamAccount: Bool, isCompatibleVersion: Bool, pings: [String: Int] = [:]) {
        self.id = id
        self.name = name
        self.price = price
        self.priceWithDiscount = priceWithDiscount
        self.tariffId = tariffId
        self.cpu = cpu
        self.gpu = gpu
        self.saveSupport = saveSupport
        self.needSteamAccount = needSteamAccount
        self.isCompatibleVersion = isCompatibleVersion
        self.pings = pings
    }

    /// Лучший (минимальный) пинг до серверов; `nil` — нет данных.
    public var bestPing: Int? {
        let values = pings.values.filter { $0 > 0 && $0 < 32000 }
        return values.min()
    }

    private static func parsePings(_ json: JSON?) -> [String: Int] {
        guard case .object(let pairs) = json else { return [:] }
        var result: [String: Int] = [:]
        for (key, value) in pairs {
            if let ms = value.intValue { result[key] = ms }
        }
        return result
    }

    /// Есть ли на компе облачные сейвы для игры `gameId`.
    public func supportsSaves(gameId: Int) -> Bool {
        guard let saveSupport = saveSupport, !saveSupport.isEmpty else { return false }
        return saveSupport.split(separator: ";").contains { $0.trimmingCharacters(in: .whitespaces) == String(gameId) }
    }

    /// Цена для показа: со скидкой, если есть.
    public var displayPrice: Double? { priceWithDiscount ?? price }

    public static func parse(_ json: JSON) -> FogplayComputer? {
        let id = json["id"]?.stringValue ?? json["id"]?.intValue.map(String.init)
        let tariff = json["tariff_id"]?.stringValue ?? json["tariff_id"]?.intValue.map(String.init)
        guard let id = id, let tariff = tariff,
              let computerId = Int(id), let tariffId = Int(tariff) else { return nil }
        return FogplayComputer(
            id: computerId,
            name: json["name"]?.stringValue ?? "?",
            price: json["price"]?.doubleValue,
            priceWithDiscount: json["price_with_discount"]?.doubleValue,
            tariffId: tariffId,
            cpu: json["cpu"]?.stringValue,
            gpu: json["gpu"]?.stringValue,
            saveSupport: json["save_support"]?.stringValue,
            needSteamAccount: json["need_steam_account"]?.boolValue ?? false,
            isCompatibleVersion: json["is_compatible_version"]?.boolValue ?? true,
            pings: Self.parsePings(json["ping"])
        )
    }

    /// Компьютеры из ответа: либо массив, либо `{computers: [...]}`.
    public static func parseArray(_ json: JSON) -> [FogplayComputer] {
        var items: [JSON] = []
        if case .array(let array) = json {
            items = array
        } else if let computers = json["computers"], case .array(let array) = computers {
            items = array
        } else if let data = json["data"], case .array(let array) = data {
            items = array
        } else if let data = json["data"], let computers = data["computers"],
                  case .array(let array) = computers {
            items = array
        }
        return items.compactMap { parse($0) }
    }
}

/// Активная сессия из `GET /api/order/get-active-sessions/`
/// (`ru.mts.fogplay.api.model.FogplaySession`: `hash`, `computer_name`).
public struct FogplaySession: Equatable, Identifiable {
    public let hash: String
    public let computerName: String?

    public var id: String { hash }

    public init(hash: String, computerName: String?) {
        self.hash = hash
        self.computerName = computerName
    }

    public static func parse(_ json: JSON) -> FogplaySession? {
        guard let hash = json["hash"]?.stringValue, !hash.isEmpty else { return nil }
        return FogplaySession(hash: hash, computerName: json["computer_name"]?.stringValue)
    }

    public static func parseArray(_ json: JSON) -> [FogplaySession] {
        var items: [JSON] = []
        if case .array(let array) = json {
            items = array
        } else if let data = json["data"], case .array(let array) = data {
            items = array
        } else if let sessions = json["sessions"], case .array(let array) = sessions {
            items = array
        }
        return items.compactMap { parse($0) }
    }
}

/// Кандидат авто-подбора из `GET /api/content/computer-auto/`
/// (`AutoCandidateResponse`: `id`, `price`, `tariffId`).
public struct AutoCandidate: Equatable, Identifiable {
    public let id: Int
    public let computerId: Int
    public let price: String?
    public let tariffId: Int

    public init(id: Int, computerId: Int, price: String?, tariffId: Int) {
        self.id = id
        self.computerId = computerId
        self.price = price
        self.tariffId = tariffId
    }

    public static func parse(_ json: JSON) -> AutoCandidate? {
        let id = json["id"]?.intValue
        let tariff = json["tariffId"]?.intValue ?? json["tariff_id"]?.intValue
        guard let id = id, let tariff = tariff else { return nil }
        return AutoCandidate(id: id, computerId: id, price: json["price"]?.stringValue, tariffId: tariff)
    }
}

/// Ответ авто-подбора: три набора — как три плитки на сайте
/// (лучшая цена / выбор геймеров / мощный).
public struct AutoCandidates: Equatable {
    public let minPrice: [AutoCandidate]
    public let optimum: [AutoCandidate]
    public let maxPower: [AutoCandidate]

    public init(minPrice: [AutoCandidate], optimum: [AutoCandidate], maxPower: [AutoCandidate]) {
        self.minPrice = minPrice
        self.optimum = optimum
        self.maxPower = maxPower
    }

    public static func parse(_ json: JSON) -> AutoCandidates {
        func list(_ key: String) -> [AutoCandidate] {
            guard case .array(let items) = json[key] else { return [] }
            return items.compactMap { AutoCandidate.parse($0) }
        }
        return AutoCandidates(minPrice: list("minPrice"), optimum: list("optimum"), maxPower: list("maxPower"))
    }
}

public struct CreateOrderRequest: Equatable {
    public let computerId: Int
    public let tariffId: Int
    /// Идентификатор клиента: `"android:ru.mts.fogplay"` у Android,
    /// для tvOS-порта — `"tvos:..."`.
    public let app: String
    public let version: String
    public let deviceManufacturer: String
    public let deviceBrand: String
    public let deviceModel: String
    public let deviceUID: String?
    public let isTV: Int
    public let gameId: Int?
    public let steamAcc: Int?
    public let isYandexTV: Int?
    public let gamepadType: String?
    public let sberDeviceID: String?
    public let auto: Int?
    public let autoAttempt: Int?
    public let gamepadModel: String?
    public let network: String?
    public let cardOnly: Int?
    public let second: Int?

    public init(computerId: Int, tariffId: Int, app: String, version: String,
                deviceManufacturer: String, deviceBrand: String, deviceModel: String,
                deviceUID: String? = nil, isTV: Int = 1, gameId: Int? = nil, steamAcc: Int? = nil,
                isYandexTV: Int? = nil, gamepadType: String? = nil, sberDeviceID: String? = nil,
                auto: Int? = nil, autoAttempt: Int? = nil, gamepadModel: String? = nil,
                network: String? = nil, cardOnly: Int? = nil, second: Int? = nil) {
        self.computerId = computerId
        self.tariffId = tariffId
        self.app = app
        self.version = version
        self.deviceManufacturer = deviceManufacturer
        self.deviceBrand = deviceBrand
        self.deviceModel = deviceModel
        self.deviceUID = deviceUID
        self.isTV = isTV
        self.gameId = gameId
        self.steamAcc = steamAcc
        self.isYandexTV = isYandexTV
        self.gamepadType = gamepadType
        self.sberDeviceID = sberDeviceID
        self.auto = auto
        self.autoAttempt = autoAttempt
        self.gamepadModel = gamepadModel
        self.network = network
        self.cardOnly = cardOnly
        self.second = second
    }
}

/// Тело ответа `/api/order/create/` (`CreateOrderBody`).
/// Поле `url` — session id / база стрима, используется в STOMP-топиках.
public struct CreateOrderBody: Equatable {
    public let orderId: Int?
    /// Session id (или URL стрима) — источник `sessionId` для сигналинга.
    public let url: String?
    public let status: Int?
    public let hasBooked: Int?
    public let thisComputerAlreadyBooked: Bool?
    public let paymentURL: String?
    public let paymentAmount: String?
    public let useQR: Bool?
    public let useSubscribeQR: Bool?
    public let timeoutMinute: Int?
    public let merchantId: String?
    public let requestKey: String?
    public let serviceFee: String?
    public let error: String?
    public let errorCode: String?
    public let errorSystem: String?
    public let payError: String?
    public let payErrorDescription: String?

    public init(orderId: Int?, url: String?, status: Int?, hasBooked: Int?,
                thisComputerAlreadyBooked: Bool?, paymentURL: String?, paymentAmount: String?,
                useQR: Bool?, useSubscribeQR: Bool?, timeoutMinute: Int?, merchantId: String?,
                requestKey: String?, serviceFee: String?, error: String?, errorCode: String?,
                errorSystem: String?, payError: String?, payErrorDescription: String?) {
        self.orderId = orderId
        self.url = url
        self.status = status
        self.hasBooked = hasBooked
        self.thisComputerAlreadyBooked = thisComputerAlreadyBooked
        self.paymentURL = paymentURL
        self.paymentAmount = paymentAmount
        self.useQR = useQR
        self.useSubscribeQR = useSubscribeQR
        self.timeoutMinute = timeoutMinute
        self.merchantId = merchantId
        self.requestKey = requestKey
        self.serviceFee = serviceFee
        self.error = error
        self.errorCode = errorCode
        self.errorSystem = errorSystem
        self.payError = payError
        self.payErrorDescription = payErrorDescription
    }

    public static func parse(_ json: JSON) -> CreateOrderBody {
        // Живой сервер отвечает смесью camelCase и snake_case (проверено
        // журналом: orderId + pay_error/service_fee). Android-парсер
        // (`CreateOrderBodyParser`) читает оба варианта — портим тоже.
        CreateOrderBody(
            orderId: json["orderId"]?.intValue ?? json["order_id"]?.intValue,
            url: json["url"]?.stringValue,
            status: json["status"]?.intValue,
            hasBooked: json["hasBooked"]?.intValue ?? json["has_booked"]?.intValue,
            thisComputerAlreadyBooked: json["thisComputerAlreadyBooked"]?.boolValue
                ?? json["this_computer_already_booked"]?.boolValue,
            paymentURL: json["paymentUrl"]?.stringValue ?? json["payment_url"]?.stringValue,
            paymentAmount: json["paymentAmount"]?.stringValue
                ?? json["payment_amount"]?.stringValue,
            useQR: json["useQr"]?.boolValue ?? json["use_qr"]?.boolValue,
            useSubscribeQR: json["useSubscribeQr"]?.boolValue
                ?? json["use_subscribe_qr"]?.boolValue,
            timeoutMinute: json["timeoutMinute"]?.intValue ?? json["timeout_minute"]?.intValue,
            merchantId: json["merchantId"]?.stringValue ?? json["merchant_id"]?.stringValue,
            requestKey: json["requestKey"]?.stringValue ?? json["request_key"]?.stringValue,
            serviceFee: json["serviceFee"]?.stringValue ?? json["service_fee"]?.stringValue,
            error: json["error"]?.stringValue,
            errorCode: json["errorCode"]?.stringValue ?? json["error_code"]?.stringValue,
            errorSystem: json["errorSystem"]?.stringValue ?? json["error_system"]?.stringValue,
            payError: json["payError"]?.stringValue ?? json["pay_error"]?.stringValue,
            payErrorDescription: json["payErrorDescription"]?.stringValue
                ?? json["pay_error_description"]?.stringValue
        )
    }
}

/// `GET /api/order/status/?id=` (`ru.mts.fogplay.api.model.OrderStatusResponse`).
///
/// Поля из декомпилированного модели: `id`, `status`, `hash`,
/// `remainSeconds`, `foundCancel`. Поле `url` в оригинале отсутствует,
/// но оставлено в модели: часть ответов create/status отдаёт его, и именно
/// оно используется как `sessionId` сигналинга.
public struct OrderStatusResponse: Equatable {
    public let id: Int?
    public let status: Int?
    public let hash: String?
    public let remainSeconds: Int?
    public let foundCancel: Bool?
    /// Session id / база стрима (если сервер его тут же отдаёт).
    public let url: String?
    public let error: String?
    public let errorCode: String?

    public init(id: Int?, status: Int?, hash: String?, remainSeconds: Int?,
                foundCancel: Bool?, url: String?, error: String?, errorCode: String?) {
        self.id = id
        self.status = status
        self.hash = hash
        self.remainSeconds = remainSeconds
        self.foundCancel = foundCancel
        self.url = url
        self.error = error
        self.errorCode = errorCode
    }

    public static func parse(_ json: JSON) -> OrderStatusResponse {
        OrderStatusResponse(
            id: json["id"]?.intValue ?? json["order_id"]?.intValue,
            status: json["status"]?.intValue,
            hash: json["hash"]?.stringValue,
            remainSeconds: json["remainSeconds"]?.intValue ?? json["remain_seconds"]?.intValue,
            foundCancel: json["foundCancel"]?.boolValue ?? json["found_cancel"]?.boolValue,
            url: json["url"]?.stringValue,
            error: json["error"]?.stringValue,
            errorCode: json["errorCode"]?.stringValue ?? json["error_code"]?.stringValue
        )
    }
}