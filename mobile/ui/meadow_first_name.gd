extends Control
## Web: a real input keeps the browser's keyboard, composition and selection native.
signal finished
const FONT := preload("res://shared/assets/fonts/Jua-Regular.ttf")
const CREAM := preload("res://shared/assets/cats/char01_t0.png")
var _web
var _callback
var _saved := false
var _required := false
var _minimum := 2
var _maximum := 12

func open(required: bool, minimum: int, maximum: int) -> bool:
	_required = required
	_minimum = minimum
	_maximum = maximum
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var font_data := ""
	if not JavaScriptBridge.eval("Boolean(window.catBoot?.font)",true):
		font_data = Marshalls.raw_to_base64(FONT.data)
	# Reuse the identical already decoded loading cat if the shell has it.
	var portrait := ""
	if not JavaScriptBridge.eval("Boolean(window.catBoot?.portrait)",true):
		var image := CREAM.get_image()
		if image.is_compressed() and image.decompress()!=OK: return false
		portrait = Marshalls.raw_to_base64(image.save_png_to_buffer())
	if not JavaScriptBridge.eval(BROWSER,true): return false
	_web = JavaScriptBridge.get_interface("catFirstName")
	if _web==null: return false
	_callback = JavaScriptBridge.create_callback(_action)
	var ko := TranslationServer.get_locale().begins_with("ko")
	var labels := [tr("FIRST_NICK_TITLE"),tr("FIRST_NICK_RULE"),tr("FIRST_NICK_PLACEHOLDER"),tr("FIRST_NICK_SKIP"),tr("FIRST_NICK_OK"),tr("FIRST_NICK_SHORT").format({"n":minimum}),tr("FIRST_NICK_DONE")]
	return _web.open(_callback,GameState.display_name(),required,minimum,maximum,ko,JSON.stringify(labels),font_data,portrait)==true

func _action(args: Array) -> void:
	if _saved or not is_inside_tree() or args.size()!=2: return
	var skip := bool(args[0])
	if skip and _required: return
	var n := GameState.display_name() if skip else str(args[1]).strip_edges()
	if not skip and (n.length()<_minimum or n.length()>_maximum):
		_web.unlock()
		return
	_saved = true
	Sfx.play("click")
	GameState.set_nickname(n)
	_welcome.call_deferred(skip)

func _welcome(skip: bool) -> void:
	if not is_inside_tree(): return
	_web.welcome(GameState.display_name(),skip)
	await get_tree().create_timer(1.15).timeout
	if not is_inside_tree(): return
	_dispose()
	hide()
	finished.emit()

func _dispose() -> void:
	if _web!=null:
		_web.close()
		_web = null
		_callback = null

func _exit_tree() -> void:
	_dispose()

const BROWSER := r"""
(()=>{
const canvas=document.getElementById("canvas");
if(!canvas || !Element.prototype.attachShadow) return false;
window.catFirstName?.close();
const host=document.createElement('div'),root=host.attachShadow({mode:'open'});
const $=s=>root.querySelector(s);
const vv=window.visualViewport, events=new AbortController(), opt={signal:events.signal};
let font,composer=false,locked=false,done=false,lastIme=-Infinity,raf=0,auto,mandatory,min,max,ko,labels,callback;
function fit(){
 const bounds=canvas.getBoundingClientRect();
 const top=Math.max(bounds.top,vv?.offsetTop||0),bottom=Math.min(bounds.bottom,(vv?.offsetTop||0)+(vv?.height||innerHeight),navigator.virtualKeyboard?.boundingRect?.height>0?navigator.virtualKeyboard.boundingRect.y:Infinity);
 const H=Math.max(1,bottom-top), W=bounds.width, base=W/390;
 Object.assign(host.style,{top:top+'px',left:bounds.left+'px',width:W+'px',height:H+'px'});
 const stage=$('.stage'), focused=root.activeElement===$('input');
 const compact=!done && H/base<414;
 stage.classList.toggle('compact',compact);
 const box=done?218:compact?278:398;
 const k=Math.max(.01,Math.min(base,(H-16)/box));
 const ideal=(done?110:focused?77:114)*k;
 const y=Math.max(6,Math.min(ideal,H-k*box-10));
 Object.assign(stage.style,{left:((W-354*k)/2)+'px',top:y+'px',transform:'scale('+k+')'});
}
function schedule(){cancelAnimationFrame(raf);raf=requestAnimationFrame(fit)}
function text(el,v){
 el.textContent=v;let px=21;el.style.fontSize=px+'px';
 while(px>11 && el.scrollWidth>el.clientWidth+1)el.style.fontSize=--px+'px';
}
function normalized(){
 return $('input').value.replace(/^[\x00-\x20]+|[\x00-\x20]+$/g,'');
}
function refresh(){
 const f=$('input'); if(!f||done)return;
 const raw=Array.from(f.value);
 if(!composer&&raw.length>max)f.value=raw.slice(0,max).join('');
 const v=normalized(),n=Array.from(v).length,valid=n>=min&&n<=max;
 const bad=!composer&&!valid&&!!f.value;
 $('.form').className='form'+(bad?' bad':valid?' ok':'');
 $('#clear').style.visibility=f.value?'visible':'hidden';
 $('#ok').disabled=locked||composer||!valid;
 $('#count').textContent=n+' / '+max;
 f.setAttribute('aria-invalid',String(bad));
 $('#msg').textContent=ko?(composer?'입력 중…':bad?(n?'한 글자 더 입력해 주세요':'공백만 사용할 수 없어요'):n===max?'최대 12자까지 입력했어요':Array.from(f.value).length===max&&n<max?'앞뒤 공백을 지워 주세요':valid?'프로필에서 바꿀 수 있어요':'한글, 영문, 숫자 등 2~12자'):(bad?labels[5]:min+' – '+max);
 text($('#name'),valid?v:ko?'뭐라고 부를까냥?':auto);
}
function submit(skip){
 if(locked||done||(skip&&mandatory)||(!skip&&(composer||$('#ok').disabled)))return;
 locked=true;
 const val=normalized();
 $('input').blur();
 callback(skip,val);
}
function open(fn,def,required,lo,hi,isKo,strings,bytes,cat){
 try{
 callback=fn;auto=def;mandatory=required;min=lo;max=hi;ko=isKo;labels=JSON.parse(strings);
 font=bytes ? new FontFace('FirstNameJua','url(data:font/ttf;base64,'+bytes+')') : window.catBoot.font;
 document.fonts.add(font);
 font.load().then(()=>{if(host.isConnected&&!done)refresh()}).catch(()=>{});
 host.id='first-name';host.lang=ko?'ko':document.documentElement.lang;
 host.style.cssText='position:fixed;box-shadow:0 0 0 200vmax #06133ab8;z-index:2147483600;overflow:hidden;background:#06133ab8;touch-action:manipulation';
 root.innerHTML=`<style>
*{box-sizing:border-box;font-weight:400;-webkit-tap-highlight-color:transparent}
.stage{position:absolute;transform-origin:top left;width:354px;color:#091445;font:17px FirstNameJua,sans-serif;text-align:center;word-break:keep-all}
button{font:inherit;cursor:pointer;padding:0;color:inherit;touch-action:manipulation}
.panel,.success{border:3px solid #091445;background:white;box-shadow:0 5px #091445,inset 0 -7px #bbe3ff;border-radius:28px}
.buttons{display:flex;align-items:center}
.key{flex:1;border-radius:15px;background:white;box-shadow:0 3px #091445,inset 0 -5px #bcd8fa;padding:0 0 3px}
.key.yellow{background:#ffe125;box-shadow:0 3px #091445,inset 0 -5px #ffaf19}
.key:enabled:active{box-shadow:inset 0 -2px #0002}
.panel{top:114px;height:398px;padding:14px 15px 22px;text-align:center;transition:top .21s ease;animation:pop .23s ease-out}.title{font-size:25px;line-height:38px;margin-bottom:10px}.sky{display:flex;align-items:center;justify-content:flex-end;position:relative;height:100px;background:radial-gradient(ellipse 28% 43% at 0 108%,#dbf6ff 98%,transparent),radial-gradient(ellipse 30% 45% at 100% 117%,#dbf6ff 98%,transparent),linear-gradient(#0060fa,#15cfff);border-radius:18px;padding:12px;overflow:hidden}
.kitty{position:absolute;bottom:-6px;width:94px;left:4px;animation:hello 2.6s infinite ease-in-out;transform-origin:bottom}.star{position:absolute;top:15px;left:11px;font:20px FirstNameJua,sans-serif;color:#ffed38;-webkit-text-stroke:2px #081649;paint-order:stroke fill}.b{top:32px;left:84px;font-size:14px}.speech{width:201px;background:white;position:relative;border-radius:16px;padding:12px 3px 11px;line-height:1.2}.speech:before{content:'';position:absolute;top:36px;left:-7px;border:9px solid transparent;border-bottom-color:white;transform:rotate(-28deg)}.speech strong{display:block;font-size:21px;white-space:nowrap;color:#091445}.speech small{display:block;font-size:15px;color:#40597c;margin-top:6px}
.form{margin-top:15px}.entry{display:flex;align-items:center;gap:4px;border:2px solid #0b1649;border-radius:14px;background:#edf7ff;height:56px;padding:0 7px 0 13px}.entry:focus-within,.focus .entry{border-color:#0362fa;box-shadow:0 0 0 3px #d9f1ff}.entry input{background:transparent;min-width:0;padding:0;outline:none;font:21px FirstNameJua,sans-serif;border:none;color:#091445;caret-color:#095df5}.entry input::placeholder{color:#567195;font-size:18px}.entry button{padding:0;border:none;border-radius:50%;width:36px;height:40px;background:none;color:#425d82;font:19px J}.entry button span{display:inline-block;width:25px;line-height:25px;background:#d1e5fa;border-radius:50%}.status{display:flex;justify-content:space-between;color:#425b83;font:16px/28px FirstNameJua,sans-serif;padding:2px 2px 0}.bad #msg,.bad #count{color:#b52838}.bad .entry{border-color:#d63549;box-shadow:none;background:#fff6f5}.ok #msg{color:#076847}.skip{font-size:16px;line-height:30px;margin:8px 0 10px;color:#425b83}.skip em{color:#075ceb;font-style:normal}.buttons{gap:8px}.key{border:3px solid #081444;position:relative;height:55px;font-size:19px}.key:before{content:'';position:absolute;top:4px;left:5px;border:3px solid white;border-width:3px 0 0 3px;width:9px;height:9px;border-top-left-radius:10px}.key:disabled{background:#dce8f4;box-shadow:inset 0 -5px #b4c9e3,0 2px #091445;color:#536b8c;cursor:default}
@keyframes pop{from{opacity:0;transform:translateY(8px) scale(.97)}to{opacity:1;transform:none}}@keyframes hello{50%{transform:translateY(3px) rotate(-2deg)}}#desc{min-height:44px}footer{font-size:14px}#next:focus-within{scroll-margin-top:8px}body.single #first{display:none}@media(prefers-reduced-motion:reduce){*{transition:none!important;animation:none!important}}
.kitty{bottom:2px;width:84px;left:9px}.star{top:5px;left:9px;font-size:16px}.star.b{top:28px;left:84px;font-size:13px}.success{top:110px;text-align:center;padding-bottom:22px}.success .kitty{width:92px;left:6px}.success .sky{height:124px}.success .speech{padding-left:5px;padding-right:5px}.speech{min-width:0}.speech strong{max-width:100%;overflow:hidden}.speech:before{z-index:0;top:27px;left:-13px;border-right-color:white;border-bottom-color:transparent;transform:none}.screen video{position:absolute;inset:0;width:100%;height:100%}.key:enabled:active{transform:translateY(3px)}.focus .panel{top:77px}

.stage .success,.stage .panel{position:relative;top:0;left:0}
.stage .success{margin:0;padding:15px 15px 22px;border-radius:24px}.success .speech{padding:13px 5px}.success .speech strong{color:#075ce5}.success .speech small{font-size:18px;color:#091445}.saved{margin:13px auto 5px;text-align:center;color:#086d55;font-size:17px}.entry button{font-family:FirstNameJua,sans-serif}
.entry input{flex:1;min-width:0;width:100%;height:48px;touch-action:manipulation}
.entry button{flex:none}
.compact .panel{height:278px;padding-top:9px}
.compact .sky{display:none}
.compact .success .sky{display:flex}
.compact .form{margin-top:11px}
.compact .skip{margin:6px 0}
.title,.skip,.key{overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
.speech small{max-height:39px;overflow:hidden}
:host(:not(:lang(ko))) .speech small{font-size:13px;line-height:1.05}
:host(:not(:lang(ko))) .key{font-size:16px}
:host(:not(:lang(ko))) .title{font-size:20px}
@media(prefers-reduced-motion:reduce){*{animation:none!important;transition:none!important}}
</style>
 <div class="stage" role="dialog" aria-modal="true" aria-labelledby="title">
  <div class="panel">
   <div class="title" id="title"></div>
   <div class="sky"><img class="kitty" alt=""><i class="star">✦</i><i class="star b">✦</i>
    <div class="speech"><strong id="name" dir="auto"></strong><small id="hint"></small></div>
   </div>
   <div class="form"><div class="entry"><input type="text" dir="auto" autocorrect="off" autocomplete="off" autocapitalize="none" spellcheck="false" enterkeyhint="done" aria-describedby="msg count">
    <button id="clear"><span>×</span></button></div>
    <div class="status" aria-live="polite"><span id="msg"></span><span id="count"></span></div>
   </div>
   <div class="skip"></div>
   <div class="buttons"><button class="key" id="skip"></button><button class="key yellow" id="ok" disabled></button></div>
  </div>
 </div>`;
 const field=$('input');
 $('.kitty').src=cat ? 'data:image/png;base64,'+cat : window.catBoot.portrait;
 $('#title').textContent=labels[0];
 $('#hint').textContent=ko?'랭킹과 대전에 표시돼요':labels[1];
 field.placeholder=ko?'닉네임을 입력하세요':labels[2];
 field.setAttribute('aria-label',labels[0]);
 $('#clear').setAttribute('aria-label',ko?'입력 지우기':'Clear');
 $('#skip').textContent=labels[3];$('#ok').textContent=labels[4];
 $('#skip').hidden=mandatory;
 const id=document.createElement('em');id.textContent=auto;
 if(!mandatory)$('.skip').append(ko?'건너뛰면 ':labels[3]+' → ',id,ko?'로 시작해요':'');
 else $('.skip').textContent=ko?'프로필에서 나중에 바꿀 수 있어요':labels[1];
 document.body.append(host);
 document.documentElement.classList.add('play-paused');
 for(const event of ['keydown','keyup','keypress','pointerdown','pointerup','touchstart','touchend','mousedown','mouseup','click'])host.addEventListener(event,e=>e.stopPropagation(),opt);
 for(const target of [window,vv])if(target)for(const ev of ['resize','scroll'])target.addEventListener(ev,schedule,opt);
 navigator.virtualKeyboard?.addEventListener('geometrychange',schedule,opt);
 field.onfocus=schedule;
 field.onblur=()=>setTimeout(()=>{if(host.isConnected)schedule()},180);
 field.addEventListener('compositionstart',()=>{composer=true;refresh()},opt);
 field.addEventListener('compositionend',()=>{composer=false;lastIme=performance.now();refresh()},opt);
 field.oninput=e=>{if(e.isComposing)composer=true;refresh()};
 field.onkeydown=e=>{
  if(e.isComposing||composer||e.keyCode===229)return;
  if(e.key==='Escape'){field.blur();return}
  if(e.key==='Enter'){
   e.preventDefault();
   if(!e.repeat&&performance.now()-lastIme>90)submit(false);
  }
 };
 field.onbeforeinput=e=>{
  if(e.inputType==='insertLineBreak'&&!composer&&!e.isComposing){
   e.preventDefault();if(performance.now()-lastIme>90)submit(false)
  }
 };
 $('#clear').onpointerdown=e=>e.preventDefault();
 $('#clear').onclick=()=>{composer=false;field.value='';field.focus({preventScroll:true});refresh()};
 $('#ok').onclick=()=>submit(false);
 $('#skip').onclick=()=>submit(true);
 fit();refresh();
 return true
 }catch(err){console.error('First name UI',err);close();return false}
}
function welcome(name,skip){
 done=true;
 const sky=$('.sky'), label=document.createElement('div');
 const box=document.createElement('div');
 box.className='success';box.setAttribute('role','status');
 label.className='saved';
 label.textContent=ko?(skip?'✓　자동 이름으로 시작해요':'✓　닉네임을 설정했어요'):labels[6].replace('{name}',name);
 box.append(sky,label);$('.stage').replaceChildren(box);
 $('.stage').removeAttribute('aria-labelledby');
 $('#hint').textContent=ko?'반갑다냥!':'✓';
 fit();text($('#name'),name);
}
function close(){
 events.abort();cancelAnimationFrame(raf);host.remove();
 document.documentElement.classList.remove('play-paused');
 if(font && font!==window.catBoot?.font)document.fonts.delete(font);
 canvas.focus({preventScroll:true});
 delete window.catFirstName;
}
window.catFirstName={open,welcome,close,unlock(){locked=false;refresh()}};
return true
})()

"""

