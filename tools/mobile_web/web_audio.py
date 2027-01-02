"""Post-process a fresh Godot 4.6.3 mobile export before hashing the loader."""
from pathlib import Path
import hashlib
import json

def digest(b):
    return hashlib.sha256(b).hexdigest()[:16]

def prepare(r, src):
    f=r/'index.audio.worklet.js'
    s=f.read_text(encoding='utf8')
    marker='GodotProcessor.write_output(output, this.output_buffer);'
    assert s.count(marker)==1
    s=s.replace(marker,marker+'''
    \t\t\t\t// Ramp back over one render quantum after a main-thread stall.
    \t\t\t\tif (this.recovering) {
    \t\t\t\t\tfor (let ch = 0; ch < output.length; ch++) {
    \t\t\t\t\t\tconst samples = output[ch];
    \t\t\t\t\t\tfor (let i = 0; i < samples.length; i++) {
    \t\t\t\t\t\t\tsamples[i] *= i / (samples.length - 1);
    \t\t\t\t\t\t}
    \t\t\t\t\t}
    \t\t\t\t\tthis.recovering = false;
    \t\t\t\t}''')
    marker="// this.port.postMessage('Output"
    assert s.count(marker)==1
    s=s.replace(marker,'''// Join the last sample to silence without a discontinuity.
    \t\t\t\tif (!this.recovering) {
    \t\t\t\t\tfor (let ch = 0; ch < output.length; ch++) {
    \t\t\t\t\t\tconst last = this.output_buffer[chunk - output.length + ch];
    \t\t\t\t\t\tconst samples = output[ch];
    \t\t\t\t\t\tfor (let i = 0; i < samples.length; i++) {
    \t\t\t\t\t\t\tsamples[i] = last * (1 - i / (samples.length - 1));
    \t\t\t\t\t\t}
    \t\t\t\t\t}
    \t\t\t\t\tthis.recovering = true;
    \t\t\t\t}
    \t\t\t\t'''+marker)
    marker="this.port.postMessage({ 'cmd': 'read', 'data': chunk });"
    assert s.count(marker)==1
    s=s.replace(marker,"""// One request per four quanta, keeping most of the ring in reserve.
    \t\t\t\t\tthis.used = (this.used || 0) + chunk;
    \t\t\t\t\tif (this.used >= Math.min(chunk * 4, this.output.buffer.length / 4) || this.output.data_left() < chunk) {
    \t\t\t\t\t\tthis.port.postMessage({ 'cmd': 'read', 'data': this.used });
    \t\t\t\t\t\tthis.used = 0;
    \t\t\t\t\t}""")
    f.write_bytes(s.encode())
    j=r/'index.js'
    old=j.read_bytes()
    new=old.replace(b'.audio.worklet.js'+bytes([96]),b'.audio.worklet.js?v='+digest(f.read_bytes()).encode()+bytes([96]))
    assert new!=old
    marker=b'port.postMessage({cmd:"chunk",data:wbuf.subarray(0,tot_sent)})'
    assert new.count(marker)==1
    new=new.replace(marker,b'const packet=wbuf.slice(0,tot_sent);port.postMessage({cmd:"chunk",data:packet},[packet.buffer])')

    j.write_bytes(new)
    audio = src.parent.parent / "shared/assets/audio"
    bank = bytearray()
    ranges = {}
    for file in [audio/"bgm/game.ogg", audio/"bgm/title.ogg", *sorted((audio/"sfx").glob("*.ogg"))]:
        start = len(bank)
        bank.extend(file.read_bytes())
        ranges[file.relative_to(audio).with_suffix("").as_posix()] = [start, len(bank)]
    (r/"game-audio.bin").write_bytes(bank)
    return (src/"mixer.js").read_text("utf8").replace("__HASH__", digest(bank)).replace("__RANGES__", json.dumps(ranges))
