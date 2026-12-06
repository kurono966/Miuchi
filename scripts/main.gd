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

func _ready() -> void:
	var ui_theme := Theme.new()
	ui_theme.default_font = load("res://fonts/NotoSansJP-Subset.ttf")
	ui_theme.default_font_size = 14
	theme = ui_theme
	_build_ui()
	GameState.state_changed.connect(_refresh)
	_refresh()

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 76
	header.add_theme_constant_override("separation", 16)
	header.add_theme_stylebox_override("panel", _style("#202729", 0, 18))
	root.add_child(header)
	var title := Label.new(); title.text = "  王冠の地  /  辺境諸侯領"; title.add_theme_color_override("font_color", GOLD); title.add_theme_font_size_override("font_size", 19); header.add_child(title)
	var year_label := Label.new(); year_label.name = "YearLabel"; year_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; year_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; year_label.add_theme_color_override("font_color", Color("#e8e1d1")); year_label.add_theme_font_size_override("font_size", 20); header.add_child(year_label)
	treasury_label = _label("国庫 0金貨", 13, Color("#e8e1d1")); header.add_child(treasury_label)
	save_button = _button("年代記を保存"); save_button.pressed.connect(_save); header.add_child(save_button)
	load_button = _button("年代記を読込"); load_button.pressed.connect(_load); header.add_child(load_button)
	var next := _button("年を進める  ›"); next.add_theme_color_override("font_color", GOLD); next.pressed.connect(GameState.advance_year); header.add_child(next)
	var body := HBoxContainer.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation", 0); root.add_child(body)
	var map_frame := PanelContainer.new(); map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL; map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL; map_frame.add_theme_stylebox_override("panel", _style("#293133", 0, 0)); body.add_child(map_frame)
	map_view = MapView.new(); map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL; map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL; map_frame.add_child(map_view); map_view.county_clicked.connect(_on_county_clicked)
	var side := VBoxContainer.new(); side.custom_minimum_size.x = 380; side.add_theme_constant_override("separation", 8); side.add_theme_stylebox_override("panel", _style("#202729", 0, 16)); body.add_child(side)
	var heading := _label("領地情報", 12, GOLD); side.add_child(heading)
	county_label = _rich(); county_label.custom_minimum_size.y = 120; side.add_child(county_label)
	invest_button = _button("領地を開発（20金貨）"); invest_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; invest_button.pressed.connect(_invest_selected_county); side.add_child(invest_button)
	var separator := HSeparator.new(); side.add_child(separator)
	var ph := _label("アシュフォード家", 12, GOLD); side.add_child(ph)
	info_label = _rich(); info_label.custom_minimum_size.y = 90; side.add_child(info_label)
	side.add_child(_label("婚姻・縁談", 12, GOLD))
	marriage_option = OptionButton.new(); marriage_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL; side.add_child(marriage_option)
	marriage_button = _button("選んだ人物に縁談を申し込む"); marriage_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL; marriage_button.pressed.connect(_propose_marriage); side.add_child(marriage_button)
	var family_scroll := ScrollContainer.new(); family_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; side.add_child(family_scroll)
	family_label = _rich(); family_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; family_scroll.add_child(family_label)
	var bottom := HBoxContainer.new(); bottom.custom_minimum_size.y = 145; bottom.add_theme_stylebox_override("panel", _style("#1d2426", 0, 14)); root.add_child(bottom)
	var legend := VBoxContainer.new(); legend.custom_minimum_size.x = 260; legend.add_child(_label("地図の見方", 12, GOLD)); legend.add_child(_label("◆  一族の本拠地", 13, Color("#d8d1c0"))); legend.add_child(_label("領地の色は支配する家を示します", 12, MUTED)); legend.add_child(_label("領地を選ぶと詳細を表示します", 12, MUTED)); bottom.add_child(legend)
	log_label = _rich(); log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL; bottom.add_child(log_label)
	var footer := Label.new(); footer.text = "  アシュフォード家年代記     •     シングルプレイ     •     年ごとに領地経営と継承を処理"; footer.custom_minimum_size.y = 25; footer.add_theme_color_override("font_color", MUTED); footer.add_theme_font_size_override("font_size", 10); root.add_child(footer)

func _refresh() -> void:
	if not is_node_ready(): return
	get_node("VBoxContainer/HBoxContainer/YearLabel").text = "辺境諸侯領  ·  西暦%d年" % GameState.year
	map_view.queue_redraw()
	var player_gold := int(GameState.houses.get(GameState.PLAYER_HOUSE_ID, {}).get("treasury", 0))
	var player_income := 0
	for owned_county in GameState.counties.values():
		if GameState.house_of(str(owned_county.holder)) == GameState.PLAYER_HOUSE_ID: player_income += int(owned_county.income)
	treasury_label.text = "国庫 %d金貨  /  年収 +%d" % [player_gold, player_income]
	var county_id: String = map_view.selected_county if map_view.selected_county != "" else "c1"
	var c: Dictionary = GameState.counties.get(county_id, {})
	if not c.is_empty():
		var holder: Dictionary = GameState.people.get(str(c.holder), {})
		var holder_house: Dictionary = GameState.houses.get(str(holder.get("house", "")), {})
		county_label.text = "[font_size=17][color=#e8e1d1]%s[/color][/font_size]\n[color=#d5b46a]%s[/color]  ·  %s\n%s  /  人口 %s人\n年貢 %d金貨  ·  要塞 %d  ·  開発度 %d" % [c.name, holder.get("name", "領主なし"), holder_house.get("name", "無所属"), c.site, _number(c.population), c.income, c.fort, c.development]
		invest_button.disabled = str(holder.get("house", "")) != GameState.PLAYER_HOUSE_ID or player_gold < GameState.DEVELOPMENT_COST or int(c.development) >= GameState.MAX_DEVELOPMENT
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
	log_label.text = "[color=#d5b46a]年代記[/color]     " + "     ·     ".join(GameState.log.slice(0, 3))
	save_button.text = "年代記を保存"
	load_button.disabled = not FileAccess.file_exists(GameState.SAVE_PATH)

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

func _save() -> void:
	if GameState.save_game(): log_label.text = "[color=#d5b46a]年代記をこの端末に保存しました。[/color]     " + "     ·     ".join(GameState.log.slice(0, 2))
	else: log_label.text = "[color=#e08070]年代記を保存できませんでした。[/color]"

func _load() -> void:
	if not GameState.load_game(): log_label.text = "[color=#e08070]読み込める年代記が見つかりません。[/color]"
	else: _refresh()

func _invest_selected_county() -> void:
	if not GameState.invest_in_county(map_view.selected_county):
		log_label.text = "[color=#e08070]この領地を開発できません。[/color]"

func _propose_marriage() -> void:
	if marriage_option.item_count == 0: return
	var candidate_id := str(marriage_option.get_item_metadata(marriage_option.selected))
	GameState.propose_marriage(GameState.selected_person, candidate_id)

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
