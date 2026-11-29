# HANDOFF — FogPlay tvOS: что сделано, что сломано, что переписать

> Документ для передачи проекта новому исполнителю. Цель: переписать **весь UI
> с нуля** в стиле iOS, сохранив рабочий протокольный core, и не наступить на
> грабли, на которых уже всё ломалось (см. §6).

---

## 1. Что это за проект

Порт облачного игрового клиента **MTS FogPlay** (Android TV) на **Apple TV (tvOS)**.

- Репозиторий: https://github.com/Vladektwis/fogplay-tvos (публичный)
- Локально: `C:\Users\user\Documents\Default Project\fogplay_tvos`
- Стек: SwiftUI + точечно UIKit, target tvOS 17.0, сборка на SDK Xcode 26 (macos-26)
- Генерация проекта: XcodeGen (`tvos-app/project.yml`), пакеты FogPlayCore/FogPlayNet
- **Локального Xcode нет** — все сборки только через GitHub Actions
- Система сборки на машине пользователя: Windows, PowerShell. **Кириллица в командах PowerShell ломает shell** — сообщения коммитов писать в temp-файл и `git commit -F <file>`.

---

## 2. Архитектура (что есть в репозитории)

```
fogplay_tvos/
├── Sources/
│   ├── FogPlayCore/            # ПРОТОКОЛЬНОЕ ЯДРО — работает, не ломать
│   │   ├── JSON.swift          # парсер + coercion чисел-строками
│   │   ├── API/                # APIClient, Endpoint, Models
│   │   ├── Session/            # RemotePlaySession (STOMP + WebRTC)
│   │   ├── Signaling/          # StompFrame, Client/ServerSignalingMessage
│   │   ├── Input/              # GamepadWire, KeyCodes, InputMessages
│   │   ├── Media/SDPMunging.swift
│   │   └── Logging/AppLogger.swift
│   └── FogPlayNet/
│       ├── AuthStore.swift     # токен, deviceId (Keychain)
│       ├── StompWebSocketClient.swift
│       ├── URLSessionTransport.swift
│       └── LogServer/LogHTTPServer.swift   # журнал в браузере по ФИКСИРОВАННОМУ /log
├── tvos-app/
│   ├── project.yml             # XcodeGen: таргет FogPlayTV + FogPlayTVUITests
│   ├── FogPlayTV/
│   │   ├── App/                # FogPlayTVApp (RootView), SessionController, CrashReporter
│   │   ├── Design/             # TVDesign (DS), GlassStyles, AppBackground
│   │   ├── Views/              # ВСЁ, ЧТО НУЖНО ПЕРЕПИСАТЬ (см. §5)
│   │   ├── Playback/           # WebRTCClient, StubRTCClient, VideoSurface
│   │   ├── Input/GameControllerInput.swift
│   │   └── Logging/LogUploader.swift
│   ├── FogPlayTVUITests/       # UI-тест в симуляторе + дамп дерева доступности
│   └── tools/                  # verify_ipa.py, check_endpoint_code.py, check_design_rules.py
├── Tests/FogPlayCoreTests/     # 111 тестов ядра
└── .github/workflows/          # ci.yml (5 jobs), ipa.yml
```

**Разделение ответственности:** `SessionController` — единственный мозг
(`@Published` состояние + все вызовы API + сессия + стрим). Вьюхи только читают
состояние и вызывают методы контроллера. Это единственное, что стоит сохранить
при переписывании UI.

---

## 3. Что РАБОТАЕТ и проверено (не трогать)

| Что | Статус |
|---|---|
| Протокол: order/create → STOMP → WebRTC стрим | работает |
| Переиспользование активной сессии вместо новой платной | работает |
| Парсинг ответов: snake_case И camelCase, числа-строки (`"35"`, `service_fee: 0`) | работает, 111 тестов |
| Журнал в браузере по фиксированному адресу `/log` | работает |
| Загрузка журнала («Выгрузить журнал» → paste.rs) | работает |
| Crash-Proofing (CrashReporter, ingestPreviousCrash) | работает |
| Микрофон НЕ запрашивается (NSMicrophoneUsageDescription есть, но промпт убран) | работает |
| CI: 5 jobs (design rules, swift test macOS, swift test Linux, tvOS build, simulator smoke) | зелёные |
| IPA-сборка + verify_ipa.py + check_endpoint_code.py | проходят |
| Релизы v5.0 … v5.4 с SHA256 и проверкой HTTP 200 без логина | опубликованы |
| UI-тест: тап по карточке открывает экран игры (пуш, не шторка) | проходит |

---

## 4. Текущее состояние UI (версия 5.4, main @ e606228)

**Что уже сделано и работает:**

1. **Фон** — чёрно-красный градиент + два красных glow-круга от МТС ТВ-версии
   (`Design/AppBackground.swift`, круги 900pt справа сверху и 1400pt слева снизу,
   `#ff0032` с прозрачностью 27%, blur 60/80).
2. **Панель вкладок** — одна закруглённая «пилюля» (`MainMenuView.TopTabBar`):
   `.ultraThickMaterial` в `Capsule`, 4 пункта с иконкой и подписью, выбранный
   залит красным МТС. **Баг «пилюли не видно» найден и починен в 5.4** (см. §6.2).
3. **Каталог** — сетка 6 в ряд, карточки с системным подъёмом (`.buttonStyle(.card)`),
   обложка 16:9, значки сейвов/геймпада, имя в 2 строки, цена «от N ₽/час».
4. **Экран игры** — переписан по структуре сайта: заголовок с рейтингом Metacritic
   и описанием, переключатель «Свой аккаунт Steam» + справка, фильтры чипами,
   три полноширинные карточки «Быстрый выбор», строки серверов с тегами/CPU/GPU/
   пингом/ценой, подтверждение при пинге > 100 мс.
5. **Вкладки** «Компьютеры» (активные сессии + освобождение) и «Профиль»
   (телефон, версия, выход, журнал).
6. **Стрим** — полноэкранное видео, оверлей метрик, меню по кнопке «Назад».

**Чего НЕ хватает (что и просит заказчик переписать):**

- Заказчик считает дизайн неадекватным: *«ты нихуя с дизайном нормально сделать
  не можешь»*, *«перепиши всю срань»*. Нужен **настоящий iOS-стиль**, а не
  полумера SwiftUI-дефолт + красные акценты.
- Экран игры на устройстве не проверен (возможно, всё ещё не так, как на сайте).
- Вход по SMS, стрин, «Компьютеры», «Профиль» на устройстве не проверялись.

---

## 5. Требования заказчика (ТЗ на новый дизайн)

1. **Стиль iOS** — нативные системные компоненты, системные материалы, SF-шрифты,
   стандартное фокусное поведение tvOS. Не «самопал», а как native-приложение Apple.
2. **Меню на весь экран 1920×1080** — никаких «чёрных прямоугольников в рамке».
3. **Сверху закруглённая ПИЛЮЛЯ** с пунктами (Игры / Я играл / Компьютеры / Профиль),
   а не отдельные кнопки с разделителями.
4. **Фон — градиент чёрно-красный** как в МТС ТВ-версии (уже есть в AppBackground).
5. **Карточки не обрезаются**: 6 в ряд, имя в 2 строки (не многоточие),
   системный подъём на фокусе.
6. **Карточка игры открывает экран выбора ПК отдельным полноэкранным разделом**
   (пуш в стек вкладки), **не модальной шторкой**.
7. **Экран игры — по сайту**: заголовок с рейтингом и описанием, переключатель
   Steam, карточки авто-подбора, список серверов с пингом.
8. **Микрофон не запрашивать** (звук игры пожертвован).
9. Журнал в браузере по **фиксированному** адресу `/log`.
10. Репозиторий публичный, сборка через GitHub Actions, каждый релиз — своя версия
    и IPA с версией в имени файла.

---

## 6. ГРАБЛИ — прочитать обязательно перед переписыванием

### 6.1. `UIHostingController` внутри `UITabBarController` = «чёрный прямоугольник»
На tvOS `UIViewControllerRepresentable` берёт размер из `preferredContentSize`
контроллера, а не из доступного места. Поэтому весь UIKit-каркас рисуется
прямоугольником по центру экрана с системным размытым фоном по краям, и та же
hosted-дерево ломает навигацию. **Не использовать UIKit-хостинг для меню.**
Обёртка `FillHostingController` (правка frame в `viewDidLayoutSubviews`) НЕ помогает.

### 6.2. `ZStack` с фоном = контент уезжает за верхний край (баг 5.3–5.4)
`ZStack` принимает размер union своих детей. Фон с кругами 900×900 и 1400×1400
раздувал стек далеко за экран, контент центрировался внутри и уезжал за верхний
край — панель вкладок оказалась на **y = -129**, то есть невидимой.
**Правильно:** фон — модификатор `.background { AppBackground() }`, а сам фон
строить на Shape (`LinearGradient` + `.overlay { Circle()... }`), не на ZStack.
Проверено accessibility-деревом: после фикса кнопка вкладки на y = 87.6,
контент занимает 178→1080 ровно.

### 6.3. `.navigationDestination(item:)` снаружи `NavigationStack` не работает
На tvOS модификатор назначения обязан быть **ВНУТРИ** `NavigationStack`. Снаружи
тап по карточке не открывает ничего (баг, повторявшийся в 4.2, 5.1, 5.2).

### 6.4. `.sheet(item:)` — модальная шторка
Работает, но заказчик отверг: экран игры должен быть **отдельным разделом** (пуш).

### 6.5. JSON живого сервера
Числа приходят строками (`price_with_discount: "35"`, `paymentAmount: "35,00"`),
а `service_fee` — числом там, где ждали строку. `JSON.doubleValue/intValue/stringValue`
уже приводят типы — **не ломать**. В ping-мапе `32767` = мёртвый сервер, не пинг.

### 6.6. TCC-kill на старте стрима
Без `NSMicrophoneUsageDescription` система убивает приложение в момент старта
стрима (аудиомодуль WebRTC всегда record-capable). Ключ в Info.plist должен быть.

### 6.7. Мелочи, на которых уже потеряли итерации
- `.buttonStyle(cond ? .borderedProminent : .bordered)` **не компилируется** — ветвить через `Group`.
- `.frame(height: 64)` при `lineLimit(2)` и headline-шрифте → SwiftUI режет текст до одной строки с «...». Высота блока должна вмещать обе строки (~92pt).
- Дизайн-правило (`tools/check_design_rules.py`) требует: нет `caption2`/`footnote`, нет шрифтов <20pt, spacing сетки == 28, `glassEffect` под `#available(tvOS 26, *)`.
- XcodeGen: UI-тест — `type: bundle.ui-testing`; явная секция `schemes:` **отключает** автогенерацию схем (нужно описать и схему приложения); `SUPPORTED_PLATFORMS` обязан включать `appletvsimulator`, иначе у схемы нет симуляторных destinies.
- tvOS UI-тесты: `XCUIElement.tap()` недоступен, только `XCUIRemote.shared.press(.down/.select, forDuration:)`.

---

## 7. API (как оно работает)

| Ручка | Наwhat |
|---|---|
| `POST /api/auth/phone/` | отправка телефона |
| `POST /api/auth/otp/` | код подтверждения |
| `GET /api/content/games/` | каталог (пагинация) |
| `GET /api/content/library/` | «Я играл» |
| `GET /api/content/computer/` | серверы; параметры `save`, `steamacc`, `hasStoreAccount`, `game_id` |
| `GET /api/content/computer/auto/` | авто-подбор: `minPrice` / `optimum` / `maxPower` |
| `POST /api/order/create/` | → `orderId`, **`url` = session id**, `status` |
| `GET /api/order/status/{id}` | → `hash`, `remainSeconds`, `foundCancel` |
| `GET /api/sessions/` | активные сессии; освобождение `finish-session?hash=` |
| STOMP over WSS + WebRTC | сигналинг и медиа |

Живые ответы сервера сохранены в тестах `Tests/FogPlayCoreTests/ModelParsingTests.swift`.

---

## 8. Как собирать, проверять и выпускать

```bash
# Кириллица в PowerShell ломается — коммит через temp-файл:
"сообщение" | Set-Content "$env:TEMP\opencode\commit_msg.txt" -Encoding UTF8
git add -A; git commit -F "$env:TEMP\opencode\commit_msg.txt"; git push public main

gh run list --repo Vladektwis/fogplay-tvos --limit 2 --json databaseId,name,status
gh run watch <id> --repo Vladektwis/fogplay-tvos --exit-status --interval 15

# IPA
gh run download <ipa-run-id> --repo Vladektwis/fogplay-tvos --name FogPlayTV-unsigned-ipa --dir <dir>
python tvos-app/tools/verify_ipa.py <ipa>
python tvos-app/tools/check_endpoint_code.py <ipa>

# Релиз
gh release create vX.Y <ipa> --repo Vladektwis/fogplay-tvos --title "..." --notes-file <notes>
```

`gh` — только через `C:\Program Files\GitHub CLI\gh.exe`, аккаунт `Vladektwis`.

### Как проверять дизайн БЕЗ устройства (важно!)
CI делает **скриншот каталога из симулятора** (артефакт `smoke-catalog-screenshot`)
и UI-тест печатает **дамп дерева доступности** с координатами всех элементов.
Это даёт увидеть реальную раскладку: координаты показывают, не уехала ли панель
за край (должна быть y ≈ 87), а скриншот — как это выглядит.

---

## 9. История провалов (чтобы не повторять)

| Версия | Что делали | Почему отвергнуто |
|---|---|---|
| v1.x | Чистый SwiftUI, свой топ-таббар | работало, но Android-стиль |
| v2.x | Редизайн + push-навигация | — |
| v3.0 | 1:1 порт Android TV (сайдбар, красное свечение) | «хуйня полная» |
| v4.0–4.2 | Перепись с нуля 3 агентами, нативный UITabBarController | «чёрный прямоугольник в рамке», карточки не открываются |
| v5.0 | Откат на v1.15 | «надо дизайн с 4.2, но с починкой краёв» |
| v5.1 | Дизайн 4.2 + пилюля | «пилюли не видно», карточка не открывается |
| v5.2 | Полноширинная панель + шторка | «не пилюля», карточки режутся, нужен градиент МТС, экран игры отдельным разделом |
| v5.3 | Пилюля + градиент + карточки + пуш | «пилюли не видно», карточки режутся, экран игры не починен |
| v5.4 | **Найдена настоящая причина (ZStack), починена и доказана**; экран игры по структуре сайта | дизайн всё ещё недостаточно iOS |

---

## 10. С чего начать новому исполнителю

1. Прочитать §6 (грабли) и §5 (ТЗ).
2. Взять `tvos-app/FogPlayTV/Views/` и `Design/` — переписать **целиком** в
   iOS-стиле, сохранив контракт с `SessionController` (см. §2).
3. Фон и пилюлю из 5.4 можно взять как есть (они проверены), остальное — переписать.
4. Проверять каждый шаг: `python tvos-app/tools/check_design_rules.py`, затем CI,
   затем **скриншот из артефакта `smoke-catalog-screenshot`** и дамп дерева
   доступности из UI-теста.
5. Выпускать как v5.5+ с IPA, именованным по версии.