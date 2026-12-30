'use strict'
const poses={"0_1048_7_": [74.9055557250977, 3.08747816085815, 44.1188871143527], "0_1048_137_": [74.9055557250977, 8.3349437713623, 44.1188871143527], "0_1048_285_": [74.9055557250977, 8.71167087554932, 44.1188871143527], "0_1280_7_": [10.6755084991455, -16.9574337005615, 56.9648946843313], "0_1280_137_": [10.6755084991455, -16.9466285705566, 56.9648946843313], "0_1280_285_": [10.6755084991455, -16.9460277557373, 56.9648946843313], "1_1048_7_": [74.9055557250977, 3.08945202827454, 44.1188871143527], "1_1048_137_": [74.9055557250977, 8.33511066436768, 44.1188871143527], "1_1048_285_": [74.9055557250977, 8.71167087554932, 44.1188871143527], "1_1280_7_": [10.6755084991455, -16.9574337005615, 56.9648946843313], "1_1280_137_": [10.6755084991455, -16.9466285705566, 56.9648946843313], "1_1280_285_": [10.6755084991455, -16.9460277557373, 56.9648946843313]},shapes={"I": [[[0, 1], [1, 1], [2, 1], [3, 1]], [[2, 0], [2, 1], [2, 2], [2, 3]], [[0, 2], [1, 2], [2, 2], [3, 2]], [[1, 0], [1, 1], [1, 2], [1, 3]]], "O": [[[1, 0], [2, 0], [1, 1], [2, 1]], [[1, 0], [2, 0], [1, 1], [2, 1]], [[1, 0], [2, 0], [1, 1], [2, 1]], [[1, 0], [2, 0], [1, 1], [2, 1]]], "T": [[[1, 0], [0, 1], [1, 1], [2, 1]], [[1, 0], [1, 1], [2, 1], [1, 2]], [[0, 1], [1, 1], [2, 1], [1, 2]], [[1, 0], [0, 1], [1, 1], [1, 2]]], "S": [[[1, 0], [2, 0], [0, 1], [1, 1]], [[1, 0], [1, 1], [2, 1], [2, 2]], [[1, 1], [2, 1], [0, 2], [1, 2]], [[0, 0], [0, 1], [1, 1], [1, 2]]], "Z": [[[0, 0], [1, 0], [1, 1], [2, 1]], [[2, 0], [1, 1], [2, 1], [1, 2]], [[0, 1], [1, 1], [1, 2], [2, 2]], [[1, 0], [0, 1], [1, 1], [0, 2]]], "J": [[[0, 0], [0, 1], [1, 1], [2, 1]], [[1, 0], [2, 0], [1, 1], [1, 2]], [[0, 1], [1, 1], [2, 1], [2, 2]], [[1, 0], [1, 1], [0, 2], [1, 2]]], "L": [[[2, 0], [0, 1], [1, 1], [2, 1]], [[1, 0], [1, 1], [1, 2], [2, 2]], [[0, 1], [1, 1], [2, 1], [0, 2]], [[0, 0], [1, 0], [1, 1], [1, 2]]]}
const ink='#10153e',tau=Math.PI*2,clamp=v=>Math.min(1,Math.max(0,v)),ease=v=>(v=clamp(v),v*v*(3-2*v))
function box(g,x,y,w,h,r,fill){if(h<=0)return;g.beginPath();g.roundRect(x,y,w,h,r);g.fillStyle=fill;g.fill()}
function dot(g,x,y,r,col){g.beginPath();g.arc(x,y,r,0,tau);g.fillStyle=col;g.fill()}
function line(g,pts,w,col){g.beginPath();for(let j=0;j<pts.length;j+=2)g.lineTo(pts[j],pts[j+1]);g.strokeStyle=col;g.lineWidth=w;g.stroke()}
function poly(g,pts,col){g.beginPath();for(let j=0;j<pts.length;j+=2)g.lineTo(pts[j],pts[j+1]);g.closePath();g.fillStyle=col;g.fill()}
function grad(g,y0,y1,...colors){let h=g.createLinearGradient(0,y0,0,y1);colors.forEach((c,i)=>h.addColorStop(i/(colors.length-1),c));return h}
const hues=[['#5734ae','#9561ef'],['#51229b','#ad79ff'],['#802046','#ff6687'],['#1a194c','#5463bc']]
function teeth(g,k,adj,mini,t){
 for(let j=0;j<4;j++){
  if(k&&adj[j])continue
  g.save();g.translate(50,50);g.rotate(j*Math.PI/2);g.translate(-50,-50)
  let n=k===0?3:mini&&k!==3?1:2
  for(let i=0;i<n;i++){
   const x=k===0?18+i*32:n===1?50:27+46*i
   const w=k===0?15:n===1?32:22,tip=k===0?(i===1?-14:-10):mini?-19:k===1?-13:k===2?-15:-16
   const color=k===0?'#fff1cf':k===3?'#ffdc48':'#fffdf1'
   poly(g,[x-w,6,x,tip,x+w,6],color)
   if(k&&!mini)poly(g,[x-1,tip+3,x+w-2,6,x-8,6],k===3?'#ff972a':k===2?'#ffda91':'#bcd2ff')
   line(g,[x-w,6,x,tip,x+w,6],k===0?3.5:mini?6:4.6,ink)
  }
  g.restore()
 }
}
function face(g,k,x,y,u,time,progress,look,adj,mini=false){
 if(k)return anger(g,k,x,y,u,time,look,adj,mini)
 g.save();g.translate(x,y);g.scale(u/100,u/100);g.lineJoin='round';g.lineCap=k?'round':'butt'
 const blink=.5+.5*Math.sin(time*16),ending=progress>=0&&!mini,phase=clamp(progress)
 if(k===0&&ending)g.globalAlpha=.55+.45*blink
 teeth(g,k,adj,mini,time)
 box(g,0,0,100,100,20,ink)
 const [low,high]=hues[k]
 box(g,6,6,88,88,15,low)
 if(!k)box(g,6,6,88,74,15,high)
 else {
  box(g,6,6,88,76,15,grad(g,6,82,...[[],['#c293ff','#965bfa','#8944eb'],['#ff8397','#f94a76','#c42e69'],['#7880e5','#444aa0','#363477']][k]))
  if(ending&&k===1){
   g.save();g.globalAlpha=(.5+.5*Math.sin(phase*tau*3-Math.PI/2))*.58
   box(g,6,6,88,79,15,'#ffdcff');g.restore()
  }
  if(ending&&k===2){
   g.save();g.beginPath();g.roundRect(6,6,88,87,15);g.clip()
   let h=phase*88+5
   g.fillStyle='#741648b0';g.fillRect(5,4,90,h-4)
   line(g,[7,h,95,h],3.5,'#ffc4a1');g.restore()
  }
  if(k===3&&!mini){
   if(ending){
    const paths=[[32,5,27,15,34,22,25,31],[64,95,70,85,63,78,71,70],[6,61,15,57,10,46],[94,32,85,37,91,46],[34,96,29,83,37,76]]
    paths.forEach((p,i)=>{const f=clamp(phase*3.5-i*.58);if(!f)return;g.save();g.setLineDash([f*54,100]);line(g,p,6,ink);line(g,p,2.6,'#ffe094');g.restore()})
   }
   line(g,[40,88,60,88],4,'#ffcc41')
  }
  if(!mini)line(g,[13,76,19,82,27,83],2.6,'#ffffff66')
 }
 if(!k||!mini){
  g.save();if(k===2&&ending)g.globalAlpha=1-ease(phase*4)
  line(g,[15,16,39,16],5,'white');dot(g,48,16,3,'white');g.restore()
 }
 for(const sign of [-1,1]){
  let a=50+19*sign,b=47
  if(mini&&k){
   if(k===1){line(g,[a-10*sign,50,a+10*sign,43],14,ink);line(g,[a-9*sign,49,a+9*sign,42],7,'#fff')}
   else {dot(g,a,49,17,ink);dot(g,a,50,11,'white');dot(g,a,53,6,ink);line(g,[a+14*sign,27,a-14*sign,36],8,ink)}
   continue
  }
  if(!mini&&(time+look[2]*.12)%3.7>3.56)line(g,[a-11,b,a+11,b],5,ink)
  else {
   dot(g,a,b,18,ink);dot(g,a,b,14,'#fff')
   let px=a+look[0]*5.5,py=b+look[1]*5.5
   dot(g,px,py,9,ink);dot(g,px-2,py-3,3,'white')
  }
  line(g,[a+16*sign,b-18,a-12*sign,b-11],6,ink)
  line(g,[a-7,68,a+7,68],5,k===2?'#ffb5aa':'#ff91b4')
 }
 g.restore()
}
function geometry(){
 let a=shapes[s.shape][s.rot],x=Math.min(...a.map(v=>v[0])),y=Math.min(...a.map(v=>v[1]))
 let cells=a.map(([u,v])=>[u-x,v-y])
 const w=1+Math.max(...cells.map(c=>c[0])),h=1+Math.max(...cells.map(c=>c[1]))
 let left=Math.floor((10-w)/2)
 let floor=Math.min(...cells.map(([u,v])=>19-[2,2,2,1,3,2,1,2,2,2][u+left]-v))
 const adj=cells.map(([u,v])=>[[0,-1],[1,0],[0,1],[-1,0]].map(([dx,dy])=>cells.some(([a,b])=>u+dx===a&&v+dy===b)))
 return {cells,w,h,left,floor,adj}
}
function next(g,k,time,d){
 const fixed=s.nextMode===0,spike=fixed||time<1
 const bg=data.navy, x=463.5,y=9.2,w=112.5,h=79
 g.save()
 g.beginPath();g.roundRect(x,y,w,h,9);g.clip()
 g.fillStyle=bg;g.fillRect(x,30,w,58)
 const age=spike?time:time-1,q=clamp(age/.28),pop=1-.16*(1-q)**2
 g.translate(519.75,(k&&spike?57.6:59.3)-4*(1-q)**2+1.6*Math.sin(q*Math.PI));g.scale(pop,pop)
 if(!spike){
  for(const [a,b] of [[2,0],[0,1],[1,1],[2,1]])g.drawImage(data.tile,(a-1.5)*22,(b-1)*22,22,22)
 }else{
  const u=k===0?Math.min(21.9,102/d.w,47/d.h):Math.min(25,(k===3?61:98)/(d.w+.33),(k===2?49:51)/(d.h+.42))
  const cx=k===3?19:0
  if(k===3)face(g,3,-45,-13,26,0,-1,[0,0,0],[false,false,false,false],true)
  d.cells.forEach(([a,b],i)=>{
   const xx=cx+(a-d.w/2)*u,yy=(b-d.h/2)*u
   if(k===3){
    box(g,xx+.4,yy+.4,u-.8,u-.8,u*.21,'#ffb932');box(g,xx+.8,yy+.7,u-1.6,u*.72,u*.17,'#ffe774')
    line(g,[xx+u*.24,yy+u*.18,xx+u*.58,yy+u*.18],u*.08,'#fff7c0')
   }else face(g,k,xx,yy,u,0,-1,[0,0,0],d.adj[i],true)
  })
 }
 g.restore()
 if(spike&&k===2){
  g.save();g.beginPath();g.roundRect(x+1.6,y+1.6,w-3.2,h-3.2,8)
  g.strokeStyle='#ff8089';g.lineWidth=2.6;g.stroke()
  dot(g,477,21,8.3,'#ffdb46');line(g,[477,16,477,21],2.8,ink);dot(g,477,25,1.45,ink);g.restore()
 }
}
function burst(g,k,xx,yy,f,u,seed){
 if(f>=1)return
 g.save();g.globalAlpha=1-ease(f)
 for(let j=0;j<5;j++){
  const a=tau*(j/5+seed*.179),r=u*(.17+f*(.51+(seed+j)%3*.14))
  const x=xx+Math.cos(a)*r,y=yy+Math.sin(a)*r+f*f*u*.59
  g.save();g.translate(x,y);g.rotate(a+f*4)
  const m=u*(.084-.04*f)
  if(k===3&&j%2===0)poly(g,[-m*1.65,0,-m*.35,-m*.35,0,-m*1.65,m*.35,-m*.35,m*1.65,0,m*.35,m*.35,0,m*1.65,-m*.35,m*.35],'#ffdf71')
  else box(g,-m,-m,2*m,2*m,m*.6,j%2?hues[k][1]:'#f8eaff')
  g.restore()
 }
 g.restore()
}
function render(k,t,d){
 const {image,x,y,u}=data,g=layers[k],end=11.0,age=t-3
 g.drawImage(image,0,0)
 next(g,k?2:0,t,d)
 const row=t<1?d.floor:Math.max(d.floor-Math.ceil(Math.max(0,3-t)/2*12),1)
 if(t>=1){
  g.save();g.beginPath();g.rect(x-5,97,10*u+10,image.height-254);g.clip()
  let cats=s.mode?[1.5,.5,8.5,9.5]:[1.5]
  d.cells.forEach(([a,b],i)=>{
   let col=a+d.left,v=b+row,cx=x+u*col,cy=y+u*v
   let target=cats.reduce((best,c)=>Math.abs(c-col-.5)<Math.abs(best-col-.5)?c:best)
   let dx=target-col-.5,dy=1127/64-v-.5,len=Math.hypot(dx,dy)||1
   if(t>=end)pop171(g,k,cx+u/2,cy+u/2,t-end,u,i)
   else{
    if(age<0)g.drawImage(data.under,cx,cy,u,u)
    face(g,k,cx,cy,u,t,age>=6?(age-6)/2:-1,[dx/len,dy/len,col],d.adj[i])
   }
  })
  g.restore()
 }
 return {cx:x+(d.left+d.w/2)*u,cy:y+(row+d.h/2)*u}
}

function anger(g,k,x,y,u,time,look,adj,mini){
 const seed=(look[2]*2.41+y*.01),phase=mini?0:clamp((time-9)/2)
 const f=clamp(phase*1.14),a=ease(phase*1.35),b=ease((phase-.12)*1.37)
 const power=[0,2.5,4,5.1][k]*Math.pow(phase,.86),wave=tau*(phase*9+phase*phase*7)+seed
 const sx=power*Math.sin(wave),sy=.48*power*Math.sin(wave*1.39)
 const recoil=Math.sin(Math.PI*clamp((phase-.83)/.12)),puff=ease((phase-.94)/.06)
 g.save();g.translate(x+u*.5,y+u*.5);g.scale(u/100,u/100)
 g.lineCap='round';g.lineJoin='round'
 const elastic=[0,.32,.7,1][k],bend=elastic*(recoil*.078-puff*.065)
 g.scale(1+bend,1-bend);g.translate(-50,-50)
 teeth(g,k,adj,mini,time)
 const heat=k===1?.85:k===2?1:1.18
 box(g,0,0,100,100,20,ink)
 box(g,5,5,90,90,16,grad(g,6,96,'#cfa0ff','#8444ee','#5323ae'))
 box(g,7,7,86,76,14,grad(g,7,81,'#b883ff','#9457f4','#8044db'))
 if(phase>0){
  g.save()
  g.beginPath();g.roundRect(5,5,90,90,16);g.clip()
  const level=104-113*f
  const path=(off)=>{
   g.beginPath();g.moveTo(0,110)
   for(let i=0;i<=100;i+=2)g.lineTo(i,level+off+Math.sin(i*.072+phase*11+seed)*3.6+Math.sin(i*.124-phase*22)*1.6)
   g.lineTo(100,110);g.closePath()
  }
  path(-4);g.fillStyle='#ff9da1';g.fill()
  path(0);g.fillStyle=grad(g,4,98,'#ff8168','#ff3b45','#ea1534','#a6093e');g.fill()
  g.globalAlpha=b*.78;g.fillStyle=grad(g,5,95,'#ff3b3b','#ff1917','#f41121','#bc002c');g.fill()
  g.restore()
 }
 if(!mini){
  line(g,[15,15,34,15],5,'#fff9f6');dot(g,43,15,2.6,'#fffeff')
  line(g,[14,78,18,82,25,83],2.4,'#ffffff60')
 }
 g.save();g.translate(sx,sy)
 const blink=!mini&&phase===0&&(time+.12*look[2])%3.7>3.56
 for(const sign of [-1,1]){
  const cx=50+20*sign,cy=48+3*a+sy*.25
  const px=cx+look[0]*5*(1-.66*a)-sign*2*b,py=cy+look[1]*5*(1-.8*a)+b
  if(blink)line(g,[cx-11,cy,cx+11,cy],5.8,ink)
  else{
   dot(g,cx,cy,mini?18:19.5,ink);dot(g,cx,cy,mini?13:15.6,'#fff')
   dot(g,px,py,10.1-2.4*b,ink);if(!mini){dot(g,px-3,py-3,3.3,'#fff');dot(g,px+2,py+3,1.4,'#cabde9')}
  }
  if(!mini){
   line(g,[cx-6,72,cx+6,72],5.5,phase>.5?'#ffb188':'#ff90b9')
   if(a>0){
    g.save();g.globalAlpha=ease(phase*4.5)
    const oy=cy-21-6*b,iy=cy-21+15*b
    line(g,[cx+sign*15,oy,cx-sign*15,iy],5.4+3.4*a,ink)
    if(b>.3){g.globalAlpha=(b-.3)/.7;line(g,[cx+sign*16,oy+6,cx-sign*14,iy+4],4,ink)}
    g.restore()
   }
  }
 }
 g.restore()
 if(!mini&&k===3&&phase>.36){
  g.save();g.translate(75+sx*.5,17+sy*.5);let q=ease((phase-.36)*4)*(1+.12*Math.cos(phase*30));g.scale(q,q)
  for(let j=0;j<4;j++){
   g.rotate(Math.PI/2);line(g,[3,-10,4,-5,9,-3],5.8,'#a0192a');line(g,[3,-10,4,-5,9,-3],3.4,'#ffebb8')
  }g.restore()
 }
 if(!mini&&k>=2&&phase>.22){
  for(const side of [-1,1]){
   if(adj[side<0?3:1])continue
   let v=ease((phase-.22)*3)
   g.save();g.globalAlpha=v*(.65+.3*Math.sin(wave))
   for(let j=0;j<2;j++){
    const at=50+side*(57+7*j)+sx*.45
    line(g,[at,32+5*j,at+side*3,42,at,52-4*j],5,ink)
    line(g,[at,32+5*j,at+side*3,42,at,52-4*j],2.5,'#ffe3a2')
   }g.restore()
  }
 }
 g.restore()
}
function pop171(g,k,x,y,age,u,seed){
 const t=age/[.39,.33,.43,.53][k];if(t>=1)return
 if(!k){burst(g,0,x,y,t,u,seed);return}
 g.save();g.translate(x,y);g.scale(u/100,u/100)
 g.lineJoin='round';g.lineCap='round'
 const spread=1-Math.pow(1-t,3),twist=seed*1.87
 if(t<.64){
  const f=t/.64,r=(.42+.68*(1-(1-f)**3))*49
  g.globalAlpha=1-ease((f-.26)/.74)
  if(k===1){
   dot(g,0,0,r*(1-f), '#ffd69d')
   g.beginPath();g.arc(0,0,r,0,tau);g.strokeStyle='#ff5a43';g.lineWidth=10*(1-f);g.stroke()
  }else if(k===2){
   g.beginPath()
   for(let i=0;i<8;i++){
    let a=tau*i/8+twist,h=r*.62,rr=r*(.42+.08*Math.sin(i*7+seed))
    g.moveTo(h*Math.cos(a)+rr,h*Math.sin(a));g.arc(h*Math.cos(a),h*Math.sin(a),rr,0,tau)
   }
   g.strokeStyle='#ac2435';g.lineWidth=5;g.stroke();g.fillStyle='#ff6334';g.fill()
   dot(g,0,0,r*.83,'#ff6637')
   for(let i=0;i<6;i++){
    let a=tau*i/6+twist
    dot(g,r*.42*Math.cos(a),r*.42*Math.sin(a),r*.36,'#ffcd60')
   }
   dot(g,0,0,r*.54,'#fff6c3')
  }else{
   for(let q=0;q<3;q++){
    const pts=[]
    for(let j=0;j<18;j++){const a=j*tau/18+twist,rad=r*(j%2?.64:1.33+.14*Math.sin(j*8))*(1-.23*q)
     pts.push(Math.cos(a)*rad,Math.sin(a)*rad)}
    poly(g,pts,[ink,'#ff492f','#ffdb55'][q])
   }
   dot(g,0,0,r*.36,'#fff8d9')
  }
 }
 for(let j=0;j<7;j++){
  let a=tau*j/7+twist,dist=(30+spread*(36+16*Math.sin(11*j+twist)))*(k===1?.84:1)
  let size=(1-t)*8
  g.save();g.globalAlpha=1-ease((t-.43)/.57)
  g.translate(Math.cos(a)*dist,Math.sin(a)*dist+29*t*t);g.rotate(a+t*4)
  if(j%3===0)poly(g,[-size*1.45,0,-size*.32,-size*.32,0,-size*1.45,size*.32,-size*.32,size*1.45,0,size*.32,size*.32,0,size*1.45,-size*.32,size*.32],'#ffed9b')
  else{box(g,-size,-size,size*2,size*2,size*.65,j%2?'#ff4055':'#ff9768');dot(g,-size*.27,-size*.46,size*.25,'white')}
  g.restore()
 }
 g.restore()
}

const $=id=>document.getElementById(id)
const defs={mode:['싱글 무한','4인 서바이벌'],size:['일반','전체화면'],nextMode:['NEXT 고정','순서대로'],pair:['모두','기존 + A','기존 + B','기존 + C'],focus:['게임 전체','가시 + NEXT 확대','표정 확대']}
const s={mode:0,size:0,zone:137,shape:'S',rot:0,pair:innerWidth<=850?2:0,focus:2,nextMode:0,speed:1,loop:true}
const key='cattris171',names=['기존','A','B','C'],titles=['기존 점멸','발끈','부글부글','버럭']
const notes=['기존의 기울어진 눈썹과 전체 점멸','얼굴만 잘게 떨리다가 톡 터져요.','점점 세게 떨다 움츠리고 펑 터져요.','이마에 핏대가 솟고 별 모양으로 터져요.']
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
const sourceId=()=>[s.mode,s.size?1280:1048,s.zone,''].join('_')
let data=null,run=!matchMedia('(prefers-reduced-motion:reduce)').matches,t=8.35,rev=0,last=performance.now(),dirty=true
const loaded={}
function load(file){
 if(!loaded[file]){
  let pic=new Image();pic.src='assets/'+file
  loaded[file]=pic.decode().then(()=>pic).catch(e=>{delete loaded[file];throw e})
 }
 return loaded[file]
}
async function scene(){
 const id=sourceId(),n=++rev
 if(data&&data.id===id&&s.shape===data.type)return
 data=null;$('status').textContent='불러오는 중'
 try{
  const [image,tile,under]=await Promise.all([load(id+'board.webp'),load('block_L.png'),load('block_'+s.shape+'.png')])
  if(n!==rev)return
  const [x,y,u]=poses[id]
  for(let g of layers){g.canvas.width=591;g.canvas.height=image.height}
  const tmp=document.createElement('canvas').getContext('2d')
  tmp.drawImage(image,472,40,1,1,0,0,1,1)
  let navy='rgb('+Array.from(tmp.getImageData(0,0,1,1).data).slice(0,3).join(',')+')'
  data={id,image,tile,under,x,y,u,navy,type:s.shape}
  dirty=true;last=performance.now();paint()
 }catch(e){if(n===rev)$('msg').textContent='이미지를 읽지 못했습니다. 배경을 다시 선택해 주세요.'}
}
function sync(save=true){
 if(save){
  $('url').hidden=true;$('msg').textContent=''
  try{localStorage.setItem(key,JSON.stringify(s));if(location.hash)history.replaceState(null,'',location.href.split('#')[0])}catch{}
 }
 for(let k in defs)Array.from($(k).children).forEach((b,i)=>b.setAttribute('aria-pressed',s[k]===i))
 for(let k of ['shape','speed','zone'])$(k).value=String(s[k])
 $('loop').checked=s.loop;$('rotate').textContent='↻ '+90*s.rot+'°'
 $('pause').textContent=run?'Ⅱ 멈춤':'▶ 재생'
 $('cards').className=(s.pair?'pair ':'')+(s.focus===0?'whole':'')
 cards.forEach((c,k)=>{c.hidden=!!(k&&s.pair&&s.pair!==k);c.lastChild.textContent=(s.focus===2?miniNotes:notes)[k]})
 $('summary').textContent=s.focus===2?'표정 확대 · 1칸 기준':s.nextMode?'NEXT → 낙하 → 착지 8초 → 소멸':'NEXT에 같은 가시를 고정해 비교합니다.'
 dirty=true
}
for(const k in defs)defs[k].forEach((label,i)=>{
 let b=document.createElement('button');b.textContent=label;$(k).append(b)
 b.onclick=()=>{s[k]=i;if(k==='nextMode'&&i){t=.01;s.loop=false;run=true}
 sync();if(['size','mode'].includes(k))scene()}
})
for(const k of ['shape','zone','speed'])$(k).onchange=()=>{s[k]=k==='shape'?$(k).value:+$(k).value;sync();if(k!=='speed')scene()}
$('rotate').onclick=()=>{s.rot=(s.rot+1)%4;sync()}
$('loop').onchange=()=>{s.loop=$('loop').checked;if(s.loop){run=true;t=8.7};sync()}
$('end').onclick=()=>{t=9;run=true;sync()}
$('fall').onclick=()=>{s.loop=false;t=0;run=true;sync()}
$('pause').onclick=()=>{run=!run;sync()}
$('time').oninput=()=>{t=+$('time').value;run=false;sync(false)}
$('copy').onclick=async()=>{
 const url=location.href.split('#')[0]+'#'+encodeURIComponent(JSON.stringify(s))
 try{await navigator.clipboard.writeText(url);$('msg').textContent='설정 링크를 복사했습니다.'}
 catch{$('url').hidden=false;$('url').value=url;$('url').select();$('msg').textContent='주소를 복사하세요.'}
}
function paint(){
 if(!data)return
 const d=geometry()
 const status=t<1?'다음 조각':t<3?'낙하 중':t<11?(t<9?'위험 ':'소멸 전 ')+(Math.ceil((11-t)*10)/10).toFixed(1)+'초':t<11.4?'펑!':'소멸'
 if($('status').textContent!==status)$('status').textContent=status
 $('time').value=t
 outputs.forEach((g,k)=>{
  if(cards[k].hidden)return
  let {cx,cy}=render(k,t,d)
  const src=layers[k].canvas
  const w=s.focus?560:591,h=[src.height,662,394][s.focus]
  if(g.canvas.width!==w||g.canvas.height!==h){g.canvas.width=w;g.canvas.height=h}
  if(!s.focus){g.drawImage(src,0,0);return}
  g.fillStyle='#dae7f9';g.fillRect(0,0,w,h)
  if(s.focus===2){
   g.drawImage(data.image,190,318,210,148,0,0,560,394)
   g.save();g.translate(280,197)
   let sz=193
   if(t>=11)pop171(g,k,0,0,t-11,sz,1)
   else face(g,k,-sz/2,-sz/2,sz,t,t>=9?(t-9)/2:-1,[-.82,.57,3],[false,false,false,false])
   g.restore();return
  }
  g.drawImage(src,388,0,203,96,0,0,560,265)
  let span=data.u*6.8,vh=span*(h-271)/w
  let a=Math.max(0,Math.min(cx-span/2,591-span)),b=Math.max(97,Math.min(cy-vh/2,src.height-157-vh))
  g.drawImage(src,a,b,span,vh,0,271,560,h-271)
 })
 dirty=false
}
function tick(now){
 let dt=Math.min(100,now-last);last=now
 if(data&&run&&!document.hidden&&dt>29){
  t+=dt*.001*s.speed;if(t>11.65)t=s.loop?8.20:0;dirty=true
 }else if(run&&data&&dt<=29)last-=dt
 if(data&&dirty)paint()
 requestAnimationFrame(tick)
}
for(const el of document.querySelectorAll('[data-at]'))el.onclick=()=>{t=+el.dataset.at;run=false;sync(false)}
sync(false);scene();requestAnimationFrame(tick)
