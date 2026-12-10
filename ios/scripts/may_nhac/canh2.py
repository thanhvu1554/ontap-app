from but import *
from canh1 import *
def aicap(n):
    b=B(n,sky=('#ffc56e','#fff0c4'),skyd=('#1d1b4c','#7a4f86'));b.troi(96,44,'#ff8f4a');b.hill(112,4,'#eec27c',50)
    for x,y,w in((196,34,96),(96,66,56),(282,72,50)):
        b.P([(x-w,128),(x,y),(x+w,128)],'#e8b25f');b.P([(x,y),(x+w,128),(x+w*.2,128)],'#c98d42')
        for yy in range(y+8,128,8):k=w*(yy-y)/(128-y);b.L([(x-k,yy),(x+k,yy)],'#b88040')
    b.P([(196,34),(188,42),(204,42)],'#fff0cf')
    b.hill(130,3,'#f0cb86',44,1);b.hill(144,3,'#f6d99c',60,3)
    m='#d9a65a';b.P([(18,146),(22,124),(78,118),(96,126),(98,146)],m,V);b.R(86,138,28,8,m,V);b.P([(62,122),(58,94),(64,84),(84,84),(90,94),(88,122)],'#3f7fb5',V)
    for k in range(5):b.R(60+k*6,88,3,32,'#f0c24f')
    b.E(74,100,10,12,m,V);b.R(69,97,3,3,'#2a2233');b.R(77,97,3,3,'#2a2233');b.R(71,106,7,1,'#7a4f24')
    def palm(x,y,h):
        for i in range(h):b.R(x+math.sin(i/16)*3,y-i,3,1,'#8f6236' if i%4 else '#6b4630')
        t=(int(x+math.sin(h/16)*3)+1,y-h)
        for a,q in((-18,4),(-14,-8),(-4,-12),(8,-11),(18,-3),(17,8),(-16,12)):b.P([t,(t[0]+a*.5,t[1]+q-5),(t[0]+a,t[1]+q),(t[0]+a*.5,t[1]+q*.5+2)],'#4f9a52','#357241')
    palm(140,146,34);palm(302,148,52);palm(8,148,44)
    x,y=232,124
    for q in(-9,-5,6,9):b.R(x+q,y+5,2,15,'#a6733c')
    b.E(x-3,y-7,6,6,'#c08a4e',V);b.E(x,y,13,7,'#c08a4e',V);b.L([(x+11,y-2),(x+18,y-6),(x+19,y-16)],'#c08a4e',4);b.E(x+21,y-17,5,3,'#c08a4e',V);b.R(x-8,y-6,12,5,'#d63f55')
    return b.im
def halan(n):
    b=B(n,sky=('#8ecbf0','#eaf6ee'));b.troi(160,34);b.may(90,34);b.may(180,48,.9);b.may(10,40,.7);b.hill(116,2,'#8fc67a',40)
    def coi(x,y,k,g):
        b.P([(x-15*k,y),(x-9*k,y-44*k),(x+9*k,y-44*k),(x+15*k,y)],'#a8604a',V);b.P([(x+2*k,y),(x+2*k,y-44*k),(x+9*k,y-44*k),(x+15*k,y)],'#8a4b3c');b.vom((x-11*k,y-58*k,x+11*k,y-34*k),180,360,'#4a4658',V);b.G(x-3,y-30*k,6,8);b.R(x-4*k,y-14*k,8*k,14*k,'#5f8f5a',V);b.R(x-20*k,y-20*k,40*k,3,'#fff3e0')
        for i in range(4):
            a=g+i*math.pi/2;cx,cy=x,y-46*k;dx,dy=math.cos(a),math.sin(a);px,py=-dy,dx;L=38*k;b.P([(cx+dx*8*k,cy+dy*8*k),(cx+dx*L,cy+dy*L),(cx+dx*L+px*9*k,cy+dy*L+py*9*k),(cx+dx*8*k+px*9*k,cy+dy*8*k+py*9*k)],'#fff6e6',V);b.L([(cx,cy),(cx+dx*L,cy+dy*L)],'#5b3a2e',2)
        b.E(x,y-46*k,3,3,'#5b3a2e')
    coi(250,128,1.35,.5);coi(64,126,1.1,.9);coi(150,120,.55,.2)
    b.nuoc(122,10,'#7cc0e2','#c5e8f5',20)
    for i,(m,s) in enumerate((('#e4577b','#b93d66'),('#ffd25e','#e0a32e'),('#f28bd0','#c95fa8'),('#ff8a4d','#d9642c'),('#b58cf0','#8a61c9'),('#e8453c','#b32c2c'))):
        y=132+i*12;b.R(0,y,W,12,'#5fa552')
        for x in range((i%2)*3,W,6):b.R(x,y+2,4,4,m);b.R(x+1,y+5,2,2,s);b.R(x,y+1,1,1,m);b.R(x+3,y+1,1,1,m)
    return b.im
def duc(n):
    b=B(n,sky=('#8cc6ef','#e6f4fa'));b.troi(16,26);b.may(80,30)
    for p,m in(([(0,120),(50,52),(84,96),(120,40),(176,110)],'#93a8cc'),([(150,120),(210,60),(250,90),(296,46),(330,100),(330,124)],'#a4b6d6')):b.P(p+[(p[-1][0],130),(p[0][0],130)],m)
    for x,y in((50,52),(120,40),(296,46)):b.P([(x,y),(x-13,y+19),(x-5,y+14),(x,y+22),(x+6,y+14),(x+13,y+20)],'#ffffff')
    b.hill(118,4,'#6ba56c',34);b.P([(110,150),(140,112),(170,100),(230,100),(268,112),(290,150)],'#7d8a80');b.P([(110,152),(146,122),(200,130),(290,152)],'#5f9a5c')
    w,ws='#fbf7ee','#d5d3de'
    def thap(x,y,r,h,mh):b.R(x,y,r,h,w,V);b.R(x+r-max(2,r//3),y+1,max(2,r//3)-1,h-2,ws);b.P([(x-2,y),(x+r/2,y-mh),(x+r+1,y)],'#4f6fa8',V);b.G(x+r//2-1,y+6,3,5)
    thap(172,38,12,64,24);thap(212,52,10,50,18);b.R(150,74,74,38,w,V);b.P([(148,74),(156,60),(216,60),(226,74)],'#5f7fb5',V);b.nha(176,70,24,42,w,'#4f6fa8',18);thap(142,62,12,50,20);thap(224,70,14,44,18);thap(160,52,8,30,16);b.R(236,90,30,24,'#d9a58c',V);b.P([(234,90),(240,82),(262,82),(268,90)],'#4f6fa8',V)
    for x in(158,166,182,190,204,214):b.G(x,82,4,7);b.G(x,96,4,6)
    b.R(246,100,9,14,'#6b4630',V);b.co(146,'#8ccb72','#68a758','#b4e394',70,('#ffffff','#ffd25e','#6fa8f0'))
    for x,y,h in((14,152,60),(40,154,46),(66,150,34),(96,152,42),(290,152,50),(310,154,64)):b.thong(x,y,h)
    return b.im
def halong(n):
    b=B(n,sky=('#a6dfe8','#fdf0d4'));b.troi(168,44,'#ffb469');b.may(80,28,.8);b.may(210,30,.8);b.nuoc(104,100,'#3fb39f','#8fe0cc',110)
    def dao(x,y,w,h,m,s,c):
        b.P([(x-w,y),(x-w*.92,y-h*.5),(x-w*.6,y-h*.85),(x-w*.2,y-h),(x+w*.25,y-h*.92),(x+w*.6,y-h*.7),(x+w*.9,y-h*.35),(x+w,y)],m);b.P([(x+w*.1,y),(x+w*.2,y-h*.6),(x+w*.25,y-h*.92),(x+w*.6,y-h*.7),(x+w*.9,y-h*.35),(x+w,y)],s)
        for _ in range(int(w*h/60)):
            a=b.r.uniform(-.7,.7);q=b.r.uniform(.1,.75)*(1-abs(a)*.7);b.E(x+w*a,y-h*q-2,b.r.randint(2,5),b.r.randint(1,3),c)
        b.R(x-w,y-1,w*2,2,'#e9dcb6')
    for a in((30,108,26,40),(100,108,18,30),(214,108,30,44),(284,108,20,34)):dao(*a,'#9cc7bd','#86b3ac','#a9d3c2')
    for a in((62,118,28,62),(262,120,34,76),(150,112,14,28)):dao(*a,'#6f9f86','#577f72','#6fb573')
    dao(8,132,34,92,'#5d8a72','#466c5e','#58a563');dao(314,136,30,100,'#5d8a72','#466c5e','#58a563')
    x,y=156,128;b.P([(x-34,y),(x+36,y),(x+26,y+14),(x-26,y+14)],'#7a4a30',V);b.R(x-20,y-6,44,7,'#a56a42',V)
    for dx,h in((-16,44),(8,54)):
        b.R(x+dx,y-h,2,h,'#5b3a2e');b.P([(x+dx+2,y-h),(x+dx+24,y-h+14),(x+dx+22,y-10),(x+dx+2,y-8),(x+dx-8,y-h+18)],'#c25a35',V)
        for k in range(10,h-18,8):b.L([(x+dx-4,y-h+k+8),(x+dx+21,y-h+k+6)],'#8f3c26')
    for k in range(5):b.G(x-16+k*8,y-4,4,3)
    b.R(x+10,y-60,11,7,'#d8302a');b.R(x+14,y-58,3,3,'#ffd23f')
    b.R(0,154,W,50,'#b9865a')
    for xx in range(0,W,22):b.R(xx,154,21,50,'#c7966a');b.R(xx,154,21,3,'#e0b486');b.R(xx+21,154,1,50,'#8a5f3e')
    return b.im
def hoian(n):
    b=B(n,sky=('#ffd9a0','#fff1d0'),skyd=('#241a4c','#5c3a78'));b.troi(160,58,'#ff9d5c');b.nuoc(112,40,'#6bb0a4','#a8dccb',30)
    for x,w,h in((0,64,82),(64,56,70),(204,56,72),(260,60,84)):
        y=148-h;b.R(x,y,w,h+4,'#f2c14e',V);b.R(x+w-5,y+1,4,h,'#d69c33');b.P([(x-5,y+4),(x+4,y-14),(x+w-4,y-14),(x+w+5,y+4)],'#a0513c',V)
        for k in range(x+2,x+w,5):b.L([(k,y-12),(k,y+2)],'#7f3d30')
        for k in range(2):
            xx=x+9+k*(w//2);b.G(xx,y+10,14,16,'#5f8f6a');b.R(xx-4,y+10,4,16,'#3f7a58',V);b.R(xx+14,y+10,4,16,'#3f7a58',V)
        b.R(x-2,y+32,w+4,6,'#a0513c',V);b.R(x+w//2-9,122,18,30,'#6b4630',V);b.G(x+w//2-6,126,12,26,'#8a5c39','#ffcf6a')
        for _ in range(16):b.R(x+b.r.randint(0,16),y+b.r.randint(36,56),3,3,b.r.choice(['#e0479a','#58a563','#f06cb4']))
    b.cung((112,108,212,170),180,360,'#a0513c',7);b.R(128,92,66,20,'#c9705a',V);b.P([(120,94),(130,80),(192,80),(202,94)],'#6f4a44',V);b.R(156,74,10,7,'#6f4a44',V)
    for k in range(5):b.G(133+k*13,97,8,12,'#7a4538')
    b.R(0,150,W,54,'#c9a27c')
    for yy in range(150,204,9):
        for xx in range(-(yy//9%2)*9,W,20):b.R(xx,yy,19,8,b.r.choice(['#d3ae89','#c99f78','#dcb996']))
    cs=['#e8453c','#ffd23f','#7bd06a','#39a6f0','#f28bd0','#ff8a3d','#b07bff']
    for r0,(y0,sag) in enumerate(((2,18),(24,20))):
        f=lambda x:y0+sag*math.sin(math.pi*((x+r0*80)%160)/160)
        b.L([(x,f(x)) for x in range(0,W+1,4)],'#4a342c')
        for k,x in enumerate(range(10+r0*14,W,30)):
            y=f(x);b.d.ellipse((x-7,y+2,x+7,y+14),fill=cs[(k+r0*3)%7],outline='#4a342c');b.d.line([(x,y+14),(x,y+19)],fill='#ffd23f',width=2)
            b.d.ellipse((x-3,y+4,x+2,y+10),fill='#fff3b8') if n else b.d.line([(x-3,y+4),(x-3,y+11)],fill='#ffffff')
    return b.im
def uc(n):
    b=B(n,sky=('#6fc3f2','#e3f5fa'));b.troi(40,24);b.may(90,26,.9);b.may(250,40,.8);b.hill(106,3,'#8fae9c',30)
    for x,w,h in((206,14,40),(222,12,56),(236,16,44),(254,10,66),(266,16,50),(284,14,38),(300,18,48)):
        b.R(x,112-h,w,h,'#a7b6cc');b.R(x+w-3,112-h,3,h,'#8b9bb5')
        for yy in range(116-h,108,6):b.G(x+2,yy,w-6,2,'#d8e6f0')
    b.nuoc(110,44,'#3f8fcb','#8fcbee',70)
    f=lambda x:108-62*math.sqrt(max(0,1-((x-62)/54)**2))
    b.L([(x,f(x)) for x in range(8,117)],'#5f6678',5);b.R(0,98,130,5,'#5f6678')
    for x in range(12,114,8):b.L([(x,f(x)),(x,98)],'#5f6678')
    b.R(2,84,12,36,'#c4b69c',V);b.R(110,84,12,36,'#c4b69c',V)
    w,s='#fffdf4','#d8d6dc';b.R(124,126,156,14,'#c9a583',V)
    for x,k in((254,26),(232,38),(206,50),(132,30),(150,44),(172,58)):
        y=126;b.P([(x,y)]+[(x+k*.9*(t/8),y-k*math.sin(t/8*math.pi/2)) for t in range(9)]+[(x+k*.95,y-k*.4),(x+k*.6,y)],w,V);b.P([(x+k*.88,y-k+2),(x+k*.92,y-k*.4),(x+k*.6,y-1),(x+k*.5,y-1),(x+k*.7,y-k*.5)],s)
    b.co(150,'#97cd74','#70a95a','#bde896');b.xanh(304,150,22)
    x,y=30,150;m='#b5794a';b.L([(x-7,y-4),(x-16,y+1),(x-24,y)],m,4);b.P([(x+3,y-33),(x+2,y-42),(x+6,y-35)],m,V);b.P([(x+7,y-34),(x+8,y-42),(x+10,y-33)],m,V);b.L([(x+3,y-20),(x+5,y-28)],m,6);b.E(x,y-12,9,12,m,V);b.E(x+6,y-30,6,5,m,V);b.R(x+8,y-32,2,2,'#2a2233');b.R(x-4,y,14,3,m,V);b.L([(x+6,y-18),(x+12,y-14)],m,3);b.E(x+3,y-9,5,5,'#e3b98c')
    return b.im
def iceland(n):
    b=B(n,sky=('#7fb0dc','#f3dcea'),skyd=('#0e1640','#1f4a66'))
    ov=Image.new('RGBA',(W,H));d=ImageDraw.Draw(ov)
    for k,(m,y0,a) in enumerate((((90,255,180),18,170 if n else 80),((90,200,255),34,130 if n else 60),((210,120,255),8,120 if n else 60))):
        for x in range(0,W,2):
            y=y0+14*math.sin(x/38+k*2)+6*math.sin(x/15+k);h=34+10*math.sin(x/23+k)
            for j in range(0,int(h),2):d.rectangle((x,y+j,x+1,y+j+1),fill=m+(int(a*(1-j/h)*(.6+.4*math.sin(x/5+k)**2)),))
    b.im.paste(ov,(0,0),ov)
    for p in([(0,120),(40,62),(70,94),(108,48),(150,120)],[(120,120),(180,70),(214,100),(262,44),(330,120)]):b.P(p,'#6f88b0')
    for x,y,k in((40,62,18),(108,48,22),(180,70,16),(262,44,26)):b.P([(x,y),(x-k*.7,y+k),(x-k*.4,y+k*.85),(x,y+k*1.4),(x+k*.4,y+k*.9),(x+k*.8,y+k)],'#f7fbff')
    b.nuoc(116,14,'#5f9cc4','#a9d6ec',26);b.hill(130,3,'#e4eef8',50);b.hill(146,3,'#f5f9ff',60,2)
    for x,m in((188,'#d8453b'),(230,'#f0c23c'),(272,'#3f86db')):b.R(x,122,30,24,m,V);b.P([(x-4,122),(x+15,104),(x+33,122)],'#6fa75c',V);b.P([(x-1,119),(x+15,104),(x+30,119),(x+15,110)],'#ffffff');b.G(x+5,128,7,8);b.R(x+18,130,8,16,'#fff6e6',V)
    for x,y,h in((14,152,58),(34,156,40),(104,152,44),(310,154,60)):b.thong(x,y,h,tuyet=True)
    x,y=64,150;b.E(x,y-6,13,11,'#ffffff','#9fb4cf');b.E(x,y-24,9,8,'#ffffff','#9fb4cf');b.R(x-4,y-27,2,2,'#2a2233');b.R(x+3,y-27,2,2,'#2a2233');b.P([(x,y-23),(x+9,y-21),(x,y-20)],'#f0862e');b.R(x-9,y-18,18,4,'#d63f55');b.R(x-7,y-34,14,3,'#3b3542');b.R(x-5,y-42,10,9,'#3b3542');b.L([(x-12,y-8),(x-21,y-15)],'#6b4630',2);b.L([(x+12,y-8),(x+21,y-16)],'#6b4630',2)
    for _ in range(40):b.R(b.r.randrange(W),b.r.randrange(156,H),4,1,'#cfdcef')
    return b.im
def truongthanh(n):
    b=B(n,sky=('#ffd3a6','#fff1d6'));b.troi(70,38,'#ff8560');b.may(140,34,.9);b.may(220,24,.7)
    b.hill(86,9,'#b7b0c4',36,1);b.hill(100,9,'#cf9a78',42,2);b.hill(118,8,'#d9824f',36,4);b.hill(138,6,'#b8683f',40,.5)
    P=[(322,44),(286,66),(250,58),(214,82),(176,74),(140,98),(98,96),(60,122),(0,140)]
    for i in range(len(P)-1):
        (x1,y1),(x2,y2)=P[i],P[i+1];h=11*(1+i*.16);b.P([(x1,y1),(x2,y2),(x2,y2+h+2),(x1,y1+h)],'#cdb596',V);b.P([(x1,y1+h*.6),(x2,y2+h*.6),(x2,y2+h+2),(x1,y1+h)],'#a78e74')
        N=int(abs(x1-x2)/5)
        for j in range(N):b.R(x1+(x2-x1)*j/N-2,y1+(y2-y1)*j/N-3,3,4,'#dcc7a8',V)
    for i in(1,3,5,7):
        x,y=P[i];k=.8+i*.12;w=int(18*k);h=int(24*k);b.R(x-w/2,y-h*.7,w,h,'#cdb596',V);b.R(x+w/2-5,y-h*.7+1,4,h-2,'#a78e74');b.G(x-w/4,y-h*.35,4,6,'#6b4f3c');b.G(x+w/8-1,y-h*.35,4,6,'#6b4f3c');b.P([(x-w*.75,y-h*.7),(x-w*.4,y-h*1.05),(x+w*.4,y-h*1.05),(x+w*.75,y-h*.7)],'#8f4a3c',V)
    for x,y,r,m in((20,146,14,0),(96,148,12,1),(126,142,12,1),(200,132,13,0),(240,126,12,1),(290,120,14,0),(306,146,18,1),(160,146,12,0)):b.cay(x,y,r,*(('#f0862e','#c25a1f','#ffc06a') if m else ('#e0503c','#a8332c','#ff8f6b')))
    b.co(150,'#d6b567','#b08f45','#ecd48c',70,('#e0503c','#f0862e','#ffffff'))
    return b.im
def matrang(n):
    b=B(False,sky=('#0c0f2c','#2b2560') if not n else ('#05060f','#14123a'));r=b.r
    for _ in range(140):
        x,y=r.randrange(W),r.randrange(150);b.d.point((x,y),r.choice(['#ffffff','#b9c4ff','#ffe3b0']))
        if r.random()<.1:b.d.point([(x+1,y),(x-1,y),(x,y+1),(x,y-1)],'#8f9ae0')
    ov=Image.new('L',(W,H));ImageDraw.Draw(ov).ellipse((212,18,280,86),fill=255);e=Image.new('RGB',(W,H),'#3f8fdb');d=ImageDraw.Draw(e)
    for p in([(220,34),(240,22),(252,32),(244,46),(230,52),(222,48)],[(256,50),(276,44),(284,60),(270,76),(258,66)],[(228,66),(240,62),(244,78),(234,84)]):d.polygon(p,fill='#6fbf62')
    for q in((214,40,236,43),(236,56,262,59),(250,28,276,31),(226,74,250,76)):d.rectangle(q,fill='#eaf6ff')
    sh=Image.new('L',(W,H),150);ImageDraw.Draw(sh).ellipse((200,8,268,76),fill=0);e.paste((10,10,50),(0,0),sh);b.im.paste(e,(0,0),ov)
    b.E(62,42,15,15,'#f0b878');b.E(58,38,10,9,'#f7cf98');b.d.line([(38,50),(86,34)],fill='#ffe3b0',width=3)
    b.hill(120,5,'#8c8aa8',40);b.hill(142,4,'#b4b2c8',60,2)
    for x,y,w in((40,140,18),(230,134,22),(296,126,14),(80,166,26),(180,178,30),(280,172,24),(24,190,20)):b.E(x,y,w,w*.3,'#918fae');b.E(x,y+1.5,w-2,w*.3-2,'#a3a1bc')
    x=152;b.P([(x-12,108),(x-24,134),(x-12,130)],'#e0503c',V);b.P([(x+12,108),(x+24,134),(x+12,130)],'#e0503c',V);b.P([(x-12,130),(x-12,76),(x,50),(x+12,76),(x+12,130)],'#f4f4fa',V);b.P([(x+4,129),(x+4,62),(x+11,77),(x+11,129)],'#cfd0e0');b.P([(x-10,74),(x,50),(x+10,74)],'#e0503c',V);b.E(x,90,6,6,'#6fd0f0',V);b.R(x-7,130,14,5,'#55566e',V)
    b.R(96,96,2,42,'#e8e8f0');b.R(98,96,26,16,'#d8302a');b.P([(111,99),(113,103),(117,103),(114,106),(115,110),(111,107),(107,110),(108,106),(105,103),(109,103)],'#ffd23f')
    x,y=34,112;b.vom((x-8,y-12,x+8,y+6),180,360,'#c9f4ff',V);b.E(x,y-5,3,3,'#6fbf62');b.E(x,y,13,5,'#9fe0a8',V)
    return b.im
def lang(n):
    im=Image.open('C:/Users/Beluga/Desktop/OntapApp-rv/ios/On/Resources/Vuon/lang_%s.png'%('toi' if n else 'ngay')).convert('RGB');return im.crop((0,0,220,140)).resize((320,204),0)
NOI=[('Làng Mochi',lang,'hoa'),('Núi Phú Sĩ, Nhật',fuji,'hoa'),('Tokyo, Nhật',tokyo,'mua'),('Maine, Mỹ',maine,'chim'),('New York, Mỹ',newyork,'la'),('Paris, Pháp',paris,'hoa'),('London, Anh',london,'mua'),('Santorini, Hy Lạp',hylap,'chim'),
('Giza, Ai Cập',aicap,'cat'),('Cối xay gió, Hà Lan',halan,'hoa'),('Lâu đài Bayern, Đức',duc,'la'),('Vịnh Hạ Long',halong,'chim'),('Hội An',hoian,'den'),('Sydney, Úc',uc,'chim'),('Iceland',iceland,'tuyet'),('Vạn Lý Trường Thành',truongthanh,'la'),('Mặt Trăng',matrang,'sao')]
if __name__=='__main__':
    out=[];pv=Image.new('RGB',(4*322,9*206))
    def uri(im):
        f=io.BytesIO();im.quantize(48,dither=0).save(f,'PNG',optimize=True);return 'data:image/png;base64,'+base64.b64encode(f.getvalue()).decode()
    for i,(t,f,h) in enumerate(NOI):
        a,c=f(False),f(True);out.append([t,h,uri(a),uri(c)])
        if i:pv.paste(a,(((i-1)%4)*322,((i-1)//4)*206));pv.paste(c,(((i-1)%4)*322,(4+(i-1)//4)*206))
    json.dump(out,open('noi.json','w'),ensure_ascii=False);pv.crop((0,0,1288,824)).save('noi.png');pv.crop((0,824,1288,1648)).save('noid.png');print(sum(len(x[2])+len(x[3]) for x in out))
