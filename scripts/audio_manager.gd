extends Node

# ----------------------------------------------------------------
# プロシージャル効果音ジェネレーター（外部音声ファイル不要）
# AudioStreamGenerator + AudioStreamGeneratorPlayback.push_frame()
# で合成音をリアルタイム生成し再生する（Godot 4.x 対応）。
# ----------------------------------------------------------------

const SAMPLE_RATE := 44100
const PLAYER_POOL_SIZE := 8

class SoundVoice:
	var player: AudioStreamPlayer
	var playback: AudioStreamGeneratorPlayback
	var freq: float = 0.0
	var duration: float = 0.0
	var volume: float = 0.0
	var wave_type: int = 0
	var attack: float = 0.01
	var release: float = 0.1
	var phase: float = 0.0
	var frames_done: int = 0
	var total_frames: int = 0
	var active: bool = false

var voices: Array[SoundVoice] = []

func _ready() -> void:
	for i in range(PLAYER_POOL_SIZE):
		var voice := SoundVoice.new()
		voice.player = AudioStreamPlayer.new()
		var stream := AudioStreamGenerator.new()
		stream.mix_rate = SAMPLE_RATE
		voice.player.stream = stream
		add_child(voice.player)
		voice.playback = voice.player.get_stream_playback()
		voices.append(voice)

func _process(_delta: float) -> void:
	for voice in voices:
		if not voice.active or voice.playback == null:
			continue
		if not voice.player.is_playing():
			voice.active = false
			continue
		var available := voice.playback.get_frames_available()
		while available > 0 and voice.frames_done < voice.total_frames:
			var t := float(voice.frames_done) / SAMPLE_RATE
			var sample := 0.0
			match voice.wave_type:
				0:  # sine
					sample = sin(t * voice.freq * TAU)
				1:  # square
					sample = 1.0 if sin(t * voice.freq * TAU) >= 0 else -1.0
				2:  # saw
					sample = 2.0 * fposmod(t * voice.freq, 1.0) - 1.0
				3:  # noise
					sample = randf_range(-1.0, 1.0)
				_:
					sample = sin(t * voice.freq * TAU)

			# エンベロープ（アタック/リリース）
			var env := 1.0
			var attack_frames := int(SAMPLE_RATE * voice.attack)
			var release_frames := int(SAMPLE_RATE * voice.release)
			if voice.frames_done < attack_frames:
				env = float(voice.frames_done) / float(maxi(1, attack_frames))
			elif voice.frames_done > voice.total_frames - release_frames:
				env = 1.0 - float(voice.frames_done - (voice.total_frames - release_frames)) / float(maxi(1, release_frames))

			sample *= env * voice.volume
			voice.playback.push_frame(Vector2(sample, sample))
			voice.frames_done += 1
			available -= 1

		if voice.frames_done >= voice.total_frames:
			voice.active = false

var next_voice_idx := 0

# --- 内部: 空いているボイスで再生開始 ----------------------------
func _start_voice(freq: float, duration: float, volume: float, wave_type: int,
				  attack: float = 0.01, release: float = 0.1) -> void:
	var target: SoundVoice = null
	for i in range(PLAYER_POOL_SIZE):
		var v := voices[(next_voice_idx + i) % PLAYER_POOL_SIZE]
		if not v.active:
			target = v
			next_voice_idx = (next_voice_idx + i + 1) % PLAYER_POOL_SIZE
			break
	if target == null:
		target = voices[0]
		next_voice_idx = (next_voice_idx + 1) % PLAYER_POOL_SIZE

	target.freq = freq
	target.duration = duration
	target.volume = volume
	target.wave_type = wave_type
	target.attack = attack
	target.release = release
	target.phase = 0.0
	target.frames_done = 0
	target.total_frames = int(SAMPLE_RATE * duration)
	target.active = true
	target.player.play()
	target.playback = target.player.get_stream_playback()

# ================================================================
# 公開 API: 効果音
# ================================================================

# 汎用UIクリック（軽いチック）
func play_click() -> void:
	_start_voice(900, 0.05, 0.12, 0, 0.01, 0.03)

# マップ領地選択
func play_map_select() -> void:
	_start_voice(700, 0.08, 0.18, 0, 0.01, 0.05)

# ズーム
func play_zoom() -> void:
	_start_voice(1100, 0.06, 0.1, 0, 0.005, 0.03)

# ランダムイベント発生
func play_event() -> void:
	_start_voice(523, 0.35, 0.22, 0, 0.02, 0.15)

# 継承・任命など「決定」系
func play_decide() -> void:
	_start_voice(660, 0.12, 0.18, 0, 0.01, 0.06)

# 国庫増減（コイン音）
func play_coin() -> void:
	_start_voice(1600, 0.08, 0.12, 0, 0.005, 0.04)

# エラー・不可
func play_error() -> void:
	_start_voice(120, 0.35, 0.25, 3, 0.02, 0.2)

# 宣戦・侵攻開始（戦鼓）
func play_battle_start() -> void:
	_start_voice(80, 0.4, 0.3, 3, 0.02, 0.25)

# 戦闘勝利・占領成功
func play_battle_win() -> void:
	_start_voice(523, 0.15, 0.2, 0, 0.01, 0.08)
	# 短く遅らせて和音風に
	call_deferred("_play_chord_up", [660, 784])

func _play_chord_up(f1: float, f2: float) -> void:
	_start_voice(f1, 0.2, 0.18, 0, 0.01, 0.1)
	_start_voice(f2, 0.25, 0.16, 0, 0.01, 0.12)

# 戦闘敗北・撃退
func play_battle_loss() -> void:
	_start_voice(220, 0.5, 0.25, 0, 0.02, 0.3)

# 年齢進行 / 年経過
func play_year_pass() -> void:
	_start_voice(880, 0.5, 0.18, 0, 0.02, 0.25)

# UIオプション選択変更
func play_select_change() -> void:
	_start_voice(1200, 0.04, 0.1, 0, 0.005, 0.02)

# ウィンドウオープン
func play_window_open() -> void:
	_start_voice(700, 0.1, 0.15, 0, 0.01, 0.06)

# ウィンドウクローズ
func play_window_close() -> void:
	_start_voice(550, 0.1, 0.15, 0, 0.01, 0.06)

# セーブ
func play_save() -> void:
	_start_voice(1000, 0.12, 0.15, 0, 0.01, 0.06)

# ロード
func play_load() -> void:
	_start_voice(1000, 0.08, 0.15, 0, 0.01, 0.05)
	_start_voice(1250, 0.12, 0.12, 0, 0.01, 0.06)
