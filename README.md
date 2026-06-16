# PuzzlePad 🧩

A polished Flutter puzzle-game collection for Android (also runs on iOS & web).
Three classic brain puzzles wrapped in a single progression system with levels,
star ratings, coins, and achievements — all saved locally on the device.

## Games

| Game | Challenge | Levels |
|------|-----------|--------|
| **2048** | Slide & merge tiles to hit an escalating target tile. Grid size and target scale per level (4×4 → 5×5 → tight 3×3). | 8 |
| **Memory Match** | Flip cards and find every pair. The grid grows from 2×2 up to 6×6. | 8 |
| **Sudoku** | Generated puzzles with a guaranteed-unique solution. Difficulty rises as fewer cells are given (45 → 26). Notes, hints, and a mistake limit. | 8 |

## Progression & rewards

- **Levels** — each game has 8 levels; clearing one (≥1 star) unlocks the next.
- **Stars** — 1–3 stars per level based on performance (best tile reached, move
  efficiency, mistakes/hints used).
- **Coins** — earned for clearing/improving levels and unlocking achievements.
  Spent on **Undo** (2048) and **Hints** (Sudoku). Re-clearing a perfected level
  only yields a small token, so coins can't be farmed.
- **Achievements** — 8 unlockables (first win, perfect run, star collector, coin
  hoarder, per-game mastery, and full completion).
- **Persistence** — coins, stars, best scores, and achievements are stored via
  `shared_preferences` and survive app restarts.

## Sound & haptics

- Procedurally generated sound effects (tap, merge, match, error, coin, star,
  win) bundled in `assets/sounds/` — no network needed. Played through a small
  pooled `audioplayers` low-latency player so rapid effects overlap cleanly.
- Matching haptic feedback (selection / light / medium / heavy) on supported
  devices.
- Both sound and haptics can be toggled in **Settings** (gear icon, top-right)
  and the preference persists.

## Architecture

```
lib/
  main.dart                  App entry; wires the PlayerStore via Provider.
  theme.dart                 Colors, gradients, ThemeData.
  models/
    game_meta.dart           Game catalogue (ids, titles, level counts).
    achievement.dart         Achievement definitions + unlock rewards.
  services/
    player_store.dart        ChangeNotifier: coins, stars, achievements,
                             level unlocking, persistence, reward logic.
    sound_service.dart       Pooled SFX playback + haptics, with persisted
                             sound/haptics toggles.
  widgets/
    common.dart              StarRow, CoinPill, GradientScaffold, StatChip.
    level_complete_dialog.dart  Animated end-of-level sheet.
    settings_sheet.dart      Sound/haptics toggles + reset progress.
  screens/
    home_screen.dart         Game grid + coin/star/achievement summary.
    level_select_screen.dart Locked/unlocked level grid with stars.
    achievements_screen.dart Achievement list.
  games/
    game_launcher.dart       Maps (gameId, level) → game screen.
    game_2048.dart           2048 engine + UI.
    memory_match.dart        Memory game + UI.
    sudoku.dart              Sudoku generator/solver + UI.
```

State management is intentionally lightweight: one `PlayerStore`
(`ChangeNotifier`) holds the entire profile and each game records its result
through `recordLevel(...)`, which awards coins, updates stars, and checks
achievements in one place.

## Running

```bash
flutter pub get
flutter run                 # on a connected device/emulator
flutter run -d chrome       # in the browser
```

## Building for Android

```bash
flutter build apk --release            # single universal APK
flutter build appbundle --release      # AAB for Play Store upload
```

The release APK is written to
`build/app/outputs/flutter-apk/app-release.apk`.

> For a Play Store release you'll want to set up a proper signing key
> (`android/key.properties` + `signingConfigs`); the default build uses the
> debug signing config.

## Tests

```bash
flutter test
```
