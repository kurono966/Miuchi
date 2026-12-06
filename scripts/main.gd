extends Control

const BG := Color("#171d20")
const PANEL := Color("#222b2e")
const GOLD := Color("#d5b46a")
const MUTED := Color("#9ea7a5")
var map_view: MapView
var info_label: RichTextLabel
var family_label: RichTextLabel
var log_label: RichTextLabel
var county_label: RichTextLabel
var save_button: Button
var load_button: Button
var invest_button: Button
var treasury_label: Label
var marriage_option: OptionButton
var marriage_button: Button
var campaign_label: Label
var advance_button: Button
var start_map_view: MapView
var start_county_label: RichTextLabel
var ruler_name_input: LineEdit
var house_name_input: LineEdit
var ruler_sex_option: OptionButton
var start_county_id := "c1"
var inheritance_option: OptionButton
var heir_option: OptionButton
var diplomacy_target: OptionButton
var army_label: Label
var invasion_button: Button
var move_army_button: Button
var layer_option: OptionButton
var event_window: Window
var game_ui_built := false
var network_button: Button
var fullscreen_button: Button
var host_window: Window
var join_window: Window
var host_offer_input: TextEdit
var host_answer_output: TextEdit
var client_offer_output: TextEdit
var client_answer_input: TextEdit

func _ready() -> void:
	var ui_theme := Theme.new()
	ui_theme.default_font = load("res://fonts/NotoSansJP-Subset.ttf")
	ui_theme.default_font_size = 14
	theme = ui_theme
	GameState.state_changed.connect(_on_state_changed)
	NetworkSession.status_changed.connect(_refresh_network_status)
	NetworkSession.signaling_code_ready.connect(_on_signaling_code_ready)
	NetworkSession.house_selection_requested.connect(_show_house_selection)
	_build_start_screen()

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_F11:
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		_toggle_fullscreen()
		get_viewport().set_input_as_handled()

func _toggle_fullscreen() -> void:
	var current_mode := DisplayServer.window_get_mode()
	var next_mode := DisplayServer.WINDOW_MODE_WINDOWED if current_mode == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(next_mode)
	if fullscreen_button != null and is_instance_valid(fullscreen_button):
		fullscreen_button.text = "全画面を解除" if next_mode == DisplayServer.WINDOW_MODE_FULLSCREEN else "全画面表示"

func _build_start_screen() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(1180, 790)
	frame.add_theme_stylebox_override("panel", _style("#202729", 1, 18))
	center.add_child(frame)
	var panel := VBoxContainer.new(); panel.add_theme_constant_override("separation", 10); frame.add_child(panel)
	var title := _label("王冠の地", 34, GOLD); title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; panel.add_child(title)
	var subtitle := _label("領地を選び、自らの家と領主を興す", 18, Color("#e8e1d1")); subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; panel.add_child(subtitle)
	var intro := _rich(); intro.custom_minimum_size.y = 42; intro.text = "西暦1066年。地図から本拠地を選び、領主の名と家名を決めて年代記を始めます。20年以内に一族を守り、領地を3つ以上に広げましょう。"; panel.add_child(intro)
	var content := HBoxContainer.new(); content.size_flags_vertical = Control.SIZE_EXPAND_FILL; content.add_theme_constant_override("separation", 18); panel.add_child(content)
	var map_frame := PanelContainer.new(); map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL; map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL; map_frame.add_theme_stylebox_override("panel", _style("#293133", 0, 8)); content.add_child(map_frame)
	start_map_view = MapView.new(); start_map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL; start_map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL; map_frame.add_child(start_map_view); start_map_view.county_clicked.connect(_on_start_county_clicked)
	var setup := VBoxContainer.new(); setup.custom_minimum_size.x = 330; setup.add_theme_constant_override("separation", 9); content.add_child(setup)
	setup.add_child(_label("本拠地", 14, GOLD))
	start_county_label = _rich(); start_county_label.custom_minimum_size.y = 132; setup.add_child(start_county_label)
	setup.add_child(_label("領主の名前", 13, GOLD)); ruler_name_input = LineEdit.new(); ruler_name_input.text = "アレン"; ruler_name_input.placeholder_text = "領主の名前"; setup.add_child(ruler_name_input)
	setup.add_child(_label("家名", 13, GOLD)); house_name_input = LineEdit.new(); house_name_input.text = "新しき家"; house_name_input.placeholder_text = "家名"; setup.add_child(house_name_input)
	setup.add_child(_label("領主の性別", 13, GOLD)); ruler_sex_option = OptionButton.new(); ruler_sex_option.add_item("男性"); ruler_sex_option.set_item_metadata(0, "M"); ruler_sex_option.add_item("女性"); ruler_sex_option.set_item_metadata(1, "F"); ruler_sex_option.select(0); setup.add_child(ruler_sex_option)
	var rules := _rich(); rules.size_flags_vertical = Control.SIZE_EXPAND_FILL; rules.text = "選んだ領地の現在の領主に代わって、新しい家が旗揚げします。隣国との外交・戦争、婚姻、相続を使い、家を発展させましょう。"; setup.add_child(rules)
	var begin := _button("この地で家を興す"); begin.size_flags_horizontal = Control.SIZE_EXPAND_FILL; begin.custom_minimum_size.y = 50; begin.pressed.connect(_start_custom_campaign); setup.add_child(begin)
	var resume := _button("保存した年代記を続ける"); resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL; resume.pressed.connect(_continue_campaign); resume.disabled = not FileAccess.file_exists(GameState.SAVE_PATH); panel.add_child(resume)
	var online := _button("オンラインに参加する"); online.size_flags_horizontal = Control.SIZE_EXPAND_FILL; online.pressed.connect(_show_join_window); panel.add_child(online)
	fullscreen_button = _button("全画面表示"); fullscreen_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; fullscreen_button.pressed.connect(_toggle_fullscreen); panel.add_child(fullscreen_button)
	var hint := _label("領地をクリックして本拠地を選択　・　ホイールで拡大縮小", 12, MUTED); hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; panel.add_child(hint)
	_refresh_start_county()

func _on_start_county_clicked(id: String) -> void:
	start_county_id = id
	start_map_view.selected_county = id
	start_map_view.queue_redraw()
	_refresh_start_county()

func _refresh_start_county() -> void:
	if start_county_label == null or not GameState.counties.has(start_county_id): return
	var county: Dictionary = GameState.counties[start_county_id]
	var holder: Dictionary = GameState.people.get(str(county.holder), {})
	var house: Dictionary = GameState.houses.get(str(holder.get("house", "")), {})
	start_county_label.text = "[font_size=18][color=#e8e1d1]%s[/color][/font_size]\n%s\n現在の領主：%s（%s）\n年貢 %d金貨　・　人口 %d人　・　要塞 %d\n[color=#d5b46a]ここを新しい家の本拠地にします[/color]" % [county.name, county.site, holder.get("name", "不明"), house.get("name", "無所属"), county.income, county.population, county.fort]

func _start_custom_campaign() -> void:
	if ruler_sex_option.selected < 0: ruler_sex_option.select(0)
	var sex := str(ruler_sex_option.get_item_metadata(ruler_sex_option.selected))
	if not GameState.start_custom_campaign(start_county_id, ruler_name_input.text, house_name_input.text, sex):
		start_county_label.text += "\n[color=#e08070]領主名と家名を入力してください。[/color]"

func _continue_campaign() -> void:
	GameState.load_game()

func _clear_screen() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _on_state_changed() -> void:
	if GameState.campaign_started and not game_ui_built:
		_clear_screen()
		_build_game_ui()
		game_ui_built = true
		_refresh()
	else:
		_refresh()

func _build_game_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 76
	header.add_theme_constant_override("separation", 16)
	header.add_theme_stylebox_override("panel", _style("#202729", 0, 18))
	root.add_child(header)
	var title := Label.new(); title.text = "  王冠の地  /  %s" % GameState.realms[GameState.current_realm_id].name; title.add_theme_color_override("font_color", GOLD); title.add_theme_font_size_override("font_size", 19); header.add_child(title)
	var year_label := Label.new(); year_label.name = "YearLabel"; year_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; year_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; year_label.add_theme_color_override("font_color", Color("#e8e1d1")); year_label.add_theme_font_size_override("font_size", 20); header.add_child(year_label)
	layer_option = OptionButton.new(); layer_option.add_item("政治地図"); layer_option.set_item_metadata(0, "political"); layer_option.add_item("戦争地図"); layer_option.set_item_metadata(1, "war"); layer_option.add_item("同盟地図"); layer_option.set_item_metadata(2, "alliances"); layer_option.add_item("経済地図"); layer_option.set_item_metadata(3, "economy"); layer_option.select(0); layer_option.item_selected.connect(_on_layer_selected); header.add_child(layer_option)
	campaign_label = _label("", 12, GOLD); header.add_child(campaign_label)
	treasury_label = _label("国庫 0金貨", 13, Color("#e8e1d1")); header.add_child(treasury_label)
	save_button = _button("年代記を保存"); save_button.pressed.connect(_save); header.add_child(save_button)
	load_button = _button("年代記を読込"); load_button.pressed.connect(_load); header.add_child(load_button)
	network_button = _button("P2P対戦"); network_button.pressed.connect(_show_host_window); header.add_child(network_button)
	advance_button = _button("年を進める  ›"); advance_button.add_theme_color_override("font_color", GOLD); advance_button.pressed.connect(func(): NetworkSession.mark_ready()); header.add_child(advance_button)
	var body := HBoxContainer.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation", 0); root.add_child(body)
	var map_frame := PanelContainer.new(); map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL; map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL; map_frame.add_theme_stylebox_override("panel", _style("#293133", 0, 0)); body.add_child(map_frame)
	map_view = MapView.new(); map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL; map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL; map_frame.add_child(map_view); map_view.county_clicked.connect(_on_county_clicked)
	var side_scroll := ScrollContainer.new(); side_scroll.custom_minimum_size.x = 395; side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_child(side_scroll)
	var side := VBoxContainer.new(); side.custom_minimum_size.x = 370; side.add_theme_constant_override("separation", 7); side.add_theme_stylebox_override("panel", _style("#202729", 0, 16)); side_scroll.add_child(side)
	var heading := _label("領地情報", 12, GOLD); side.add_child(heading)
	county_label = _rich(); county_label.custom_minimum_size.y = 120; side.add_child(county_label)
	invest_button = _button("領地を開発（20金貨）"); invest_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; invest_button.pressed.connect(_invest_selected_county); side.add_child(invest_button)
	var separator := HSeparator.new(); side.add_child(separator)
	var ph := _label("%sの家系" % GameState.houses[GameState.player_house_id].name, 12, GOLD); side.add_child(ph)
	info_label = _rich(); info_label.custom_minimum_size.y = 90; side.add_child(info_label)
	side.add_child(_label("婚姻・縁談", 12, GOLD))
	marriage_option = OptionButton.new(); marriage_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL; side.add_child(marriage_option)
	marriage_button = _button("選んだ人物に縁談を申し込む"); marriage_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; marriage_button.pressed.connect(_propose_marriage); side.add_child(marriage_button)
	var actions_separator := HSeparator.new(); side.add_child(actions_separator)
	side.add_child(_label("家督と継承法", 12, GOLD))
	inheritance_option = OptionButton.new(); inheritance_option.add_item("長子相続"); inheritance_option.set_item_metadata(0, "primogeniture"); inheritance_option.add_item("均等分割"); inheritance_option.set_item_metadata(1, "partition"); inheritance_option.add_item("単独相続"); inheritance_option.set_item_metadata(2, "designated"); inheritance_option.select(0); side.add_child(inheritance_option)
	heir_option = OptionButton.new(); side.add_child(heir_option)
	var law_button := _button("継承法を定める"); law_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; law_button.pressed.connect(_set_inheritance); side.add_child(law_button)
	side.add_child(_label("外交・軍事", 12, GOLD))
	diplomacy_target = OptionButton.new(); side.add_child(diplomacy_target)
	var diplomacy_row := HBoxContainer.new(); side.add_child(diplomacy_row)
	var alliance_button := _button("同盟"); alliance_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; alliance_button.pressed.connect(func(): _diplomacy("alliance")); diplomacy_row.add_child(alliance_button)
	var pact_button := _button("不可侵"); pact_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; pact_button.pressed.connect(func(): _diplomacy("non_aggression")); diplomacy_row.add_child(pact_button)
	var gift_button := _button("贈与 10"); gift_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; gift_button.pressed.connect(func(): _diplomacy("gift")); diplomacy_row.add_child(gift_button)
	army_label = _label("兵力 0", 12, Color("#e8e1d1")); side.add_child(army_label)
	var army_row := HBoxContainer.new(); side.add_child(army_row)
	var recruit_button := _button("徴兵 100（10金貨）"); recruit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; recruit_button.pressed.connect(func(): _submit_command({"type":"recruit","amount":100})); army_row.add_child(recruit_button)
	var war_button := _button("宣戦 / 和平"); war_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; war_button.pressed.connect(_toggle_war); army_row.add_child(war_button)
	move_army_button = _button("選択領へ軍を移動"); move_army_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; move_army_button.pressed.connect(_move_army_to_selected); side.add_child(move_army_button)
	invasion_button = _button("選択領へ侵攻"); invasion_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; invasion_button.pressed.connect(_invade_selected_county); side.add_child(invasion_button)
	var family_scroll := ScrollContainer.new(); family_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; side.add_child(family_scroll)
	family_label = _rich(); family_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; family_scroll.add_child(family_label)
	var tree_button := _button("家系図を開く"); tree_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tree_button.pressed.connect(_open_family_tree); side.add_child(tree_button)
	var bottom := HBoxContainer.new(); bottom.custom_minimum_size.y = 145; bottom.add_theme_stylebox_override("panel", _style("#1d2426", 0, 14)); root.add_child(bottom)
	var legend := VBoxContainer.new(); legend.custom_minimum_size.x = 260; legend.add_child(_label("地図の見方", 12, GOLD)); legend.add_child(_label("◆  一族の本拠地　・　● 軍の位置", 13, Color("#d8d1c0"))); legend.add_child(_label("領地の色は選択レイヤーで変わります", 12, MUTED)); legend.add_child(_label("領地を選ぶと詳細を表示します", 12, MUTED)); fullscreen_button = _button("全画面表示（F11）"); fullscreen_button.custom_minimum_size.y = 30; fullscreen_button.pressed.connect(_toggle_fullscreen); legend.add_child(fullscreen_button); bottom.add_child(legend)
	log_label = _rich(); log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL; bottom.add_child(log_label)
	var footer := Label.new(); footer.text = "  %s年代記     •     P2Pではホストが世界状態を管理     •     全員の準備完了で年を進行" % GameState.houses[GameState.player_house_id].name; footer.custom_minimum_size.y = 25; footer.add_theme_color_override("font_color", MUTED); footer.add_theme_font_size_override("font_size", 10); root.add_child(footer)

func _refresh() -> void:
	if not is_node_ready() or not GameState.campaign_started or not game_ui_built: return
	get_node("VBoxContainer/HBoxContainer/YearLabel").text = "西暦%d年" % GameState.year
	var remaining := maxi(0, GameState.campaign_start_year + GameState.CAMPAIGN_LENGTH_YEARS - GameState.year)
	var owned_for_goal := 0
	for county in GameState.counties.values():
		if GameState.house_of(str(county.holder)) == GameState.player_house_id: owned_for_goal += 1
	if GameState.campaign_status == "active": campaign_label.text = "領地 %d/3  ·  あと%d年" % [owned_for_goal, remaining]
	elif GameState.campaign_status == "victory": campaign_label.text = "20年・3領地を達成"
	elif GameState.campaign_status == "survived": campaign_label.text = "家系存続・領地目標未達"
	else: campaign_label.text = "年代記は途絶えた"
	advance_button.disabled = GameState.campaign_status != "active" or NetworkSession.local_ready or (NetworkSession.mode == "client" and NetworkSession.local_house_id == "")
	advance_button.text = "準備完了  ✓" if NetworkSession.mode != "offline" else "年を進める  ›"
	if network_button != null: network_button.text = "切断" if NetworkSession.mode != "offline" else "P2P対戦"
	map_view.queue_redraw()
	if layer_option != null: map_view.display_layer = str(layer_option.get_item_metadata(layer_option.selected))
	var player_gold := int(GameState.houses.get(GameState.player_house_id, {}).get("treasury", 0))
	var player_income := 0
	for owned_county in GameState.counties.values():
		if GameState.house_of(str(owned_county.holder)) == GameState.player_house_id: player_income += int(owned_county.income)
	treasury_label.text = "国庫 %d金貨  /  年収 +%d" % [player_gold, player_income]
	var county_id: String = map_view.selected_county if map_view.selected_county != "" else "c1"
	var c: Dictionary = GameState.counties.get(county_id, {})
	if not c.is_empty():
		var holder: Dictionary = GameState.people.get(str(c.holder), {})
		var holder_house: Dictionary = GameState.houses.get(str(holder.get("house", "")), {})
		county_label.text = "[font_size=17][color=#e8e1d1]%s[/color][/font_size]\n[color=#d5b46a]%s[/color]  ·  %s\n%s  /  人口 %s人\n年貢 %d金貨  ·  要塞 %d  ·  開発度 %d" % [c.name, holder.get("name", "領主なし"), holder_house.get("name", "無所属"), c.site, _number(c.population), c.income, c.fort, c.development]
		invest_button.disabled = str(holder.get("house", "")) != GameState.player_house_id or player_gold < GameState.DEVELOPMENT_COST or int(c.development) >= GameState.MAX_DEVELOPMENT
		invest_button.text = "開発度の上限に達しました" if int(c.development) >= GameState.MAX_DEVELOPMENT else "領地を開発（%d金貨）" % GameState.DEVELOPMENT_COST
	var selected: Dictionary = GameState.people.get(GameState.selected_person, {})
	if not selected.is_empty():
		var house: Dictionary = GameState.houses.get(selected.house, {})
		var marital_status := "配偶者：%s" % _person_name(str(selected.spouse)) if str(selected.spouse) != "" else "配偶者なし"
		info_label.text = "[font_size=17][color=#e8e1d1]%s[/color][/font_size]\n[color=#d5b46a]%s[/color]  ·  %d歳%s\n%s\n%s" % [selected.name, house.get("name", ""), selected.age, "  ·  故人" if not selected.alive else "", selected.traits, marital_status]
		family_label.text = _family_text(GameState.selected_person)
		marriage_option.clear()
		var candidates := GameState.marriage_candidates_for(GameState.selected_person)
		for candidate_id in candidates:
			var candidate: Dictionary = GameState.people[candidate_id]
			var candidate_house: Dictionary = GameState.houses.get(candidate.house, {})
			marriage_option.add_item("%s（%s・%d歳）" % [candidate.name, candidate_house.get("name", "一族"), candidate.age])
			marriage_option.set_item_metadata(marriage_option.item_count - 1, candidate_id)
		marriage_option.disabled = candidates.is_empty()
		marriage_button.disabled = candidates.is_empty()
		var law := str(GameState.houses[GameState.player_house_id].get("inheritance_law", "primogeniture"))
		for i in range(inheritance_option.item_count):
			if str(inheritance_option.get_item_metadata(i)) == law: inheritance_option.select(i)
		heir_option.clear()
		for person_id in GameState.people:
			var heir: Dictionary = GameState.people[person_id]
			if heir.alive and heir.house == GameState.player_house_id:
				heir_option.add_item("%s（%d歳）" % [heir.name, heir.age]); heir_option.set_item_metadata(heir_option.item_count - 1, person_id)
		if heir_option.item_count > 0: heir_option.select(0)
		heir_option.disabled = law != "designated"
		diplomacy_target.clear()
		for house_id in GameState.houses:
			if str(house_id) == GameState.player_house_id: continue
			diplomacy_target.add_item(str(GameState.houses[house_id].name)); diplomacy_target.set_item_metadata(diplomacy_target.item_count - 1, str(house_id))
		if diplomacy_target.item_count > 0: diplomacy_target.select(0)
		var target_id := str(diplomacy_target.get_item_metadata(diplomacy_target.selected)) if diplomacy_target.item_count > 0 else ""
		army_label.text = "常備兵 %d人　・　軍の位置：%s" % [int(GameState.houses[GameState.player_house_id].get("levies", 0)), GameState.counties.get(str(GameState.houses[GameState.player_house_id].get("army_location", "")), {}).get("name", "不明")]
		invasion_button.disabled = not _can_invade(map_view.selected_county)
		var army_location := str(GameState.houses[GameState.player_house_id].get("army_location", ""))
		move_army_button.disabled = not GameState.COUNTY_NEIGHBORS.get(army_location, []).has(map_view.selected_county) or GameState.house_of(str(GameState.counties.get(map_view.selected_county, {}).get("holder", ""))) != GameState.player_house_id
	log_label.text = "[color=#d5b46a]年代記[/color]     " + "     ·     ".join(GameState.log.slice(0, 3))
	save_button.text = "年代記を保存"
	save_button.disabled = NetworkSession.mode == "client"
	load_button.disabled = NetworkSession.mode != "offline" or not FileAccess.file_exists(GameState.SAVE_PATH)
	if not GameState.pending_event.is_empty() and event_window == null and NetworkSession.mode != "client": _show_pending_event()

func _family_text(id: String) -> String:
	var p: Dictionary = GameState.people[id]
	var rows := "[color=#d5b46a]家系図[/color]\n"
	if p.father != "": rows += "父  ·  %s\n" % _person_name(p.father)
	if p.mother != "": rows += "母  ·  %s\n" % _person_name(p.mother)
	if p.spouse != "": rows += "配偶者  ·  %s\n" % _person_name(p.spouse)
	rows += "\n[color=#d5b46a]子供[/color]\n"
	for child in p.children:
		var cp: Dictionary = GameState.people.get(child, {})
		if not cp.is_empty(): rows += "• [url=%s]%s[/url]  ·  %d歳%s\n" % [child, cp.name, cp.age, "  （故人）" if not cp.alive else ""]
	if p.children.is_empty(): rows += "子供はいません。\n"
	rows += "\n[color=#d5b46a]人物を選択[/color]\n"
	for person_id in GameState.people:
		var person: Dictionary = GameState.people[person_id]
		if person.house == p.house:
			rows += "[url=%s]%s%s[/url]\n" % [person_id, "◆ " if person_id == id else "", person.name + ("  †" if not person.alive else "")]
	return rows

func _person_name(id: String) -> String:
	var p: Dictionary = GameState.people.get(id, {})
	if p.is_empty(): return "不明"
	return "[url=%s]%s%s[/url]" % [id, str(p.get("name", "不明")), "  †" if not p.get("alive", false) else ""]

func _on_county_clicked(id: String) -> void:
	map_view.selected_county = id; _refresh()

func _on_layer_selected(index: int) -> void:
	map_view.display_layer = str(layer_option.get_item_metadata(index))
	map_view.queue_redraw()

func _move_army_to_selected() -> void:
	_submit_command({"type":"move_army","county_id":map_view.selected_county})

func _set_inheritance() -> void:
	if inheritance_option.selected < 0: return
	var law := str(inheritance_option.get_item_metadata(inheritance_option.selected))
	var heir_id := str(heir_option.get_item_metadata(heir_option.selected)) if heir_option.item_count > 0 else ""
	_submit_command({"type":"inheritance","law":law,"heir_id":heir_id})

func _selected_diplomacy_house() -> String:
	if diplomacy_target == null or diplomacy_target.item_count == 0: return ""
	if diplomacy_target.selected < 0: diplomacy_target.select(0)
	return str(diplomacy_target.get_item_metadata(diplomacy_target.selected))

func _diplomacy(action: String) -> void:
	var target := _selected_diplomacy_house()
	if target != "": _submit_command({"type":"diplomacy","target_house":target,"action":action})

func _toggle_war() -> void:
	var target := _selected_diplomacy_house()
	if target == "": return
	var key := GameState._pair_key(GameState.player_house_id, target)
	if GameState.wars.has(key):
		_submit_command({"type":"peace","target_house":target})
	else:
		_submit_command({"type":"declare_war","target_house":target})

func _can_invade(county_id: String) -> bool:
	if not GameState.counties.has(county_id): return false
	var enemy := GameState.house_of(str(GameState.counties[county_id].holder))
	if enemy == GameState.player_house_id or enemy == "": return false
	var key := GameState._pair_key(GameState.player_house_id, enemy)
	if not GameState.wars.has(key): return false
	var army_location := str(GameState.houses[GameState.player_house_id].get("army_location", ""))
	return GameState.house_of(str(GameState.counties.get(army_location, {}).get("holder", ""))) == GameState.player_house_id and GameState.COUNTY_NEIGHBORS.get(army_location, []).has(county_id)

func _invade_selected_county() -> void:
	_submit_command({"type":"attack","county_id":map_view.selected_county})

func _open_family_tree() -> void:
	var window := Window.new()
	window.title = "家系図 — %s" % GameState.houses[GameState.player_house_id].name
	window.size = Vector2i(760, 600)
	window.transient = true
	window.exclusive = true
	add_child(window)
	var layout := VBoxContainer.new(); layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); window.add_child(layout)
	var heading := _label("%sの家系" % GameState.houses[GameState.player_house_id].name, 20, GOLD); layout.add_child(heading)
	var tree := Tree.new(); tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tree.size_flags_vertical = Control.SIZE_EXPAND_FILL; tree.hide_root = true; layout.add_child(tree)
	var root := tree.create_item()
	var ancestry: TreeItem = tree.create_item(root); ancestry.set_text(0, "先祖")
	_add_ancestors(ancestry, GameState.selected_person, 0, tree)
	var focus: TreeItem = tree.create_item(root)
	_add_tree_person(focus, GameState.selected_person)
	_add_descendants(focus, GameState.selected_person, 0, tree)
	tree.item_selected.connect(func(): _on_tree_person_selected(tree))
	window.close_requested.connect(window.queue_free)
	window.popup_centered()

func _add_tree_person(item: TreeItem, person_id: String) -> void:
	if not GameState.people.has(person_id): return
	var person: Dictionary = GameState.people[person_id]
	item.set_text(0, "%s　%d歳%s" % [person.name, person.age, "（故人）" if not person.alive else ""])
	item.set_metadata(0, person_id)
	item.set_selectable(0, true)
	var spouse_id := str(person.spouse)
	if spouse_id != "" and GameState.people.has(spouse_id): item.set_tooltip_text(0, "配偶者：%s" % GameState.people[spouse_id].name)

func _add_ancestors(parent: TreeItem, person_id: String, depth: int, tree: Tree) -> void:
	if depth >= 4 or not GameState.people.has(person_id): return
	var person: Dictionary = GameState.people[person_id]
	for parent_id in [str(person.father), str(person.mother)]:
		if parent_id == "" or not GameState.people.has(parent_id): continue
		var node := tree.create_item(parent); _add_tree_person(node, parent_id)
		_add_ancestors(node, parent_id, depth + 1, tree)

func _add_descendants(parent: TreeItem, person_id: String, depth: int, tree: Tree) -> void:
	if depth >= 5 or not GameState.people.has(person_id): return
	var person: Dictionary = GameState.people[person_id]
	for child_id in person.children:
		if not GameState.people.has(child_id): continue
		var node := tree.create_item(parent); _add_tree_person(node, str(child_id))
		_add_descendants(node, str(child_id), depth + 1, tree)

func _on_tree_person_selected(tree: Tree) -> void:
	var item := tree.get_selected()
	if item != null:
		var person_id := str(item.get_metadata(0))
		if GameState.people.has(person_id): GameState.selected_person = person_id; _refresh()

func _show_pending_event() -> void:
	var event_id := str(GameState.pending_event.get("id", ""))
	event_window = Window.new()
	event_window.title = "領内の出来事"
	event_window.size = Vector2i(520, 300)
	event_window.transient = true
	event_window.exclusive = true
	add_child(event_window)
	var layout := VBoxContainer.new(); layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layout.add_theme_constant_override("separation", 14); event_window.add_child(layout)
	var title := "凶作への対応" if event_id == "drought" else "街道の大市"
	var heading := _label(title, 22, GOLD); layout.add_child(heading)
	var description := _rich(); description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if event_id == "drought":
		var county: Dictionary = GameState.counties.get(str(GameState.pending_event.get("county_id", "")), {})
		description.text = "%s年、%sの収穫が失われました。10金貨を使って領民を救済するか、国庫を守って年貢の減少を受け入れます。" % [GameState.pending_event.get("year", GameState.year), county.get("name", "領地")]
	else:
		description.text = "%s年、商人たちが街道市を開きました。15金貨を投資すれば30金貨の収益を見込めます。" % GameState.pending_event.get("year", GameState.year)
	layout.add_child(description)
	var choices := HBoxContainer.new(); layout.add_child(choices)
	if event_id == "drought":
		var relief := _button("救済に10金貨を使う"); relief.disabled = int(GameState.houses[GameState.player_house_id].treasury) < 10; relief.pressed.connect(func(): _resolve_pending_event("relief")); choices.add_child(relief)
		var endure := _button("損失を受け入れる"); endure.pressed.connect(func(): _resolve_pending_event("endure")); choices.add_child(endure)
	else:
		var sponsor := _button("市に投資（15 → 30）"); sponsor.disabled = int(GameState.houses[GameState.player_house_id].treasury) < 15; sponsor.pressed.connect(func(): _resolve_pending_event("sponsor")); choices.add_child(sponsor)
		var ordinary := _button("通常の税収を得る（+8）"); ordinary.pressed.connect(func(): _resolve_pending_event("ordinary")); choices.add_child(ordinary)
	event_window.close_requested.connect(func(): _resolve_pending_event("endure" if event_id == "drought" else "ordinary"))
	event_window.popup_centered()

func _resolve_pending_event(choice: String) -> void:
	var closing_window := event_window
	event_window = null
	if not _submit_command({"type":"event","choice":choice}):
		event_window = closing_window
		return
	if is_instance_valid(closing_window): closing_window.queue_free()

func _save() -> void:
	if NetworkSession.mode == "client": return
	if GameState.save_game(): log_label.text = "[color=#d5b46a]年代記をこの端末に保存しました。[/color]     " + "     ·     ".join(GameState.log.slice(0, 2))
	else: log_label.text = "[color=#e08070]年代記を保存できませんでした。[/color]"

func _load() -> void:
	if NetworkSession.mode != "offline": return
	if not GameState.load_game(): log_label.text = "[color=#e08070]読み込める年代記が見つかりません。[/color]"
	else: _refresh()

func _invest_selected_county() -> void:
	if not _submit_command({"type":"invest","county_id":map_view.selected_county}):
		log_label.text = "[color=#e08070]この領地を開発できません。[/color]"

func _propose_marriage() -> void:
	if marriage_option.item_count == 0: return
	var candidate_id := str(marriage_option.get_item_metadata(marriage_option.selected))
	_submit_command({"type":"marriage","person_id":GameState.selected_person,"candidate_id":candidate_id})

func _submit_command(command: Dictionary) -> bool:
	return NetworkSession.submit_player_command(command)

func _refresh_network_status() -> void:
	if network_button != null and is_instance_valid(network_button): network_button.text = "切断" if NetworkSession.mode != "offline" else "P2P対戦"
	if campaign_label != null and is_instance_valid(campaign_label) and NetworkSession.mode != "offline":
		campaign_label.text = NetworkSession.status
	if advance_button != null and is_instance_valid(advance_button):
		advance_button.disabled = NetworkSession.local_ready or (NetworkSession.mode == "client" and NetworkSession.local_house_id == "")
	if save_button != null and is_instance_valid(save_button): save_button.disabled = NetworkSession.mode == "client"
	if load_button != null and is_instance_valid(load_button): load_button.disabled = NetworkSession.mode != "offline" or not FileAccess.file_exists(GameState.SAVE_PATH)

func _on_signaling_code_ready(kind: String, code: String) -> void:
	if kind == "offer" and is_instance_valid(join_window) and client_offer_output != null:
		client_offer_output.text = code
		_refresh_network_status()
	elif kind == "answer" and is_instance_valid(host_window) and host_answer_output != null:
		host_answer_output.text = code
		_refresh_network_status()

func _show_host_window() -> void:
	if NetworkSession.mode != "offline":
		NetworkSession.disconnect_session()
		return
	if host_window != null and is_instance_valid(host_window): host_window.queue_free()
	host_window = Window.new(); host_window.title = "P2Pホスト設定"; host_window.size = Vector2i(700, 610); host_window.transient = true; add_child(host_window)
	var box := VBoxContainer.new(); box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); box.add_theme_constant_override("separation", 8); host_window.add_child(box)
	box.add_child(_label("ホストとして友人を招待", 20, GOLD))
	var hint := _rich(); hint.text = "開始を押した後、参加者が作った招待コードを受け取り、下欄に貼って接続します。生成された応答コードを相手に返してください。コードの交換には任意のメッセージアプリ等を使います。"; box.add_child(hint)
	var start := _button("ホストを開始"); start.pressed.connect(func(): NetworkSession.start_host()); box.add_child(start)
	box.add_child(_label("参加者の招待コード", 13, GOLD))
	host_offer_input = TextEdit.new(); host_offer_input.custom_minimum_size.y = 115; host_offer_input.placeholder_text = "参加者から受け取ったコードを貼り付け"; _configure_code_box(host_offer_input); box.add_child(host_offer_input)
	var accept := _button("招待コードを受け付ける"); accept.pressed.connect(func():
		if not NetworkSession.accept_offer(host_offer_input.text):
			_set_network_error("招待コードを読み取れないか、接続上限に達しています。")
	)
	box.add_child(accept)
	box.add_child(_label("相手に返す応答コード", 13, GOLD))
	host_answer_output = TextEdit.new(); host_answer_output.custom_minimum_size.y = 115; host_answer_output.editable = false; _configure_code_box(host_answer_output); box.add_child(host_answer_output)
	var copy := _button("応答コードをコピー"); copy.pressed.connect(func(): DisplayServer.clipboard_set(host_answer_output.text)); box.add_child(copy)
	var close := _button("閉じる"); close.pressed.connect(host_window.queue_free); box.add_child(close)
	host_window.close_requested.connect(host_window.queue_free); host_window.popup_centered()

func _show_join_window() -> void:
	if join_window != null and is_instance_valid(join_window): join_window.queue_free()
	join_window = Window.new(); join_window.title = "P2Pオンライン参加"; join_window.size = Vector2i(700, 610); join_window.transient = true; add_child(join_window)
	var box := VBoxContainer.new(); box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); box.add_theme_constant_override("separation", 8); join_window.add_child(box)
	box.add_child(_label("ホストと直接接続", 20, GOLD))
	var hint := _rich(); hint.text = "招待コードを作成してホストへ送り、ホストから受け取った応答コードを下欄に貼ります。接続後に領地と領主を選びます。"; box.add_child(hint)
	var create := _button("招待コードを作成"); create.pressed.connect(func():
		if not NetworkSession.start_client_offer():
			_set_network_error(NetworkSession.status)
	)
	box.add_child(create)
	client_offer_output = TextEdit.new(); client_offer_output.custom_minimum_size.y = 115; client_offer_output.editable = false; _configure_code_box(client_offer_output); box.add_child(client_offer_output)
	var copy := _button("招待コードをコピー"); copy.pressed.connect(func(): DisplayServer.clipboard_set(client_offer_output.text)); box.add_child(copy)
	box.add_child(_label("ホストから受け取った応答コード", 13, GOLD))
	client_answer_input = TextEdit.new(); client_answer_input.custom_minimum_size.y = 115; client_answer_input.placeholder_text = "応答コードを貼り付け"; _configure_code_box(client_answer_input); box.add_child(client_answer_input)
	var connect_button := _button("ホストに接続"); connect_button.pressed.connect(func():
		if not NetworkSession.accept_answer(client_answer_input.text):
			_set_network_error("応答コードを読み取れません。")
	)
	box.add_child(connect_button)
	var close := _button("閉じる"); close.pressed.connect(join_window.queue_free); box.add_child(close)
	join_window.close_requested.connect(join_window.queue_free); join_window.popup_centered()

func _show_house_selection(counties: Array) -> void:
	var window := Window.new(); window.title = "参加する領主を作成"; window.size = Vector2i(520, 650); window.transient = true; window.exclusive = true; add_child(window)
	var box := VBoxContainer.new(); box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); box.add_theme_constant_override("separation", 8); window.add_child(box)
	box.add_child(_label("本拠地と領主を決める", 19, GOLD))
	var county_option := OptionButton.new(); box.add_child(county_option)
	for county_id in counties:
		if GameState.counties.has(str(county_id)):
			county_option.add_item(str(GameState.counties[str(county_id)].name)); county_option.set_item_metadata(county_option.item_count - 1, str(county_id))
	var choice_map := MapView.new(); choice_map.custom_minimum_size = Vector2(460, 290); choice_map.size_flags_vertical = Control.SIZE_EXPAND_FILL; box.add_child(choice_map)
	if county_option.item_count > 0: choice_map.selected_county = str(county_option.get_item_metadata(0))
	choice_map.county_clicked.connect(func(id: String):
		choice_map.selected_county = id
		for index in range(county_option.item_count):
			if str(county_option.get_item_metadata(index)) == id: county_option.select(index)
		choice_map.queue_redraw())
	county_option.item_selected.connect(func(index: int):
		choice_map.selected_county = str(county_option.get_item_metadata(index))
		choice_map.queue_redraw())
	var lord := LineEdit.new(); lord.text = "領主"; lord.placeholder_text = "領主の名前"; box.add_child(lord)
	var family := LineEdit.new(); family.text = "新しき家"; family.placeholder_text = "家名"; box.add_child(family)
	var sex := OptionButton.new(); sex.add_item("男性"); sex.set_item_metadata(0, "M"); sex.add_item("女性"); sex.set_item_metadata(1, "F"); box.add_child(sex)
	var join := _button("この領地で参加"); join.pressed.connect(func():
		if county_option.item_count > 0 and NetworkSession.claim_lord(str(county_option.get_item_metadata(county_option.selected)), lord.text, family.text, str(sex.get_item_metadata(sex.selected))): window.queue_free())
	box.add_child(join)
	window.close_requested.connect(window.queue_free); window.popup_centered()

func _set_network_error(message: String) -> void:
	var dialog := AcceptDialog.new(); dialog.title = "オンライン接続"; dialog.dialog_text = message; add_child(dialog); dialog.confirmed.connect(dialog.queue_free); dialog.popup_centered()

func _configure_code_box(input: TextEdit) -> void:
	input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	input.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	input.add_theme_color_override("font_color", Color("#e8e1d1"))
	input.add_theme_color_override("font_readonly_color", Color("#e8e1d1"))

func _button(text: String) -> Button:
	var b := Button.new(); b.text = text; b.custom_minimum_size = Vector2(120, 42); b.add_theme_color_override("font_color", Color("#e8e1d1")); b.add_theme_stylebox_override("normal", _style("#303a3b", 1, 8)); b.add_theme_stylebox_override("hover", _style("#3b4747", 1, 8)); b.add_theme_stylebox_override("pressed", _style("#4a5045", 1, 8)); return b

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", color); return l

func _rich() -> RichTextLabel:
	var r := RichTextLabel.new(); r.bbcode_enabled = true; r.fit_content = true; r.scroll_active = false; r.add_theme_color_override("default_color", Color("#d8d1c0")); r.add_theme_font_size_override("normal_font_size", 13); r.meta_clicked.connect(_on_person_clicked); return r

func _on_person_clicked(meta: Variant) -> void:
	if GameState.people.has(str(meta)): GameState.selected_person = str(meta); _refresh()

func _style(color: String, border: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = Color(color); s.border_width_left = border; s.border_width_right = border; s.border_width_top = border; s.border_width_bottom = border; s.border_color = Color("#68705e"); s.corner_radius_top_left = radius; s.corner_radius_top_right = radius; s.corner_radius_bottom_left = radius; s.corner_radius_bottom_right = radius; s.content_margin_left = 14; s.content_margin_right = 14; s.content_margin_top = 10; s.content_margin_bottom = 10; return s

func _number(n: int) -> String:
	return "%s" % n
