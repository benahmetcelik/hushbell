# Lullwake: design record (farm/DESIGN_RULES.md, redesign 2026-12-06)

- **System:** Material 3 (`design-packs/systems/material3`). Theme in `lib/theme/app_theme.dart` with FlexColorScheme 8
  (`FlexThemeData.light/dark` + `FlexSubThemesData`). app-core v0.1.5 screens import `package:flutter/material.dart`, so the app
  stays on the SDK Material 3 classes (same route as Rainroom); no Cupertino widgets (the old wheel picker is gone: `showTimePicker`).
- **Theme:** `golden-hour` (app-themes.json), light + dark, Settings > Appearance: Device / Light / Dark.
  Light: primary #A16207 / onPrimary #FFFFFF, secondary #C2410C, surface #FAFAF9, surfaceVariant #E7E5E4, outline #78716C,
  text #1C1917, muted #57534E, success #15803D, warn #B45309, error #B91C1C.
  Dark: primary #FACC15 / onPrimary #0C0A09, secondary #FB923C, surface #1C1917, surfaceVariant #292524, outline #78716C,
  text #F5F5F4, muted #A8A29E, success #4ADE80, warn #FBBF24, error #F87171.
- **Fonts:** Nunito 400/500/600/700 for everything (Material 3 type scale only), Noto Sans Arabic fallback.
- **Icons:** Material Symbols Rounded (`Icons.*_rounded`, same family as app-core), 24 dp in lists/bars. No emoji, no unicode symbols;
  Pro locks are `lock_rounded` chip avatars.
- **Illustration:** Open Doodles (CC0), one picture (`coffee`) for the empty Alarms state, recoloured light/dark.
- **Radius:** 16 for buttons, cards, chips, inputs, tone pads 28; sheets and dialogs 28. **Spacing:** 4/8/12/16/24/32/48, margin 16.
- **Navigation:** NavigationBar Alarms / Settings. Alarms uses `SliverAppBar.large`; alarms are a divided list (no card per row).
- **Buttons:** one FilledButton per screen = the main action: Alarms empty state "Add alarm" (FAB "Add alarm" once alarms exist),
  Editor "Save" (bottom, full width), Ring "Wake up" (bottom; Snooze is tonal above it), Pro sheet "Lullwake Pro · price",
  Reliability "Test alarm in 10 seconds". Red (error) only for the missing-permission warning; Delete is an app-bar icon.
- **Ring screen:** the one hero surface: background moves from `surface` to `primaryContainer` as the volume rises; tone pads are
  identical tonal squares told apart by shape (circle, square, triangle, star) and position, lit pad = primary.
- **Words:** function words: Alarms, Add alarm, Save, Delete, Volume ramp, Repeat tones, Snooze, Wake up, Appearance,
  Restore purchases (TR: Alarmlar, Alarm ekle, Kaydet, Sil, Ses yükselişi, Sesleri tekrarla, Ertele, Uyan, Görünüm).
- **Deviation from the GDD:** the GDD's 4 colour themes (2 Pro) are dropped for one named theme (owner design order); Pro no longer
  lists themes (strings, listings, metadata updated).
- **Audio:** alarm and pad tones are synthesised (the tone is the function itself; no alarm-tone pack exists), see `LICENSES.md`.
- **Icon:** `Store/icon_brief.md` (dark alarm clock + rising-volume badge on the sunrise gradient).
