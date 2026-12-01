extends Control

## La intro se muestra solo la primera vez que se ve title en cada ejecución.
static var _intro_logo_realizada := false
static var _valor_desenfoque_objetivo := 2.5
static var _valor_desenfoque_capturado := false

const INTRO_ANIM := "Intro"
const INICIO_MOVIMIENTO_LOGO := 3.0

@export var duracion_desenfoque := 2.0
@export var parametro_desenfoque: StringName = &"nivel_desenfoque"
@export var umbral_arrastre := 10.0
@export var duracion_enfocar_fondo := 0.2
@export var duracion_restaurar_desenfoque := 0.35

@onready var fondo: TextureRect = $Fondo
@onready var fondo_desenfoque: CanvasItem = $Fondo/FondoDesenfoque
@onready var start: TextureButton = $Start
@onready var boton_options: TextureButton = $Options
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _intro_animando := false
var _desenfoque_iniciado := false
var _material_desenfoque: ShaderMaterial
var _tween_desenfoque: Tween
var _arrastre_iniciado := false
var _origen_arrastre := Vector2.ZERO
var _mouse_arrastrando := false
var _indice_touch_arrastre := -1


func _ready() -> void:
	_conectar_botones()
	FondoDinamico.aplicar(fondo)
	audio_manager.ensure_title_bgm()
	_iniciar_intro()


func _conectar_botones() -> void:
	if not start.pressed.is_connected(_on_start_pressed):
		start.pressed.connect(_on_start_pressed)
	if not boton_options.pressed.is_connected(_on_boton_options_pressed):
		boton_options.pressed.connect(_on_boton_options_pressed)


func _iniciar_intro() -> void:
	_capturar_valor_desenfoque()
	if _intro_logo_realizada:
		_aplicar_valor_desenfoque(_valor_desenfoque_objetivo)
		return
	_intro_logo_realizada = true
	if animation_player == null:
		return
	_intro_animando = true
	_desenfoque_iniciado = false
	_aplicar_valor_desenfoque(0.0)
	start.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boton_options.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not animation_player.animation_finished.is_connected(_on_intro_finished):
		animation_player.animation_finished.connect(_on_intro_finished, CONNECT_ONE_SHOT)
	animation_player.play(INTRO_ANIM)
	animation_player.seek(0.0, true)
	await get_tree().create_timer(INICIO_MOVIMIENTO_LOGO).timeout
	if _intro_animando:
		_iniciar_desenfoque()


func _on_intro_finished(_anim_name: StringName) -> void:
	_finalizar_intro()


func _finalizar_intro() -> void:
	if not _intro_animando:
		return
	_intro_animando = false
	if animation_player != null:
		var longitud := animation_player.current_animation_length
		animation_player.stop()
		animation_player.seek(longitud, true)
	start.mouse_filter = Control.MOUSE_FILTER_STOP
	boton_options.mouse_filter = Control.MOUSE_FILTER_STOP
	_iniciar_desenfoque()


func _capturar_valor_desenfoque() -> void:
	_material_desenfoque = fondo_desenfoque.material as ShaderMaterial
	if _material_desenfoque == null:
		push_warning("FondoDesenfoque no tiene ShaderMaterial; no se puede animar el desenfoque.")
		return
	if _valor_desenfoque_capturado:
		return
	var valor: Variant = _material_desenfoque.get_shader_parameter(parametro_desenfoque)
	if valor == null:
		push_warning("FondoDesenfoque no expone '%s'; no se puede animar el desenfoque." % String(parametro_desenfoque))
		return
	_valor_desenfoque_objetivo = float(valor)
	_valor_desenfoque_capturado = true


func _aplicar_valor_desenfoque(valor: float) -> void:
	if _material_desenfoque != null:
		_material_desenfoque.set_shader_parameter(parametro_desenfoque, valor)


func _iniciar_desenfoque() -> void:
	if _desenfoque_iniciado or _material_desenfoque == null:
		return
	_desenfoque_iniciado = true
	_aplicar_valor_desenfoque(0.0)
	_animar_desenfoque(_valor_desenfoque_objetivo, duracion_desenfoque)


func _animar_desenfoque(valor: float, duracion: float) -> void:
	if _material_desenfoque == null:
		return
	if _tween_desenfoque != null and _tween_desenfoque.is_valid():
		_tween_desenfoque.kill()
	var ruta := "shader_parameter/" + String(parametro_desenfoque)
	_tween_desenfoque = create_tween()
	_tween_desenfoque.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween_desenfoque.tween_property(_material_desenfoque, ruta, valor, duracion)


func _gui_input(event: InputEvent) -> void:
	if _skip_intro_on_input(event):
		accept_event()
		return
	if _procesar_arrastre(event):
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	_skip_intro_on_input(event)


func _skip_intro_on_input(event: InputEvent) -> bool:
	if not _intro_animando:
		return false
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			_finalizar_intro()
			return true
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_finalizar_intro()
			return true
	return false


func _procesar_arrastre(event: InputEvent) -> bool:
	if _intro_animando or _material_desenfoque == null:
		return false
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return false
		if mouse.pressed:
			if _sobre_boton(mouse.position):
				return false
			_mouse_arrastrando = true
			_indice_touch_arrastre = -1
			_origen_arrastre = mouse.position
			_arrastre_iniciado = false
		elif _mouse_arrastrando:
			_mouse_arrastrando = false
			_finalizar_arrastre()
		else:
			return false
		return true
	if event is InputEventMouseMotion and _mouse_arrastrando:
		_actualizar_arrastre(event.position)
		return true
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _indice_touch_arrastre != -1 or _sobre_boton(touch.position):
				return false
			_indice_touch_arrastre = touch.index
			_mouse_arrastrando = false
			_origen_arrastre = touch.position
			_arrastre_iniciado = false
		elif touch.index == _indice_touch_arrastre:
			_indice_touch_arrastre = -1
			_finalizar_arrastre()
		else:
			return false
		return true
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _indice_touch_arrastre:
			_actualizar_arrastre(drag.position)
			return true
	return false


func _sobre_boton(posicion: Vector2) -> bool:
	return start.get_global_rect().has_point(posicion) or boton_options.get_global_rect().has_point(posicion)


func _actualizar_arrastre(posicion: Vector2) -> void:
	if _arrastre_iniciado:
		return
	if posicion.distance_to(_origen_arrastre) < umbral_arrastre:
		return
	_arrastre_iniciado = true
	_animar_desenfoque(0.0, duracion_enfocar_fondo)


func _finalizar_arrastre() -> void:
	if not _arrastre_iniciado:
		return
	_arrastre_iniciado = false
	_animar_desenfoque(_valor_desenfoque_objetivo, duracion_restaurar_desenfoque)


func _on_start_pressed() -> void:
		_press_feedback(
			start,
			func():
				save_manager.juego_actual_seleccionado = "juego"
				save_manager.entrar_desde_main = false
				get_tree().change_scene_to_file("res://scenes/seleccion_niveles.tscn")
		)


func _on_boton_options_pressed() -> void:
	_press_feedback(
		boton_options,
		func():
			get_tree().change_scene_to_file("res://scenes/options.tscn")
	)


func _press_feedback(button: Control, callback: Callable) -> void:
	audio_manager.play_ok()
	Input.vibrate_handheld(25)

	var tween := create_tween()

	tween.tween_property(
		button,
		"scale",
		Vector2(button.scale.x - 0.05, button.scale.y - 0.05),
		0.1
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	tween.tween_callback(callback)
