# CrazyGames 웹 엔진(내보내기 템플릿) 직접 빌드 설정 — docs/systems/crazygames.md 11절.
# Godot 4.6.3-stable 소스 + Emscripten 4.0.20 (공식 4.6.3 웹 템플릿과 같은 판). build_web.ps1 이 쓴다.
platform = "web"
target = "template_release"   # profile 의 target 은 무시된다 — build_web.ps1 이 명령줄로 준다
threads = "no"            # CrazyGames 는 SharedArrayBuffer 헤더가 없다 — 공식 nothreads 와 같게
optimize = "size"
lto = "full"
disable_3d = "yes"        # 3D 노드·렌더 경로 없음 (게임은 2D 만)
# deprecated 는 켜 둔다 — 끄면 Image.create 등 옛 API 가 사라져 settings_panel.gd 가 깨진다(2026-12-21 확인)
dlink_enabled = "no"      # GDExtension 안 씀
javascript_eval = "yes"   # JavaScriptBridge (CrazyGames SDK 부름) — 남긴다

# 모듈은 기본으로 다 끄고 게임이 쓰는 것만 켠다.
modules_enabled_by_default = "no"
module_gdscript_enabled = "yes"
module_text_server_adv_enabled = "yes"   # 13개 언어 줄바꿈·복합 문자 — fallback 으로 바꾸지 않는다
module_freetype_enabled = "yes"
module_svg_enabled = "yes"               # 기본 테마 아이콘(체크·스크롤 등)을 실행 중 SVG 로 그린다
module_ogg_enabled = "yes"
module_vorbis_enabled = "yes"            # 배경음악·효과음 .ogg
module_webp_enabled = "yes"              # 손실 WebP 그림(PortableCompressedTexture2D)
module_webrtc_enabled = "yes"            # 멀티(대전·협동·음성)
module_websocket_enabled = "yes"         # 매칭 신호
module_regex_enabled = "yes"             # mobile/mail/mail_box.gd
module_mbedtls_enabled = "yes"           # Crypto.generate_random_bytes (cloud.gd)
module_godot_physics_2d_enabled = "yes"  # 2D 물리 서버 (노드는 안 써도 서버는 있어야 한다)
# 뺀 것: theora(CrazyGames 판에 영상 없음 — 영상 코드는 파일이 없으면 건너뛴다), mp3, jpg(그림은 내보낼 때 ctex/WebP),
#   multiplayer(SceneMultiplayer — WebRTCMultiplayerPeer 를 put_packet 으로 직접 쓴다), msdfgen(MSDF 글꼴 안 씀),
#   3D·네비게이션·gltf·csg·gridmap·openxr·webxr·jolt·noise·enet·upnp·zip·jsonrpc·interactive_music·camera 등
