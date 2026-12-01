extends Control
class_name PanelResultados

signal reiniciar_solicitado
signal siguiente_solicitado(nivel_id: int)

const ESCALA_INICIAL_MONEDA: float = 0.5
const DURACION_APARICION_MONEDA: float = 0.7

@onready var fondo_desenfoque: Control = $FondoDesenfoque
@onready var fondo_panel: TextureRect = $FondoPanel
@onready var level_title: Label = $FondoPanel/LevelTitle
@onready var boton_next: TextureButton = $FondoPanel/BotonNext
@onready var boton_home: TextureButton = $FondoPanel/BotonHome
@onready var boton_reiniciar: TextureButton = $FondoPanel/BotonReiniciar
@onready var moneda1: TextureRect = $FondoPanel/moneda1
@onready var moneda2: TextureRect = $FondoPanel/moneda2
@onready var moneda3: TextureRect = $FondoPanel/moneda3
@onready var label_puntaje_final: Label = $FondoPanel/LabelPuntajeFinal

var _nivel_id_actual: int = 0
var _tween_monedas: Tween = null
var _tween_fondo_panel: Tween = null

func _ready() -> void:
	visible = false
	_ocultar_monedas()

	# Conectar botones
	if boton_next:
		boton_next.pressed.connect(_on_boton_next_pressed)
	if boton_home:
		boton_home.pressed.connect(_on_boton_home_pressed)
	if boton_reiniciar:
		boton_reiniciar.pressed.connect(_on_boton_reiniciar_pressed)

	if not game_manager.is_connected("idioma_cambiado", _on_idioma_cambiado):
		game_manager.idioma_cambiado.connect(_on_idioma_cambiado)

func mostrar(nivel_id: int, puntaje: int = 0, nivel_superado: bool = false, score_objetivo: int = 0) -> void:
	if visible:
		return
	visible = true
	_ocultar_monedas()

	_nivel_id_actual = nivel_id
	_actualizar_titulo_nivel()
	if label_puntaje_final:
		label_puntaje_final.text = "%d / %d" % [maxi(puntaje, 0), maxi(score_objetivo, 0)]

	var monedas: Array[TextureRect] = []
	if nivel_superado:
		save_manager.registrar_puntaje_nivel(nivel_id, puntaje)
		monedas = _monedas_para_mostrar(puntaje, score_objetivo)
	_animar_fondo_panel(monedas)

func _actualizar_titulo_nivel() -> void:
	if level_title == null or _nivel_id_actual <= 0:
		return
	var id_juego: String = save_manager.juego_actual_seleccionado
	var titulo_str: String = game_manager.obtener_titulo_nivel(str(_nivel_id_actual), id_juego)
	level_title.text = "%d\n%s" % [_nivel_id_actual, titulo_str]

func _on_idioma_cambiado(_nuevo_idioma: String) -> void:
	if visible:
		_actualizar_titulo_nivel()

func _ocultar_monedas() -> void:
	_detener_animacion_monedas()
	if moneda1:
		moneda1.visible = false
	if moneda2:
		moneda2.visible = false
	if moneda3:
		moneda3.visible = false

func _monedas_para_mostrar(puntaje: int, score_objetivo: int) -> Array[TextureRect]:
	var visibles: Array[TextureRect] = []
	if score_objetivo <= 0:
		return visibles
	var puntos: int = maxi(puntaje, 0)
	_preparar_moneda(moneda1, puntos * 3 > score_objetivo, visibles)
	_preparar_moneda(moneda2, puntos * 3 > score_objetivo * 2, visibles)
	_preparar_moneda(moneda3, puntos >= score_objetivo, visibles)
	return visibles

func _preparar_moneda(moneda: TextureRect, mostrar: bool, visibles: Array[TextureRect]) -> void:
	if moneda == null:
		return
	if not mostrar:
		moneda.visible = false
		return
	visibles.append(moneda)

func _animar_fondo_panel(monedas: Array[TextureRect]) -> void:
	_detener_animacion_fondo_panel()
	if fondo_panel == null:
		_animar_monedas_en_orden(monedas)
		return

	_preparar_control_para_animacion(fondo_panel)
	fondo_panel.visible = true
	_tween_fondo_panel = create_tween()
	_tween_fondo_panel.tween_property(
		fondo_panel,
		"scale",
		_escala_original_control(fondo_panel),
		DURACION_APARICION_MONEDA
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween_fondo_panel.tween_callback(_animar_monedas_en_orden.bind(monedas))

func _animar_monedas_en_orden(monedas: Array[TextureRect]) -> void:
	_detener_animacion_monedas()
	if monedas.is_empty():
		return

	_tween_monedas = create_tween()
	for moneda in monedas:
		_preparar_control_para_animacion(moneda)
		moneda.visible = false
		_tween_monedas.tween_callback(_mostrar_moneda.bind(moneda))
		_tween_monedas.tween_property(
			moneda,
			"scale",
			_escala_original_control(moneda),
			DURACION_APARICION_MONEDA
		).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _preparar_control_para_animacion(control: Control) -> void:
	var escala_original: Vector2 = control.scale
	if control.has_meta("escala_original"):
		var escala_guardada: Variant = control.get_meta("escala_original")
		if escala_guardada is Vector2:
			escala_original = escala_guardada
	else:
		control.set_meta("escala_original", escala_original)

	control.pivot_offset = control.size * 0.5
	control.scale = escala_original * ESCALA_INICIAL_MONEDA

func _escala_original_control(control: Control) -> Vector2:
	if control.has_meta("escala_original"):
		var escala: Variant = control.get_meta("escala_original")
		if escala is Vector2:
			return escala
	return control.scale

func _mostrar_moneda(moneda: TextureRect) -> void:
	moneda.visible = true

func _detener_animacion_monedas() -> void:
	if _tween_monedas != null and _tween_monedas.is_valid():
		_tween_monedas.kill()
	_tween_monedas = null

func _detener_animacion_fondo_panel() -> void:
	if _tween_fondo_panel != null and _tween_fondo_panel.is_valid():
		_tween_fondo_panel.kill()
	_tween_fondo_panel = null

func _detener_animaciones_aparicion() -> void:
	_detener_animacion_fondo_panel()
	_detener_animacion_monedas()

func _on_boton_reiniciar_pressed() -> void:
	audio_manager.play_ok()
	_detener_animaciones_aparicion()
	visible = false
	reiniciar_solicitado.emit()

func _on_boton_home_pressed() -> void:
	audio_manager.play_ok()
	_detener_animaciones_aparicion()
	save_manager.entrar_desde_main = true
	get_tree().change_scene_to_file("res://scenes/seleccion_niveles.tscn")


func _on_boton_next_pressed() -> void:
	audio_manager.play_ok()
	_detener_animaciones_aparicion()
	visible = false
	siguiente_solicitado.emit(_nivel_id_actual + 1)
