/* Deadzone · core/main-loop.js
 * Laço principal do jogo (atualização e câmera a cada quadro).
 */
let last=0;
// Proteção: um erro em um quadro não pode congelar a tela.
function loop(t){requestAnimationFrame(loop);try{loopBody(t)}catch(e){dzErr(e);try{ren.render(sc,cam)}catch(_){}}}
// CÂMERA LIVRE 360° nos veículos: arrastar a tela gira a câmera em volta do carro/helicóptero.
// Sem tocar por 2,5 s e andando, ela volta devagar para trás do veículo.
let dcY=0,dcLast=null,dcT=0,dcCar=null;
function dcam(c,dt){if(dcCar!==c){dcCar=c;dcY=0;dcLast=null}
 if(dcLast!=null){const d=((yaw-dcLast+Math.PI*3)%(Math.PI*2))-Math.PI;if(Math.abs(d)>1e-4){dcY+=d;dcT=tt}}
 dcY=((dcY+Math.PI*3)%(Math.PI*2))-Math.PI;
 if(tt-dcT>2.5&&Math.abs(c.spd)>4)dcY*=Math.exp(-dt*1.4);
 const a=c.yaw+dcY;yaw=a;dcLast=a;return a}
// RESOLUÇÃO AUTOMÁTICA: mede o tempo médio dos quadros e ajusta a resolução para não travar
const DYN={acc:0,n:0,k:1,base:0};
function dynRes(dt){return;/* desligado: mudar o tamanho da tela no meio do jogo realocava a imagem inteira e dava travões (3-5 FPS); a resolução fica fixa pela qualidade */if(mode==='lobby'||!(dt>0))return;DYN.acc+=dt;DYN.n++;if(DYN.acc<2)return;const ms=DYN.acc/DYN.n*1000;DYN.acc=0;DYN.n=0;
 const base=DYN.base||(DYN.base=ren.getPixelRatio());let k=DYN.k;if((CFG.q|0)>=2){if(k!==1){DYN.k=1;ren.setPixelRatio(base);rs()}return}/* Alta/Ultra: a resolução que o jogador escolheu (nunca embaça) */if(ms>33&&k>.85)k=Math.max(.85,k-.05);else if(ms<22&&k<1)k=Math.min(1,k+.05);
 if(k!==DYN.k){DYN.k=k;ren.setPixelRatio(base*k);rs()}}
// arma nas costas: deitada de lado encostada nas costas, na diagonal (cano por cima do ombro)
const _sq1=new T.Quaternion(),_sq2=new T.Quaternion(),_sq3=new T.Quaternion();
function slingPose(w,i){const L=(w.ud&&w.ud.mz)?w.ud.mz[0]:.4,s=i?-1:1,bp=typeof bagLv!=='undefined'&&bagLv>0?.07:0;_sq1.setFromAxisAngle(new T.Vector3(0,0,1),s*Math.PI/2);_sq2.setFromAxisAngle(new T.Vector3(1,0,0),-Math.PI/2);_sq3.setFromAxisAngle(new T.Vector3(0,0,1),s*.55);w.quaternion.copy(_sq3).multiply(_sq2).multiply(_sq1);w.position.set(s*.05,.32-L*.42,-.2-bp-i*.045)}
function loopBody(t){const dt=Math.min(.05,(t-last)/1000||0);last=t;tt+=dt;try{dynRes(dt)}catch(e){}smokeTick(dt);if(spec)specTick();
 
 if(mode!=='lobby'&&mode!=='dead'){gt+=dt;while(si<sched.length&&sched[si].lt<=gt)spawnBot(sched[si++])}
 if(mt>0){mt-=dt;if(mt<=0)msg.textContent=''}
 {const s_=cur>=0?slots[cur]:null;wp=s_?s_.t:null;scp=(s_&&(s_.t==='rifle'||s_.t==='sniper'||s_.t==='bow'))?s_.sc:0;silP=(s_&&s_.sil)?1:0;const wv_=s_&&s_.v||'';const k_=wp+':'+scp+':'+silP+':'+wv_;
  if(k_!==rfk){rfk=k_;while(rf.children.length)rf.remove(rf.children[0]);if(wp)rf.add(mkW(wp,scp,silP,0,wv_))}
  const slk_=slots.map(q=>q?q.t+q.sc+q.sil+(q.v||''):'-').join(',')+cur;if(slk_!==slk){slk=slk_;while(sling.children.length)sling.remove(sling.children[0]);while(hipG.children.length)hipG.remove(hipG.children[0]);slots.forEach((q,i)=>{if(!q||i===cur)return;const w=mkW(q.t,q.sc,q.sil,0,q.v);if(i===2){w.position.set(.27,-.1,.04);hipG.add(w)}else{slingPose(w,i);sling.add(w)}})}
  {const vw=vmH.children[0];if(vw){animW(vw,kk,rl,fcd>0&&wp?1-fcd/WS[wp].r:1);const rk=scp===2?.2:1;vw.position.set(Math.sin(tt*1.7)*.0015,Math.sin(tt*2.3)*.0012,-.035*kk*rk);vw.rotation.x=-.05*kk*rk}}
  const vk=(ads&&wp)?k_:'';if(vk!==vmk){vmk=vk;while(vmH.children.length)vmH.remove(vmH.children[0]);if(vk){const vw_=mkW(wp,scp,silP,1,wv_);vmH.add(vw_);const e=(vw_.ud&&vw_.ud.ey)||EY[(wp==='rifle'||wp==='bow'&&scp)?wp+scp:wp];vmH.position.set(e[0],-e[1],e[2])}}
  if(mode!=='ground'){rlOn=0;rl=0;cast=null}
  if(rlOn){if(!s_){rlOn=0;rl=0}else{rlT+=dt;rl=Math.min(.999,rlT/WS[s_.t].rt);if(rlT>=WS[s_.t].rt){const n=Math.min(WS[s_.t].mag-s_.mag,s_.res);s_.mag+=n;s_.res-=n;rlOn=0;rl=0;say('Recarregado',1)}}}
  if(cast){cast.t-=dt;say('Curando... '+Math.ceil(cast.t)+'s',.2);if(cast.t<=0){hp=Math.min(100,hp+(cast.k==='band'?15:100));bag[cast.k]--;cast=null;drawBag();say('Curado!',1.5)}}}
 dw=Math.min(1,dw+dt/.32);kk=Math.max(0,kk-dt*(wp==='pistol'?8:6));if(!wp||mode!=='ground'||dw<1)ads=0;adk+=(ads-adk)*Math.min(1,dt*10);bam.style.background=ads?'rgba(240,168,48,.75)':'';
 let ix=(keys.d||keys.arrowright?1:0)-(keys.a||keys.arrowleft?1:0),iy=(keys.s||keys.arrowdown?1:0)-(keys.w||keys.arrowup?1:0);
 if(jx||jy){ix=jx;iy=jy}
 let l=Math.hypot(ix,iy);if(l>1){ix/=l;iy/=l;l=1}
 const fx=Math.sin(yaw),fz=Math.cos(yaw),dx=fx*-iy-fz*ix,dz=fz*-iy+fx*ix,k=Math.min(1,dt*10);
 if(mode==='ground'){
  if(RIDE)ropeTick(dt);else if(VLT)vaultTick(dt);else{const spd=(6-cr*3-pr*4.8)*(1-.4*adk)*(cast?.5:1)*(mpMove()?1:0)*(window.DZRUSH?1.3:1);/* Rush: anda/corre 30% mais rápido */mvp(dx*spd*l*dt,dz*spd*l*dt);
  P.vy-=20*dt;P.y+=P.vy*dt;{const gy_=GY(P.x,P.z,P.y+.01);if(P.y<=gy_||(P.vy<=0&&P.y-gy_<.4&&P.y-gy_>0&&(Math.abs(gy_-TERH(P.x,P.z))<.01||P.y-gy_<.25))){P.y=gy_;P.vy=0}else if(P.vy<-22&&P.y-gy_>6)openChute()}}
  air+=((P.y>GY(P.x,P.z,P.y)+.02?1:0)-air)*Math.min(1,dt*12);if(window.DZW&&DZW.touch&&(l>.05||P.vy))DZW.touch(P.x,P.y,P.z,dx,dz);{/* caindo de lugar alto (prédio): o botão de pulo vira "Abrir" paraquedas */const hi_=!RIDE&&P.vy<-1&&P.y-GY(P.x,P.z,P.y)>3,rn_=hi_?null:ropeNear(),lb_=hi_?'Abrir':rn_?(rn_.up?'Subir':'Descer'):'Pular';if(lb_!==window.__bjL){window.__bjL=lb_;bj.textContent=lb_;if(hi_)say('Toque em Abrir para usar o paraquedas',2);if(rn_)say(rn_.up?'Toque em Subir para usar a corda':'Toque em Descer para usar a corda',2)}window.__hiF=hi_}cr+=((st===1?1:0)-cr)*k;pr+=((st===2?1:0)-pr)*Math.min(1,dt*3);
  if(firing||keys.f||ads){pl.rotation.y+=(((yaw-pl.rotation.y+Math.PI*3)%(Math.PI*2))-Math.PI)*Math.min(1,dt*14)}
  else if(l>.05){const g=Math.atan2(dx,dz),d=((g-pl.rotation.y+Math.PI*3)%(Math.PI*2))-Math.PI;pl.rotation.y+=d*Math.min(1,dt*12)}
  ph+=dt*l*(11-cr*4)*(window.DZRUSH?1.3:1);cw+=dt*l*4.5;amt+=(l-amt)*k;
  drawSlots();
  fcd-=dt;if(rcA>0&&!firing&&!keys.f){const r_=Math.min(rcA,dt*.1);rcA-=r_;pit=Math.min(.85,pit+r_)}{const s_=cur>=0?slots[cur]:null;if(s_&&(firing||keys.f)&&fcd<=0&&!rlOn&&!cast&&dw>=1&&mpOk()){if(s_.mag>0){fcd=WS[wp].r;kk=1;s_.mag--;fire(fx,fz);if(!s_.sil)try{DZFX.flash(P.x+fx*.9,P.y+1.45-.45*cr-pr,P.z+fz*.9,1)}catch(e){}if(!(window.gunSnd&&gunSnd(s_.v,wp,0,0,s_.sil)))sfx(s_.sil?700:1800,s_.sil?.12:.5,s_.sil?.1:.18,0)}else if(mt<=0)say(s_.res>0?'Recarregue a arma':'Sem munição',1.2)}else if(!s_&&(firing||keys.f))melee()}
 }else if(mode==='sky'||mode==='chute'){
  const ch_=mode==='chute',f_=-iy;fw+=((f_>0?f_:0)-fw)*k;bk+=((f_<0?-f_:0)-bk)*k;sd+=(ix-sd)*k;
  const fc=fw+.6*bk,sp=(ch_?12:26)*(1+.5*fw);
  {const ox_=P.x,oz_=P.z;P.x=MCLX(P.x+(fx*fc-fz*sd)*sp*dt,5);P.z=MCLZ(P.z+(fz*fc+fx*sd)*sp*dt,5);
   // não entra no mar fundo (só na água rasa da beira)
   /* alto no céu pode atravessar o mar (ex.: ir para a Ilha Zênite); só perto da água é que não deixa cair no mar */const nh_=TERH(P.x,P.z);if(nh_<-.9&&nh_<TERH(ox_,oz_)&&P.y-Math.max(0,nh_)<14){P.x=ox_;P.z=oz_}}
  const tv=ch_?-(5+9*fw-2.2*bk):-(40+25*fw-10*bk);P.vy+=(tv-P.vy)*Math.min(1,dt*(ch_?2.5:3));
  P.y+=P.vy*dt;if(ch_)mvp(0,0);if(mode==='sky'&&P.y<GY(P.x,P.z,1e9)+130)openChute();if(P.y<=GY(P.x,P.z,P.y))land();
  pl.rotation.y=yaw;amt+=(0-amt)*k;
 }
 updCars(dt,ix,iy);updAim(dt);updGren(dt);updExpl(dt);if(mode!=='lobby'&&mode!=='dead'&&!MP)zoneUpd(dt);if(MP)mpTick(dt);
 sk+=((mode==='sky'?1:0)-sk)*k;ch+=((mode==='chute'?1:0)-ch)*k;
 {const p1=sat(pr/.4),p2=sat((pr-.4)/.6),kn=Math.max(cr,p1*(1-p2)),ar=(wp&&mode==='ground')?1:0;
  const w=amt*(1-cr*.5)*(1-pr*.9)*(1-air),sA=Math.sin(ph),cA=Math.cos(ph),tb=-1.1*kn-.7*air,kb=1.9*kn+1*air;
  const cs=Math.sin(cw),cm=p2*sat(l*3),hd=p1*(1-p2),sw=sA*.7*w,gm=sat(rl*4)*(1-sat((rl-.5)*4)),rR=(cs+1)/2,rL=(1-cs)/2,cR=Math.max(0,cs)*cm,cL=Math.max(0,-cs)*cm,g2=gm*(1-p2);
  const pRz=lp(lp(.25,lp(.38,.28,rR),cm),-.25+.06*cs*cm,ar),pLz=lp(lp(-.25,-lp(.38,.28,rL),cm),.35-.06*cs*cm,ar);
  const aRx=lp(lp(lp(-sw,-.6,ar),-.5,hd),Math.PI-.55+.2*cs*cm,p2),aRz=lp(lp(lp(.06,-.25,ar),-.15,hd),pRz,p2),aRe=lp(lp(lp(-.2-.3*Math.abs(sA)*w,-1.4,ar),-.3,hd),-1-.35*cL,p2);
  const aLx=lp(lp(lp(lp(sw,-.8,ar),-.5,hd),Math.PI-.55-.2*cs*cm,p2),.1,g2),aLz=lp(lp(lp(lp(-.06,.6,ar),.15,hd),pLz,p2),.2,g2),aLe=lp(lp(lp(lp(-.2-.3*Math.abs(sA)*w,-1.2,ar),-.3,hd),-1-.35*cR,p2),-1.3,g2);
  const G=[tb-sA*.85*w+.1*cR,kb+Math.max(0,cA)*w+.32*cR,tb+sA*.85*w+.1*cL,kb+Math.max(0,-cA)*w+.32*cL,aRx,aRz,aRe,aLx,aLz,aLe,.1*amt+.35*kn,sA*.12*w+.14*cs*cm,-p2*1.2-.3*kn,.95-.33*kn,p2*Math.PI/2,p2*.2,-p2*.85];
  const pR=Math.max(0,sd),pL=Math.max(0,-sd),sw2=Math.sin(tt*1.5)*.08;
  const S=[.3+.2*bk,.6,.3+.2*bk,.6,-.2,1.3,-.3,-.2,-1.3,-.3,-.25,0,-1,.95,1.35+.35*fw-.25*bk,.5,-.85];
  const C=[-.25+sw2-1.25*bk,.4-.25*bk,-.25-sw2-1.25*bk,.4-.25*bk,Math.PI*1.08+1.45*pR,.3+.25*pR,-.25-1.75*pR,Math.PI*1.08+1.45*pL,-.3-.25*pL,-.25-1.75*pL,-.05-.15*bk,0,-.2,.95,.18*fw-.3*bk,0,0];
  const F=G.map((v,i)=>v*(1-sk-ch)+S[i]*sk+C[i]*ch);
  lg1.th.rotation.x=F[0];lg1.kn.rotation.x=F[1];lg2.th.rotation.x=F[2];lg2.kn.rotation.x=F[3];
  aR.sh.rotation.set(F[4],0,F[5]);aR.el.rotation.x=F[6];aL.sh.rotation.set(F[7],0,F[8]);aL.el.rotation.x=F[9];
  tor.rotation.x=F[10]+(pit-.25)*.3*(1-p2)*ar;tor.rotation.y=F[11];head.rotation.x=F[12];hips.position.y=F[13];body.rotation.x=F[14];body.position.set(0,F[15],F[16]);body.rotation.z=.06*cs*cm;hips.rotation.y=.1*cs*cm;tor.rotation.z=-.05*cs*cm-.2*sd*ch;lg1.th.rotation.z=-.12*p2-.06*cL;lg2.th.rotation.z=.12*p2+.06*cR;
  rf.visible=!!ar;rf.rotation.x=-p2*Math.PI/2-.3*g2+(pit-.25)*.4*(1-p2);rf.position.set(.1,.36+.41*p2,.27*(1-p2));rf.rotation.z=0;if(dw<1){const e=dw*dw*(3-2*dw);rf.position.x=lp(0,rf.position.x,e);rf.position.y=lp(.32,rf.position.y,e);rf.position.z=lp(-.4,rf.position.z,e);rf.rotation.x=lp(-1.35,rf.rotation.x,e);rf.rotation.z=.3*(1-e)}rf.position.z-=.05*kk;rf.rotation.x-=.09*kk;if(wp==='bow'){const bq=BC>0?BC/.45:0,ex=Math.max(adk,Math.min(1,BD*3));/* braço do arco esticado para a frente; a mão da corda para no rosto */rf.position.z+=.3*ex-.04*bq;rf.position.y+=.1*ex;rf.rotation.x+=.04*BD}rf.position.y+=Math.abs(Math.sin(cw))*.012*w;
  /* arma longa (coronha atrás da pegada) não pode entrar no corpo: avança, e a coronha vai para o lado direito, fora do tronco */
  if(ar&&wp&&wp!=='bow'&&wp!=='knife'){const w0=rf.children[0];if(w0){if(w0.userData.rear===undefined||w0.userData.rearK!==wp){rf.updateMatrixWorld(true);const inv=new T.Matrix4().copy(rf.matrixWorld).invert();let zm=0;w0.traverse(o=>{if(o.isMesh&&o.geometry){if(!o.geometry.boundingBox)o.geometry.computeBoundingBox();const b=o.geometry.boundingBox.clone().applyMatrix4(new T.Matrix4().multiplyMatrices(inv,o.matrixWorld));zm=Math.min(zm,b.min.z)}});w0.userData.rear=-zm;w0.userData.rearK=wp}
   // coronha apoiada no OMBRO direito (arma na altura do ombro); pistola: dois braços esticados na frente
   const rr=w0.userData.rear,ky=1-p2,lg=rr>.2,tx=lg?-.21:-.05,ty=lg?.5:.55,tz=lg?rr+.03:.42;
   rf.position.x+=(tx-.1)*ky;rf.position.y+=(ty-.36)*ky;rf.position.z+=(tz-.27)*ky;rf.rotation.y=lg?.06*ky:0}}
  /* RECARGA: a arma inclina, a mão esquerda tira o pente, solta, pega outro no cinto, encaixa e dá um tapa; depois volta ao apoio */
  const RLA=ar&&rl>0&&wp&&wp!=='bow'&&wp!=='knife'?(1-p2):0,rlE=RLA?Math.sin(Math.min(1,rl)*Math.PI):0;
  if(RLA){rf.rotation.z+=.32*rlE*RLA;rf.rotation.x-=.14*rlE*RLA}
  if(ar){rf.updateMatrix();const hh=(window.wHG?wHG(rf.children[0],wp):HG[wp]),hv=q=>new T.Vector3(q[0],q[1],q[2]).applyMatrix4(rf.matrix),r_=hv(hh[0]),l_=hv([hh[1][0],hh[1][1],Math.min(hh[1][2],.13)]);
   if(RLA){const w_=rf.children[0],mgp=hv((w_&&w_.ud&&w_.ud.mg)||MG[wp]),belt=new T.Vector3(-.2,.04,.16),ez=x=>x*x*(3-2*x),sg=(a,b)=>ez(Math.max(0,Math.min(1,(rl-a)/(b-a)))),fg=l_.clone(),hand=new T.Vector3();
    let showOld=0,showNew=0;
    const shl=wp==='shotgun'||wp==='sniper';
    if(shl){ // escopeta/sniper: um cartucho por vez (cinto -> porta de carga)
     const n=wp==='shotgun'?4:2,u=Math.max(0,Math.min(.9999,(rl-.12)/.74)),port=mgp.clone().setY(mgp.y-.02);
     if(rl<.12)hand.lerpVectors(fg,belt,sg(0,.12));
     else if(rl>.86)hand.lerpVectors(port,fg,sg(.86,1));
     else{const cyc=u*n,f=cyc-Math.floor(cyc);if(f<.3){hand.copy(belt);showNew=1}else if(f<.8){hand.lerpVectors(belt,port,ez((f-.3)/.5));showNew=1}else{hand.copy(port).setY(port.y-.02*Math.sin((f-.8)/.2*Math.PI))}}
    }else
    if(rl<.18)hand.lerpVectors(fg,mgp,sg(0,.18));                                                    // mão vai até o pente
    else if(rl<.34){hand.copy(mgp);hand.y-=.14*sg(.18,.34);showOld=1}                                // puxa o pente velho para baixo
    else if(rl<.44)hand.lerpVectors(mgp.clone().setY(mgp.y-.14),belt,sg(.34,.44));                   // solta o pente e vai ao cinto
    else if(rl<.56){hand.copy(belt);showNew=1}                                                       // pega o pente novo
    else if(rl<.76){hand.lerpVectors(belt,mgp.clone().setY(mgp.y-.12),sg(.56,.76));showNew=1}        // leva o pente novo à arma
    else if(rl<.86){hand.lerpVectors(mgp.clone().setY(mgp.y-.12),mgp,sg(.76,.84));showNew=1}         // encaixa
    else hand.lerpVectors(mgp,fg,sg(.86,1));                                                           // volta para o apoio da frente
    l_.lerp(hand,RLA);
    if(!window.RLMAG){const mm=new T.MeshStandardMaterial({color:0x1d2024,metalness:.55,roughness:.45});window.RLMAG=new T.Mesh(new T.BoxGeometry(.045,.14,.032),mm);window.RLDROP=new T.Mesh(new T.BoxGeometry(.045,.14,.032),mm);RLMAG.visible=RLDROP.visible=false;rf.parent.add(RLMAG);rf.parent.add(RLDROP);window.RLDV=0}
    RLMAG.visible=!!(showOld||showNew);if(RLMAG.visible){RLMAG.position.copy(l_);RLMAG.position.y+=.02;RLMAG.rotation.set(shl?Math.PI/2:0,0,showOld?.15:-.1);RLMAG.scale.set(shl?.45:1,shl?.5:1,shl?.45:1)}
    if(!shl&&!window.RLSAW&&rl>=.34&&rl<.5){window.RLSAW=1;RLDROP.visible=true;RLDROP.position.copy(mgp).setY(mgp.y-.14);RLDV=0}
    if(rl<.1)window.RLSAW=0;
  }else if(window.RLMAG){RLMAG.visible=false;window.RLSAW=0}
  if(window.RLDROP&&RLDROP.visible){RLDV+=dt*3.2;RLDROP.position.y-=RLDV*dt;RLDROP.rotation.x+=dt*5;if(RLDROP.position.y<-.95)RLDROP.visible=false}
   if(gm>.01&&!RLA){const w_=rf.children[0];l_.lerp(hv((w_&&w_.ud&&w_.ud.mg)||MG[wp]),gm*(1-p2))}
   ik(aL,-1,r_.x,r_.y,r_.z);ik(aR,1,l_.x,l_.y,l_.z); /* o lado do esqueleto é espelhado: a mão de trás (pegada) é a do ombro direito do personagem */animW(rf.children[0],kk,rl,fcd>0?1-fcd/WS[wp].r:1)}}
 if(pr>.05){const pp=sat((pr-.4)/.6),mv_=sat(l*3),c_=Math.sin(cw),k_=pp*mv_;
  head.rotation.x-=.55*pp;tor.rotation.x-=.18*pp*(1+.5*Math.abs(c_)*mv_);hips.rotation.y+=.18*c_*k_;hips.position.y+=.02*Math.abs(c_)*k_;
  lg1.kn.rotation.x+=.28*Math.max(0,c_)*k_;lg2.kn.rotation.x+=.28*Math.max(0,-c_)*k_;lg1.th.rotation.x-=.08*Math.max(0,c_)*k_;lg2.th.rotation.x-=.08*Math.max(0,-c_)*k_;lg1.th.rotation.z-=.18*Math.max(0,c_)*k_;lg2.th.rotation.z+=.18*Math.max(0,-c_)*k_;body.position.y-=.03*pp}
 if(ml>0){ml=Math.max(0,ml-dt);const q_=1-ml/.35,s_=Math.sin(Math.min(1,q_)*Math.PI);if(mode==='ground'){aR.sh.rotation.set(mlK?-1.2-.6*s_:-1.3-.9*s_,mlK?-.5*s_:0,mlK?-.4+.9*s_:.1);aR.el.rotation.x=-.25-(1-s_)*.7;tor.rotation.y=-.45*s_;tor.rotation.x+=.1*s_}}
 knf.visible=ml>0&&!!mlK&&mode==='ground';
 animExtra(dt);try{const g_=mode==='ground'&&ml<=0;CH.loco={w:mode==='lobby'?1:g_?(1-cr)*(1-Math.min(1,pr*3))*(1-air):0,sp:g_?amt*(6-cr*3)*(1-.4*adk)*(cast?.5:1):0,arm:!!(rf.visible||cast||GA||TH||ml>0),fw:l>.05?(dx*Math.sin(pl.rotation.y)+dz*Math.cos(pl.rotation.y))/l:1}}catch(e){}pl.position.set(P.x,P.y,P.z);if(mode==='drive'&&drv)seatPose(dt,typeof ix!=='undefined'?ix:0);else if(RIDE&&mode==='ground')ropePose();else if(VLT&&mode==='ground')vaultPose();else if(pl.rotation.x||pl.rotation.z){pl.rotation.x=0;pl.rotation.z=0}shd.visible=mode==='ground'||mode==='lobby';shd.position.x=P.x;shd.position.z=P.z;{const g_=GY(P.x,P.z,P.y);shd.position.y=g_+.03;shd.scale.setScalar(Math.max(.4,1-(P.y-g_)*.2))};
 if(window.DZChute&&DZChute.ready)DZChute.update(dt,fw,bk,sd);else{canopy.position.set(P.x,P.y+1.6,P.z);canopy.rotation.set(.55*fw-.3*bk,yaw,sd*.3,'YXZ')}
 {const LD_=[34,44,60,80][Math.max(0,Math.min(3,CFG.q|0))];for(const o of loot){const vv=!o.box&&Math.abs(o.x-P.x)+Math.abs(o.z-P.z)<LD_&&!MP;if(o.top.visible!==vv)o.top.visible=vv}}/* loot só de perto */
 for(const b of bots){try{
  if(b.trn&&window.dzTrnBot){dzTrnBot(b,dt);continue}/* bots do treino (Vila de Treino) */
  if(b.air){
   if(b.waitForPlayer){
    if(mode==='plane'){
     b.x=pS.x+pD.x*PLV*gt+(b.waitOffsetX||0);b.z=pS.z+pD.z*PLV*gt+(b.waitOffsetZ||0);b.y=PLY;
     b.g.position.set(b.x,b.y,b.z);b.g.visible=true;continue;
    }
    b.waitForPlayer=false;b.tx=P.x+(b.waitOffsetX||0)*2;b.tz=P.z+(b.waitOffsetZ||0)*2;
   }
   if(!b.ch&&b.y<b.op){b.ch=1;b.cn.visible=true}
   b.vy+=((b.ch?-5.5:-48)-b.vy)*Math.min(1,dt*(b.ch?2.5:4));b.y+=b.vy*dt;
   const ddx=b.tx-b.x,ddz=b.tz-b.z,dd=Math.hypot(ddx,ddz),tl=Math.max(.6,b.y/Math.max(3,-b.vy)),spb=Math.min(b.ch?14:30,dd/tl);
   if(dd>.5){b.x+=ddx/dd*spb*dt;b.z+=ddz/dd*spb*dt;b.g.rotation.y=Math.atan2(ddx,ddz)}
   b.g.position.set(b.x,Math.max(b.y,TERH(b.x,b.z)),b.z);b.g.visible=Math.hypot(P.x-b.x,P.z-b.z,P.y-b.y)<220;
   if(b.y<=TERH(b.x,b.z)){b.air=0;b.cn.visible=false;mvE(b,0,0)}continue}
  if(b.dead){b.dt+=dt;deadPose(b,dt);if(b.dt>5)b.g.visible=false;continue}
  if(b.kn&&window.dzKnBot){dzKnBot(b,dt);continue}/* derrubado: espera reanimação */
  if(Math.hypot(b.x-zX,b.z-zZ)>zR){b.hp-=dt*(1.5+zI*1.2);if(b.hp<=0){killBot(b,0);continue}b.tgt=null;b.tx=zX+(b.zx??(b.zx=R(-40,40)));b.tz=zZ+(b.zz??(b.zz=R(-40,40)));b.wt=3}
  const ex=P.x-b.x,ez=P.z-b.z,dp=Math.hypot(ex,ez);let mv=0;b.g.visible=dp<150;
  /* VISÃO DO BOT: só caça se tiver ARMA e MUNIÇÃO; enxerga até 180 m, mas só alveja quem está com linha de visão livre (sem parede/fumaça) */
  let tg=null;const armed=!!b.w&&(b.ammoN===undefined||b.ammoN>0);
  if(armed){b.ft-=dt;if(b.ft<=0){b.ft=.5;const VR2=32400,cand=[];
    if(!b.team&&(mode==='ground'||mode==='drive')&&vSnd(0)){const d2=dp*dp+hAl()*hAl();if(d2<VR2)cand.push(['P',d2])}
    for(const o of bots){if(o===b||o.dead||o.air||(o.team||0)===(b.team||0))continue;const dx_=o.x-b.x,dz_=o.z-b.z,d2=dx_*dx_+dz_*dz_;if(d2<VR2)cand.push([o,d2])}
    cand.sort((p_,q_)=>p_[1]-q_[1]);let pick=null,pd=1e18;
    for(let i=0;i<cand.length&&i<4;i++){const c=cand[i],tp=c[0]==='P'?P:c[0],ty_=c[0]==='P'?P.y+1.2:TERH(tp.x,tp.z)+1.2,by_=TERH(b.x,b.z)+1.3;
     if(!(window.dzShotBlk?dzShotBlk(b,b.x,by_,b.z,tp.x,ty_,tp.z):blocked(b.x,by_,b.z,tp.x,ty_,tp.z))&&!smokeB(b.x,b.z,tp.x,tp.z)){pick=c[0];pd=c[1];break}}
    if(pick){b.tg=pick;b.seen=3}else{b.seen=(b.seen||0)-.5;if(b.seen<=0)b.tg=null}
    ghTg(b,Math.min(180,pick?Math.sqrt(pd):180))}
   tg=b.tg;if(tg&&tg!=='P'&&(tg.dead||tg.air))tg=b.tg=null;if(tg==='P'&&(mode!=='ground'&&mode!=='drive'||!vSnd(0)))tg=b.tg=null}else b.tg=null
  if(b.w&&tg){const tp=tg==='P'?P:tg,tx=tp.x-b.x,tz=tp.z-b.z,td=Math.hypot(tx,tz)||1;b.g.rotation.y=Math.atan2(tx,tz);b.cd-=dt;
   /* linha de visão e "dentro de casa" são conferidas a cada 0,3 s (barato) */
   b.vt=(b.vt||0)-dt;if(b.vt<=0){b.vt=.3;const ty_=tg==='P'?P.y+1.2:TERH(tg.x,tg.z)+1.2,by_=TERH(b.x,b.z)+1.3;
    b.clr=!(window.dzShotBlk?dzShotBlk(b,b.x,by_,b.z,tp.x,ty_,tp.z):blocked(b.x,by_,b.z,tp.x,ty_,tp.z))&&!smokeB(b.x,b.z,tp.x,tp.z);
    b.inB=FP.find(v=>v.S&&botInside(v,b.x,b.z))||null;b.inT=b.inB?(b.inT||0)+.3:0;b.tIn=!!(b.inB&&botInside(b.inB,tp.x,tp.z))}
   /* só atira com visão limpa e fora de casa (dentro de casa só se o alvo estiver na mesma casa); senão corre até ficar de frente para o alvo */
   const canShoot=!!b.clr&&(!b.inB||b.tIn||b.inT>8);if(b.clr)b.seen=3;
   if(!canShoot||td>14){botNavigate(b,tp.x,tp.z,canShoot?2.2:3,dt);mv=1}
   if(canShoot&&b.cd<=0){b.cd=R(1,1.8);b.kk=1;botShot(b,dp);if(b.ammoN!==undefined)b.ammoN=Math.max(0,b.ammoN-1);const pr=Math.max(.2,1-td/220);
    if(tg==='P'){if(Math.random()<.5*pr){hurtP(b.w==='shotgun'?(dp<20?14:3):b.w==='rifle'?7:5,b);if(!b.sil)pingDir(b.x,b.z,'hit')}}
    else if(Math.random()<.4*pr)hurtB2(tg,b,b.w==='shotgun'?(td<20?18:5):b.w==='rifle'?9:7)}}
  else if(b.isCompanion&&window.dzRvBot&&dzRvBot(b,dt)){mv=b.rvMv}/* indo reanimar um aliado */
  else if(!b.w||b.ammoN===0){mv=botLoot(b,dt)}
  else if(b.isCompanion){const followD=Math.hypot(P.x-b.x,P.z-b.z);if(followD>8){botNavigate(b,P.x,P.z,2.7,dt);mv=1}else{mv=0;b.tgt=null}}
  else{b.wt-=dt;if(b.wt<=0||Math.hypot(b.tx-b.x,b.tz-b.z)<1.5){b.tx=b.x+R(-40,40);b.tz=b.z+R(-40,40);b.wt=R(5,10)}
   botNavigate(b,b.tx,b.tz,2.5,dt);mv=1}
  if(mv&&mode==='ground'&&dp<32&&b.team!==1&&vSnd(0)){b.st-=dt;if(b.st<=0){b.st=.5;pingDir(b.x,b.z,'step')}}
  b.g.position.set(b.x,TERH(b.x,b.z),b.z);{const t_=b.g.rotation.y;if(b.sy==null)b.sy=t_;b.sy+=(((t_-b.sy+Math.PI*3)%(Math.PI*2))-Math.PI)*Math.min(1,dt*9);b.g.rotation.y=b.sy}if(b.g.visible)animBot(b,dt,mv,dp)}catch(e_){/* um bot com erro não pode travar a câmera nem os outros bots */if(!b.__e){b.__e=1;dzErr(e_)}}}
 if(hp<=0&&mode!=='dead'&&!MP)die();
 if(trt>0){trt-=dt;if(trt<=0)trl.visible=false}
 if(plane.visible){for(const p of props)p.rotation.z+=dt*45;plane.position.set(pS.x+pD.x*PLV*gt,PLY,pS.z+pD.z*PLV*gt);if(gt>=PLT&&mode==='plane')jumpOut();if(gt>PLT+8)plane.visible=false}
 $('hpi').style.width=Math.max(0,hp)+'%';updArm();$('wpt').textContent=mode==='drive'?carTxt():wp?WS[wp].n+(scp?' · '+(scp===3?8:scp)+'x':'')+(silP?' · SIL':'')+' · '+slots[cur].mag+'/'+slots[cur].res+(rlOn?' · recarregando':''):(mode==='ground'?'Sem arma':'');$('alive').textContent='Vivos: '+alive;$('kl').textContent='Abates: '+kills;
 cross.style.display=(mode==='ground'&&wp&&adk<.3)?'block':'none';refreshLoot();
 insB=null;if(mode==='ground'&&!RIDE)for(const b of FP)if(P.x>b.x0&&P.x<b.x1&&P.z>b.z0&&P.z<b.z1){insB=b;break}insK+=((insB?1:0)-insK)*Math.min(1,dt*4);
 if(mode==='lobby'){pl.rotation.y=lobRot;pl.visible=true;cam.position.set(P.x,1.25,P.z+3.5+(window.dzLobBack||0));cam.lookAt(P.x,1.0,P.z)}
 else if(mode==='plane'){const cp=Math.cos(op),D=58;cam.position.set(plane.position.x+Math.sin(oy)*cp*D,plane.position.y+Math.sin(op)*D,plane.position.z+Math.cos(oy)*cp*D);cam.lookAt(plane.position)}
 else if(mode==='ground'){const gyc=RIDE?P.y:GY(P.x,P.z,P.y),/* na corda a câmera acompanha a altura do personagem */ty=gyc+(P.y-gyc)*.6+1.6-.45*cr-pr-.3*insK,cd=lp(3.1,2.1,insK),so=lp(.62,.42,insK),c2=Math.cos(pit),rx=-fz,rz=fx,lk=pit-.12,cl=Math.cos(lk);
  const ax=P.x-fx*cd*c2+rx*so,az=P.z-fz*cd*c2+rz*so,ay=Math.max(gyc+.35,ty+.2+Math.sin(pit)*cd),atx=ax+fx*30*cl,aty=ay-Math.sin(lk)*30,atz=az+fz*30*cl;
  const eh=P.y+Math.max(.35,1.55-.5*cr-1.2*pr),bx=P.x+fx*.3,bz=P.z+fz*.3,l2=pit-.25,c3=Math.cos(l2),btx=bx+fx*30*c3,bty=eh-Math.sin(l2)*30,btz=bz+fz*30*c3;
  let cx_=lp(ax,bx,adk),cy_=lp(ay,eh,adk),cz_=lp(az,bz,adk);if(insB){cx_=Math.max(insB.x0+.4,Math.min(insB.x1-.4,cx_));cz_=Math.max(insB.z0+.4,Math.min(insB.z1-.4,cz_));cy_=Math.min(cy_,gyc+2.6);if(insB.S){/* prédio: a câmera não atravessa lajes (não vê o andar de cima) nem entra nos degraus */const CE=window.DZCEIL||[],cel=(x,z)=>{let c=1e9;for(const q of CE)if(x>q.x0-.3&&x<q.x1+.3&&z>q.z0-.3&&z<q.z1+.3&&q.y>P.y+1.2&&q.y<c)c=q.y;return c-.3};cx_=Math.max(insB.x0+.5,Math.min(insB.x1-.5,cx_));cz_=Math.max(insB.z0+.5,Math.min(insB.z1-.5,cz_));const hp_=Math.min(cel(P.x,P.z),P.y+2.2);let ty_=Math.min(cy_,cel(cx_,cz_));for(let it=0;it<7&&(GY(cx_,cz_,ty_)+.5>ty_||ty_<Math.min(hp_,P.y+1.2));it++){cx_+=(P.x-cx_)*.3;cz_+=(P.z-cz_)*.3;ty_=Math.min(Math.max(ty_,GY(cx_,cz_,ty_)+.5,Math.min(hp_,P.y+1.2)),cel(cx_,cz_))}cy_=ty_}}{/* câmera não atravessa paredes: puxa para perto do personagem */const hx=P.x+rx*.25,hy=gyc+1.55-.4*cr-.8*pr,hz=P.z+rz*.25;let px=hx,py=hy,pz=hz,k=1;for(let i=1;i<=8;i++){const u=i/8,nx=hx+(cx_-hx)*u,ny=hy+(cy_-hy)*u,nz=hz+(cz_-hz)*u;if(blocked(px,py,pz,nx,ny,nz)){k=Math.max(.12,u-.18);break}px=nx;py=ny;pz=nz}if(k<1){cx_=hx+(cx_-hx)*k;cy_=hy+(cy_-hy)*k;cz_=hz+(cz_-hz)*k}}cam.position.set(cx_,cy_,cz_);cam.lookAt(lp(atx,btx,adk),lp(aty,bty,adk),lp(atz,btz,adk))}
 else if(mode==='drive'&&drv.heli){const c=drv,d_=15+Math.abs(c.spd)*.14+Math.min(10,c.y*.04),cy=dcam(c,dt);cam.position.set(c.x-Math.sin(cy)*d_*Math.cos(pit*.6),Math.max(1.5,c.y+4.6+Math.sin(pit)*9),c.z-Math.cos(cy)*d_*Math.cos(pit*.6));cam.lookAt(c.x+Math.sin(cy)*6,c.y+2,c.z+Math.cos(cy)*6)}
 else if(mode==='drive'){const c=drv,d_=8.5+Math.abs(c.spd)*.08,cy=c.g.position.y||0,ya=dcam(c,dt);const cx_=c.x-Math.sin(ya)*d_*Math.cos(pit*.5),cz_=c.z-Math.cos(ya)*d_*Math.cos(pit*.5);cam.position.set(cx_,Math.max(cy+3.4+Math.sin(pit)*5,TERH(cx_,cz_)+1.2),cz_);cam.lookAt(c.x+Math.sin(ya)*4,cy+1.2,c.z+Math.cos(ya)*4)}
 else{/* com o paraquedas aberto a câmera se afasta e mira entre o jogador e o velame, para ver o paraquedas inteiro */const ty=(mode==='ground'?P.y*.6+1.6-.45*cr-pr:P.y+1+3*ch),cd=mode==='ground'?6.5:8+6*ch;
  cam.position.set(P.x-fx*cd*Math.cos(pit),ty+.2+Math.sin(pit)*cd,P.z-fz*cd*Math.cos(pit));cam.lookAt(P.x,ty,P.z)}
 {const air=mode==='plane'||mode==='sky'||mode==='chute'||(mode==='drive'&&drv&&drv.heli&&drv.y>14);if(air!==wasAir){wasAir=air;{const F_=window.__dzFar||380;cam.far=air?3400:F_;sc.fog.near=air?600:F_*.3;sc.fog.far=air?3000:F_*.92}sky.scale.setScalar(air?11:.62);cam.updateProjectionMatrix()}
  // no ar a neblina fica sempre longe (sair do lobby voltava a neblina do chão e escondia a ilha)
  if(air&&(sc.fog.near!==600||sc.fog.far!==3000)){sc.fog.near=600;sc.fog.far=3000}}
 if(mode==='ground')pl.visible=adk<.85;{const sv=mode==='ground'&&adk>.85&&scp>0;sce.style.display=sv?'block':'none';if(sv)sce.className='s'+scp}
 {const fv=lp(lp(65,58,insK),scp===3?46:wp==='pistol'?44:52,adk);if(Math.abs(cam.fov-fv)>.05){cam.fov=fv;cam.updateProjectionMatrix()}}
 {let nd=null,bd=2.6;if(mode==='ground')for(const d of doors){if(d.y!=null&&Math.abs(d.y-P.y)>1.6)continue;/* só portas do andar do personagem */const q=Math.hypot(d.x-P.x,d.z-P.z);if(q<bd){bd=q;nd=d}}bf2.style.display=mode==='ground'?'flex':'none';{const cn_=mode==='drive'||(mode==='ground'&&nearCar);$('bv').style.display=cn_?'flex':'none';$('bv').textContent=mode==='drive'?'Sair':'Entrar';{const hv=(mode==='drive'&&drv&&drv.heli)?'flex':'none';if(hv==='none')HK.u=HK.d=0;$('bhu').style.display=$('bhd').style.display=hv}$('bu').style.display=(cn_&&bag.fuel>0)?'flex':'none';$('bg').style.display=(mode==='ground'&&bag.gren>0)?'flex':'none';$('bg').textContent='💣x'+bag.gren;$('bgl').style.display=(mode==='ground'&&bag.gel>0)?'flex':'none';$('bgl').textContent='🧊x'+bag.gel;bf.textContent=TS?'Lançar':wp?'Atirar':'Atacar'}nearDoor=nd;if(CFG.autoDoor&&nd&&!nd.open&&bd<1.9&&performance.now()-(nd.mc||0)>4000){nd.open=1;sfx(220,.3,.18,0)}bo.style.display=nd?'flex':'none';if(nd)bo.textContent=nd.open?'Fechar':'Abrir';
  for(const d of doors){const tg=d.open?1.7:0;if(Math.abs(d.a-tg)>.003){d.a+=(tg-d.a)*Math.min(1,dt*6);d.piv.rotation.y=d.a;d.bx.off=d.a>.5?1:0;if(d.ii!=null)DZDOORU(d)}}
  updLights(dt);if(mode==='ground'){const cc=nearestCity(P.x,P.z),cn=cc&&cc.t==='city'?cc.n:null;if(cn!==curCity){curCity=cn;if(cn)say('📍 '+cn,3)}}}
 sky.position.copy(cam.position);sky.scale.setScalar(cam.far*.92/540);sky.material.uniforms.uT.value+=dt;{const sy_=(mode==='ground'||mode==='chute'||mode==='sky')?GY(P.x,P.z,P.y):0;sun.position.set(P.x+55,90+sy_,P.z+30);sun.target.position.set(P.x,sy_,P.z)};
 mm.style.display=(mode==='lobby'||mode==='dead')?'none':'block';if(mm.style.display==='block')drawMM(dt);if(bmap.style.display==='flex'&&(bmT-=dt)<=0){bmT=.2;drawBig()}
 {const mk=$('mkd');if(MK.length&&mode!=='lobby'&&mode!=='dead'){const c=mode==='plane'?plane.position:P;mk.textContent='📍 '+Math.round(Math.min(...MK.map(m=>Math.hypot(m.x-c.x,m.z-c.z))))+' m'}else mk.textContent=''}
 {const vmOn=mode==='ground'&&adk>.85&&!!wp;vmH.visible=vmOn;
  if(vmOn&&(scp===2||scp===3)){const f2=scp===3?6.2:16;if(cam2.fov!==f2){cam2.fov=f2;cam2.updateProjectionMatrix()}vmH.visible=false;cam2.position.copy(cam.position);cam2.quaternion.copy(cam.quaternion);ren.setRenderTarget(rt);ren.render(sc,cam2);ren.setRenderTarget(null);vmH.visible=true}}
 ren.render(sc,cam)}
setLabel();
// o laço só começa depois que todos os arquivos do jogo foram carregados
if(document.readyState==="loading")addEventListener("DOMContentLoaded",()=>requestAnimationFrame(loop));else requestAnimationFrame(loop);
