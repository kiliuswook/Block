registerProcessor('probe29',class extends AudioWorkletProcessor{
 process(input){
 const v=input[0];if(v.length){
 let peak=0;for(const c of v)for(const s of c)peak=Math.max(peak,Math.abs(s));
 if(!this.a){this.a=[];this.t=currentFrame}
 this.a.push(+peak.toFixed(5));if(this.a.length===32){this.port.postMessage([this.t,this.a]);this.a=null}
 }
 return true
}})