const shapes={"I": [[[0, 1], [1, 1], [2, 1], [3, 1]], [[2, 0], [2, 1], [2, 2], [2, 3]], [[0, 2], [1, 2], [2, 2], [3, 2]], [[1, 0], [1, 1], [1, 2], [1, 3]]], "O": [[[1, 0], [2, 0], [1, 1], [2, 1]], [[1, 0], [2, 0], [1, 1], [2, 1]], [[1, 0], [2, 0], [1, 1], [2, 1]], [[1, 0], [2, 0], [1, 1], [2, 1]]], "T": [[[1, 0], [0, 1], [1, 1], [2, 1]], [[1, 0], [1, 1], [2, 1], [1, 2]], [[0, 1], [1, 1], [2, 1], [1, 2]], [[1, 0], [0, 1], [1, 1], [1, 2]]], "S": [[[1, 0], [2, 0], [0, 1], [1, 1]], [[1, 0], [1, 1], [2, 1], [2, 2]], [[1, 1], [2, 1], [0, 2], [1, 2]], [[0, 0], [0, 1], [1, 1], [1, 2]]], "Z": [[[0, 0], [1, 0], [1, 1], [2, 1]], [[2, 0], [1, 1], [2, 1], [1, 2]], [[0, 1], [1, 1], [1, 2], [2, 2]], [[1, 0], [0, 1], [1, 1], [0, 2]]], "J": [[[0, 0], [0, 1], [1, 1], [2, 1]], [[1, 0], [2, 0], [1, 1], [1, 2]], [[0, 1], [1, 1], [2, 1], [2, 2]], [[1, 0], [1, 1], [0, 2], [1, 2]]], "L": [[[2, 0], [0, 1], [1, 1], [2, 1]], [[1, 0], [1, 1], [1, 2], [2, 2]], [[0, 1], [1, 1], [2, 1], [0, 2]], [[0, 0], [1, 0], [1, 1], [1, 2]]]}
const $=id=>document.getElementById(id)
const defs={mode:['싱글 무한','4인 서바이벌'],size:['일반','전체화면'],nextMode:['가시 고정','일반 고정','가시 ↔ 일반'],pair:['모두','기존 + A','기존 + B','기존 + C'],focus:['게임 전체','확대 + 게임','NEXT 확대']}
const s={mode:0,size:0,zone:137,shape:'T',rot:0,pair:innerWidth<=850?2:0,focus:1,nextMode:2,speed:1,loop:true}
const key='cattris173',names=['기존','A','B','C'],titles=['현재 화면','가시 강조','배경 전환','경고 심볼']
const notes=['기존 남색 패널과 둥근 눈을 유지해요.','바깥 가시를 키우고 끝을 밝게 강조해요.','가시 차례에만 배경이 짙은 산호색으로 바뀌어요.','노란 경고 심볼을 남기고 테두리가 한 번 빛나요.']
const miniNotes=notes
for(let k of 'TSIJLOZ')$('shape').add(new Option(k+'자',k))
try{
 const p=JSON.parse(location.hash?decodeURIComponent(location.hash.slice(1)):localStorage.getItem(key))
 if(p)for(let k in s){
  const allowed={shape:Object.keys(shapes),speed:[.25,.5,1,2],rot:[0,1,2,3],zone:[7,137,285],loop:[true,false]}
  if((allowed[k]||defs[k].map((_,i)=>i)).includes(p[k]))s[k]=p[k]
 }
}catch{}
const cards=titles.map((title,i)=>{
 let el=document.createElement('article')
 el.innerHTML='<h2><i>'+names[i]+'</i>'+title+'</h2><canvas aria-label="'+title+'"></canvas><p></p>'
 $('cards').append(el);return el
})
const outputs=cards.map(el=>el.querySelector('canvas').getContext('2d',{alpha:false}))
const layers=outputs.map(()=>document.createElement('canvas').getContext('2d',{alpha:false}))
function sync(save=true){
 if(save){
  $('url').hidden=true;$('msg').textContent=''
  try{localStorage.setItem(key,JSON.stringify(s));if(location.hash)history.replaceState(null,'',location.href.split('#')[0])}catch{}
 }
 for(let k in defs)Array.from($(k).children).forEach((b,i)=>b.setAttribute('aria-pressed',s[k]===i))
 for(let k of ['shape','speed','zone'])$(k).value=String(s[k])
 $('rotate').textContent='↻ '+90*s.rot+'°'
 $('pause').textContent=run?'Ⅱ 멈춤':'▶ 재생'
 $('cards').className=(s.pair?'pair ':'')+(s.focus===0?'whole':'')
 cards.forEach((c,k)=>{c.hidden=!!(k&&s.pair&&s.pair!==k);c.lastChild.textContent=(s.focus===2?miniNotes:notes)[k]})
 $('summary').textContent=(s.focus===1?'위는 확대, 아래는 게임 화면입니다. ':s.focus===2?'NEXT 확대 · ':'게임 화면 · ')+(s.nextMode===2?'같은 모양으로 2.4초마다 교대합니다.':'조각을 고정하고 등장 동작만 반복합니다.')
 dirty=true
}
for(const k in defs)defs[k].forEach((label,i)=>{
 let b=document.createElement('button');b.textContent=label;$(k).append(b)
 b.onclick=()=>{s[k]=i;if(k==='nextMode')t=run?0:.75
 sync();if(['size','mode'].includes(k))scene()}
})
for(const k of ['shape','zone','speed'])$(k).onchange=()=>{s[k]=k==='shape'?$(k).value:+$(k).value;sync();if(k!=='speed')scene()}
$('rotate').onclick=()=>{s.rot=(s.rot+1)%4;sync()}
$('restart').onclick=()=>{run=true;t=0;sync()}
$('pause').onclick=()=>{run=!run;sync()}
$('time').oninput=()=>{t=+$('time').value;run=false;sync(false)}
$('copy').onclick=async()=>{
 const url=location.href.split('#')[0]+'#'+encodeURIComponent(JSON.stringify(s))
 try{await navigator.clipboard.writeText(url);$('msg').textContent='설정 링크를 복사했습니다.'}
 catch{$('url').hidden=false;$('url').value=url;$('url').select();$('msg').textContent='주소를 복사하세요.'}
}
const order='TISZJLO'
let t=.65,run=!matchMedia('(prefers-reduced-motion:reduce)').matches,data=null,rev=0,last=0,dirty=true
const loaded={}
function load(file){
 if(!loaded[file]){
  const pic=new Image();pic.src='assets/'+file
  loaded[file]=pic.decode().then(()=>pic).catch(e=>{delete loaded[file];throw e})
 }
 return loaded[file]
}
async function scene(){
 const id=[s.mode,s.size?1280:1048,s.zone,'board'].join('_')+'.webp',n=++rev
 data=null
 try{
  const [image,sheet]=await Promise.all([load(id),load('sheet.png')])
  if(n!==rev)return
  const label=document.createElement('canvas');label.width=55;label.height=17
  const ctx=label.getContext('2d');ctx.drawImage(image,492,12,55,17,0,0,55,17)
  const text=ctx.getImageData(0,0,55,17),p=text.data
  for(let i=0;i<p.length;i+=4){p[i+3]=Math.max(0,(p[i+1]-46)*255/181);p[i]=255;p[i+1]=248;p[i+2]=240}
  ctx.putImageData(text,0,0);data={id,image,sheet,label}
  dirty=true;paint()
 }catch(e){$('msg').textContent='화면을 불러오지 못했습니다. 다시 선택해 주세요.'}
}
function panel(g,k,spike,age){
 const pulse=run||age>0?Math.sin(Math.PI*Math.min(1,age/.65))**2:0
 g.save();g.translate(464,9)
 if(spike&&k===2){
  const bg=g.createLinearGradient(0,0,0,79)
  bg.addColorStop(0,'#bd3652');bg.addColorStop(1,'#842241')
  g.beginPath();g.roundRect(-.35,.1,112.25,78.95,8.7);g.fillStyle=bg;g.fill()
  g.save();g.clip()
  g.fillStyle='rgba(255,141,82,'+(.23*pulse)+')';g.fillRect(-1,0,114,80)
  g.strokeStyle='#ffb7a554';g.lineWidth=2;g.stroke()
  g.drawImage(data.label,28,3)
  g.restore()
 }
 if(spike&&k===3){
  g.save();g.translate(14,13.5)
  const pop=1+.12*pulse;g.scale(pop,pop)
  g.lineJoin='round';g.beginPath();g.moveTo(0,-8);g.lineTo(8,6);g.lineTo(-8,6);g.closePath()
  g.lineWidth=3;g.strokeStyle='#ffcf55';g.stroke();g.fillStyle='#ffcf55';g.fill()
  g.lineCap='round';g.strokeStyle='#202f4d';g.lineWidth=2.6;g.beginPath();g.moveTo(0,-3);g.lineTo(0,.6);g.stroke()
  g.fillStyle='#202f4d';g.beginPath();g.arc(0,4,1.35,0,Math.PI*2);g.fill();g.restore()
  g.strokeStyle='rgba(255,208,88,'+(.88*pulse)+')';g.lineWidth=2;g.beginPath();g.roundRect(.8,1,110,77,8);g.stroke()
 }
 const f=Math.min(1,age/.28),z=1-.16*(1-f)**3
 const dy=(-.24*(1-f)**3+.075*Math.sin(f*Math.PI))*Math.min(22,48/Math.max(1,shapes[s.shape][s.rot].reduce((a,b)=>Math.max(a,b[1]),0)+1))
 g.translate(56,50+dy);g.scale(z,z)
 g.drawImage(data.sheet,order.indexOf(s.shape)*224,((!spike?0:k===1?2:1)*4+s.rot)*158,224,158,-56,-50,112,79)
 g.restore()
}
function paint(){
 if(!data)return
 const spike=s.nextMode===0||s.nextMode===2&&t<2.4,age=t%2.4
 $('time').value=t
 $('status').textContent=spike?'가시 조각':'일반 조각'
 outputs.forEach((g,k)=>{
  if(cards[k].hidden)return
  const l=layers[k],src=l.canvas,h=data.image.height
  if(src.width!==591||src.height!==h){src.width=591;src.height=h}
  l.drawImage(data.image,0,0);panel(l,k,spike,age)
  const H=[h,276+h,385][s.focus]
  if(g.canvas.width!==591||g.canvas.height!==H){g.canvas.width=591;g.canvas.height=H}
  if(s.focus!==0){
   const sh=s.focus===1?268:385
   g.fillStyle='#f2f7ff';g.fillRect(0,0,591,sh+8)
   const sw=97*591/sh
   g.drawImage(src,456,0,128,97,(591-sh*128/97)/2,0,sh*128/97,sh)
  }
  if(s.focus!==2)g.drawImage(src,0,s.focus===0?0:276)
 })
 dirty=false
}
function tick(now){
 if(!last)last=now
 if(data&&run&&!document.hidden&&now-last>30){
  const old=t;t=(t+Math.min(100,now-last)*.001*s.speed)%4.8
  if(t%2.4<.75||old%2.4<.75)dirty=true
  last=now
 }else if(!run||document.hidden||!data)last=now
 if(data&&dirty)paint()
 if(run)$('time').value=t
 requestAnimationFrame(tick)
}



sync(false);scene();requestAnimationFrame(tick)
