const $=id=>document.getElementById(id),poses={"0_1048_7_": [74.9055557250977, -61.8147010803223, 44.1188871143527, 0.429, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}], "0_1048_137_": [74.9055557250977, -4.16911697387695, 44.1188871143527, 0.1756, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}], "0_1048_285_": [74.9055557250977, 4.97016859054565, 44.1188871143527, 0.12, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}], "0_1280_7_": [10.6755084991455, -18.2225799560547, 56.9648946843313, 0.429, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}], "0_1280_137_": [10.6755084991455, -17.0704460144043, 56.9648946843313, 0.1756, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}], "0_1280_285_": [10.6755084991455, -16.9584178924561, 56.9648946843313, 0.12, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}], "1_1048_7_": [74.9055557250977, -34.2099571228027, 44.1188871143527, 0.26, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}], "1_1048_137_": [74.9055557250977, 5.66068887710571, 44.1188871143527, 0.26, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}], "1_1048_285_": [74.9055557250977, 7.79881381988525, 44.1188871143527, 0.26, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}], "1_1280_7_": [10.6755084991455, -18.7031555175781, 56.9648946843313, 0.26, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}], "1_1280_137_": [10.6755084991455, -17.2829761505127, 56.9648946843313, 0.26, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}], "1_1280_285_": [10.6755084991455, -17.0435409545898, 56.9648946843313, 0.26, {"I": [3, 16], "J": [3, 15], "L": [3, 15], "O": [4, 15], "S": [3, 15], "T": [3, 15], "X": [3, 16], "Z": [3, 15]}]}
const defs={mode:['싱글 무한','4인 서바이벌'],size:['일반','전체화면'],pair:['모두','기존 + A','기존 + B','기존 + C'],focus:['게임 전체','확대 + 게임','조각 확대'],burst:['한 조각','연속 낙하']}
const s={mode:0,size:0,zone:137,shape:'T',pair:innerWidth<=800?2:0,focus:1,burst:0,speed:1}
const key='cattris175',names=['기존','A','B','C'],titles=['현재 화면','속도선','젤리 잔상','방울과 별']
const notes=['윗면에 넓은 잔상이 남고 착지하면 칸마다 밝게 빛나요.','두 줄의 속도선과 착지 후 짧아지는 밑줄로 구분해요.','짧고 둥근 잔상 뒤에 조각 바깥쪽만 금빛으로 이어져요.','작은 방울이 흩어지고 착지하면 별이 반짝여요.']
const choices='TIJOLSZX'
for(let k of choices)$('shape').add(new Option(k==='X'?'T자 · 한 칸 파손':k+'자',k))
try{
 const p=JSON.parse(location.hash?decodeURIComponent(location.hash.slice(1)):localStorage.getItem(key))
 if(p)for(const k in s)if(({shape:[...choices],speed:[.25,.5,1,2],zone:[7,137,285]}[k]||defs[k].map((_,i)=>i)).includes(p[k]))s[k]=p[k]
}catch{}
const cards=titles.map((title,i)=>{
 const el=document.createElement('article')
 el.innerHTML='<h2><i>'+names[i]+'</i>'+title+'</h2><canvas aria-label="'+title+'"></canvas><p>'+notes[i]+'</p>'
 $('cards').append(el);return el
})
const outputs=cards.map(el=>el.querySelector('canvas').getContext('2d',{alpha:false}))
const layers=outputs.map(()=>document.createElement('canvas').getContext('2d',{alpha:false}))
const sourceId=()=>[s.mode,s.size?1280:1048,s.zone,''].join('_')
let data=null,run=!matchMedia('(prefers-reduced-motion:reduce)').matches,t=0,rev=0,last=0,dirty=true,stage=1
const loaded=new Map()
function load(file){
 if(!loaded.has(file)){
  const pic=new Image();pic.src='assets/'+file
  loaded.set(file,pic.decode().then(()=>pic).catch(e=>{loaded.delete(file);throw e}))
  if(loaded.size>4)loaded.delete(loaded.keys().next().value)
 }
 return loaded.get(file)
}
async function scene(){
 const id=sourceId(),n=++rev
 data=null;$('status').textContent='준비 중'
 const [x,y,u,step,map]=poses[id],[left,row]=map[s.shape]
 const start=Math.max(4,Math.ceil((100-y)/u)+1),moves=row-start
 const land=(moves+1)*step
 const depth=s.shape==='I'||s.shape==='X'?1:2
 const gap=5*step
 const duration=land+(s.burst?gap-step*depth:0)+1.45
 try{
  const [board,sheet]=await Promise.all([load(id+'board.webp'),load(s.shape+'.webp')])
  if(n!==rev)return
  data={id,board,sheet,x,y,u,step,left,row,start,moves,land,depth,gap,duration}
  $('time').max=duration
  $('tempo').textContent='한 칸 '+Math.round(step*1000)+'ms'
  $('msg').textContent=''
  seek(stage);last=performance.now();paint()
 }catch(e){if(n===rev)$('msg').textContent='이미지 로딩에 실패했습니다. 조각이나 배경을 다시 선택해 주세요.'}
}
function sync(save=true){
 if(save){
  $('msg').textContent='';$('url').hidden=true
  try{localStorage.setItem(key,JSON.stringify(s));if(location.hash)history.replaceState(null,'',location.href.split('#')[0])}catch{}
 }
 for(let k in defs)Array.from($(k).children).forEach((b,i)=>b.setAttribute('aria-pressed',s[k]===i))
 for(const k of ['shape','speed','zone'])$(k).value=String(s[k])
 $('pause').textContent=run?'Ⅱ 멈춤':'▶ 재생'
 $('cards').className=(s.pair?'pair ':'')+(s.focus===0?'whole':'')
 cards.forEach((c,k)=>c.hidden=!!(k&&s.pair&&s.pair!==k))
 $('summary').textContent=s.shape==='X'?'가운데 아래 칸이 빠져 한 줄 더 내려갑니다.':s.burst?'앞 조각 기준으로 단계를 표시합니다.':'원하는 단계를 누르면 그 순간에 멈춥니다.'
 dirty=true
}
for(const k in defs)defs[k].forEach((label,i)=>{
 let b=document.createElement('button');b.textContent=label;$(k).append(b)
 b.onclick=()=>{s[k]=i;sync();if(['size','mode','burst'].includes(k))scene()}
})
for(const k of ['shape','zone','speed'])$(k).onchange=()=>{s[k]=k==='shape'?$(k).value:+$(k).value;sync();if(k!=='speed')scene()}
$('pause').onclick=()=>{run=!run;last=performance.now();sync()}
$('restart').onclick=()=>{stage=0;t=0;run=true;last=performance.now();sync()}
$('time').oninput=()=>{t=+$('time').value;run=false;sync(false)}
$('copy').onclick=async()=>{
 const url=location.href.split('#')[0]+'#'+encodeURIComponent(JSON.stringify(s))
 try{await navigator.clipboard.writeText(url);$('msg').textContent='설정 링크를 복사했습니다.'}
 catch{$('url').hidden=false;$('url').value=url;$('url').select();$('msg').textContent='주소를 복사하세요.'}
}
const labels=['등장','잔상','첫 접촉','착지','고정 순간','고정 후']
const buttons=labels.map((label,i)=>{
 const el=document.createElement('button');el.textContent=label
 el.onclick=()=>{run=false;seek(i);sync(false)}
 $('steps').append(el);return el
})
function seek(i){
 stage=i
 if(!data)return
 const {land,moves,step}=data
 t=[.02,Math.floor(moves*.58)*step+.012,land-step+.018,land+.045,land+.723,land+1.1][i]
 dirty=true
}
function state(age,second=false){
 const {step,moves,start,depth}=data,n=moves-(second?depth:0)
 const i=Math.min(n,Math.floor(age/step)),lt=age-(n+1)*step
 const trail=age-i*step
 let frame=14,part=1,text='낙하'
 if(lt>=.86){frame=41;part=5;text='고정 완료'}
 else if(lt>=.7){frame=36+Math.min(4,Math.floor((lt-.7)/.032));part=4;text='고정 순간'}
 else if(lt>=0){frame=15+Math.min(20,Math.floor(lt*30));part=3;text=lt<.24?'착지 반동':'고정 대기'}
 else if(i===0){part=0;text='등장';frame=Math.min(7,Math.floor(age*8/.22));if(age>=.22)frame=14}
 else{
  if(trail<.15){frame=8+Math.floor(trail/.025);text='낙하 잔상'}
  if(i===n){text='첫 접촉';part=2}
 }
 return {frame,row:start+i,part,text}
}
function paint(){
 if(!data)return
 const {board,sheet,x,y,u,left,depth,gap}=data,h=board.height
 const a=state(t),b=s.burst&&t>=gap?state(t-gap,true):null
 stage=a.part
 buttons.forEach((el,i)=>el.setAttribute('aria-pressed',i===stage))
 $('time').value=t;$('status').textContent=a.text
 $('clock').textContent=t.toFixed(2)+'s'
 const w=({T:3,X:3,J:3,L:3,S:3,Z:3,O:2,I:4})[s.shape]
 outputs.forEach((g,k)=>{
  if(cards[k].hidden)return
  const l=layers[k],src=l.canvas
  if(src.width!==591||src.height!==h){src.width=591;src.height=h}
  l.drawImage(board,0,0)
  function piece(z){
   const f=(z.frame===41?0:k*42)+z.frame
   l.drawImage(sheet,f%7*240,Math.floor(f/7)*160,240,160,x+(left-1)*u,y+(z.row-1)*u,6*u,4*u)
  }
  piece(a);if(b)piece(b)
  const height=[h,h+364,400][s.focus]
  if(g.canvas.width!==591||g.canvas.height!==height){g.canvas.width=591;g.canvas.height=height}
  if(s.focus){
   const hh=s.focus===2?400:354,sw=u*5.25,sh=sw*hh/591
   const centerX=x+(left+w/2)*u,centerY=y+(a.row+depth*.5-.16)*u
   const sy=Math.min(h-157-sh,Math.max(97,centerY-sh/2))
   g.fillStyle='#e3eafa';g.fillRect(0,0,591,height)
   g.drawImage(src,centerX-sw/2,sy,sw,sh,0,0,591,hh)
  }
  if(s.focus!==2)g.drawImage(src,0,s.focus===0?0:364)
 })
 dirty=false
}
function tick(now){
 if(!last)last=now
 if(data&&run&&!document.hidden&&now-last>=16){
  t=(t+Math.min(90,now-last)*.001*s.speed)%data.duration;last=now;dirty=true
 }else if(!run||document.hidden||!data)last=now
 if(data&&dirty)paint()
 requestAnimationFrame(tick)
}
sync(false);scene();requestAnimationFrame(tick)

