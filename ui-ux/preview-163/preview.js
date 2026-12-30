'use strict'
const $=id=>document.getElementById(id),W=591
const themes=[[0,'01 용암 지대'],[4,'05 지하 숲'],[6,'07 구름 협곡'],[7,'08 열린 하늘'],[10,'11 지구 궤도'],[12,'13 차원의 공허']]
const presets=[[4,100],[5,96],[5.5,100],[8,82]],names=['게임 원본','기본 보완','공간감','선명한 경계']
const clone=()=>presets.map(x=>x.slice())
let values=clone(),s={theme:2,mode:0,size:1,scene:0,compare:innerWidth<950?2:0,focus:0,choose:1}
const groups=['mode','size','scene','compare','focus','choose']
const key='cattris-board-163-v1'
const check=(v,min,max)=>Number.isFinite(v)&&v>=min&&v<=max
try{
 const saved=location.hash?JSON.parse(decodeURIComponent(location.hash.slice(1))):JSON.parse(localStorage.getItem(key))
 if(saved){
  for(let i=1;i<=3;i++){const [g,l]=saved.values[i];if(check(g,0,20)&&check(l,40,140))values[i]=[g,l]}
  if(location.hash)for(const k of Object.keys(s)){const n=saved.s[k];if(Number.isInteger(n)&&check(n,0,k==='theme'?5:$(k).children.length-1))s[k]=n}
 }
}catch{}
themes.forEach(([,v],i)=>$('theme').add(new Option(v,i)))
const cards=names.map((name,i)=>{
 const a=document.createElement('article');a.innerHTML='<h3><b><i>'+['기존','A','B','C'][i]+'</i>'+name+'</b><span></span></h3><div class=window><canvas aria-label="'+name+'"></canvas></div>'
 if(i)a.onclick=()=>choose(i-1)
 $('cards').append(a);return a
})
const out=cards.map(a=>a.querySelector('canvas')),work=document.createElement('canvas'),ctx=work.getContext('2d',{willReadFrequently:true})
let rev=0,cache=null,raf=0,saveTimer
function save(){
 $('msg').textContent='';$('url').hidden=true
 clearTimeout(saveTimer)
 saveTimer=setTimeout(()=>{try{localStorage.setItem(key,JSON.stringify({values}));if(location.hash)history.replaceState(null,'',location.pathname+location.search)}catch{}},150)
}
function choose(n){s.choose=n;if(s.compare)s.compare=n+1;sync()}
for(const k of groups)Array.from($(k).children).forEach((b,i)=>b.onclick=()=>{
 if(k==='choose')return choose(i)
 s[k]=i;if(k==='compare'&&i)s.choose=i-1;sync()
})
$('theme').onchange=e=>{s.theme=Number(e.target.value);sync()}
for(const [id,delta] of [['prev',-1],['next',1]])$(id).onclick=()=>{s.theme=(s.theme+delta+6)%6;sync()}
$('reset').onclick=()=>{values[s.choose+1]=presets[s.choose+1].slice();sync()}
$('allreset').onclick=()=>{values=clone();sync()}
$('share').onclick=async()=>{
 const u=location.href.split('#')[0]+'#'+encodeURIComponent(JSON.stringify({s,values}))
 try{await navigator.clipboard.writeText(u);$('msg').textContent='설정 링크를 복사했습니다.'}
 catch{$('url').hidden=false;$('url').value=u;$('url').select();$('msg').textContent='아래 주소를 복사하세요.'}
}
function settings(){
 const j=s.choose+1,[g,l]=values[j]
 $('grid').value=g;$('light').value=l;$('gval').textContent=g+'%';$('lval').textContent=l+'%'
 cards.forEach((a,i)=>{a.querySelector('span').textContent='격자 '+values[i][0]+'% · 명도 '+values[i][1]+'%'})
 $('desc').textContent=['','A · 벽선의 색을 부드럽게 정리하고 보드 전체를 살짝 어둡게 합니다.','B · 밝은 양쪽 끝만 눌러 주고 어두운 벽 안쪽에 가는 빛을 더합니다.','C · 선명한 이중선과 진한 그리드로 이동 범위를 강조합니다.'][j]
}
for(const id of ['grid','light'])$(id).oninput=()=>{
 values[s.choose+1]=[+$('grid').value,+$('light').value];settings();save()
 if(!raf)raf=requestAnimationFrame(()=>{raf=0;if(cache&&cache.id===current())render(s.choose+1)})
}
function current(){return s.mode+'_'+(s.size?1280:1048)+'_'+['play','base','test'][s.scene]+themes[s.theme][0]}
function image(path){let a=new Image();a.src='assets/'+path+'.webp';return a.decode().then(()=>a)}
async function sync(){
 if(raf){cancelAnimationFrame(raf);raf=0}
 const n=++rev,id=current(),H=s.size?1280:1048
 $('theme').value=s.theme
 for(const k of groups)Array.from($(k).children).forEach((b,i)=>b.setAttribute('aria-pressed',s[k]===i))
 cards.forEach((a,i)=>{a.hidden=!!(i&&s.compare&&s.compare!==i);a.classList.toggle('selected',i===s.choose+1)})
 $('cards').className='board'+(s.compare?' pair':'')+(s.focus?' detail':'')
 $('note').textContent=['왼쪽 벽의 T 블록과 하단 발판을 비교하세요.','블록이 없는 영역에서 가로선과 세로선을 비교하세요.','1·5·10열에 배치한 일곱 색의 블록을 비교하세요.'][s.scene]
 settings();save()
 if(!cache||cache.id!==id){
  document.body.classList.add('loading');$('error').textContent=''
  try{
   const [shot,sky]=await Promise.all([image(id),image(H+'_bg'+themes[s.theme][0])])
   if(n!==rev)return
   work.width=W;work.height=H
   ctx.drawImage(sky,0,0);const bg=ctx.getImageData(0,0,W,H)
   ctx.drawImage(shot,0,0);const src=ctx.getImageData(0,0,W,H)
   cache=prepare(id,H,src,bg)
  }catch(e){if(n===rev){$('error').textContent='장면을 불러오지 못했습니다. 새로고침해 주세요.';$('cards').hidden=true}return}
 }
 document.body.classList.remove('loading');$('cards').hidden=false
 for(let i=0;i<4;i++)if(!cards[i].hidden)render(i)
}
const clamp=x=>Math.min(1,Math.max(0,x))
function smooth(x){x=clamp(x);return x*x*(3-2*x)}
function prepare(id,H,src,bg){
 const full=H===1280,cell=full?56.96:44.09,first=full?12:76,left=full?6:71,last=W-first,top=97,bot=H-157
 const p=src.data,b=bg.data,N=W*H,grid=new Float32Array(N),shade=new Float32Array(N),kind=new Uint8Array(N)
 const edge=new Float32Array(W)
 for(let x=first;x<last;x++)edge[x]=1-smooth((Math.min(x-first,last-1-x)/cell-.16)/1.42)
 // Recover the original line coverage by comparing the two matched Godot passes.
 // Opaque pieces, cats, badges and touch controls retain their source pixels.
 for(let y=top;y<bot;y++)for(let x=first;x<last;x++){
  let i=y*W+x,j=4*i,dr=p[j]-b[j],dg=p[j+1]-b[j+1],db=p[j+2]-b[j+2]
  if(Math.min(dr,dg,db)<-1||Math.max(dr,dg,db)>22)continue
  const dx=Math.abs(x+.5-W/2)/cell,dy=(y+.5-top)/cell
  const v=Math.abs(dx-Math.round(dx))*cell<1.32,h=Math.abs(dy-Math.round(dy))*cell<1.32
  let a=(dr+dg+db)/Math.max(1,765-b[j]-b[j+1]-b[j+2])
  if(a>.093||Math.max(Math.abs(dr-a*(255-b[j])),Math.abs(dg-a*(255-b[j+1])),Math.abs(db-a*(255-b[j+2])))>1.8)continue
  if(!v&&!h&&Math.max(dr,dg,db)>1)continue
  kind[i]=1
  if((v||h)&&a>.003)grid[i]=Math.min(v&&h?2:1,Math.round(a*100)/4)
  const luma=.213*b[j]+.715*b[j+1]+.072*b[j+2]
  shade[i]=edge[x]*smooth((luma-65)/112)
 }
 return {id,H,src,bg,work:ctx.createImageData(W,H),kind,grid,shade,edge,left,first,last,top,bot,cell}
}
function render(k){
 const {H,src,bg,work:buf,kind,grid,shade,edge,left,first,last,top,bot,cell}=cache
 const c=out[k],dest=c.getContext('2d'),b=bg.data,p=buf.data
 const w=s.focus?Math.round(cell*3.65+first):W,h=s.focus?Math.round(cell*8.45):H
 if(c.width!==w||c.height!==h){c.width=w;c.height=h}
 const x0=s.focus===2?W-w:0,y0=s.focus?Math.round(top+cell*1.15):0
 if(k===0){dest.putImageData(src,-x0,-y0);return}
 p.set(src.data)
 const light=values[k][1]*.01,g=values[k][0]*.01
 for(let y=Math.max(y0,top);y<Math.min(bot,y0+h);y++){
  for(let x=Math.max(first,x0);x<Math.min(last,x0+w);x++){
   const i=y*W+x;if(!kind[i])continue
   const j=i*4,a=grid[i]*g,d=k===1?.055*edge[x]:k===2?.45*shade[i]+.055*edge[x]:.24*edge[x]+.19*shade[i]
   const f=(1-d)*light*(1-a),glow=255*a
   p[j]=b[j]*f+glow+13*d;p[j+1]=b[j+1]*f+glow+23*d;p[j+2]=b[j+2]*f+glow+48*d
  }
  for(let side=0;side<2;side++){
   const here=x=>4*(y*W+(side?W-1-x:x)),j=here(first+2)
   const brightness=.21*b[j]+.72*b[j+1]+.07*b[j+2]
   const dark=1-smooth((brightness-43)/112)
   for(let x=left;x<first;x++){
    const at=here(x),d=first-x-1
    let r=35,gc=26,bl=52
    if(k===1){r=47;gc=31;bl=51}
    if(k===2){
     const mix=d===0?.11+.42*dark:d===1?.045+.13*dark:d===first-left-1?.095:0
     r+=mix*147;gc+=mix*153;bl+=mix*191
    }
    if(k===3){r=19;gc=21;bl=48;if(d===1){r=135;gc=161;bl=209}else if(d===0){r=75;gc=84;bl=139}}
    p[at]=r;p[at+1]=gc;p[at+2]=bl
   }
  }
 }
 dest.putImageData(buf,-x0,-y0)
}
sync()
