extends Node
class_name TutorialDemoController

## Grabación y reproducción de secuencias de toques para el modo Attract / Tutorial.
##
## - `grabar_secuencia`: registra cada toque válido (tiempo relativo + posición
##   normalizada) mientras el jugador usa el juego. Guarda en `archivo_secuencia`.
## - `reproducir_secuencia`: carga la secuencia y la ejecuta de forma automática
##   con un cursor visual, carteles explicativos y un botón para saltar.
##
## La secuencia se genera con una semilla fija para que el tablero reconstruido
## en la reproducción coincida con el que se grabó.

signal demo_finalizada

const CURSOR_TEXTURA_DEFAULT := preload("res://assets/images/ui/button_arrow.webp")
const CURSOR_TEXTURA_TUTORIAL := preload("res://assets/images/ui/pointer.webp")
const FONT_TUTORIAL := preload("res://assets/fonts/Title Wave Regular.ttf")
const DURACION_MOVIMIENTO_CURSOR: float = 0.45

@export var grabar_secuencia: bool = false
@export var reproducir_secuencia: bool = false
@export var semilla: int = 12345
@export var archivo_secuencia: String = "res://tutorial_demo.json"
@export var duracion_cartel: float = 5.0
@export var volver_a_seleccion_al_saltar: bool = false
@export var texto_boton_saltar: String = "Saltar demo"

func _txt(clave: String, fallback: String) -> String:
	if game_manager and game_manager.has_method("obtener_texto"):
		return str(game_manager.obtener_texto(clave, fallback))
	return fallback

func _resolver_cartel_evento(evento: Dictionary) -> String:
	var clave := str(evento.get("cartel_clave", ""))
	if clave != "":
		return _txt(clave, clave)
	var legado := str(evento.get("cartel", ""))
	if legado != "":
		return _txt(legado, legado)
	return ""
@export var cursor_textura: Texture2D
@export var modo_tutorial: bool = false

var _main = null
var _ui: CanvasLayer = null

var _datos: Dictionary = {}
var _eventos: Array = []
var _semilla_efectiva: int = 12345
var _permitir_reproduccion: bool = false

var _grabando: bool = false
var _tiempo_grabacion: float = 0.0
var _eventos_grabados: Array = []
var _tipo_previo: int = 0
var _aviso_slots_mostrado: bool = false

var _reproduciendo: bool = false
var _tiempo_demo: float = 0.0
var _indice_evento: int = 0
var _movimiento_evento_idx: int = -1
var _moviendo_cursor: bool = false
var _cursor_t: float = 0.0
var _cursor_duracion: float = 0.0
var _cursor_origen: Vector2 = Vector2.ZERO
var _cursor_destino: Vector2 = Vector2.ZERO
var _anim_t: float = 0.0
var _espera_final: float = -1.0
var _cartel_final_visible: bool = false

var _cursor: Control = null
var _cursor_texture: TextureRect = null
var _cartel_panel: PanelContainer = null
var _cartel_label: Label = null
var _boton_saltar: Button = null
var _cartel_activo: bool = false
var _cartel_restante: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if reproducir_secuencia:
		_cargar_datos()
		_permitir_reproduccion = not _eventos.is_empty()


func _exit_tree() -> void:
	if _cartel_activo and get_tree() != null:
		get_tree().paused = false


func _process(delta: float) -> void:
	_anim_t += delta

	if _grabando:
		if not get_tree().paused:
			_tiempo_grabacion += delta
		return

	if not _reproduciendo:
		return

	if _cartel_activo:
		_cartel_restante -= delta
		if _cartel_restante <= 0.0:
			_cerrar_cartel()
		return

	if _espera_final >= 0.0:
		_espera_final -= delta
		if _espera_final <= 0.0:
			_espera_final = -1.0
			if modo_tutorial:
				_mostrar_cartel_final()
			else:
				_finalizar_reproduccion(false)
		return

	if _main != null and bool(_main.get("_animando_entrada")):
		return

	_tiempo_demo += delta
	_actualizar_cursor(delta)
	_avanzar_eventos()


func _input(event: InputEvent) -> void:
	if not _cartel_activo:
		return

	if _cartel_final_visible:
		return

	var pos := Vector2.ZERO
	var es_toque := false
	if event is InputEventScreenTouch:
		if event.pressed:
			pos = event.position
			es_toque = true
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			pos = event.position
			es_toque = true

	if not es_toque:
		return
	if _boton_saltar != null and _boton_saltar.visible and _boton_saltar.get_global_rect().has_point(pos):
		return

	_cerrar_cartel()
	get_viewport().set_input_as_handled()


# ============================================================================
#  CONFIGURACIÓN / ARRANQUE
# ============================================================================
func configurar(main, ui: CanvasLayer) -> void:
	_main = main
	_ui = ui

	if reproducir_secuencia:
		_crear_overlay()
	elif grabar_secuencia:
		_semilla_efectiva = semilla
		if not main.is_connected("toque_valido", _on_toque_valido):
			main.connect("toque_valido", _on_toque_valido)


## Llamado por main.gd antes de generar el nivel; devuelve la semilla a usar.
func obtener_semilla() -> int:
	if reproducir_secuencia:
		return _semilla_efectiva
	return semilla


## Llamado por main.gd cuando terminó la animación de entrada del tablero.
func notificar_tablero_listo() -> void:
	if grabar_secuencia and not reproducir_secuencia:
		_grabando = true
		_tiempo_grabacion = 0.0
		_eventos_grabados.clear()
		_tipo_previo = 0
		_aviso_slots_mostrado = false
		print("[TutorialDemo] Grabando secuencia en %s" % archivo_secuencia)
		return

	if reproducir_secuencia and _permitir_reproduccion and not _reproduciendo:
		_iniciar_reproduccion()


func guardar_secuencia() -> void:
	if _eventos_grabados.is_empty():
		return
	var datos := {
		"version": 1,
		"nivel": int(_main.nivel_actual) if _main != null else 0,
		"semilla": _semilla_efectiva,
		"eventos": _eventos_grabados,
	}
	var archivo := FileAccess.open(archivo_secuencia, FileAccess.WRITE)
	if archivo == null:
		push_error("[TutorialDemo] No se pudo escribir %s" % archivo_secuencia)
		return
	archivo.store_string(JSON.stringify(datos, "\t"))
	archivo.close()
	print("[TutorialDemo] Secuencia guardada en %s (%d eventos)" % [archivo_secuencia, _eventos_grabados.size()])


# ============================================================================
#  GRABACIÓN
# ============================================================================
func _on_toque_valido(pos_2d: Vector2) -> void:
	if not _grabando:
		return

	var tiempo := _tiempo_grabacion
	var vp := get_viewport().get_visible_rect().size
	var evento := {
		"tiempo": snappedf(tiempo, 0.01),
		"x": clampf(pos_2d.x / maxf(vp.x, 1.0), 0.0, 1.0),
		"y": clampf(pos_2d.y / maxf(vp.y, 1.0), 0.0, 1.0),
	}

	var cartel_clave := _cartel_para_estado_actual()
	if cartel_clave != "":
		evento["cartel_clave"] = cartel_clave

	_eventos_grabados.append(evento)
	guardar_secuencia()


func _cartel_para_estado_actual() -> String:
	var contador := int(_main.get("_combo_contador"))
	var tipo := int(_main.get("_combo_tipo"))
	var cartel := ""

	if contador == 2:
		cartel = "tutorial_encadena"
	elif tipo != _tipo_previo and contador == 1 and _tipo_previo != 0:
		cartel = "tutorial_nuevo_combo"

	if cartel == "" and not _aviso_slots_mostrado:
		var ocupados := _contar_slots_ocupados()
		if ocupados > 1:
			cartel = "tutorial_slots_llenos"
			_aviso_slots_mostrado = true

	_tipo_previo = tipo
	return cartel


func _contar_slots_ocupados() -> int:
	var ocupados := 0
	var tipos = _main.get("_barra_tipos")
	if tipos is Array:
		for t in tipos:
			if int(t) != 0:
				ocupados += 1
	return ocupados


# ============================================================================
#  REPRODUCCIÓN
# ============================================================================
func _cargar_datos() -> void:
	if not FileAccess.file_exists(archivo_secuencia):
		push_error("[TutorialDemo] No existe la secuencia: %s" % archivo_secuencia)
		reproducir_secuencia = false
		return

	var archivo := FileAccess.open(archivo_secuencia, FileAccess.READ)
	if archivo == null:
		push_error("[TutorialDemo] No se pudo leer %s" % archivo_secuencia)
		reproducir_secuencia = false
		return

	var datos = JSON.parse_string(archivo.get_as_text())
	archivo.close()
	if not (datos is Dictionary):
		push_error("[TutorialDemo] JSON inválido: %s" % archivo_secuencia)
		reproducir_secuencia = false
		return

	_datos = datos as Dictionary
	_semilla_efectiva = int(_datos.get("semilla", semilla))

	var eventos = _datos.get("eventos", [])
	if eventos is Array:
		_eventos = eventos as Array

	var carteles = _datos.get("carteles", {})
	if carteles is Dictionary:
		for clave in carteles.keys():
			var idx := int(clave)
			if idx >= 0 and idx < _eventos.size() and _eventos[idx] is Dictionary:
				var ev := _eventos[idx] as Dictionary
				ev["cartel"] = str(carteles[clave])

	if _datos.has("nivel"):
		save_manager.nivel_actual_seleccionado = int(_datos["nivel"])


func _iniciar_reproduccion() -> void:
	if _eventos.is_empty():
		push_warning("[TutorialDemo] Secuencia vacía; no se reproduce.")
		return

	_reproduciendo = true
	_permitir_reproduccion = false
	_tiempo_demo = 0.0
	_indice_evento = 0
	_movimiento_evento_idx = -1
	_moviendo_cursor = false
	_cursor_t = 0.0
	_espera_final = -1.0

	if _main != null:
		_main.set("demo_bloquea_input", true)
		var btn_pausa = _main.get("boton_pausa")
		if btn_pausa is CanvasItem:
			btn_pausa.visible = false

	if _cursor != null:
		var vp := get_viewport().get_visible_rect().size
		_cursor.position = Vector2(vp.x * 0.5, vp.y * 0.5) - _cursor.size * 0.5
		_cursor.visible = true
	if _boton_saltar != null:
		_boton_saltar.visible = true

	print("[TutorialDemo] Reproduciendo %d eventos con semilla %d" % [_eventos.size(), _semilla_efectiva])
	if modo_tutorial:
		_mostrar_cartel(_txt("tutorial_como_jugar", "CÓMO JUGAR ASTRALIS"))


func _avanzar_eventos() -> void:
	if _indice_evento >= _eventos.size():
		return

	if _main != null and bool(_main.get("_juego_terminado")):
		_finalizar_reproduccion(false)
		return

	var evento = _eventos[_indice_evento]
	if not (evento is Dictionary):
		_indice_evento += 1
		return
	var evento_dict := evento as Dictionary

	var tiempo_evento := float(evento_dict.get("tiempo", 0.0))
	var vp := get_viewport().get_visible_rect().size
	var destino := Vector2(
		float(evento_dict.get("x", 0.5)) * vp.x,
		float(evento_dict.get("y", 0.5)) * vp.y
	)

	var inicio_movimiento := tiempo_evento - DURACION_MOVIMIENTO_CURSOR
	if _movimiento_evento_idx != _indice_evento and _tiempo_demo >= inicio_movimiento:
		var duracion := clampf(tiempo_evento - _tiempo_demo, 0.08, DURACION_MOVIMIENTO_CURSOR)
		_iniciar_movimiento(destino, duracion)
		_movimiento_evento_idx = _indice_evento

	if _tiempo_demo >= tiempo_evento and not _moviendo_cursor:
		_disparar_evento(evento_dict, destino)
		_indice_evento += 1
		_movimiento_evento_idx = -1
		if _indice_evento >= _eventos.size():
			_espera_final = 1.25


func _iniciar_movimiento(destino: Vector2, duracion: float) -> void:
	if _cursor == null:
		return
	_cursor_origen = _cursor.position + _cursor.size * 0.5
	_cursor_destino = destino
	_cursor_t = 0.0
	_cursor_duracion = maxf(duracion, 0.05)
	_moviendo_cursor = true


func _actualizar_cursor(delta: float) -> void:
	if _cursor == null:
		return

	if _cursor_texture != null:
		var pulso := 1.0 + 0.08 * sin(_anim_t * 6.0)
		_cursor.scale = Vector2(pulso, pulso)

	if not _moviendo_cursor:
		return

	_cursor_t = minf(_cursor_t + delta / maxf(_cursor_duracion, 0.001), 1.0)
	var eased := 1.0 - pow(1.0 - _cursor_t, 3.0)
	var pos := _cursor_origen.lerp(_cursor_destino, eased)
	_cursor.position = pos - _cursor.size * 0.5
	if _cursor_t >= 1.0:
		_moviendo_cursor = false


func _disparar_evento(evento: Dictionary, destino: Vector2) -> void:
	if _main != null:
		_main._intentar_seleccionar(destino)

		var cartel := _resolver_cartel_evento(evento)
		if cartel != "":
			_mostrar_cartel(cartel)


func _mostrar_cartel(texto: String) -> void:
	if _cartel_panel == null or _cartel_label == null:
		return
	_cartel_label.text = texto
	_cartel_panel.visible = true
	_cartel_activo = true
	_cartel_restante = duracion_cartel
	_cartel_final_visible = false
	get_tree().paused = true


func _cerrar_cartel() -> void:
	_cartel_activo = false
	_cartel_restante = 0.0
	_cartel_final_visible = false
	if _cartel_panel != null:
		_cartel_panel.visible = false
	if get_tree() != null:
		get_tree().paused = false


func _mostrar_cartel_final() -> void:
	_reproduciendo = false
	_mostrando_cartel_final(true)
	if _cursor != null:
		_cursor.visible = false
	if _boton_saltar != null:
		_boton_saltar.visible = true
	if _cartel_panel != null and _cartel_label != null:
		_cartel_label.text = _txt("tutorial_listo", "¡Listo para jugar!")
		_cartel_panel.visible = true


func _mostrando_cartel_final(activo: bool) -> void:
	_cartel_final_visible = activo
	_cartel_activo = activo
	_cartel_restante = 999999.0 if activo else 0.0
	if activo:
		get_tree().paused = true
	elif get_tree() != null:
		get_tree().paused = false


func _finalizar_reproduccion(_interrumpida: bool) -> void:
	if not _reproduciendo and not _cartel_final_visible and _espera_final < 0.0:
		return

	var era_tutorial := modo_tutorial or bool(save_manager.modo_tutorial)

	_reproduciendo = false
	_espera_final = -1.0
	_mostrando_cartel_final(false)
	_cerrar_cartel()

	if _cursor != null:
		_cursor.visible = false
	if _boton_saltar != null:
		_boton_saltar.visible = false
	if _main != null:
		_main.set("demo_bloquea_input", false)
		var btn_pausa = _main.get("boton_pausa")
		if btn_pausa is CanvasItem and not bool(_main.get("_juego_terminado")):
			btn_pausa.visible = true

	demo_finalizada.emit()

	if _main == null:
		return

	if era_tutorial or volver_a_seleccion_al_saltar:
		save_manager.modo_tutorial = false
		save_manager.entrar_desde_main = true
		get_tree().change_scene_to_file("res://scenes/seleccion_niveles.tscn")
		return

	if bool(_main.get("_juego_terminado")):
		return

	randomize()
	_main.reiniciar_nivel()


func _on_saltar_pressed() -> void:
	if audio_manager:
		audio_manager.play_ok()
	_finalizar_reproduccion(true)


# ============================================================================
#  OVERLAY (cursor, cartel y botón de salto)
# ============================================================================
func _crear_overlay() -> void:
	if _ui == null:
		return

	var overlay := Control.new()
	overlay.name = "TutorialDemoOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.move_child(overlay, _ui.get_child_count() - 1)

	_cursor = Control.new()
	_cursor.name = "CursorDemo"
	_cursor.size = Vector2(96.0, 96.0)
	_cursor.pivot_offset = _cursor.size * 0.5
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.visible = false
	overlay.add_child(_cursor)

	_cursor_texture = TextureRect.new()
	_cursor_texture.texture = cursor_textura if cursor_textura != null else CURSOR_TEXTURA_DEFAULT
	_cursor_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cursor_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cursor_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_texture.modulate = Color(1.0, 0.95, 0.55, 1.0)
	_cursor_texture.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_cursor_texture.size = _cursor.size
	_cursor_texture.position = _cursor.size * 0.5
	_cursor.add_child(_cursor_texture)

	_cartel_panel = PanelContainer.new()
	_cartel_panel.name = "CartelDemo"
	_cartel_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartel_panel.visible = false
	_cartel_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_cartel_panel.offset_left = 60.0
	_cartel_panel.offset_right = -60.0
	_cartel_panel.offset_top = 210.0
	_cartel_panel.offset_bottom = 210.0
	_cartel_panel.custom_minimum_size = Vector2(0.0, 120.0)

	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.05, 0.05, 0.10, 0.92)
	estilo.border_color = Color(0.95, 0.78, 0.25, 0.95)
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(20)
	estilo.content_margin_left = 28.0
	estilo.content_margin_right = 28.0
	estilo.content_margin_top = 18.0
	estilo.content_margin_bottom = 18.0
	_cartel_panel.add_theme_stylebox_override("panel", estilo)
	overlay.add_child(_cartel_panel)

	_cartel_label = Label.new()
	_cartel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cartel_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cartel_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cartel_label.add_theme_font_override("font", FONT_TUTORIAL)
	_cartel_label.add_theme_font_size_override("font_size", 34)
	_cartel_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_cartel_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	_cartel_label.add_theme_constant_override("outline_size", 6)
	_cartel_panel.add_child(_cartel_label)

	_boton_saltar = Button.new()
	_boton_saltar.name = "SaltarDemo"
	_boton_saltar.text = _txt("tutorial_saltar", texto_boton_saltar)
	_boton_saltar.focus_mode = Control.FOCUS_NONE
	_boton_saltar.process_mode = Node.PROCESS_MODE_ALWAYS
	_boton_saltar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_boton_saltar.position = Vector2(28.0, 28.0)
	_boton_saltar.custom_minimum_size = Vector2(200.0, 64.0)
	_boton_saltar.add_theme_font_override("font", FONT_TUTORIAL)
	_boton_saltar.add_theme_font_size_override("font_size", 26)
	_boton_saltar.visible = false
	_boton_saltar.pressed.connect(_on_saltar_pressed)
	if modo_tutorial:
		_boton_saltar.text = _txt("tutorial_entendido", "ENTENDIDO")
		_boton_saltar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_boton_saltar.custom_minimum_size = Vector2(250.0, 80.0)
		_boton_saltar.position = Vector2(-278.0, 28.0)
		_boton_saltar.add_theme_font_size_override("font_size", 34)
		_boton_saltar.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
		_boton_saltar.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
		_boton_saltar.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0))
		_boton_saltar.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
		_boton_saltar.add_theme_constant_override("outline_size", 6)
		var estilo_boton := estilo.duplicate() as StyleBoxFlat
		for estado in ["normal", "hover", "pressed", "focus", "disabled"]:
			_boton_saltar.add_theme_stylebox_override(estado, estilo_boton.duplicate())
	overlay.add_child(_boton_saltar)
