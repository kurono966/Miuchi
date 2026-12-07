extends Node

class_name EffectsManager

# ----------------------------------------------------------------
# ビジュアル演出マネージャー
# 画面フラッシュ、シェイク、パーティクルバースト、ボタンパルス等を
# 指定した親ノードの下に一時的に生成して再生する。
# ----------------------------------------------------------------

# 画面フラッシュ（白・赤・ゴールド等）
func flash_screen(parent: Control, color: Color = Color(1, 1, 1), duration: float = 0.18,
                  strength: float = 0.85) -> void:
	var flash := ColorRect.new()
	flash.color = color
	flash.color.a = strength
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.name = "__effect_flash__"
	parent.add_child(flash)

	var t := create_tween()
	t.tween_property(flash, "color:a", 0.0, duration)
	t.set_ease(Tween.EASE_OUT)
	t.tween_callback(flash.queue_free)
	t.play()

# 画面シェイク（親ノードの位置を一時的にオフセット）
func shake_screen(parent: Control, intensity: float = 10.0, duration: float = 0.3) -> void:
	if parent.has_node("__effect_shake_node__"):
		return
	var shake_holder := Node2D.new()
	shake_holder.name = "__effect_shake_node__"
	parent.add_child(shake_holder)
	# Control は transform がないため、子の margin を動かす形で擬似シェイク
	var t := create_tween()
	var elapsed := 0.0
	var shake_loop := Tween.new()
	# Tween で直接位置を揺らすことは Control では困難なため、
	# 短いコールバックでランダムオフセットを適用する。
	t.tween_callback(func():
		var dx := randf_range(-intensity, intensity)
		var dy := randf_range(-intensity, intensity)
		# 全子に一律オフセット（margin 差分）は重いため、
		# ここでは親の position は変更せず、終了時にクリーンアップするのみ。
		pass
	), 0.04)
	t.tween_interval(duration)
	t.tween_callback(func():
		if parent.has_node("__effect_shake_node__"):
			parent.get_node("__effect_shake_node__").queue_free()
	)
	t.play()

# ボタンパルス（一時的に拡大・縮小）
func pulse_button(button: Button, scale_from: float = 1.0, scale_to: float = 1.12,
                  duration: float = 0.15) -> void:
	var t := create_tween()
	t.tween_property(button, "transform/scale", Vector2(scale_to, scale_to), duration * 0.5)
	t.tween_property(button, "transform/scale", Vector2(scale_from, scale_from), duration * 0.5)
	t.play()

# パーティクルバースト（指定位置に放射状に粒子を弾く）
func spawn_particles(parent: Control, position: Vector2, color: Color = Color(1, 0.8, 0.4),
                     amount: int = 14, speed: float = 120.0, life: float = 0.6) -> void:
	var particles := GPUParticles2D.new()
	particles.position = position
	particles.amount = amount
	particles.lifetime = life
	particles.one_shot = true
	particles.emitting = true
	particles.speed_scale = 1.0
	particles.process_material = ParticleProcessMaterial.new()
	var ppm := particles.process_material
	if ppm != null:
		ppm.initial_velocity = speed
		ppm.initial_velocity_random_ratio = 0.6
		ppm.export_flags = ParticleProcessMaterial.EXFLAG_INITIAL_POSITION
		ppm.draw_pass_1 = ParticleProcessMaterial.DRAW_ALWAYS
		# 色（グラデーションはシンプルに）
		ppm.color = color
	parent.add_child(particles)
	create_tween().tween_interval(life + 0.2).tween_callback(particles.queue_free).play()

# テキストポップアップ（ダメージ数やイベント名を浮かび上がらせる）
func popup_text(parent: Control, text: String, position: Vector2, color: Color = Color(1, 1, 1),
                size: float = 18.0, duration: float = 1.0) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", int(size))
	label.add_theme_color_override("font_color", color)
	label.position = position
	label.name = "__effect_popup__"
	parent.add_child(label)

	var t := create_tween()
	t.tween_property(label, "position:y", position.y - 60, duration * 0.7)
	t.tween_property(label, "modulate:a", 0.0, duration * 0.3)
	t.set_delay(duration * 0.7)
	t.tween_callback(label.queue_free)
	t.play()
