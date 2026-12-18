extends Node
## Combat state for the two optional main-gun fits, independent of standard growth.
const ROUND = preload("res://scripts/combat/trial_projectile.gd")
var trial: Node3D
var config: Dictionary
var shell: Node3D
var beam: MeshInstance3D
var auto_target: Node3D
var automatic := false
var held := false
var until_tick := 0.0
var channel_left := 0.0

func variant() -> String:
	var id = trial.progression.get("main_variant")
	return str(id) if config.has(id) else "standard"

func interval(manual: bool) -> float:
	var cfg: Dictionary = config[variant()]
	return float(cfg.manual_interval if manual else cfg.auto_interval)

func has_beam() -> bool:
	return is_instance_valid(beam) and not beam.is_queued_for_deletion()

func manual_seat() -> bool:
	return trial._main_control and trial._view_index == 0

func operational() -> bool:
	return trial._wave_active() and trial._turret_health.get("main", 0.0) > 0.0 and not trial._refit.visible

func eligible(enemy: Node3D, origin: Vector3, reach: float) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.hp <= 0.0: return false
	var ray := enemy.global_position - origin
	return ray.length_squared() <= reach * reach and not trial.get_node("TrialAutoTurrets")._aim_angles("main", ray).is_empty()

func launch_star(source: String) -> Node3D:
	if not operational() or variant() != "starburst": return null
	if source.is_empty() and not trial._manual_ready("main"): return null
	var cfg: Dictionary = config.starburst
	var muzzle: Node3D = trial.main_muzzle
	var shot := ROUND.new()
	shot.name = "StarburstRound"
	shot.visual_kind = "starburst"
	shot.direction = muzzle.global_basis.y.normalized()
	shot.speed = cfg.projectile_speed
	shot.damage = cfg.damage
	shot.explosion_radius = cfg.blast_radius
	shot.lifetime = float(cfg.range) / shot.speed
	shot._clip_final_step = true
	shot.auto_source = source
	shot.eligible_target = eligible.bind(muzzle.global_position, float(cfg.range))
	trial.get_node("TrialProjectiles").add_child(shot)
	shot.global_position = muzzle.global_position
	shell = shot
	if source.is_empty(): trial._manual_cooldowns.main = interval(true)
	return shot

func begin_beam(target: Node3D = null) -> Node3D:
	if not operational() or variant() != "beam" or has_beam(): return null
	if target == null and (not manual_seat() or trial._ui_mode or not trial._manual_ready("main")): return null
	automatic = target != null
	auto_target = target
	until_tick = 0.0
	channel_left = float(config.beam.max_channel_seconds)
	beam = MeshInstance3D.new()
	beam.name = "MainBeam"
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 8
	mesh.rings = 0
	mesh.top_radius = config.beam.visual_radius
	mesh.bottom_radius = mesh.top_radius
	mesh.height = 1.0
	beam.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/combat/beam_core.gdshader")
	material.set_shader_parameter("ignition", 0.0)
	beam.material_override = material
	beam.hide() # The first physics sample sets the actual endpoints.
	trial.get_node("TrialProjectiles").add_child(beam)
	beam.create_tween().tween_property(material, "shader_parameter/ignition", 1.0, 0.07)
	return beam

func stop_beam() -> void:
	if not has_beam(): return
	if beam.visible and operational():
		# Only a contracting collar on the weapon; never leave a line to the target.
		ROUND.READOUT.beam_cutoff(trial.main_muzzle)
	beam.hide()
	beam.queue_free()
	beam = null
	auto_target = null
	channel_left = 0.0
	if automatic:
		trial.get_node("TrialAutoTurrets").cooldowns.main = float(config.beam.auto_interval)
	else:
		trial._manual_cooldowns.main = float(config.beam.manual_interval)

func release_trigger() -> void:
	held = false
	if has_beam() and not automatic: stop_beam()

func clear() -> void:
	held = false
	stop_beam()
	if is_instance_valid(shell):
		shell.set_physics_process(false)
		shell.queue_free()
	shell = null

func reconcile_control() -> void:
	if not manual_seat() or trial._ui_mode: release_trigger()
	if manual_seat() and has_beam() and automatic: stop_beam()


func _physics_process(delta: float) -> void:
	if not held and not has_beam(): return
	if not operational() or variant() == "standard":
		clear()
		return
	reconcile_control()
	if held and not has_beam() and trial._manual_ready("main"): begin_beam()
	if not has_beam(): return
	if automatic:
		if not trial.trial_auto_enabled or not is_instance_valid(auto_target) or not trial.get_node("TrialAutoTurrets").aim_alternate_main(auto_target):
			stop_beam()
			return
	var cfg: Dictionary = config.beam
	var muzzle: Node3D = trial.main_muzzle
	var start := muzzle.global_position
	var end := start + muzzle.global_basis.y.normalized() * float(cfg.range)
	var hit := ROUND.first_contact(start, end, get_tree().get_nodes_in_group("trial_enemies"), 0.0, eligible.bind(start, float(cfg.range)))
	end = hit.get("point", end)
	var axis := muzzle.global_basis.orthonormalized()
	beam.global_transform = Transform3D(axis.scaled_local(Vector3(1.0, maxf(0.001, start.distance_to(end)), 1.0)), (start + end) * 0.5)
	beam.show()
	var pace := 1.0
	if automatic and trial.is_turret_jammed("main"): pace = float(trial.progression.support_trial.jammed_auto_timer_multiplier)
	until_tick -= delta * pace
	if until_tick <= 0.000001:
		until_tick = float(cfg.tick_interval)
		if not hit.is_empty():
			ROUND.READOUT.direct_contact(trial,hit.enemy,hit.point)
			hit.enemy.take_trial_damage(float(cfg.damage_per_tick), "main" if automatic else "")
	# Spend channel time even when aiming into space; a jam changes damage cadence, not the cap.
	channel_left = maxf(0.0, channel_left - delta)
	if channel_left <= 0.000001: stop_beam()
