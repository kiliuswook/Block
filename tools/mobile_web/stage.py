"""Run python tools/mobile_web/stage.py build/web_m after a fresh WebMobile export."""
from pathlib import Path
import web_audio
import base64,json,re,hashlib,sys,shutil
p=Path(sys.argv[1])
src=Path(__file__).parent
def version(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()[:16]
html=p/'index.html'
config=json.loads(re.search(r'const GODOT_CONFIG = (.*?);',html.read_text('utf8'))[1])
assert config['canvasResizePolicy']==0 and 'mainPack' not in config
assert config['fileSizes']=={f.name:f.stat().st_size for f in [p/'index.pck',p/'index.wasm']}
config['mainPack']='index.pck?v='+version(p/'index.pck')
f=p/'index.js'
s=f.read_bytes().decode()
i=s.index('function getTrackedResponse(')
j=s.index('function retry(',i)
s=s[:i]+"""// Mobile loader: a 200 response can still fail while reading its body.
	// Finish one large transfer before starting the next. Do not expose a
	// partial WASM stream to the engine or a partial pack to the filesystem.
	let transfer = Promise.resolve();
	async function download(file, stat, size, raw) {
		const abort = new AbortController();
		let timer;
		function arm() {
			clearTimeout(timer);
			timer = setTimeout(() => abort.abort(), 30000);
		}
		try {
			arm();
			const response = await fetch(file, {signal: abort.signal, cache: stat.retried ? 'reload' : 'default'});
			if (response.status !== 200) throw new Error('HTTP ' + response.status + ' for ' + file);
			const bytes = new Uint8Array(size);
			const reader = response.body.getReader();
			let offset = 0;
			for (;;) {
				arm();
				const {done, value} = await reader.read();
				if (done) break;
				bytes.set(value, offset);
				offset += value.length;
				stat.loaded = Math.max(stat.loaded, offset);
			}
			if (offset !== size) throw new Error('Incomplete file: ' + file);
			stat.done = true;
			if (!raw) return bytes.buffer;
			return new Response(new ReadableStream({
				start(controller) { controller.enqueue(bytes); controller.close(); }
			}), {headers: {'Content-Type': 'application/wasm'}});
		} catch (err) {
			abort.abort();
			stat.retried = true;
			console.warn('Transfer failed', file, err);
			throw err;
		} finally {
			clearTimeout(timer);
		}
	}

	"""+s[j:]
s=s.replace('return retry(loadFetch.bind(null, file, loadingFiles, fileSize, raw), DOWNLOAD_ATTEMPTS_MAX);',"""const stat = loadingFiles[file] = {total: fileSize, loaded: 0, done: false};
		const task = transfer.then(() => retry(() => download(file, stat, fileSize, raw), DOWNLOAD_ATTEMPTS_MAX));
		transfer = task.then(() => undefined);
		transfer.catch(() => { stat.done = true; });
		return task;""")
s=s.replace('Godot(me.config.getModuleConfig(loadPath, cloned)).then','return Godot(me.config.getModuleConfig(loadPath, cloned)).then').replace("module['initFS'](paths).then","return module['initFS'](paths).then")
j=s.index('preloader.setProgressFunc(this.config.onProgress)')
i=s.rindex('\n\t\t\t\t\t\t});',0,j)
s=s[:i]+s[i:].replace('});','}).catch(reject);',1)
assert 'const task = transfer.then' in s and 'IDBFS.indexedDB().open(name,' in s
# The intro consumes touches before Godot can receive its own resume event.
audio_init = 'GodotAudio.ctx=ctx;'
assert s.count(audio_init) == 1
s = s.replace(audio_init, audio_init + 'window.catBoot.bindAudio(ctx);')
f.write_bytes(s.encode())

shutil.copytree(src/'boot-v1',p/'boot-v1',dirs_exist_ok=True)
shutil.copyfile(src.parent.parent/'shared/sky_race/cloud_b1.svg',p/'boot-v1/cloud_b1.svg')
mixer = web_audio.prepare(p, src)
shell=(src/'shell.html').read_text('utf8').replace('__CONFIG__',json.dumps(config,separators=(',',':'))).replace('__JS__',version(f))
# Exact first frame of boot-v1/brand.mp4, including its portrait padding.
symbol = (src/'brand-first.png').read_bytes()
shell = shell.replace('__BRAND_SYMBOL__',base64.b64encode(symbol).decode('ascii'))
# Share the native interstitial art with the browser before the pack is mounted.
shutil.copyfile(src.parent.parent/'shared/sky_race/cream_b1.png',p/'boot-v1/cream-b1.png')
island = (src.parent.parent/'mobile/ui/meadow_island.svg').read_bytes()
shell = shell.replace('__LOADING_ISLAND__',base64.b64encode(island).decode('ascii'))
paw = (src.parent.parent/'shared/sky_race/knead_pad.svg').read_bytes()
shell = shell.replace('__B1_PAW__',base64.b64encode(paw).decode('ascii'))
html.write_bytes(shell.replace("__WEB_AUDIO__", mixer).encode())
print(config['mainPack'])
