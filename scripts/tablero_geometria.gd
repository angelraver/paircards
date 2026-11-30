class_name TableroGeometria
extends RefCounted

const RADIO_MAX_CAPA: float = 2.1
const OFFSET_IMPAR := Vector2.ZERO
const OFFSET_PAR := Vector2(0.5, 0.28867513459481287)
const DIAMETRO_FICHA: float = 0.132
const SEPARACION_FICHAS: float = DIAMETRO_FICHA
const SEPARACION_CAPAS: float = 0.026
const GROSOR_FICHA: float = 0.022
const ALTURA_PISO: float = -0.04
const SQRT3: float = 1.7320508075688772
const CENTRO_TABLERO := Vector3(0.0, 0.0, 0.16)

var _capas_nivel: int = 1
var _patron_tipo: String = "circulos"
var _patron_radio: float = RADIO_MAX_CAPA
var _patron_lado_cuadrado: int = 4
var _patron_celdas_impar: Array[Vector2i] = []
var _patron_celdas_par: Array[Vector2i] = []
var _patron_centro: Array[Vector2] = []

func configurar_nivel(p_capas_nivel: int, p_patron_cfg: Variant) -> void:
	_capas_nivel = maxi(p_capas_nivel, 1)
	_patron_tipo = "circulos"
	_patron_radio = RADIO_MAX_CAPA
	_patron_lado_cuadrado = 4
	_patron_celdas_impar.clear()
	_patron_celdas_par.clear()

	if p_patron_cfg is String:
		_patron_tipo = str(p_patron_cfg)
	elif p_patron_cfg is Dictionary:
		_patron_tipo = str(p_patron_cfg.get("tipo", "circulos"))
		_patron_radio = float(p_patron_cfg.get("radio", RADIO_MAX_CAPA))
		_patron_lado_cuadrado = maxi(int(p_patron_cfg.get("lado", 4)), 2)
		_patron_celdas_impar = _parsear_celdas_patron(p_patron_cfg.get("celdas_impar", []))
		_patron_celdas_par = _parsear_celdas_patron(p_patron_cfg.get("celdas_par", p_patron_cfg.get("celdas", [])))

	_patron_centro.clear()
	for capa in range(1, _capas_nivel + 1):
		var celdas := generar_celdas(capa)
		if celdas.is_empty():
			_patron_centro.append(Vector2.ZERO)
			continue
		var centro := Vector2.ZERO
		for celda in celdas:
			centro += _celda_a_plano(celda)
		centro /= float(celdas.size())
		_patron_centro.append(-centro)

func posicion_mundo(celda: Vector2i, capa: int) -> Vector3:
	var centrado := Vector2.ZERO
	if capa - 1 < _patron_centro.size():
		centrado = _patron_centro[capa - 1]
	var plano := (_celda_a_plano(celda) + _desplazamiento_capa(capa) + centrado) * SEPARACION_FICHAS
	return Vector3(
		CENTRO_TABLERO.x + plano.x,
		y_para_capa(capa),
		CENTRO_TABLERO.z + plano.y
	)

func y_para_capa(capa: int) -> float:
	return ALTURA_PISO \
		+ GROSOR_FICHA \
		+ float(_capas_nivel - capa) * SEPARACION_CAPAS

func generar_celdas(capa: int) -> Array[Vector2i]:
	match _patron_tipo:
		"circulos":
			return _celdas_circulos(capa)
		"triangulo", "celdas", "manual":
			var base := _patron_celdas_impar if capa % 2 == 1 else _patron_celdas_par
			var celdas: Array[Vector2i] = []
			celdas.append_array(base)
			return celdas
		"cuadrado":
			return _celdas_cuadrado()
		_:
			return _celdas_circulos(capa)

func capacidad_capa(capa: int) -> int:
	return generar_celdas(capa).size()

func _parsear_celdas_patron(datos: Variant) -> Array[Vector2i]:
	var celdas: Array[Vector2i] = []
	if not (datos is Array):
		return celdas
	for item in datos:
		if item is Array and item.size() >= 2:
			celdas.append(Vector2i(int(item[0]), int(item[1])))
		elif item is Dictionary:
			celdas.append(Vector2i(int(item.get("q", 0)), int(item.get("r", 0))))
	return celdas

func _desplazamiento_capa(capa: int) -> Vector2:
	return OFFSET_IMPAR if capa % 2 == 1 else OFFSET_PAR

func _celdas_cuadrado() -> Array[Vector2i]:
	var celdas: Array[Vector2i] = []
	var ultimo := _patron_lado_cuadrado - 1
	for fila in range(_patron_lado_cuadrado):
		for columna in range(_patron_lado_cuadrado):
			var borde := columna == 0 or columna == ultimo or fila == 0 or fila == ultimo
			if not borde:
				continue
			celdas.append(Vector2i(columna, fila))
	return celdas

func _celdas_circulos(capa: int) -> Array[Vector2i]:
	var celdas: Array[Vector2i] = []
	var desplazamiento := _desplazamiento_capa(capa)
	var rango := ceili(_patron_radio) + 2
	for r in range(-rango, rango + 1):
		for q in range(-rango, rango + 1):
			var celda := Vector2i(q, r)
			var plano := _axial_a_plano(celda) + desplazamiento
			if plano.length() <= _patron_radio + 0.0001:
				celdas.append(celda)
	return celdas

func _celda_a_plano(celda: Vector2i) -> Vector2:
	if _patron_tipo == "cuadrado":
		return Vector2(float(celda.x), float(celda.y))
	return _axial_a_plano(celda)

func _axial_a_plano(celda: Vector2i) -> Vector2:
	return Vector2(
		float(celda.x) + float(celda.y) * 0.5,
		float(celda.y) * SQRT3 * 0.5
	)
