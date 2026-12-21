# CrazyGames 웹 엔진(내보내기 템플릿) 직접 빌드 — docs/systems/crazygames.md 11절.
#   powershell -File tools/crazygames/engine/build_web.ps1
# 필요한 것 (저장소 밖, 2026-12-21 원더 PC):
#   E:\GodotBuild\godot  — github.com/godotengine/godot 의 4.6.3-stable (편집기와 같은 판이어야 한다)
#   E:\GodotBuild\emsdk  — github.com/emscripten-core/emsdk, `emsdk install 4.0.20` · `emsdk activate 4.0.20`
#   scons                — pip install scons
# 결과: tools/crazygames/engine/web_nothreads_release.zip (git 제외). export_presets.cfg 의 CrazyGames 프리셋이 이것을 쓴다.
param(
	[string]$Godot = "E:\GodotBuild\godot",
	[string]$Emsdk = "E:\GodotBuild\emsdk",
	[int]$Jobs = 12
)
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$prof = Join-Path $here "custom.py"
$out = Join-Path $here "web_nothreads_release.zip"

$py = (Get-Command python).Source   # emsdk_env 가 자기 python 을 PATH 앞에 넣으므로 scons 가 깔린 python 을 먼저 잡아 둔다
& cmd /c "`"$Emsdk\emsdk_env.bat`" >nul && set PYTHONUTF8=1&& cd /d `"$Godot`" && `"$py`" -m SCons profile=`"$prof`" platform=web target=template_release -j$Jobs"
if ($LASTEXITCODE -ne 0) { throw "scons failed ($LASTEXITCODE)" }
$zip = Join-Path $Godot "bin\godot.web.template_release.wasm32.nothreads.zip"
Copy-Item $zip $out -Force
Write-Host "OK $out $((Get-Item $out).Length) B"
