'use strict'
const $=s=>document.getElementById(s),names='용암 지대/깊은 동굴/크리스털 동굴/지하 유적/지하 숲/지상 입구/구름 협곡/열린 하늘/살구빛 노을/달빛 하늘/지구 궤도/나선 은하/차원의 공허'.split('/'),steps=[0,15,30,45,70,95,120,155,190,225,260,310,360,410]
const effects=['불씨와 용암 방울','푸른 물방울','결정 조각과 섬광','유적의 빛 고리','잎사귀와 꽃가루','꽃잎과 풀잎','폭포 물보라와 구름','폭신한 구름 조각','살구빛 구름과 햇살','달빛 별가루','궤도 빛줄기','나선형 별무리','차원 고리와 파편']
const colors='ffaf49 81e3ff ffadf2 74efd3 b7e94f fff1a2 c4eeff f3faff ffd6b4 fff1ac 80deff ffc4f3 aca1ff'.split(' ').map(c=>'#'+c)
const clamp=(x,a,b)=>Math.max(a,Math.min(b,x)),wrap=n=>(n+13)%13,span=z=>steps[z+1]-steps[z]
const zone=f=>steps.findLastIndex((v,i)=>i<13&&v<=((f%410)+410)%410)
const phase=f=>f>=410?410:f
let mode=0,size=1,pick=0,scroll=82,clock=0,real=0,play=!matchMedia('(prefers-reduced-motion: reduce)').matches,auto=play,ready=false
let jump=null,hit=null,nextAt=1.15,side=0,serial=0,last='',mixEnd=null
const cat=new Image(),hud={},art=[[],[]],screens=[...document.querySelectorAll('.screen')]
function geometry(){let h=size?1280:1048;return {h,H:h-254,m:size?10.8:75.1,cell:size?56.94:44.08}}
function offset(z,f,style){
 let d=(f-(steps[z]+span(z)/2)+615)%410-205
 return d*(style?.24/span(z):(z<7?.012:z<9?.009:.0011)*Math.min(1,24/span(z)))
}
function layer(screen,n){
 const [bg,fg]=screen.querySelectorAll('canvas'),ctx=fg.getContext('2d')
 const g=bg.getContext('webgl',{alpha:false,antialias:false,depth:false,preserveDrawingBuffer:true})
 let drawBG
 if(g){
  let prog=g.createProgram()
  function shader(type,src){
   const s=g.createShader(type);g.shaderSource(s,src);g.compileShader(s)
   if(!g.getShaderParameter(s,g.COMPILE_STATUS))throw Error(g.getShaderInfoLog(s))
   g.attachShader(prog,s)
  }
  shader(g.VERTEX_SHADER,'attribute vec2 pos;varying vec2 uv;void main(){uv=vec2(pos.x*.5+.5,.5-pos.y*.5);gl_Position=vec4(pos,0.,1.);}')
  shader(g.FRAGMENT_SHADER,$('shader').textContent)
  g.linkProgram(prog);if(!g.getProgramParameter(prog,g.LINK_STATUS))throw Error(g.getProgramInfoLog(prog))
  g.useProgram(prog)
  const v=g.createBuffer();g.bindBuffer(g.ARRAY_BUFFER,v);g.bufferData(g.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),g.STATIC_DRAW)
  const a=g.getAttribLocation(prog,'pos');g.enableVertexAttribArray(a);g.vertexAttribPointer(a,2,g.FLOAT,false,0,0)
  let U={};for(let key of ['beforeTex','mainTex','afterTex','offsetY','route','clock','margin','renew','contact'])U[key]=g.getUniformLocation(prog,key)
  ;['beforeTex','mainTex','afterTex'].forEach((key,i)=>g.uniform1i(U[key],i))
  g.uniform1f(U.renew,n)
  const textures=new Map()
  function bind(i,z){
   g.activeTexture(g.TEXTURE0+i)
   if(textures.has(z)){g.bindTexture(g.TEXTURE_2D,textures.get(z));return}
   const tex=g.createTexture();textures.set(z,tex);g.bindTexture(g.TEXTURE_2D,tex)
   g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MIN_FILTER,g.LINEAR)
   g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MAG_FILTER,g.LINEAR)
   for(let k of [g.TEXTURE_WRAP_S,g.TEXTURE_WRAP_T])g.texParameteri(g.TEXTURE_2D,k,g.CLAMP_TO_EDGE)
   g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,art[n][z])
  }
  let bound=-1
  drawBG=(z,local,margin,H)=>{
   if(bound!==z){
    let ids=[wrap(z-1),z,wrap(z+1)]
    for(let [k,tex] of textures)if(!ids.includes(k)){g.deleteTexture(tex);textures.delete(k)}
    ids.forEach((k,i)=>bind(i,k));bound=z
   }
   g.viewport(0,0,591,H)
   g.uniform1f(U.margin,margin);g.uniform1f(U.clock,clock)
   g.uniform3f(U.offsetY,offset(wrap(z-1),scroll,n),offset(z,scroll,n),offset(wrap(z+1),scroll,n))
   g.uniform4f(U.route,z,local,span(z),0)
   g.uniform3f(U.contact,hit?(hit.side?1-margin:margin):0,hit?hit.y:0,hit?real-hit.time:9)
   g.drawArrays(g.TRIANGLES,0,3)
  }
  bg.addEventListener('webglcontextlost',e=>e.preventDefault())
  bg.addEventListener('webglcontextrestored',()=>location.reload())
 }else{
  const c=bg.getContext('2d'),tmp=document.createElement('canvas'),q=tmp.getContext('2d')
  drawBG=(z,local,margin,H)=>{
   if(tmp.height!==H){tmp.width=591;tmp.height=H}
   function paint(context,j){
    let scale=n?.735:j<7?.72:j<9?.8:.977
    context.drawImage(art[n][j],0,H*(.5+(.5*-1+offset(j,scroll,n))/scale),591,H/scale)
   }
   paint(c,z)
   for(let k of [-1,1]){
    let seam=.5+(local-(k===1?span(z):0))/18
    if((k<0&&seam>=1.3)||(k>0&&seam<=-.30))continue
    q.clearRect(0,0,591,H);paint(q,wrap(z+k))
    let mask=q.createLinearGradient(0,H*(seam-.28),0,H*(seam+.28))
    mask.addColorStop(0,k>0?'black':'transparent');mask.addColorStop(1,k>0?'transparent':'black')
    q.globalCompositeOperation='destination-in';q.fillStyle=mask;q.fillRect(0,0,591,H);q.globalCompositeOperation='source-over';c.drawImage(tmp,0,0)
   }
   let shade=c.createLinearGradient(0,0,591,0)
   for(let p of [0,margin+.13,.87-margin,1])shade.addColorStop(p,p===0||p===1?'#10204010':'#10204099')
   c.fillStyle=shade;c.fillRect(0,0,591,H)
  }
 }
 function resize(){
  const {h,H}=geometry()
  screen.style.aspectRatio='591/'+h;fg.width=bg.width=591;fg.height=h;bg.height=H
  bg.style.height=H/h*100+'%';bg.style.top=97/h*100+'%'
 }
 screen.onclick=e=>{
  if(!ready)return
  const r=screen.getBoundingClientRect(),{h,H}=geometry()
  const y=((e.clientY-r.top)/r.height*h-97)/H
  if(y>=0&&y<=1)launch(+(e.clientX>r.left+r.width/2),clamp(y,.097,.80))
 }
 return {resize,draw(z,local){
  if(screen.parentNode.hidden)return
  const {m,H,h,cell}=geometry()
  drawBG(z,local,m/591,H)
  const c=ctx
  c.clearRect(0,0,591,h);c.drawImage(hud[mode+'_'+h],0,0)
  if(!mode){
   c.textAlign='center';c.textBaseline='alphabetic'
   for(const [x,width,col,y,font] of [[147,105,'#ffedb1',74,35],[340,150,'#dceaff',77,42]]){
    c.fillStyle=col;c.fillRect(x-width/2,38,width,44)
    c.fillStyle='#111c50';c.font=font+'px digits, sans-serif';c.fillText(String(Math.floor(scroll)),x,y)
   }
  }
  c.save();c.beginPath();c.rect(0,97,591,H);c.clip();c.translate(0,97)
  ambient(c,n,H,m)
  if(hit)burst(c,n,H,m)
  let x=m+4.5*cell,y=H-2*cell,tilt=0
  if(jump){
   let f=(real-jump.time),t=clamp(f<.43?f/.43:1-(f-.43)/.62,0,1)
   let dir=jump.side?1:-1
   x+=( (jump.side?591-m-.46*cell:m+.46*cell)-x )*t
   y+=(jump.y*H+.54*cell-y)*t-4*t*(1-t)*Math.min(1.65*cell,jump.y*H*.18)
   tilt=dir*Math.sin(Math.PI*t)*(f<.43?.14:-.09)
  }
  c.translate(x,y);c.rotate(tilt)
  c.drawImage(cat,28,5,153,182,-.5*cell,-1.19*cell,cell,cell*1.19)
  c.restore()
 }}
}
function site(z,s,v,n){
 const locations=n?{4:[[.04,.15,.34,.51,.68,.93],[.04,.20,.33,.54,.77,.87]],5:[[.05,.43,.49,.9],[.06,.28,.37,.71,.82]],7:[[.07,.26,.63,.9],[.04,.23,.4,.62,.92]]}:{4:[[.01,.13,.18,.30,.44,.51,.68,.73,.91],[.07,.14,.30,.36,.56,.83,.90]],5:[[.04,.28,.63,.96],[.03,.25,.46,.765]]}
 if(locations[z])return locations[z][s].some(p=>Math.abs(p-v)<(z===7?.122:.065))
 if(!n&&z===7)return s?!(v>.12&&v<.21||v>.46&&v<.57):!(v>.29&&v<.37)
 return true
}
function launch(s,y){
 if(jump&&real-jump.time<.44)return
 jump={side:s,y,time:real};nextAt=real+3.15
}
function contact(){
 let {side:s,y}=jump,z=zone(scroll+(.5-y)*18)
 const mapped=n=>.5+(y-.5)*(n?.735:z<7?.72:.8)-offset(z,scroll,n)
 hit={side:s,y,z,time:real,seed:++serial,active:[0,1].map(n=>site(z,s,mapped(n),n))}
}
function disc(c,x,y,r){c.beginPath();c.arc(x,y,r,0,Math.PI*2);c.fill()}
function star(c,r){
 c.beginPath();c.moveTo(0,-r)
 for(let i=0;i<4;i++){c.quadraticCurveTo(0,0,r,0);c.rotate(Math.PI/2)}
 c.fill()
}
function rng(a){let t=Math.sin(a*65.721)*4712.413;return t-Math.floor(t)}
function burst(c,n,H,m){
 let {side:s,y,z,time,seed,active}=hit,t=real-time
 if(t>.99)return
 let dir=s?-1:1,x=s?591-m:m
 c.save();c.translate(x,H*y)
 let r=clamp(t/.48,0,1)
 c.globalAlpha=(1-r)*(active[n]?.74:.3)
 c.strokeStyle=colors[z];c.lineWidth=2
 c.beginPath();c.arc(0,0,8+38*r,0,Math.PI*2);c.stroke()
 if(active[n])for(let j=0;j<13;j++){
  let k=seed*33+j*5,u=t/(.48+rng(k)*.49)
  if(u>=1)continue
  let a=rng(k+1)*2.7-1.8,p=(30+100*rng(k+2))*u
  let dx=dir*Math.cos(a)*p,dy=Math.sin(a)*p+(z===0?-59:z>=6?-38:76)*u*u
  if(z>=10){let angle=rng(k)*6.28+u*(z===11?4:1.8);dx=dir*(p*.45+p*.55*Math.cos(angle));dy=Math.sin(angle)*p*.64}
  c.save();c.translate(dx,dy);c.rotate((rng(k+3)-.5)*(3+u*9))
  let b=(4+rng(k+4)*5)*(1-u*u)
  c.globalAlpha=.95*(1-u*u);c.fillStyle=j%3?colors[z]:'#fff4ca'
  if(z===0){c.fillStyle=j%2?'#ff8934':'#ffd773';c.scale(.68,1);disc(c,0,0,b)}
  else if(z===1||z===3||z===12){c.lineWidth=1.8;c.beginPath();c.arc(0,0,b*(1+u),0,Math.PI*2);c.stroke();if(z===1)disc(c,-2,-2,b*.3)}
  else if(z===4||z===5){c.fillStyle=z===4?['#85cc57','#ffd564','#b9e679'][j%3]:['#feae96','#fffbe2','#b3e871'][j%3];c.beginPath();c.ellipse(0,0,b*.56,b*1.27,0,0,7);c.fill();c.strokeStyle='#ffffff99';c.lineWidth=1;c.beginPath();c.moveTo(0,-b*.8);c.lineTo(0,b*.7);c.stroke()}
  else if(z>=6&&z<=8){c.globalAlpha*=.6;disc(c,0,0,b*1.6);disc(c,b*1.4,1,b);disc(c,-b,2,b*1.2)}
  else {if(z===10)c.scale(.42,1.7);star(c,b*1.4)}
  c.restore()
 }
 c.restore()
}
function ambient(c,n,H,m){
 c.save()
 for(let j=0;j<25;j++){
  let f=(rng(j+1)+clock*(.06+.11*rng(j+5)))%1
  let side=j%2,x=14+rng(j+19)*(m+62)+Math.sin(clock*1.2+j)*7
  let y=(rng(j+25)+scroll*.017)%1,z=zone(scroll+(.5-y)*18)
  let v=.5+(y-.5)*(n?.735:z<7?.72:.8)-offset(z,scroll,n)
  if(!site(z,side,v,n))continue
  c.save();c.translate(side?591-x:x,H*y)
  c.globalAlpha=.52*Math.sin(f*Math.PI)**2;c.fillStyle=colors[z]
  if(z===0){c.translate(0,-f*61);disc(c,0,0,1+3*rng(j))}
  else if(z===1||z===6){c.translate(0,f*f*95);c.scale(.7,1.6);disc(c,0,0,2.3)}
  else if(z===4||z===5){c.translate(0,32*f);c.rotate(j+clock);c.scale(1,.54);disc(c,0,0,3.8)}
  else if(z!==7){star(c,2+4*rng(j+3))}
  c.restore()
 }
 c.restore()
}

let layers=[],dirty=true
const press=(e,b)=>e.setAttribute('aria-pressed',String(b))
names.forEach((name,i)=>$('theme').add(new Option(String(i+1).padStart(2,'0')+' '+name,i)))
function layout(){
 for(const [key,v] of Object.entries({mode,size,pick})){
  Array.from($(key).children).forEach((b,i)=>{
   press(b,v===i)
   b.onclick=()=>{if(key==='mode')mode=i;else if(key==='size')size=i;else pick=i;layout()}
  })
 }
 $('pair').classList.toggle('one',!!pick)
 screens.forEach((s,n)=>s.parentNode.hidden=!!pick&&pick!==n+1)
 layers.forEach(l=>l.resize());dirty=true
}
function setFloor(v){scroll=(v+410)%410;mixEnd=null;hit=jump=null;nextAt=real+.7;dirty=true}
function choose(i){i=wrap(i);setFloor(steps[i]+span(i)/2)}
$('theme').onchange=e=>choose(+e.target.value)
$('prev').onclick=()=>choose(zone(scroll)-1)
$('next').onclick=()=>choose(zone(scroll)+1)
$('seek').oninput=e=>{play=false;setFloor(Math.min(409.999,+e.target.value))}
$('run').onclick=()=>{play=!play;dirty=true}
$('auto').onclick=()=>{auto=!auto;nextAt=real+.1;dirty=true}
$('mix').onclick=()=>{setFloor(steps[zone(scroll)+1]-7);mixEnd=14;play=true}
function draw(){
 const z=zone(scroll),local=scroll-steps[z],k=local<5?wrap(z-1):local>span(z)-5?z:-1
 const label=[z,k,play,auto,Math.floor(scroll)].join('/')
 if(last!==label){
  last=label;$('theme').value=z;$('level').textContent=Math.floor(scroll)+'층'
  $('band').textContent=k<0?steps[z]+'–'+(steps[z+1]-1)+'층':names[k]+' → '+names[wrap(k+1)]
  $('effect').textContent=names[z]+' · '+effects[z]
  $('run').textContent=play?'일시정지':'재생';press($('auto'),auto);press($('run'),play)
 }
 $('seek').value=scroll
 layers.forEach(l=>l.draw(z,local))
}
let previous=0
function frame(ms){
 const dt=previous?Math.min(.1,(ms-previous)/1000):0
 previous=ms;real+=dt
 if(play){
  let delta=dt*2*+$('speed').value
  if(mixEnd!==null){delta=Math.min(delta,mixEnd);mixEnd-=delta;if(mixEnd<=0){play=false;mixEnd=null}}
  scroll=(scroll+delta)%410;clock+=dt;dirty=true
  if(auto&&real>=nextAt){
   side=1-side
   let y=.28+.36*rng(serial+3)
   for(let i=0;i<32;i++){
    let v=.22+((y+.087*i)%.49),z=zone(scroll+(.5-v)*18)
    if(site(z,side,.5+(v-.5)*.735-offset(z,scroll,1),1)&&site(z,side,.5+(v-.5)*(z<7?.72:.8)-offset(z,scroll,0),0)){y=v;break}
   }
   launch(side,y)
  }
 }
 if(jump||hit){
  dirty=true
  if(jump&&real-jump.time>=.43&&!jump.done){jump.done=true;contact()}
  if(jump&&real-jump.time>=1.05)jump=null
  if(hit&&real-hit.time>=1)hit=null
 }
 if(dirty){draw();dirty=false}
 requestAnimationFrame(frame)
}
async function init(){
 const load=(im,path)=>{im.src='assets/'+path;return im.decode()}
 let jobs=[load(cat,'player.png'),document.fonts.load('35px digits')]
 for(let i of [0,1]){
  for(let h of [1048,1280])jobs.push(load(hud[i+'_'+h]=new Image(),i+'_'+h+'_hud.png'))
  names.forEach((_,z)=>jobs.push(load(art[i][z]=new Image(),'z'+i+'_'+z+'.webp')))
 }
 await Promise.all(jobs)
 layers=screens.map(layer);layout();draw();ready=true;$('status').hidden=true;requestAnimationFrame(frame)
}
init().catch(e=>{$('status').textContent='불러오지 못했습니다. 새로고침해 주세요. '+e.message;console.error(e)})

