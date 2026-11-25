# FogPlay для tvOS — порт клиента MTS FogPlay

Порт облачного игрового клиента **MTS FogPlay** (Android APK `ru.mts.fogplay`) на **tvOS**:
SwiftUI-приложение для Apple TV, которое авторизуется по номеру МТС, показывает каталог игр,
создаёт сессию и стримит её по WebRTC, принимая ввод с Siri Remote / геймпада.

Весь протокол восстановлен **реверс-инжинирингом APK** (jadx), а не из живого трафика.
Полная спецификация — [`docs/PROTOCOL.md`](docs/PROTOCOL.md) (REST API, авторизация,
STOMP-сигналинг, WebRTC-конфигурация, форматы ввода, стейт-машина).

## ⚠️ Статус: код не проверен компилятором

**Ни одной сборки и ни одного теста на момент написания README не выполнялось.**
Причина: машина разработки — Windows, а установленный Swift 6.4.3 for Windows неработоспособен
(в тулчейне `6.4.3+Asserts` отсутствует `usr/lib/swift/windows`, в системе нет MS CRT —
ни заголовков `vcruntime.h`/`windows.h`, ни импортных библиотек `ucrt.lib`/`vcruntime.lib`;
WSL2 недоступен — виртуализация выключена).

Поэтому **все ~20 файлов исходников и 7 файлов тестов требуют проверки компилятором**.
Ожидаемо понадобится несколько итераций исправления ошибок компиляции (типы, имена параметров,
сигнатуры делегатов WebRTC). CI-пайплайн для этого подготовлен — см. ниже.

## Архитектура

SwiftPM-пакет `FogPlay` из трёх слоёв:

| Слой | Что внутри | Зависимости | Где компилируется |
|---|---|---|---|
| **`FogPlayCore`** | Весь протокол: STOMP-кадры и парсер, сообщения сигналинга, SDP-мунгнг, wire-форматы ввода, стейт-машина сессии `RemotePlaySession`, модели и клиент REST API | только `Foundation` | везде, включая Linux (CI) |
| **`FogPlayNet`** | Транспорт: `URLSessionTransport`, `AuthStore` (Keychain), `StompWebSocketClient` (WebSocket + heartbeat'ы) | `FogPlayCore` + Apple-платформы | tvOS/iOS/macOS |
| **`tvos-app`** | SwiftUI-приложение: логин, каталог, экран стрима, ввод с GCController, WebRTC-адаптер | `FogPlayCore` + `FogPlayNet` + SwiftUI | tvOS 16+ |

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
  Media/SDPMunging.swift           preferCodec (H265 → в начало m=video), removeCodec (ISAC), stripExtmap(5)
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
  project.yml                      XcodeGen: tvOS 16, локальный пакет FogPlay
  FogPlayTV/App/                   @main, RootView, SessionController (авторизация/каталог/сессия/ввод)
  FogPlayTV/Views/                 LoginView, CatalogView, StreamView
  FogPlayTV/Playback/              WebRTCClient (#if canImport(WebRTC)), StubRTCClient, VideoSurface
  FogPlayTV/Input/                 GameControllerInput (GCController → wire-сообщения gamepad)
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
  -destination 'generic/platform=tvOS Simulator' \
  CODE_SIGNING_ALLOWED=NO clean build
```

Или открой `FogPlayTV.xcodeproj` в Xcode и запусти на tvOS Simulator / устройстве.

## Подключение реального WebRTC

Без фреймворка приложение собирается с заглушкой `StubRTCClient`: сигналинг работает
полностью, медиа-путь выключен. Для настоящего стрима:

1. Получи xcframework GoogleWebRTC (сборка под tvOS, arm64 + arm64-simulator),
   например `WebRTC.xcframework`.
2. Положи его в `tvos-app/Frameworks/WebRTC.xcframework` и добавь в `project.yml`:

   ```yaml
   targets:
     FogPlayTV:
       # ...
       dependencies:
         - framework: Frameworks/WebRTC.xcframework
           embed: true
           codeSignOnCopy: true
   ```

3. Убедись, что `tvos-app/FogPlayTV/Playback/WebRTCClient.swift` компилируется
   (файл целиком под `#if canImport(WebRTC)`), — при другой версии фреймворка могут
   потребоваться правки сигнатур делегатов `RTCPeerConnectionDelegate` /
   `RTCDataChannelDelegate` (в файле есть пометка об этом).
4. `RootView` автоматически выберет `WebRTCClient()` вместо заглушки
   (условие `#if canImport(WebRTC)` в `FogPlayTVApp.swift`).

Рекомендуемая сборка WebRTC под tvOS: `is_arch_specific=true` + `target_os="tvos"`
в `gn gen`, с включённым H.265 (OpenH264 заменяется на VideoToolbox-кодек) — сервер
MTS предпочитает H.265 в offer.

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

`.github/workflows/ci.yml`:

* `swift test --parallel` на macOS и на Linux (ядро + тесты — два независимых компилятора);
* сборка tvOS-приложения: `brew install xcodegen` → `xcodegen generate` → `xcodebuild`
  для `generic/platform=tvOS Simulator` без подписи.

## Юридическое предупреждение

Порт сделан в исследовательских целях по собственноручно распакованному APK.
Использование клиента FogPlay регулируется пользовательским соглашением МТС;
перед реальным использованием убедитесь, что это не нарушает условия сервиса.