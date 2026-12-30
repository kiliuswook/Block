'use strict'
const poses={"0_1048_7_": [74.9055557250977, 3.08747816085815, 44.1188871143527, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]], "0_1048_137_": [74.9055557250977, 8.3349437713623, 44.1188871143527, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]], "0_1048_285_": [74.9055557250977, 8.71167087554932, 44.1188871143527, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]], "0_1280_7_": [10.6755084991455, -16.9574337005615, 56.9648946843313, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]], "0_1280_137_": [10.6755084991455, -16.9466285705566, 56.9648946843313, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]], "0_1280_285_": [10.6755084991455, -16.9460277557373, 56.9648946843313, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]], "1_1048_7_": [74.9055557250977, 3.08945202827454, 44.1188871143527, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]], "1_1048_137_": [74.9055557250977, 8.33511066436768, 44.1188871143527, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]], "1_1048_285_": [74.9055557250977, 8.71167087554932, 44.1188871143527, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]], "1_1280_7_": [10.6755084991455, -16.9574337005615, 56.9648946843313, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]], "1_1280_137_": [10.6755084991455, -16.9466285705566, 56.9648946843313, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]], "1_1280_285_": [10.6755084991455, -16.9460277557373, 56.9648946843313, [[[4, 15], [3, 16], [4, 16], [5, 16]], [[2, 14], [2, 15], [2, 16], [2, 17]], [[6, 16], [7, 16], [6, 17], [7, 17]], [[4, 16], [3, 17], [5, 17]]]]}
const $=id=>document.getElementById(id)
const factory=()=>({mode:0,size:0,zone:137,scenario:0,pair:innerWidth<850?2:0,focus:0,on:true,alpha:22,width:4,dist:4,num:1,speed:1})
const key='cattris-169', s=factory()
const controls={mode:['싱글 무한','4인 서바이벌'],size:['일반','전체화면'],scenario:['단일 낙하','연속 낙하','한 칸 파손'],focus:['전체 보기','착지 확대'],pair:['모두','기존 + A','기존 + B','기존 + C']}
try{
 const q=JSON.parse(location.hash?decodeURIComponent(location.hash.slice(1)):localStorage.getItem(key))
 if(q)for(const k in s){
  const v=q[k]
  if(k==='on'){if(typeof v==='boolean')s[k]=v;continue}
  if(!Number.isFinite(v))continue
  if(controls[k]?!!controls[k][v]:k==='zone'?[7,137,285].includes(v):k==='speed'?[.25,.5,1,1.5].includes(v):v>=+$(k).min&&v<=+$(k).max&&Number.isInteger(v/Number($(k).step||1)))s[k]=v
 }
}catch{}
function save(){
 try{localStorage.setItem(key,JSON.stringify(s));if(location.hash)history.replaceState(null,'',location.pathname+location.search)}catch{}
 $('url').hidden=true;$('message').textContent=''
}
$('share').onclick=async()=>{
 const link=location.href.split('#')[0]+'#'+encodeURIComponent(JSON.stringify(s))
 try{await navigator.clipboard.writeText(link);$('message').textContent='현재 설정 링크를 복사했습니다.'}
 catch{$('url').hidden=false;$('url').value=link;$('url').select();$('message').textContent='아래 주소를 복사하세요.'}
}
const titles=['게임 원본','반투명 젤리','둥근 모서리','접촉면 빛'], letters=['기존','A','B','C']
const cards=titles.map((v,k)=>{
 let el=document.createElement('article')
 el.innerHTML='<b><i>'+letters[k]+'</i>'+v+'</b><canvas aria-label="'+v+'"></canvas>'
 $('cards').append(el);return el
})
const ctx=cards.map(el=>el.lastChild.getContext('2d',{alpha:false}))
const palette={T:['#a471ff','#ebd9ff'],I:['#14cbeb','#bbfbff'],O:['#ffbf35','#fff1a2']}
const tiles={},loaded={}
const clamp=v=>Math.min(1,Math.max(0,v)),ease=v=>{v=clamp(v);return v*v*(3-2*v)}
let data=null,active='',revision=0,run=!matchMedia('(prefers-reduced-motion:reduce)').matches,clock=0,last=performance.now(),dirty=true
const length=14.5
const sceneId=()=>[s.mode,s.size?1280:1048,s.zone,''].join('_')
function load(name){
 if(!loaded[name]){let im=new Image();im.src='assets/'+name;loaded[name]=im.decode().then(()=>im).catch(e=>{delete loaded[name];throw e})}
 return loaded[name]
}
async function fetchScene(){
 let rev=++revision,id=sceneId()
 if(active===id&&data){dirty=true;return}
 data=null
 $('status').textContent='장면 준비 중'
 try{
  const [image,T,I,O]=await Promise.all([load(id+'board.webp'),...['T','I','O'].map(k=>load('block_'+k+'.png'))])
  if(rev!==revision)return
  Object.assign(tiles,{T,I,O})
  const [x,y,u,paths]=poses[id]
  data={image,x,y,u,paths}
  active=id;dirty=true;last=performance.now();paint()
 }catch(e){if(rev===revision)$('message').textContent='장면을 불러오지 못했습니다. 배경을 다시 선택해 주세요.'}
}
function update(){
 for(const k in controls)Array.from($(k).children).forEach((b,i)=>b.setAttribute('aria-pressed',i===s[k]))
 for(const k of ['alpha','width','dist','num','zone','speed'])$(k).value=String(s[k]).replace(/^0\./,k==='speed'?'.':'0.')
 $('on').checked=s.on
 $('va').textContent=s.alpha+'%';$('vw').textContent=s.width+'px';$('vd').textContent=s.dist+'칸';$('vn').textContent=s.num+'개'
 $('cards').className=(s.pair?'pair ':'')+(s.focus?'detail':'')
 cards.forEach((a,k)=>a.hidden=!!(s.pair&&k&&k!==s.pair))
 $('pause').textContent=run?'Ⅱ 멈춤':'▶ 재생'
 dirty=true
}
function showTime(){
 const gap=s.scenario===2?Math.min(s.dist,3):Math.min(s.dist,4)
 clock=12-gap+.65
}
for(const k in controls)controls[k].forEach((name,i)=>{
 const b=document.createElement('button');b.textContent=name;$(k).append(b)
 b.onclick=()=>{
  s[k]=i
  if(k==='scenario'){if(i===1&&s.num===1)s.num=3;if(i!==1)s.num=1;showTime();if(i===2&&run)clock=6}
  update();save();if(['size','mode'].includes(k))fetchScene()
 }
})
for(const k of ['alpha','width','num','dist','on','zone','speed']){
 $(k).oninput=()=>{
  s[k]=k==='on'?$(k).checked:+$(k).value
  if(k==='num'&&s.num>1)s.scenario=1
  if(['num','dist','alpha','width','on'].includes(k)&&run)showTime()
  update();save();if(k==='zone')fetchScene()
 }
}
$('reset').onclick=()=>{Object.assign(s,{alpha:22,width:4,num:1,dist:4,on:true,speed:1});showTime();update();save()}
$('pause').onclick=()=>{run=!run;update()}
$('jump').onclick=()=>{run=false;showTime();update()}
$('replay').onclick=()=>{run=true;clock=0;update()}
$('scrub').oninput=()=>{clock=+$('scrub').value/1000*length;run=false;update()}
function piecesAt(t){
 const broken=s.scenario===2&&t>=9.4
 const ids=s.scenario===1?[0,1,2]:[broken?3:0]
 return ids.map((p,i)=>{
  const type=['T','I','O','T'][p],cells=data.paths[p],at=12+i*.26+(p===3?1:0)
  const d=at-t,gap=Math.max(0,Math.ceil(d)),step=1-(d-Math.floor(d))
  return {type,cells,gap,step,d,at,broken:p===3,show:s.on&&gap>0&&gap<=s.dist&&i<s.num}
 })
}
const heights=[2,2,2,1,3,2,1,2,2,2]
function contact(c){return c[1]+1===20-heights[c[0]]}
function outline(g,x,y,u,r){g.beginPath();g.roundRect(x,y,u,u,r)}
function mark(g,o,k,t){
 const u=data.u,[hue,light]=palette[o.type],w=s.width*u/50
 const pulse=.94+.06*Math.cos(t*2.04),intro=ease((s.dist-o.d)*3.4)
 const strength=(1-s.alpha/100)*intro*pulse
 if(strength<=0)return
 g.save();g.lineCap='round';g.lineJoin='round'
 for(const cell of o.cells){
  let [col,row]=cell
  const x=data.x+col*u,y=data.y+row*u
  if(k===1){
   let margin=u*(.045+.085*(1-intro))
   g.globalAlpha=strength*.58
   g.drawImage(tiles[o.type],x+margin,y+margin,u-2*margin,u-2*margin)
   g.globalAlpha=strength*.9;g.lineWidth=w;g.strokeStyle=light
   outline(g,x+margin+w/2,y+margin+w/2,u-2*margin-w,u*.097);g.stroke()
  }else if(k===2){
   const m=u*(.085+.055*(1-intro)),len=u*(.20+.055*intro),r=.09*u
   g.beginPath()
   for(let a of [-1,1])for(let b of [-1,1]){
    const xx=x+u/2+a*(u/2-m),yy=y+u/2+b*(u/2-m)
    g.moveTo(xx-a*len,yy);g.lineTo(xx-a*r,yy);g.quadraticCurveTo(xx,yy,xx,yy-b*r);g.lineTo(xx,yy-b*len)
   }
   g.globalAlpha=strength*.88;g.lineWidth=w+u*.052;g.strokeStyle='#121937';g.stroke()
   g.globalAlpha=strength;g.lineWidth=w;g.strokeStyle=light;g.stroke()
  }else if(contact(cell)){
   const cx=x+u/2,base=y+u-1,hw=u*(.28+.15*intro),v=u*(.35+.06*pulse)
   g.globalAlpha=strength
   const gradient=g.createLinearGradient(0,base-v,0,base)
   gradient.addColorStop(0,hue+'00');gradient.addColorStop(.7,hue+'68');gradient.addColorStop(1,light)
   g.fillStyle=gradient;g.fillRect(cx-hw,base-v,2*hw,v)
   g.beginPath();g.moveTo(cx-hw,base);g.lineTo(cx+hw,base)
   g.strokeStyle=hue;g.lineWidth=w*2.35;g.stroke()
   g.strokeStyle='#fff8db';g.lineWidth=w;g.stroke()
  }
 }
 g.restore()
}
function piece(g,o,t){
 const u=data.u,img=tiles[o.type],age=-o.d*.32
 const sq=age>=0?Math.pow(1-clamp(age/.24),2):0
 const cx=data.x+(o.cells.reduce((v,c)=>v+c[0]+.5,0)/o.cells.length)*u,base=data.y+(1+Math.max(...o.cells.map(c=>c[1])))*u
 g.save()
 if(sq){g.translate(cx,base);g.scale(1+.10*sq,1-.14*sq);g.translate(-cx,-base)}
 for(const [col,row] of o.cells){
  const x=data.x+col*u,y=data.y+(row-o.gap)*u
  const fade=clamp(1-o.step*.32/.15)
  if(o.gap&&fade>0&&!o.cells.some(([a,b])=>a===col&&b===row-1)){
   let tail=g.createLinearGradient(0,y-u*.74*fade,0,y)
   tail.addColorStop(0,palette[o.type][1]+'00');tail.addColorStop(1,palette[o.type][1]+'92')
   g.globalAlpha=fade;g.fillStyle=tail;g.fillRect(x+u*.11,y-u*.74*fade,.78*u,.74*u*fade);g.globalAlpha=1
  }
  g.drawImage(img,x,y,u,u)
  if(age>=0&&age<.7){
   g.globalAlpha=.32+.34*(.5+.5*Math.sin(age*16));g.strokeStyle='#fff9d6';g.lineWidth=.045*u
   outline(g,x+.045*u,y+.045*u,.91*u,.092*u);g.stroke();g.globalAlpha=1
  }
 }
 g.restore()
 if(o.broken&&t<10){
  let f=(t-9.4)/.6
  g.save();g.globalAlpha=1-f;g.fillStyle='#ead6ff'
  for(let j=0;j<6;j++){let theta=j*Math.PI/3;g.beginPath();g.arc(data.x+u*(4.5+Math.cos(theta)*f*.55),data.y+u*(13.5+Math.sin(theta)*f*.5),u*.075*(1-f),0,2*Math.PI);g.fill()}
  g.restore()
 }
}
function paint(){
 if(!data)return
 const {image,x,y,u}=data, W=s.focus?Math.round(u*8.6):591,H=s.focus?Math.round(u*9.4):image.height
 const left=s.focus?Math.round(x+u*.7):0,top=s.focus?Math.round(y+u*10.4):0
 const objs=piecesAt(clock)
 ctx.forEach((g,k)=>{
  if(cards[k].hidden)return
  if(g.canvas.width!==W||g.canvas.height!==H){g.canvas.width=W;g.canvas.height=H}
  g.setTransform(1,0,0,1,-left,-top)
  g.drawImage(image,0,0)
  g.save();g.beginPath();g.rect(x,97,u*10,image.height-254);g.clip()
  if(k)for(const o of objs)if(o.show)mark(g,o,k,clock)
  for(const o of objs)piece(g,o,clock)
  g.restore()
 })
 const gap=objs[0].gap,count=objs.filter(o=>o.show).length
 const readout=(gap?(objs[0].broken?'파손 · ':'')+gap+'칸 전':(objs.some(o=>o.gap>0)?'착지 중':'착지'))+' / '+(!s.on?'꺼짐':count+'개')
 if($('status').textContent!==readout)$('status').textContent=readout
 $('scrub').value=Math.round(clock/length*1000)
 dirty=false
}
function tick(now){
 const delta=Math.min(100,now-last);last=now
 if(run&&data&&!document.hidden){clock=(clock+delta/320*s.speed)%length;dirty=true}
 if(dirty)paint()
 requestAnimationFrame(tick)
}
showTime();update();fetchScene();requestAnimationFrame(tick)

