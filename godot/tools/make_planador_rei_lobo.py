## SKIN "REI LOBO" DO PLANADOR, feita toda em código: asa preta com lascas vermelho-escuras, três garras vermelhas
## de cada lado e o lobo coroado no meio; borda de ataque vermelha com filete branco e pontas vermelhas em dentes;
## aletas vermelhas com coroa branca; tanques pretos com faixas vermelhas, filete branco e coroa; nariz com olho de
## fera, sobrancelha brava e garras; anel da hélice, aros das rodas, cubo e pontas das pás vermelhos; chassi preto.
##
## A malha do planador é uma peça só, com o atlas picado (fotogrametria), então a pintura é feita texel por texel:
## cada triângulo é rasterizado no espaço da textura para saber a posição 3D e a normal de cada texel, e as peças
## (asa, aletas, tanques, nariz, anel, rodas, hélice) são achadas pela posição. No jogo a skin só troca as texturas
## do material (veh_skin.gd, apply_glider), então não custa nada a mais.
##
## Uso (na pasta godot/):
##   godot --headless --path . -s tools/export_glider_uv.gd -- <pasta temporária>
##   python3 tools/make_planador_rei_lobo.py <pasta temporária> assets/vehicles/skins/
## Saída: planador_rei_lobo_cor.png (2048, cor) e planador_rei_lobo_orm.png (1024: R oclusão, G aspereza, B metal)
import numpy as np, sys, os, time
from PIL import Image, ImageDraw, ImageFilter
if len(sys.argv) < 3:
    sys.exit('uso: make_planador_rei_lobo.py <pasta da malha> <pasta de saída>')
D = sys.argv[1].rstrip('/') + '/'
OUT = sys.argv[2].rstrip('/') + '/'
GD = os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/'
os.makedirs(OUT, exist_ok=True)
T0 = time.time()
S = 2048

# ================= 1. rasterização: posição 3D, normal e peça (1 corpo, 2 hélice) de cada texel =================
pos = np.zeros((S, S, 3), np.float32); nrm = np.zeros((S, S, 3), np.float32); part = np.zeros((S, S), np.int8)
def raster(nm, pid, tol):
    V=np.fromfile(D+nm+'_v.bin',dtype=np.float32).reshape(-1,8)
    I=np.fromfile(D+nm+'_i.bin',dtype=np.int32).reshape(-1,3)
    P=V[:,0:3]; N=V[:,3:6]; T=V[:,6:8]*S-0.5
    A=T[I[:,0]]; B=T[I[:,1]]; C=T[I[:,2]]
    lo=np.floor(np.minimum(np.minimum(A,B),C)-tol).astype(int)
    hi=np.ceil(np.maximum(np.maximum(A,B),C)+tol).astype(int)
    lo=np.clip(lo,0,S-1); hi=np.clip(hi,0,S-1)
    ext=np.maximum(hi[:,0]-lo[:,0],hi[:,1]-lo[:,1])+1
    done=0
    for k in [2,4,8,16,32,64,128,256,512,2048]:
        sel=np.where((ext<=k)&(ext>(k//2 if k>2 else 0)))[0]
        if len(sel)==0: continue
        for s0 in range(0,len(sel),max(1,4000000//(k*k))):
            idx=sel[s0:s0+max(1,4000000//(k*k))]
            gx=lo[idx,0][:,None,None]+np.arange(k)[None,None,:]
            gy=lo[idx,1][:,None,None]+np.arange(k)[None,:,None]
            px=gx.astype(np.float32); py=gy.astype(np.float32)
            a=A[idx][:,None,None,:]; b=B[idx][:,None,None,:]; c=C[idx][:,None,None,:]
            def edge(p0,p1):
                # distância com sinal (em texels) do ponto à aresta p0->p1
                ex=p1[...,0]-p0[...,0]; ey=p1[...,1]-p0[...,1]
                L=np.sqrt(ex*ex+ey*ey)+1e-9
                return ((px-p0[...,0])*ey-(py-p0[...,1])*ex)/L, ((px-p0[...,0])*ey-(py-p0[...,1])*ex)
            d0,w0=edge(b,c); d1,w1=edge(c,a); d2,w2=edge(a,b)
            area=w0+w1+w2
            sgn=np.sign(area); sgn[sgn==0]=1
            d0=d0*sgn; d1=d1*sgn; d2=d2*sgn
            ins=(d0>=-tol)&(d1>=-tol)&(d2>=-tol)&(gx<S)&(gy<S)&(gx<=hi[idx,0][:,None,None])&(gy<=hi[idx,1][:,None,None])
            ar=np.where(np.abs(area)<1e-12,1e-12,area)
            l0=np.clip(w0/ar,0,1); l1=np.clip(w1/ar,0,1); l2=np.clip(w2/ar,0,1)
            ls=l0+l1+l2+1e-9; l0/=ls; l1/=ls; l2/=ls
            ti,yy,xx=np.nonzero(ins)
            X=gx[ti,0,xx]; Y=gy[ti,yy,0]
            if tol>0:
                free=part[Y,X]==0
                ti=ti[free]; yy=yy[free]; xx=xx[free]; X=X[free]; Y=Y[free]
            tri=idx[ti]
            L0=l0[ti,yy,xx][:,None]; L1=l1[ti,yy,xx][:,None]; L2=l2[ti,yy,xx][:,None]
            pos[Y,X]=P[I[tri,0]]*L0+P[I[tri,1]]*L1+P[I[tri,2]]*L2
            n=N[I[tri,0]]*L0+N[I[tri,1]]*L1+N[I[tri,2]]*L2
            nrm[Y,X]=n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-9)
            part[Y,X]=pid
            done+=len(idx)
for tol in [0.0, 0.75]:      # primeiro os texels dentro dos triângulos, depois a borda (só onde ficou vazio)
    raster('glider_body', 1, tol)
    raster('glider_prop', 2, tol)

# ================= 2. mapa de altura do topo (y máximo por célula x, z): acha a asa =================
def heightfield():
    V = np.fromfile(D + 'glider_body_v.bin', dtype=np.float32).reshape(-1, 8)
    I = np.fromfile(D + 'glider_body_i.bin', dtype=np.int32).reshape(-1, 3)
    P = V[:, 0:3]
    res = 0.02
    x0, z0 = -3.85, -2.7
    W = int(7.7 / res) + 1; H = int(5.4 / res) + 1
    top = np.full((H, W), -1.0)
    A = P[I[:, 0]]; B = P[I[:, 1]]; Cc = P[I[:, 2]]
    for s in np.linspace(0, 1, 7):
        for t in np.linspace(0, 1, 7):
            if s + t > 1: continue
            Q = A + (B - A) * s + (Cc - A) * t
            ix = ((Q[:, 0] - x0) / res).astype(int); iz = ((Q[:, 2] - z0) / res).astype(int)
            np.maximum.at(top, (iz, ix), Q[:, 1])
    for k in range(3):      # preenche buracos pequenos (máximo dos vizinhos)
        pad = np.pad(top, 1, constant_values=-1)
        nb = np.max([pad[1 + dy:H + 1 + dy, 1 + dx:W + 1 + dx] for dy in (-1, 0, 1) for dx in (-1, 0, 1)], axis=0)
        top = np.where(top < 0, nb, top)
    return top
top = heightfield()

# ================= 3. arte: cabeça de lobo de frente com coroa, e a coroa sozinha =================
def P(pts):     # [-1,1] -> pixels (0,9: sobra espaço para a borda)
    return [((x*0.9+1)*S/2,(y*0.9+1)*S/2) for x,y in pts]
def mir(pts):   # metade esquerda -> as duas metades (polígono fechado simétrico)
    return pts+[(-x,y) for x,y in reversed(pts)]
def both(pts):  # peça da esquerda e o espelho dela
    return [pts,[(-x,y) for x,y in pts]]

WHITE=(238,238,236); LIGHT=(200,202,204); MID=(150,152,156); DARK=(88,90,96); INK=(12,12,14)
RED=(214,16,22); DRED=(120,6,10); MOUTH=(70,4,8); EYE=(255,40,24); EYE2=(255,210,90)

silh=mir([(0,-0.50),(-0.16,-0.50),(-0.25,-0.53),(-0.50,-0.99),(-0.63,-0.30),(-0.82,-0.22),(-0.69,-0.10),
          (-0.92,0.03),(-0.71,0.13),(-0.88,0.29),(-0.63,0.33),(-0.74,0.51),(-0.46,0.51),(-0.51,0.67),
          (-0.30,0.63),(-0.24,0.83),(-0.10,0.95),(0,0.97)])
crown=mir([(0,-0.555),(-0.27,-0.555),(-0.315,-0.86),(-0.22,-0.72),(-0.155,-0.935),(-0.075,-0.74),(0,-1.0)])

def lobo(size=1024, border=True):
    im=Image.new('RGBA',(S,S),(0,0,0,0))
    d=ImageDraw.Draw(im)
    if border:
        # contorno: borda vermelha e linha preta (destaca no preto e no vermelho da asa)
        m=Image.new('L',(S,S),0); ImageDraw.Draw(m).polygon(P(silh),fill=255); ImageDraw.Draw(m).polygon(P(crown),fill=255)
        r=m.filter(ImageFilter.MaxFilter(61)); k=m.filter(ImageFilter.MaxFilter(29))
        im.paste((*RED,255),(0,0),r); im.paste((*INK,255),(0,0),k)
    d.polygon(P(silh),fill=LIGHT)
    # facetas claras (testa, focinho) e escuras (bochechas de fora, queixo)
    for f in both([(0,-0.50),(-0.16,-0.50),(-0.13,-0.05),(0,0.02)]): d.polygon(P(f),fill=WHITE)
    for f in both([(-0.16,-0.50),(-0.25,-0.53),(-0.40,-0.30),(-0.52,-0.12),(-0.13,-0.05)]): d.polygon(P(f),fill=(222,223,224))
    for f in both([(-0.63,-0.30),(-0.82,-0.22),(-0.69,-0.10),(-0.92,0.03),(-0.71,0.13),(-0.88,0.29),(-0.63,0.33),(-0.74,0.51),(-0.46,0.51),(-0.42,0.30),(-0.55,0.05)]): d.polygon(P(f),fill=MID)
    for f in both([(-0.55,0.05),(-0.42,0.30),(-0.46,0.51),(-0.30,0.52),(-0.16,0.30),(-0.30,0.12)]): d.polygon(P(f),fill=(178,180,184))
    for f in both([(-0.46,0.51),(-0.51,0.67),(-0.30,0.63),(-0.24,0.83),(-0.30,0.55)]): d.polygon(P(f),fill=DARK)
    # orelhas: dentro vermelho escuro
    for f in both([(-0.29,-0.52),(-0.48,-0.86),(-0.56,-0.37)]): d.polygon(P(f),fill=DRED)
    for f in both([(-0.33,-0.52),(-0.47,-0.76),(-0.52,-0.42)]): d.polygon(P(f),fill=(170,10,16))
    # focinho (ponte clara) e laterais
    for f in both([(-0.10,0.0),(-0.135,0.34),(0,0.31),(0,0.02)]): d.polygon(P(f),fill=WHITE)
    for f in both([(-0.135,0.15),(-0.31,0.30),(-0.31,0.52),(-0.17,0.52),(-0.135,0.34)]): d.polygon(P(f),fill=LIGHT)
    # rugas do rosnado
    for yy in (0.14,0.20,0.26):
        for f in both([(-0.10,yy),(0,yy+0.045),(0,yy+0.07),(-0.10,yy+0.025)]): d.polygon(P(f),fill=DARK)
    # sobrancelhas bravas e olhos vermelhos
    for f in both([(-0.57,-0.13),(-0.13,-0.03),(-0.085,0.045),(-0.17,0.05),(-0.53,-0.05)]): d.polygon(P(f),fill=INK)
    for f in both([(-0.47,-0.02),(-0.17,0.055),(-0.25,0.13),(-0.41,0.10)]): d.polygon(P(f),fill=INK)
    for f in both([(-0.44,0.0),(-0.20,0.06),(-0.26,0.11),(-0.40,0.085)]): d.polygon(P(f),fill=EYE)
    for f in both([(-0.37,0.035),(-0.25,0.07),(-0.33,0.075)]): d.polygon(P(f),fill=EYE2)
    # nariz
    d.polygon(P(mir([(0,0.305),(-0.135,0.33),(-0.13,0.375),(-0.06,0.435),(0,0.45)])),fill=INK)
    d.polygon(P(mir([(0,0.325),(-0.07,0.34),(-0.03,0.36),(0,0.355)])),fill=(70,70,76))
    # boca aberta: lábios pretos, dentro vermelho escuro, presas brancas
    d.polygon(P(mir([(0,0.515),(-0.20,0.50),(-0.31,0.53),(-0.27,0.67),(-0.13,0.87),(0,0.89)])),fill=INK)
    d.polygon(P(mir([(0,0.55),(-0.19,0.54),(-0.26,0.565),(-0.23,0.66),(-0.12,0.83),(0,0.85)])),fill=MOUTH)
    for f in both([(-0.27,0.55),(-0.17,0.55),(-0.215,0.76)]): d.polygon(P(f),fill=WHITE)
    for f in both([(-0.15,0.55),(-0.085,0.55),(-0.118,0.63)]): d.polygon(P(f),fill=WHITE)
    for f in both([(-0.075,0.55),(0,0.55),(-0.038,0.615)]): d.polygon(P(f),fill=WHITE)
    for f in both([(-0.21,0.84),(-0.13,0.84),(-0.17,0.69)]): d.polygon(P(f),fill=WHITE)
    for f in both([(-0.10,0.86),(-0.04,0.86),(-0.07,0.78)]): d.polygon(P(f),fill=(220,220,220))
    d.polygon(P(mir([(0,0.875),(-0.13,0.87),(-0.10,0.95),(0,0.97)])),fill=MID)
    # coroa vermelha com contorno e pedras brancas
    d.polygon(P(crown),fill=RED)
    d.line(P(crown+[crown[0]]),fill=WHITE,width=int(S*0.012),joint='curve')
    d.line(P([(-0.285,-0.625),(0.285,-0.625)]),fill=WHITE,width=int(S*0.01))
    for xx,yy in ((-0.315,-0.86),(-0.155,-0.935),(0,-1.0),(0.155,-0.935),(0.315,-0.86)):
        r=0.028; d.ellipse(P([(xx-r,yy-r),(xx+r,yy+r)]),fill=WHITE)
    for xx in (-0.17,0,0.17):
        r=0.022; d.ellipse(P([(xx-r,-0.59-r),(xx+r,-0.59+r)]),fill=(255,214,90))
    return im.resize((size,size),Image.LANCZOS)

def coroa(size=512, col=(245,245,245)):
    im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
    c2=[(x*1.9,(y+0.78)*1.9) for x,y in crown]
    d.polygon(P(c2),fill=col)
    for xx,yy in ((-0.315,-0.86),(-0.155,-0.935),(0,-1.0),(0.155,-0.935),(0.315,-0.86)):
        r=0.05; X,Y=xx*1.9,(yy+0.78)*1.9; d.ellipse(P([(X-r,Y-r),(X+r,Y+r)]),fill=col)
    d.line(P([(-0.285*1.9,(-0.625+0.78)*1.9),(0.285*1.9,(-0.625+0.78)*1.9)]),fill=(0,0,0,0),width=int(S*0.02))
    return im.resize((size,size),Image.LANCZOS)

LOBO = lobo()
COROA = coroa()

# ================= 4. pintura =================
c0 = np.asarray(Image.open(GD + 'assets/vehicles/glider_0.jpg').convert('RGB')).astype(np.float32) / 255
o0 = np.asarray(Image.open(GD + 'assets/vehicles/glider_1.jpg').convert('RGB').resize((S, S), Image.BILINEAR)).astype(np.float32) / 255
x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
nx, ny, nz = nrm[..., 0], nrm[..., 1], nrm[..., 2]
body = part == 1
prop = part == 2
lum = c0 @ np.array([0.3, 0.59, 0.11], np.float32)
mx = c0.max(-1); mn = c0.min(-1); sat = (mx - mn) / np.maximum(mx, 1e-3)
orange = (c0[..., 0] > c0[..., 1] * 1.25) & (c0[..., 1] >= c0[..., 2]) & (sat > 0.4) & (mx > 0.25)

def srgb(c):
    return np.array(c, np.float32) / 255

BLACK = srgb((14, 14, 17)); RED = srgb((204, 14, 22)); RED2 = srgb((236, 34, 34)); DRED = srgb((112, 6, 10))
WHITE = srgb((236, 236, 233))

# ---------------- peças ----------------
ix = np.clip(((x + 3.85) / 0.02).astype(int), 0, top.shape[1] - 1)
iz = np.clip(((z + 2.7) / 0.02).astype(int), 0, top.shape[0] - 1)
dtop = top[iz, ix] - y
sail = body & (y > 2.45) & (z > -1.8) & (dtop < 0.2)
wlet = body & (np.abs(x) > 3.35) & (np.abs(nx) > 0.6) & (y > 2.5)
PODS = [  # centro, eixo, meio comprimento, raio
    ((-0.612, 0.855, 0.662), (0.028, -0.076, 0.997), 0.58, 0.175),
    ((0.585, 0.814, 0.691), (-0.044, 0.006, 0.999), 0.58, 0.175),
    ((-0.773, 1.163, -0.628), (0.049, -0.084, 0.995), 0.63, 0.19),
    ((0.753, 1.151, -0.601), (-0.042, -0.083, 0.996), 0.63, 0.19),
]
nose = body & (x > -0.48) & (x < 0.5) & (y > 0.88) & (y < 1.36) & (z > 1.42) & (z < 2.5)
rc = np.sqrt(x ** 2 + (y - 1.944) ** 2)
cage = body & (z < -2.33) & (rc > 0.9) & (rc < 1.15)
WHEELS = [((1.65, 0.47, -1.618), 0.465, (1.40, 1.92)), ((-1.65, 0.47, -1.618), 0.465, (-1.92, -1.40)), ((0.0, 0.372, 2.235), 0.37, (-0.16, 0.16))]

col = np.zeros((S, S, 3), np.float32)
rough = np.full((S, S), 0.45, np.float32)
metal = np.full((S, S), 0.5, np.float32)

# chassi, motor, bancos, cabos: preto brilhante com o detalhe da textura original; laranja vira vermelho
fr = body.copy()
col[fr] = (0.05 + 0.3 * lum[fr] ** 1.2)[:, None] * np.array([1.0, 1.0, 1.08], np.float32)
o = fr & orange
col[o] = RED[None] * (0.55 + 0.9 * lum[o])[:, None]
rough[fr] = 0.42; metal[fr] = 0.55

# ---------------- desenho da asa (vista de cima, em metros da malha) ----------------
RES = 0.004
X0, Z1, Z0 = -3.85, 1.05, -1.8
PW, PH = int(7.7 / RES), int((Z1 - Z0) / RES)
SS = 2      # desenha em dobro e reduz (bordas lisas)

def to_px(px, pz):
    return ((px - X0) / RES * SS, (Z1 - pz) / RES * SS)

# borda de ataque / de fuga por coluna (do mapa de altura)
zc = -2.7 + (np.arange(top.shape[0]) + 0.5) * 0.02
M = (top > 2.45) & (zc[:, None] > -1.8)
cols = np.where(M.any(0))[0]
xle = -3.85 + (cols + 0.5) * 0.02
zle = np.array([zc[np.where(M[:, c])[0]].max() for c in cols])
zte = np.array([zc[np.where(M[:, c])[0]].min() for c in cols])
k = np.ones(5) / 5
zle = np.convolve(np.pad(zle, 2, mode='edge'), k, 'valid'); zte = np.convolve(np.pad(zte, 2, mode='edge'), k, 'valid')

def band(dr, z_of, a, b, fill):
    # faixa entre z_of(x)+a e z_of(x)+b ao longo de toda a envergadura
    up = [to_px(xx, zz + a) for xx, zz in zip(xle, z_of)]
    dn = [to_px(xx, zz + b) for xx, zz in zip(xle, z_of)]
    dr.polygon(up + dn[::-1], fill=fill)

def slash(dr, p0, p1, w, bend, fill, inner=None):
    # garra: curva com ponta fina nas duas pontas (mais grossa no primeiro terço)
    p0 = np.array(p0); p1 = np.array(p1)
    d = p1 - p0; L = np.linalg.norm(d); t_ = d / L; n_ = np.array([-t_[1], t_[0]])
    ts = np.linspace(0, 1, 48)
    c = p0[None] + np.outer(ts, d) + np.outer(4 * ts * (1 - ts) * bend, n_)
    wt = w * np.sin(np.pi * np.clip(ts, 0, 1) ** 0.7) ** 0.9
    L1 = c + n_[None] * wt[:, None] * 0.5; L2 = c - n_[None] * wt[:, None] * 0.5
    dr.polygon([to_px(*p) for p in L1] + [to_px(*p) for p in L2[::-1]], fill=fill)
    if inner:
        wt2 = wt * 0.36
        c2 = c - n_[None] * (wt * 0.12)[:, None]
        A1 = c2 + n_[None] * wt2[:, None] * 0.5; A2 = c2 - n_[None] * wt2[:, None] * 0.5
        dr.polygon([to_px(*p) for p in A1] + [to_px(*p) for p in A2[::-1]], fill=inner)

def zig_tip(dr, side, fill):
    # ponta da asa vermelha com borda em dentes
    xs = side * np.array([3.86, 3.86, 3.36, 3.22, 3.30, 3.14, 3.24, 3.08, 3.20, 3.06, 3.18, 3.35])
    zs = np.array([1.0, -1.0, -0.75, -0.55, -0.40, -0.25, -0.10, 0.05, 0.18, 0.32, 0.45, 0.70])
    dr.polygon([to_px(a, b) for a, b in zip(xs, zs)], fill=fill)

def design(bottom):
    im = Image.new('RGBA', (PW * SS, PH * SS), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    rng = np.random.default_rng(11 if bottom else 7)
    for i in range(90):
        # lascas finas e tortas, quase no sentido da envergadura (camuflagem de lascas)
        cx_ = rng.uniform(-3.5, 3.5); cz_ = rng.uniform(-1.55, 0.95)
        L_ = rng.uniform(0.18, 0.5); ang = rng.uniform(-0.45, 0.45) + (np.pi if cx_ < 0 else 0)
        d_ = np.array([np.cos(ang), np.sin(ang)]); n_ = np.array([-d_[1], d_[0]])
        w_ = L_ * rng.uniform(0.14, 0.26)
        c_ = np.array([cx_, cz_]); p0 = c_ - d_ * L_ / 2; p1 = c_ + d_ * L_ / 2
        k_ = rng.uniform(-0.15, 0.15) * L_
        pts = [p0, c_ + n_ * w_ * 0.5 + d_ * k_, p1, c_ - n_ * w_ * 0.25 - d_ * k_ * 0.5]
        tone = (92, 6, 11, 255) if rng.random() < 0.8 else (128, 8, 14, 255)
        dr.polygon([to_px(*p) for p in pts], fill=tone)
    for side in (-1, 1):
        zig_tip(dr, side, (204, 14, 22, 255))
    if not bottom:
        for side in (-1, 1):
            s = side
            slash(dr, (s * 1.28, 0.36), (s * 3.22, 0.04), 0.15, s * 0.05, (204, 14, 22, 255), (118, 6, 10, 255))
            slash(dr, (s * 1.22, 0.08), (s * 3.40, -0.28), 0.19, s * 0.06, (204, 14, 22, 255), (118, 6, 10, 255))
            slash(dr, (s * 1.30, -0.22), (s * 3.24, -0.56), 0.15, s * 0.05, (204, 14, 22, 255), (118, 6, 10, 255))
    else:
        for side in (-1, 1):
            s = side
            slash(dr, (s * 0.55, 0.40), (s * 3.25, 0.00), 0.20, s * 0.08, (204, 14, 22, 255), (118, 6, 10, 255))
            slash(dr, (s * 0.50, 0.02), (s * 3.42, -0.36), 0.26, s * 0.08, (204, 14, 22, 255), (118, 6, 10, 255))
            slash(dr, (s * 0.60, -0.36), (s * 3.26, -0.66), 0.20, s * 0.08, (204, 14, 22, 255), (118, 6, 10, 255))
    band(dr, zte, -0.10, 0.035, (204, 14, 22, 255))
    band(dr, zle, 0.12, -0.11, (204, 14, 22, 255))
    band(dr, zle, -0.125, -0.142, (236, 236, 233, 255))
    if not bottom:
        lb = LOBO
        wpx = int(2.15 / RES * SS)
        lb = lb.resize((wpx, wpx), Image.LANCZOS)
        cx, cy = to_px(0.0, -0.30)
        im.alpha_composite(lb, (int(cx - wpx / 2), int(cy - wpx / 2)))
    im = im.resize((PW, PH), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255

def sample(img, u, v):
    # bilinear em pixels
    H, W = img.shape[:2]
    u = np.clip(u, 0, W - 1.001); v = np.clip(v, 0, H - 1.001)
    u0 = np.floor(u).astype(int); v0 = np.floor(v).astype(int); fu = (u - u0)[:, None]; fv = (v - v0)[:, None]
    return (img[v0, u0] * (1 - fu) * (1 - fv) + img[v0, u0 + 1] * fu * (1 - fv) + img[v0 + 1, u0] * (1 - fu) * fv + img[v0 + 1, u0 + 1] * fu * fv)

cr_img = COROA
cr = np.asarray(cr_img).astype(np.float32) / 255
cr_o = np.asarray(cr_img.getchannel('A').filter(ImageFilter.MaxFilter(31)).filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32)[..., None] / 255

def stamp(u, v):
    # coroa nas coordenadas (u, v) de 0 a 1: devolve (preenchimento, contorno)
    ins = (u > 0) & (u < 1) & (v > 0) & (v < 1)
    a = np.zeros(u.shape, np.float32); ao = np.zeros(u.shape, np.float32)
    uu = u[ins] * (cr.shape[1] - 1); vv = v[ins] * (cr.shape[0] - 1)
    a[ins] = sample(cr, uu, vv)[:, 3]
    ao[ins] = sample(cr_o, uu, vv)[:, 0]
    return a, ao

def put_crown(cc, u, v, fill, edge):
    a, ao = stamp(u, v)
    cc = cc * (1 - ao[:, None]) + edge[None] * ao[:, None]
    return cc * (1 - a[:, None]) + fill[None] * a[:, None]

TOP = design(False); BOT = design(True)
for msk, img in ((sail & (ny >= 0), TOP), (sail & (ny < 0), BOT)):
    u = (x[msk] - X0) / RES; v = (Z1 - z[msk]) / RES
    s = sample(img, u, v)
    grain = 1.0 + (lum[msk] - 0.35)[:, None] * 0.12
    col[msk] = (BLACK[None] * (1 - s[:, 3:4]) + s[:, :3] * s[:, 3:4]) * grain
    rough[msk] = 0.5; metal[msk] = 0.04

# ---------------- pontas (aletas): vermelhas, base preta e coroa branca ----------------
m = wlet
col[m] = RED[None] * (0.8 + 0.4 * lum[m])[:, None]
yb = y[m]
col[m] = np.where((yb < 2.78)[:, None], BLACK[None], col[m])
cs = 0.34
u = (z[m] - (-0.05)) / cs * np.sign(x[m]) * -1 + 0.5
v = (3.02 - yb) / cs + 0.5
col[m] = put_crown(col[m], u, v, WHITE, BLACK)
rough[m] = 0.3; metal[m] = 0.15

# ---------------- tanques: pretos, faixas vermelhas com filete branco e coroa vermelha do lado de fora ----------------
crown_red = cr.copy()
for (c, ax, h, Rr) in PODS:
    c = np.array(c, np.float32); ax = np.array(ax, np.float32); ax /= np.linalg.norm(ax)
    if ax[2] < 0: ax = -ax
    Q = pos - c
    t = Q @ ax
    q = Q - t[..., None] * ax
    rad = np.linalg.norm(q, axis=-1)
    m = body & (np.abs(t) < h + 0.06) & (rad < Rr * 1.35) & ~sail
    tt = t[m]; qq = q[m]
    ccol = np.repeat(BLACK[None], m.sum(), 0) * (0.9 + 0.3 * lum[m])[:, None]
    at = np.abs(tt)
    bnd = (at > h - 0.20) & (at < h - 0.12)
    ccol[bnd] = RED[None] * (0.85 + 0.3 * lum[m][bnd])[:, None]
    pin = (at > h - 0.235) & (at < h - 0.215)
    ccol[pin] = WHITE[None]
    # coroa: projeção no lado de fora (arco a partir da direção de fora, para cima = +y)
    out_d = np.array([np.sign(c[0]), 0, 0], np.float32); out_d -= ax * (out_d @ ax); out_d /= np.linalg.norm(out_d)
    up_d = np.cross(ax, out_d)
    if up_d[1] < 0: up_d = -up_d
    ang = np.arctan2(qq @ up_d, qq @ out_d)
    vv = ang * Rr
    size = 0.40
    u = tt / size * (-np.sign(c[0])) + 0.5
    v = -vv / size + 0.5
    u = np.where(np.abs(ang) < 1.45, u, -1.0)
    ccol = put_crown(ccol, u, v, WHITE, RED)
    col[m] = ccol
    rough[m] = 0.26; metal[m] = 0.2

# ---------------- nariz: preto, olho de fera dos dois lados, garras atrás do olho e coroa em cima ----------------
m = nose
col[m] = BLACK[None] * (0.9 + 0.3 * lum[m])[:, None]
rough[m] = 0.3; metal[m] = 0.2
CELL = 0.012
# só a casca de fora recebe o desenho (canos e garfo que passam por dentro ficam pretos)
iz_ = np.clip(((z - 1.4) / CELL).astype(int), 0, 99); iy_ = np.clip(((y - 0.85) / CELL).astype(int), 0, 49)
sd = (x >= 0).astype(int)
xm = np.zeros((2, 100, 50), np.float32)
np.maximum.at(xm, (sd[m], iz_[m], iy_[m]), np.abs(x[m]))
outer = m & (np.abs(x) > xm[sd, iz_, iy_] - 0.035) & (np.abs(nx) > 0.3)
SN = 2; NW, NH = 1200, 600
NZ = Image.new('RGBA', (NW * SN, NH * SN), (0, 0, 0, 0)); dn = ImageDraw.Draw(NZ)   # z 1.4..2.6 (esq->dir = trás->frente), y 1.45..0.85
def nz(zz, yy): return ((zz - 1.4) / 1.2 * NW * SN, (1.45 - yy) / 0.6 * NH * SN)
def npoly(pts, fill, d=dn): d.polygon([nz(a_, b_) for a_, b_ in pts], fill=fill)
def nstroke(p0, p1, w, bend, fill):
    p0 = np.array(p0); p1 = np.array(p1); d_ = p1 - p0; L_ = np.linalg.norm(d_); t_ = d_ / L_; n_ = np.array([-t_[1], t_[0]])
    ts = np.linspace(0, 1, 40)
    c_ = p0[None] + np.outer(ts, d_) + np.outer(4 * ts * (1 - ts) * bend, n_)
    wt = w * np.sin(np.pi * ts ** 0.7) ** 0.9
    npoly(list(c_ + n_[None] * wt[:, None] * 0.5) + list((c_ - n_[None] * wt[:, None] * 0.5)[::-1]), fill)
RD = (204, 14, 22, 255); WH = (240, 240, 236, 255)
# garras atrás do olho (mesmo desenho das garras da asa)
nstroke((2.00, 1.31), (1.50, 1.15), 0.050, 0.015, RD)
nstroke((1.97, 1.225), (1.46, 1.05), 0.062, 0.015, RD)
nstroke((1.93, 1.14), (1.50, 0.97), 0.050, 0.015, RD)
# filete vermelho embaixo, da ponta até trás
npoly([(2.44, 1.035), (1.45, 0.975), (1.45, 0.955), (2.40, 1.012)], RD)
# olho: contorno vermelho, branco, íris vermelha e pupila em fenda
EYE0 = [(2.345, 1.083), (2.21, 1.158), (2.07, 1.205), (1.965, 1.228), (2.015, 1.168), (2.13, 1.118), (2.255, 1.083)]
ec = np.mean(np.array(EYE0), 0)
EYE = [tuple(ec + (np.array(p_) - ec) * np.array([1.2, 1.6]) + np.array([0.0, -0.006])) for p_ in EYE0]
EYE_O = [tuple(ec + (np.array(p_) - ec) * np.array([1.30, 1.95]) + np.array([0.0, -0.006])) for p_ in EYE0]
# sobrancelha brava: acompanha a borda de cima do olho, um pouco acima
top_ = np.array(EYE[:4])
brow = [tuple(p_ + np.array([0.0, 0.052])) for p_ in top_] + [(1.86, 1.335)] + [tuple(p_ + np.array([0.0, 0.026])) for p_ in top_[::-1]]
npoly(brow, RD)
npoly(EYE_O, RD)
mk = Image.new('L', NZ.size, 0); npoly(EYE, 255, ImageDraw.Draw(mk))
ir = Image.new('RGBA', NZ.size, (0, 0, 0, 0)); di = ImageDraw.Draw(ir)
npoly(EYE, WH, di)
ic = (2.13, 1.150)
npoly([(ic[0], ic[1] + 0.085), (ic[0] + 0.06, ic[1]), (ic[0], ic[1] - 0.085), (ic[0] - 0.06, ic[1])], (232, 22, 22, 255), di)
npoly([(ic[0], ic[1] + 0.07), (ic[0] + 0.013, ic[1]), (ic[0], ic[1] - 0.07), (ic[0] - 0.013, ic[1])], (10, 10, 12, 255), di)
NZ.paste(ir, (0, 0), mk)
NZ = NZ.resize((NW, NH), Image.LANCZOS)
NZA = np.asarray(NZ).astype(np.float32) / 255
u = (z[outer] - 1.4) / 1.2 * (NW - 1); v = (1.45 - y[outer]) / 0.6 * (NH - 1)
s_ = sample(NZA, u, v)
col[outer] = col[outer] * (1 - s_[:, 3:4]) + s_[:, :3] * s_[:, 3:4]
# coroa em cima do nariz (só a casca de cima)
ix2 = np.clip(((x + 0.5) / CELL).astype(int), 0, 99); iz2 = np.clip(((z - 1.4) / CELL).astype(int), 0, 99)
ym = np.full((100, 100), -9.0, np.float32)
np.maximum.at(ym, (ix2[m], iz2[m]), y[m])
mt = m & (ny > 0.45) & (y > ym[ix2, iz2] - 0.035)
cs = 0.36
u = (x[mt] / cs) * -1 + 0.5; v = (2.07 - z[mt]) / cs + 0.5
col[mt] = put_crown(col[mt], u, v, WHITE, RED)

# ---------------- anel da hélice vermelho ----------------
m = cage
col[m] = RED[None] * (0.55 + 0.9 * lum[m])[:, None]
rough[m] = 0.3; metal[m] = 0.35

# ---------------- rodas: pneu original, aro vermelho ----------------
for (c, Rw, (xa, xb)) in WHEELS:
    ryz = np.sqrt((y - c[1]) ** 2 + (z - c[2]) ** 2)
    slab = body & (x > xa) & (x < xb) & (ryz < Rw * 1.04)
    tire = slab & (ryz > Rw * 0.64)
    col[tire] = (lum[tire] * 0.9)[:, None] * np.ones(3, np.float32)
    rough[tire] = 0.9; metal[tire] = 0.0
    rim = slab & (ryz <= Rw * 0.64) & (ryz > Rw * 0.2)
    col[rim] = RED[None] * (0.5 + 1.0 * lum[rim])[:, None]
    rough[rim] = 0.3; metal[rim] = 0.4

# ---------------- hélice: pás pretas, ponta vermelha com filete branco ----------------
m = prop
rp = np.sqrt((x - 0.022) ** 2 + (y - 0.058) ** 2)
col[m] = (0.04 + 0.2 * lum[m])[:, None] * np.ones(3, np.float32)
t1 = m & (rp > 0.70)
col[t1] = RED[None] * (0.8 + 0.4 * lum[t1])[:, None]
t2 = m & (rp > 0.655) & (rp < 0.685)
col[t2] = WHITE[None]
hub = m & (rp < 0.075)
col[hub] = RED[None] * 0.9
rough[m] = 0.32; metal[m] = 0.25

# ---------------- borda dos recortes (para o filtro da textura não puxar cor de fora) ----------------
filled = part > 0
for it in range(10):
    acc = np.zeros_like(col); cnt = np.zeros((S, S), np.float32)
    accr = np.zeros((S, S), np.float32); accm = np.zeros((S, S), np.float32)
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)):
        f = np.roll(np.roll(filled, dy, 0), dx, 1)
        acc += np.roll(np.roll(col, dy, 0), dx, 1) * f[..., None]
        accr += np.roll(np.roll(rough, dy, 0), dx, 1) * f
        accm += np.roll(np.roll(metal, dy, 0), dx, 1) * f
        cnt += f
    new = ~filled & (cnt > 0)
    col[new] = acc[new] / cnt[new][:, None]
    rough[new] = accr[new] / cnt[new]; metal[new] = accm[new] / cnt[new]
    filled |= new
col[~filled] = 0.05
alb = Image.fromarray((np.clip(col, 0, 1) * 255 + 0.5).astype(np.uint8))
alb.save(OUT + 'planador_rei_lobo_cor.png')
orm = np.stack([o0[..., 0], np.clip(rough, 0, 1), np.clip(metal, 0, 1)], -1)
Image.fromarray((orm * 255 + 0.5).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(OUT + 'planador_rei_lobo_orm.png')
print('ok: %splanador_rei_lobo_cor.png e planador_rei_lobo_orm.png (%.0f s)' % (OUT, time.time() - T0))
