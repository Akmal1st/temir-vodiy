"""Tayyor xarita chizuvchisi: python3 tools/godot-xarita.py korish.png — godot/data/map_qosh_dara.txt ni yozadi.
Koordinatalar ekrandagidek: u — o'ngga, v — pastga (-79..79, markaz 0). Relizda chiqqan xaritani o'zgartirmang."""
import math,random,sys
W=159; c0=79
def rnd(a,b,s): return random.Random((a*73856093)^(b*19349663)^(s*83492791)).random()
def noise(x,y,c,s):
    x/=c;y/=c;i,j=math.floor(x),math.floor(y);f,q=x-i,y-j;f=f*f*(3-2*f);q=q*q*(3-2*q)
    return (rnd(i,j,s)*(1-f)+rnd(i+1,j,s)*f)*(1-q)+(rnd(i,j+1,s)*(1-f)+rnd(i+1,j+1,s)*f)*q
fb=lambda x,y,c,s: noise(x,y,c,s)*.65+noise(x,y,c/2.3,s+1)*.35
UV=lambda x,y:(x-y,x+y-2*c0)
XY=lambda u,v:(round((u+v)/2)+c0,round((v-u)/2)+c0)
ins=lambda x,y: 0<=x<W and 0<=y<W and abs(x-y)<=79 and abs(x+y-2*c0)<=79
ALL=[(x,y) for y in range(W) for x in range(W) if ins(x,y)]
T={p:'.' for p in ALL}; H={p:0 for p in ALL}; ramp=set(); lock=set()
def warp(x,y,k,s): 
    u,v=UV(x,y); return u+(noise(x,y,9,s)-.5)*k,v+(noise(x,y,9,s+7)-.5)*k
def inpoly(p,P):
    u,v=p;r=False
    for i in range(len(P)):
        (a,b),(c,d)=P[i],P[i-1]
        if (b>v)!=(d>v) and u<(c-a)*(v-b)/(d-b)+a: r=not r
    return r
def spline(P,n=10):
    o=[];Q=[P[0]]+P+[P[-1]]
    for i in range(1,len(Q)-2):
        a,b,c,d=Q[i-1:i+3]
        for k in range(n):
            t=k/n;o.append(tuple(.5*((2*b[j])+(-a[j]+c[j])*t+(2*a[j]-5*b[j]+4*c[j]-d[j])*t*t+(-a[j]+3*b[j]-3*c[j]+d[j])*t**3) for j in(0,1)))
    return o+[P[-1]]
def dmap(P,lim):
    out={}
    for u,v in P:
        x0,y0=(u+v)/2+c0,(v-u)/2+c0
        for y in range(int(y0-lim),int(y0+lim)+2):
            for x in range(int(x0-lim),int(x0+lim)+2):
                d=math.hypot(x-x0,y-y0)
                if d<=lim and (x,y) in T and d<out.get((x,y),99): out[x,y]=d
    return out
# --- DARYO ---
river=spline([(-14,-86),(-9,-66),(-22,-48),(-25,-30),(-8,-14),(5,4),(-3,22),(-8,34),(8,48),(28,54),(38,66),(44,86)],24)
dr=dmap(river,14)
A=XY(-58,20);B=XY(56,-36)
# 3-8 o'yinchi uchun bazalar, aylana bo'ylab: joyi va o'z konlari (faqat shu joy band bo'lsa chiqadi). 2 kishilikda oddiy yaylov
RING=[(A,[]),(XY(-66,-20),[(-40,20)]),(XY(-46,-68),[(-64,-66),(-30,-66),(-52,-52)]),(XY(16,-64),[(2,-72),(30,-76),(4,-52)]),
 (B,[]),(XY(54,8),[(72,8)]),(XY(58,56),[(74,60),(44,50),(66,72)]),(XY(-4,62),[(-20,70)])]
extra=[p for p,_ in RING if p not in(A,B)]
glade=lambda p: any(math.dist(p,q)<10 for q in extra) or any(math.dist(p,XY(*o))<5 for _,l in RING for o in l)
# --- BALANDLIK ---
HILL={'qalʼa':[(8,-34),(24,-42),(44,-30),(46,-14),(36,0),(24,8),(12,2),(6,-14)],
 'shim-g':[(-79,-90),(-38,-90),(-31,-66),(-40,-54),(-56,-50),(-70,-58),(-90,-56)],
 'dara-g':[(-46,-46),(-37,-50),(-33,-36),(-36,-22),(-48,-14),(-54,-26)],
 'dara-shq':[(2,-90),(30,-90),(26,-70),(12,-54),(0,-52),(-1,-66)],
 'jan-1':[(22,24),(40,16),(56,22),(52,32),(36,38),(26,36)],
 'jan-2':[(40,46),(56,42),(70,46),(76,60),(60,70),(48,62)]}
for p in ALL:
    q=warp(*p,9,40)
    if dr.get(p,99)>5.5 and math.dist(p,A)>13 and math.dist(p,B)>13:
        if any(inpoly(q,P) for P in HILL.values()): H[p]=1
# karyer: qazilgan, qirralari to'g'riroq, ikki pog'ona
qx,qy=XY(-34,52)
for p in ALL:
    x,y=p[0]-qx,p[1]-qy
    if abs(x)<=10 and abs(y)<=8 and not(x>5 and y<-3) and not(x<-6 and y>3) : H[p]=-1
def clean():
    for lv in(1,0):
        S={p for p in ALL if H[p]>=lv}
        for _ in range(3):
            keep={(x+i,y+j) for x,y in S for i in(0,1,2) for j in(0,1,2) if all((x+a,y+b) in S or not ins(x+a,y+b) for a in range(3) for b in range(3))}&S
            S=keep
            gap={p for p in ALL if p not in S}
            keepg={(x+i,y+j) for x,y in gap for i in(0,1,2) for j in(0,1,2) if all((x+a,y+b) in gap or not ins(x+a,y+b) for a in range(3) for b in range(3))}
            S|={p for p in gap if p not in keepg}
            for x,y in ALL:
                a,b,c,d=[(x+i,y+j) in S for i,j in((0,0),(1,0),(0,1),(1,1))]
                if a==d and b==c and a!=b: S|={q for q in((x,y),(x+1,y),(x,y+1),(x+1,y+1)) if q in H}
        for p in ALL:
            if p in S: H[p]=max(H[p],lv)
            elif H[p]>=lv: H[p]=lv-1
D={'^':(0,-1),'v':(0,1),'<':(-1,0),'>':(1,0)}
def carve(u,v,d):
    x,y=XY(u,v);dx,dy=D[d];lx,ly=dy,dx
    for s in range(-4,5):
        for t in range(-4,6):
            p=(x+lx*s+dx*t,y+ly*s+dy*t)
            if p in H: H[p]=1 if t>0 else 0
carve(8,-17,'>');carve(-46,-54,'^');carve(30,38,'^');carve(18,-52,'^')
clean()
D={'^':(0,-1),'v':(0,1),'<':(-1,0),'>':(1,0)}
def put_ramp(u,v,d,name):
    """eng yaqin to'g'ri chet: pastki tomoni (x,y), d tomonga ko'tariladi"""
    dx,dy=D[d];lx,ly=dy,dx;best=None
    for x,y in ALL:
        ok=True
        for s in range(-2,3):
            for t in range(-2,4):
                p=(x+lx*s+dx*t,y+ly*s+dy*t)
                if p not in H or p in ramp or H[p]!=H[x,y]+(1 if t>0 else 0): ok=False;break
            if not ok: break
        if ok:
            a,b=UV(x,y);q=math.hypot(a-u,b-v)
            if best is None or q<best[0]: best=(q,x,y)
    if best is None or best[0]>14: print('!! qiyalik sigmadi',name,best);return None
    q,x,y=best
    r={(x+lx*s+dx*t,y+ly*s+dy*t) for s in(-1,0,1) for t in(0,1)};ramp.update(r)
    for s in range(-2,3):
        for t in range(-3,5): lock.add((x+lx*s+dx*t,y+ly*s+dy*t))
    print(name,'uv',UV(x,y),'d',round(q,1));return x,y,dx,dy
R1=put_ramp(8,-17,'>','qalʼa gʼarbiy')
R2=put_ramp(44,-20,'<','qalʼa sharqiy')
R3=put_ramp(26,6,'^','qalʼa janubiy (berk)')
R4=put_ramp(-40,38,'^','karyer 1') or put_ramp(-40,38,'<','karyer 1b')
R5=put_ramp(-22,56,'>','karyer 2') or put_ramp(-22,56,'v','karyer 2b')
R6=put_ramp(-46,-54,'^','shimoli-gʼarb tepa');put_ramp(30,38,'^','jan-1');put_ramp(18,-52,'^','dara shq')
R7=put_ramp(52,40,'v','jan-2')
R8=put_ramp(-42,-16,'^','dara gʼarbi')
# --- SUV ---
for p,d in dr.items():
    if d<2.6+1.7*noise(*p,8,3) : T[p]='~';H[p]=0
def blob(u,v,ru,rv,s,k=.9):
    for p in ALL:
        a,b=UV(*p)
        if ((a-u)/ru)**2+((b-v)/rv)**2+(fb(*p,7,s)-.5)*k<1 and H[p]==0 and p not in lock: T[p]='~'
blob(-72,38,9,11,60);blob(-64,44,8,6,61);blob(70,-18,11,9,62);blob(74,-30,7,8,63)
def neigh(x,y): return [(x+i,y+j) for i in(-1,0,1) for j in(-1,0,1) if (i or j)]
for _ in range(2):
    for p in ALL:
        if T[p]=='~' and any(q in H and H[q]!=0 for q in neigh(*p)): T[p]='.'
# --- KO'PRIK va KECHUV ---
bridges=[]
def bridge(u,v,ax):
    x,y=XY(u,v)
    best=None
    for r in range(0,9):
        for i in range(-r,r+1):
            for j in range(-r,r+1):
                a,b=x+i,y+j
                if T.get((a,b))!='~': continue
                def span(off):
                    n=[(a,b+off) if ax=='x' else (a+off,b)];d=(1,0) if ax=='x' else (0,1);o=[]
                    q=n[0]
                    if T.get(q)!='~': return None
                    while T.get((q[0]-d[0],q[1]-d[1]))=='~': q=(q[0]-d[0],q[1]-d[1])
                    while T.get(q)=='~': o.append(q);q=(q[0]+d[0],q[1]+d[1])
                    return o
                S=[span(k) for k in(-1,0,1)]
                if None in S: continue
                k=0 if ax=='x' else 1
                lo=min(s[0][k] for s in S);hi=max(s[-1][k] for s in S)
                sc=(hi-lo)+math.hypot(i,j)*.5
                if hi-lo<12 and (best is None or sc<best[0]): best=(sc,a,b,lo,hi)
        if best and r>4: break
    _,a,b,lo,hi=best;t=[]
    for k in range(lo,hi+1):
        for o in(-1,0,1): t.append((k,b+o) if ax=='x' else (a+o,k))
    for p in t: T[p]='='
    for e in(lo-1,lo-2,hi+1,hi+2):
        for o in(-1,0,1):
            p=(e,b+o) if ax=='x' else (a+o,e)
            T[p]='s';lock.add(p)
    bridges.append(t);print("ko'prik",UV(a,b),hi-lo+1)
    return ((lo-2,b),(hi+2,b)) if ax=='x' else ((a,lo-2),(a,hi+2))
b1=bridge(-14,-58,'x');b2=bridge(14,51,'y')
fx,fy=XY(1,-3)
for p,d in dr.items():
    if math.dist(p,(fx,fy))<5.2+2*noise(*p,4,9) and T[p]=='~': T[p]='s'
# --- XAROBA ---
wall=set();yard=set();cx,cy=XY(27,-20)
for x in range(-8,9):
    for y in range(-6,7):
        p=(cx+x,cy+y)
        if H.get(p)!=1 or p in lock: continue
        e=abs(x)==8 or abs(y)==6
        gate=(x==-8 and abs(y)<=1) or (x==8 and abs(y-2)<=1) or (y==6 and abs(x-1)<=1)
        if e and not gate and rnd(*p,5)>.24 or abs(x) in(8,7) and abs(y) in(6,5): wall.add(p)
        elif not e and (rnd(*p,6)>.12): yard.add(p)
for x in range(2,7):   # ichki bino qoldig'i
    for y in(-4,-1):
        if rnd(x,y,8)>.3: wall.add((cx+x,cy+y))
for p in yard: T[p]='s'
for p in wall: T[p]='r'
# --- YO'LLAR ---
import heapq
def road(a,b,w=1,worn=.86):
    def cost(p):
        if p not in T or T[p] in '~r' : return 60
        c=1+1.6*noise(*p,7,90)
        if T[p]=='s': c*=.5
        return c
    pq=[(0,a)];D0={a:0};pr={}
    while pq:
        d,p=heapq.heappop(pq)
        if p==b: break
        if d>D0[p]: continue
        for q in neigh(*p):
            if q not in T: continue
            if H[p]!=H[q] and not(p in ramp and q in ramp): continue
            if T[q]=='=' and T[p]!='=' and T[p]!='s': continue
            nd=d+cost(q)*(1.414 if q[0]!=p[0] and q[1]!=p[1] else 1)
            if nd<D0.get(q,1e9): D0[q]=nd;pr[q]=p;heapq.heappush(pq,(nd,q))
    if b not in pr: print("!! yo'l yo'q",UV(*a),UV(*b));return []
    o=[b]
    while o[-1]!=a: o.append(pr[o[-1]])
    for i,(x,y) in enumerate(o):
        for q in [(x+i,y+j) for i in(-1,0,1) for j in(-1,0,1)]:
            if T.get(q)=='.' and q not in ramp and (q==(x,y) or noise(*q,3,14)<worn) and H[q]==H[x,y]: T[q]='s'
            onroad.add(q)
    return o
onroad=set()
at=lambda u,v:XY(u,v)
off=lambda R,k:(R[0]+R[2]*k,R[1]+R[3]*k)
main=road((A[0]+3,A[1]+3),(fx-6,fy))
road((fx-6,fy),(fx+6,fy)); 
if R1: road((fx+6,fy),off(R1,-2));road(off(R1,3),(cx-8,cy))
if R2: road((cx+9,cy+2),off(R2,3));road(off(R2,-2),(B[0]-3,B[1]+3))
if R4: road((A[0]+4,A[1]+4),off(R4,3) if H[off(R4,3)]==0 else off(R4,-2))
if R5: road(off(R5,3) if H[off(R5,3)]==0 else off(R5,-2),b2[0],1,.74)
se=road(b2[1],at(58,8),1,.74);farm=se+road(at(58,8),(B[0]+3,B[1]+3),1,.74)
road((A[0]-3,A[1]-3),b1[0],1,.68);road(b1[1],(B[0]-3,B[1]-3),1,.68)
# --- KONLAR ---
ores=[(-70,2,3,0),(-44,5,3,0),(74,-48,3,0),(44,-52,3.3,0),(-62,-32,3,0),(66,24,3,0),(-34,53,3.5,1),(24,-19,3.5,1)]
oz=[(XY(u,v),r,k) for u,v,r,k in ores]
# --- QISHLOQ: yo'l bo'yidagi uylar, tomorqa bog'lari ---
objs=[];used=set()
def fits(x,y,w,pad=0):
    q=[(x+i,y+j) for i in range(-pad,w+pad) for j in range(-pad,w+pad)]
    return all(p in T and T[p]=='.' and H[p]==0 and p not in used and p not in lock and p not in onroad for p in q)
def put(kind,x,y,w,pad=0):
    objs.append((kind,x,y))
    for i in range(-pad,w+pad):
        for j in range(-pad,w+pad): used.add((x+i,y+j))
n=0
for i,(x,y) in enumerate(main):
    u,v=UV(x,y)
    if not -36<u<-10: continue
    for dx,dy in((2,-3),(-3,2),(3,-4),(-4,3)):
        if n<7 and fits(x+dx,y+dy,2) and rnd(x,y,33)>.35: put('house',x+dx,y+dy,2,1);n+=1;break
print('uylar',n)
# sharqiy yo'l bo'yidagi ferma
m=0
for x,y in farm:
    u,v=UV(x,y)
    if not 28<u<66 or math.dist((x,y),B)<20: continue   # baza maydoni ochiq qolsin
    for dx,dy in((2,-3),(-3,2),(3,-4),(-4,3)):
        if m<3 and fits(x+dx,y+dy,2) and rnd(x,y,41)>.5: put('house',x+dx,y+dy,2,1);m+=1;break
print('ferma',m)
hs=[o for o in objs]
for k,(_,x,y) in enumerate(hs[:4]+hs[-m:] if m else hs[:4]):
    for ox,oy in((-9,2),(4,-8),(4,3),(-9,-8)):
        q=[(x+ox+i,y+oy+j) for i in range(0,6,2) for j in range(0,6)]
        if all(T.get(p)=='.' and H[p]==0 and p not in used and p not in onroad and p not in lock for p in q):
            for p in q: T[p]='t';used.add(p)
            break
def point(kind,u,v,w):
    x,y=XY(u,v)
    for r in range(12):
        for i in range(-r,r+1):
            for j in range(-r,r+1):
                q=[(x+i+a,y+j+b) for a in range(-1,w+1) for b in range(-1,w+1)]
                if all(p in T and T[p] in '.s' and H[p]==H[q[0]] and p not in ramp and p not in used and p not in lock for p in q):
                    for p in q:
                        if T[p]=='t': T[p]='.'
                    put(kind,x+i,y+j,w,1);return
    print('!!',kind)
point('derrick',-48,-6,2);point('derrick',38,12,2);point('watchtower',14,-6,1);point('watchtower',-20,44,1)
point('workshop',-14,12,2);point('derrick',6,-46,2)
# --- O'RMON, QOYA, YAKKA DARAXTLAR ---
FOR=[([(-79,-79),(-20,-79),(-28,-56),(-44,-42),(-60,-44),(-79,-24)],.40),([(20,-79),(79,-79),(79,-62),(52,-64),(30,-58)],.40),
 ([(-79,54),(-50,62),(-14,60),(4,64),(20,79),(-79,79)],.38),([(48,40),(79,28),(79,79),(50,79),(56,60)],.42),([(-28,-22),(-16,-20),(-14,-6),(-28,-4)],.5),([(8,18),(22,14),(20,34),(8,34)],.5)]
def nearcliff(p,r=1): return any((p[0]+i,p[1]+j) in H and H[p[0]+i,p[1]+j]!=H[p] for i in range(-r,r+1) for j in range(-r,r+1))
for p in ALL:
    if T[p]!='.' or p in used or p in lock or p in onroad or p in ramp: continue
    if math.dist(p,A)<11 or math.dist(p,B)<11 or any(math.dist(p,o)<r+2 for o,r,_ in oz): continue
    if any(q in onroad for q in neigh(*p)) or glade(p): continue
    q=warp(*p,14,70);d=dr.get(p,99);f=fb(*p,6,80);r=rnd(*p,99)
    dens=max([k for P,k in FOR if inpoly(q,P)] or [0])
    if dens and f>dens and not nearcliff(p): T[p]='t'
    elif dens and f>dens-.07 and r>.72 and not nearcliff(p): T[p]='t'
    elif d<8.5 and f>.5 and r>.45 and not nearcliff(p): T[p]='t'       # daryo bo'yi
    elif f>.66 and r>.62 and not nearcliff(p): T[p]='t'                  # yakka to'plar
# jar labidagi qoyalar: dara, karyer va berk qiyalik ustida
def rim(cond,k):
    for p in ALL:
        if T[p]!='.' or p in ramp or p in lock or p in used or nearcliff(p) or glade(p): continue
        if not nearcliff(p,2) or not cond(p): continue
        if not any((p[0]+i,p[1]+j) in H and H[p[0]+i,p[1]+j]<H[p] for i in range(-2,3) for j in range(-2,3)): continue
        if noise(*p,4,120)>k: T[p]='r'
rim(lambda p:-52<UV(*p)[0]<-28 and -52<UV(*p)[1]<-12,.42)
rim(lambda p:20<UV(*p)[0]<62 and 18<UV(*p)[1]<56,.42)
rim(lambda p:math.dist(p,(qx,qy))<16,.45)
if R3:
    x,y,dx,dy=R3
    if H[x+3*dx,y+3*dy]<H[x-2*dx,y-2*dy]: print('teskari')
    for p in ALL:
        if p in ramp or H[p]!=1: continue
        if any(q in ramp and math.dist(q,(x,y))<3 for q in neigh(*p)): T[p]='r'
for p in ALL:  # sayoz qoya uyumlari
    if T[p]=='.' and p not in used and p not in lock and p not in onroad and not nearcliff(p,2) and noise(*p,5,150)>.83 and not glade(p) and math.dist(p,(cx,cy))>15 and math.dist(p,A)>12 and math.dist(p,B)>12 and all(math.dist(p,o)>r+2 for o,r,_ in oz): T[p]='r'
# --- yozish ---
for p in ramp: T[p]='/'
g=[''.join(T.get((x,y),' ') for x in range(W)) for y in range(W)]
hh=[''.join(' ' if (x,y) not in H else '-0123'[H[x,y]+1] for x in range(W)) for y in range(W)]
o="""nomi: Qöş dara
izoh: Daryo böyidagi köhna qal'a xarobasi va taşlandiq karyer: ikkalasida ham boy kon bor. Daryodan markazdagi keçuv yoki ikki köprikdan ötiladi, dara ustida omonat qoyalar turibdi
olcham: 112
bazalar: 8
tur: 0
"""
for p,_ in RING: o+="baza: %d %d\n"%p
for (x,y),r,k in oz: o+="kon: %d %d %.1f %d\n"%(x,y,r,k)
for i,(_,l) in enumerate(RING):
    for q in l: o+="kon: %d %d 3.0 0 %d\n"%(XY(*q)+(i,))
for k,x,y in objs: o+="bino: %s %d %d\n"%(k,x,y)
o+="yer:\n"+'\n'.join(g)+"\nbalandlik:\n"+'\n'.join(hh)+'\n'
open('godot/data/map_qosh_dara.txt','w').write(o)
from PIL import Image
im=Image.new('RGB',(159,159));C={'.':(92,150,62),'s':(176,150,120),'~':(50,100,170),'t':(35,90,45),'r':(130,130,135),'/':(230,210,160),'=':(200,120,50),' ':(0,0,0)}
for y in range(W):
    for x in range(W):
        c=C[T.get((x,y),' ')];k={-1:.72,0:1,1:1.22}.get(H.get((x,y),0));im.putpixel((x,y),tuple(min(255,int(v*k)) for v in c))
for _,x,y in objs: im.putpixel((x,y),(255,60,60))
for (x,y),_,_ in oz: im.putpixel((x,y),(255,220,0))
for p in(A,B): im.putpixel(p,(255,0,255))
im=im.resize((954,954),0).rotate(-45,expand=True);w,h=im.size
im.resize((w,h//2)).save(sys.argv[1])
