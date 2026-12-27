import sys,subprocess,numpy as np,onnxruntime as ort,cv2,json,re
from PIL import Image,ImageDraw,ImageFont
SS=float(sys.argv[1]) if len(sys.argv)>1 else 0;DUR=float(sys.argv[2]) if len(sys.argv)>2 else 999;OUT=sys.argv[3] if len(sys.argv)>3 else 'v_noaudio.mp4'
CFG=json.load(open('cfg.json'))
W,H,FPS=1080,1920,30;SW,SH=CFG['sw'],CFG['sh'];import os;F=os.path.join(os.path.dirname(os.path.abspath(__file__)),'fonts')+'/'
TOTAL=CFG['dur'];END=0
# ---- fond clair neutre
yy,xx=np.mgrid[0:H,0:W].astype(np.float32)
g=(yy/H)[...,None];top=np.array([56,32,30],np.float32);bot=np.array([30,18,16],np.float32)
bg=top*(1-g)+bot*g
r=np.sqrt(((xx-W/2)/(W*.6))**2+((yy-H*.38)/(H*.45))**2)[...,None];bg=bg+np.clip(1-r,0,1)**1.6*np.array([40,22,18],np.float32)
bg=np.clip(bg,0,255).astype(np.uint8)
# ---- sous-titres
al=json.load(open(CFG.get('al','al.json')));cues=[];cur=[]
for k,w in enumerate(al):
    cur.append(w);nxt=al[k+1] if k+1<len(al) else None
    end=nxt is None or len(cur)>=5 or (re.search(r'[.:,?!;]$',w[2]) and len(cur)>=2) or (nxt and nxt[0]-w[1]>0.45)
    if nxt and len(cur)<5 and re.fullmatch(r'[:;?!]',nxt[2]):end=False
    if end:cues.append([cur[0][0],cur[-1][1],' '.join(x[2] for x in cur)]);cur=[]
for i,c in enumerate(cues):
    c[1]=max(c[1],c[0]+1.0)
    if i+1<len(cues):c[1]=min(c[1]+0.25,cues[i+1][0])
fb=ImageFont.truetype(F+'Barlow-800.ttf',60)
def wrap(t,mx=28):
    ws=t.split();L=['']
    for w in ws:
        if len(L[-1])+len(w)+1>mx and L[-1]:L.append(w)
        else:L[-1]=(L[-1]+' '+w).strip()
    if len(L)==2 and len(L[1])<10:L=[t]
    return L
def card(t):
    t=t.replace("'",'’').replace(' :','\u00a0:').replace(' ?','\u00a0?').replace(' !','\u00a0!')
    t=re.sub(r'\s+([:;?!])',lambda m:'\u00a0'+m.group(1),t).rstrip(',');lines=[t];lh=66
    global fb
    fb=ImageFont.truetype(F+'Barlow-800.ttf',58)
    while fb.getlength(t)>960:fb=ImageFont.truetype(F+'Barlow-800.ttf',fb.size-2)
    pw=max(fb.getlength(l) for l in lines)+56;ph=lh*len(lines)+26
    im=Image.new('RGBA',(int(pw),int(ph)));d=ImageDraw.Draw(im)
    d.rounded_rectangle([0,0,pw-1,ph-1],18,fill=(16,17,36,215))
    for k,l in enumerate(lines):d.text((pw/2,13+lh*k+lh/2),l,font=fb,fill=(255,255,255,255),anchor='mm')
    return np.array(im)
CC={}
# ---- titre
def titlecard():
    f1=ImageFont.truetype(F+'BarlowCondensed-800.ttf',30);f2=ImageFont.truetype(F+'BarlowCondensed-800.ttf',58)
    a=CFG['lab'];b,c=CFG['t1'],CFG['t2']
    f2=ImageFont.truetype(F+'BarlowCondensed-800.ttf',58);w=int(max(f2.getlength(b),f2.getlength(c)))+10;im=Image.new('RGBA',(w,200));d=ImageDraw.Draw(im)
    tw=int(f1.getlength(a))+28;d.rounded_rectangle([0,0,tw,44],10,fill=(228,24,24,255));d.text((14,22),a,font=f1,fill='white',anchor='lm')
    d.text((0,58),b,font=f2,fill='white');d.text((0,122),c,font=f2,fill='white');return np.array(im)
TC=titlecard()
def over(fr,rgba,x,y,op=1.0):
    h,w=rgba.shape[:2];x=int(x);y=int(y)
    a=(rgba[:,:,3:4].astype(np.float32)/255)*op;roi=fr[y:y+h,x:x+w]
    roi[:]=(rgba[:,:,2::-1].astype(np.float32)*a+roi*(1-a)).astype(np.uint8)
# ---- détourage
so=ort.SessionOptions();so.intra_op_num_threads=2
s=ort.InferenceSession(os.environ.get('RVM','rvm.onnx'),so,providers=['CPUExecutionProvider'])
rec=[np.zeros([1,1,1,1],np.float32)]*4;dr=np.array([0.4],np.float32)
SC=CFG['sc'];pw,ph=int(SW*SC),int(SH*SC);px,py=(W-pw)//2,H-ph
pre=max(0,SS-1.0)
src=subprocess.Popen(['ffmpeg','-v','error','-ss',str(pre),'-t',str(DUR+SS-pre),'-i',CFG.get('raw','raw.mp4'),'-vf',f'fps=30,scale={SW}:{SH}','-f','rawvideo','-pix_fmt','rgb24','-'],stdout=subprocess.PIPE)
enc=subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','bgr24','-s',f'{W}x{H}','-r','30','-i','-','-c:v','libx264','-preset','veryfast','-crf','20','-pix_fmt','yuv420p',OUT],stdin=subprocess.PIPE)
CX0=max(0,int(-px/SC));CX1=min(SW,int((W-px)/SC)+2)
n=0;last=None
def emit(fr):enc.stdin.write(fr.tobytes())
while True:
    b=src.stdout.read(SW*SH*3)
    if len(b)<SW*SH*3:break
    t=pre+n/FPS;n+=1
    f=np.frombuffer(b,np.uint8).reshape(SH,SW,3)
    x=(f[:,CX0:CX1].astype(np.float32)/255).transpose(2,0,1)[None]
    fgr,pha,*rec=s.run(None,{'src':x,'r1i':rec[0],'r2i':rec[1],'r3i':rec[2],'r4i':rec[3],'downsample_ratio':dr})
    if t<SS-1e-6:continue
    fg=(np.clip(fgr[0].transpose(1,2,0),0,1)*255).astype(np.uint8)[:,:,::-1]
    a=np.clip((pha[0,0]-0.10)/0.80,0,1);a=cv2.GaussianBlur(a,(0,0),1.2)
    # partie visible (recadrage portrait centré)
    cx0=CX0;cx1=CX1  # détourage fait seulement sur la zone visible (plus rapide)
    ow=int((cx1-cx0)*SC);fg=cv2.resize(fg,(ow,ph),interpolation=cv2.INTER_CUBIC);a=cv2.resize(a,(ow,ph),interpolation=cv2.INTER_LINEAR)[...,None]
    ox=px+int(cx0*SC);fr=bg.copy();x0=max(0,ox);x1=min(W,ox+ow)
    y0=max(0,py);sy=y0-py;roi=fr[y0:,x0:x1];F_=fg[sy:,x0-ox:x1-ox];A_=a[sy:,x0-ox:x1-ox];roi[:]=(F_*A_+roi*(1-A_)).astype(np.uint8)
    if t<5.2:
        op=min(1,(t-0.4)/0.5) if t<0.9 else (1 if t<4.7 else max(0,(5.2-t)/0.5))
        if t>=0.4:over(fr,TC,60,70,op)
    for i,c in enumerate(cues):
        if c[0]<=t<c[1]:
            if i not in CC:CC[i]=card(c[2])
            im=CC[i];over(fr,im,(W-im.shape[1])/2,CFG['suby']);break
    last=fr;emit(fr)
# ---- fin
if SS+DUR>=TOTAL-0.1 and last is not None:
    f2=ImageFont.truetype(F+'BarlowCondensed-800.ttf',72);im=Image.new('RGBA',(1000,200));d=ImageDraw.Draw(im)
    d.text((500,50),'ON SE RETROUVE',font=f2,fill='white',anchor='mm');d.text((500,140),'DANS LA PROCHAINE VIDÉO',font=f2,fill='white',anchor='mm');T=np.array(im)
    for k in range(int(END*FPS)):
        u=k/(END*FPS);m=min(1,u/0.35)
        fr=(last.astype(np.float32)*(1-m)+bg.astype(np.float32)*m).astype(np.uint8)
        if u>0.25:over(fr,T,(W-1000)/2,H/2-100,min(1,(u-.25)/.3))
        emit(fr)
enc.stdin.close();enc.wait();print('frames',n,'cues',len(cues))
json.dump(cues,open('cues.json','w'),ensure_ascii=False)
