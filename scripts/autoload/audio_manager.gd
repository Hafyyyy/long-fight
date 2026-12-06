extends Node

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 16

var muted: bool = false
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _last_played: Dictionary = {} # String -> int (msec)
var _clips: Dictionary = {} # String -> AudioStreamWAV
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i: int in range(POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_synthesize_all_clips()
	if SaveManager != null:
		muted = SaveManager.is_muted


func _exit_tree() -> void:
	for p: AudioStreamPlayer in _players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_clips.clear()


func toggle_mute() -> bool:
	muted = not muted
	if SaveManager != null:
		SaveManager.set_muted(muted)
	EventBus.mute_changed.emit(muted)
	return muted


func _can_play(key: String, min_gap_ms: int) -> bool:
	if muted:
		return false
	var now: int = Time.get_ticks_msec()
	var prev: int = int(_last_played.get(key, 0))
	if now - prev < min_gap_ms:
		return false
	_last_played[key] = now
	return true


func _play_clip(clip_name: String, pitch: float = 1.0, vol_db: float = 0.0) -> void:
	if muted or not _clips.has(clip_name):
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	p.stream = _clips[clip_name] as AudioStreamWAV
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.volume_db = vol_db
	p.play()


func play_shoot(weapon_id: String) -> void:
	if not _can_play("shoot_" + weapon_id, 55):
		return
	var jitter: float = _rng.randf_range(0.92, 1.08)
	match weapon_id:
		"shotgun", "shatter_blast", "plasma_ricochet":
			_play_clip("shoot_shotgun", jitter)
		"lightning", "storm_pinball":
			_play_clip("shoot_lightning", jitter)
		"frost":
			_play_clip("shoot_frost", jitter)
		"saw", "volt_saw":
			_play_clip("shoot_saw", jitter)
		"spore_bomb":
			_play_clip("shoot_spore_bomb", jitter)
		_:
			_play_clip("shoot_ricochet", jitter)


func play_bounce() -> void:
	if not _can_play("bounce", 38):
		return
	_play_clip("bounce", _rng.randf_range(0.85, 1.25))


func play_hit(is_crit: bool) -> void:
	var key: String = "crit" if is_crit else "hit"
	if not _can_play(key, 35 if is_crit else 30):
		return
	_play_clip(key, _rng.randf_range(0.9, 1.1))


func play_kill(combo: int = 1) -> void:
	if not _can_play("kill", 42):
		return
	var scale: Array[float] = [1.0, 1.122, 1.26, 1.498, 1.682, 2.0, 2.245, 2.52]
	var idx: int = clampi(int((combo - 1) / 2), 0, scale.size() - 1)
	var jitter: float = _rng.randf_range(0.96, 1.04)
	_play_clip("kill_thump", jitter)
	_play_clip("kill_chime", scale[idx] * jitter)


func play_gate_charge(positive: bool = true) -> void:
	if not _can_play("gate_charge", 38):
		return
	_play_clip("gate_pos" if positive else "gate_neg", 1.0)


func play_overdrive() -> void:
	if not _can_play("overdrive", 300):
		return
	_play_clip("overdrive")


func play_explosion() -> void:
	if not _can_play("explosion", 80):
		return
	_play_clip("explosion", _rng.randf_range(0.94, 1.06))


func play_pickup(pickup_type: String) -> void:
	if not _can_play("pickup_" + pickup_type, 32):
		return
	if pickup_type == "gold":
		_play_clip("pickup_gold")
	elif pickup_type == "heal":
		_play_clip("pickup_heal")
	else:
		_play_clip("pickup_xp", _rng.randf_range(0.92, 1.18))


func play_player_hit() -> void:
	if not _can_play("player_hit", 140):
		return
	_play_clip("player_hit")


func play_dash_telegraph() -> void:
	if not _can_play("dash", 150):
		return
	_play_clip("dash_telegraph")


func play_level_up() -> void:
	if not _can_play("level_up", 200):
		return
	_play_clip("level_up")


func play_fusion() -> void:
	if not _can_play("fusion", 200):
		return
	_play_clip("fusion")


func play_boss_roar() -> void:
	if not _can_play("boss_roar", 400):
		return
	_play_clip("boss_roar")


func play_victory() -> void:
	if not _can_play("victory", 300):
		return
	_play_clip("victory")


func play_room_clear() -> void:
	if not _can_play("room_clear", 400):
		return
	_play_clip("room_clear")


func play_game_over() -> void:
	if not _can_play("game_over", 300):
		return
	_play_clip("game_over")


# =========================================================================
# PROCEDURAL PCM16 WAV SYNTHESIS (1-to-1 with web AudioEngine)
# =========================================================================
func _synthesize_all_clips() -> void:
	_clips["shoot_shotgun"] = _build_wav(0.13, [
		{"kind": "noise", "dur": 0.11, "vol": 0.24, "f0": 1500.0, "delay": 0.0},
		{"kind": "triangle", "f0": 180.0, "f1": 58.0, "dur": 0.10, "vol": 0.24, "delay": 0.0},
	])
	_clips["shoot_lightning"] = _build_wav(0.10, [
		{"kind": "sawtooth", "f0": 880.0, "f1": 240.0, "dur": 0.08, "vol": 0.12, "delay": 0.0},
		{"kind": "square", "f0": 1320.0, "f1": 420.0, "dur": 0.05, "vol": 0.09, "delay": 0.015},
	])
	_clips["shoot_frost"] = _build_wav(0.10, [
		{"kind": "sine", "f0": 960.0, "f1": 1480.0, "dur": 0.07, "vol": 0.13, "delay": 0.0},
		{"kind": "triangle", "f0": 620.0, "f1": 320.0, "dur": 0.08, "vol": 0.10, "delay": 0.0},
	])
	_clips["shoot_saw"] = _build_wav(0.11, [
		{"kind": "sawtooth", "f0": 260.0, "f1": 170.0, "dur": 0.09, "vol": 0.15, "delay": 0.0},
	])
	_clips["shoot_ricochet"] = _build_wav(0.09, [
		{"kind": "triangle", "f0": 540.0, "f1": 210.0, "dur": 0.07, "vol": 0.16, "delay": 0.0},
	])
	_clips["shoot_spore_bomb"] = _build_wav(0.14, [
		{"kind": "sine", "f0": 260.0, "f1": 88.0, "dur": 0.11, "vol": 0.24, "delay": 0.0},
		{"kind": "noise", "dur": 0.06, "vol": 0.12, "f0": 900.0, "delay": 0.01},
	])
	_clips["bounce"] = _build_wav(0.06, [
		{"kind": "sine", "f0": 780.0, "f1": 1000.0, "dur": 0.045, "vol": 0.12, "delay": 0.0},
	])
	_clips["hit"] = _build_wav(0.07, [
		{"kind": "triangle", "f0": 190.0, "f1": 85.0, "dur": 0.05, "vol": 0.14, "delay": 0.0},
	])
	_clips["crit"] = _build_wav(0.10, [
		{"kind": "square", "f0": 720.0, "f1": 1180.0, "dur": 0.06, "vol": 0.14, "delay": 0.0},
		{"kind": "triangle", "f0": 220.0, "f1": 90.0, "dur": 0.08, "vol": 0.20, "delay": 0.0},
	])
	_clips["kill_thump"] = _build_wav(0.10, [
		{"kind": "sawtooth", "f0": 240.0, "f1": 72.0, "dur": 0.08, "vol": 0.14, "delay": 0.0},
		{"kind": "noise", "dur": 0.05, "vol": 0.11, "f0": 1200.0, "delay": 0.0},
	])
	_clips["kill_chime"] = _build_wav(0.08, [
		{"kind": "triangle", "f0": 392.0, "f1": 466.0, "dur": 0.065, "vol": 0.13, "delay": 0.0},
	])
	_clips["gate_pos"] = _build_wav(0.07, [
		{"kind": "triangle", "f0": 660.0, "f1": 910.0, "dur": 0.055, "vol": 0.15, "delay": 0.0},
	])
	_clips["gate_neg"] = _build_wav(0.07, [
		{"kind": "triangle", "f0": 380.0, "f1": 524.0, "dur": 0.055, "vol": 0.15, "delay": 0.0},
	])
	_clips["overdrive"] = _build_wav(0.42, [
		{"kind": "sawtooth", "f0": 220.0, "f1": 880.0, "dur": 0.28, "vol": 0.18, "delay": 0.0},
		{"kind": "triangle", "f0": 523.25, "f1": 549.4, "dur": 0.18, "vol": 0.15, "delay": 0.0},
		{"kind": "triangle", "f0": 659.25, "f1": 692.2, "dur": 0.18, "vol": 0.15, "delay": 0.04},
		{"kind": "triangle", "f0": 783.99, "f1": 823.2, "dur": 0.18, "vol": 0.15, "delay": 0.08},
		{"kind": "triangle", "f0": 1046.5, "f1": 1098.8, "dur": 0.18, "vol": 0.15, "delay": 0.12},
		{"kind": "triangle", "f0": 1318.5, "f1": 1384.4, "dur": 0.18, "vol": 0.15, "delay": 0.16},
	])
	_clips["explosion"] = _build_wav(0.35, [
		{"kind": "noise", "dur": 0.32, "vol": 0.36, "f0": 1400.0, "delay": 0.0},
		{"kind": "sine", "f0": 135.0, "f1": 34.0, "dur": 0.28, "vol": 0.34, "delay": 0.0},
		{"kind": "sawtooth", "f0": 90.0, "f1": 28.0, "dur": 0.22, "vol": 0.20, "delay": 0.0},
	])
	_clips["pickup_gold"] = _build_wav(0.12, [
		{"kind": "sine", "f0": 1046.0, "f1": 1568.0, "dur": 0.08, "vol": 0.13, "delay": 0.0},
		{"kind": "sine", "f0": 1318.0, "f1": 1760.0, "dur": 0.07, "vol": 0.10, "delay": 0.03},
	])
	_clips["pickup_heal"] = _build_wav(0.22, [
		{"kind": "sine", "f0": 440.0, "f1": 660.0, "dur": 0.12, "vol": 0.16, "delay": 0.0},
		{"kind": "sine", "f0": 660.0, "f1": 880.0, "dur": 0.14, "vol": 0.14, "delay": 0.06},
	])
	_clips["pickup_xp"] = _build_wav(0.07, [
		{"kind": "sine", "f0": 720.0, "f1": 900.0, "dur": 0.055, "vol": 0.11, "delay": 0.0},
	])
	_clips["player_hit"] = _build_wav(0.21, [
		{"kind": "noise", "dur": 0.18, "vol": 0.30, "f0": 800.0, "delay": 0.0},
		{"kind": "sawtooth", "f0": 160.0, "f1": 48.0, "dur": 0.18, "vol": 0.28, "delay": 0.0},
	])
	_clips["dash_telegraph"] = _build_wav(0.24, [
		{"kind": "sawtooth", "f0": 260.0, "f1": 560.0, "dur": 0.22, "vol": 0.12, "delay": 0.0},
	])
	_clips["level_up"] = _build_wav(0.36, [
		{"kind": "triangle", "f0": 523.25, "f1": 533.7, "dur": 0.14, "vol": 0.18, "delay": 0.0},
		{"kind": "triangle", "f0": 659.25, "f1": 672.4, "dur": 0.14, "vol": 0.18, "delay": 0.06},
		{"kind": "triangle", "f0": 783.99, "f1": 799.6, "dur": 0.14, "vol": 0.18, "delay": 0.12},
		{"kind": "triangle", "f0": 1046.5, "f1": 1067.4, "dur": 0.14, "vol": 0.18, "delay": 0.18},
	])
	_clips["fusion"] = _build_wav(0.65, [
		{"kind": "sawtooth", "f0": 220.0, "f1": 880.0, "dur": 0.35, "vol": 0.18, "delay": 0.0},
		{"kind": "triangle", "f0": 523.25, "f1": 523.25, "dur": 0.32, "vol": 0.15, "delay": 0.12},
		{"kind": "triangle", "f0": 659.25, "f1": 659.25, "dur": 0.32, "vol": 0.15, "delay": 0.165},
		{"kind": "triangle", "f0": 783.99, "f1": 783.99, "dur": 0.32, "vol": 0.15, "delay": 0.21},
		{"kind": "triangle", "f0": 1046.5, "f1": 1046.5, "dur": 0.32, "vol": 0.15, "delay": 0.255},
		{"kind": "triangle", "f0": 1318.5, "f1": 1318.5, "dur": 0.32, "vol": 0.15, "delay": 0.30},
	])
	_clips["boss_roar"] = _build_wav(0.60, [
		{"kind": "sawtooth", "f0": 110.0, "f1": 46.0, "dur": 0.55, "vol": 0.28, "delay": 0.0},
		{"kind": "square", "f0": 82.0, "f1": 38.0, "dur": 0.50, "vol": 0.18, "delay": 0.05},
		{"kind": "noise", "dur": 0.40, "vol": 0.22, "f0": 650.0, "delay": 0.05},
	])
	_clips["victory"] = _build_wav(0.68, [
		{"kind": "triangle", "f0": 523.25, "f1": 523.25, "dur": 0.26, "vol": 0.18, "delay": 0.0},
		{"kind": "triangle", "f0": 659.25, "f1": 659.25, "dur": 0.26, "vol": 0.18, "delay": 0.09},
		{"kind": "triangle", "f0": 783.99, "f1": 783.99, "dur": 0.26, "vol": 0.18, "delay": 0.18},
		{"kind": "triangle", "f0": 1046.5, "f1": 1046.5, "dur": 0.26, "vol": 0.18, "delay": 0.27},
		{"kind": "triangle", "f0": 1318.5, "f1": 1318.5, "dur": 0.26, "vol": 0.18, "delay": 0.36},
	])
	_clips["room_clear"] = _build_wav(0.50, [
		{"kind": "sine", "f0": 440.0, "f1": 446.6, "dur": 0.22, "vol": 0.16, "delay": 0.0},
		{"kind": "sine", "f0": 554.37, "f1": 562.7, "dur": 0.22, "vol": 0.16, "delay": 0.065},
		{"kind": "sine", "f0": 659.25, "f1": 669.1, "dur": 0.22, "vol": 0.16, "delay": 0.13},
		{"kind": "sine", "f0": 880.0, "f1": 893.2, "dur": 0.22, "vol": 0.16, "delay": 0.195},
	])
	_clips["game_over"] = _build_wav(0.62, [
		{"kind": "sawtooth", "f0": 392.0, "f1": 368.5, "dur": 0.24, "vol": 0.16, "delay": 0.0},
		{"kind": "sawtooth", "f0": 349.23, "f1": 328.3, "dur": 0.24, "vol": 0.16, "delay": 0.11},
		{"kind": "sawtooth", "f0": 311.13, "f1": 292.5, "dur": 0.24, "vol": 0.16, "delay": 0.22},
		{"kind": "sawtooth", "f0": 261.63, "f1": 245.9, "dur": 0.24, "vol": 0.16, "delay": 0.33},
	])


func _build_wav(total_sec: float, layers: Array[Dictionary]) -> AudioStreamWAV:
	var n: int = maxi(1, int(total_sec * SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	buf.fill(0.0)

	var noise_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	noise_rng.seed = 98765

	for layer: Dictionary in layers:
		var kind: String = String(layer["kind"])
		var dur: float = float(layer["dur"])
		var vol: float = float(layer["vol"])
		var delay: float = float(layer.get("delay", 0.0))
		var start_idx: int = clampi(int(delay * SAMPLE_RATE), 0, n - 1)
		var count: int = mini(int(dur * SAMPLE_RATE), n - start_idx)
		if count <= 0:
			continue

		if kind == "noise":
			var f0: float = float(layer.get("f0", 1200.0))
			var lp: float = 0.0
			for i: int in range(count):
				var t: float = float(i) / float(count)
				var env: float = pow(0.005, t)
				var cutoff: float = f0 * pow(120.0 / maxf(f0, 121.0), t)
				var alpha: float = clampf(TAU * cutoff / float(SAMPLE_RATE), 0.01, 0.95)
				var raw: float = noise_rng.randf_range(-1.0, 1.0)
				lp += alpha * (raw - lp)
				buf[start_idx + i] += lp * env * vol
		else:
			var f0: float = float(layer["f0"])
			var f1: float = float(layer["f1"])
			var phase: float = 0.0
			for i: int in range(count):
				var t: float = float(i) / float(count)
				var env: float = pow(0.004, t)
				var freq: float = f0 * pow(maxf(20.0, f1) / maxf(20.0, f0), t)
				phase = fmod(phase + freq / float(SAMPLE_RATE), 1.0)
				var sample: float = 0.0
				if kind == "sine":
					sample = sin(phase * TAU)
				elif kind == "triangle":
					sample = 4.0 * absf(phase - 0.5) - 1.0
				elif kind == "square":
					sample = 1.0 if phase < 0.5 else -1.0
				else: # sawtooth
					sample = 2.0 * phase - 1.0
				buf[start_idx + i] += sample * env * vol

	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var v: int = clampi(int(clampf(buf[i], -1.0, 1.0) * 32767.0), -32768, 32767)
		pcm.encode_s16(i * 2, v)

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav
