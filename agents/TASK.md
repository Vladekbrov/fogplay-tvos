# TASK: Redesign the FogPlay tvOS app UI (same task for every model)

You are a Senior tvOS Engineer + tvOS UI/UX Designer. Redesign the ENTIRE
interface layer of an existing tvOS app so it meets Apple's tvOS standards.

## Hard constraints (non-negotiable)

1. Deployment target is **tvOS 17.0**. Any tvOS 26 API must be guarded with
   `#available(tvOS 26, *)` and have a working fallback.
2. You rewrite ONLY the UI layer. You must call the existing
   `SessionController` API exactly as documented in CONTEXT.md. Do not invent
   methods, do not rename anything, do not change the controller.
3. Keep every existing feature: phone/SMS login, catalog, library, game
   server selection with auto-pick, active sessions with release, profile,
   journal, stream with metrics and the Back-button session menu.
4. The app must fill the whole 1920x1080 screen. No framing, no centred
   blocks. NEVER wrap screen content in a `ZStack` with a large background
   view - use `.background { ... }` on the root view instead (a ZStack sizes
   itself to the union of its children and pushes content off screen).
5. `.navigationDestination(item:)` must be placed INSIDE the `NavigationStack`,
   never outside (outside it does not fire on tvOS).
6. No `.buttonStyle(cond ? .a : .b)` ternaries - branch through `Group`.
7. Never convey state by colour alone (icon + text + style as well).
8. Text: system `Font.TextStyle` only, no hardcoded point sizes below 20pt.
   Minimum focus target 250x150pt.
9. Use SYSTEM components wherever possible: `.buttonStyle(.card)` for cards,
   system glass button styles (`.glass`, `.glassProminent`) on tvOS 26,
   standard materials in the content layer. Liquid Glass ONLY for functional
   controls, never for content (cards, lists, backgrounds).
10. Cyrillic UI strings are required (the app is Russian). Write real Russian
    text, never placeholders like "Text 1".

## What "good" means here (evaluation criteria)

- Native tvOS feel: focus-driven navigation, large touch targets, readable at
  10 feet, clear hierarchy, predictable Back behaviour.
- Visual coherence: one design system across ALL screens, including the login
  screen and the journal.
- Explicit states: loading / error with a retry action / empty on every screen.
- Code quality: small focused views, shared components, no duplication.

## Deliverable format (strict)

Output each file in this exact format, nothing else:

=== FILE: FogPlayTV/Views/SomeScreen.swift ===
<complete Swift source>
=== END ===

You will be asked for files in batches. Produce COMPLETE, COMPILING Swift
source - never "// ... rest unchanged" and never pseudo-code.

## Fixed type names (RootView, which you do NOT write, references exactly these)

- `AppBackground` — the background view (in `FogPlayTV/Design/AppBackground.swift`)
- `Theme` — your design token container (in `FogPlayTV/Design/Theme.swift`),
  `enum Theme` or `struct Theme` — your choice of internals
- `AuthScreen()` — no arguments
- `MainShell()` — no arguments
- `CatalogScreen()` — no arguments
- `LibraryScreen()` — no arguments
- `GameScreen(game: FogplayGame)` — one argument
- `ComputersScreen()` — no arguments
- `ProfileScreen()` — no arguments
- `JournalScreen()` — no arguments
- `StreamScreen()` — no arguments
- `ConnectingScreen()` — no arguments

All screens take `@EnvironmentObject private var controller: SessionController`.
Do NOT write or modify anything under `FogPlayTV/App/` — `FogPlayTVApp.swift`
(RootView) and `SessionController` already exist and are off limits.