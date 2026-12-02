extends RefCounted
class_name ComboPuntos

const BASE_PUNTOS_FICHA: int = 100
const VENTANA_COMBO_SEG: float = 2.0

const TABLA_COMBOS: Array[Dictionary] = [
	{ "combo": 2, "multiplicador": 1.0, "clave": "combo_2" },
	{ "combo": 3, "multiplicador": 1.3, "clave": "combo_3" },
	{ "combo": 4, "multiplicador": 1.7, "clave": "combo_4" },
	{ "combo": 5, "multiplicador": 2.2, "clave": "combo_5" },
	{ "combo": 6, "multiplicador": 2.8, "clave": "combo_6" },
	{ "combo": 7, "multiplicador": 3.5, "clave": "combo_7" },
	{ "combo": 8, "multiplicador": 4.4, "clave": "combo_8" },
	{ "combo": 9, "multiplicador": 5.6, "clave": "combo_9" },
	{ "combo": 10, "multiplicador": 7.2, "clave": "combo_10" },
	{ "combo": 11, "multiplicador": 9.2, "clave": "combo_11" },
	{ "combo": 12, "multiplicador": 11.6, "clave": "combo_12" },
	{ "combo": 13, "multiplicador": 14.4, "clave": "combo_13" },
	{ "combo": 14, "multiplicador": 17.6, "clave": "combo_14" },
	{ "combo": 15, "multiplicador": 21.2, "clave": "combo_15" },
	{ "combo": 16, "multiplicador": 25.2, "clave": "combo_16" },
	{ "combo": 17, "multiplicador": 29.6, "clave": "combo_17" },
	{ "combo": 18, "multiplicador": 34.4, "clave": "combo_18" },
	{ "combo": 19, "multiplicador": 39.6, "clave": "combo_19" },
	{ "combo": 20, "multiplicador": 45.2, "clave": "combo_20" },
]

static func obtener_config_combo(cantidad_fichas: int) -> Dictionary:
	var nivel := clampi(cantidad_fichas, 2, 20)
	return TABLA_COMBOS[nivel - 2]

static func calcular_puntos_combo(cantidad_fichas: int) -> Dictionary:
	var config := obtener_config_combo(cantidad_fichas)
	var fichas_validas := maxi(2, cantidad_fichas)
	var puntos := int(round(float(fichas_validas) * float(BASE_PUNTOS_FICHA) * float(config["multiplicador"])))
	var clave := str(config["clave"])
	return {
		"puntos": puntos,
		"multiplicador": float(config["multiplicador"]),
		"etiqueta": game_manager.obtener_texto(clave, clave),
	}

static func contador_tras_inactividad(segundos: float, contador_actual: int) -> int:
	return 0 if segundos > VENTANA_COMBO_SEG else contador_actual

static func verificar_reglas() -> void:
	assert(int(calcular_puntos_combo(2)["puntos"]) == 200)
	assert(int(calcular_puntos_combo(10)["puntos"]) == 7200)
	assert(int(calcular_puntos_combo(16)["puntos"]) == 40320)
	assert(int(calcular_puntos_combo(20)["puntos"]) == 90400)
	assert(contador_tras_inactividad(2.01, 5) == 0)
	assert(contador_tras_inactividad(2.0, 5) == 5)
