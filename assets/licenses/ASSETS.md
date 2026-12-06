# Assets

- Alarm tones and the wake-up task's pad tones: synthesised by `tools/gen_audio.py` (pure Python sine/bell synthesis), our own work, CC0.
  Kept under DESIGN_RULES "synthesised audio only where the sound is the mechanic itself": the tone and its volume ramp are what
  the app does, and `game-assets` has no alarm-tone pack (checked Audio/ 2026-12-06: casino, digital, impact, interface, jingles,
  rpg, sci-fi, ui, voiceover, ambience).
- Fonts: Nunito (SIL OFL 1.1, `design-packs/fonts/nunito`, https://github.com/googlefonts/nunito) and Noto Sans Arabic
  (SIL OFL 1.1, `design-packs/fonts/notosansarabic`). License texts in `assets/fonts/OFL-*.txt`, shown in Settings > Open-source licenses.
- UI icons: Material Symbols Rounded via Flutter `Icons.*_rounded` (Apache-2.0, Google).
- Empty-state illustration: Open Doodles "coffee" by Pablo Stanley (CC0 1.0, https://www.opendoodles.com/), recoloured to the
  Golden Hour theme by `tools/art/recolor_doodle.py` (`assets/illustrations/empty_alarms_{light,dark}.png`).
- App icon: `design-packs/tools/make_icon.py` (variant v1, `tools/art/icon/`): Material Symbols `alarm` + `signal_cellular_alt`
  glyphs (Apache-2.0) on the `sunrise` gradient; installed by `tools/art/install_icon.py` into the Android mipmaps, iOS AppIcon
  and `Store/graphics/icon_512.png`.
- Ring sounds hushbell_ring_0..2 (own synthesis) are kept from the resource shrinker by res/raw/keep.xml.
- Store screenshots (en/tr) are rendered from the real widgets by `tools/shots/store_shots_test.dart` (theme, Nunito, Material icons, Open Doodles); feature graphic by `tools/art/make_feature.py` from the icon + those shots. No other external files.
