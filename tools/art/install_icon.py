"""Installs the chosen make_icon.py output (tools/art/icon/v1_*) as launcher icons (Android legacy + adaptive, iOS AppIcon)
and as Assets/Art/Icon.png + Store/graphics/icon_512.png. Run from the repo root."""
import json, os
from PIL import Image

SRC = 'tools/art/icon'
icon = Image.open(f'{SRC}/v1_icon_1024.png').convert('RGB')
fg = Image.open(f'{SRC}/v1_adaptive_foreground.png').convert('RGBA')
bg = Image.open(f'{SRC}/v1_adaptive_background.png').convert('RGB')

icon.resize((512, 512), Image.LANCZOS).save('Store/graphics/icon_512.png')

res = 'android/app/src/main/res'
for d, legacy in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
    folder = f'{res}/mipmap-{d}'
    # legacy icon: rounded-square mask like the stores' launchers
    from PIL import ImageDraw
    m = Image.new('L', (legacy * 4, legacy * 4), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, legacy * 4 - 1, legacy * 4 - 1], radius=legacy * 4 * 0.22, fill=255)
    li = icon.resize((legacy, legacy), Image.LANCZOS).convert('RGBA')
    li.putalpha(m.resize((legacy, legacy), Image.LANCZOS))
    li.save(f'{folder}/ic_launcher.png')
    a = legacy * 108 // 48
    fg.resize((a, a), Image.LANCZOS).save(f'{folder}/ic_launcher_foreground.png')
    bg.resize((a, a), Image.LANCZOS).save(f'{folder}/ic_launcher_background.png')
os.makedirs(f'{res}/mipmap-anydpi-v26', exist_ok=True)
with open(f'{res}/mipmap-anydpi-v26/ic_launcher.xml', 'w') as f:
    f.write('<?xml version="1.0" encoding="utf-8"?>\n<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@mipmap/ic_launcher_background"/>\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
            '    <monochrome android:drawable="@mipmap/ic_launcher_foreground"/>\n</adaptive-icon>\n')

ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for im in json.load(open(f'{ios}/Contents.json'))['images']:
    if 'filename' not in im: continue
    px = round(float(im['size'].split('x')[0]) * int(im['scale'][0]))
    icon.resize((px, px), Image.LANCZOS).save(f"{ios}/{im['filename']}")
print('installed')
