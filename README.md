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
  идёт отдельным workflow — см. [CI](#ci) и [Сборка с реальным WebRTC](#сборка-с-реальным-webrtc);
* из этой сборки **выпущен IPA** — см. [Готовый IPA](#готовый-ipa-и-его-установка).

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
  AuthStore.swift                  Keychain: токен, deviceId, appId "android:ru.mts.fogplay", deviceName
  StompWebSocketClient.swift       URLSessionWebSocketTask + StompFrameParser + heartbeats
Tests/FogPlayCoreTests/            7 файлов: JSON, STOMP, сигналинг, SDP, ввод, хендшейк (фейки), API
tvos-app/
  project.yml                      XcodeGen: tvOS 17, локальный пакет FogPlay
  FogPlayTV/App/                   @main, RootView, SessionController (авторизация/каталог/сессия/ввод)
  FogPlayTV/Views/                 LoginView, CatalogView, StreamView
  FogPlayTV/Playback/              WebRTCClient (#if canImport(WebRTC)), StubRTCClient, VideoSurface
  FogPlayTV/Input/                 GameControllerInput (GCController → wire-сообщения gamepad)
  FogPlayTV/tools/webrtc-spec.py   генератор project.webrtc.yml (вариант со фреймворком)
  FogPlayTV/tools/verify_ipa.py    верификатор IPA: Mach-O, plist, встроенный WebRTC
  FogPlayTV/tools/check_endpoint_code.py  проверка, что фикс протокола попал в бинарник
.github/workflows/ci.yml           swift test (macOS + Linux) + сборка tvOS-приложения
.github/workflows/ipa.yml          сборка с реальным WebRTC + упаковка неподписанного IPA
docs/PROTOCOL.md                   спецификация протокола (результат RE)
```

## Протокол в двух словах

1. `POST /api/login/mts-phone/` → сервер отвечает `{"form":"otp"}`;
2. `POST /api/login/mts-otp/` → `{"success":true,"token":"…"}`;
   токен уходит в каждый запрос как `Authorization: Basic base64(token)`;
3. `GET /api/content/games/` — каталог; `GET /api/content/computer/` — компьютеры;
4. `POST /api/order/create/?computerId=…&tariffId=…&app=android:ru.mts.fogplay&gameId=…` → `{"url":"<sessionId>"}`;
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

## Готовый IPA и его установка

IPA собирается workflow `.github/workflows/ipa.yml` (запускается вручную —
**Actions → IPA → Run workflow** — либо сам по пуше, который трогает
`tvos-app/**`, `Package.swift`, `Sources/**` или сам workflow).

**Скачать:** [релиз v1.0](https://github.com/Pomkogai/fogplay-tvos/releases/tag/v1.0)
→ `FogPlayTV-unsigned.ipa` (5.9 МБ). Прямая ссылка:
`https://github.com/Pomkogai/fogplay-tvos/releases/download/v1.0/FogPlayTV-unsigned.ipa`
(репозиторий приватный — нужно быть залогиненным в GitHub в браузере).
Тот же файл лежит артефактом любого прогона workflow `IPA`, но артефакты
живут 14 дней, релиз — постоянно.

Проверить скачанное (Windows/macOS/Linux, только Python 3, ничего ставить не надо):

```bash
python3 tvos-app/tools/verify_ipa.py FogPlayTV-unsigned.ipa
```

Скрипт проверяет не «архив открылся», а то, от чего зависит установка:
структуру `Payload/*.app`, `MH_MAGIC_64` + `CPU_TYPE_ARM64` + `MH_EXECUTE`,
`LC_BUILD_VERSION platform=tvOS`, `MinimumOSVersion`, `UIDeviceFamily=[3]`,
`rpath @executable_path/Frameworks`, встроенный `WebRTC.framework`
(tvOS-слайс) и то, что в бинарнике есть символы `RTCPeerConnection` —
то есть слинкован настоящий адаптер, а не заглушка. Последний прогон
заканчивается строкой `ALL CHECKS PASSED`.

После правки протокола это проверяет только структуру, но не сам фикс.
Второй скрипт смотрит именно на код: он разбирает манглированные
Swift-символы в бинарнике и подтверждает, что нужная версия функции
скомпилирована (короткие литералы вроде `game_id` грепнуть нельзя —
Swift держит их inline в указателе):

```bash
python3 tvos-app/tools/check_endpoint_code.py FogPlayTV-unsigned.ipa
```

Список обязательных символов лежит в начале файла — его правят под
текущую задачу. Набор меток аргументов (`3app7version6gameId…`)
однозначно доказывает, что в IPA попала именно новая сигнатура.

### Установка на Apple TV

IPA **неподписан** — в CI нет и не может быть сертификатов Apple. Чтобы
поставить на Apple TV, подпишите его на своём Mac'е:

**Через Xcode (проще всего, бесплатный Apple ID):**

1. Подключите Apple TV тем же кабелем, что и для Xcode (или по сети).
2. Xcode → **Window → Devices and Simulators** → выберите Apple TV.
3. В разделе **Installed Apps** нажмите **«+»** → выберите `FogPlayTV-unsigned.ipa`.
4. Xcode сам подпишет вашим личным сертификатом и установит.
5. Бесплатный Apple ID даёт **7 дней** — потом приложение нужно переустановить.

**Через Apple Configurator 2** (из App Store, бесплатно):

1. Добавьте Apple TV в Configurator.
2. Перетащите IPA на устройство — Configurator подпишет и установит.

Платный Apple Developer аккаунт ($99/год) снимает ограничение в 7 дней и
позволяет ставить ad-hoc/distribution сборкой.

### Чего IPA не умеет пока

* оплата (Tinkoff QR / подписка) — в порте нет;
* капча (`mts-captcha/`) — сервер может её запросить, порт её не показывает;
* tvOS-клавиатура как источник `unicode_input` — только текстовое поле;
* кнопка `touchpad` (индекс 17) — GameController не отдаёт клик тачпада;
* реконнект при обрыве сигналинга (Android делает это с generation-счётчиком
  в `xe/j0.java`);
* автоматический fallback H.265 → H.264, если сервер не отдаст H.265 в offer.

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

## CI

Два workflow в репозитории `Pomkogai/fogplay-tvos`, все джобы зелёные.

**`.github/workflows/ci.yml`** — дёшево, каждый push:

| Джоб | Что проверяет | Когда |
|---|---|---|
| `swift test (macOS)` | 68 тестов ядра | каждый push |
| `swift test (Linux)` | те же тесты другим компилятором | каждый push |
| `Build tvOS app` | сборка приложения с заглушкой RTC | каждый push |

**`.github/workflows/ipa.yml`** — сборка с реальным WebRTC и упаковка IPA:

| Шаг | Что делает |
|---|---|
| Download GoogleWebRTC xcframework | тянет `webrtc-sdk/Specs` 150.7871.01 (66 МБ) |
| Generate Xcode project with WebRTC | `webrtc-spec.py` + `xcodegen` |
| Archive for tvOS (unsigned) | `xcodebuild archive`, Release, `CODE_SIGNING_ALLOWED=NO` |
| Package unsigned IPA | `Payload/FogPlayTV.app` → zip |
| Verify IPA contents | исполняемый файл, `Info.plist`, встроенный `WebRTC.framework`, `lipo`/`plutil` |
| Upload IPA | артефакт `FogPlayTV-unsigned-ipa` (14 дней) |

Запуск: **Actions → IPA → Run workflow** либо сам по пуше, который трогает
`tvos-app/**`, `Package.swift`, `Sources/**` или сам `ipa.yml`. Триггер по `paths`,
а не job-level `if: contains(...)` — условие внутри джоба молча уходило в
`skipped` на пушах этого репозитория (`github.event.head_commit` не заполняется),
из-за чего адаптер ни разу не компилировался.

Сборка идёт на `macos-15-intel`, а не на `macos-latest` (arm64): arm64-раннеры
GitHub не выдаются по capacity (джобы висели в очереди 3+ часа и падали с
«not acquired by Runner»), Intel выдаётся за секунды и несёт Xcode 16.4.
На результат это не влияет — `xcodebuild` всё равно собирает `arm64-apple-tvos17.0`,
архитектура хоста только компилирует.

## Юридическое предупреждение

Порт сделан в исследовательских целях по собственноручно распакованному APK.
Использование клиента FogPlay регулируется пользовательским соглашением МТС;
перед реальным использованием убедитесь, что это не нарушает условия сервиса.

---

## Дизайн (tvOS HIG + Liquid Glass)

Дизайн-система — по официальным правилам Apple для tvOS. Правила живут
скиллами в окружении (~/.config/opencode/skills):

* **tvos-design** — 49 правил HIG: FOCUS-01..09 (фокус), REMOTE-01..08
  (Siri Remote), DISTANCE-01..07 (10-foot UI), SHELF, MEDIA, TAB, ACCESS
  + таблица анти-паттернов TV;
* **liquid-glass** — правила Liquid Glass (OS 26+): стекло только для
  функциональных элементов, никогда для контента; на tvOS система сама
  даёт стекло кнопкам при фокусе; всегда `#available(tvOS 26, *)` +
  фолбэк на материалы.

### Токены

`tvos-app/FogPlayTV/Design/DesignSystem.swift`:

| Токен | Значение | Правило |
|---|---|---|
| `Design.safeInset` | 60pt | DISTANCE-06 (безопасная зона TV) |
| `Design.catalogColumns` | 6 | DISTANCE-05 (ряд из 5–7 карточек) |
| `Design.gridSpacing` | 28pt | DISTANCE-05 |
| `Design.radiusCard/radiusPanel` | 20 / 28 | согласованные радиусы |
| `Design.focusScale` | 1.06 | FOCUS-01 (1.05–1.1) |
| `Design.cardMinWidth/Height` | 250x150pt | FOCUS-05 |
| `Design.cardTitle` | .title (28pt) | DISTANCE-01 |
| `Design.screenTitle` | .largeTitle | DISTANCE-01 |

`tvos-app/FogPlayTV/Design/GlassStyles.swift` — `glassPanel`,
`glassPill`, `glassBadge`, `GlassGroup`: Liquid Glass на tvOS 26,
материалы (.ultraThickMaterial) на tvOS 17-18.

### Проверка в облаке

`tvos-app/tools/check_design_rules.py` (job **Design rules** в CI) ловит
greppable-нарушения: типографику ниже 10-foot минимума (DS-01),
захардкоженные размеры < 20pt (DS-02), `glassEffect` без
`#available`-гарда (DS-03), магические отступы сетки (DS-04).

Сборка идёт на `macos-26` (Xcode 26, tvOS 26 SDK) — он нужен для
компиляции Liquid Glass; на старом SDK `Glass` недоступен.
