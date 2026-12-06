extends Node

signal status_changed
signal signaling_code_ready(kind: String, code: String)
signal house_selection_requested(county_ids: Array)

const STUN_SERVERS := [{"urls": ["stun:stun.l.google.com:19302"]}]
const MAX_CLIENTS := 5
var mode := "offline"
var status := "オフライン"
var local_peer_id := 1
var local_house_id := ""
var local_ready := false
var _connections: Dictionary = {}
var _channels: Dictionary = {}
var _remote_ready: Dictionary = {}
var _sequence := 0
var _last_sequence: Dictionary = {}
var _game_started := false
var _hello_sent: Dictionary = {}

func _process(_delta: float) -> void:
	for peer_id in _connections.keys():
		var connection: Object = _connections[peer_id]
		connection.call("poll")
		var peer_state := int(connection.call("get_connection_state"))
		if mode == "host" and peer_state >= 4:
			_drop_peer(int(peer_id))
			continue
		if mode == "client" and peer_state >= 4:
			mode = "disconnected"
			local_ready = false
			_set_status("ホストとの接続が切れました。ホストの再接続または再参加が必要です。")
		if connection.call("get_gathering_state") == 2 and connection.get_meta("signal_pending", false):
			connection.set_meta("signal_pending", false)
			var kind := str(connection.get_meta("signal_kind", ""))
			var code := _encode({"kind":kind,"peer_id":int(peer_id),"sdp":str(connection.get_meta("sdp", "")),"candidates":connection.get_meta("candidates", [])})
			signaling_code_ready.emit(kind, code)
		var channel: Object = _channels.get(peer_id)
		if channel == null: continue
		channel.call("poll")
		if mode == "client" and int(channel.call("get_ready_state")) == 1 and not _hello_sent.has(peer_id):
			_hello_sent[peer_id] = true
			_send(int(peer_id), {"type":"hello"})
		while int(channel.call("get_available_packet_count")) > 0:
			var packet: PackedByteArray = channel.call("get_packet")
			var message = bytes_to_var(packet)
			if message is Dictionary: _handle_packet(int(peer_id), message)

func start_host() -> bool:
	if not ClassDB.class_exists("WebRTCPeerConnection") or not ClassDB.class_exists("WebRTCDataChannel"):
		_set_status("この実行環境にWebRTCがありません。Web版またはGodot 4対応WebRTC拡張が必要です。")
		return false
	_close_all()
	mode = "host"
	local_peer_id = 1
	local_house_id = GameState.player_house_id
	GameState.network_multiplayer = true
	GameState.human_house_ids = [local_house_id]
	_remote_ready.clear()
	_remote_ready[1] = false
	local_ready = false
	_game_started = false
	_set_status("ホスト待機中。参加者から届いた招待コードを受け付けてください。")
	return true

func accept_offer(code: String) -> bool:
	var data = _decode(code)
	if mode != "host" or not data is Dictionary or str(data.get("kind", "")) != "offer": return false
	if _connections.size() >= MAX_CLIENTS: _set_status("参加人数の上限（6人）です。"); return false
	var peer_id := int(data.get("peer_id", 0))
	if peer_id < 2 or _connections.has(peer_id): return false
	var connection := _new_connection(peer_id, false)
	if connection == null: return false
	if connection.call("set_remote_description", str(data.sdp), "offer") != OK: return false
	_add_candidates(connection, data.get("candidates", []))
	connection.set_meta("answer_after_remote", true)
	_set_status("参加者%dの応答を作成中…" % peer_id)
	return true

func start_client_offer() -> bool:
	if not ClassDB.class_exists("WebRTCPeerConnection") or not ClassDB.class_exists("WebRTCDataChannel"):
		_set_status("この実行環境にWebRTCがありません。Web版またはGodot 4対応WebRTC拡張が必要です。")
		return false
	_close_all()
	mode = "client"
	local_peer_id = randi_range(2000, 2000000000)
	local_house_id = ""
	local_ready = false
	var connection := _new_connection(1, true)
	if connection == null: return false
	var result: int = connection.call("create_offer")
	if result != OK: _set_status("招待コードを作成できませんでした。"); return false
	_set_status("接続用コードを作成中…")
	return true

func accept_answer(code: String) -> bool:
	var data = _decode(code)
	if mode != "client" or not data is Dictionary or str(data.get("kind", "")) != "answer": return false
	var connection: Object = _connections.get(1)
	if connection == null or int(data.get("peer_id", 0)) != local_peer_id: return false
	if connection.call("set_remote_description", str(data.sdp), "answer") != OK: return false
	_add_candidates(connection, data.get("candidates", []))
	_set_status("ホストへの接続を確立中…")
	return true

func _new_connection(peer_id: int, create_channel: bool) -> Object:
	var connection: Object = ClassDB.instantiate("WebRTCPeerConnection")
	if connection == null: return null
	var config := {"iceServers": STUN_SERVERS}
	if connection.call("initialize", config) != OK: return null
	connection.set_meta("candidates", [])
	connection.connect("session_description_created", func(type: String, sdp: String):
		connection.set_meta("sdp", sdp)
		connection.set_meta("signal_kind", "offer" if type == "offer" else "answer")
		connection.call("set_local_description", type, sdp)
		connection.set_meta("signal_pending", true))
	connection.connect("ice_candidate_created", func(mid: String, index: int, candidate: String):
		var candidates: Array = connection.get_meta("candidates", [])
		candidates.append({"mid":mid,"index":index,"candidate":candidate})
		connection.set_meta("candidates", candidates))
	connection.connect("data_channel_received", func(channel: Object): _register_channel(peer_id, channel))
	_connections[peer_id] = connection
	if create_channel:
		var channel: Object = connection.call("create_data_channel", "miuchi", {"id":1,"negotiated":false,"ordered":true})
		_register_channel(peer_id, channel)
	if mode == "host":
		connection.set_meta("offer_received", true)
	return connection

func _register_channel(peer_id: int, channel: Object) -> void:
	if channel == null: return
	_channels[peer_id] = channel
	_set_status("参加者%dの通信路を準備中…" % peer_id)

func _add_candidates(connection: Object, candidates: Array) -> void:
	for item in candidates:
		if item is Dictionary:
			connection.call("add_ice_candidate", str(item.get("mid", "0")), int(item.get("index", 0)), str(item.get("candidate", "")))

func _encode(value: Dictionary) -> String:
	return Marshalls.raw_to_base64(var_to_bytes(value))

func _decode(code: String) -> Variant:
	var raw := Marshalls.base64_to_raw(code.strip_edges())
	if raw.is_empty(): return null
	return bytes_to_var(raw)

func _send(peer_id: int, message: Dictionary) -> bool:
	var channel: Object = _channels.get(peer_id)
	if channel == null or int(channel.call("get_ready_state")) != 1: return false
	return int(channel.call("put_packet", var_to_bytes(message))) == OK

func _broadcast(message: Dictionary) -> void:
	for peer_id in _channels: _send(int(peer_id), message)

func _handle_packet(peer_id: int, message: Dictionary) -> void:
	match str(message.get("type", "")):
		"hello":
			if mode == "host":
				_send(peer_id, {"type":"lobby","snapshot":GameState.network_snapshot(),"counties":_available_counties()})
		"lobby":
			if mode == "client":
				GameState.apply_network_snapshot(message.get("snapshot", {}), "")
				_set_status("領地と領主を選んで参加してください。")
				house_selection_requested.emit(message.get("counties", []))
		"claim":
			if mode == "host": _claim_house(peer_id, message)
		"snapshot":
			if mode == "client": GameState.apply_network_snapshot(message.get("snapshot", {}), local_house_id)
		"action":
			if mode == "host": _receive_action(peer_id, message)
		"ready":
			if mode == "host":
				if not GameState.houses.has("h_net_%d" % peer_id): return
				_remote_ready[peer_id] = true
				_check_ready()
		"notice": _set_status(str(message.get("text", "接続中")))
		"assigned":
			if mode == "client":
				local_house_id = str(message.get("house_id", ""))
				_set_status("%s家として参加しました。" % GameState.houses.get(local_house_id, {}).get("name", "領主"))

func _available_counties() -> Array:
	var result: Array = []
	for id in GameState.counties:
		var already_claimed := false
		for human_house in GameState.human_house_ids:
			if GameState.house_of(str(GameState.counties[id].holder)) == human_house: already_claimed = true
		if not already_claimed: result.append(str(id))
	result.sort()
	return result

func claim_lord(county_id: String, ruler_name: String, house_name: String, sex: String) -> bool:
	if mode != "client" or county_id == "": return false
	return _send(1, {"type":"claim","county_id":county_id,"ruler_name":ruler_name,"house_name":house_name,"sex":sex})

func _claim_house(peer_id: int, message: Dictionary) -> void:
	var county_id := str(message.get("county_id", ""))
	if not GameState.counties.has(county_id) or not _available_counties().has(county_id): return
	var house_id := GameState.create_network_player(county_id, peer_id, str(message.get("ruler_name", "領主")), str(message.get("house_name", "新しき家")), str(message.get("sex", "M")))
	if house_id == "": return
	_remote_ready[peer_id] = false
	_game_started = true
	_send(peer_id, {"type":"assigned","house_id":house_id})
	_broadcast_snapshot()
	_send(peer_id, {"type":"notice","text":"%s家として参加しました。全員の準備完了で年が進みます。" % GameState.houses[house_id].name})
	_set_status("%s家が参加。準備完了を待っています。" % GameState.houses[house_id].name)

func submit_player_command(command: Dictionary) -> bool:
	if mode == "offline": return GameState.execute_player_command(command)
	if mode == "client":
		_sequence += 1
		return _send(1, {"type":"action","sequence":_sequence,"command":command})
	if mode == "host":
		if local_ready: return false
		if not GameState.execute_command(local_house_id, command): return false
		_broadcast_snapshot()
		return true
	return false

func _receive_action(peer_id: int, message: Dictionary) -> void:
	if bool(_remote_ready.get(peer_id, false)): return
	var sequence := int(message.get("sequence", 0))
	if sequence <= int(_last_sequence.get(peer_id, 0)): return
	_last_sequence[peer_id] = sequence
	var house_id := "h_net_%d" % peer_id
	if not GameState.houses.has(house_id): return
	var command: Dictionary = message.get("command", {})
	if str(command.get("type", "")) in ["advance_year", "event"]: return
	if GameState.execute_command(house_id, command): _broadcast_snapshot()

func mark_ready() -> void:
	if mode == "offline":
		GameState.execute_player_command({"type":"advance_year"})
	elif mode == "client":
		if local_house_id == "" or local_ready: return
		if not _send(1, {"type":"ready"}): return
		local_ready = true
		_set_status("準備完了。ホストが全員の準備を待っています。")
	elif mode == "host":
		local_ready = true
		_remote_ready[1] = true
		_check_ready()

func _check_ready() -> void:
	if not _game_started or _remote_ready.is_empty(): return
	for value in _remote_ready.values():
		if not value: return
	_remote_ready.clear()
	for peer_id in _connections:
		if _channels.has(peer_id) and GameState.houses.has("h_net_%d" % int(peer_id)):
			_remote_ready[int(peer_id)] = false
	_remote_ready[1] = false
	local_ready = false
	GameState.advance_year()
	_broadcast_snapshot()
	_set_status("%d年。次のターンの行動を受け付けています。" % GameState.year)

func _broadcast_snapshot() -> void:
	_broadcast({"type":"snapshot","snapshot":GameState.network_snapshot()})

func _close_all() -> void:
	for channel in _channels.values():
		if channel != null: channel.call("close")
	for connection in _connections.values():
		if connection != null: connection.call("close")
	_connections.clear()
	_channels.clear()
	_hello_sent.clear()
	_last_sequence.clear()

func _drop_peer(peer_id: int) -> void:
	if _channels.has(peer_id):
		var channel: Object = _channels[peer_id]
		if channel != null: channel.call("close")
		_channels.erase(peer_id)
	if _connections.has(peer_id):
		var connection: Object = _connections[peer_id]
		if connection != null: connection.call("close")
		_connections.erase(peer_id)
	_remote_ready.erase(peer_id)
	var house_id := "h_net_%d" % peer_id
	GameState.human_house_ids.erase(house_id)
	_set_status("参加者%dが切断しました。その家はCPUが引き継ぎます。" % peer_id)

func _set_status(value: String) -> void:
	status = value
	status_changed.emit()

func disconnect_session() -> void:
	_close_all()
	mode = "offline"
	local_peer_id = 1
	local_house_id = ""
	local_ready = false
	GameState.network_multiplayer = false
	GameState.human_house_ids = [GameState.player_house_id]
	_set_status("オフライン")
