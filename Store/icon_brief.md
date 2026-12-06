# Lullwake icon brief (DESIGN_RULES.md section 5, 2026-12-06)

Research: `farm/tools/competitor_icons.py "alarm clock"` and `"gentle wake up alarm"` (App Store US), sheets looked at in scratch.

| Competitor | Icon shows | Colours |
|---|---|---|
| Alarmy | outlined alarm clock with bells, thick ring | red-orange gradient ring on white |
| Alarm Clock HD | neon alarm clock outline | green neon on black |
| Apple Clock | analogue clock face | white, black hands, orange second hand |
| Alarm Clock for Me | digital "7:00" with small weather/alarm glyphs | cyan on navy |
| Alarm Clock: Music & Math | LCD "7:29" in a chrome frame | cyan on black |
| Sleep Cycle | white alarm clock outline with a tick | white on solid orange |
| Wayk | smiling cartoon sun | orange sun on blue |
| Glow Alarm | glowing yellow alarm clock outline | yellow on cream |
| Wonderwake | purple 3D alarm clock in clouds and stars | purple / night |
| PureWake | sun rising over mountains | gold on navy |
| Alarmix | alarm clock with sound-wave bars inside | gold line on charcoal |

Conventions: one alarm clock (bells on top) or a clock face fills the tile; one strong colour on a single-hue ground; gentle-wake
apps lean on sunrise/night imagery (sun, moon, mountains) and purple/navy.

Ours shows what the app does: an alarm clock whose sound rises step by step (the volume ramp). Filled alarm glyph in near-black
#0F172A on the `sunrise` gradient (#FDE047 to #F97316), with a white badge holding rising bars in #C2410C at the lower right.

Variants (`design-packs/tools/make_icon.py`, outputs in `tools/art/icon/`):
- v1 (chosen): sunrise gradient, dark filled `alarm`, white circle badge with `signal_cellular_alt` (rising bars).
- v2: peach gradient, white `alarm`, gold badge with `volume_up`: the white clock blurs into the pale peach at 60 px and sits
  close to Glow Alarm / Sleep Cycle (white or yellow clock on warm ground).
- v3: yellow-to-orange vertical gradient, white `alarm` with a dark `wb_twilight` under it: the sunrise glyph is too small to read
  at 60 px and the whole reads as Sleep Cycle's white-on-orange clock.

Why v1: highest contrast at 60 px on light and dark home screens; no rival uses a dark glyph on a yellow ground; the rising
bars say "gets louder gradually" without text. Differs from every competitor in colour (vs Sleep Cycle orange/white, Glow Alarm
yellow outline) and composition (badge). Checked in the row with `competitor_icons.py ... --ours v1_icon_1024.png`: holds its place.

Command:
`make_icon.py --name v1 --bg sunrise --layer glyph=material-symbols:alarm size=0.62 x=-0.03 y=-0.02 color=#0F172A shadow=0.15
--layer shape=circle size=0.28 x=0.19 y=0.19 color=#ffffff outline=16 outline_color=#F97316 shadow=0.25
--layer glyph=material-symbols:signal_cellular_alt size=0.17 x=0.19 y=0.19 color=#C2410C shadow=0`
