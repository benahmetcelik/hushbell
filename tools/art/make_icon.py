# Hushbell icon: bell + rising dawn arc, peach over indigo. Own work (PIL), CC0.
from PIL import Image, ImageDraw, ImageFilter
import sys
S=1024; K=2; N=S*K
img=Image.new("RGB",(N,N)); px=img.load()
for y in range(N):
    t=y/N
    c=(int(28+60*t*t),int(24+30*t),int(86+20*t))
    if t>0.6:
        u=(t-0.6)/0.4; c=(int(c[0]+(255-c[0])*u*0.55),int(c[1]+(170-c[1])*u*0.55),int(c[2]+(130-c[2])*u*0.4))
    for x in range(N): px[x,y]=c
d=ImageDraw.Draw(img,"RGBA")
s=lambda v:int(v*K)
# sun glow arc rising behind bell
for r,a in [(430,40),(360,60),(290,90)]:
    d.ellipse([s(512-r),s(660-r),s(512+r),s(660+r)],fill=(255,190,140,a))
d.ellipse([s(512-230),s(660-230),s(512+230),s(660+230)],fill=(255,205,160,255))
# bell body
peach=(255,226,200,255); shade=(240,180,150,255)
d.ellipse([s(512-40),s(190),s(512+40),s(270)],fill=peach)
d.pieslice([s(512-210),s(240),s(512+210),s(700)],180,360,fill=peach)
d.polygon([(s(302),s(470)),(s(722),s(470)),(s(800),s(740)),(s(224),s(740))],fill=peach)
d.rounded_rectangle([s(204),s(730),s(820),s(790)],radius=s(30),fill=shade)
d.ellipse([s(512-60),s(780),s(512+60),s(880)],fill=shade)
# rising arc waves (right of bell)
for i,r in enumerate([300,370]):
    d.arc([s(512-r),s(500-r),s(512+r),s(500+r)],300,350,fill=(255,236,215,200-i*60),width=s(26))
    d.arc([s(512-r),s(500-r),s(512+r),s(500+r)],190,240,fill=(255,236,215,200-i*60),width=s(26))
img=img.resize((S,S),Image.LANCZOS); img.save(sys.argv[1])
