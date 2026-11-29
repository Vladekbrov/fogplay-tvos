# FINAL REDESIGN REPORT — Этап IX

> Финальный аудит после редизайна. Сравнение с `docs/PROJECT_AUDIT.md`.
> Релиз: **v6.0** (`c5adb68`), IPA `FogPlayTV-v6.0-unsigned.ipa`,
> SHA256 `63898372A70A276177E815E65F37C2470A687242491B5570958073D3802BE51E`.

---

## 1. Что было переработано

| Область | Было | Стало |
|---|---|---|
| Дизайн-система | `TVDesign.swift` (97 строк), покрывала не все экраны | `Design/Theme.swift` (DS 2.0): поверхности, цвета, типографика (только системные стили), геометрия, движение, формат цены |
| Компоненты | общие компоненты отсутствовали; состояния загрузки/ошибки/пусто изобретались в каждом экране (проблема P4/P5 аудита) | библиотека `Design/Components/`: `ScreenStateView`, `ActionButton`, `SectionHeader`, `Tag`, `FilterChips`, `GameCard`, `AutoPickCard`, `ServerRow`, `TabPill`, модификатор `GlassOrMaterial` |
| Панель вкладок | ручной `.ultraThickMaterial` в `Capsule` + ручная подсветка | `TabPill`: та же закруглённая пилюля (требование пользователя), но материал контейнера — системный (`glassPanel`: Liquid Glass на tvOS 26, ультратолстый материал на 17–25) |
| Кнопки | `.borderedProminent`/`.bordered` + `.frame(maxWidth: .infinity)` | `ActionButton`: системные `.glass`/`.glassProminent` на tvOS 26 (документ Apple: «instead of creating buttons with custom Liquid Glass effects… use the button style APIs»), `buttonSizing(.flexible)` вместо бесконечных фреймов |
| Стекло | ручной `glassPanel` на плитках быстрого выбора | `AutoPickCard` через `GlassOrMaterial` (единая точка: guard `#available(tvOS 26, *)`, фолбэк на материал, Reduce Transparency) |
| Экран входа | собственный `ZStack` с индиго-градиентом, хардкод 76pt, вне дизайн-системы | `AppBackground`, типографика `DS`, `ActionButton`, `ScreenStateView` для ошибки |
| Журнал | хардкод `.callout.monospaced()` | типографика `DS`, моноширинные колонки |
| Фаза подключения | **экрана не было** — пользователь видел старый каталог или чёрный экран | новый `ConnectingOverlay`: статус, прогресс, «Отмена» |
| Фон | плоский `Color.black` | `AppBackground`: чёрно-красный градиент + glow-круги МТС, применяется `.background` (не ZStack — это ломало геометрию) |

## 2. Какие экраны изменены

1. `AuthScreen` (бывший `LoginView`) — полностью.
2. `MainShell` (`MainMenuView`) + `TabPill` — полностью.
3. `CatalogScreen` (`GamesTabView`) — полностью, состояния.
4. `LibraryScreen` (`LibraryTabView`) — полностью, состояния.
5. `GameScreen` (`GameServerView`) — полностью: заголовок с рейтингом, настройки со Steam-переключателем и справкой, быстрый выбор, фильтры чипами, строки серверов с тегами/CPU/GPU/пингом/ценой, занятые компьютеры, подтверждение пинга.
6. `ComputersScreen` (`SessionsTabView`) — полностью.
7. `ProfileScreen` (`ProfileTabView`) — полностью.
8. `JournalScreen` (`LogJournalView`) — типографика и композиция.
9. `StreamScreen` (`StreamView`) — кнопки меню и типографика.
10. `ConnectingOverlay` — новый экран.

Протоколный слой (`Sources/FogPlayCore`, `Sources/FogPlayNet`), `Playback/`,
`Input/`, `Logging/`, `CrashReporter` — **не изменялись** (по плану: Core
покрыт 111 тестами и на нём работает стрим).

## 3. Какие функции сохранены

- Вход по телефону → SMS (`.login` / `.otp`), «Другой номер».
- Каталог с пагинацией, библиотека.
- Авто-подбор (лучшая цена / выбор геймеров / мощный) → `startStream(auto:)`.
- Выбор сервера → `startStream(computer:)` с подтверждением при пинге > 100 мс.
- order/create → STOMP → WebRTC, переиспользование активной сессии.
- Активные сессии с освобождением (`finishActiveSession`).
- Метрики, масштаб видео, меню по кнопке «Назад», выход из сессии.
- Журнал: чтение, фильтр проблем, выгрузка, самопроверка сервера, адрес `/log`.
- Выход из аккаунта, версия/сборка в профиле.
- Память выбранной вкладки между запусками (TAB-06).
- Микрофон не запрашивается; `NSMicrophoneUsageDescription` сохранён (TCC-kill).
- Заглушка каталога для UI-тестов (`-StubCatalog`).

## 4. Архитектурные изменения

- **Выполнено:** дизайн-система и компоненты выделены в `Design/`, экраны
  приведены к единому компонентному составу, удалён мёртвый код
  (`FocusScale`/`focusScale`, дубль `TVDesign.swift`).
- **Выполнено:** `FilterChips` и все компоненты не зависят от `App/` — слой
  Design не знает о домене.
- **Не выполнено (осознанно, сохранено в плане):** разделение
  `SessionController` (1 105 строк) на `Stores/` — шаги M1–M8 плана миграции
  выполнены, разделение store'ов осталось следующим этапом. Причина: риск
  регресса протокола на одном проходе; фасад сохранён, контракт не менялся.
  Зафиксировано в `docs/NEW_ARCHITECTURE.md` §6.

## 5. Какие API Apple использованы

| API | Версия | Где |
|---|---|---|
| `NavigationStack` + `.navigationDestination(item:)` (внутри стека) | 16 | каталог, библиотека |
| `.buttonStyle(.card)` | 15 | карточки, строки серверов, пункты вкладок |
| `AsyncImage` | 15 | обложки |
| `@FocusState` | 15 | вход, меню стрима |
| `Glass`, `.glassEffect(_:in:)`, `GlassEffectContainer` | 26 | `glassPanel`, `GlassGroup`, `GlassOrMaterial` |
| `PrimitiveButtonStyle.glass` / `.glassProminent` | 26 | `ActionButton` |
| `buttonSizing(.flexible)` | 26 | `ActionButton` |
| `buttonBorderShape(.capsule)` | 13+ (в новых приложениях 26) | фолбэки кнопок |
| `.ultraThickMaterial` / `.ultraThinMaterial` | 13+ | контент-слой, фолбэки |
| `accessibilityReduceTransparency` | 13+ | `GlassOrMaterial`, `MediaGlass` |
| `Font.TextStyle` (системная типографика) | 13+ | `DS` |

Все tvOS 26 API — под `#available(tvOS 26, *)` с фолбэками; deployment target
остаётся **tvOS 17.0**.

## 6. Какие официальные материалы изучены

- **tvOS 26 Release Notes** — получены полностью через Apple Documentation
  JSON API (`tvos-release-notes/tvos-26-release-notes.json`).
- **Adopting Liquid Glass** (Technology Overviews) — получен полностью
  (`TechnologyOverviews/adopting-liquid-glass.json`).
- **Apple HIG «Designing for tvOS»** — HTML-страница рендерится через JS,
  JSON-путь отдаёт 404; использовано локальное зеркало HIG (скилл
  `tvos-design`, MIT, `platform-design-skills`) + разделы HIG, на которые
  ссылается полученный документ Liquid Glass. **Прямую страницу HIG получить
  не удалось — зафиксировано честно.**
- Скилл `liquid-glass` (HIG materials + AvdLee + WWDC25 session 323).

Документы: `docs/APPLE_TVOS_RESEARCH.md`.

## 7. Какие тесты выполнены

```
✓ swift test (macOS)  — 111 тестов ядра (FogPlayCore/FogPlayNet)
✓ swift test (Linux)  — те же 111 тестов
✓ UI-тест CatalogNavigationUITests — passed, 0 failures
    Проверяет: тап по карточке открывает экран игры ПУШЕМ (не шторкой):
    навбар с именем игры, секция «Быстрый выбор», карточка «ЛУЧШАЯ ЦЕНА»,
    переключатель «Свой аккаунт Steam».
✓ Дизайн-правила (check_design_rules.py) — OK
✓ verify_ipa.py — ALL CHECKS PASSED
✓ check_endpoint_code.py — ENDPOINT CODE CONFIRMED
```

## 8. Результаты сборки

```
✓ main CI · 46277657570 — все 5 jobs зелёные
    ✓ Build tvOS app (1m3s)      ✓ Design rules (tvOS HIG) (6s)
    ✓ swift test (macOS) (1m0s)  ✓ swift test (Linux) (36s)
    ✓ Simulator smoke (tvOS) (5m5s)
✓ IPA build (macos-26) — green
✓ Релиз v6.0 опубликован, скачивание без логина: HTTP 200, 6 134 196 байт
```

## 9. Результаты визуальной проверки

Проверка выполнена **в симуляторе через CI** (локального Xcode нет):

- **Дерево доступности** (дамп из UI-теста): кнопка вкладки «Игры» на
  `y = 87.6` — панель на экране (до фикса была на `y = -129`, за краем);
  контейнер контента `178 → 1080` — ровно экран; экран игры — пуш-страница
  с навбаром, секциями и фокусом на переключателе Steam.
- **Скриншот каталога** (артефакт `smoke-catalog-screenshot`): пилюля
  вкладок сверху, «Игры» выделен красным МТС, чёрно-красный градиент по
  всему экрану, карточки с обложками, имена в две строки, цена на одной
  строке, значок Metacritic.
- **Найденный и исправленный визуальный дефект:** цена на карточке
  переносилась на две строки («от 35 / ₽/час») — мета-блок переработан,
  проверено повторным скриншотом.

**Не проверено на реальном устройстве** — это возможно только пользователем.

## 10. Какие проблемы остались

1. `SessionController` по-прежнему 1 105 строк (бог-объект) — разделение на
   store'ы запланировано, но не выполнено в этом проходе (§4).
2. Две структуры метрик (`StreamStats` и `StreamMetrics`) — дублирование
   сохранено, чтобы не ломать работающий стрин.
3. В Android TV-версии есть поиск игр (`GamesSearchFragment`) — в порту его
   нет; на tvOS поиск требует экранной клавиатуры (REMOTE-08), поэтому
   вынесен в отдельную задачу.
4. Экран стрима и `ConnectingOverlay` проверены только компиляцией и
   логикой — визуально не засвидетельствованы (нет стабов для фазы стрима).
5. Журнал выводит до 400 строк; при极端ном количестве записей фокус-движок
   может деградировать (риск зафиксирован в коде).

## 11. Какие проверки не удалось выполнить и почему

| Проверка | Причина |
|---|---|
| Запуск на реальном Apple TV | нет доступа к устройству — за пользователем |
| Прямой HTML HIG «Designing for tvOS» | JS-рендеринг; JSON-эндпоинт 404 |
| Локальная сборка/симулятор | на машине пользователя Windows, Xcode нет — все сборки через GitHub Actions |
| Визуальная проверка стрима/подключения | нет стабов сессии в UI-тесте (можно добавить `-StubSession`) |
| Liquid Glass на реальном устройстве | tvOS 26 design updates не работают на Apple TV 4K 1-го поколения и старше (официальный known issue) — на 2/3-м поколении должно работать, проверяет пользователь |

---

## Итог

Редизайн выполнен: новая дизайн-система, библиотека компонентов, все экраны
переработаны, добавлен отсутствующий экран подключения, вся функциональность
сохранена, протокол не тронут. Сборка, тесты, дизайн-правила, UI-тест и
верификаторы IPA зелёные; раскладка подтверждена дампом дерева доступности
и скриншотом из симулятора. Релиз **v6.0** готов к установке на Apple TV.