/* Deadzone · world/map.js
 * MAPA EM BRANCO: ilha pequena e plana (sem cidades, casas, estradas, árvores ou loot).
 * Base para construir o mapa do zero, peça por peça.
 *
 * Tamanho: MAPH é a metade do lado (MAPH=250 -> ilha de 500 x 500 m).
 * Tudo que depende do tamanho do mapa (limites, zona, rota do avião, mapa grande) lê MAPH.
 */
const MAPH=1450;         // metade do lado da ilha principal (ilha de ~2,9 km + Ilha Zênite: mapa todo com ~4 x 4 km)
const CK=MAPH/3800;      // escala do litoral (as medidas foram pensadas para a ilha antiga de 7,6 km)
const PLV=120;           // velocidade do avião (m/s)
const PLY=900;           // altura do avião (m): bem acima das montanhas (até ~300 m)
// ---------- LITORAL da ilha principal (o terreno usa a mesma função) ----------
const DZN=(()=>{const hh=(x,z)=>{const v=Math.sin(x*127.1+z*311.7)*43758.5453;return v-Math.floor(v)};
 const vn=(x,z)=>{const xi=Math.floor(x),zi=Math.floor(z),xf=x-xi,zf=z-zi,u=xf*xf*(3-2*xf),w=zf*zf*(3-2*zf);return(hh(xi,zi)*(1-u)+hh(xi+1,zi)*u)*(1-w)+(hh(xi,zi+1)*(1-u)+hh(xi+1,zi+1)*u)*w};
 const fbm=(x,z)=>vn(x,z)*.5+vn(x*2.03+5.2,z*2.03+1.3)*.27+vn(x*4.1+9.1,z*4.1+3.7)*.15+vn(x*8.3+2.7,z*8.3+8.1)*.08;return{hh,vn,fbm}})();
function coastMain(x,z){const p=2.3,d=Math.pow(Math.pow(Math.abs(x),p)+Math.pow(Math.abs(z),p),1/p),a=Math.atan2(z,x),ca=Math.cos(a),sa=Math.sin(a);
 const cn=DZN.fbm(ca*1.7+7,sa*1.7+3)*.42+DZN.fbm(ca*4.6+1,sa*4.6+9)*.30+DZN.fbm(ca*11+4,sa*11+2)*.18+DZN.fbm(ca*26+2,sa*26+8)*.10;
 // lóbulos grandes (penínsulas e golfos) + recortes menores
 const R=MAPH-60+(Math.sin(a*3+1.3)*330+Math.sin(a*5+.4)*210+Math.sin(a*2-.6)*230+Math.sin(a*7+2.2)*120+(cn-.5)*1250+Math.sin(a*9+2.1)*70)*CK;
 return R-d}                                                   // >0 dentro da ilha (m até a costa)
// tipo de trecho da costa: <0 praia larga de areia · 0 normal · >0 falésia de pedra
function coastKind(x,z){const a=Math.atan2(z,x),n=DZN.fbm(Math.cos(a)*2.6+11,Math.sin(a)*2.6+5);return n>.6?1:n<.4?-1:0}
// ponto da costa: andando do centro na direção (ux,uz) até a água
function coastAt(ux,uz,ax,az){ax=ax||0;az=az||0;let lo=0,hi=MAPH+1200;for(let i=0;i<44;i++){const m=(lo+hi)/2;if(coastMain(ax+ux*m,az+uz*m)>0)lo=m;else hi=m}return [ax+ux*lo,az+uz*lo]}
// ---------- posições dos locais (o desenho de cada local é o mesmo; aqui só muda ONDE ele fica) ----------
// ZÊNITE + PONTE: a ponte sai da costa oeste e chega na Ilha Zênite
const ZEN_Z=420,ZEN_DZ=ZEN_Z-(-60),ZEN_CW=coastAt(-1,0,0,-78+ZEN_DZ)[0],ZEN_DX=ZEN_CW+246;
// LIMITES do mapa (ilha principal + Ilha Zênite a oeste)
const MAPB={x0:Math.min(-MAPH-250,-490+ZEN_DX-170),x1:MAPH+250,z0:-MAPH-250,z1:MAPH+250},MCX=(MAPB.x0+MAPB.x1)/2,MCZ=(MAPB.z0+MAPB.z1)/2,MAPR=Math.max(MAPB.x1-MCX,MAPB.z1-MCZ);
/* nas arenas (mapas separados, longe da ilha) não prende nos limites da ilha principal */
const MCLX=(v,m)=>window.DZAR_ON?v:Math.max(MAPB.x0+m,Math.min(MAPB.x1-m,v)),MCLZ=(v,m)=>window.DZAR_ON?v:Math.max(MAPB.z0+m,Math.min(MAPB.z1-m,v));
const PLT=(2*(MAPR+60))/PLV; // tempo até o avião atravessar o mapa (s)

// ---- materiais básicos usados pelo resto do jogo (veículos, lobby, bake) ----
const MT=(c,map,r)=>new T.MeshStandardMaterial({color:lin(c),map:map||null,roughness:r||.9,metalness:.04});
const VT=(c,k)=>({c:lin(c),k:k||0});
const DARK=VT(0x1e1e1e);
const VM=[new T.MeshStandardMaterial({vertexColors:true,roughness:.9}),new T.MeshStandardMaterial({vertexColors:true,metalness:.7,roughness:.15}),new T.MeshBasicMaterial({vertexColors:true})];
if(window.DZR){VM[3]=DZR.roofMat();VM[4]=DZR.brickMat()}
// textura de asfalto (usada pelo cenário do lobby)
const rdT=ctex(128,256,(g,w,h)=>{g.fillStyle='#46494e';g.fillRect(0,0,w,h);for(let i=0;i<2500;i++){g.fillStyle='rgba('+(R(0,1)<.5?'0,0,0':'255,255,255')+','+R(.03,.1)+')';g.fillRect(R(0,w),R(0,h),R(1,3),R(1,3))}g.fillStyle='#ddd';g.fillRect(6,0,3,h);g.fillRect(w-9,0,3,h)},1,1);

// ---- CIDADE (gerada aqui, sempre igual: semente fixa) ----
// ruas de asfalto em grade, calçadas, quarteirões cheios de lotes estreitos (prédios lado a lado, com
// passagem entre eles), casas com garagem e um ESTÁDIO de futebol. Quem monta a cidade é world/city.js.
function genTown(cfg){
 let sd=cfg.seed||7331;const rnd=()=>{sd=(sd*16807)%2147483647;return (sd-1)/2147483646};
 const C=Object.assign({RW:8,SW:2.5,blocks:[],lots:[],bl:30},cfg),T_=cfg.tag||'';
 C.x=(C.x0+C.x1)/2;C.z=(C.z0+C.z1)/2;
 const pal=[0xd8cfc0,0xc7b7a3,0xc9b79c,0xb7c0b8,0xe2d6b8,0xd1c4b4,0xbfae96,0xd9c7a8,0xa9b4b8,0xcfc1ad,0xe0d0c0,0xb8a48c,0xc4a88a,0x9fa8a3];
 const e=C.RW/2+C.SW;

 // ===== CIDADE ORGÂNICA: ruas curvas (avenida principal, travessas, anel/rotatória) com casas dos dois lados, sem malha quadrada =====
 if(cfg.organic){
  const cx=C.x,cz=C.z,W=C.x1-C.x0,Dd=C.z1-C.z0,R_=(a,b)=>a+rnd()*(b-a),streets=[],ph=rnd()*6.28,vert=rnd()<.5;
  const lenM=Math.max(W,Dd)*.5+30;
  // avenida principal: atravessa a cidade (horizontal ou vertical) ondulando
  { const pts=[];const n=Math.max(5,Math.round(lenM*2/42));for(let i=0;i<=n;i++){const t=-lenM+i*(lenM*2/n),w=Math.sin(i*.9+ph)*13+Math.sin(i*2.1+ph*2)*5;pts.push(vert?[cx+w,cz+t]:[cx+t,cz+w])}streets.push(pts)}
  const main=streets[0];
  // travessas curvas saindo da avenida
  const nc=2+Math.floor(rnd()*3);
  for(let k=0;k<nc;k++){const q=main[1+Math.floor(rnd()*(main.length-2))],sg=rnd()<.5?-1:1,len=R_(60,Math.min(130,(vert?W:Dd)*.5+30)),pts=[[q[0],q[1]]],m=3+Math.floor(rnd()*2);let jog=0;
   for(let i=1;i<=m;i++){jog+=R_(-14,14);const t=len*i/m;pts.push(vert?[q[0]+sg*t,q[1]+jog]:[q[0]+jog,q[1]+sg*t])}streets.push(pts)}
  // anel (rotatória grande) em volta do centro, às vezes
  if(rnd()<.55){const rr=R_(48,68),a0=rnd()*6.28,pts=[];for(let i=0;i<=11;i++){const a=a0+i/11*Math.PI*1.85,rj=rr+Math.sin(i*1.7+ph)*6;pts.push([cx+Math.cos(a)*rj,cz+Math.sin(a)*rj])}streets.push(pts)}
  C.streets=[streets[0]]; // só a avenida principal vira estrada de verdade; as travessas só orientam as casas (sem asfalto)
  // amostras densas das ruas (para colocar casas e evitar sobreposição)
  const SM=[];for(const L of streets)for(let i=0;i<L.length-1;i++){const a=L[i],b=L[i+1],len=Math.hypot(b[0]-a[0],b[1]-a[1]),nn=Math.max(1,Math.ceil(len/3));for(let j=0;j<nn;j++){const t=j/nn;SM.push([a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t])}}
  const placed=[];const hitStreet=(x,z,hx,hz,m)=>SM.some(q=>q[0]>x-hx-m&&q[0]<x+hx+m&&q[1]>z-hz-m&&q[1]<z+hz+m);
  const hitB=(x,z,hx,hz,m)=>placed.some(b=>Math.abs(b.x-x)<b.hx+hx+m&&Math.abs(b.z-z)<b.hz+hz+m);
  const inRect=(x,z,hx,hz)=>x-hx>C.x0+4&&x+hx<C.x1-4&&z-hz>C.z0+4&&z+hz<C.z1-4;
  const mk=(x,z,fx,fz)=>{ // frente voltada para (fx,fz), alinhada ao eixo mais próximo
   const dc=Math.hypot(x-cx,z-cz),core=dc<Math.min(W,Dd)*.2,sr=rnd(),style=core?(sr<.35?'shop':sr<.65?'panel':sr<.85?'brick':'plaster'):(sr<.55?'plaster':sr<.82?'brick':'shop');
   const fr=rnd();let floors=core?(fr<.3?2:fr<.7?3:4):(fr<.5?1:fr<.92?2:3);if(style==='shop')floors=Math.max(2,Math.min(3,floors));if(style==='panel')floors=Math.max(3,floors);if(cfg.maxF)floors=Math.min(floors,cfg.maxF);/* vila: só casas de até 2 andares */
   const w=(style==='panel'&&!cfg.maxF)?R_(14,19):R_(8,13),d=style==='panel'?R_(9.5,12):R_(7,11),rot=Math.abs(fz)>=Math.abs(fx)?(fz>0?0:Math.PI):(fx>0?Math.PI/2:-Math.PI/2),sw=Math.abs(Math.sin(rot))>.5,hx=(sw?d:w)/2,hz=(sw?w:d)/2;
   return {w,d,floors,style,rot,hx,hz,dc}};
  const addB=(x,z,B)=>{const S={id:T_+'c'+C.lots.length,w:+B.w.toFixed(1),d:+B.d.toFixed(1),floors:B.floors,rot:B.rot,color:pal[Math.floor(rnd()*pal.length)],mg:T_+'q'+Math.floor((x-C.x0)/70)+'_'+Math.floor((z-C.z0)/70),city:1,style:B.style,x:+x.toFixed(2),z:+z.toFixed(2)};
   if(B.style==='panel')S.color=[0xb9b6ae,0xa7a59e,0xc6c0b4][Math.floor(rnd()*3)];if(B.style==='shop')S.awn=[0x2f5d3a,0x7a2e2a,0x2b4a6b,0x6b5a2b][Math.floor(rnd()*4)];
   if(B.floors<=2&&B.style!=='shop'&&rnd()<.55)S.roof='gable';if(B.floors>=2&&B.style!=='panel'&&rnd()<.4)S.balcony=1;S.band=B.style!=='plaster'||rnd()<.5?1:0;
   C.lots.push({kind:'org',x0:x-B.hx,x1:x+B.hx,z0:z-B.hz,z1:z+B.hz,S});placed.push({x,z,hx:B.hx,hz:B.hz})};
  // casas dos dois lados de cada rua
  for(const L of streets)for(let i=0;i<L.length-1;i++){const a=L[i],b=L[i+1],len=Math.hypot(b[0]-a[0],b[1]-a[1]),ux=(b[0]-a[0])/len,uz=(b[1]-a[1])/len;
   for(let t=R_(4,10);t<len-6;t+=R_(12,17)){for(const sd of [-1,1]){if(rnd()<.08)continue;const nx=-uz*sd,nz=ux*sd,ax=a[0]+ux*t,az=a[1]+uz*t;
     const B=mk(ax,az,-nx,-nz),off=3.5+2.2+(Math.abs(nz)>Math.abs(nx)?B.hz:B.hx)+R_(0,3.5),x=ax+nx*off,z=az+nz*off;
     if(!inRect(x,z,B.hx,B.hz)||hitStreet(x,z,B.hx,B.hz,5.5)||hitB(x,z,B.hx,B.hz,3.5))continue;addB(x,z,B)}}}
  // segunda fileira / preenchimento: casas atrás das primeiras, voltadas para a rua mais perto
  for(let k=0;k<900;k++){const x=R_(C.x0+8,C.x1-8),z=R_(C.z0+8,C.z1-8);let bq=null,bd=1e9;for(const q of SM){const d=Math.hypot(q[0]-x,q[1]-z);if(d<bd){bd=d;bq=q}}if(bd<17||bd>62)continue;
   const fx=bq[0]-x,fz=bq[1]-z,B=mk(x,z,fx,fz);if(!inRect(x,z,B.hx,B.hz)||hitStreet(x,z,B.hx,B.hz,6)||hitB(x,z,B.hx,B.hz,4)||rnd()<.12)continue;addB(x,z,B)}
  C.rnd=rnd;C.XL=[];C.ZL=[];C.blocks=[];return C}
 // estádio: junta os quarteirões (2,0) e (3,0) (a rua entre eles some)
 if(cfg.stadium){C.skipV={'3_0':1};C.stadium={x0:C.XL[2]+e,x1:C.XL[4]-e,z0:C.ZL[0]+e,z1:C.ZL[1]-e};C.blocks.push(Object.assign({id:T_+'stad',stadium:1},C.stadium))}
 const mkStr=(L,b,lw,ld,rt,wide)=>{
  const sr=rnd(),style=sr<.4?'plaster':sr<.66?'brick':sr<.84?'shop':'panel';
  const f=rnd();let floors=f<.1?1:f<.45?2:f<.75?3:4;if(style==='shop')floors=Math.max(2,Math.min(3,floors));if(style==='panel')floors=Math.max(3,floors);
  const w=wide?Math.min(lw-6,16+rnd()*4):Math.min(lw-5,11.1+rnd()*2.4),d=Math.min(ld-7.5,8.5+rnd()*3.5);
  const S={id:T_+'c'+C.lots.length,w:+w.toFixed(1),d:+d.toFixed(1),floors,rot:rt,color:pal[Math.floor(rnd()*pal.length)],mg:b.id,city:1,style};
  if(style==='panel')S.color=[0xb9b6ae,0xa7a59e,0xc6c0b4][Math.floor(rnd()*3)];
  if(style==='shop')S.awn=[0x2f5d3a,0x7a2e2a,0x2b4a6b,0x6b5a2b][Math.floor(rnd()*4)];
  if(floors<=2&&style!=='shop'&&rnd()<.5)S.roof='gable';if(floors>=2&&style!=='panel'&&rnd()<.45)S.balcony=1;S.band=style!=='plaster'||rnd()<.5?1:0;
  S.x=+((L.x0+L.x1)/2).toFixed(2);S.z=+(rt?L.z0+4+d/2:L.z1-4-d/2).toFixed(2);L.kind='str';L.S=S};
 for(let i=0;i<C.XL.length-1;i++)for(let j=0;j<C.ZL.length-1;j++){
  if(cfg.stadium&&j===0&&(i===2||i===3))continue;  // estádio
  if(cfg.tower&&i===1&&j===1){C.tower={x0:C.XL[1]+e,x1:C.XL[2]-e,z0:C.ZL[1]+e,z1:C.ZL[2]-e};C.blocks.push(Object.assign({id:T_+'torre',tower:1},C.tower));continue}
  if(cfg.holes&&(i===0||j===0||i===C.XL.length-2||j===C.ZL.length-2)&&!(cfg.stadium||cfg.tower)&&rnd()<.22)continue; // quarteirão vazio (praça/terreno baldio) quebra o desenho quadrado
  const b={x0:C.XL[i]+e,x1:C.XL[i+1]-e,z0:C.ZL[j]+e,z1:C.ZL[j+1]-e,id:T_+'q'+i+j};C.blocks.push(b);
  const mz=(b.z0+b.z1)/2,W=b.x1-b.x0,u=W/3;
  for(const [lz0,lz1,rt] of [[b.z0,mz,Math.PI],[mz,b.z1,0]]){
   // cada fileira: 2 lotes (prédio com quintal dos lados) ou 1 lote inteiro (casa com garagem / prédio largo)
   const pr=rnd(),pat=pr<.62?[1,1]:[2];let x=b.x0;const u2=W/2;
   pat.forEach((n,k)=>{const L={x0:x,x1:x+u2*n,z0:lz0,z1:lz1,rot:rt,blk:b.id,eL:k===0,eR:k===pat.length-1};x+=u2*n;C.lots.push(L);
    const lw=L.x1-L.x0,ld=lz1-lz0;
    if(n===2&&rnd()<.6){ // casa com garagem aberta (com um buggy dentro)
     L.kind='home';const w=11,d=9,gw=5.2,gd=7,left=rnd()<.5;
     const S={id:T_+'c'+C.lots.length,w,d,floors:2,rot:rt,color:pal[Math.floor(rnd()*pal.length)],mg:b.id,city:1,style:rnd()<.6?'plaster':'brick',band:1};
     if(rnd()<.65)S.roof='gable';
     S.x=+(left?L.x0+2+w/2:L.x1-2-w/2).toFixed(2);S.z=+(rt?lz0+4.8+d/2:lz1-4.8-d/2).toFixed(2);L.S=S;
     L.G={x:+(left?L.x0+2+w+1.6+gw/2:L.x1-2-w-1.6-gw/2).toFixed(2),z:+(rt?lz0+3.2+gd/2:lz1-3.2-gd/2).toFixed(2),w:gw,d:gd,rot:rt};
    } else mkStr(L,b,lw,ld,rt,n===2&&rnd()<.6);
   });
  }}
 C.rnd=rnd;return C}
const onLand=(x,z,m)=>{let k=0;while(coastMain(x,z)<m&&k++<80){x*=.97;z*=.97}return [Math.round(x),Math.round(z)]};
// desloca a configuração de uma cidade (mesmo desenho, outro lugar)
const mvT=(c,dx,dz)=>Object.assign({},c,{x0:c.x0+dx,x1:c.x1+dx,z0:c.z0+dz,z1:c.z1+dz,XL:c.XL.map(v=>v+dx),ZL:c.ZL.map(v=>v+dz)});
const atT=(c,X,Z)=>{[X,Z]=onLand(X,Z,330);return mvT(c,X-(c.x0+c.x1)/2,Z-(c.z0+c.z1)/2)};
// cidade nova em grade: nx x nz quarteirões de 'b' metros, centrada em (X,Z)
const gridT=(n,tag,seed,X,Z,nx,nz,b,o)=>{[X,Z]=onLand(X,Z,330+Math.max(nx,nz)*b/2);const XL=[],ZL=[];for(let i=0;i<=nx;i++)XL.push(Math.round(X-nx*b/2+i*b));for(let j=0;j<=nz;j++)ZL.push(Math.round(Z-nz*b/2+j*b));return Object.assign({n,tag,seed,x0:XL[0]-8,x1:XL[nx]+8,z0:ZL[0]-8,z1:ZL[nz]+8,XL,ZL,bl:30,holes:1,organic:1},o||{})};
// cidades (bem longe uma da outra, como num mapa grande de battle royale)
const CITY=genTown(atT({n:'Nova Esperança',tag:'pv',seed:7331,x0:-36,x1:176,z0:-196,z1:-8,XL:[-28,22,72,122,168],ZL:[-188,-128,-72,-16],stadium:1},250,-420));
// MAPA DE 4 x 4 km: 1 cidade grande com estádio, 4 cidades médias, 4 vilas (só casas de até 2 andares) e a Ilha Zênite (arranha-céu + helicóptero)
const TOWNS=[CITY,
 genTown(atT({n:'Vila Serena',tag:'vs',seed:4242,x0:-258,x1:-62,z0:62,z1:238,XL:[-210,-160,-110],ZL:[120,180],bl:20,organic:1,holes:0,maxF:2},-150,780)),
 genTown(atT({n:'Cerro Azul',tag:'mv',seed:9119,x0:90,x1:250,z0:100,z1:260,XL:[145,195],ZL:[155,205],bl:20,organic:1,holes:0,maxF:2},880,760)),
 genTown(mvT({n:'Zênite',tag:'zn',seed:2468,x0:-571,x1:-409,z0:-141,z1:21,XL:[-565,-515,-465,-415],ZL:[-135,-85,-35,15],bl:20,hFix:6,tower:1},ZEN_DX,ZEN_DZ)),
 genTown(atT({n:'Monte Alto',tag:'as',seed:5150,x0:3,x1:163,z0:9,z1:169,XL:[58,108],ZL:[64,114],bl:26,organic:1,holes:0,maxF:2},780,120)),
 genTown(atT({n:'Recanto',tag:'rk',seed:6161,x0:3,x1:143,z0:9,z1:149,XL:[58,108],ZL:[64,114],bl:22,organic:1,holes:0,maxF:2},-980,250)),
 genTown(gridT('São Jorge','sj',3301,-620,-620,4,3,50)),
 genTown(gridT('Rio Claro','rc',3306,-180,240,4,3,50)),
 genTown(gridT('Lagoa Seca','ls',3302,860,-620,3,3,50)),
 genTown(gridT('Campo Belo','cb',3304,-1000,-180,3,2,50))];
// LOCAIS ESPECIAIS (world/city.js monta): base militar, escola, porto e galpões
const SITES=[
 {id:'base',t:'military',n:'Base Militar',x0:-148,x1:-22,z0:15,z1:108,bl:22},
 {id:'escola',t:'school',n:'Escola',x0:-18,x1:48,z0:100,z1:150,bl:18},
 {id:'cais',t:'port',n:'Porto',x0:20,x1:110,z0:192,z1:222,bl:10},
 {id:'galpoes',t:'depot',n:'Galpões',x0:-215,x1:-150,z0:-15,z1:30,bl:18},
 {id:'posto',t:'gas',n:'Posto de Gasolina',x0:27,x1:47,z0:36,z1:58,bl:10},
 {id:'fazenda',t:'farm',n:'Fazenda',x0:55,x1:108,z0:8,z1:50,bl:18},
 {id:'pedreira',t:'quarry',n:'Pedreira',x0:-212,x1:-165,z0:-100,z1:-55,bl:30,hFix:8.5},
 {id:'praia',t:'beach',n:'Praia',x0:-95,x1:10,z0:200,z1:222,bl:8},
 {id:'usina',t:'power',n:'Usina',x0:180,x1:222,z0:-40,z1:10,bl:16},
 {id:'prisao',t:'prison',n:'Presídio',x0:-48,x1:48,z0:-38,z1:38,bl:20},
 {id:'hospital',t:'hospital',n:'Hospital',x0:-34,x1:34,z0:-26,z1:26,bl:16}];
// novo lugar de cada local (centro). Porto e praia ficam na costa sul (o píer avança para o mar, +z)
{const S_SHIFT={base:[-150,-1050],escola:[420,520],galpoes:[-700,450],posto:[420,-80],fazenda:[-560,980],pedreira:[-950,-820],usina:[1080,320],prisao:[620,-1000],hospital:[-420,-120]};
 for(const S_ of SITES)S_.h=undefined;
 for(const S_ of SITES){const cx=(S_.x0+S_.x1)/2,cz=(S_.z0+S_.z1)/2;let tx,tz;
  if(S_.id==='cais'||S_.id==='praia'){const X=S_.id==='cais'?380:-480,cz2=coastAt(0,1,X,-300)[1];tx=X;tz=cz2-28-(S_.z1-cz)}
  else{[tx,tz]=onLand(S_SHIFT[S_.id][0],S_SHIFT[S_.id][1],420)}
  S_.dx=Math.round(tx-cx);S_.dz=Math.round(tz-cz);S_.x0+=S_.dx;S_.x1+=S_.dx;S_.z0+=S_.dz;S_.z1+=S_.dz;delete S_.hFix}}
for(const S_ of SITES){S_.x=(S_.x0+S_.x1)/2;S_.z=(S_.z0+S_.z1)/2}
const SITEBY=Object.fromEntries(SITES.map(S_=>[S_.id,S_]));
// prédios com interior dos locais (entram na lista STRS: dá para entrar, subir, pular janela...)
const SITE_STRS=[
 {id:'base_aloj1',x:-100,z:75,w:16,d:9,floors:2,rot:0,style:'panel',color:0x8f9479,band:1,mg:'base',city:1},
 {id:'base_aloj2',x:-100,z:52,w:16,d:9,floors:2,rot:0,style:'panel',color:0x8f9479,band:1,mg:'base',city:1},
 {id:'base_aloj3',x:-75,z:96,w:14,d:9,floors:1,rot:Math.PI,style:'panel',color:0x7f8a6a,band:1,mg:'base',city:1},
 {id:'posto_loja',x:42,z:52,w:10,d:7,floors:1,rot:-Math.PI/2,style:'shop',color:0xe6e1d6,awn:0xc0302a,mg:'posto',city:1},
 {id:'usina_ctrl',x:211,z:-28,w:13,d:9,floors:2,rot:-Math.PI/2,style:'panel',color:0xb9b6ae,band:1,mg:'usina',city:1},
 {id:'pedreira_esc',x:-200,z:-64,w:12,d:8.5,floors:2,rot:0,style:'brick',band:1,mg:'pedreira',city:1},
 {id:'faz_casa',x:96,z:18,w:11,d:9,floors:2,rot:-Math.PI/2,style:'plaster',color:0xe9e0c6,roof:'gable',band:1,balcony:1,mg:'fazenda',city:1},
 {id:'base_cmd',x:-58,z:30,w:12,d:9,floors:3,rot:Math.PI,style:'brick',band:1,mg:'base',city:1},
 {id:'escola1',x:15,z:111.5,w:24,d:11,floors:2,rot:Math.PI,style:'plaster',color:0xe8dcb8,band:1,balcony:1,mg:'escola',city:1},
 {id:'escola2',x:-5,z:139,w:12,d:9,floors:1,rot:0,style:'plaster',color:0xe8dcb8,band:1,mg:'escola',city:1},
 {id:'cais_cap',x:30,z:203,w:11,d:9,floors:2,rot:0,style:'plaster',color:0x9fb6c4,band:1,balcony:1,mg:'cais',city:1},
 {id:'pris_cela1',x:-20,z:-14,w:28,d:10,floors:2,rot:0,style:'panel',color:0x9a9890,band:1,mg:'prisao',city:1},
 {id:'pris_cela2',x:-20,z:14,w:28,d:10,floors:2,rot:Math.PI,style:'panel',color:0x9a9890,band:1,mg:'prisao',city:1},
 {id:'pris_adm',x:26,z:-16,w:14,d:10,floors:2,rot:0,style:'brick',band:1,mg:'prisao',city:1},
 {id:'hosp_main',x:0,z:-8,w:30,d:13,floors:3,rot:Math.PI,style:'plaster',color:0xf1efe8,band:1,balcony:1,mg:'hospital',city:1},
 {id:'hosp_anexo',x:-20,z:14,w:14,d:9,floors:1,rot:0,style:'plaster',color:0xe6e3da,band:1,mg:'hospital',city:1}];
for(const b of SITE_STRS){const S_=SITEBY[b.mg];if(S_){b.x+=S_.dx;b.z+=S_.dz}}
// ESTRADAS ligando cidades e locais: rede gerada (árvore mínima + atalhos), curvas suaves, sem passar pelo mar
const ROADLINES=(()=>{const L=[];let sd=777;const r=()=>{sd=(sd*16807)%2147483647;return (sd-1)/2147483646};
 const P=TOWNS.filter(t=>t.tag!=='zn').map(t=>({x:(t.x0+t.x1)/2,z:(t.z0+t.z1)/2,id:t.tag})).concat(SITES.filter(S_=>S_.id!=='praia').map(S_=>({x:S_.x,z:S_.z,id:S_.id})));
 const n=P.length,used=[0],E=[];const D=(a,b)=>Math.hypot(P[a].x-P[b].x,P[a].z-P[b].z);
 while(used.length<n){let ba=-1,bb=-1,bd=1e9;for(const a of used)for(let b=0;b<n;b++){if(used.includes(b))continue;const d=D(a,b);if(d<bd){bd=d;ba=a;bb=b}}used.push(bb);E.push([ba,bb])}
 // atalhos: cada local também liga ao 2º vizinho mais perto (se ainda não ligado)
 for(let a=0;a<n;a++){const o=[...Array(n).keys()].filter(b=>b!==a).sort((p,q)=>D(a,p)-D(a,q));const b=o[1];if(P[a].id==='cais'||P[b].id==='cais')continue;/* porto: só UMA estrada passa na frente */if(!E.some(e=>(e[0]===a&&e[1]===b)||(e[0]===b&&e[1]===a))&&D(a,b)<2600)E.push([a,b])}
 const inland=(x,z,m)=>coastMain(x,z)>m;
 const DIRT=new Set(['vs','mv','as','rk','fazenda','pedreira','galpoes','usina']);/* estradas de terra: vilas e lugares do interior */
 for(const [a,b] of E){const A=P[a],B=P[b],len=D(a,b),k=Math.max(2,Math.round(len/230)),pts=[[A.x,A.z]];pts.dirt=DIRT.has(A.id)||DIRT.has(B.id);const nx=-(B.z-A.z)/len,nz=(B.x-A.x)/len;
  for(let i=1;i<k;i++){const t=i/k;let x=A.x+(B.x-A.x)*t,z=A.z+(B.z-A.z)*t;const off=(r()-.5)*Math.min(260,len*.12);x+=nx*off;z+=nz*off;let g=0;while(!inland(x,z,80)&&g++<30){x*=.96;z*=.96}pts.push([x,z])}
  pts.push([B.x,B.z]);L.push(pts)}
 return L})();
for(const t of TOWNS)if(t.streets)for(const L of t.streets){if(t.maxF)L.dirt=true;ROADLINES.push(L)} /* rua principal das vilas: terra */
// cabeceiras da ponte (chão plano na altura do tabuleiro) — a ponte liga a pedreira à Ilha Zênite
const BRIDGE={z:-78+ZEN_DZ,x0:-238+ZEN_DX,x1:-372+ZEN_DX,y:6};
const BRIDGE_FLATS=[{id:'pontA',x0:-250+ZEN_DX,x1:-226+ZEN_DX,z0:-90+ZEN_DZ,z1:-66+ZEN_DZ,bl:16,hFix:6},{id:'pontB',x0:-384+ZEN_DX,x1:-360+ZEN_DX,z0:-90+ZEN_DZ,z1:-66+ZEN_DZ,bl:16,hFix:6}];
// ruas da ponte: Zênite -> ponte -> local mais perto na ilha principal
{const za=[-411+ZEN_DX,-85+ZEN_DZ],pb=[-372+ZEN_DX-12,-78+ZEN_DZ],pa=[-238+ZEN_DX+12,-78+ZEN_DZ];ROADLINES.push([za,[-398+ZEN_DX,-82+ZEN_DZ],pb]);
 const P_=TOWNS.filter(t=>t.tag!=='zn').map(t=>[(t.x0+t.x1)/2,(t.z0+t.z1)/2]).concat(SITES.map(S_=>[S_.x,S_.z]));let b=P_[0];for(const q of P_)if(Math.hypot(q[0]-pa[0],q[1]-pa[1])<Math.hypot(b[0]-pa[0],b[1]-pa[1]))b=q;
 ROADLINES.push([pa,[pa[0]+60,pa[1]],[(pa[0]+60+b[0])/2,(pa[1]+b[1])/2],b])}
// tudo que precisa de chão plano (o terreno lê esta lista)
// ARENAS = MAPAS SEPARADOS (cada um numa ilha própria, a 5 km da ilha principal, fora do alcance da vista e do mapa)
// Duelo = Pátio de Containers · Mata-mata em Equipe = Armazéns do Porto
const ARENAS={duel:{id:'arDuel',n:'Pátio de Containers',x:14000,z:0,hw:14,hd:34,RX:40,RZ:62,h:3},tdm:{id:'arTdm',n:'Armazéns do Porto',x:14000,z:3000,hw:62,hd:62,RX:86,RZ:86,h:3},train:{id:'arTrain',n:'Campo de Treino',x:14000,z:-3000,hw:40,hd:122,RX:66,RZ:150,h:3},rtrain:{id:'arRTrain',n:'Vila de Treino',x:14000,z:6000,hw:50,hd:50,RX:74,RZ:74,h:3},rhub:{id:'arRHub',n:'Sala de Treino',x:14000,z:8000,hw:20,hd:32,RX:40,RZ:52,h:3}};
const ARENA_FLATS=Object.values(ARENAS).map(a=>({id:a.id,x0:a.x-a.hw-4,x1:a.x+a.hw+4,z0:a.z-a.hd-4,z1:a.z+a.hd+4,bl:14,hFix:a.h,arena:1}));
const FLATS=TOWNS.concat(SITES,BRIDGE_FLATS);
// nomes no mapa grande (como no mapa antigo)
const MAPNAMES=TOWNS.map(t=>({n:t.n,x:t.x,z:t.z})).concat(SITES.map(t=>({n:t.n,x:t.x,z:t.z})));
// ---- pontos fixos do mapa ----
// heliportos (o terreno fica plano em volta deles); o do norte fica no meio do campo do estádio
// [nome, x, z, sem a marca H no chão]: no estádio fica só o helicóptero no meio do campo; a base militar tem heliponto
// [nome, x, z, sem a marca H, altura]: o ÚNICO helicóptero fica no topo do arranha-céu da Ilha Zênite
const TOWER={x:-490+ZEN_DX,z:-60+ZEN_DZ,w:26,h:78,y0:6};   // y0 = chão da Zênite (hFix)
const HPS=[['Torre Zênite',TOWER.x+4,TOWER.z,0,TOWER.y0+TOWER.h+.06]];
// o terreno (relevo, praia e mar) fica em world/terrain.js
// construções com modelo pronto (world/buildings.js): nenhuma — todas as construções têm porta e interior
const BLDS=[];
// prédios com interior (world/structures.js): dá para entrar e subir em todos os andares
// w,d = largura e fundo (m); floors = andares; roof:'gable' = telhado de telha; balcony = varandas
const STRS=[].concat(...TOWNS.map(T=>T.lots.filter(L=>L.S).map(L=>L.S)),SITE_STRS);
// SÍTIOS: casas isoladas e grupinhos de 2 a 4 casas pelo campo, perto das estradas (muito mais casa pelo mapa)
const RURAL=(()=>{let sd=5522;const r=()=>{sd=(sd*16807)%2147483647;return (sd-1)/2147483646};
 const pal=[0xe9e0c6,0xd8cfc0,0xc9b79c,0xb7c0b8,0xe2d6b8,0xcdb99a,0xd9c7a8,0xa9b4b8,0xc4a88a,0xe0d0c0];
 const inTown=(x,z)=>FLATS.some(A=>x>A.x0-70&&x<A.x1+70&&z>A.z0-70&&z<A.z1+70);
 const out=[],pts=[];for(const L of ROADLINES)for(let i=1;i<L.length-1;i++)pts.push(L[i]);
 for(let c=0;c<44&&pts.length;c++){const q=pts[Math.floor(r()*pts.length)],a=r()*6.283,d=70+r()*120,cx=q[0]+Math.cos(a)*d,cz=q[1]+Math.sin(a)*d;
  if(coastMain(cx,cz)<320||inTown(cx,cz))continue;if(out.some(h=>Math.hypot(h.x-cx,h.z-cz)<160))continue;
  const n=r()<.35?1:2+Math.floor(r()*3);
  for(let k=0;k<n;k++){const x=cx+(k%2?1:-1)*(10+r()*16)+(r()-.5)*10,z=cz+(k<2?-1:1)*(8+r()*14);
   if(coastMain(x,z)<260||inTown(x,z)||out.some(h=>Math.hypot(h.x-x,h.z-z)<18))continue;
   const fl=r()<.45?1:2,st=r()<.55?'plaster':r()<.6?'brick':'panel';
   const S={id:'rur'+out.length,x:+x.toFixed(1),z:+z.toFixed(1),w:+(8.5+r()*4).toFixed(1),d:+(7.5+r()*2.5).toFixed(1),floors:fl,rot:[0,Math.PI/2,Math.PI,-Math.PI/2][Math.floor(r()*4)],style:st,color:pal[Math.floor(r()*pal.length)],band:r()<.6?1:0,mg:'rural'+c,rural:1};
   if(r()<.7)S.roof='gable';if(fl>=2&&r()<.5)S.balcony=1;out.push(S)}}
 return out})();
for(const S of RURAL)STRS.push(S);

// ---- BAIRROS e ENTORNOS: casas fora da malha das cidades (ruas de terra/gramado, 'puxadinhos'), e vários prédios em volta dos locais especiais ----
const SUBURB=(()=>{let sd=8801;const r=()=>{sd=(sd*16807)%2147483647;return (sd-1)/2147483646},R_=(a,b)=>a+r()*(b-a);
 const pal=[0xe9e0c6,0xd8cfc0,0xc9b79c,0xb7c0b8,0xe2d6b8,0xcdb99a,0xd9c7a8,0xa9b4b8,0xc4a88a,0xe0d0c0,0xd8b8a0,0xb8c8b0];
 const segD=(x,z)=>{let best=1e9;for(const L of ROADLINES)for(let i=0;i<L.length-1;i++){const a=L[i],b=L[i+1],dx=b[0]-a[0],dz=b[1]-a[1],l2=dx*dx+dz*dz||1;let t=((x-a[0])*dx+(z-a[1])*dz)/l2;t=Math.max(0,Math.min(1,t));const d=Math.hypot(x-(a[0]+dx*t),z-(a[1]+dz*t));if(d<best)best=d}return best};
 let CM=300;const out=[],rects=FLATS.slice();
 const free=(x,z,hw,hd,sp)=>{if(coastMain(x,z)<CM)return false;for(const A of rects)if(x>A.x0-hw-10&&x<A.x1+hw+10&&z>A.z0-hd-10&&z<A.z1+hd+10)return false;for(const h of out)if(Math.abs(h.x-x)<(h.w+hw*2)/2+sp&&Math.abs(h.z-z)<(h.d+hd*2)/2+sp)return false;if(segD(x,z)<Math.max(hw,hd)+12)return false;return true};
 const put=(x,z,w,d,fl,st,rot,color,mg,extra)=>{const S=Object.assign({id:'sub'+out.length,x:+x.toFixed(1),z:+z.toFixed(1),w:+w.toFixed(1),d:+d.toFixed(1),floors:fl,rot,style:st,color,band:r()<.5?1:0,mg,rural:1},extra||{});if(fl<=2&&st!=='panel'&&r()<.6)S.roof='gable';if(fl>=2&&st==='plaster'&&r()<.4)S.balcony=1;out.push(S);return S};
 // 1) vielas de casas saindo de cada cidade para fora (dos 4 lados)
 let lane=0;for(const C of TOWNS){if(C.n==='Zênite')continue;const sides=[[0,-1],[0,1],[-1,0],[1,0]];
  for(const [sx,sz] of sides){const nl=r()<.55?1:0;for(let li=0;li<nl;li++){const hor=sx!==0;const along=hor?R_(C.z0+10,C.z1-10):R_(C.x0+10,C.x1-10);
    let px=hor?(sx>0?C.x1+22:C.x0-22):along,pz=hor?along:(sz>0?C.z1+22:C.z0-22);const nh=2+Math.floor(r()*3),mg='sub'+(lane++);
    for(let k=0;k<nh;k++){const stp=22+r()*10;for(const side of [-1,1]){if(r()<.2)continue;const off=side*(12+r()*5),x=hor?px:px+off,z=hor?pz+off:pz,w=R_(9,13),d=R_(8,10.5),fl=r()<.55?1:2,st=r()<.6?'plaster':r()<.55?'brick':'panel';
      if(!free(x,z,w/2,d/2,9))continue;
      // frente voltada para a viela
      const rot=hor?(side>0?Math.PI:0):(side>0?-Math.PI/2:Math.PI/2);put(x,z,w,d,fl,st,rot,pal[Math.floor(r()*pal.length)],mg)}
      if(hor)px+=sx*stp;else pz+=sz*stp}}}}
 // 2) vários prédios em volta dos locais especiais (fazenda grande, porto, base, usina, galpões, escola...)
 const ring=(S,n,kinds,rmin,rmax)=>{if(!S)return;CM=(S.id==='cais'||S.id==='praia')?40:300;let k=0,tries=0;const mg='comp'+S.id;while(k<n&&tries++<n*60){const kd=kinds[Math.floor(r()*kinds.length)],a=r()*6.283,rr=R_(rmin,rmax),x=(S.x0+S.x1)/2+Math.cos(a)*((S.x1-S.x0)/2+rr),z=(S.z0+S.z1)/2+Math.sin(a)*((S.z1-S.z0)/2+rr);
   const w=R_(kd.w[0],kd.w[1]),d=R_(kd.d[0],kd.d[1]);if(!free(x,z,w/2,d/2,10))continue;
   put(x,z,w,d,kd.f,kd.st,[0,Math.PI/2,Math.PI,-Math.PI/2][Math.floor(r()*4)],kd.c?kd.c[Math.floor(r()*kd.c.length)]:pal[Math.floor(r()*pal.length)],mg,kd.x);k++}CM=300};
 const house={w:[9,12],d:[8,10],f:1,st:'plaster'},house2={w:[10,13],d:[8,10],f:2,st:'plaster'},barn={w:[18,26],d:[10,14],f:1,st:'plaster',c:[0xa33a2a,0x8a3a2e,0x9a4a30]},shed={w:[8,11],d:[6,8],f:1,st:'plaster',c:[0xb9a98c,0x9aa39a]},depot={w:[22,32],d:[12,16],f:1,st:'plaster',c:[0xb8c3c9,0xa9b4b8,0x9fa8a3]},office={w:[11,14],d:[8,10],f:2,st:'brick'};
 ring(SITEBY.fazenda,18,[house,house2,barn,barn,shed,shed,house],8,130);
 ring(SITEBY.cais,14,[depot,depot,office,shed,house],10,90);
 ring(SITEBY.base,10,[depot,shed,office],10,70);
 ring(SITEBY.usina,8,[depot,shed,office],10,60);
 ring(SITEBY.galpoes,10,[depot,depot,shed,office],8,70);
 ring(SITEBY.escola,6,[house,house2,house],8,60);
 ring(SITEBY.praia,8,[house,house2],8,70);
 ring(SITEBY.posto,4,[house,shed],8,50);
 ring(SITEBY.pedreira,5,[shed,shed,office],8,50);
 return out})();
for(const S of SUBURB)STRS.push(S);

// ---- dados do mapa (vazios) que outros sistemas consultam ----
const CX=[],CZ=[],BP=42,LK=[];
// um único ponto de referência no centro (usado por modos, bots e telas). blank: sem cidade de verdade
const CITIES=[{n:'Centro',x:0,z:0,t:'center',blank:1}];
const nearestCity=(x,z)=>{for(const A of FLATS)if(A.n&&x>A.x0-10&&x<A.x1+10&&z>A.z0-10&&z<A.z1+10)return{n:A.n,x:A.x,z:A.z,t:'city',blank:1};return CITIES[0]};
const onRoad=(x,z)=>false;
const inFP=(x,z,m)=>FP.some(b=>x>b.x0-m&&x<b.x1+m&&z>b.z0-m&&z<b.z1+m);
function road(){}
