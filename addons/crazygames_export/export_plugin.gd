@tool
extends EditorExportPlugin
## CrazyGames 웹 빌드만 줄인다 (docs/systems/crazygames.md 9절) — 피처 태그 `crazygames` 가 있는 프리셋에서만 돈다.
##   글꼴: NotoSansKR-Regular.otf → tools/crazygames/fonts/kr.otf(서브셋) + 폴백 latin·tc·sc (make_fonts.py)
##   그림: 모든 2D 그림 → 손실 WebP(QUALITY) — 원본·앱 빌드의 그림은 그대로
##   소리: 배경음악 → tools/crazygames/audio/*.ogg (64 kbps 로 다시 압축)
##   ICU: 엔진이 늘 넣는 icudt_godot.dat 대신 단어 사전을 뺀 tools/crazygames/icudt_godot.dat (make_icu.py) —
##        엔진은 res://icudt_godot.dat 가 있으면 그것을 넣으므로, 내보내는 동안만 그 자리에 두고 끝나면 지운다

const DIR := "res://tools/crazygames/"
const QUALITY := 0.7
const KR_FONT := "res://shared/assets/fonts/NotoSansKR-Regular.otf"
const BGM := {
	"res://shared/assets/audio/bgm/game.ogg": "audio/game.ogg",
	"res://shared/assets/audio/bgm/title.ogg": "audio/title.ogg",
}

const ICU_SRC := "res://tools/crazygames/icudt_godot.dat"
const ICU_DST := "res://icudt_godot.dat"

var _on := false


func _get_name() -> String:
	return "CrazyGamesExport"


func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	_on = features.has("crazygames")
	_drop_icu()  # 지난번 내보내기가 중간에 멈춰 남았으면 다른 빌드에 들어가지 않게 먼저 지운다
	if _on:
		var d := DirAccess.copy_absolute(ProjectSettings.globalize_path(ICU_SRC), ProjectSettings.globalize_path(ICU_DST))
		if d != OK:
			push_error("CrazyGamesExport: ICU 데이터 복사 실패 %d — make_icu.py" % d)


func _export_end() -> void:
	_drop_icu()
	_on = false


func _begin_customize_resources(_platform: EditorExportPlatform, features: PackedStringArray) -> bool:
	return features.has("crazygames")


func _get_customization_configuration_hash() -> int:
	return hash([QUALITY, 4])


func _customize_resource(res: Resource, path: String) -> Resource:
	if path == "":
		return null
	if res is CompressedTexture2D:
		return _texture(res as CompressedTexture2D)
	if path == KR_FONT and res is FontFile:
		return _font(res as FontFile)
	if BGM.has(path) and res is AudioStreamOggVorbis:
		return _bgm(res as AudioStreamOggVorbis, BGM[path])
	return null


func _texture(t: CompressedTexture2D) -> Resource:
	var img := t.get_image()
	if img == null or img.is_empty():
		return null
	if img.is_compressed():
		img.decompress()
	if img.has_mipmaps():
		img.clear_mipmaps()
	var out := PortableCompressedTexture2D.new()
	out.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, QUALITY)
	return out


func _file_font(file: String, like: FontFile) -> FontFile:
	var f := FontFile.new()
	f.data = FileAccess.get_file_as_bytes(DIR + file)
	for p in ["antialiasing", "generate_mipmaps", "disable_embedded_bitmaps", "multichannel_signed_distance_field",
			"msdf_pixel_range", "msdf_size", "allow_system_fallback", "force_autohinter", "hinting",
			"subpixel_positioning", "keep_rounding_remainders", "oversampling"]:
		f.set(p, like.get(p))
	return f


func _font(src: FontFile) -> Resource:
	var f := _file_font("fonts/kr.otf", src)
	if f.data.is_empty():
		push_error("CrazyGamesExport: tools/crazygames/fonts/kr.otf 가 없다 — make_fonts.py")
		return null
	var fb: Array[Font] = [_file_font("fonts/latin.ttf", src), _file_font("fonts/tc.ttf", src), _file_font("fonts/sc.ttf", src)]
	f.fallbacks = fb
	return f


func _bgm(src: AudioStreamOggVorbis, file: String) -> Resource:
	var s := AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(DIR + file))
	if s == null:
		return null
	s.loop = src.loop
	s.loop_offset = src.loop_offset
	s.bpm = src.bpm
	s.beat_count = src.beat_count
	s.bar_beats = src.bar_beats
	return s


func _drop_icu() -> void:
	var dst := ProjectSettings.globalize_path(ICU_DST)
	if FileAccess.file_exists(ICU_DST) and FileAccess.get_file_as_bytes(ICU_DST) == FileAccess.get_file_as_bytes(ICU_SRC):
		DirAccess.remove_absolute(dst)
