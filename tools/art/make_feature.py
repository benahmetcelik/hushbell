# Hushbell feature graphic 1024x500 from the icon + two real en screenshots. Font: Roboto (Apache-2.0, Flutter material_fonts).
from PIL import Image, ImageDraw, ImageFont
F='/Volumes/MacSSD/Developer/Flutter/bin/cache/artifacts/material_fonts/'
W,H=1024,500
bg=Image.new('RGB',(W,H)); px=bg.load()
for y in range(H):
    for x in range(W):
        t=(x/W*0.5+y/H*0.5)
        px[x,y]=(int(30+150*t*t),int(26+70*t),int(90-10*t))
d=ImageDraw.Draw(bg)
icon=Image.open('Assets/Art/Icon.png').convert('RGB').resize((150,150),Image.LANCZOS)
m=Image.new('L',(150,150),0); ImageDraw.Draw(m).rounded_rectangle([0,0,149,149],34,fill=255)
bg.paste(icon,(60,95),m)
d.text((60,270),'Hushbell',font=ImageFont.truetype(F+'Roboto-Medium.ttf',72),fill=(255,236,215))
d.text((62,360),'A soft alarm with a quick wake task',font=ImageFont.truetype(F+'Roboto-Light.ttf',27),fill=(255,226,200))
def shot(name,x,y,w):
    im=Image.open(f'Store/screenshots/en/{name}.png').convert('RGB')
    h=int(w*1920/1080); im=im.resize((w,h),Image.LANCZOS)
    mk=Image.new('L',(w,h),0); ImageDraw.Draw(mk).rounded_rectangle([0,0,w-1,h-1],22,fill=255)
    sh=Image.new('RGBA',(w+20,h+20),(0,0,0,0)); ImageDraw.Draw(sh).rounded_rectangle([10,14,w+10,h+14],24,fill=(0,0,0,90))
    bg.paste(sh,(x-10,y-10),sh); bg.paste(im,(x,y),mk)
shot('01_alarms',560,70,230)
shot('05_tap_echo',810,150,230)
bg.save('Store/graphics/feature_1024x500.png')
