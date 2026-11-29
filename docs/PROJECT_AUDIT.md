# PROJECT AUDIT — FogPlay tvOS

> Этап I мастер-плана: полный аудит существующего проекта до любого изменения кода.
> Все факты ниже получены из исходного кода репозитория (коммит `e606228`),
> конфигураций, тестов и истории сборок. Предположения помечены явно.

---

## 1. Описание приложения

**FogPlay tvOS** — клиент облачного игрового сервиса МТС FogPlay для Apple TV.
Порт одноимённого Android TV-приложения (`ru.mts.fogplay_tv`, APK разобран в
`fogplay_re/jadx_out` — использовался как источник структур экранов и строк).

**Назначение:** подобрать игру, выбрать сервер (ПК), арендовать его на час,
получить видеопоток с удалённой машины по WebRTC и управлять игрой с пульта.

**Целевой пользователь:** владелец Apple TV в гостиной, управление только
Siri Remote/геймпадом, дистанция ~3 м.

**Платформа:** tvOS 17.0+, сборка на SDK Xcode 26 (tvOS 26.5), arm64.
Экран 1920×1080 pt (4K — те же pt).

---

## 2. Структура проекта

```
fogplay_tvos/                          # корень SPM-пакета + приложение
├── Package.swift                      # продукты FogPlayCore, FogPlayNet
├── README.md                          # 351 строка: протокол, ограничения
├── HANDOFF.md                         # бриф на переписывание (создан ранее)
├── docs/
│   ├── PROTOCOL.md                    # 172 строки: ручки API, STOMP, WebRTC
│   └── ...                            # этот документ и далее по этапам
├── Sources/
│   ├── FogPlayCore/                   # 12 файлов, ~2 800 строк — протокол
│   │   ├── JSON.swift                 # 361: парсер + coercion чисел-строками
│   │   ├── API/                       # APIClient (269), Endpoint (244), Models (552)
│   │   ├── Session/                   # RemotePlaySession (422), SessionChannels (121)
│   │   ├── Signaling/                 # SignalingMessages (282), StompFrame (234)
│   │   ├── Input/                     # GamepadWire (147), InputMessages (178), KeyCodes (160)
│   │   ├── Media/SDPMunging.swift     # 108
│   │   ├── Logging/AppLogger.swift    # 201
│   │   └── Extensions/Error+Session.swift # 19
│   └── FogPlayNet/                    # 4 файла
│       ├── AuthStore.swift            # 146: токен + deviceId в Keychain
│       ├── StompWebSocketClient.swift # 287
│       ├── URLSessionTransport.swift  # 30
│       └── LogServer/LogHTTPServer.swift # 324: журнал в браузере на /log
├── Tests/FogPlayCoreTests/            # 10 файлов, 1 539 строк, 111 тестов
├── tvos-app/
│   ├── project.yml                    # XcodeGen: FogPlayTV + FogPlayTVUITests
│   ├── FogPlayTV/
│   │   ├── App/                       # FogPlayTVApp (66), SessionController (1105!),
│   │   │                              # SessionController+Shared (18), CrashReporter (341)
│   │   ├── Design/                    # TVDesign (97), GlassStyles (72), AppBackground (41)
│   │   ├── Views/                     # 9 файлов, 1 405 строк
│   │   ├── Playback/                  # WebRTCClient (481), VideoSurface (41), StubRTCClient (39)
│   │   ├── Input/GameControllerInput.swift # 191
│   │   └── Logging/LogUploader.swift # 162
│   ├── FogPlayTVUITests/              # CatalogNavigationUITests (74)
│   └── tools/                         # verify_ipa, check_endpoint_code,
│                                      # check_design_rules, webrtc-spec
└── .github/workflows/                 # ci.yml (177), ipa.yml (129)
```

### Конфигурация сборки (`tvos-app/project.yml`)

| Параметр | Значение |
|---|---|
| Product | `FogPlayTV`, bundle `ru.mts.fogplay.tvos` |
| Deployment target | tvOS 17.0 |
| Swift | 5.9, strict concurrency: minimal |
| `SUPPORTED_PLATFORMS` | `appletvos appletvsimulator` |
| `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` | 5.4 / 24 |
| Info.plist | генерируется; ключи `NSLocalNetworkUsageDescription`, `NSMicrophoneUsageDescription` |
| Зависимости | SPM-пакет `FogPlay` (FogPlayCore + FogPlayNet), GoogleWebRTC xcframework |
| Scheme'ы | `FogPlayTV` (приложение), `FogPlayTVTests` (UI-тесты) — заданы явно |
| Тест-таргет | `bundle.ui-testing`, `TEST_TARGET_NAME: FogPlayTV` |

**Важно:** схемы заданы явно — при наличии секции `schemes:` XcodeGen
отключает автогенерацию, поэтому схема приложения описана вручную.
`SUPPORTED_PLATFORMS` обязан включать `appletvsimulator`, иначе у схемы нет
симуляторных destinies и UI-тесты не запускаются.

---

## 3. Архитектура

### 3.1. Слои

```
┌──────────────────────────────────────────────────────────────┐
│ Views (SwiftUI) — 9 файлов, только отображение + вызовы      │
│ SessionController через @EnvironmentObject                   │
├──────────────────────────────────────────────────────────────┤
│ SessionController (1 105 строк) — ЕДИНЫЙ мозг приложения:    │
│  • @Published состояние (фазы, данные, метрики, фильтры)     │
│  • все сетевые вызовы (Task + async/await)                   │
│  • жизненный цикл сессии и стрима                            │
│  • таймеры (пинг, метрики, лог-сервер)                       │
├──────────────────────────────────────────────────────────────┤
│ FogPlayCore — протокол: APIClient, RemotePlaySession,        │
│   STOMP-сигналинг, WebRTC-интерфейс, ввод, логирование       │
├──────────────────────────────────────────────────────────────┤
│ FogPlayNet — AuthStore, StompWebSocketClient, транспорт,    │
│   LogHTTPServer                                              │
└──────────────────────────────────────────────────────────────┘
```

### 3.2. Паттерн

- **MVVM-подобный, но без отдельного VM:** `SessionController` одновременно и
  store, и координатор, и use-case слой. Вьюхи тонкие, читают `@Published`.
- **Состояние приложения — enum `Phase`:** `.login` → `.otp(phone:)` →
  `.catalog` → `.connecting` → `.streaming`. `RootView` переключает корневой
  экран по фазе (см. §4).
- **Навигация:** `NavigationStack` внутри каждой вкладки + `.navigationDestination(item:)`
  ВНУТРИ стека (обязательное условие, см. §6.3).
- **Данные:** только сеть + `UserDefaults` (выбранная вкладка) + Keychain
  (токен, deviceId). Локальной БД нет.

### 3.3. Публичный контракт `SessionController` (сохранять при редизайне)

Состояние (`@Published`):
`phase`, `games`, `libraryGames`, `libraryStatusText`, `phoneNumber`,
`statusText`, `errorText`, `stats`, `isGamepadConnected`, `selectedGame`,
`isBusy`, `sessionState`, `logURL`, `logServerStatus`, `journalUploadStatus`,
`metricsEnabled`, `streamMenuOpen`, `computers`, `activeSessions`,
`savesFilter`, `steamFilter`, `steamGameFilter`, `autoCandidates`,
`streamMetrics`, `videoFill`.

Действия: `submitPhone`, `submitOTP`, `backToPhone`, `logout`, `loadGames`,
`loadLibrary`, `loadComputers(gameId:)`, `loadAutoCandidates(gameId:)`,
`refreshActiveSessions`, `finishActiveSession(hash:)`, `setSavesFilter`,
`setSteamFilter`, `setSteamGameFilter`, `startStream(_:computer:steamAccount:)`,
`startStream(_:auto:steamAccount:)`, `startStream(_ game:)`,
`stopStream`, `closeStreamMenu`, `toggleStreamMenu`, `toggleMetrics`,
`toggleVideoFill`, `attachVideoView(_:)`, `sendCharacter(_:)`,
`sendGamepadState(_:)`, `uploadJournal`, `testLogServer`, `clearError`.

Модели (`FogPlayCore`): `FogplayGame` (id, name, minPrice, description, images,
metacriticScore, gamepad, savesOnline), `FogplayComputer` (id, name, price,
priceWithDiscount, tariffId, cpu, gpu, saveSupport, needSteamAccount,
isCompatibleVersion, pings, bestPing, supportsSaves(gameId:), displayPrice),
`FogplaySession` (hash, computerName), `AutoCandidate` (id, computerId, price,
tariffId), `AutoCandidates` (minPrice/optimum/maxPower),
`ComputerFilter` (.any/.yes/.no + label).

---

## 4. Полная карта экранов

### 4.1. Экран авторизации — `LoginView`

| Параметр | Значение |
|---|---|
| Назначение | Вход по номеру МТС: телефон → SMS-код |
| Открытие | `RootView` при `phase == .login` / `.otp` |
| Компоненты | Логотип-заголовок, подзаголовок, `TextField` телефона / `SecureField` кода, кнопки «Получить код»/«Подтвердить»/«Другой номер», текст ошибки |
| Действия | `submitPhone`, `submitOTP`, `backToPhone` |
| Загрузка | `controller.isBusy` блокирует кнопки |
| Ошибки | `controller.errorText` красным текстом |
| Фокус | `@FocusState field` — стартует на поле ввода, переключается по фазе |
| Переходы | При успешном коде → `.catalog` (RootView подменяет экран) |
| Сохранить | Вся логика входа; поля и кнопки |
| Переработать | Вёрстка: собственный `ZStack` с индиго-градиентом (не входит в дизайн-систему), захардкоженные размеры шрифтов (76pt), отсутствие состояний загрузки/пустого ввода |

### 4.2. Главное меню — `MainMenuView` + `TopTabBar`

| Параметр | Значение |
|---|---|
| Назначение | Оболочка приложения: переключение разделов |
| Открытие | `RootView` при `phase == .catalog` |
| Компоненты | Пилюля вкладок (`.ultraThickMaterial` в `Capsule`, 4 пункта, иконка + подпись, выбранный залит `DS.brand`), контент активной вкладки |
| Действия | Переключение вкладки; запоминание выбора в `UserDefaults("mainTab")` |
| Фокус | Кнопки вкладок focusable; `.buttonStyle(.card)` |
| Переходы | 4 вкладки: Игры / Я играл / Компьютеры / Профиль |
| Сохранить | Пилюлю (требование заказчика), память вкладки |
| Переработать | Материал фона пилюли и состояния пунктов — см. Этап III (системные glass-стили кнопок) |

### 4.3. Каталог — `GamesTabView`

| Параметр | Значение |
|---|---|
| Назначение | Сетка всех игр |
| Компоненты | `NavigationStack` → `ScrollView` → `LazyVGrid` 6 колонок (`DS.catalogColumns`), `GameCardView` |
| Действия | Тап по карточке → пуш экрана игры; `loadGames()` при появлении (через RootView) |
| Загрузка | `emptyState` с `ProgressView`-текстом «Загружаем каталог…» |
| Ошибки | `controller.errorText` (не выводится на этом экране — считается недостатком) |
| Пусто | «Каталог пуст», `.focusable(true)` |
| Фокус | Карточки `.buttonStyle(.card)`; заглушка `.focusable(true)` (иначе ScrollView не скроллится) |
| Переходы | Пуш `GameServerView` |
| Сохранить | Сетку, карточки, пуш-навигацию |
| Переработать | Композицию заголовка, отсутствие индикатора загрузки в виде системного `ProgressView`, отсутствие повторной попытки при ошибке |

### 4.4. Библиотека — `LibraryTabView`

Структура идентична каталогу; данные из `libraryGames`, загрузка
`loadLibrary()` в `.onAppear`, статус из `libraryStatusText`.

### 4.5. Экран игры/выбора сервера — `GameServerView` (497 строк)

| Параметр | Значение |
|---|---|
| Назначение | Информация об игре + выбор сервера + старт стрима |
| Открытие | Пуш по тапу на карточку из каталога/библиотеки |
| Компоненты | Заголовок (имя + рейтинг Metacritic + теги сейвов/геймпада + описание до 4 строк), «Настройки» (переключатель «Свой аккаунт Steam» + «Как играть в Steam?»), «Фильтры» (чипы Все/Да/Нет для сейвов и Steam), «Быстрый выбор» (3 полноширинные стеклянные карточки: Лучшая цена / Выбор геймеров / Мощный), «Занятые компьютеры» (если есть), «Серверы: N» (строки: имя, теги, CPU, GPU, пинг, цена) |
| Действия | `loadAutoCandidates`, `loadComputers`, `refreshActiveSessions` на `.onAppear`; `setSavesFilter`/`setSteamFilter`/`setSteamGameFilter` (с перезагрузкой); `startStream(_:computer:)`, `startStream(_:auto:)`; `finishActiveSession`; подтверждение при пинге > 100 мс |
| Загрузка | `ProgressView` в тулбаре при `isBusy`; «нет в наличии» в плитках |
| Ошибки | Нет отдельного состояния ошибки на экране |
| Фокус | Строки серверов и плитки — `.buttonStyle(.card)`; чипы фильтров — bordered/borderedProminent |
| Переходы | Старт стрима → `phase == .connecting` → RootView показывает `StreamView`; назад — Menu |
| Сохранить | Все вызовы API, подтверждение пинга, структуру секций |
| Переработать | Почти всё: заголовок без иерархии, фильтры выглядят техникой, а не продуктом, стекло на плитках вместо системных стилей кнопок, отсутствие состояний ошибки |

### 4.6. Компьютеры (сессии) — `SessionsTabView`

Список активных сессий с кнопкой «Освободить» (`finishActiveSession`),
кнопка «Обновить», пустое состояние, `.focusable(true)` на текстах.

### 4.7. Профиль — `ProfileTabView`

Номер телефона, версия/сборка, адрес журнала, «Выйти из аккаунта» (`logout`),
«Журнал» (шторка `LogJournalView`).

### 4.8. Журнал — `LogJournalView` (модальный, внутри своей NavigationStack)

Хвост журнала (400 записей из кольца 3000), фильтр «Только проблемы»,
«Выгрузить журнал» (`uploadJournal`), «Проверить сервер» (`testLogServer`),
«Обновить», автообновление по таймеру 2 с, кнопка «Назад».

### 4.9. Стрим — `StreamView`

Полноэкранное `VideoSurface` (`UIViewRepresentable` над `RTCMTLVideoView`),
оверлей метрик (пинг/FPS/дропы/разрешение) на стекле `.clear` с затемнением
35 %, меню сессии по кнопке «Назад» (метрики / масштаб / выход), фокус на
первый пункт при открытии.

### 4.10. Скрытые/системные экраны

- `RootView.onExitCommand` → `toggleStreamMenu()` (только в фазах стрима).
- `CrashReporter` — перехват крашей, следующий запуск показывает причину.
- `LogHTTPServer` — журнал в браузере по фиксированному адресу.

---

## 5. Основные пользовательские сценарии

1. **Холодный старт:** запуск → `CrashReporter.install()` → `LoginView`
   (или сразу каталог, если токен жив) → `submitPhone` → `.otp` →
   `submitOTP` → `.catalog` → `loadGames` (пагинация до 20 страниц по 60).
2. **Выбор игры и сервера:** каталог → тап по карточке → пуш `GameServerView`
   → `loadAutoCandidates` + `loadComputers` → выбор плитки быстрого выбора
   или строки сервера → `startStream`.
3. **Старт сессии:** `createOrder` → `order/status` (поллинг, получение
   `hash`) → `connectSignaling` (STOMP + WebRTC) → `.connecting` →
   `.streaming` → видео. Повторное использование активной сессии вместо
   нового платного заказа.
4. **Управление стримом:** Menu/Назад → меню сессии (метрики, масштаб, выход)
   → `stopStream` → `.catalog`.
5. **Освобождение:** вкладка «Компьютеры» → «Освободить» →
   `finishActiveSession(hash:)`.
6. **Диагностика:** «Профиль» → «Журнал» → чтение/выгрузка; либо браузер по
   адресу `logURL` (`/log`).

---

## 6. Анализ технического состояния

### 6.1. Сильные стороны

- Протоколный слой (`FogPlayCore`/`FogPlayNet`) работает и покрыт 111 тестами,
  включая парсинг живых ответов сервера (`ModelParsingTests`).
- Чёткое разделение: UI не знает об API, все вызовы через `SessionController`.
- CI из 5 jobs + IPA + два верификатора + UI-тест в симуляторе со скриншотом
  и дампом дерева доступности — это позволяет проверять вёрстку без устройства.

### 6.2. Проблемы (с указанием файлов)

| # | Проблема | Файл | Влияние |
|---|---|---|---|
| P1 | `SessionController` — 1 105 строк: store + координатор + сеть + таймеры + сессия + стрим | `App/SessionController.swift` | Бог-объект; сложно тестировать и менять |
| P2 | Две параллельные структуры метрик: `StreamStats` (fps/preset/resolution/encodeFull/gpuUsage) и `StreamMetrics` (ping/fps/frameDrops/resolution) | `App/SessionController.swift` | Дубль ответственности, путаница |
| P3 | `Design/` не покрывает все экраны: `LoginView` и `LogJournalView` используют захардкоженные размеры шрифтов и свои фоны | `Views/LoginView.swift:38`, `Views/LogJournalView.swift:94` | Экран входа и журнал выпадают из дизайн-системы |
| P4 | Нет общего компонента «состояние загрузки/ошибки/пусто» — каждый экран изобретает своё | все `Views/*` | Несогласованность (нарушение п. 1.3 мастер-плана) |
| P5 | Нет экрана ошибок каталога/библиотеки: `errorText` не показывается | `Views/GamesTabView.swift`, `LibraryTabView.swift` | Пользователь не понимает, почему пусто |
| P6 | `LoginView` не использует `DS` и имеет собственный `ZStack` с индиго-градиентом | `Views/LoginView.swift:27-33` | Визуальный разрыв с остальным приложением |
| P7 | Ручной `.ultraThickMaterial` в `Capsule` для пилюли вкладок + ручная подсветка выбранного пункта | `Views/MainMenuView.swift:100-111` | Противоречит рекомендации Apple «reduce custom backgrounds in navigation» |
| P8 | Ручное стекло (`glassPanel`) на плитках быстрого выбора | `Views/GameServerView.swift` | Apple рекомендует системные `.glass`/`.glassProminent` button styles |
| P9 | `DS.focusScale`/`FocusScale`/`focusScale(_:)` объявлены, но нигде не применяются (система даёт фокус через `.card`) | `Design/TVDesign.swift:77-96` | Мёртвый код |
| P10 | Нет Bottom-sheet/Top-shelf, нет поиска игр (в Android TV есть `GamesSearchFragment`) | — | Функциональный пробел относительно оригинала |
| P11 | `LogJournalView` рисует 400 строк в `LazyVStack` без ограничения по фокус-целям; в комментарии зафиксирован риск фокус-движка | `Views/LogJournalView.swift:12-13` | Потенциальная деградация фокуса |
| P12 | Шрифты: часть экранов на `Font.*` из `DS`, часть — системные дефолты и хардкод | все | Несогласованная типографика |

### 6.3. Исторические баги (уже исправлены, но явля themselves граблями)

1. **UIKit-хостинг меню** (`UITabBarController` + `UIHostingController`) — размер
   берётся из `preferredContentSize`, поэтому меню рисовалось прямоугольником
   по центру («чёрный прямоугольник в рамке») и ломался пуш. **Не использовать.**
2. **`ZStack` с фоном** — `ZStack` принимает размер union детей; фон с кругами
   900×900/1400×1400 раздувал стек, контент центрировался и уезжал за верхний
   край (пилюля была на y = −129). **Фон — только `.background {}` на Shape.**
3. **`.navigationDestination(item:)` вне `NavigationStack`** — на tvOS не
   срабатывает. **Только внутри стека.**
4. **`.buttonStyle(cond ? .a : .b)`** — не компилируется (тип не выводится),
   нужен `Group`.
5. **`.frame(height:)` меньше двух строк** — SwiftUI режет текст до одной
   строки с многоточием.
6. **JSON:** числа приходят строками (`"35"`), `service_fee` — числом; в
   ping-карте `32767` = мёртвый сервер. Уже нормализовано в `JSON.swift`.

---

## 7. Ограничения проекта

1. **Нет локального Xcode** — сборка и любой визуальный контроль только через
   GitHub Actions (macos-26). Скриншот и дамп дерева доступности из симулятора
   получаются артефактом `smoke-catalog-screenshot` и логом UI-теста.
2. **Проверка на устройстве невозможна для исполнителя** — финальная приёмка
   за пользователем.
3. **Микрофон не запрашивать** (требование пользователя) — звук игры
   пожертвован, но `NSMicrophoneUsageDescription` обязан остаться в Info.plist
   (иначе TCC убивает приложение на старте стрима).
4. **Машина пользователя — Windows/PowerShell**, кириллица в командах ломает
   shell — сообщения коммитов только через temp-файл.
5. **tvOS 26 design updates не применяются на Apple TV 4K 1-го поколения и
   старше** (официальные release notes) — тестировать Liquid Glass можно
   только на 2/3-м поколении.
6. **`Speech` framework недоступен в tvOS SDK** — голосовой ввод невозможен.
7. **TLS:** для приложений, слинкованных с iOS/macOS 26, минимальная версия
   TLS по умолчанию стала 1.2 — серверы МТС поддерживают, но при смене
   транспортного кода это нужно учитывать.

---

## 8. Предварительные направления редизайна

1. **Навигация:** оставить 4 раздела, но привести пилюлю вкладок к системной
   material-логике: контейнер остаётся (требование пользователя), а пункты —
   системные `.glass`/`.glassProminent` button styles вместо ручной подсветки.
2. **Дизайн-система:** расширить `DS` до полноценного набора (поверхности,
   состояния, компоненты) и внедрить во все экраны, включая вход и журнал.
3. **Компоненты:** ввести общие `ScreenState` (loading/error/empty),
   `SectionHeader`, `Tag`, `PrimaryAction` — убрать дублирование по экранам.
4. **Карточка игры:** переработать по структуре Android TV (`card_game_tv.xml`):
   постер, имя в 2 строки, мета-блок (сейвы + цена) — с системным фокусом.
5. **Экран игры:** упростить до сайтовой логики — заголовок с рейтингом,
   один понятный блок выбора сервера, фильтры как вторичные элементы.
6. **Архитектура:** выделить из `SessionController` подсистемы (CatalogStore,
   SessionStore, StreamStore, DiagnosticsStore) с общим протоколом состояния.
7. **Состояния:** у каждого экрана явные loading/error/empty с действием
   «повторить».
8. **Liquid Glass:** только через системные API (`.glass`, `.glassProminent`,
   `.glassEffect` под `#available(tvOS 26, *)`) и только для функциональных
   элементов; контент — материалы.

---

## 9. Контрольный список полноты аудита

- [x] Все Swift-файлы приложения и ядра проинвентаризованы (55 файлов)
- [x] Конфигурация сборки и схемы изучены
- [x] Тесты изучены (111 core + 1 UI)
- [x] CI/CD и инструменты верификации изучены
- [x] Карта экранов построена (10 экранов, включая скрытые)
- [x] Пользовательские сценарии описаны (6)
- [x] Технические проблемы перечислены (12)
- [x] Исторические баги зафиксированы (6)
- [x] Ограничения зафиксированы (7)