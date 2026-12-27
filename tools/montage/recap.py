# Écran de fin « À retenir » + « Ton action cette semaine » (1080x1920, fond bleu nuit) : python3 recap.py recap.json -> recap.png
import sys,json,os,numpy as np
from PIL import Image,ImageDraw,ImageFont
R=json.load(open(sys.argv[1]));W,H=1080,1920;F=os.path.join(os.path.dirname(os.path.abspath(__file__)),'fonts')+'/'
yy,xx=np.mgrid[0:H,0:W].astype(np.float32);g=(yy/H)[...,None]
bg=np.array([30,32,56],np.float32)*(1-g)+np.array([16,18,30],np.float32)*g
r=np.sqrt(((xx-W/2)/(W*.6))**2+((yy-H*.38)/(H*.45))**2)[...,None];bg=np.clip(bg+np.clip(1-r,0,1)**1.6*np.array([18,22,40],np.float32),0,255).astype(np.uint8)
im=Image.fromarray(bg);d=ImageDraw.Draw(im)
fl=ImageFont.truetype(F+'BarlowCondensed-800.ttf',34);fp=ImageFont.truetype(F+'Barlow-600.ttf',44);fh=ImageFont.truetype(F+'BarlowCondensed-800.ttf',44)
def wrap(t,f,mx):
    L=['']
    for w in t.split():
        x=(L[-1]+' '+w).strip()
        if f.getlength(x)>mx and L[-1]:L.append(w)
        else:L[-1]=x
    return L
y=240;d.rounded_rectangle([80,y,80+fl.getlength('À RETENIR')+36,y+54],12,fill=(228,24,24));d.text((98,y+27),'À RETENIR',font=fl,fill='white',anchor='lm');y+=96
for p in R['points']:
    d.ellipse([86,y+18,104,y+36],fill=(95,211,243))
    for l in wrap(p,fp,820):d.text((130,y),l,font=fp,fill=(243,243,247));y+=60
    y+=30
y+=40;L=wrap(R['action'],fp,860);h=110+60*len(L)+40
d.rounded_rectangle([60,y,W-60,y+h],28,fill=(40,34,30),outline=(255,176,32),width=4);d.text((100,y+40),'TON ACTION CETTE SEMAINE',font=fh,fill=(255,176,32))
y2=y+110
for l in L:d.text((100,y2),l,font=fp,fill='white');y2+=60
im.save('recap.png')
