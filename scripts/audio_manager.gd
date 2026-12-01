extends Node

# --- NODOS EXISTENTES DE EFECTOS ---
@onready var start: AudioStreamPlayer = $Start
@onready var welldone: AudioStreamPlayer = $Welldone
@onready var prize: AudioStreamPlayer = $Prize
@onready var fail1: AudioStreamPlayer = $Fail1
@onready var ok: AudioStreamPlayer = $Ok

# --- CONTROL DE ESTADO GLOBAL ---
var music_enabled: bool = true
var sfx_enabled: bool = true

# Música de fondo de las escenas title/options.
const TITLE_BGM: AudioStream = preload("res://assets/sounds/themes/observatorio2.ogg")

# Volumen de efectos de sonido (wav): +20% respecto al nominal (1.0).
const SFX_VOLUME_DB: float = linear_to_db(1.2)
# Volumen de música de fondo (ogg): -20% respecto al anterior (0.4 → 0.32).
const MUSIC_VOLUME_DB: float = linear_to_db(0.32)

# Un theme por minijuego. Se cargan bajo demanda y se cachean.
const THEME_PATHS := {
	"juego": "res://assets/sounds/themes/observatorio1.ogg",
}

var _theme_cache := {}

# Themes de juego cargados desde assets/sounds/themes/ (selección aleatoria en partida)
var temas_juego: Array[AudioStream] = []
var tema_actual: AudioStream = null

# Player para la música de fondo (vive en este autoload, por eso
# la música continúa sin cortes entre title <-> options).
var bgm_player: AudioStreamPlayer

func _ready() -> void:
	# 1. Inicializamos el reproductor de música de fondo
	bgm_player = AudioStreamPlayer.new()
	# Música al 65% (0 dB = 100%).
	bgm_player.volume_db = MUSIC_VOLUME_DB
	# La pausa del juego (árbol pausado) no debe interrumpir la música.
	bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(bgm_player)
	# Reanudar en bucle cuando el track finaliza.
	bgm_player.finished.connect(_on_bgm_finished)

	# 2. Leemos el estado persistente guardado en save_manager
	music_enabled = save_manager.obtener_opcion_audio("music_enabled", true)
	sfx_enabled = save_manager.obtener_opcion_audio("sfx_enabled", true)

	# 3. Cargamos los themes de juego desde la carpeta
	_cargar_temas_juego()

	# Aplicamos volumen a los efectos de sonido (+20%).
	for jugador in [start, welldone, prize, ok, fail1]:
		jugador.volume_db = SFX_VOLUME_DB


# ==========================================
# GESTIÓN DE MÚSICA DE FONDO (BGM)
# ==========================================

func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	save_manager.guardar_opcion_audio("music_enabled", enabled) # Guarda en el JSON

	if bgm_player == null or bgm_player.stream == null:
		return

	if enabled:
		bgm_player.stream_paused = false
		if not bgm_player.playing:
			bgm_player.play()
	else:
		bgm_player.stream_paused = true

## Asegura que suene el tema de title/options.
## Si ya está sonando, no lo reinicia (continuidad title <-> options).
## Si la música está desactivada, lo deja preparado pero pausado.
func ensure_title_bgm() -> void:
	_activar_bgm(TITLE_BGM)

## Asegura que suene el theme del minijuego indicado (por defecto el actual).
## Corta main_theme al entrar al juego; suena en selección de niveles y en partida.
## Si ya está sonando, no lo reinicia. Sin theme para el id: no toca lo que suena.
func ensure_game_bgm(id_juego: String = "") -> void:
	if id_juego == "":
		id_juego = save_manager.juego_actual_seleccionado
	var theme := _obtener_theme(id_juego)
	if theme == null:
		return
	_activar_bgm(theme)

func _cargar_temas_juego() -> void:
	temas_juego.clear()
	var dir := DirAccess.open("res://assets/sounds/themes/")
	if dir == null:
		push_warning("AudioManager: no se pudo abrir la carpeta de themes")
		return
	dir.list_dir_begin()
	var archivo := dir.get_next()
	while archivo != "":
		var es_ogg := archivo.get_extension().to_lower() == "ogg"
		var es_ogg_import := archivo.to_lower().ends_with(".ogg.import")
		if es_ogg or es_ogg_import:
			var nombre := archivo.replace(".import", "")
			var ruta := "res://assets/sounds/themes/" + nombre
			if ResourceLoader.exists(ruta):
				var stream := load(ruta) as AudioStream
				if stream != null and not temas_juego.has(stream):
					temas_juego.append(stream)
		archivo = dir.get_next()
	dir.list_dir_end()

## Reproduce un theme aleatorio de la carpeta en el reproductor de BGM.
func play_theme_aleatorio() -> void:
	if temas_juego.is_empty():
		return
	var stream := temas_juego.pick_random() as AudioStream
	_activar_bgm(stream)
	tema_actual = stream

## Detiene la música de fondo del juego.
func detener_bgm() -> void:
	if bgm_player:
		bgm_player.stop()
		bgm_player.stream = null
	tema_actual = null

func _obtener_theme(id_juego: String) -> AudioStream:
	if not THEME_PATHS.has(id_juego):
		return null
	if _theme_cache.has(id_juego):
		return _theme_cache[id_juego] as AudioStream
	var ruta: String = str(THEME_PATHS[id_juego])
	if not ResourceLoader.exists(ruta):
		push_warning("AudioManager: sin theme para juego '%s' (%s)" % [id_juego, ruta])
		return null
	var stream := load(ruta) as AudioStream
	if stream != null:
		_theme_cache[id_juego] = stream
	return stream

func _activar_bgm(stream: AudioStream) -> void:
	if bgm_player == null or stream == null:
		return
	if bgm_player.stream != stream:
		bgm_player.stream = stream
		bgm_player.stream_paused = false
		if music_enabled:
			bgm_player.play()
		return
	if music_enabled:
		bgm_player.stream_paused = false
		if not bgm_player.playing:
			bgm_player.play()
	else:
		bgm_player.stream_paused = true

func _on_bgm_finished() -> void:
	# Bucle: al finalizar el track, comenzar otra vez (solo si la música está activada).
	if bgm_player == null or bgm_player.stream == null:
		return
	if music_enabled:
		bgm_player.play()

func play_bgm(stream: AudioStream) -> void:
	if stream == null:
		return

	bgm_player.stream = stream
	bgm_player.stream_paused = false
	if music_enabled:
		bgm_player.play()


# ==========================================
# GESTIÓN DE EFECTOS DE SONIDO (SFX)
# ==========================================

func set_sfx_enabled(enabled: bool) -> void:
	sfx_enabled = enabled
	save_manager.guardar_opcion_audio("sfx_enabled", enabled) # Guarda en el JSON

func play_start() -> void:
	if sfx_enabled and start:
		start.play()

func play_welldone() -> void:
	if sfx_enabled and welldone:
		welldone.play()

func play_prize() -> void:
	if sfx_enabled and prize:
		prize.play()


func play_ok() -> void:
	if sfx_enabled and ok:
		ok.play()


func play_fail() -> void:
	if sfx_enabled and fail1:
		fail1.play()
