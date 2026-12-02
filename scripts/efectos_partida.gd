class_name EfectosPartida
extends Node

const SMOKE_PUFF_2D: PackedScene = preload(
	"res://crisp_juice_fx/fx2d/elements/smoke_puff_2d.tscn"
)
const PUNTOS_FLOTANTES_ESCENA: PackedScene = preload("res://scenes/puntos_flotantes.tscn")
const ESCALA_SMOKE_PUFF: float = 1.0
const ALTO_BARRA: float = 200.0
const MARGEN_PUNTOS_ESQUINA := Vector2(28.0, 260.0)
const DESPLAZAMIENTO_PUNTOS_ESQUINA: float = 30.0
const DURACION_PUNTOS_FLOTANTES: float = 1.0
const DURACION_PUNTOS_ESQUINA: float = 3.0
const TAMANO_FUENTE_PUNTOS_ESQUINA: int = 40

var _camara: Camera3D = null
var _slots: Array[Panel] = []
var _capa_efectos: Control = null

func configurar(ui: CanvasLayer, camara: Camera3D, slots: Array[Panel]) -> void:
	_camara = camara
	_slots = slots
	if ui == null:
		return

	_capa_efectos = Control.new()
	_capa_efectos.name = "CapaEfectos"
	_capa_efectos.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_capa_efectos.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_capa_efectos)
	ui.move_child(_capa_efectos, 1)

func actualizar_slots(slots: Array[Panel]) -> void:
	_slots = slots

func limpiar() -> void:
	if _capa_efectos == null:
		return
	for hijo in _capa_efectos.get_children():
		_capa_efectos.remove_child(hijo)
		hijo.queue_free()

func disparar_smoke_puff(posicion: Vector3) -> void:
	if _camara == null or _capa_efectos == null:
		return
	var fx := SMOKE_PUFF_2D.instantiate() as CrispFx2D
	if fx == null:
		return
	fx.autoplay = false
	fx.fx_scale = ESCALA_SMOKE_PUFF
	_capa_efectos.add_child(fx)
	fx.global_position = _camara.unproject_position(posicion)
	fx.play()

func mostrar_puntos_flotantes_en_slot(
	indice_slot: int,
	puntos: int,
	con_signo: bool = true,
	texto_etiqueta: String = ""
) -> void:
	if _capa_efectos == null or indice_slot < 0 or indice_slot >= _slots.size():
		return
	var fx := _instanciar_puntos_flotantes(puntos, con_signo, texto_etiqueta)
	if fx == null:
		return
	var etiqueta := fx.get_node_or_null("Label") as Label

	var rect_slot := _slots[indice_slot].get_global_rect()
	var pantalla := get_viewport().get_visible_rect().size
	var centro := Vector2(
		rect_slot.get_center().x,
		pantalla.y - ALTO_BARRA + rect_slot.position.y
	)
	fx.global_position = centro
	if etiqueta:
		etiqueta.position = Vector2(-etiqueta.size.x * 0.5, -etiqueta.size.y)

	_animar_puntos_flotantes(fx, -90.0)


func mostrar_puntos_flotantes_arriba_derecha(
	puntos: int,
	con_signo: bool = true,
	texto_etiqueta: String = ""
) -> void:
	if _capa_efectos == null:
		return
	var fx := _instanciar_puntos_flotantes(puntos, con_signo, texto_etiqueta)
	if fx == null:
		return
	var etiqueta := fx.get_node_or_null("Label") as Label
	var pantalla := get_viewport().get_visible_rect().size
	fx.global_position = Vector2(
		pantalla.x - MARGEN_PUNTOS_ESQUINA.x,
		MARGEN_PUNTOS_ESQUINA.y
	)
	if etiqueta:
		etiqueta.add_theme_font_size_override("font_size", TAMANO_FUENTE_PUNTOS_ESQUINA)
		etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		etiqueta.reset_size()
		etiqueta.position = Vector2(-etiqueta.size.x, 0.0)

	_animar_puntos_flotantes(fx, -DESPLAZAMIENTO_PUNTOS_ESQUINA, DURACION_PUNTOS_ESQUINA)


func mostrar_penalizacion_en_slot(indice_slot: int) -> void:
	if _capa_efectos == null or indice_slot < 0 or indice_slot >= _slots.size():
		return
	var fx := _instanciar_texto("-5%")
	if fx == null:
		return
	var etiqueta := fx.get_node_or_null("Label") as Label

	var rect_slot := _slots[indice_slot].get_global_rect()
	var pantalla := get_viewport().get_visible_rect().size
	var centro := Vector2(
		rect_slot.get_center().x,
		pantalla.y - ALTO_BARRA + rect_slot.position.y
	)
	fx.global_position = centro
	if etiqueta:
		etiqueta.add_theme_color_override("font_color", Color.DARK_RED)
		etiqueta.position = Vector2(-etiqueta.size.x * 0.5, -etiqueta.size.y)

	_animar_puntos_flotantes(fx, -90.0)


func mostrar_perfecto_en_barra() -> void:
	if _capa_efectos == null:
		return
	var fx := _instanciar_texto("PERFECTO\n+10%")
	if fx == null:
		return
	var etiqueta := fx.get_node_or_null("Label") as Label
	var pantalla := get_viewport().get_visible_rect().size
	fx.global_position = Vector2(pantalla.x * 0.5, pantalla.y - ALTO_BARRA)
	if etiqueta:
		etiqueta.position = Vector2(-etiqueta.size.x * 0.5, -etiqueta.size.y)

	_animar_puntos_flotantes(fx, -90.0, DURACION_PUNTOS_ESQUINA)


func _instanciar_puntos_flotantes(
	puntos: int,
	con_signo: bool,
	texto_etiqueta: String
) -> Control:
	var texto := ("+%d" % puntos) if con_signo else str(puntos)
	if texto_etiqueta != "":
		texto = "%s\n%s" % [texto_etiqueta, texto]
	return _instanciar_texto(texto)


func _instanciar_texto(texto: String) -> Control:
	var fx := PUNTOS_FLOTANTES_ESCENA.instantiate() as Control
	if fx == null:
		return null
	var etiqueta := fx.get_node_or_null("Label") as Label
	if etiqueta:
		etiqueta.text = texto
		etiqueta.reset_size()
	_capa_efectos.add_child(fx)
	return fx


func _animar_puntos_flotantes(
	fx: Control,
	desplazamiento_y: float,
	duracion: float = DURACION_PUNTOS_FLOTANTES
) -> void:
	var tween := fx.create_tween()
	tween.set_parallel(true)
	tween.tween_property(fx, "position:y", fx.position.y + desplazamiento_y, duracion) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT)
	tween.tween_property(fx, "modulate:a", 0.0, duracion) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_IN)
	tween.set_parallel(false)
	tween.tween_callback(fx.queue_free)
