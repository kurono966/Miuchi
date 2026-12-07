extends Node

class_name AudioManager

# ----------------------------------------------------------------
# プロシージャル効果音ジェネレーター（外部音声ファイル不要）
# AudioStreamGenerator で合成音をリアルタイム生成し再生する。
# ----------------------------------------------------------------

const SAMPLE_RATE := 44100

var players: Array[AudioStreamGeneratorPlayer] = []
var next_player_idx := 0
const PLAYER_POOL_SIZE := 8

func _ready() -> void:
	for i in range(PLAYER_POOL_SIZE):
		var p := AudioStreamGeneratorPlayer.new()
		var stream := AudioStreamGenerator.new()
		stream.mix_rate = SAMPLE_RATE
		p.stream = stream
		add_child(p)
		players.append(p)

# --- 内部: 合成ストリーム生成 -----------------------------------
func _make_stream(freq: float, duration: float, volume: float, wave_type: int,
                  attack: float = 0.01, release: float = 0.1) -> AudioStreamGenerator:
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = SAMPLE_RATE
	var frames := int(SAMPLE_RATE * duration)
	var data := PackedFloat32Array()
	data.resize(frames * 2)  # stereo interleaved

	for i in range(frames):
		var t := float(i) / SAMPLE_RATE
		var sample := 0.0
		match wave_type:
			0:  # sine
				sample = sin(t * freq * TAU)
			1:  # square
				sample = 1.0 if sin(t * freq * TAU) >= 0 else -1.0
			2:  # saw
				sample = 2.0 * fposmod(t * freq, 1.0) - 1.0
			3:  # noise
				sample = randf_range(-1.0, 1.0)
			_:
				sample = sin(t * freq * TAU)

		# エンベロープ（アタック/リリース）でプチノイズを抑制
		var env := 1.0
		if i < int(SAMPLE_RATE * attack):
			env = float(i) / float(maxi(1, int(SAMPLE_RATE * attack)))
		elif i > frames - int(SAMPLE_RATE * release):
			env = 1.0 - float(i - (frames - int(SAMPLE_RATE * release))) / float(maxi(1, int(SAMPLE_RATE * release)))

		sample *= env * volume
		data[i * 2] = sample
		data[i * 2 + 1] = sample

	stream.lock()
	stream.set_data(data)
	stream.unlock()
	return stream

# --- 内部: 空いているプレイヤーで再生 ----------------------------
func _play(stream: AudioStreamGenerator) -> void:
	var player: AudioStreamGeneratorPlayer = null
	for i in range(PLAYER_POOL_SIZE):
		var p := players[(next_player_idx + i) % PLAYER_POOL_SIZE]
		if not p.is_playing():
			player = p
			next_player_idx = (next_player_idx + i + 1) % PLAYER_POOL_SIZE
			break
	if player == null:
		player = players[0]
		next_player_idx = (next_player_idx + 1) % PLAYER_POOL_SIZE
	player.stream = stream
	player.play()

# ================================================================
# 公開 API: 効果音
# ================================================================

# 汎用UIクリック（軽いチック）
func play_click() -> void:
	_play(_make_stream(900, 0.05, 0.12, 0, 0.01, 0.03))

# マップ領地選択
func play_map_select() -> void:
	_play(_make_stream(700, 0.08, 0.18, 0, 0.01, 0.05))

# ズーム
func play_zoom() -> void:
	_play(_make_stream(1100, 0.06, 0.1, 0, 0.005, 0.03))

# ランダムイベント発生
func play_event() -> void:
	_play(_make_stream(523, 0.35, 0.22, 0, 0.02, 0.15))

# 継承・任命など「決定」系
func play_decide() -> void:
	_play(_make_stream(660, 0.12, 0.18, 0, 0.01, 0.06))

# 国庫増減（コイン音）
func play_coin() -> void:
	_play(_make_stream(1600, 0.08, 0.12, 0, 0.005, 0.04))

# エラー・不可
func play_error() -> void:
	_play(_make_stream(120, 0.35, 0.25, 3, 0.02, 0.2))

# 宣戦・侵攻開始（戦鼓）
func play_battle_start() -> void:
	_play(_make_stream(80, 0.4, 0.3, 3, 0.02, 0.25))

# 戦闘勝利・占領成功
func play_battle_win() -> void:
	_play(_make_stream(523, 0.15, 0.2, 0, 0.01, 0.08))
	# 短く遅らせて和音風に
	call_deferred("_play_chord_up", [660, 784])

func _play_chord_up(f1: float, f2: float) -> void:
	_play(_make_stream(f1, 0.2, 0.18, 0, 0.01, 0.1))
	_play(_make_stream(f2, 0.25, 0.16, 0, 0.01, 0.12))

# 戦闘敗北・撃退
func play_battle_loss() -> void:
	_play(_make_stream(220, 0.5, 0.25, 0, 0.02, 0.3))

# 年齢進行 / 年経過
func play_year_pass() -> void:
	_play(_make_stream(880, 0.5, 0.18, 0, 0.02, 0.25))

# UIオプション選択変更
func play_select_change() -> void:
	_play(_make_stream(1200, 0.04, 0.1, 0, 0.005, 0.02))

# ウィンドウオープン
func play_window_open() -> void:
	_play(_make_stream(700, 0.1, 0.15, 0, 0.01, 0.06))

# ウィンドウクローズ
func play_window_close() -> void:
	_play(_make_stream(550, 0.1, 0.15, 0, 0.01, 0.06))

# セーブ
func play_save() -> void:
	_play(_make_stream(1000, 0.12, 0.15, 0, 0.01, 0.06))

# ロード
func play_load() -> void:
	_play(_make_stream(1000, 0.08, 0.15, 0, 0.01, 0.05))
	_play(_make_stream(1250, 0.12, 0.12, 0, 0.01, 0.06))
