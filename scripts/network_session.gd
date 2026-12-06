extends Node

signal status_changed
signal room_code_ready(code: String)
signal house_selection_requested(county_ids: Array)

const SIGNALING_URL := "wss://miuchi-p2p-signal-kurono966.onrender.com"
const STUN_SERVERS := {
	"iceServers": [
		{"urls":["stun:stun.l.google.com:19302"]},
		{"urls":["stun:stun1.l.google.com:19302"]}
	]
}
const MAX_CLIENTS := 5
const SIGNAL_TIMEOUT_SECONDS := 180.0
const KEEPALIVE_SECONDS := 25.0

var mode := "offline"
var status := "オフライン"
var local_peer_id := 1
var local_house_id := ""
var local_ready := false
var room_code := ""

var _socket: WebSocketPeer
var _signal_request: Dictionary = {}
var _request_sent := false
var _signal_elapsed := 0.0
var _keepalive_elapsed := 0.0
var _peer_connections: Dictionary = {}
var _rtc_peer: Object
var _remote_ready: Dictionary = {}
var _last_sequence: Dictionary = {}
var _game_started := false
var _sent_lobby: Dictionary = {}

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _process(delta: float) -> void:
	if _socket != null:
		_socket.poll()
		if _socket.get_ready_state() == WebSocketPeer.STATE_OPEN and not _request_sent:
			_request_sent = true
			_socket.send_text(JSON.stringify(_signal_request))
		if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED and mode in ["host_pending", "client_pending", "host", "client"]:
			_socket = null
			_prune_unconnected_peers()
			if not _has_active_p2p(): _fail("シグナリングサーバーとの接続が切れました。")
			else: _set_status("シグナリング接続が切れました。確立済みのP2P通信は継続します。")
		while _socket != null and _socket.get_available_packet_count() > 0:
			var packet := _socket.get_packet()
			_handle_signaling_message(packet.get_string_from_utf8())
		if _socket != null and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN and mode in ["host", "client"]:
			_keepalive_elapsed += delta
			if _keepalive_elapsed >= KEEPALIVE_SECONDS:
				_keepalive_elapsed = 0.0
				_send_signaling({"type":"ping"})
		if mode in ["host_pending", "client_pending"]:
			_signal_elapsed += delta
			if _signal_elapsed >= SIGNAL_TIMEOUT_SECONDS:
				_fail("シグナリングサーバーへの接続がタイムアウトしました。")
	if _rtc_peer != null:
		_rtc_peer.call("poll")
	for peer_id in _peer_connections:
		var connection: Object = _peer_connections[peer_id]
		if connection != null and not OS.has_feature("web"):
			connection.call("poll")

func start_host() -> bool:
	if not GameState.campaign_started or GameState.campaign_status != "active":
		_set_status("先に領主を作成して年代記を開始してください。")
		return false
	if not _webrtc_available(): return false
	_reset_session()
	mode = "host_pending"
	local_peer_id = 1
	local_house_id = GameState.player_house_id
	GameState.network_multiplayer = true
	GameState.human_house_ids = [local_house_id]
	_game_started = true
	_remote_ready = {1:false}
	_open_signaling_socket({"type":"create_room"})
	_set_status("招待部屋を作成しています…")
	return true

func join_room(code: String) -> bool:
	var clean_code := code.strip_edges().to_upper()
	if clean_code.length() < 6 or clean_code.length() > 10:
		_set_status("招待コードを確認してください。")
		return false
	if not _webrtc_available(): return false
	_reset_session()
	mode = "client_pending"
	local_peer_id = 2
	local_house_id = ""
	local_ready = false
	_open_signaling_socket({"type":"join_room","room_code":clean_code})
	_set_status("招待部屋に接続しています…")
	return true

func _webrtc_available() -> bool:
	if ClassDB.class_exists("WebRTCPeerConnection") and ClassDB.class_exists("WebRTCMultiplayerPeer"):
		return true
	_set_status("この実行環境にWebRTCがありません。ブラウザ版でお試しください。")
	return false

func _open_signaling_socket(request: Dictionary) -> void:
	_socket = WebSocketPeer.new()
	_signal_request = request
	_request_sent = false
	_signal_elapsed = 0.0
	var result: int = _socket.connect_to_url(SIGNALING_URL)
	if result != OK: _fail("シグナリングサーバーに接続できません (%s)。" % error_string(result))

func _handle_signaling_message(message_text: String) -> void:
	var message = JSON.parse_string(message_text)
	if not message is Dictionary: return
	match str(message.get("type", "")):
		"room_created":
			if mode != "host_pending": return
			room_code = str(message.get("room_code", ""))
			mode = "host"
			_rtc_peer = ClassDB.instantiate("WebRTCMultiplayerPeer")
			var host_result: int = _rtc_peer.call("create_server")
			if host_result != OK: _fail("P2Pホストを開始できません (%s)。" % error_string(host_result)); return
			multiplayer.multiplayer_peer = _rtc_peer
			room_code_ready.emit(room_code)
			_set_status("招待部屋を作成しました。コードを参加者に共有してください。")
		"room_joined":
			if mode != "client_pending": return
			local_peer_id = int(message.get("peer_id", 2))
			mode = "client"
			_rtc_peer = ClassDB.instantiate("WebRTCMultiplayerPeer")
			var client_result: int = _rtc_peer.call("create_client", local_peer_id)
			if client_result != OK: _fail("P2P参加を開始できません (%s)。" % error_string(client_result)); return
			multiplayer.multiplayer_peer = _rtc_peer
			_set_status("ホストとのP2P接続を確立しています…")
		"peer_joined":
			if mode == "host": _create_host_peer(int(message.get("peer_id", 0)))
		"signaling_disconnected":
			if mode == "host": _set_status("参加者のシグナリング接続が終了しました。WebRTC接続を確認しています。")
		"host_disconnected":
			if mode == "client": _set_status("ホストが部屋を閉じました。")
		"signal":
			var from_id := int(message.get("from_peer", 0))
			if message.has("signal"): _apply_remote_signal(from_id, message.signal)
		"error": _set_status(str(message.get("message", "シグナリングサーバーエラー")))
		"pong": pass

func _create_host_peer(peer_id: int) -> void:
	if peer_id < 2 or peer_id > MAX_CLIENTS + 1 or _peer_connections.has(peer_id): return
	var connection: Object = ClassDB.instantiate("WebRTCPeerConnection")
	if connection == null: return
	if connection.call("initialize", STUN_SERVERS) != OK:
		_send_signaling({"type":"error","peer_id":peer_id,"message":"WebRTC初期化に失敗しました。"})
		return
	_peer_connections[peer_id] = connection
	_connect_peer_signals(peer_id, connection)
	var add_result: int = _rtc_peer.call("add_peer", connection, peer_id)
	if add_result != OK:
		_fail_peer(peer_id, "P2P接続を作成できませんでした (%s)。" % error_string(add_result))
		return
	var offer_result: int = connection.call("create_offer")
	if offer_result != OK: _fail_peer(peer_id, "接続情報を作成できませんでした (%s)。" % error_string(offer_result))

func _create_client_peer(host_peer_id: int = 1) -> void:
	if _peer_connections.has(host_peer_id): return
	var connection: Object = ClassDB.instantiate("WebRTCPeerConnection")
	if connection == null: return
	if connection.call("initialize", STUN_SERVERS) != OK:
		_fail("ホストとのWebRTC接続を初期化できません。")
		return
	_peer_connections[host_peer_id] = connection
	_connect_peer_signals(host_peer_id, connection)
	var add_result: int = _rtc_peer.call("add_peer", connection, host_peer_id)
	if add_result != OK: _fail("ホストとのP2P接続を開始できません (%s)。" % error_string(add_result))

func _connect_peer_signals(peer_id: int, connection: Object) -> void:
	connection.connect("session_description_created", func(type: String, sdp: String):
		var result: int = connection.call("set_local_description", type, sdp)
		if result != OK:
			_fail_peer(peer_id, "SDPを設定できません (%s)。" % error_string(result))
			return
		_send_signaling({"type":"signal","peer_id":peer_id,"signal":{"type":"sdp","sdp_type":type,"sdp":sdp}}))
	connection.connect("ice_candidate_created", func(mid: String, index: int, candidate: String):
		_send_signaling({"type":"signal","peer_id":peer_id,"signal":{"type":"ice","mid":mid,"index":index,"sdp":candidate}}))

func _apply_remote_signal(peer_id: int, signal_data: Variant) -> void:
	if not signal_data is Dictionary: return
	var connection: Object = _peer_connections.get(peer_id)
	if connection == null and mode == "client" and peer_id == 1:
		_create_client_peer(peer_id)
		connection = _peer_connections.get(peer_id)
	if connection == null: return
	match str(signal_data.get("type", "")):
		"sdp":
			var sdp_type := str(signal_data.get("sdp_type", ""))
			if sdp_type not in ["offer", "answer"]: return
			var result: int = connection.call("set_remote_description", sdp_type, str(signal_data.get("sdp", "")))
			if result != OK: _fail_peer(peer_id, "相手のSDPを適用できません (%s)。" % error_string(result))
		"ice":
			connection.call("add_ice_candidate", str(signal_data.get("mid", "0")), int(signal_data.get("index", 0)), str(signal_data.get("sdp", "")))

func _send_signaling(message: Dictionary) -> void:
	if _socket == null or _socket.get_ready_state() != WebSocketPeer.STATE_OPEN: return
	_socket.send_text(JSON.stringify(message))

func _on_peer_connected(peer_id: int) -> void:
	if mode == "host":
		var snapshot := GameState.network_snapshot()
		var free_counties: Array = _available_counties()
		rpc_id(peer_id, "_rpc_lobby", snapshot, free_counties)
		_set_status("参加者がP2P接続しました。領主の作成を待っています。")

func _on_connected_to_server() -> void:
	if mode == "client": _set_status("P2P接続完了。領地と領主を選んでください。")

func _on_connection_failed() -> void:
	if mode == "client": _set_status("ホストへのP2P接続に失敗しました。ネットワークを確認してください。")

func _on_server_disconnected() -> void:
	if mode == "client": _set_status("ホストとのP2P接続が切れました。")

func _on_peer_disconnected(peer_id: int) -> void:
	if mode == "host": _drop_peer(peer_id)

func _drop_peer(peer_id: int) -> void:
	if not _peer_connections.has(peer_id): return
	if _rtc_peer != null: _rtc_peer.call("remove_peer", peer_id)
	_peer_connections.erase(peer_id)
	_remote_ready.erase(peer_id)
	_last_sequence.erase(peer_id)
	_sent_lobby.erase(peer_id)
	var house_id := "h_net_%d" % peer_id
	GameState.human_house_ids.erase(house_id)
	_set_status("参加者が切断しました。その家はCPUが引き継ぎます。")
	_broadcast_snapshot()

func _available_counties() -> Array:
	var result: Array = []
	for county_id in GameState.counties:
		var reserved := false
		for house_id in GameState.human_house_ids:
			if GameState.house_of(str(GameState.counties[county_id].holder)) == house_id: reserved = true
		if not reserved: result.append(str(county_id))
	result.sort()
	return result

func submit_player_command(command: Dictionary) -> bool:
	if mode == "offline": return GameState.execute_player_command(command)
	if mode == "host":
		if local_ready or not GameState.execute_command(local_house_id, command): return false
		_broadcast_snapshot()
		return true
	if mode == "client":
		if local_house_id == "" or local_ready: return false
		_sequence += 1
		_rpc_action.rpc_id(1, _sequence, command)
		return true
	return false

var _sequence := 0

@rpc("authority", "call_remote", "reliable")
func _rpc_lobby(snapshot: Dictionary, county_ids: Array) -> void:
	if mode != "client": return
	GameState.apply_network_snapshot(snapshot, "")
	_set_status("招待部屋に参加しました。マップで本拠地を選んでください。")
	house_selection_requested.emit(county_ids)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_claim_lord(county_id: String, ruler_name: String, house_name: String, sex: String) -> void:
	if mode != "host" or not multiplayer.is_server(): return
	var peer_id := multiplayer.get_remote_sender_id()
	if peer_id < 2 or peer_id > MAX_CLIENTS + 1: return
	if not GameState.counties.has(county_id) or not _available_counties().has(county_id): return
	var house_id := GameState.create_network_player(county_id, peer_id, ruler_name, house_name, sex)
	if house_id == "": return
	_remote_ready[peer_id] = false
	_game_started = true
	_rpc_assigned.rpc_id(peer_id, house_id)
	_broadcast_snapshot()
	_set_status("%s家が参加しました。全員の準備完了を待っています。" % GameState.houses[house_id].name)

@rpc("authority", "call_remote", "reliable")
func _rpc_assigned(house_id: String) -> void:
	if mode != "client": return
	local_house_id = house_id
	GameState.player_house_id = house_id
	local_ready = false
	_set_status("%sとして参加しました。" % GameState.houses.get(house_id, {}).get("name", "領主"))

@rpc("authority", "call_remote", "reliable")
func _rpc_snapshot(snapshot: Dictionary) -> void:
	if mode == "client" and local_house_id != "":
		GameState.apply_network_snapshot(snapshot, local_house_id)

func claim_lord(county_id: String, ruler_name: String, house_name: String, sex: String) -> bool:
	if mode != "client" or county_id == "" or ruler_name.strip_edges().is_empty() or house_name.strip_edges().is_empty(): return false
	_rpc_claim_lord.rpc_id(1, county_id, ruler_name, house_name, sex)
	return true

@rpc("any_peer", "call_remote", "reliable")
func _rpc_action(sequence: int, command: Dictionary) -> void:
	if mode != "host" or not multiplayer.is_server(): return
	var peer_id := multiplayer.get_remote_sender_id()
	if not GameState.houses.has("h_net_%d" % peer_id) or bool(_remote_ready.get(peer_id, false)): return
	if sequence <= int(_last_sequence.get(peer_id, 0)): return
	_last_sequence[peer_id] = sequence
	if str(command.get("type", "")) in ["advance_year", "event"]: return
	if GameState.execute_command("h_net_%d" % peer_id, command):
		GameState.state_changed.emit()
		_broadcast_snapshot()

@rpc("any_peer", "call_remote", "reliable")
func _rpc_ready() -> void:
	if mode != "host" or not multiplayer.is_server(): return
	var peer_id := multiplayer.get_remote_sender_id()
	if GameState.houses.has("h_net_%d" % peer_id):
		_remote_ready[peer_id] = true
		_check_ready()

func mark_ready() -> void:
	if mode == "offline":
		GameState.execute_player_command({"type":"advance_year"})
	elif mode == "host":
		if local_ready: return
		local_ready = true
		_remote_ready[1] = true
		_check_ready()
	elif mode == "client":
		if local_ready or local_house_id == "": return
		local_ready = true
		_rpc_ready.rpc_id(1)
		_set_status("準備完了。ホストが全員の準備を待っています。")

func _check_ready() -> void:
	if not _game_started or _remote_ready.is_empty(): return
	for value in _remote_ready.values():
		if not value: return
	_remote_ready.clear()
	_remote_ready[1] = false
	for peer_id in _peer_connections:
		if GameState.houses.has("h_net_%d" % int(peer_id)): _remote_ready[int(peer_id)] = false
	local_ready = false
	GameState.advance_year()
	_broadcast_snapshot()
	_set_status("%d年。次のターンの行動を受け付けています。" % GameState.year)

func _broadcast_snapshot() -> void:
	if mode == "host": _rpc_snapshot.rpc(GameState.network_snapshot())

func _reset_session() -> void:
	_close_network()
	mode = "offline"
	status = "オフライン"
	local_peer_id = 1
	local_house_id = ""
	local_ready = false
	room_code = ""
	_peer_connections.clear()
	_remote_ready.clear()
	_last_sequence.clear()
	_sent_lobby.clear()
	_game_started = false
	_sequence = 0

func _close_network() -> void:
	if _socket != null:
		_socket.close()
		_socket = null
	if _rtc_peer != null:
		_rtc_peer.call("close")
		_rtc_peer = null
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_peer_connections.clear()

func disconnect_session() -> void:
	_reset_session()
	GameState.network_multiplayer = false
	GameState.human_house_ids = [GameState.player_house_id]
	_set_status("オフライン")

func _fail(message: String) -> void:
	_set_status(message)
	_close_network()
	mode = "offline"
	GameState.network_multiplayer = false
	GameState.human_house_ids = [GameState.player_house_id]

func _fail_peer(peer_id: int, message: String) -> void:
	_send_signaling({"type":"close_peer","peer_id":peer_id})
	_peer_connections.erase(peer_id)
	_set_status(message)

func _has_active_p2p() -> bool:
	if _rtc_peer == null: return false
	for connection in _peer_connections.values():
		if connection != null and int(connection.call("get_connection_state")) == 2: return true
	return false

func _prune_unconnected_peers() -> void:
	if _rtc_peer == null: return
	for peer_id in _peer_connections.keys():
		var connection: Object = _peer_connections[peer_id]
		if connection == null or int(connection.call("get_connection_state")) != 2:
			_rtc_peer.call("remove_peer", int(peer_id))
			_peer_connections.erase(peer_id)

func _set_status(value: String) -> void:
	status = value
	status_changed.emit()
