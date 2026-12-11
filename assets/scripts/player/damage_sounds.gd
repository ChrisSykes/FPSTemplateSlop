class_name DamageSounds extends Node

@export var health_component : HealthComponent   # empty = sibling named "HealthComponent"
@export var enabled : bool = true
@export var bus : StringName = &"Master"

@export_group("Impact (your 30 sounds)")
@export var impact_sounds : Array[AudioStream] = []
@export_range(1, 4) var impact_layers : int = 2
@export var impact_volume_db : float = -4.0

@export_group("Heavy hit (extra layer)")
@export var heavy_sounds : Array[AudioStream] = []
@export_range(0.0, 1.0) var heavy_threshold : float = 0.25   # fraction of max HP lost in one hit
@export var heavy_volume_db : float = 0.0

@export_group("Pain voice")
@export var pain_sounds : Array[AudioStream] = []
@export_range(0.0, 1.0) var pain_chance : float = 0.7
@export var pain_cooldown : float = 0.6
@export_range(0.0, 1.0) var pain_min_damage_ratio : float = 0.05

@export_group("Variation")
@export var pitch_variation : float = 0.08
@export var weakest_hit_volume_db : float = -10.0   # how much quieter the lightest hits are

const POOL_SIZE := 8

var _pool : Array[AudioStreamPlayer] = []
var _pool_index : int = 0
var _recent : Dictionary = {}          # group name -> recently used indices
var _last_pain_ms : int = -100000


func _ready() -> void:
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = bus
		add_child(p)
		_pool.append(p)

	if health_component == null:
		health_component = get_parent().get_node_or_null("HealthComponent")
	if health_component:
		health_component.damage_taken.connect(_on_damage_taken)
	else:
		push_warning("DamageSounds: no HealthComponent found")


func _on_damage_taken(amount: float, _source: Node3D) -> void:
	if not enabled or amount <= 0.0 or health_component == null:
		return

	var ratio := clampf(amount / maxf(health_component.max_health, 1.0), 0.0, 1.0)
	var strength := clampf(ratio * 4.0, 0.0, 1.0)                 # 0 = tiny hit, 1 = big hit
	var loudness := lerpf(weakest_hit_volume_db, 0.0, strength)

	# 1) impact layers: weak hits get 1, strong hits up to impact_layers
	var layers := clampi(1 + int(ratio / 0.1), 1, impact_layers)
	for i in layers:
		_play_layer(impact_sounds, "impact", impact_volume_db + loudness, 1.0, i * randf_range(0.0, 0.03))

	# 2) heavy hit: extra low-pitched thump
	if ratio >= heavy_threshold:
		_play_layer(heavy_sounds, "heavy", heavy_volume_db, 0.9, 0.0)

	# 3) pain voice, rate limited
	var now := Time.get_ticks_msec()
	if ratio >= pain_min_damage_ratio and randf() < pain_chance \
			and now - _last_pain_ms >= int(pain_cooldown * 1000.0):
		_last_pain_ms = now
		_play_layer(pain_sounds, "pain", 0.0, 1.0, 0.05)


func _play_layer(sounds: Array[AudioStream], group: String, volume_db: float,
		base_pitch: float, delay: float) -> void:
	if sounds.is_empty():
		return
	var stream := _pick(sounds, group)
	if stream == null:
		return
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
		if not is_inside_tree():
			return

	var p := _pool[_pool_index]
	_pool_index = (_pool_index + 1) % _pool.size()   # round robin: steals the oldest if all busy
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = base_pitch * randf_range(1.0 - pitch_variation, 1.0 + pitch_variation)
	p.play()


## Random pick that avoids the last few sounds of the same group.
func _pick(sounds: Array[AudioStream], group: String) -> AudioStream:
	var recent : Array = _recent.get(group, [])
	var history := mini(3, sounds.size() - 1)
	var idx := randi() % sounds.size()
	var tries := 0
	while recent.has(idx) and tries < 10:
		idx = randi() % sounds.size()
		tries += 1
	recent.append(idx)
	while recent.size() > history:
		recent.pop_front()
	_recent[group] = recent
	return sounds[idx]
