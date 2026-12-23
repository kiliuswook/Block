// Runs the web Motion Lab drop trial (motion_view/motion.js tick) for every 401 row.
// Usage: node tools/sky_web_trials.js <301_Source/motion_view/motion.js> tests/data/sky_landing_qa.csv tests/data/sky_landing_qa.json
const fs=require('fs'),path=process.argv[2],csvPath=process.argv[3],outPath=process.argv[4]
const src=fs.readFileSync(path,'utf8').split('\n')
const end=src.findIndex(l=>l.startsWith('function phase'))
let code=src.slice(0,end).join('\n')
code+='\nlet growFall=1.8,minFall=3\nfunction qualifies(cells){return cells+1e-8>=minFall}\n'
code+='module.exports={init,tick,stats,set:(c,l)=>{ci=c;landing35=l}}'
const m={exports:{}};new Function('module','document',code)(m,{getElementById:()=>null})
const W=m.exports
const rows=fs.readFileSync(csvPath,'utf8').replace(/^\uFEFF/,'').trim().split(/\r?\n/).slice(1).map(l=>l.split(','))
const out=[];let ok=0
for(const r of rows){
 const ci=+r[0].slice(4)-1,land=+r[1];W.set(ci,land)
 const fr=[W.init(4)]
 for(let f=1;f<150;f++)fr.push(W.tick(fr[f-1],{jump:f===16,drop:true}))
 const l=fr.findIndex(p=>p.land===0),g=fr.findIndex(p=>p.grow),sq=fr[l].squeeze>0
 const same=String(g>=0?g:'-')===r[3]&&String(l)===r[4]&&(sq?'Y':'N')===r[5]
 if(same)ok++
 out.push({c:ci+1,landing:land,fall:+r[2],grow:r[3]==='-'?-1:+r[3],l:+r[4],sq:r[5]==='Y',
  frames:fr.slice(0,l+30).map((p,i)=>[p.h,p.v,p.ground?1:0,p.fast?1:0,i?Math.min(1300,fr[i-1].v+2300/60*(p.fast?2.2*W.stats[ci][3]:1)):0])})
}
fs.writeFileSync(outPath,JSON.stringify(out))
console.log('web reference rows',rows.length,'match',ok)
