// Decoded project audio runs on the audio clock, independent of renderer stalls.
(()=>{
 const ranges=__RANGES__;
 const bank=fetch('game-audio.bin?v=__HASH__').then(r=>r.ok?r.arrayBuffer():null).catch(()=>null);
 window.prepareCatMix=ctx=>{
  const buffers=new Map(),voices=new Set(),buses={},compressor=ctx.createDynamicsCompressor();
  compressor.threshold.value=-6;compressor.knee.value=5;compressor.ratio.value=12;
  compressor.attack.value=.002;compressor.release.value=.11;
  compressor.connect(ctx.destination);
  for(const kind of ['master','bgm','sfx']){
   const gain=ctx.createGain();gain.connect(buses.master||compressor);buses[kind]=gain;
  }
  let current=null;
  function stop(){
   if(!current)return;
   const {src,g}=current,t=ctx.currentTime;
   g.gain.cancelScheduledValues(t);g.gain.setTargetAtTime(0,t,.014);
   src.stop(t+.085);current=null;
  }
  window.catMixer={
   volume(kind,v){if(buses[kind])buses[kind].gain.setTargetAtTime(v,ctx.currentTime,.01)},
   stop,
   music(name,offset){
    const clip=buffers.get('bgm/'+name);
    if(!clip)return false;
    const t=ctx.currentTime,src=ctx.createBufferSource(),g=ctx.createGain();
    src.buffer=clip;src.loop=true;src.connect(g);g.connect(buses.bgm);
    g.gain.setValueAtTime(.0001,t);g.gain.linearRampToValueAtTime(.355,t+(offset>0?.12:.8));
    src.onended=()=>{src.disconnect();g.disconnect()};
    src.start(t,offset%clip.duration);stop();current={src,g};return true;
   },
   effect(name,pitch,db){
    const clip=buffers.get('sfx/'+name);
    if(!clip)return false;
    const t=ctx.currentTime;
    let same=0;
    for(const v of voices){
     if(v.end<=t)voices.delete(v);
     else if(v.name===name)same++;
    }
    if(same>=2||voices.size>=10||(voices.size>=6&&['land','lock','break','impact','harddrop','jelly_impact'].includes(name)))return true;
    const src=ctx.createBufferSource(),g=ctx.createGain(),rate=Math.max(.1,pitch);
    src.buffer=clip;src.playbackRate.value=rate;
    src.connect(g);g.connect(buses.sfx);
    const end=t+clip.duration/rate,v={name,end},gain=Math.pow(10,(db-Math.min(8,voices.size*1.5)-1.5)/20);
    g.gain.setValueAtTime(0,t);g.gain.linearRampToValueAtTime(gain,t+.0015);
    if(end-t>.012){g.gain.setValueAtTime(gain,end-.008);g.gain.linearRampToValueAtTime(0,end)}
    voices.add(v);src.onended=()=>{voices.delete(v);src.disconnect();g.disconnect()};
    src.start(t);return true;
   }
  };
  bank.then(async bytes=>{
   if(!bytes)return;
   const queue=Object.entries(ranges);
   async function decode(){
    while(queue.length){
     const [key,[from,to]]=queue.shift();
     try{buffers.set(key,await ctx.decodeAudioData(bytes.slice(from,to)))}catch{} // Unsupported format uses Godot.
    }
   }
   await Promise.all([decode(),decode()]);
  });
 };
})();
