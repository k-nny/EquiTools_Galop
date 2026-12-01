# Portage Python du moteur de figures (lib/moteur_dressage + passerelle
# lib/domain/figures/figure_reprise.dart), utilisé pour dessiner les schémas
# des pages du site. Les tracés sont les mêmes que dans l’app.
import math
PI=math.pi
class Path:
    def __init__(s): s.contours=[]; s.cur=None
    def moveTo(s,x,y): s.contours.append([('pt',(x,y))]); s.cur=(x,y); return s
    def lineTo(s,x,y):
        if s.cur is None: s.moveTo(0,0)
        s.contours[-1].append(('pt',(x,y))); s.cur=(x,y); return s
    def arcTo(s,rect,start,sweep,force):
        cx,cy,r=rect
        st=(cx+r*math.cos(start),cy+r*math.sin(start))
        if force or s.cur is None: s.moveTo(*st)
        else: s.lineTo(*st)
        n=max(8,int(abs(sweep)*40))
        for i in range(1,n+1):
            a=start+sweep*i/n; s.lineTo(cx+r*math.cos(a),cy+r*math.sin(a))
        return s
    def quad(s,cx,cy,x,y):
        x0,y0=s.cur
        for i in range(1,21):
            t=i/20; s.lineTo((1-t)**2*x0+2*(1-t)*t*cx+t*t*x,(1-t)**2*y0+2*(1-t)*t*cy+t*t*y)
        return s
def circ(c,r): return (c[0],c[1],r)

GRANDE={'A':(10,0),'D':(10,6),'L':(10,18),'X':(10,30),'I':(10,42),'G':(10,54),'C':(10,60),'F':(0,6),'P':(0,18),'B':(0,30),'R':(0,42),'M':(0,54),'K':(20,6),'V':(20,18),'E':(20,30),'S':(20,42),'H':(20,54)}
PETITE={'A':(10,0),'D':(10,6),'L':(10,13),'X':(10,20),'I':(10,27),'G':(10,34),'C':(10,40),'F':(0,6),'P':(0,13),'B':(0,20),'R':(0,27),'M':(0,34),'K':(20,6),'V':(20,13),'E':(20,20),'S':(20,27),'H':(20,34)}
W=20
def lettres(L): return GRANDE if L==60 else PETITE
def px(l,w,h,L): x,y=lettres(L)[l]; return (x/W*w,y/L*h)

def cercle(center,diameter,w,h,prev=None,aDroite=None):
    radius=diameter/W*w/2
    cx,cy=center; start=0; sens=PI
    if center[0]==0:
        cx=radius; start=PI
        if prev: sens=PI if prev[1]>center[1] else -PI
    elif center[0]==w:
        cx=center[0]-radius; start=0
        if prev: sens=PI if prev[1]<center[1] else -PI
    elif center[1]==0:
        cy=radius; start=-PI/2
        if prev: sens=PI if prev[0]<center[0] else -PI
    elif center[1]==h:
        cy=center[1]-radius; start=PI/2
        if prev: sens=-PI if prev[0]<center[0] else PI
    else:
        d=(0,1)
        if prev:
            v=(center[0]-prev[0],center[1]-prev[1]); n=math.hypot(*v)
            if n>0: d=(v[0]/n,v[1]/n)
        droite=True if aDroite is None else aDroite
        nn=(-d[1],d[0]) if droite else (d[1],-d[0])
        cx=center[0]+nn[0]*radius; cy=center[1]+nn[1]*radius
        start=math.atan2(-nn[1],-nn[0]); sens=PI if droite else -PI
    p=Path(); p.arcTo(circ((cx,cy),radius),start,sens,True); p.arcTo(circ((cx,cy),radius),start+sens,sens,False); return p

def demi_volte(fr,to,diameter,w,h):
    radius=diameter/W*w/2
    if fr[0]==w: side=-radius; start=0; sb=-PI
    else: side=radius; start=PI; sb=PI
    sens=sb if fr[1]<to[1] else -sb
    p=Path(); p.arcTo(circ((fr[0]+side,fr[1]),radius),start,sens,False); p.lineTo(*to); return p

def demi_volte_renv(fr,to,diameter,w,h):
    radius=diameter/W*w/2
    if to[0]==w: side=-radius; start=0; sb=-PI
    else: side=radius; start=PI; sb=PI
    sens=sb if fr[1]<to[1] else -sb
    c=(to[0]+side,to[1]); pa=start+PI; pp=(c[0]+radius*math.cos(pa),c[1]+radius*math.sin(pa))
    p=Path(); p.moveTo(*fr); p.lineTo(*pp); p.arcTo(circ(c,radius),pa,sens,False); return p

def _quart(path,c,debut,fin):
    r=math.hypot(debut[0]-c[0],debut[1]-c[1])
    if r<=0: path.lineTo(*fin); return
    a0=math.atan2(debut[1]-c[1],debut[0]-c[0]); da=math.atan2(fin[1]-c[1],fin[0]-c[0])-a0
    while da>PI: da-=2*PI
    while da<=-PI: da+=2*PI
    path.arcTo(circ(c,r),a0,da,False)

def serpentine(fr,to,nbLoop,w,h,inv=False,rb=None):
    path=Path().moveTo(*fr); n=max(1,round(nbLoop))
    sgc=fr[0]==0 or fr[0]==w; meme=sgc and to[0]==fr[0]
    assert not meme
    vertical=not sgc; lp=w if vertical else h
    lt=abs(to[1]-fr[1]) if vertical else abs(to[0]-fr[0])
    signe=(1.0 if to[1]>=fr[1] else -1.0) if vertical else (1.0 if to[0]>=fr[0] else -1.0)
    esp=lt/n; radius=min(min(rb if rb else esp/2,esp/2),lp/2)
    def pA(l,perp): return (perp,fr[1]+signe*l) if vertical else (fr[0]+signe*l,perp)
    vz=inv
    for i in range(n):
        dl=esp*i; fl=esp*(i+1); piste=0 if vz else lp; p0=radius if vz else lp-radius
        debut=pA(dl,p0); path.lineTo(*debut)
        touche=pA(dl+radius,piste); _quart(path,pA(dl+radius,p0),debut,touche)
        quitte=pA(fl-radius,piste); path.lineTo(*quitte)
        _quart(path,pA(fl-radius,p0),quitte,pA(fl,p0)); vz=not vz
    path.lineTo(*to); return path

def coin(a,b,w,h):
    av=a[0]==0 or a[0]==w; ah=a[1]==0 or a[1]==h; bv=b[0]==0 or b[0]==w; bh=b[1]==0 or b[1]==h
    if av and not ah and bh and not bv: return (a[0],b[1])
    if ah and not av and bv and not bh: return (b[0],a[1])
def ligne(pts,w,h):
    p=Path().moveTo(*pts[0])
    for i in range(1,len(pts)):
        c=coin(pts[i-1],pts[i],w,h)
        if c: p.lineTo(*c)
        p.lineTo(*pts[i])
    return p

# --- passerelle Galop ---
PXM=10; PAS=0.25
def versGalop(path,L):
    out=[]
    for c in path.contours:
        pts=[v for _,v in c]
        if len(pts)<2: continue
        seg=[math.hypot(pts[i][0]-pts[i-1][0],pts[i][1]-pts[i-1][1]) for i in range(1,len(pts))]
        tot=sum(seg)
        if tot<=0: continue
        n=max(1,math.ceil(tot/(PAS*PXM)))
        cum=[0]
        for s_ in seg: cum.append(cum[-1]+s_)
        j=1
        for i in range(n+1):
            t=tot*i/n
            while j<len(pts)-1 and cum[j]<t: j+=1
            sg=cum[j]-cum[j-1]; u=0 if sg==0 else min(1,max(0,(t-cum[j-1])/sg))
            x=pts[j-1][0]+(pts[j][0]-pts[j-1][0])*u; y=pts[j-1][1]+(pts[j][1]-pts[j-1][1])*u
            g=(20-x/PXM,L-y/PXM)
            if not out or math.hypot(out[-1][0]-g[0],out[-1][1]-g[1])>1e-6: out.append(g)
    return out
def mainAuDepart(pts,L):
    d0=pts[0]; tol=0.01
    if abs(d0[0])<tol: n=(1,0)
    elif abs(d0[0]-20)<tol: n=(-1,0)
    elif abs(d0[1])<tol: n=(0,1)
    elif abs(d0[1]-L)<tol: n=(0,-1)
    else: return None
    s=next((p for p in pts if math.hypot(p[0]-d0[0],p[1]-d0[1])>0.3),pts[-1])
    d=(s[0]-d0[0],s[1]-d0[1]); g=(d[1],-d[0]); pr=g[0]*n[0]+g[1]*n[1]
    if abs(pr)<1e-9: return None
    return 'gauche' if pr>0 else 'droite'
def wh(L): return (PXM*20,PXM*L)
def aLaMain(main,L,variantes):
    first=None
    for v in variantes:
        pts=versGalop(v(*wh(L)),L); first=first or pts
        if mainAuDepart(pts,L)==main: return pts
    print('  !! aucune variante à la main',main); return first
MILIEU=set('DLXIG')
def fig_ligne(ls,L=60):
    w,h=wh(L); return versGalop(ligne([px(l,w,h,L) for l in ls],w,h),L)
def fig_cercle(l,d,main,L=60):
    if l in MILIEU:
        w,h=wh(L); return versGalop(cercle(px(l,w,h,L),d,w,h,None,main=='droite'),L)
    def mk(a):
        def f(w,h):
            c=px(l,w,h,L); return cercle(c,d,w,h,(c[0]+a[0]*PXM,c[1]+a[1]*PXM))
        return f
    return aLaMain(main,L,[mk(a) for a in [(0,-1),(0,1),(-1,0),(1,0)]])
def fig_dv(l,d,main,renv=False,L=60):
    def mk(s):
        def f(w,h):
            de=px(l,w,h,L); r=(de[0],min(h,max(0,de[1]+s*d*PXM)))
            return demi_volte_renv(de,r,d,w,h) if renv else demi_volte(de,r,d,w,h)
        return f
    return aLaMain(main,L,[mk(-1),mk(1)])
def fig_serp(b,depuisA,main,L=60):
    dep='A' if depuisA else 'C'; arr='C' if depuisA else 'A'
    def mk(inv):
        def f(w,h): return serpentine(px(dep,w,h,L),px(arr,w,h,L),b,w,h,inv)
        return f
    return aLaMain(main,L,[mk(False),mk(True)])

# --- comparaison (portage de comparaison.dart) ---
def reech(tr,n):
    if len(tr)==1: return [tr[0]]*n
    cum=[0]
    for i in range(1,len(tr)): cum.append(cum[-1]+math.hypot(tr[i][0]-tr[i-1][0],tr[i][1]-tr[i-1][1]))
    tot=cum[-1]; res=[]; j=1
    for k in range(n):
        c=tot*k/(n-1)
        while j<len(tr)-1 and cum[j]<c: j+=1
        sg=cum[j]-cum[j-1]; t=0 if sg==0 else min(1,max(0,(c-cum[j-1])/sg))
        res.append((tr[j-1][0]+(tr[j][0]-tr[j-1][0])*t,tr[j-1][1]+(tr[j][1]-tr[j-1][1])*t))
    return res
def longueur(tr): return sum(math.hypot(tr[i][0]-tr[i-1][0],tr[i][1]-tr[i-1][1]) for i in range(1,len(tr)))
def comparer(dessin,cible):
    if len(dessin)<2 or longueur(dessin)<0.3*longueur(cible): return (0,float('inf'),False)
    n=64; a=reech(dessin,n); b=reech(cible,n)
    e=sum(math.hypot(a[i][0]-b[i][0],a[i][1]-b[i][1]) for i in range(n))/n
    sc=round(max(0,min(100,100*(1-(e-1)/5))))
    return (sc,e,e<=2.5)
