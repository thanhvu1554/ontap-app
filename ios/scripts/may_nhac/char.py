import sys,re,io,base64,json
sys.path.insert(0,"..")
from pet_pixel import *
from PIL import Image
SRC=open(sys.argv[1],encoding='utf-8').read()
L=dict(re.findall(r'"(\w+)":\s*"([^"]{40,})"',SRC))
def lop(t):
    g=rong()
    for y,h in enumerate(L[t].split('/')):
        for x,c in enumerate(h):
            if y<H and x<W: g[y][x]=c
    return g
def mat(kieu,k='k',w='W',ma='p'):
    g=rong()
    if kieu=='mo':
        to(g,guong(rect(9,20,11,23)),k); to(g,{(10,21),(21,21),(9,20),(20,20)},w)
    elif kieu=='nham': to(g,guong({(8,22),(9,23),(10,23),(11,23),(12,22)}),k)
    else: to(g,guong({(8,23),(9,22),(10,21),(11,22),(12,23)}),k)
    if ma: to(g,guong(rect(6,24,8,25)),ma)
    return g
CUOI=guong({(13,25),(14,26),(15,25)})
def dau(tai=()):
    g=rong()
    for s,n,v in tai: khoi(g,s,n,v)
    khoi(g,DAU,'b','o'); tr=DAU-mep(DAU)
    to(g,tr-sel(14.6,20.2,12,8.8,2.5),'s'); to(g,sel(9.5,16,2.6,1.1)&tr,'h'); to(g,{(6,18),(6,19)}&tr,'h')
    return g
TR=DAU-mep(DAU)
def doi(g,a,b): return [[b if c==a else c for c in h] for h in g]
def trong(g,y0,y1,x0=0,x1=31): return [(x,y) for y in range(y0,y1+1) for x in range(x0,x1+1) if g[y][x]!='.']

def gautruc(kh,ki):
    t=ve_than('gau',kh); t=doi(doi(t,'b','D'),'s','E')
    h=dau([(guong(sel(6.5,14,3.9,3.9)),'D','o')]); to(h,guong(sel(9.5,22.3,2.9,3.2)),'D')
    m=mat(ki); m=doi(m,'k','W') if ki!='mo' else m
    if ki=='mo': to(m,guong(rect(9,21,10,23)),'W');to(m,guong(rect(9,22,9,23)),'k');to(m,guong(rect(10,22,10,23)),'k');to(m,{(9,21),(22,21)},'k')
    to(m,rect(14,24,17,24),'k'); to(m,guong({(13,26),(14,27),(15,26)}),'k')
    d=rong(); to(d,poly([(18,13),(25,6),(27,8),(21,14)]),'g'); to(d,{(20,12),(21,11),(22,10),(23,9),(24,8)},'G')  # lá trúc
    return t,h,m,d
def canhcut(kh,ki):
    t=ve_than('cu',kh); t=doi(t,'d','w'); h=dau()
    to(h,(guong(sel(10.5,23.5,5.6,5.6))|sel(15.5,26,6,4))&TR,'w')
    m=mat(ki); to(m,rect(14,24,17,24),'f'); to(m,{(15,25),(16,25)},'F')
    d=rong(); to(d,rect(6,11,25,12)|sel(15.5,11,9,6)&{(x,y) for x in range(32) for y in range(12)},'r')
    to(d,rect(6,12,25,13),'R'); to(d,sel(15.5,4.5,2.6,2.6),'W'); to(d,{(x,9) for x in range(8,24,2)},'W')
    return t,h,m,d
def vit(kh,ki):
    t=ve_than('cu',kh); t=doi(t,'d','w'); to(t,poly([(23,36),(28,31+kh),(28,36),(25,38)]),'b')
    h=dau(); to(h,poly([(14,14),(12,8),(15,10),(17,6),(18,10),(21,9),(18,14)]),'b'); to(h,{(12,8),(13,9),(16,7),(17,6),(20,9),(21,9)},'o')
    m=mat(ki); khoi(m,sel(15.5,25.5,4.6,2.3),'f','F')
    if ki=='cuoi': to(m,rect(13,26,18,26),'m')
    else: to(m,rect(12,25,19,25),'F')
    return t,h,m
def kygiong(kh,ki):
    t=ve_than('meo',kh); r=set()
    for y0,y1 in ((18,11),(22,17),(26,24)):
        for i in range(7): r|={(6-i,y0+round((y1-y0)*i/6)),(6-i,y0+1+round((y1-y0)*i/6)),(6-i,y0-1+round((y1-y0)*i/6))}
    h=dau([(guong(r),'q','Q')])
    to(h,{(12,15),(19,16),(16,17),(22,18)},'d')
    m=mat(ki,ma='q'); to(m,rect(12,26,19,26)|guong({(11,25)}),'k')
    if ki=='cuoi': to(m,rect(13,27,18,27),'m');to(m,rect(14,28,17,28),'n')
    return t,h,m
def rong_(kh,ki):
    t=rong(); khoi(t,guong(poly([(8,33),(1,26+kh*2),(0,32),(3,34),(3,37),(8,36)])),'v','o')
    u=ve_than('meo',kh)
    for x,y in trong(u,0,39): t[y][x]=u[y][x]
    to(t,{(13,33),(14,33),(15,33),(16,33),(17,33),(18,33),(13,35),(14,35),(15,35),(16,35),(17,35),(18,35)},'d')
    h=dau([(guong(poly([(7,16),(5,7),(8,6),(12,14)])),'y','Y'),(poly([(12,14),(15.5,7),(16.5,7),(20,14)]),'r','R')])
    m=mat(ki); to(m,sel(15.5,25.6,4.6,2.8),'w'); to(m,{(13,24),(18,24)},'o'); to(m,rect(13,26,18,26)|guong({(12,25)}),'k')
    if ki!='mo': to(m,{(13,27),(18,27)},'W')
    return t,h,m
def ma(kh,ki):
    s=sel(15.5,22,11,14,2.3)&{(x,y) for x in range(32) for y in range(29)}
    s|={(x,y) for x in range(5,27) for y in range(28,36) if y<34+(2 if ((x+kh*3)//3)%2 else 0)}
    s|=guong(sel(4,28-kh,2.4,2)); g=rong(); khoi(g,s,'b','o'); tr=s-mep(s)
    to(g,{p for p in tr if p[0]>=23 or p[1]>=32},'s'); to(g,sel(10,13,3,1.4)&tr,'h')
    m=mat(ki); to(m,(rect(14,25,17,27) if ki!='nham' else rect(15,25,16,26)),'m')
    if ki!='nham': to(m,{(15,27),(16,27)},'n')
    d=rong(); to(d,poly([(18,12),(20,5),(22,12)])|poly([(22,12),(28,8),(27,15)])|poly([(22,12),(16,8),(17,15)]),'q'); to(d,rect(21,10,23,13),'Q')
    return g,m,d
def capy(kh,ki):
    t=ve_than('gau',kh); H2=sel(15.5,21.5,12,8.7,4); g=rong(); khoi(g,guong(sel(6.5,13.5,2.4,2.4)),'b','o'); khoi(g,H2,'b','o')
    tr=H2-mep(H2); to(g,{p for p in tr if p[0]>=25},'s'); to(g,rect(6,15,11,15)&tr,'h')
    m=mat(ki,ma=None); m=[['.']*W]*2+m[:-2]; m=m[4:]+[['.']*W for _ in range(4)]  # mắt cao
    m=[h[:] for h in m]
    to(m,sel(15.5,26,7.4,4,3),'d'); to(m,rect(12,23,13,24)|rect(18,23,19,24),'k'); to(m,guong({(13,27),(14,28),(15,28)}),'k'); to(m,guong(rect(5,24,6,25)),'p')
    d=rong(); khoi(d,sel(15.5,8.5,4.6,4.4),'f','F'); to(d,{(13,6),(14,6),(13,7)},'y'); to(d,{(15,4),(16,3),(17,3),(18,2),(19,2),(18,3)},'G')
    return t,g,m,d
def robot(kh,ki):
    t=rong(); khoi(t,rect(9,28,22,35),'b','o'); khoi(t,guong(rect(10,35,13,38)),'s','o'); khoi(t,guong(rect(6,29+kh,9,33+kh)),'s','o')
    to(t,rect(13,30,18,33),'C'); to(t,{(14,32),(15,31),(16,32),(17,31)},'g')
    h=rong(); to(h,rect(15,8,16,13),'o'); khoi(h,sel(15.5,6,2.6,2.6),'r','R'); to(h,{(15,5)},'W')
    khoi(h,guong(rect(2,19,5,24)),'y','Y'); s=rect(4,13,27,29)-{(4,13),(27,13),(4,29),(27,29)}; khoi(h,s,'b','o'); to(h,rect(6,14,25,14),'h'); to(h,rect(25,15,26,28),'s')
    to(h,rect(7,16,24,27),'C'); m=mat(ki,k='t',w='W',ma=None); to(m,guong(rect(8,25,9,25)),'q'); to(m,CUOI if ki!='nham' else rect(14,25,17,25),'t')
    return t,h,m
def cu_(l,phu=()):
    def f(kh,ki): return (ve_than(l,kh),ve_dau(l),ve_mat(l,ki))+tuple(lop(x) for x in phu)
    return f
def P(*m): return m
DS=[('Mochi',cu_('meo',('deo_khan','doi_mam')),LONG['cam']),('Bông',cu_('tho',('doi_no',)),LONG['kem']),('Gấu Mọt',cu_('gau',('deo_kinh',)),LONG['nau']),
('Cú Mèo',cu_('cu',('doi_cuNhan',)),LONG['tim']),('Cáo Con',cu_('cao',('deo_noCo',)),('7a2f1c','E8743B','C9582A','FFA066','FFF3E4','A8431D')),
('Ếch Ộp',cu_('ech',('deo_khan',)),LONG['xanh']),('Chuột Nhắt',cu_('chuot',('doi_len',)),LONG['khoi']),
('Trúc',gautruc,('2f2a38','FBF8F2','E2DCD6','FFFFFF','FFFFFF','CDBBA6')),('Buốt',canhcut,('1f2b47','45609A','34497A','6C88C4','FFFFFF','34497A')),
('Quạc',vit,('A8741A','FFDB57','F0BC36','FFEFA0','FFF6D0','F0BC36')),('Kẹo',kygiong,('A24A78','FFC4DC','F0A0C2','FFE2EE','FFF2F8','E57FAE')),
('Rồng Ớt',rong_,('1E5A5A','4FC0B0','38998F','8CE0D2','F6F0C8','D9CC8A')),('Ma Ú',ma,('6E6AA8','F4F1FF','D3CDF2','FFFFFF','FFFFFF','D3CDF2')),
('Capy',capy,('4E3524','B58257','966743','CFA077','E3C39C','8A5E40')),('Bíp Bíp',robot,('3C4658','C3D0DE','94A4B8','EEF5FB','FFFFFF','7C8CA2'))]
EX={'D':'4A4454','E':'38323F','t':'7DF5E6'}
def ghep(gs,pal,dy):
    im=Image.new('RGBA',(W,H)); M={**MAU,**EX,**dict(zip('obshwd',pal))}
    for i,g in enumerate(gs):
        d=dy if i else 0
        for y in range(H):
            for x in range(W):
                c=g[y][x]
                if c!='.' and c in M and y+d<H: im.putpixel((x,y+d),tuple(int(M[c][k:k+2],16) for k in(0,2,4))+(255,))
    return im
sh=Image.new('RGBA',(160,40*len(DS)))
for r,(n,f,p) in enumerate(DS):
    for i,(kh,ki,dy) in enumerate(((0,'mo',0),(1,'mo',1),(0,'cuoi',0),(1,'cuoi',1),(0,'nham',1))):
        gs=list(f(kh,ki))
        if n=='Mochi': gs=[gs[0],gs[3],gs[1],gs[2],gs[4]]
        sh.paste(ghep(gs,p,dy),(i*32,r*40))
