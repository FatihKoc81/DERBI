extends Node
## Internet-only relay. No manual IP, LAN discovery or fake opponents.
signal changed
signal started(config: Dictionary)
signal remote_snapshot(snapshot: Dictionary)
const ACTIONS := ["pass_ball", "shoot", "lob", "through_ball", "switch_player", "sprint", "finesse", "skill", "right_trigger", "camera", "pause"]
const RELAY_CONFIG := "res://online_relay.cfg"
const RATE := 20.0
var ws: WebSocketPeer
var code := ""
var token := ""
var seat := -1
var connected := false
var active := false
var paired := false
var status := ""
var ping_ms := -1
var _intent := false
var _started := false
var _retry_at := 0
var _deadline := 0
var _next_ping := 0
var _sent_hello := false
var _seq := 0
var _rx_seq := -1
var _next_input := 0
var _next_state := 0
var _last_remote := 0
var _last_snapshot_at := 0
var remote_buttons := 0
var remote_pressed := 0
var remote_released := 0
var remote_stick := Vector2.ZERO
var _pending_press := 0
var _pending_release := 0
var _current_buttons := 0
var _local_stick := Vector2.ZERO
var config := {}
var last_snapshot := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func relay_url() -> String:
	# CI only override; Android production builds use a packaged HTTPS WSS endpoint.
	if not OS.has_feature("android"):
		var e := OS.get_environment("DERBI_ONLINE_RELAY")
		if e.begins_with("ws://127.0.0.1:") or e.begins_with("wss://"):
			return e.trim_suffix("/")
	var c := ConfigFile.new()
	if c.load(RELAY_CONFIG) != OK:
		return ""
	var url: String = c.get_value("online", "relay", "")
	return url.trim_suffix("/") if url.begins_with("wss://") else ""

func room_code() -> String:
	return Crypto.new().generate_random_bytes(10).hex_encode().to_upper()

func valid_code(value: String) -> bool:
	if value.length() != 20:
		return false
	for ch in value:
		if not ch in "0123456789ABCDEF":
			return false
	return true

func create_room() -> void:
	open_room(room_code(), 0)

func open_room(value: String, role: int) -> void:
	leave()
	code = value.strip_edges().replace("-", "").replace(" ", "").to_upper()
	if not valid_code(code) or not role in [0, 1]:
		status = "Geçerli oda kodunu girin."
		changed.emit()
		return
	if relay_url().is_empty():
		status = "Online sunucu henüz yapılandırılmadı."
		changed.emit()
		return
	seat = role
	token = Crypto.new().generate_random_bytes(32).hex_encode()
	_intent = true
	_deadline = Time.get_ticks_msec() + 20000
	_connect()

func _connect() -> void:
	ws = WebSocketPeer.new()
	ws.inbound_buffer_size = 65536
	ws.outbound_buffer_size = 65536
	ws.max_queued_packets = 64
	_sent_hello = false
	connected = false
	paired = false
	_rx_seq = -1
	status = "Sunucuya bağlanılıyor…"
	changed.emit()
	var err := ws.connect_to_url(relay_url() + "/derbi/v1/rooms/" + code)
	if err != OK:
		ws = null
		_retry_at = Time.get_ticks_msec() + 1500

func _send(m: Dictionary) -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(m))

func leave() -> void:
	if ws:
		_send({"t": "leave"})
		ws.close()
	ws = null
	_intent = false
	_started = false
	active = false
	connected = false
	paired = false
	seat = -1
	token = ""
	code = ""
	ping_ms = -1
	config.clear()
	last_snapshot.clear()
	_seq = 0
	_rx_seq = -1
	_reset_input()
	status = ""
	changed.emit()

func try_start(home: int, away: int) -> void:
	if seat == 0 and connected and paired and not _started and home != away:
		_send({"t": "start", "config": {"home": home, "away": away}})

func _reset_input() -> void:
	remote_buttons = 0
	remote_pressed = 0
	remote_released = 0
	remote_stick = Vector2.ZERO
	_pending_press = 0
	_pending_release = 0
	_current_buttons = 0
	_local_stick = Vector2.ZERO
	_last_remote = 0
	_last_snapshot_at = 0

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if not _intent:
		return
	if ws == null:
		if now > _deadline:
			_intent = false
			status = "Bağlantı kurulamadı. Ana menüden tekrar deneyin."
			changed.emit()
		elif now >= _retry_at:
			_connect()
		return
	ws.poll()
	match ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _sent_hello:
				_sent_hello = true
				_send({"t": "hello", "v": 1, "seat": seat, "token": token})
			while ws and ws.get_available_packet_count() > 0:
				var m = JSON.parse_string(ws.get_packet().get_string_from_utf8())
				if m is Dictionary:
					_receive(m)
			if ws and connected and now >= _next_ping:
				_next_ping = now + 2000
				_send({"t": "ping", "stamp": now})
		WebSocketPeer.STATE_CLOSING, WebSocketPeer.STATE_CLOSED:
			ws = null
			_reset_input()
			if connected or paired:
				_deadline = now + 30000
			connected = false
			paired = false
			_retry_at = now + 1500
			status = "Bağlantı kesildi. Yeniden bağlanılıyor…"
			changed.emit()
		_:
			if now > _deadline:
				ws.close()
	if seat == 0 and _last_remote > 0 and now - _last_remote > 750:
		remote_released |= remote_buttons
		remote_buttons = 0
		remote_stick = Vector2.ZERO

func _receive(m: Dictionary) -> void:
	match str(m.get("t", "")):
		"welcome":
			connected = true
			status = "Rakip bekleniyor..."
			_deadline = Time.get_ticks_msec() + 30000
			if bool(m.get("started", false)):
				_send({"t": "resume"})
			changed.emit()
		"presence":
			paired = int(m.get("connected", 0)) == 2
			if not paired:
				_reset_input()
			status = "İki gerçek oyuncu bağlı." if paired else "Rakip bekleniyor (oyun duraklatıldı)."
			changed.emit()
		"start", "resume":
			var c: Dictionary = m.get("config", {})
			if c.has("home") and c.has("away") and not _started:
				config = c
				_started = true
				active = true
				started.emit(c)
		"input":
			if seat != 0 or not active or int(m.get("seq", -1)) <= _rx_seq:
				return
			_rx_seq = int(m.seq)
			var a: Array = m.get("stick", [0.0, 0.0])
			remote_stick = Vector2(float(a[0]), float(a[1])).limit_length()
			remote_buttons = int(m.get("buttons", 0))
			remote_pressed |= int(m.get("pressed", 0))
			remote_released |= int(m.get("released", 0))
			_last_remote = Time.get_ticks_msec()
		"state":
			if seat != 1 or not active or int(m.get("seq", -1)) <= _rx_seq:
				return
			_rx_seq = int(m.seq)
			last_snapshot = m.get("snapshot", {})
			_last_snapshot_at = Time.get_ticks_msec()
			remote_snapshot.emit(last_snapshot)
		"pong":
			ping_ms = maxi(0, Time.get_ticks_msec() - int(m.get("stamp", 0)))
			changed.emit()
		"ended", "error":
			status = "Rakip odadan ayrıldı." if str(m.t) == "ended" else "Online oda: " + str(m.get("message", "bağlantı hatası"))
			_intent = false
			connected = false
			paired = false
			_reset_input()
			if ws: ws.close()
			changed.emit()

func action_bit(action: String) -> int:
	var idx := ACTIONS.find(action)
	return 1 << idx if idx >= 0 else 0

func remote_action(action: String, kind := 0) -> bool:
	var mask := remote_pressed if kind > 0 else (remote_released if kind < 0 else remote_buttons)
	return (mask & action_bit(action)) != 0

func flush_remote_edges() -> void:
	remote_pressed = 0
	remote_released = 0

func capture_local(stick: Vector2) -> void:
	if seat != 1 or not active:
		return
	var now := Time.get_ticks_msec()
	var bits := 0
	for i in ACTIONS.size():
		var bit := 1 << i
		var action: String = ACTIONS[i]
		if Input.is_action_pressed(action): bits |= bit
		if Input.is_action_just_pressed(action): _pending_press |= bit
		if Input.is_action_just_released(action): _pending_release |= bit
	_pending_press |= bits & ~_current_buttons
	_pending_release |= _current_buttons & ~bits
	_current_buttons = bits
	_local_stick = stick.limit_length()
	if paired and connected and now >= _next_input:
		_next_input = now + roundi(1000.0 / RATE)
		_seq += 1
		_send({"t": "input", "seq": _seq, "stick": [_local_stick.x, _local_stick.y], "buttons": bits, "pressed": _pending_press, "released": _pending_release})
		_pending_press = 0
		_pending_release = 0

func game_ready() -> bool:
	return connected and paired and (seat != 0 or (_last_remote > 0 and Time.get_ticks_msec() - _last_remote < 1600))

func snapshot_due() -> bool:
	return active and seat == 0 and connected and paired and Time.get_ticks_msec() >= _next_state

func send_snapshot(data: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	if seat != 0 or not active or not connected or not paired or now < _next_state:
		return
	_next_state = now + roundi(1000.0 / RATE)
	_seq += 1
	_send({"t": "state", "seq": _seq, "snapshot": data})
