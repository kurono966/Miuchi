extends Node

signal state_changed

const SAVE_PATH := "user://crownlands_save.json"
const PLAYER_HOUSE_ID := "h1"
const DEVELOPMENT_COST := 20
const MAX_DEVELOPMENT := 10
const HOUSE_NAMES := {"h1":"アシュフォード家", "h2":"ウィクリフ家", "h3":"フェンウィック家"}
const PERSON_NAMES := {"p1":"エドマンド・アシュフォード", "p2":"マティルダ・アシュフォード", "p3":"ロバート・アシュフォード", "p4":"アリス・アシュフォード", "p5":"ヒュー・ウィクリフ", "p6":"エレノア・ウィクリフ", "p7":"トマス・ウィクリフ", "p8":"アグネス・フェンウィック", "p9":"イザベル・フェンウィック"}
const PERSON_TRAITS := {"p1":"誠実・野心家", "p2":"忍耐強い・博識", "p3":"勇敢・公正", "p4":"機知に富む・慈悲深い", "p5":"慎重・抜け目ない", "p6":"外交的・忍耐強い", "p7":"好奇心旺盛・勇敢", "p8":"野心家・狡猾", "p9":"観察眼・親切"}
const COUNTY_NAMES := {"c1":"アシュフォード", "c2":"メアベール", "c3":"ノースウォッチ", "c4":"ウィクリフ", "c5":"フェンマーチ", "c6":"グレイフェン", "c7":"レイヴンズムーア"}
const COUNTY_SITES := {"c1":"領主の城", "c2":"市場町", "c3":"山城", "c4":"城壁都市", "c5":"川辺の村", "c6":"見張り塔", "c7":"農村"}
var year: int = 1066
var selected_person: String = "p1"
var houses: Dictionary = {}
var people: Dictionary = {}
var counties: Dictionary = {}
var log: Array[String] = []

func _ready() -> void:
	new_game()

func new_game() -> void:
	year = 1066
	houses = {
		"h1": {"name":"アシュフォード家", "color":"#a7433f", "head":"p1", "treasury":45, "personality":"野心家"},
		"h2": {"name":"ウィクリフ家", "color":"#477c9b", "head":"p5", "treasury":40, "personality":"慎重派"},
		"h3": {"name":"フェンウィック家", "color":"#85804b", "head":"p8", "treasury":35, "personality":"強欲"}
	}
	people = {
		"p1":{"name":"エドマンド・アシュフォード","age":54,"sex":"M","house":"h1","father":"","mother":"","spouse":"p2","children":["p3","p4"],"alive":true,"max_age":69,"traits":"誠実・野心家","titles":["アシュフォード","メアベール"]},
		"p2":{"name":"マティルダ・アシュフォード","age":49,"sex":"F","house":"h1","father":"","mother":"","spouse":"p1","children":["p3","p4"],"alive":true,"max_age":78,"traits":"忍耐強い・博識","titles":[]},
		"p3":{"name":"ロバート・アシュフォード","age":27,"sex":"M","house":"h1","father":"p1","mother":"p2","spouse":"","children":[],"alive":true,"max_age":75,"traits":"勇敢・公正","titles":[]},
		"p4":{"name":"アリス・アシュフォード","age":22,"sex":"F","house":"h1","father":"p1","mother":"p2","spouse":"","children":[],"alive":true,"max_age":81,"traits":"機知に富む・慈悲深い","titles":[]},
		"p5":{"name":"ヒュー・ウィクリフ","age":41,"sex":"M","house":"h2","father":"","mother":"","spouse":"p6","children":["p7"],"alive":true,"max_age":76,"traits":"慎重・抜け目ない","titles":["ウィクリフ"]},
		"p6":{"name":"エレノア・ウィクリフ","age":38,"sex":"F","house":"h2","father":"","mother":"","spouse":"p5","children":["p7"],"alive":true,"max_age":79,"traits":"外交的・忍耐強い","titles":[]},
		"p7":{"name":"トマス・ウィクリフ","age":16,"sex":"M","house":"h2","father":"p5","mother":"p6","spouse":"","children":[],"alive":true,"max_age":78,"traits":"好奇心旺盛・勇敢","titles":[]},
		"p8":{"name":"アグネス・フェンウィック","age":35,"sex":"F","house":"h3","father":"","mother":"","spouse":"","children":["p9"],"alive":true,"max_age":80,"traits":"野心家・狡猾","titles":["フェンマーチ"]},
		"p9":{"name":"イザベル・フェンウィック","age":13,"sex":"F","house":"h3","father":"","mother":"p8","spouse":"","children":[],"alive":true,"max_age":82,"traits":"観察眼・親切","titles":[]}
	}
	counties = {
		"c1":{"name":"アシュフォード","holder":"p1","income":7,"population":4200,"development":3,"fort":2,"site":"領主の城","points":[Vector2(0.08,0.27),Vector2(0.27,0.18),Vector2(0.37,0.36),Vector2(0.29,0.59),Vector2(0.09,0.54)]},
		"c2":{"name":"メアベール","holder":"p1","income":5,"population":3100,"development":2,"fort":1,"site":"市場町","points":[Vector2(0.37,0.36),Vector2(0.54,0.25),Vector2(0.64,0.40),Vector2(0.57,0.64),Vector2(0.29,0.59)]},
		"c3":{"name":"ノースウォッチ","holder":"p5","income":6,"population":3600,"development":2,"fort":3,"site":"山城","points":[Vector2(0.27,0.18),Vector2(0.43,0.08),Vector2(0.63,0.13),Vector2(0.54,0.25),Vector2(0.37,0.36)]},
		"c4":{"name":"ウィクリフ","holder":"p5","income":8,"population":5100,"development":4,"fort":2,"site":"城壁都市","points":[Vector2(0.54,0.25),Vector2(0.63,0.13),Vector2(0.85,0.24),Vector2(0.91,0.46),Vector2(0.75,0.56),Vector2(0.64,0.40)]},
		"c5":{"name":"フェンマーチ","holder":"p8","income":5,"population":2800,"development":2,"fort":1,"site":"川辺の村","points":[Vector2(0.09,0.54),Vector2(0.29,0.59),Vector2(0.42,0.78),Vector2(0.28,0.91),Vector2(0.11,0.83)]},
		"c6":{"name":"グレイフェン","holder":"p8","income":4,"population":2400,"development":1,"fort":2,"site":"見張り塔","points":[Vector2(0.29,0.59),Vector2(0.57,0.64),Vector2(0.72,0.78),Vector2(0.60,0.92),Vector2(0.42,0.78)]},
		"c7":{"name":"レイヴンズムーア","holder":"p5","income":4,"population":2200,"development":1,"fort":1,"site":"農村","points":[Vector2(0.64,0.40),Vector2(0.75,0.56),Vector2(0.72,0.78),Vector2(0.57,0.64)]}
	}
	log = ["辺境領に戴冠の鐘が鳴り響く。", "エドマンドは2つの領地を治め、後継者ロバートは成人している。"]
	selected_person = "p1"
	state_changed.emit()

func house_of(person_id: String) -> String:
	return str(people.get(person_id, {}).get("house", ""))

func advance_year() -> void:
	year += 1
	_collect_taxes()
	_run_cpu_actions()
	var deaths: Array[String] = []
	for id in people:
		var p: Dictionary = people[id]
		if p.alive:
			p.age += 1
			if p.age >= int(p.max_age): deaths.append(id)
	for id in deaths: _kill_and_inherit(id)
	log.push_front("%d年。冬の間に%d人が亡くなった。" % [year, deaths.size()])
	if log.size() > 60: log.resize(60)
	state_changed.emit()

func _kill_and_inherit(id: String) -> void:
	var p: Dictionary = people[id]
	p.alive = false
	var house_id := str(p.house)
	var heirs: Array = []
	for child_id in p.children:
		if people.has(child_id) and people[child_id].alive: heirs.append(child_id)
	if heirs.is_empty() and people.has(str(p.father)) and people[p.father].alive: heirs.append(p.father)
	if heirs.is_empty() and people.has(str(p.mother)) and people[p.mother].alive: heirs.append(p.mother)
	if heirs.is_empty():
		for other_id in people:
			if other_id != id and people[other_id].alive and people[other_id].house == house_id: heirs.append(other_id)
	heirs.sort_custom(func(a, b): return int(people[a].age) < int(people[b].age))
	if heirs.is_empty():
		var eligible: Array[String] = []
		for other_id in people:
			if people[other_id].alive: eligible.append(other_id)
		eligible.sort()
		for county_id in counties:
			if counties[county_id].holder == id and not eligible.is_empty(): counties[county_id].holder = eligible[0]
		if houses.has(house_id): houses[house_id].head = ""
		log.push_front("%sが亡くなり、%s家は断絶した。領地は他家に分配された。" % [p.name, houses.get(house_id, {}).get("name", "一族")])
		return
	var heir_id := str(heirs[0])
	for county_id in counties:
		if counties[county_id].holder == id: counties[county_id].holder = heir_id
	if houses.has(house_id) and (houses[house_id].head == id): houses[house_id].head = heir_id
	log.push_front("%sが亡くなり、%sが領地と家督を継いだ。" % [p.name, people[heir_id].name])
	if selected_person == id: selected_person = heir_id

func invest_in_county(county_id: String) -> bool:
	if not counties.has(county_id): return false
	var county: Dictionary = counties[county_id]
	var holder: Dictionary = people.get(str(county.holder), {})
	if holder.is_empty() or str(holder.get("house", "")) != PLAYER_HOUSE_ID: return false
	if int(county.development) >= MAX_DEVELOPMENT: return false
	var house: Dictionary = houses.get(PLAYER_HOUSE_ID, {})
	if int(house.get("treasury", 0)) < DEVELOPMENT_COST: return false
	_upgrade_county(county_id, PLAYER_HOUSE_ID)
	state_changed.emit()
	return true

func _collect_taxes() -> void:
	var income_by_house: Dictionary = {}
	for house_id in houses: income_by_house[house_id] = 0
	for county_id in counties:
		var holder: Dictionary = people.get(str(counties[county_id].holder), {})
		var house_id := str(holder.get("house", ""))
		if income_by_house.has(house_id): income_by_house[house_id] += int(counties[county_id].income)
	for house_id in houses:
		var income := int(income_by_house[house_id])
		houses[house_id].treasury = int(houses[house_id].get("treasury", 0)) + income
		if income > 0:
			log.push_front("%s家は年貢として%d金貨を得た。" % [houses[house_id].name, income])

func _run_cpu_actions() -> void:
	var cpu_houses: Array[String] = []
	for house_id in houses:
		if str(house_id) != PLAYER_HOUSE_ID: cpu_houses.append(str(house_id))
	cpu_houses.sort()
	for house_id in cpu_houses:
		if int(houses[house_id].get("treasury", 0)) < DEVELOPMENT_COST: continue
		var chosen_id := ""
		var best_score := -INF
		for county_id in counties:
			var county: Dictionary = counties[county_id]
			var holder: Dictionary = people.get(str(county.holder), {})
			if str(holder.get("house", "")) != house_id: continue
			var development := int(county.development)
			if development >= MAX_DEVELOPMENT: continue
			var score := float(MAX_DEVELOPMENT - development)
			var personality := str(houses[house_id].get("personality", ""))
			if personality == "慎重派": score += float(county.fort) * 2.0
			elif personality == "強欲": score = float(county.income) + score * 0.1
			if score > best_score:
				chosen_id = str(county_id)
				best_score = score
		if chosen_id != "":
			_upgrade_county(chosen_id, house_id)

func _upgrade_county(county_id: String, house_id: String) -> void:
	var county: Dictionary = counties[county_id]
	var house: Dictionary = houses[house_id]
	house.treasury = int(house.get("treasury", 0)) - DEVELOPMENT_COST
	county.development = int(county.development) + 1
	county.income = int(county.income) + 2
	log.push_front("%s家は%sを開発した（開発度%d）。" % [house.name, county.name, county.development])

func save_game() -> bool:
	var save_counties: Dictionary = counties.duplicate(true)
	for county_id in save_counties:
		var encoded_points: Array = []
		for point in save_counties[county_id].points:
			encoded_points.append([point.x, point.y])
		save_counties[county_id].points = encoded_points
	var data := {"version":2,"year":year,"houses":houses,"people":people,"counties":save_counties,"log":log,"selected_person":selected_person}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(data))
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH): return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null: return false
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("people") or not parsed.has("counties"): return false
	year = int(parsed.get("year", 1066))
	houses = parsed.get("houses", {})
	people = parsed.get("people", {})
	counties = parsed.get("counties", {})
	for house_id in houses:
		houses[house_id].name = HOUSE_NAMES.get(str(house_id), str(houses[house_id].get("name", "一族")))
		houses[house_id].treasury = int(houses[house_id].get("treasury", 35))
	for person_id in people:
		if PERSON_NAMES.has(str(person_id)):
			people[person_id].name = PERSON_NAMES[person_id]
			people[person_id].traits = PERSON_TRAITS[person_id]
	for county_id in counties:
		counties[county_id].name = COUNTY_NAMES.get(str(county_id), str(counties[county_id].get("name", "領地")))
		counties[county_id].site = COUNTY_SITES.get(str(county_id), str(counties[county_id].get("site", "集落")))
		var points: Array = []
		for point in counties[county_id].get("points", []):
			if point is Array and point.size() == 2: points.append(Vector2(float(point[0]), float(point[1])))
		counties[county_id].points = points
	log.clear()
	if int(parsed.get("version", 1)) < 2:
		log.append("旧版のセーブデータを日本語版に移行した。")
	else:
		for entry in parsed.get("log", []): log.append(str(entry))
	selected_person = str(parsed.get("selected_person", "p1"))
	state_changed.emit()
	return true
