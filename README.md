# FogPlay для tvOS — порт клиента MTS FogPlay

Порт облачного игрового клиента **MTS FogPlay** (Android APK `ru.mts.fogplay`) на **tvOS**:
SwiftUI-приложение для Apple TV, которое авторизуется по номеру МТС, показывает каталог игр,
создаёт сессию и стримит её по WebRTC, принимая ввод с Siri Remote / геймпада.

Весь протокол восстановлен **реверс-инжинирингом APK** (jadx), а не из живого трафика.
Полная спецификация — [`docs/PROTOCOL.md`](docs/PROTOCOL.md) (REST API, авторизация,
STOMP-сигналинг, WebRTC-конфигурация, форматы ввода, стейт-машина).

## Статус

Код проверен компилятором и тестами в CI (GitHub Actions, репозиторий `Pomkogai/fogplay-tvos`):

* **68/68 XCTest-тестов ядра** выполняются и проходят на macOS и на Linux
  (два независимых компилятора, без сети и симулятора);
* **tvOS-приложение собирается** `xcodebuild`'ом под `generic/platform=tvOS` без подписи;
* сборка с **реальным GoogleWebRTC** (настоящий адаптер `WebRTCClient.swift`, не заглушка)
  проверяется отдельным условным джобом — см. [CI](#ci) и [Сборка с реальным WebRTC](#сборка-с-реальным-webrtc).

Машина разработки, на которой делался порт, — Windows (локальный Swift for Windows неработоспособен,
WSL2 недоступен), поэтому вся проверка идёт через CI. **На реальном Apple TV порт не запускался** —
не проверены живая авторизация, заказ сессии, видео и звук (см. [Что работает, а что — нет](#что-работает-а-что--нет)).

## Архитектура

SwiftPM-пакет `FogPlay` из трёх слоёв:

| Слой | Что внутри | Зависимости | Где компилируется |
|---|---|---|---|
| **`FogPlayCore`** | Весь протокол: STOMP-кадры и парсер, сообщения сигналинга, SDP-мунгнг, wire-форматы ввода, стейт-машина сессии `RemotePlaySession`, модели и клиент REST API | только `Foundation` | везде, включая Linux (CI) |
| **`FogPlayNet`** | Транспорт: `URLSessionTransport`, `AuthStore` (Keychain), `StompWebSocketClient` (WebSocket + heartbeat'ы) | `FogPlayCore` + Apple-платформы | tvOS/iOS/macOS |
| **`tvos-app`** | SwiftUI-приложение: логин, каталог, экран стрима, ввод с GCController, WebRTC-адаптер | `FogPlayCore` + `FogPlayNet` + SwiftUI | tvOS 17+ |

Ключевое решение: **вся логика протокола изолирована от платформы** (`FogPlayCore` не знает
ни о URLSession, ни о WebRTC, ни о UIKit). Поэтому:

* тесты ядра гоняются на Linux- и macOS-раннере без сети и без симулятора;
* WebRTC подключается опционально — без него приложение собирается и работает (сигналинг
  виден в логах, медиа-путь выключен заглушкой);
* транспорт сигналинга подменяется фейком в тестах, что позволяет проверять **точные байты**
  кадров и порядок сообщений хендшейка.

### Карта файлов

```
Package.swift                      три таргета: FogPlayCore, FogPlayNet, FogPlayCoreTests
Sources/FogPlayCore/
  JSON.swift                       упорядоченный JSON (сериализатор + парсер); Double как в Java ("0.0")
  Signaling/StompFrame.swift       кадр, кодек, инкрементальный парсер + heartbeat'ы
  Signaling/SignalingMessages.swift init_webrtc / enabled / answer / ice_candidate, разбор init / offer / candidate / connection_info
  Media/SDPMunging.swift           preferCodec (H265 → m=video, ISAC → m=audio), stripExtmap(5)
  Input/GamepadWire.swift          18 кнопок + 4 оси + триггеры, wire-формат gamepad
  Input/InputMessages.swift        keydown/keyup, mouse*, unicode_input (base64 UTF-16LE), разбор ping/stats/...
  Input/KeyCodes.swift             DOM-коды клавиш, KeyPress.from(character:)
  Session/SessionChannels.swift    протоколы StompChannel / RTCClient (точки подмены в тестах)
  Session/RemotePlaySession.swift  стейт-машина полного хендшейка
  API/Models.swift, Endpoint.swift, APIClient.swift   REST API + Authorization: Basic
Sources/FogPlayNet/
  URLSessionTransport.swift        HTTP-транспорт
  AuthStore.swift                  Keychain: токен, deviceId, appId "tvos:…", deviceName
  StompWebSocketClient.swift       URLSessionWebSocketTask + StompFrameParser + heartbeats
Tests/FogPlayCoreTests/            7 файлов: JSON, STOMP, сигналинг, SDP, ввод, хендшейк (фейки), API
tvos-app/
  project.yml                      XcodeGen: tvOS 17, локальный пакет FogPlay
  FogPlayTV/App/                   @main, RootView, SessionController (авторизация/каталог/сессия/ввод)
  FogPlayTV/Views/                 LoginView, CatalogView, StreamView
  FogPlayTV/Playback/              WebRTCClient (#if canImport(WebRTC)), StubRTCClient, VideoSurface
  FogPlayTV/Input/                 GameControllerInput (GCController → wire-сообщения gamepad)
  FogPlayTV/tools/webrtc-spec.py   генератор project.webrtc.yml (вариант со фреймворком)
.github/workflows/ci.yml           swift test (macOS + Linux) + сборка tvOS-приложения
docs/PROTOCOL.md                   спецификация протокола (результат RE)
```

## Протокол в двух словах

1. `POST /api/login/mts-phone/` → сервер отвечает `{"form":"otp"}`;
2. `POST /api/login/mts-otp/` → `{"success":true,"token":"…"}`;
   токен уходит в каждый запрос как `Authorization: Basic base64(token)`;
3. `GET /api/content/games/` — каталог; `GET /api/content/computer/` — компьютеры;
4. `POST /api/order/create/?computerId=…&tariffId=…&app=tvos:…&gameId=…` → `{"url":"<sessionId>"}`;
5. `wss://remoteplay.mts.ru/ws/` — STOMP 1.2: `CONNECT` (только `accept-version:1.1,1.2`
   и `heart-beat:30000,30000`) → `SUBSCRIBE /topic/{clientHash}/client` → `enabled`;
6. сервер присылает `init` (ICE-серверы) → клиент шлёт `init_webrtc`
   (`iceTransportPolicy: "all"|"relay"`, `limit_fps:60`, `gamepad`/`isPS` если заданы);
7. сервер присылает `offer` → клиент создаёт answer, мангит SDP (H265 вперёд, вырезает
   `a=extmap:5`), шлёт `answer` (base64) и `ice_candidate` (без `sdpMLineIndex`);
8. сервер открывает data channel: `ping`↔`pong` + сообщения ввода (`gamepad`, `keydown`, …).

## Сборка и тесты

### Ядро (тесты)

```bash
cd fogplay_tvos
swift test            # macOS / Linux: FogPlayCore + 7 файлов тестов
```

Тесты проверяют не «в общем виде», а **точные wire-форматы**: байты STOMP-кадров, порядок
полей JSON, мангнг SDP, base64-обёртки `answer`/`ice_candidate`, полную последовательность
сообщений хендшейка (фейковый STOMP-канал + фейковый RTC), URL'ы и query-порядок API,
заголовок `Authorization`.

### tvOS-приложение

```bash
cd fogplay_tvos/tvos-app
xcodegen generate                 # создаст FogPlayTV.xcodeproj
xcodebuild -project FogPlayTV.xcodeproj -scheme FogPlayTV \
  -destination 'generic/platform=tvOS' \
  -configuration Debug \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  clean build
```

Или открой `FogPlayTV.xcodeproj` в Xcode и запусти на tvOS Simulator / устройстве
(таргет — tvOS 17.0).

## Сборка с реальным WebRTC

Без фреймворка приложение собирается с заглушкой `StubRTCClient`: сигналинг работает
полностью, медиа-путь выключен. Для настоящего стрима:

1. Скачай xcframework с tvOS-слайсами — проверенная сборка
   [`webrtc-sdk/Specs` 150.7871.01](https://github.com/webrtc-sdk/Specs/releases/download/150.7871.01/WebRTC.xcframework.zip)
   (65.9 МБ; внутри `tvos-arm64` + `tvos-arm64-simulator`, модуль называется `WebRTC`,
   `MinimumOSVersion 17.0`, в заголовках есть H.265 — `RTCVideoEncoderH265.h`,
   `RTCVideoDecoderH265.h`, — тот кодек, который сервер MTS предпочитает в offer):

   ```bash
   cd tvos-app
   mkdir -p Frameworks
   curl -fL -o Frameworks/WebRTC.xcframework.zip \
     https://github.com/webrtc-sdk/Specs/releases/download/150.7871.01/WebRTC.xcframework.zip
   unzip -q Frameworks/WebRTC.xcframework.zip -d Frameworks
   rm Frameworks/WebRTC.xcframework.zip
   ```

2. Сгенерируй вариант проекта **с** фреймворком (базовая `project.yml` намеренно
   остаётся без него — чтобы сборка заглушкой работала всегда):

   ```bash
   python3 tools/webrtc-spec.py            # пишет project.webrtc.yml
   xcodegen generate --spec project.webrtc.yml
   ```

3. Собери:

   ```bash
   xcodebuild -project FogPlayTV.xcodeproj -scheme FogPlayTV \
     -destination 'generic/platform=tvOS' \
     CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
     clean build
   ```

`RootView`/`FogPlayTVApp` выбирают `WebRTCClient()` вместо заглушки автоматически
(условие `#if canImport(WebRTC)`), поэтому при подключённом фреймворке медиа-путь
включается сам. Сигнатуры делегатов в `WebRTCClient.swift` сверены с ObjC-заголовками
именно этой сборки; при смене версии фреймворка могут потребоваться правки
(clang-импортёр убирает «лишние» слова из селекторов: `didChangeIceConnectionState:`
приходит как `peerConnection(_:didChange:)`).

Альтернатива — своя сборка из исходников: `webrtc-sdk/webrtc-build`
(`is_arch_specific=true` + `target_os="tvos"` в `gn gen`).

## Что работает, а что — нет

**Работает (по коду Android-клиента, порт 1:1):**
* авторизация phone → OTP → token в Keychain;
* каталог игр, выбор компьютера, создание сессии;
* STOMP-сигналинг, полный хендшейк до `answer`/`ice_candidate`;
* wire-форматы ввода: геймпад (18 кнопок, 4 оси, триггеры), клавиатура, мышь, текст;
* SDP-мунгнг ответа (H265 вперёд, `stripExtmap(5)`);
* ping/pong по data channel.

**Не реализовано / требует доработки:**
* оплата (Tinkoff QR / подписка) — в порте нет;
* капча (`mts-captcha/`) — сервер может её запросить, порт её не показывает;
* экранная клавиатура tvOS как источник `unicode_input` — только текстовое поле;
* кнопка `touchpad` (индекс 17): GameController не отдаёт клик тачпада Siri Remote
  и DualSense, поэтому в маппинге её нет;
* реальное видео/звуко — требует подключённого WebRTC;
* переподключение при обрыве сигналинга (Android делает реконнект с generation-счётчиком
  в `xe/j0.java`) — не портировано.

**Открытые вопросы (проверяются только на живом сервере):**
* поддержка H.265 в offer сервера для tvOS-клиента (fallback на H.264 не настроен
  автоматически — `preferredVideoCodec` задаётся в `SessionController`);
* точный смысл поля `url` из `/api/order/create/` как session id;
* срок жизни TURN-креденшелов из сообщения `init`;
* поведение сервера при `appId = "tvos:ru.mts.fogplay"` вместо `"android:ru.mts.fogplay"`.

## CI

`.github/workflows/ci.yml` (репозиторий `Pomkogai/fogplay-tvos`, все джобы зелёные):

| Джоб | Что проверяет | Когда |
|---|---|---|
| `swift test (macOS)` | 68 тестов ядра | каждый push |
| `swift test (Linux)` | те же тесты другим компилятором | каждый push |
| `Build tvOS app` | сборка приложения с заглушкой | каждый push |
| `Build tvOS app (real WebRTC)` | компиляция настоящего `WebRTCClient.swift` с xcframework | `workflow_dispatch` либо при изменении адаптера / спеки / CI |

Джоб с реальным WebRTC условный намеренно: macOS-минуты на приватном репозитории
ограничены (2000/мес, macOS считается ×10), а джоб тянет 66 МБ фреймворка. Запустить
вручную: **Actions → CI → Run workflow**.

## Юридическое предупреждение

Порт сделан в исследовательских целях по собственноручно распакованному APK.
Использование клиента FogPlay регулируется пользовательским соглашением МТС;
перед реальным использованием убедитесь, что это не нарушает условия сервиса.