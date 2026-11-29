# CONTEXT: the API contract you must code against

SwiftUI tvOS app. The UI layer talks to ONE object: `SessionController`
(an `ObservableObject`), injected as `@EnvironmentObject`.

## SessionController — published state (read-only from views)

```swift
@Published var phase: Phase                 // .login, .otp(phone:), .catalog, .connecting, .streaming
@Published var games: [FogplayGame]
@Published var libraryGames: [FogplayGame]
@Published var libraryStatusText: String
@Published var phoneNumber: String
@Published var statusText: String
@Published var errorText: String?
@Published var isBusy: Bool
@Published var logURL: String?
@Published var logServerStatus: String
@Published var journalUploadStatus: String
@Published var metricsEnabled: Bool
@Published var streamMenuOpen: Bool
@Published var computers: [FogplayComputer]
@Published var activeSessions: [FogplaySession]
@Published var savesFilter: ComputerFilter      // .any / .yes / .no
@Published var steamFilter: ComputerFilter
@Published var steamGameFilter: ComputerFilter
@Published var autoCandidates: AutoCandidates?
@Published var streamMetrics: StreamMetrics     // .ping, .fps, .frameDrops, .resolution (Int, Int, Int, String)
@Published var videoFill: Bool
var appVersion: String { get }                  // computed
var appBuild: String { get }                    // computed
```

## SessionController — actions you may call

```swift
func submitPhone(_ phone: String)          // phone is "79XXXXXXXXX"
func submitOTP(_ code: String)
func backToPhone()
func logout()
func loadGames()
func loadLibrary()
func loadComputers(gameId: Int)
func loadAutoCandidates(gameId: Int)
func refreshActiveSessions()
func finishActiveSession(hash: String)
func setSavesFilter(_ f: ComputerFilter)
func setSteamFilter(_ f: ComputerFilter)
func setSteamGameFilter(_ f: ComputerFilter)
func startStream(_ game: FogplayGame, computer: FogplayComputer, steamAccount: Bool)
func startStream(_ game: FogplayGame, auto candidate: AutoCandidate, steamAccount: Bool)
func stopStream()
func closeStreamMenu()
func toggleStreamMenu()
func toggleMetrics()
func toggleVideoFill()
func attachVideoView(_ view: UIView)
func uploadJournal()
func testLogServer()

enum ComputerFilter: Int, CaseIterable, Equatable {
    case any, yes, no
    var label: String { get }               // "Все" / "Да" / "Нет"
}
```

## Models (FogPlayCore — already exist, do not redeclare)

```swift
struct FogplayGame: Identifiable, Hashable {
    let id: Int; let name: String; let minPrice: Double?
    let description: String?; let images: [String]
    let metacriticScore: Int?; let gamepad: String?; let savesOnline: String?
    // savesOnline == "1" means the game supports cloud saves
    // gamepad == "1" means the game supports a gamepad
}
struct FogplayComputer: Identifiable {
    let id: Int; let name: String; let price: Double?; let priceWithDiscount: Double?
    let tariffId: Int; let cpu: String?; let gpu: String?; let saveSupport: String?
    let needSteamAccount: Bool; let isCompatibleVersion: Bool
    let pings: [String: Int]
    var bestPing: Int? { get }                    // nil = unknown, 32767 = dead server
    func supportsSaves(gameId: Int) -> Bool
    var displayPrice: Double? { get }             // priceWithDiscount ?? price
}
struct FogplaySession: Identifiable { let hash: String; let computerName: String? }
struct AutoCandidate: Identifiable { let id: Int; let computerId: Int; let price: String?; let tariffId: Int }
struct AutoCandidates { let minPrice: [AutoCandidate]; let optimum: [AutoCandidate]; let maxPower: [AutoCandidate] }
```

## Existing views you may use (already in the project)

- `VideoSurface(fill: Bool) { view in controller.attachVideoView(view) }` — UIViewRepresentable over the WebRTC video view.
- `AppLogger.shared.entries() -> [LogEntry]`, `AppLogger.shared.exportText() -> String`
- `LogEntry { id, time, level (LogLevel: .debug/.info/.warning/.error), category, message }`
- `FogPlayHost.fogplay.baseURL` — for resolving relative image URLs.

## App structure (RootView switches the root by phase)

```swift
switch controller.phase {
case .login, .otp:   AuthScreen()
case .catalog:       MainShell()          // your tab shell with 4 sections
case .connecting:    ConnectingScreen()   // you create this (phase had no screen)
case .streaming:     StreamScreen()
}
```

Sections of the shell: Игры (catalog) / Я играл (library) / Компьютеры (active sessions) / Профиль (profile).
Catalog and Library push a game screen; the game screen must be a PUSHED section of the tab's NavigationStack (not a modal sheet).
The journal is presented as a sheet from Profile.
RootView already installs `.onExitCommand { controller.toggleStreamMenu() }` for the stream menu.

## Brand

MTS FogPlay. Accent colour #ff0032 (MTS red). The Android TV version uses a dark
background with two blurred red glow circles. The user explicitly wants a
black-to-red gradient background. Your call how to use it — but it must be one
coherent system across all screens.

## Apple tvOS rules that apply (summary)

- Focus Engine only: no pointer, no touch. Every interactive element needs a
  visible focus state (scale 1.05-1.1 + shadow), never colour alone.
- Minimum focus target 250x150pt for cards.
- 60pt safe area from screen edges.
- Body text >= 29pt, titles >= 48pt (use Font.TextStyle).
- Tab bar at the TOP, 3-7 items, every item has a text label.
- Menu/Back always goes back. Never trap focus.
- Liquid Glass only for functional controls; content layer uses materials.
- Respect Reduce Transparency and Reduce Motion.
- Row of 5-7 cards preferred over dense grids.