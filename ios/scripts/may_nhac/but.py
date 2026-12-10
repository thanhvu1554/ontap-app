import random,io,base64,json,math
from PIL import Image,ImageDraw
W,H=320,204
V='#3a2a35'
def hx(c): return tuple(int(c[i:i+2],16) for i in(1,3,5))
class B:
    def __init__(s,dem,sky=('#8fd3f0','#d8f1f4'),skyd=('#1c2150','#4a4a8c'),chan=110,sao=True):
        s.n=dem;s.im=Image.new('RGB',(W,H));s.d=ImageDraw.Draw(s.im);s.r=random.Random(7)
        a,b=map(hx,skyd if dem else sky);k=9
        bayer=[[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]
        for y in range(H):
            t=min(1,y/chan)*k
            for x in range(W):
                q=min(k,int(t)+(1 if (t%1)*16>bayer[y%4][x%4] else 0))/k
                s.im.putpixel((x,y),tuple(int(a[i]+(b[i]-a[i])*q) for i in range(3)))
        if dem and sao:
            for _ in range(60):
                x,y=s.r.randrange(W),s.r.randrange(chan-20);s.d.point((x,y),'#ffffff' if s.r.random()<.5 else '#a9b4ec')
                if s.r.random()<.12:s.d.point([(x+1,y),(x-1,y),(x,y+1),(x,y-1)],'#8f9ae0')
    def c(s,c):
        if len(c)==4:c='#'+''.join(x*2 for x in c[1:])
        if not s.n:return c
        r,g,b=hx(c);return (int(r*.46+16),int(g*.46+20),int(b*.56+44))
    def R(s,x,y,w,h,c,v=None):
        x,y,w,h=int(x),int(y),int(w),int(h)
        s.d.rectangle((x,y,x+max(1,w)-1,y+max(1,h)-1),fill=s.c(c),outline=s.c(v) if v else None)
    def P(s,p,c,v=None):
        s.d.polygon(p,fill=s.c(c))
        if v:s.d.line(list(p)+[p[0]],fill=s.c(v),width=1)
    def E(s,x,y,rx,ry,c,v=None): s.d.ellipse((x-rx,y-ry,x+rx,y+ry),fill=s.c(c),outline=s.c(v) if v else None)
    def L(s,p,c,w=1): s.d.line(p,fill=s.c(c),width=w)
    def G(s,x,y,w,h,day='#7fa7c4',den='#ffd970'):
        x,y,w,h=int(x),int(y),int(w),int(h)
        s.d.rectangle((x,y,x+max(1,w)-1,y+max(1,h)-1),fill=den if s.n else day)
    def vom(s,q,a,b,c,v=None): s.d.pieslice(q,a,b,fill=s.c(c),outline=s.c(v) if v else None)
    def cung(s,q,a,b,c,w): s.d.arc(q,a,b,fill=s.c(c),width=w)
    def troi(s,x,y,m='#ffd95a'):
        if s.n:
            s.d.ellipse((x-11,y-11,x+11,y+11),fill='#fdf3c4');s.d.ellipse((x-6,y-8,x-4,y-6),fill='#e6d9a0');s.d.ellipse((x+1,y+1,x+5,y+5),fill='#e6d9a0')
        else:
            s.d.ellipse((x-13,y-13,x+13,y+13),fill=m);s.d.ellipse((x-9,y-10,x+5,y+3),fill='#ffec9c')
    def may(s,x,y,k=1,m='#ffffff'):
        for a,b,r in((0,0,7),(10,-4,9),(21,0,7)): s.E(x+a*k,y+b*k,r*k,r*k*.8,m)
        s.R(x-5*k,y,32*k,6*k,m)
    def hill(s,y,bien,c,chu=60,pha=0,h=None):
        p=[(x,y+bien*math.sin(x/chu+pha)+bien*.4*math.sin(x/chu*2.3+pha)) for x in range(0,W+1,2)];s.P(p+[(W,h or H),(0,h or H)],c)
    def nuoc(s,y,h,c,s2,n=40):
        s.R(0,y,W,h,c)
        for _ in range(n): s.R(s.r.randrange(W),s.r.randrange(y+1,y+h),s.r.randint(3,9),1,s2)
    def co(s,y,c,d,h,n=70,hoa=('#ffffff','#ffd25e','#f58fb0')):
        s.R(0,y,W,H-y,c);s.R(0,y,W,2,h)
        for _ in range(n):
            a,b=s.r.randrange(W),s.r.randrange(y+4,H);s.L([(a,b),(a+1,b-2)],d);s.L([(a+3,b),(a+2,b-2)],d)
        for _ in range(22):
            a,b=s.r.randrange(W),s.r.randrange(y+6,H);m=s.r.choice(hoa);s.R(a-1,b,3,1,m);s.R(a,b-1,1,3,m)
    def cay(s,x,y,r,m,mt,ms):
        s.R(x-2,y-4,5,12,'#7a5138')
        for a,b,q in((-r*.6,0,.7),(r*.6,0,.7),(0,-r*.5,.9),(0,r*.15,.8)):s.E(x+a,y-r+b,r*q,r*q,mt)
        for a,b,q in((-r*.6,-1,.58),(r*.5,-2,.55),(0,-r*.5-1,.76)):s.E(x+a-1,y-r+b-1,r*q,r*q,m)
        for a,b in((-r*.5,-r*.7),(0,-r*.9),(r*.3,-r*.4),(-r*.2,-r*.2)):s.E(x+a-2,y-r+b,max(1,r*.16),max(1,r*.12),ms)
    def anh(s,x,y,r): s.cay(x,y,r,'#f7a8c6','#d9769f','#ffd6e6')
    def xanh(s,x,y,r): s.cay(x,y,r,'#5fae58','#3c8348','#93d17a')
    def thong(s,x,y,h,m='#3f7d58',t='#2b5c45',tuyet=False):
        s.R(x-1,y-4,3,6,'#6b4630')
        for i in range(4):
            w=h*(.14+.1*i);a=y-h+i*h*.2;s.P([(x,a),(x+w,a+h*.36),(x-w,a+h*.36)],t);s.P([(x,a),(x+w*.3,a+h*.34),(x-w,a+h*.34)],m)
            if tuyet:s.P([(x,a),(x+w*.45,a+h*.16),(x-w*.45,a+h*.16)],'#ffffff')
    def nha(s,x,y,w,h,m,mai,mh,v=V):
        s.R(x,y,w,h,m,v);s.P([(x-3,y),(x+w/2,y-mh),(x+w+2,y)],mai,v)
