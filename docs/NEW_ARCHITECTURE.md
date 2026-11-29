# NEW ARCHITECTURE — Этап IV

> Целевая архитектура интерфейсного слоя приложения после редизайна.
> Протоколное ядро (`FogPlayCore`/`FogPlayNet`) не переписывается.

---

## 1. Принцип

Оставить проверенный протокол и разделить бог-объект `SessionController`
(1 105 строк) на хранилища состояния с общим контрактом, а вьюхи построить
на переиспользуемых компонентах дизайн-системы.

**Выбор: «Store per domain» (MVVM без отдельного VM-слоя).**
Обоснование:
- Вьюхи уже тонкие и читают `@Published` — паттерн работает, его не надо ломать.
- Сети/сессия/стрим действительно независимые домены с разным жизненным циклом.
- Полноценный MVVM с VM на каждый экран добавил бы слой без пользы: логики
  форматирования мало, она уезжает в компоненты (`Tag`, `ServerRow`).
- `@Observable` (tvOS 17+, доступен при target 17.0) даст более дешёвое
  отслеживание, но `ObservableObject` + `@EnvironmentObject` уже работает
  везде; миграция делается точечно и только там, где выигрыш измерим
  (крупные списки). **Решение: оставить `ObservableObject`, не расширять
  зависимости.**

## 2. Структура файлов (целевая)

```
tvos-app/FogPlayTV/
├── App/
│   ├── FogPlayTVApp.swift            # @main, RootView (switch по фазе)
│   ├── AppEnvironment.swift          # НОВОЕ: сборка зависимостей (auth, api, rtc)
│   ├── CrashReporter.swift           # без изменений
│   └── Stores/                       # НОВОЕ: разделение SessionController
│       ├── StoreContract.swift       # общий протокол состояния/ошибки
│       ├── AuthStore-UI.swift       # фазы входа, телефон, OTP
│       ├── CatalogStore.swift        # игры, библиотека, статусы
│       ├── SessionStore.swift        # заказ, поллинг, активные сессии
│       ├── StreamStore.swift         # подключение, метрики, меню, остановка
│       └── DiagnosticsStore.swift    # журнал, лог-сервер, выгрузка
├── Design/
│   ├── Theme.swift                   # DS 2.0 (заменяет TVDesign.swift)
│   ├── AppBackground.swift           # Shape-based фон (градиент + glow)
│   ├── GlassStyles.swift             # фолбэки + ActionButton-стили
│   └── Components/                   # НОВОЕ
│       ├── ScreenStateView.swift     # loading/error/empty + retry
│       ├── SectionHeader.swift
│       ├── Tag.swift
│       ├── ActionButton.swift        # glass / glassProminent + фолбэки
│       ├── FilterChips.swift
│       ├── GameCard.swift
│       ├── ServerRow.swift
│       ├── AutoPickCard.swift
│       ├── TabPill.swift
│       └── MetricsPanel.swift
├── Screens/                          # НОВОЕ (переименование Views → Screens)
│   ├── AuthScreen.swift
│   ├── MainShell.swift               # пилюля + разделы
│   ├── CatalogScreen.swift
│   ├── LibraryScreen.swift
│   ├── GameScreen.swift
│   ├── ComputersScreen.swift
│   ├── ProfileScreen.swift
│   ├── JournalScreen.swift
│   ├── StreamScreen.swift
│   └── ConnectingOverlay.swift       # НОВОЕ: фаза .connecting
├── Playback/                         # без изменений (WebRTCClient, VideoSurface)
├── Input/GameControllerInput.swift   # без изменений
└── Logging/LogUploader.swift         # без изменений
```

## 3. Ответственность компонентов

| Компонент | Отвечает за | НЕ отвечает за |
|---|---|---|
| `AppEnvironment` | создание `AuthStore`/`APIClient`/`RTCClient`, внедрение | UI |
| Stores | своё состояние, вызовы API, таймеры, переходы фаз | отображение |
| `RootView` | выбор корневого экрана по фазе, `onExitCommand` | бизнес-логика |
| `MainShell` | пилюля вкладок, память выбора | данные |
| Screens | композиция из компонентов, вызовы store | сеть, форматирование «напрямую» |
| Components | внешний вид, состояния фокуса, доступность | данные и навигацию |

## 4. Состояние и передача данных

- Store'ы внедряются в дерево через `.environmentObject(...)` (как сейчас
  `SessionController.shared`), либо один корневой `AppState`, агрегирующий
  под-store'ы. **Решение: один корневой `AppState` (ObservableObject) с
  подобъектами** — тогда существующие `@EnvironmentObject` вьюхи не ломаются
  и миграция поэтапная: `AppState.auth`, `AppState.catalog`, …
- Ошибки: единый `StoreContract` — `errorText: String?`, `isBusy: Bool`,
  `retry()`; `ScreenStateView` рендерит по нему.
- Навигационные данные (выбранная игра) — `@State` + `.navigationDestination(item:)`
  внутри `NavigationStack` (документированная требования).

## 5. Навигация

```
RootView
 ├── AuthScreen                (фаза .login/.otp)
 ├── MainShell                 (фаза .catalog)
 │    ├── TabPill (4 раздела, выбор в UserDefaults)
 │    ├── CatalogScreen ──push──▶ GameScreen
 │    ├── LibraryScreen ──push──▶ GameScreen
 │    ├── ComputersScreen
 │    └── ProfileScreen ──sheet──▶ JournalScreen
 ├── ConnectingOverlay         (фаза .connecting)   [новый]
 └── StreamScreen              (фаза .streaming)
```

## 6. Стратегия миграции

1. Новые файлы (`Theme`, `Components`, `Stores`) добавляются **рядом** со
   старыми — приложение продолжает собираться на каждом коммите.
2. Экраны переключаются на новые компоненты по одному (порядок — план миграции
   в `REDESIGN_PLAN.md` §7).
3. `SessionController` остаётся фасадом: его методы делегируют store'ам, пока
   все вьюхи не переведены; затем фасад удаляется.
4. `Views/` → `Screens/` — переименование в последнем шаге, чтобы диффы были
   читаемыми.
5. Любой шаг откатывается независимо (git), протокол не затрагивается.

## 7. Стратегия тестирования

- **111 core-тестов** — без изменений (протокол не трогаем).
- **UI-тесты** расширяются: открытие каждой вкладки, пуш экрана игры, возврат
  по `XCUIRemote.shared.press(.menu, …)`, наличие заголовков секций, координаты
  (пилюля в пределах экрана).
- **Стабы** (`-StubCatalog`) остаются механизмом прогона без входа по SMS;
  добавить `-StubServers` для экрана игры и `-StubSession` для вкладки
  «Компьютеры», чтобы UI-тесты покрыли все экраны.
- **Дизайн-правила** (`check_design_rules.py`) — на каждый коммит.

## 8. Совместимость

- Deployment target остаётся **tvOS 17.0**; все tvOS 26 API — под
  `#available(tvOS 26, *)` с фолбэками (рекомендация Apple + known issue про
  Apple TV 4K 1-го поколения).
- Swift 5.9, `SWIFT_STRICT_CONCURRENCY: minimal` — как сейчас.
- Конфигурация XcodeGen не меняется по целям, кроме добавления схемы тестов
  (уже есть) и при необходимости `SUPPORTED_PLATFORMS` (уже включает simulator).