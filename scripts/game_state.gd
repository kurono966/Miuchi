extends Node

signal state_changed
signal sound_requested(sound_name: String)
signal ui_flash_requested(node: Control, color: Color, duration: float)

const SAVE_PATH := "user://crownlands_save.json"
const DEFAULT_PLAYER_HOUSE_ID := "h1"
const DEVELOPMENT_COST := 20
const MAX_DEVELOPMENT := 10
const TAX_POLICY_NAMES := {"light":"軽税","standard":"標準","heavy":"重税"}
const GOVERNANCE_ROLES := {
	"steward":{"name":"財務長","duty":"年貢・開発・国庫を整える","skill":"stewardship"},
	"marshal":{"name":"軍務長","duty":"治安と領地の守りを担う","skill":"martial"},
	"chancellor":{"name":"外交長","duty":"諸侯との交渉と王権の正統性を支える","skill":"diplomacy"},
	"spymaster":{"name":"内政長","duty":"不満の芽や陰謀を見張る","skill":"intrigue"}
}
const RANDOM_EVENTS := {
	"drought":{"title":"凶作の年","description":"{county}で雨が少なく、収穫が落ちています。領民を救うか、国庫を優先するか決めてください。","choices":[{"id":"aid","label":"備蓄を配る（国庫 −10）","treasury":-10,"order":5,"stability":3,"prosperity":-1},{"id":"withhold","label":"年貢を取り立てる（国庫 +5）","treasury":5,"order":-8,"stability":-5,"prosperity":-4,"county_income":-1}]},
	"fair":{"title":"街道の大市","description":"{county}で大市を開く案が出ています。商人は投資を求めています。","choices":[{"id":"sponsor","label":"市を後援する（国庫 +6）","treasury":6,"prosperity":5,"stability":2,"legitimacy":2},{"id":"ordinary","label":"通常の市を認める（国庫 +7）","treasury":7,"prosperity":2}]},
	"petition":{"title":"領民の嘆願","description":"{county}の領民が、重い負担を見直すよう嘆願に来ました。","choices":[{"id":"grant","label":"負担を軽くする（国庫 −6）","treasury":-6,"order":6,"stability":5,"legitimacy":3},{"id":"deny","label":"嘆願を退ける（国庫 +8）","treasury":8,"order":-8,"stability":-6,"legitimacy":-4}]},
	"bandits":{"title":"街道に盗賊","description":"{county}へ向かう街道で盗賊が商人を襲っています。","choices":[{"id":"patrol","label":"巡回隊を送る（国庫 −8）","treasury":-8,"order":8,"stability":2},{"id":"ignore","label":"対応を見送る","treasury":0,"order":-7,"prosperity":-3}]},
	"unrest":{"title":"領内の騒擾","description":"国の安定が揺らぎ、{county}で領民と兵の不満が高まっています。","choices":[{"id":"listen","label":"代表者と話し合う（国庫 −8）","treasury":-8,"order":5,"stability":7,"legitimacy":4},{"id":"force","label":"兵を出して鎮める","treasury":0,"order":-2,"stability":-5,"legitimacy":-6}]}
}
const COUNTY_NEIGHBORS := {
	"c1":["c2","c3","c5"], "c2":["c1","c3","c4","c6","c7"],
	"c3":["c1","c2","c4"], "c4":["c2","c3","c7"],
	"c5":["c1","c6"], "c6":["c2","c5","c7"], "c7":["c2","c4","c6"]
}
const HOUSE_NAMES := {"h1":"アシュフォード家", "h2":"ウィクリフ家", "h3":"フェンウィック家"}
const PERSON_NAMES := {"p1":"エドマンド・アシュフォード", "p2":"マティルダ・アシュフォード", "p3":"ロバート・アシュフォード", "p4":"アリス・アシュフォード", "p5":"ヒュー・ウィクリフ", "p6":"エレノア・ウィクリフ", "p7":"トマス・ウィクリフ", "p8":"アグネス・フェンウィック", "p9":"イザベル・フェンウィック"}
const PERSON_TRAITS := {"p1":"誠実・野心家", "p2":"忍耐強い・博識", "p3":"勇敢・公正", "p4":"機知に富む・慈悲深い", "p5":"慎重・抜け目ない", "p6":"外交的・忍耐強い", "p7":"好奇心旺盛・勇敢", "p8":"野心家・狡猾", "p9":"観察眼・親切"}
const COUNTY_NAMES := {"c1":"アシュフォード", "c2":"メアベール", "c3":"ノースウォッチ", "c4":"ウィクリフ", "c5":"フェンマーチ", "c6":"グレイフェン", "c7":"レイヴンズムーア"}
const COUNTY_SITES := {"c1":"領主の城", "c2":"市場町", "c3":"山城", "c4":"城壁都市", "c5":"川辺の村", "c6":"見張り塔", "c7":"農村"}
const CHILD_GIVEN_NAMES := ["ウィリアム", "エリザベス", "ジョン", "マーガレット", "ヘンリー", "キャサリン", "エドワード", "アン", "リチャード", "ジョーン", "トマス", "セシリー", "ロバート", "エレノア", "ジェフリー", "アリス"]
var year: int = 1066
var selected_person: String = "p1"
var player_house_id: String = DEFAULT_PLAYER_HOUSE_ID
var current_realm_id: String = "r1"
var campaign_started: bool = false
var campaign_status: String = "setup"
var campaign_start_year: int = 1066
var realms: Dictionary = {}
var houses: Dictionary = {}
var people: Dictionary = {}
var counties: Dictionary = {}
var log: Array[String] = []
var treaties: Dictionary = {}
var wars: Dictionary = {}
var pending_event: Dictionary = {}
var network_multiplayer := false
var human_house_ids: Array[String] = []

func _ready() -> void:
	new_game()

func new_game() -> void:
	year = 1066
	player_house_id = DEFAULT_PLAYER_HOUSE_ID
	human_house_ids = [player_house_id]
	network_multiplayer = false
	current_realm_id = "r1"
	campaign_started = false
	campaign_status = "setup"
	campaign_start_year = year
	realms = {
		"r1":{"name":"王冠の辺境領", "house":"h1", "treasury":45, "description":"西の街道と農地を押さえる辺境領。国庫に余裕があり、家督をめぐる人材も多い。"},
		"r2":{"name":"北方諸侯領", "house":"h2", "treasury":40, "description":"城壁都市と山城を擁する北方の領国。領地が多く、防衛に優れる。"},
		"r3":{"name":"フェン湿原領", "house":"h3", "treasury":35, "description":"川辺の村と湿原の見張り塔を治める南方領。領地は小さいが、成長の余地が大きい。"}
	}
	houses = {
		"h1": {"name":"アシュフォード家", "color":"#a7433f", "head":"p1", "treasury":15, "personality":"野心家", "inheritance_law":"primogeniture", "designated_heir":"", "levies":300, "army_location":"c1"},
		"h2": {"name":"ウィクリフ家", "color":"#477c9b", "head":"p5", "treasury":12, "personality":"慎重派", "inheritance_law":"primogeniture", "designated_heir":"", "levies":300, "army_location":"c4"},
		"h3": {"name":"フェンウィック家", "color":"#85804b", "head":"p8", "treasury":10, "personality":"強欲", "inheritance_law":"primogeniture", "designated_heir":"", "levies":300, "army_location":"c5"}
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
	_ensure_simulation_data()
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
	treaties = {}
	wars = {}
	pending_event = {}
	selected_person = "p1"
	state_changed.emit()

func _ensure_simulation_data(fill_vacancies: bool = true) -> void:
	for house_id in houses:
		houses[house_id].generation = maxi(1, int(houses[house_id].get("generation", 1)))
	for person_id in people:
		_ensure_person_data(str(person_id))
	for realm_id in realms:
		_ensure_realm_data(str(realm_id))
		if fill_vacancies: _auto_appoint_officials(str(realm_id))

func _ensure_person_data(person_id: String) -> void:
	if not people.has(person_id): return
	var person: Dictionary = people[person_id]
	var stats: Dictionary = person.get("stats", {})
	if stats.is_empty(): stats = _generate_person_stats(person_id, person)
	person.stats = stats
	person.health = clampi(int(person.get("health", 75)), 0, 100)
	person.trust = clampi(int(person.get("trust", 60)), 0, 100)
	person.ambition = clampi(int(person.get("ambition", 50)), 0, 100)
	people[person_id] = person

func _create_initial_spouse(founder_id: String) -> void:
	if not people.has(founder_id): return
	var founder: Dictionary = people[founder_id]
	var spouse_id := "%s_spouse" % founder_id
	if people.has(spouse_id): return
	var house_id := str(founder.get("house", ""))
	var house_name := str(houses.get(house_id, {}).get("name", "新しき家")).trim_suffix("家")
	var spouse_sex := "F" if str(founder.get("sex", "M")) == "M" else "M"
	var given_name := "エレノア" if spouse_sex == "F" else "ウィリアム"
	var traits := "忍耐強い・外交的" if spouse_sex == "F" else "公正・慎重"
	people[spouse_id] = {"name":"%s・%s" % [given_name, house_name],"age":23,"sex":spouse_sex,"house":house_id,"father":"","mother":"","spouse":founder_id,"children":[],"alive":true,"max_age":79,"traits":traits,"titles":[]}
	people[founder_id].spouse = spouse_id
	_ensure_person_data(spouse_id)

func _generate_person_stats(person_id: String, person: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = _stable_id_seed(person_id)
	var stats := {"stewardship":rng.randi_range(6, 14),"diplomacy":rng.randi_range(6, 14),"martial":rng.randi_range(6, 14),"learning":rng.randi_range(6, 14),"intrigue":rng.randi_range(6, 14)}
	var traits := str(person.get("traits", ""))
	if traits.contains("誠実") or traits.contains("公正"): stats.stewardship += 2
	if traits.contains("外交") or traits.contains("慈悲"): stats.diplomacy += 2
	if traits.contains("勇敢"): stats.martial += 2
	if traits.contains("博識") or traits.contains("観察"): stats.learning += 2
	if traits.contains("狡猾") or traits.contains("抜け目"): stats.intrigue += 2
	for key in stats: stats[key] = clampi(int(stats[key]), 1, 20)
	return stats

func _stable_id_seed(text: String) -> int:
	var result := 17
	for byte in text.to_utf8_buffer(): result = posmod(result * 31 + int(byte), 2147483647)
	return result

func _ensure_realm_data(realm_id: String) -> void:
	if not realms.has(realm_id): return
	var realm: Dictionary = realms[realm_id]
	realm.stability = clampi(int(realm.get("stability", 58)), 0, 100)
	realm.prosperity = clampi(int(realm.get("prosperity", 52)), 0, 100)
	realm.order = clampi(int(realm.get("order", 58)), 0, 100)
	realm.legitimacy = clampi(int(realm.get("legitimacy", 55)), 0, 100)
	var realm_house := str(realm.get("house", ""))
	realm.treasury = maxi(0, int(realm.get("treasury", houses.get(realm_house, {}).get("treasury", 25))))
	realm.tax_policy = str(realm.get("tax_policy", "standard")) if TAX_POLICY_NAMES.has(str(realm.get("tax_policy", "standard"))) else "standard"
	var offices: Dictionary = realm.get("offices", {})
	for role_id in GOVERNANCE_ROLES:
		if not offices.has(role_id): offices[role_id] = ""
	realm.offices = offices
	realms[realm_id] = realm

func _auto_appoint_officials(realm_id: String) -> void:
	if not realms.has(realm_id): return
	var realm: Dictionary = realms[realm_id]
	var house_id := str(realm.get("house", ""))
	var offices: Dictionary = realm.get("offices", {})
	var used: Array[String] = []
	for role_id in GOVERNANCE_ROLES:
		var current := str(offices.get(role_id, ""))
		if _valid_official(current, house_id): used.append(current)
		else: offices[role_id] = ""
	for role_id in GOVERNANCE_ROLES:
		if str(offices.get(role_id, "")) != "": continue
		var skill_name := str(GOVERNANCE_ROLES[role_id].skill)
		var best_id := ""
		var best_score := -1
		for person_id in people:
			if not _valid_official(str(person_id), house_id) or used.has(str(person_id)): continue
			var score := int(people[person_id].get("stats", {}).get(skill_name, 5))
			if score > best_score: best_id = str(person_id); best_score = score
		if best_id == "":
			for person_id in people:
				if not _valid_official(str(person_id), house_id): continue
				var score := int(people[person_id].get("stats", {}).get(skill_name, 5))
				if score > best_score: best_id = str(person_id); best_score = score
		if best_id != "": offices[role_id] = best_id; used.append(best_id)
	realm.offices = offices
	realms[realm_id] = realm

func _valid_official(person_id: String, house_id: String) -> bool:
	return people.has(person_id) and bool(people[person_id].get("alive", false)) and int(people[person_id].get("age", 0)) >= 16 and str(people[person_id].get("house", "")) == house_id

func realm_for_house(house_id: String) -> String:
	for realm_id in realms:
		if str(realms[realm_id].get("house", "")) == house_id: return str(realm_id)
	return ""

func role_of_person(person_id: String, realm_id: String = "") -> String:
	if realm_id == "": realm_id = current_realm_id
	if not realms.has(realm_id): return ""
	for role_id in realms[realm_id].get("offices", {}):
		if str(realms[realm_id].offices[role_id]) == person_id: return str(role_id)
	return ""

func appoint_official(actor_house: String, role_id: String, person_id: String) -> bool:
	if not GOVERNANCE_ROLES.has(role_id): return false
	var realm_id := realm_for_house(actor_house)
	if realm_id == "" or not _valid_official(person_id, actor_house): return false
	realms[realm_id].offices[role_id] = person_id
	log.push_front("%sを%sに任じた。" % [people[person_id].name, GOVERNANCE_ROLES[role_id].name])
	state_changed.emit()
	return true

func set_tax_policy(actor_house: String, policy: String) -> bool:
	if not TAX_POLICY_NAMES.has(policy): return false
	var realm_id := realm_for_house(actor_house)
	if realm_id == "" or not realms.has(realm_id): return false
	realms[realm_id].tax_policy = policy
	log.push_front("国の税制を%sに定めた。" % TAX_POLICY_NAMES[policy])
	state_changed.emit()
	return true

func office_skill(realm_id: String, role_id: String) -> int:
	if not realms.has(realm_id) or not GOVERNANCE_ROLES.has(role_id): return 5
	var offices: Dictionary = realms[realm_id].get("offices", {})
	var person_id := str(offices.get(role_id, ""))
	if not people.has(person_id) or not _valid_official(person_id, str(realms[realm_id].get("house", ""))): return 5
	var stat_name := str(GOVERNANCE_ROLES[role_id].skill)
	return int(people[person_id].get("stats", {}).get(stat_name, 5))

func _apply_governance() -> void:
	for realm_id in realms:
		_ensure_realm_data(str(realm_id))
		var realm: Dictionary = realms[realm_id]
		var house_id := str(realm.get("house", ""))
		var offices: Dictionary = realm.get("offices", {})
		for role_id in offices:
			var official_id := str(offices[role_id])
			if official_id != "" and not _valid_official(official_id, house_id):
				offices[role_id] = ""
				if human_house_ids.has(house_id): log.push_front("%sが%sを退き、役職が空席になった。" % [people.get(official_id, {}).get("name", "人物"), GOVERNANCE_ROLES[role_id].name])
		realm.offices = offices
		if not human_house_ids.has(house_id): _auto_appoint_officials(str(realm_id))
		realm = realms[realm_id]
		offices = realm.get("offices", {})
		var stewardship := office_skill(str(realm_id), "steward")
		var martial := office_skill(str(realm_id), "marshal")
		var diplomacy := office_skill(str(realm_id), "chancellor")
		var intrigue := office_skill(str(realm_id), "spymaster")
		var wars_active := 0
		for war in wars.values():
			if str(war.get("attacker", "")) == house_id or str(war.get("defender", "")) == house_id: wars_active += 1
		realm.prosperity = clampi(int(realm.prosperity) + int(round(float(stewardship - 10) / 4.0)), 0, 100)
		realm.order = clampi(int(realm.order) + int(round(float(martial - 10) / 4.0)) - wars_active, 0, 100)
		realm.legitimacy = clampi(int(realm.legitimacy) + int(round(float(diplomacy - 10) / 4.0)), 0, 100)
		var average_skill := stewardship + martial + diplomacy + intrigue
		var trust_sum := 0
		var trust_count := 0
		for person_id in people:
			var person: Dictionary = people[person_id]
			if str(person.get("house", "")) != house_id or not bool(person.get("alive", false)): continue
			if year % 3 == 0:
				var policy := str(realm.get("tax_policy", "standard"))
				if int(realm.stability) < 35: person.trust = maxi(0, int(person.trust) - 2)
				elif policy == "heavy": person.trust = maxi(0, int(person.trust) - 1)
				elif int(realm.stability) >= 65: person.trust = mini(100, int(person.trust) + 1)
				var role_id := role_of_person(str(person_id), str(realm_id))
				if int(person.get("age", 0)) >= 16 and role_id == "": person.ambition = mini(100, int(person.ambition) + 1)
				elif role_id != "": person.ambition = maxi(0, int(person.ambition) - 1)
			people[person_id] = person
			trust_sum += int(person.get("trust", 60))
			trust_count += 1
		var average_trust := int(float(trust_sum) / float(maxi(1, trust_count)))
		var official_ids: Array[String] = []
		for official_id in offices.values():
			if str(official_id) != "": official_ids.append(str(official_id))
		var unique_officials := {}
		for official_id in official_ids: unique_officials[official_id] = true
		var overwork := maxi(0, official_ids.size() - unique_officials.size())
		var stability_change := int(round(float(average_skill - 40) / 12.0)) + int(round(float(int(realm.legitimacy) - 50) / 25.0)) + int(floor(float(average_trust - 50) / 25.0)) - wars_active - overwork
		if str(realm.get("tax_policy", "standard")) == "light":
			realm.order = clampi(int(realm.order) + 1, 0, 100)
			stability_change += 1
		elif str(realm.get("tax_policy", "standard")) == "heavy":
			realm.order = clampi(int(realm.order) - 1, 0, 100)
			stability_change -= 1
		realm.stability = clampi(int(realm.stability) + stability_change, 0, 100)
		realm["last_council"] = {"stewardship":stewardship,"martial":martial,"diplomacy":diplomacy,"intrigue":intrigue,"trust":average_trust,"stability_change":stability_change}
		realms[realm_id] = realm

func governance_summary(realm_id: String = "") -> String:
	if realm_id == "": realm_id = current_realm_id
	if not realms.has(realm_id): return "国の状態を読み込めません。"
	var realm: Dictionary = realms[realm_id]
	return "安定 %d  ・  繁栄 %d  ・  治安 %d  ・  正統性 %d  ・  税制 %s" % [int(realm.stability), int(realm.prosperity), int(realm.order), int(realm.legitimacy), TAX_POLICY_NAMES.get(str(realm.get("tax_policy", "standard")), "標準")]

func person_status_text(person_id: String) -> String:
	if not people.has(person_id): return ""
	var person: Dictionary = people[person_id]
	var stats: Dictionary = person.get("stats", {})
	var role_names: Array[String] = []
	if realms.has(current_realm_id):
		for role_id in realms[current_realm_id].get("offices", {}):
			if str(realms[current_realm_id].offices[role_id]) == person_id and GOVERNANCE_ROLES.has(role_id): role_names.append(str(GOVERNANCE_ROLES[role_id].name))
	var role_text := "役職：%s" % "・".join(role_names) if not role_names.is_empty() else "役職なし"
	return "統治 %d  外交 %d  武勇 %d  学識 %d  諜報 %d\n健康 %d  信頼 %d  野心 %d  ・  %s" % [int(stats.get("stewardship", 5)), int(stats.get("diplomacy", 5)), int(stats.get("martial", 5)), int(stats.get("learning", 5)), int(stats.get("intrigue", 5)), int(person.get("health", 75)), int(person.get("trust", 60)), int(person.get("ambition", 50)), role_text]

func available_realms() -> Array[String]:
	var result: Array[String] = []
	for realm_id in realms: result.append(str(realm_id))
	result.sort()
	return result

func lords_for_realm(realm_id: String) -> Array[String]:
	var result: Array[String] = []
	if not realms.has(realm_id): return result
	var house_id := str(realms[realm_id].house)
	for person_id in people:
		if people[person_id].alive and str(people[person_id].house) == house_id: result.append(str(person_id))
	result.sort_custom(func(a, b):
		if a == b: return false
		if a == str(houses[house_id].head): return true
		if b == str(houses[house_id].head): return false
		if int(people[a].age) == int(people[b].age): return a < b
		return int(people[a].age) > int(people[b].age)
	)
	return result

func start_campaign(realm_id: String, lord_id: String) -> bool:
	if not realms.has(realm_id) or not people.has(lord_id): return false
	var house_id := str(realms[realm_id].house)
	if str(people[lord_id].house) != house_id or not people[lord_id].alive: return false
	new_game()
	current_realm_id = realm_id
	player_house_id = house_id
	human_house_ids = [house_id]
	campaign_started = true
	campaign_status = "active"
	campaign_start_year = year
	houses[house_id].head = lord_id
	for county_id in counties:
		if house_of(str(counties[county_id].holder)) == house_id: counties[county_id].holder = lord_id
	for other_house in houses:
		if str(other_house) == house_id: continue
		var location := str(houses[other_house].get("army_location", ""))
		if location == "" or house_of(str(counties.get(location, {}).get("holder", ""))) != str(other_house):
			for county_id in counties:
				if house_of(str(counties[county_id].holder)) == str(other_house):
					houses[other_house].army_location = str(county_id); break
	selected_person = lord_id
	people[lord_id].titles.clear()
	for county_id in counties:
		if counties[county_id].holder == lord_id: people[lord_id].titles.append(str(counties[county_id].name))
	log = ["%sで%sを当主に選び、年代記が始まった。" % [realms[realm_id].name, people[lord_id].name], "役職に人材を配し、家系と国の安定を育てよう。"]
	state_changed.emit()
	return true

func start_custom_campaign(county_id: String, ruler_name: String, house_name: String, sex: String) -> bool:
	if not counties.has(county_id) or ruler_name.strip_edges().is_empty() or house_name.strip_edges().is_empty(): return false
	if sex not in ["M", "F"]: return false
	new_game()
	var house_id := "h_player"
	var person_id := "p_player"
	var clean_house := house_name.strip_edges()
	if not clean_house.ends_with("家"): clean_house += "家"
	var clean_ruler := ruler_name.strip_edges()
	houses[house_id] = {"name":clean_house,"color":"#9a7045","head":person_id,"treasury":15,"personality":"野心家","inheritance_law":"primogeniture","designated_heir":"","generation":1,"levies":300,"army_location":county_id}
	people[person_id] = {"name":clean_ruler,"age":25,"sex":sex,"house":house_id,"father":"","mother":"","spouse":"","children":[],"alive":true,"max_age":75,"traits":"野心家・統治者","titles":[str(counties[county_id].name)]}
	_ensure_person_data(person_id)
	_create_initial_spouse(person_id)
	counties[county_id].holder = person_id
	player_house_id = house_id
	human_house_ids = [house_id]
	for other_house in houses:
		if str(other_house) == house_id: continue
		var location := str(houses[other_house].get("army_location", ""))
		if location == "" or house_of(str(counties.get(location, {}).get("holder", ""))) != str(other_house):
			for remaining_county in counties:
				if house_of(str(counties[remaining_county].holder)) == str(other_house):
					houses[other_house].army_location = str(remaining_county); break
	current_realm_id = "custom"
	realms[current_realm_id] = {"name":"%s領" % counties[county_id].name,"house":house_id,"treasury":30,"description":"%sを本拠地として新たな家を興す。" % counties[county_id].name}
	_ensure_realm_data(current_realm_id)
	_auto_appoint_officials(current_realm_id)
	campaign_started = true
	campaign_status = "active"
	campaign_start_year = year
	selected_person = person_id
	log = ["%sの地で%s家が旗揚げした。" % [counties[county_id].name, clean_house], "評議会に人材を配し、安定した国を次の世代へ渡そう。"]
	state_changed.emit()
	return true

func house_of(person_id: String) -> String:
	return str(people.get(person_id, {}).get("house", ""))

func create_network_player(county_id: String, peer_id: int, ruler_name: String, house_name: String, sex: String) -> String:
	if not network_multiplayer or not counties.has(county_id) or sex not in ["M", "F"]: return ""
	if ruler_name.strip_edges().is_empty() or house_name.strip_edges().is_empty(): return ""
	for human_house in human_house_ids:
		for county in counties.values():
			if house_of(str(county.holder)) == human_house and str(county.name) == str(counties[county_id].name): return ""
	var house_id := "h_net_%d" % peer_id
	var person_id := "p_net_%d" % peer_id
	if houses.has(house_id) or people.has(person_id): return ""
	var clean_house := house_name.strip_edges()
	if not clean_house.ends_with("家"): clean_house += "家"
	var colors := ["#537c73", "#7b638f", "#9a7045", "#526a9a", "#8a5e63"]
	var color: String = colors[(peer_id - 2) % colors.size()]
	houses[house_id] = {"name":clean_house,"color":color,"head":person_id,"treasury":15,"personality":"野心家","inheritance_law":"primogeniture","designated_heir":"","generation":1,"levies":300,"army_location":county_id}
	people[person_id] = {"name":ruler_name.strip_edges(),"age":25,"sex":sex,"house":house_id,"father":"","mother":"","spouse":"","children":[],"alive":true,"max_age":75,"traits":"野心家・統治者","titles":[str(counties[county_id].name)]}
	_ensure_person_data(person_id)
	_create_initial_spouse(person_id)
	counties[county_id].holder = person_id
	human_house_ids.append(house_id)
	var realm_id := "r_net_%d" % peer_id
	realms[realm_id] = {"name":"%s領" % counties[county_id].name,"house":house_id,"treasury":30,"description":"%sを本拠地とする新たな領国。" % counties[county_id].name}
	_ensure_realm_data(realm_id)
	_auto_appoint_officials(realm_id)
	log.push_front("%sの地で%s家が旗揚げした。" % [counties[county_id].name, clean_house])
	state_changed.emit()
	return house_id

func advance_year() -> void:
	if not campaign_started or campaign_status != "active": return
	sound_requested.emit("advance_year")
	year += 1
	_collect_taxes()
	_run_cpu_actions()
	_run_cpu_marriages()
	_run_cpu_diplomacy()
	_run_cpu_wars()
	var deaths: Array[String] = []
	for id in people:
		var p: Dictionary = people[id]
		if p.alive:
			p.age += 1
			var personal_rng := RandomNumberGenerator.new()
			personal_rng.seed = int(year * 104729 + _stable_id_seed(str(id)))
			if int(p.age) >= 55 and int(p.age) % 2 == 0: p.health = maxi(0, int(p.get("health", 75)) - 1)
			if int(p.age) >= 8 and int(p.age) < 16 and personal_rng.randf() < 0.18:
				var stat_names: Array = p.get("stats", {}).keys()
				if not stat_names.is_empty():
					var trained_stat = stat_names[personal_rng.randi_range(0, stat_names.size() - 1)]
					p.stats[trained_stat] = mini(20, int(p.stats[trained_stat]) + 1)
			if int(p.age) >= int(p.get("max_age", 75)) or (int(p.age) >= 65 and int(p.health) <= 20 and personal_rng.randf() < 0.12): deaths.append(str(id))
			people[id] = p
	for id in deaths: _kill_and_inherit(id)
	_run_births()
	_apply_governance()
	_process_yearly_event()
	log.push_front("%d年。冬の間に%d人が亡くなった。" % [year, deaths.size()])
	_update_campaign_status()
	if log.size() > 60: log.resize(60)
	state_changed.emit()

func execute_player_command(command: Dictionary) -> bool:
	return execute_command(player_house_id, command)

func execute_command(actor_house_id: String, command: Dictionary) -> bool:
	if not campaign_started or not houses.has(actor_house_id): return false
	var kind := str(command.get("type", ""))
	if campaign_status != "active" and kind != "event": return false
	match kind:
		"advance_year":
			if actor_house_id != player_house_id: return false
			advance_year(); return true
		"event":
			if actor_house_id != player_house_id: return false
			return resolve_event(str(command.get("choice", "")))
		"appoint": return appoint_official(actor_house_id, str(command.get("role", "")), str(command.get("person_id", "")))
		"tax_policy": return set_tax_policy(actor_house_id, str(command.get("policy", "standard")))
		"invest": return _invest_in_county(actor_house_id, str(command.get("county_id", "")))
		"marriage": return _propose_marriage_for(actor_house_id, str(command.get("person_id", "")), str(command.get("candidate_id", "")))
		"inheritance": return _set_inheritance_law_for(actor_house_id, str(command.get("law", "")), str(command.get("heir_id", "")))
		"recruit": return recruit_soldiers(actor_house_id, int(command.get("amount", 100)))
		"move_army": return _move_army(actor_house_id, str(command.get("county_id", "")))
		"diplomacy": return _diplomacy_action(actor_house_id, str(command.get("target_house", "")), str(command.get("action", "")))
		"declare_war": return _declare_war(actor_house_id, str(command.get("target_house", "")))
		"peace": return _offer_peace(actor_house_id, str(command.get("target_house", "")))
		"attack": return _attack_county(actor_house_id, str(command.get("county_id", "")))
	return false

func _update_campaign_status() -> void:
	if network_multiplayer: return
	var living_members := 0
	var owned_counties := 0
	for person in people.values():
		if person.alive and str(person.house) == player_house_id: living_members += 1
	for county in counties.values():
		if house_of(str(county.holder)) == player_house_id: owned_counties += 1
	if living_members == 0 or owned_counties == 0:
		campaign_status = "defeat"
		log.push_front("一族または領地を失い、年代記はここで途絶えた。")
	else:
		campaign_status = "active"

func set_inheritance_law(law: String, heir_id: String = "") -> bool:
	return _set_inheritance_law_for(player_house_id, law, heir_id)

func _set_inheritance_law_for(actor_house_id: String, law: String, heir_id: String = "") -> bool:
	if law not in ["primogeniture", "partition", "designated"]: return false
	if law == "designated" and (not people.has(heir_id) or not people[heir_id].alive or house_of(heir_id) != actor_house_id): return false
	houses[actor_house_id].inheritance_law = law
	houses[actor_house_id].designated_heir = heir_id if law == "designated" else ""
	var law_names := {"primogeniture":"長子相続","partition":"均等分割","designated":"単独相続"}
	log.push_front("継承法を%sに定めた。" % law_names[law])
	state_changed.emit()
	return true

func recruit_soldiers(house_id: String, amount: int = 100) -> bool:
	if not houses.has(house_id) or amount <= 0: return false
	var cost := ceili(float(amount) / 10.0)
	var realm_id := realm_for_house(house_id)
	if realm_id == "" or int(realms[realm_id].get("treasury", 0)) < cost: return false
	realms[realm_id].treasury -= cost
	houses[house_id].levies = int(houses[house_id].get("levies", 0)) + amount
	log.push_front("%sが%d人を徴兵した（%d金貨）。" % [houses[house_id].name, amount, cost])
	state_changed.emit()
	return true

func move_army(target_county_id: String) -> bool:
	return _move_army(player_house_id, target_county_id)

func _move_army(actor_house_id: String, target_county_id: String) -> bool:
	if not counties.has(target_county_id) or not houses.has(actor_house_id): return false
	var current := str(houses[actor_house_id].get("army_location", ""))
	if current == "" or house_of(str(counties[target_county_id].holder)) != actor_house_id: return false
	if not COUNTY_NEIGHBORS.get(current, []).has(target_county_id): return false
	houses[actor_house_id].army_location = target_county_id
	log.push_front("%sの軍が%sへ移動した。" % [houses[actor_house_id].name, counties[target_county_id].name])
	if actor_house_id == player_house_id: state_changed.emit()
	return true

func _pair_key(first: String, second: String) -> String:
	var pair := [first, second]
	pair.sort()
	return "%s|%s" % [pair[0], pair[1]]

func diplomacy_action(target_house: String, action: String) -> bool:
	sound_requested.emit("diplomacy")
	return _diplomacy_action(player_house_id, target_house, action)

func _diplomacy_action(actor_house: String, target_house: String, action: String) -> bool:
	if actor_house == target_house or not houses.has(actor_house) or not houses.has(target_house): return false
	var key := _pair_key(actor_house, target_house)
	var relation: Dictionary = treaties.get(key, {"opinion":0,"alliance":false,"non_aggression":false})
	if wars.has(key): return false
	match action:
		"alliance":
			if bool(relation.alliance):
				relation.alliance = false
			else:
				var acceptance := int(relation.opinion) + _house_counties(actor_house) - _house_counties(target_house)
				var target_style := str(houses[target_house].get("personality", ""))
				var threshold := 0 if target_style == "強欲" else (8 if target_style == "慎重派" else 4)
				if acceptance < threshold:
					log.push_front("%sは%sとの同盟を断った。贈与で関係を改善できる。" % [houses[target_house].name, houses[actor_house].name])
					if actor_house == player_house_id: state_changed.emit()
					return true
				relation.alliance = true
		"non_aggression": relation.non_aggression = not bool(relation.non_aggression)
		"gift":
			if int(houses[actor_house].treasury) < 10: return false
			houses[actor_house].treasury -= 10
			relation.opinion = int(relation.opinion) + 25
			log.push_front("%sが%sへ10金貨を贈った。" % [houses[actor_house].name, houses[target_house].name])
		_: return false
	treaties[key] = relation
	if action != "gift": log.push_front("%sと%sの外交関係が変化した。" % [houses[actor_house].name, houses[target_house].name])
	if actor_house == player_house_id: state_changed.emit()
	return true

func declare_war(target_house: String) -> bool:
	return _declare_war(player_house_id, target_house)

func offer_peace(target_house: String) -> bool:
	return _offer_peace(player_house_id, target_house)

func _offer_peace(actor_house_id: String, target_house: String) -> bool:
	var key := _pair_key(actor_house_id, target_house)
	if not wars.has(key): return false
	wars.erase(key)
	log.push_front("%sと%sは和平を結んだ。" % [houses.get(actor_house_id, {}).get("name", "一族"), houses.get(target_house, {}).get("name", "隣国")])
	if actor_house_id == player_house_id: state_changed.emit()
	return true

func _declare_war(actor_house: String, target_house: String) -> bool:
	if actor_house == target_house or not houses.has(target_house) or not houses.has(actor_house): return false
	var key := _pair_key(actor_house, target_house)
	if wars.has(key): return false
	var relation: Dictionary = treaties.get(key, {})
	if bool(relation.get("non_aggression", false)): return false
	wars[key] = {"attacker":actor_house,"defender":target_house,"progress":0}
	if relation.has("alliance"): relation.alliance = false; treaties[key] = relation
	log.push_front("%sが%sに宣戦布告した。" % [houses[actor_house].name, houses[target_house].name])
	if actor_house == player_house_id: state_changed.emit()
	return true

func attack_county(county_id: String) -> bool:
	sound_requested.emit("attack")
	return _attack_county(player_house_id, county_id)

func _attack_county(actor_house: String, county_id: String) -> bool:
	if not counties.has(county_id) or not houses.has(actor_house): return false
	var owner_house := house_of(str(counties[county_id].holder))
	var key := _pair_key(actor_house, owner_house)
	if actor_house == owner_house or not houses.has(owner_house) or not wars.has(key): return false
	var army_location := str(houses[actor_house].get("army_location", ""))
	if house_of(str(counties.get(army_location, {}).get("holder", ""))) != actor_house: return false
	if not COUNTY_NEIGHBORS.get(army_location, []).has(county_id): return false
	var attacker_force := int(houses[actor_house].get("levies", 0))
	var defender_force := int(houses[owner_house].get("levies", 0)) + int(counties[county_id].fort) * 80
	var attack_score := attacker_force + _house_skill(actor_house) * 20
	var defense_score := defender_force + _house_skill(owner_house) * 15
	if attack_score > defense_score:
		counties[county_id].holder = houses[actor_house].head
		houses[actor_house].army_location = county_id
		houses[actor_house].levies = maxi(0, attacker_force - int(defender_force * 0.25))
		houses[owner_house].levies = maxi(0, defender_force - int(attacker_force * 0.45))
		wars[key].progress = int(wars[key].progress) + 1
		log.push_front("%sの軍が%sを占領した。" % [houses[actor_house].name, counties[county_id].name])
	else:
		houses[actor_house].levies = maxi(0, attacker_force - int(defender_force * 0.45))
		houses[owner_house].levies = maxi(0, defender_force - int(attacker_force * 0.2))
		log.push_front("%sへの侵攻は撃退された。" % counties[county_id].name)
	if int(wars[key].progress) >= 2 or int(houses[owner_house].levies) == 0:
		wars.erase(key)
		log.push_front("戦況を受け、%sと%sは和平を結んだ。" % [houses[actor_house].name, houses[owner_house].name])
	if actor_house == player_house_id: state_changed.emit()
	return true

func _house_skill(house_id: String) -> int:
	var head_id := str(houses[house_id].get("head", ""))
	if head_id == "" or not people.has(head_id): return 5
	return int(people[head_id].get("martial", 8))

func _house_counties(house_id: String) -> int:
	var count := 0
	for county in counties.values():
		if house_of(str(county.holder)) == house_id: count += 1
	return count

func _process_yearly_event() -> void:
	if not pending_event.is_empty(): return
	var realm_id := realm_for_house(player_house_id)
	if realm_id == "": realm_id = current_realm_id
	var realm: Dictionary = realms.get(realm_id, {})
	var rng := RandomNumberGenerator.new()
	rng.seed = int(year * 1000003 + campaign_start_year * 7919 + _stable_id_seed(player_house_id) * 104729)
	var event_chance := 0.35
	if int(realm.get("stability", 50)) < 35: event_chance += 0.22
	if rng.randf() > event_chance: return
	var event_ids: Array[String] = ["drought", "fair", "petition", "bandits"]
	if int(realm.get("order", 50)) < 40 or int(realm.get("stability", 50)) < 30: event_ids.append("unrest")
	var event_id := event_ids[rng.randi_range(0, event_ids.size() - 1)]
	var owned: Array[String] = []
	for county_id in counties:
		if house_of(str(counties[county_id].holder)) == player_house_id: owned.append(str(county_id))
	owned.sort()
	var target_id := owned[rng.randi_range(0, owned.size() - 1)] if not owned.is_empty() else ""
	pending_event = {"id":event_id,"county_id":target_id,"year":year}
	sound_requested.emit("event")
	log.push_front("%sが起きた。国の状況と評議会の人材を見て、対応を選ぼう。" % RANDOM_EVENTS[event_id].title)

func event_presentation() -> Dictionary:
	if pending_event.is_empty(): return {}
	var event_id := str(pending_event.get("id", ""))
	if not RANDOM_EVENTS.has(event_id): return {}
	var definition: Dictionary = RANDOM_EVENTS[event_id].duplicate(true)
	var county_name := str(counties.get(str(pending_event.get("county_id", "")), {}).get("name", "領内"))
	definition.description = str(definition.description).replace("{county}", county_name)
	return definition

func resolve_event(choice: String) -> bool:
	if pending_event.is_empty(): return false
	var event_id := str(pending_event.get("id", ""))
	if not RANDOM_EVENTS.has(event_id) or not houses.has(player_house_id): return false
	var choice_data: Dictionary = {}
	for item in RANDOM_EVENTS[event_id].choices:
		if str(item.id) == choice: choice_data = item; break
	if choice_data.is_empty(): return false
	var realm_id := realm_for_house(player_house_id)
	if realm_id == "" or not realms.has(realm_id): realm_id = current_realm_id
	if not realms.has(realm_id): return false
	var realm: Dictionary = realms[realm_id]
	var treasury_delta := int(choice_data.get("treasury", 0))
	if int(realm.get("treasury", 0)) + mini(0, treasury_delta) < 0: return false
	realm.treasury = maxi(0, int(realm.treasury) + treasury_delta)
	for metric in ["stability", "prosperity", "order", "legitimacy"]:
		realm[metric] = clampi(int(realm.get(metric, 50)) + int(choice_data.get(metric, 0)), 0, 100)
	realms[realm_id] = realm
	var county_id := str(pending_event.get("county_id", ""))
	if counties.has(county_id) and int(choice_data.get("county_income", 0)) != 0:
		counties[county_id].income = maxi(1, int(counties[county_id].income) + int(choice_data.county_income))
	var skill_bonus := 0
	if choice == "patrol": skill_bonus = int(floor(float(maxi(0, office_skill(realm_id, "marshal") - 10)) / 2.0))
	if choice == "listen" or choice == "grant": skill_bonus = int(floor(float(maxi(0, office_skill(realm_id, "chancellor") - 10)) / 2.0))
	if skill_bonus > 0 and realms.has(realm_id): realms[realm_id].stability = clampi(int(realms[realm_id].stability) + skill_bonus, 0, 100)
	log.push_front("%sへの対応を決めた。国庫 %+d" % [RANDOM_EVENTS[event_id].title, treasury_delta])
	pending_event.clear()
	state_changed.emit()
	return true

func _run_cpu_diplomacy() -> void:
	var ids: Array[String] = []
	for house_id in houses:
		ids.append(str(house_id))
	ids.sort()
	for i in range(ids.size()):
		for j in range(i + 1, ids.size()):
			var first := ids[i]; var second := ids[j]
			var key := _pair_key(first, second)
			if wars.has(key): continue
			var relation: Dictionary = treaties.get(key, {"opinion":0,"alliance":false,"non_aggression":false})
			if int(relation.opinion) >= 25 and not bool(relation.alliance) and (first == player_house_id or second == player_house_id) and not human_house_ids.has(first) and not human_house_ids.has(second):
				relation.alliance = true
				treaties[key] = relation
				log.push_front("%sは%sからの関係改善を受け入れ、同盟が成立した。" % [houses[second].name if first == player_house_id else houses[first].name, houses[first].name if first == player_house_id else houses[second].name])

func _run_cpu_wars() -> void:
	var ids: Array[String] = []
	for house_id in houses:
		if not human_house_ids.has(str(house_id)): ids.append(str(house_id))
	ids.sort()
	for house_id in ids:
		var active_key := ""
		var already_at_war := false
		for key in wars:
			if str(wars[key].attacker) == house_id: active_key = str(key); already_at_war = true; break
			if str(wars[key].defender) == house_id: already_at_war = true
		if active_key != "":
			var target_house := str(wars[active_key].defender)
			var attack_location := str(houses[house_id].get("army_location", ""))
			for county_id in counties:
				if house_of(str(counties[county_id].holder)) == target_house and COUNTY_NEIGHBORS.get(attack_location, []).has(county_id):
					_attack_county(house_id, str(county_id)); break
			continue
		if already_at_war or int(year) < campaign_start_year + 3 or int(year) % 5 != (ids.find(house_id) + 2) % 5 or int(houses[house_id].get("levies", 0)) < 250: continue
		if str(houses[house_id].get("personality", "")) not in ["野心家", "強欲"]: continue
		var location := str(houses[house_id].get("army_location", ""))
		var targets: Array[String] = []
		for county_id in counties:
			var enemy := house_of(str(counties[county_id].holder))
			if enemy == "" or enemy == house_id or not COUNTY_NEIGHBORS.get(location, []).has(county_id): continue
			var key := _pair_key(house_id, enemy)
			var relation: Dictionary = treaties.get(key, {})
			if wars.has(key) or bool(relation.get("non_aggression", false)) or bool(relation.get("alliance", false)): continue
			targets.append(str(county_id))
		if targets.is_empty(): continue
		targets.sort()
		var target_id := targets[year % targets.size()]
		var enemy_house := house_of(str(counties[target_id].holder))
		if _declare_war(house_id, enemy_house): _attack_county(house_id, target_id)

func relation_between(first: String, second: String) -> Dictionary:
	return treaties.get(_pair_key(first, second), {"opinion":0,"alliance":false,"non_aggression":false})

func _kill_and_inherit(id: String) -> void:
	var p: Dictionary = people[id]
	var house_id := str(p.house)
	var was_house_head := houses.has(house_id) and str(houses[house_id].get("head", "")) == id
	p.alive = false
	var heirs: Array = []
	for child_id in p.children:
		if people.has(child_id) and people[child_id].alive: heirs.append(child_id)
	heirs.sort_custom(func(a, b):
		if int(people[a].age) == int(people[b].age): return str(a) < str(b)
		return int(people[a].age) > int(people[b].age)
	)
	if was_house_head and str(houses[house_id].get("inheritance_law", "primogeniture")) == "designated":
		var appointed := str(houses[house_id].get("designated_heir", ""))
		if people.has(appointed) and people[appointed].alive and house_of(appointed) == house_id: heirs = [appointed]
	if heirs.is_empty() and people.has(str(p.father)) and people[p.father].alive: heirs.append(p.father)
	if heirs.is_empty() and people.has(str(p.mother)) and people[p.mother].alive: heirs.append(p.mother)
	if heirs.is_empty():
		for other_id in people:
			if other_id != id and people[other_id].alive and people[other_id].house == house_id: heirs.append(other_id)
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
	var inherited_counties: Array[String] = []
	for county_id in counties:
		if counties[county_id].holder == id: inherited_counties.append(str(county_id))
	inherited_counties.sort()
	var partition_estate := was_house_head and str(houses[house_id].get("inheritance_law", "primogeniture")) == "partition" and not heirs.is_empty()
	for index in range(inherited_counties.size()):
		var new_holder := str(heirs[index % heirs.size()]) if partition_estate else heir_id
		counties[inherited_counties[index]].holder = new_holder
	if houses.has(house_id) and (houses[house_id].head == id):
		houses[house_id].head = heir_id
		houses[house_id].generation = int(houses[house_id].get("generation", 1)) + 1
		log.push_front("%sが亡くなり、%sが%d代目当主として家督を継いだ。" % [p.name, people[heir_id].name, houses[house_id].generation])
	else:
		log.push_front("%sが亡くなり、%sが領地を継いだ。" % [p.name, people[heir_id].name])
	if selected_person == id: selected_person = heir_id

func invest_in_county(county_id: String) -> bool:
	return _invest_in_county(player_house_id, county_id)

func _invest_in_county(actor_house_id: String, county_id: String) -> bool:
	if not counties.has(county_id): return false
	var county: Dictionary = counties[county_id]
	var holder: Dictionary = people.get(str(county.holder), {})
	if holder.is_empty() or str(holder.get("house", "")) != actor_house_id: return false
	if int(county.development) >= MAX_DEVELOPMENT: return false
	var realm_id := realm_for_house(actor_house_id)
	if realm_id == "" or int(realms.get(realm_id, {}).get("treasury", 0)) < DEVELOPMENT_COST: return false
	_upgrade_county(county_id, actor_house_id)
	if actor_house_id == player_house_id: state_changed.emit()
	return true

func _collect_taxes() -> void:
	for house_id in houses:
		var realm_id := realm_for_house(str(house_id))
		if realm_id == "": continue
		var income := annual_tax_income(str(house_id))
		realms[realm_id].treasury = int(realms[realm_id].get("treasury", 0)) + income
		if income > 0: log.push_front("%sの国庫に年貢%d金貨が入った。" % [realms[realm_id].name, income])

func annual_tax_income(house_id: String) -> int:
	var realm_id := realm_for_house(house_id)
	var prosperity := int(realms.get(realm_id, {}).get("prosperity", 50))
	var steward_skill := office_skill(realm_id, "steward") if realm_id != "" else 10
	var tax_policy := str(realms.get(realm_id, {}).get("tax_policy", "standard"))
	var tax_multiplier := 0.8 if tax_policy == "light" else 1.25 if tax_policy == "heavy" else 1.0
	var multiplier := clampf((0.78 + float(prosperity) / 250.0 + float(steward_skill - 10) / 100.0) * tax_multiplier, 0.55, 1.5)
	var income := 0
	for county in counties.values():
		if house_of(str(county.get("holder", ""))) == house_id: income += int(round(float(county.get("income", 0)) * multiplier))
	return income

func _run_cpu_actions() -> void:
	var cpu_houses: Array[String] = []
	for house_id in houses:
		if not human_house_ids.has(str(house_id)): cpu_houses.append(str(house_id))
	cpu_houses.sort()
	for house_id in cpu_houses:
		var realm_id := realm_for_house(house_id)
		if realm_id == "" or int(realms.get(realm_id, {}).get("treasury", 0)) < DEVELOPMENT_COST: continue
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
	var realm_id := realm_for_house(house_id)
	if realm_id != "": realms[realm_id].treasury = int(realms[realm_id].get("treasury", 0)) - DEVELOPMENT_COST
	county.development = int(county.development) + 1
	county.income = int(county.income) + 2
	log.push_front("%s家は%sを開発した（開発度%d）。" % [house.name, county.name, county.development])

func marriage_candidates_for(person_id: String, actor_house_id: String = "") -> Array[String]:
	var candidates: Array[String] = []
	if actor_house_id == "": actor_house_id = player_house_id
	if not people.has(person_id): return candidates
	var proposer: Dictionary = people[person_id]
	if not proposer.alive or int(proposer.age) < 16 or str(proposer.spouse) != "": return candidates
	if str(proposer.house) != actor_house_id: return candidates
	for candidate_id in people:
		var candidate: Dictionary = people[candidate_id]
		if not candidate.alive or int(candidate.age) < 16 or str(candidate.spouse) != "": continue
		if str(candidate.house) == actor_house_id or candidate.sex == proposer.sex: continue
		if absi(int(candidate.age) - int(proposer.age)) > 20: continue
		candidates.append(str(candidate_id))
	candidates.sort_custom(func(a, b):
		var age_gap_a := absi(int(people[a].age) - int(proposer.age))
		var age_gap_b := absi(int(people[b].age) - int(proposer.age))
		if age_gap_a == age_gap_b: return a < b
		return age_gap_a < age_gap_b
	)
	return candidates

func propose_marriage(proposer_id: String, candidate_id: String) -> bool:
	return _propose_marriage_for(player_house_id, proposer_id, candidate_id)

func _propose_marriage_for(actor_house_id: String, proposer_id: String, candidate_id: String) -> bool:
	if not marriage_candidates_for(proposer_id, actor_house_id).has(candidate_id): return false
	if _house_accepts_marriage(proposer_id, candidate_id):
		_form_marriage(proposer_id, candidate_id)
		log.push_front("%sと%sの婚姻が成立した。両家の結びつきが強まった。" % [people[proposer_id].name, people[candidate_id].name])
	else:
		log.push_front("%s家は%sからの縁談を断った。" % [houses[people[candidate_id].house].name, people[proposer_id].name])
	if actor_house_id == player_house_id: state_changed.emit()
	return true

func _house_accepts_marriage(proposer_id: String, candidate_id: String) -> bool:
	var candidate: Dictionary = people[candidate_id]
	var house_id := str(candidate.house)
	var house: Dictionary = houses.get(house_id, {})
	var county_count := 0
	for county in counties.values():
		if house_of(str(county.holder)) == house_id: county_count += 1
	var age_gap := absi(int(people[proposer_id].age) - int(candidate.age))
	var score := county_count * 2 + int(house.get("treasury", 0)) / 15
	if age_gap <= 10: score += 4
	elif age_gap <= 15: score += 2
	else: score -= 2
	var threshold := 8
	if str(house.get("personality", "")) == "慎重派": threshold = 10
	return score >= threshold

func _form_marriage(first_id: String, second_id: String) -> void:
	people[first_id].spouse = second_id
	people[second_id].spouse = first_id

func _run_cpu_marriages() -> void:
	var eligible: Array[String] = []
	for person_id in people:
		var person: Dictionary = people[person_id]
		if not human_house_ids.has(str(person.house)) and person.alive and int(person.age) >= 16 and str(person.spouse) == "":
			eligible.append(str(person_id))
	eligible.sort()
	for i in range(eligible.size()):
		var first_id := eligible[i]
		if str(people[first_id].spouse) != "": continue
		for j in range(i + 1, eligible.size()):
			var second_id := eligible[j]
			if str(people[second_id].spouse) != "": continue
			if people[first_id].house == people[second_id].house or people[first_id].sex == people[second_id].sex: continue
			if absi(int(people[first_id].age) - int(people[second_id].age)) > 15: continue
			if _house_accepts_marriage(first_id, second_id) and _house_accepts_marriage(second_id, first_id):
				_form_marriage(first_id, second_id)
				log.push_front("NPCの縁談がまとまり、%sと%sが結婚した。" % [people[first_id].name, people[second_id].name])
				break

func _run_births() -> void:
	var mothers: Array[String] = []
	for person_id in people:
		var person: Dictionary = people[person_id]
		if person.sex == "F" and person.alive and int(person.age) >= 18 and int(person.age) <= 40 and person.children.size() < 4 and str(person.spouse) != "":
			mothers.append(str(person_id))
	mothers.sort()
	for mother_id in mothers:
		var mother: Dictionary = people[mother_id]
		var father_id := str(mother.spouse)
		if not people.has(father_id) or not people[father_id].alive or int(people[father_id].age) < 18: continue
		var birth_rng := RandomNumberGenerator.new()
		birth_rng.seed = int(year * 1009 + _stable_id_seed(mother_id))
		if birth_rng.randf() > 0.28: continue
		_create_child(father_id, mother_id)

func _create_child(father_id: String, mother_id: String) -> void:
	var serial := people.size() + 1
	var child_id := "p%d" % serial
	while people.has(child_id):
		serial += 1
		child_id = "p%d" % serial
	var father: Dictionary = people[father_id]
	var mother: Dictionary = people[mother_id]
	var house_id := str(mother.house) if str(mother.house) == player_house_id else str(father.house)
	var house_name := str(houses.get(house_id, {}).get("name", "辺境"))
	var surname := house_name.trim_suffix("家")
	var given_name: String = CHILD_GIVEN_NAMES[(serial - 1) % CHILD_GIVEN_NAMES.size()]
	var sex := "F" if serial % 2 == 0 else "M"
	people[child_id] = {"name":given_name + "・" + surname,"age":0,"sex":sex,"house":house_id,"father":father_id,"mother":mother_id,"spouse":"","children":[],"alive":true,"max_age":74 + (serial * 7 % 11),"traits":"健やか","titles":[]}
	_ensure_person_data(child_id)
	var child_stats: Dictionary = people[child_id].stats
	var inherited_rng := RandomNumberGenerator.new()
	inherited_rng.seed = posmod(year * 7919 + serial * 104729, 2147483647)
	for stat in child_stats:
		var parents_average := (int(father.get("stats", {}).get(stat, child_stats[stat])) + int(mother.get("stats", {}).get(stat, child_stats[stat]))) / 2.0
		child_stats[stat] = clampi(int(round((float(child_stats[stat]) + parents_average) / 2.0)) + inherited_rng.randi_range(-2, 2), 1, 20)
	people[child_id].stats = child_stats
	var best_stat := "stewardship"
	for stat in child_stats:
		if int(child_stats[stat]) > int(child_stats[best_stat]): best_stat = str(stat)
	var inherited_traits := {"stewardship":"公正","diplomacy":"社交的","martial":"勇敢","learning":"博識","intrigue":"抜け目ない"}
	people[child_id].traits = "健やか・%s" % inherited_traits[best_stat]
	father.children.append(child_id)
	mother.children.append(child_id)
	log.push_front("%sと%sの子、%sが誕生した。" % [father.name, mother.name, people[child_id].name])

func save_game() -> bool:
	var data := network_snapshot()
	data["version"] = 8
	data["network_multiplayer"] = false
	data["human_house_ids"] = [player_house_id]
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(data))
	return true

func network_snapshot() -> Dictionary:
	var saved_counties: Dictionary = counties.duplicate(true)
	for county_id in saved_counties:
		var encoded: Array = []
		for point in saved_counties[county_id].get("points", []):
			encoded.append([point.x, point.y] if point is Vector2 else point)
		saved_counties[county_id].points = encoded
	return {"version":8,"year":year,"houses":houses.duplicate(true),"people":people.duplicate(true),"counties":saved_counties,"log":log.duplicate(),"selected_person":selected_person,"player_house_id":player_house_id,"realm_id":current_realm_id,"campaign_started":campaign_started,"campaign_status":campaign_status,"campaign_start_year":campaign_start_year,"treaties":treaties.duplicate(true),"wars":wars.duplicate(true),"pending_event":pending_event.duplicate(true),"realms":realms.duplicate(true),"network_multiplayer":network_multiplayer,"human_house_ids":human_house_ids.duplicate()}

func apply_network_snapshot(data: Dictionary, local_house: String = "") -> bool:
	if not data.has("people") or not data.has("counties") or not data.has("houses"): return false
	year = int(data.get("year", 1066))
	houses = data.get("houses", {}).duplicate(true)
	people = data.get("people", {}).duplicate(true)
	counties = data.get("counties", {}).duplicate(true)
	realms = data.get("realms", {}).duplicate(true)
	for county_id in counties:
		var points: Array = []
		for point in counties[county_id].get("points", []):
			if point is Array and point.size() == 2: points.append(Vector2(float(point[0]), float(point[1])))
			elif point is Vector2: points.append(point)
		counties[county_id].points = points
	current_realm_id = str(data.get("realm_id", "r1"))
	player_house_id = local_house if local_house != "" else str(data.get("player_house_id", DEFAULT_PLAYER_HOUSE_ID))
	campaign_started = bool(data.get("campaign_started", true))
	campaign_status = str(data.get("campaign_status", "active"))
	campaign_start_year = int(data.get("campaign_start_year", 1066))
	treaties = data.get("treaties", {}).duplicate(true)
	wars = data.get("wars", {}).duplicate(true)
	pending_event = data.get("pending_event", {}).duplicate(true)
	log.clear()
	for entry in data.get("log", []): log.append(str(entry))
	network_multiplayer = true
	human_house_ids.clear()
	for id in data.get("human_house_ids", []): human_house_ids.append(str(id))
	if local_house != "" and not human_house_ids.has(local_house): human_house_ids.append(local_house)
	if not houses.has(player_house_id): return false
	if local_house != "":
		var local_realm := realm_for_house(local_house)
		if local_realm != "": current_realm_id = local_realm
	selected_person = str(houses[player_house_id].get("head", data.get("selected_person", "")))
	_ensure_simulation_data(false)
	state_changed.emit()
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH): return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null: return false
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("people") or not parsed.has("counties"): return false
	year = int(parsed.get("year", 1066))
	player_house_id = str(parsed.get("player_house_id", DEFAULT_PLAYER_HOUSE_ID))
	current_realm_id = str(parsed.get("realm_id", "r1"))
	campaign_started = bool(parsed.get("campaign_started", true))
	campaign_status = str(parsed.get("campaign_status", "active"))
	if campaign_status == "victory" or campaign_status == "survived": campaign_status = "active"
	campaign_start_year = int(parsed.get("campaign_start_year", 1066))
	houses = parsed.get("houses", {})
	people = parsed.get("people", {})
	counties = parsed.get("counties", {})
	realms = parsed.get("realms", {})
	var save_version := int(parsed.get("version", 1))
	for house_id in houses:
		houses[house_id].name = HOUSE_NAMES.get(str(house_id), str(houses[house_id].get("name", "一族")))
		houses[house_id].treasury = int(houses[house_id].get("treasury", 35))
		houses[house_id].inheritance_law = str(houses[house_id].get("inheritance_law", "primogeniture"))
		houses[house_id].designated_heir = str(houses[house_id].get("designated_heir", ""))
		houses[house_id].levies = int(houses[house_id].get("levies", 300))
		houses[house_id].army_location = str(houses[house_id].get("army_location", ""))
	if save_version < 8:
		for realm_id in realms:
			var linked_house := str(realms[realm_id].get("house", ""))
			if not realms[realm_id].has("treasury") and houses.has(linked_house): realms[realm_id].treasury = int(houses[linked_house].treasury)
		for house_id in houses:
			houses[house_id].treasury = mini(int(houses[house_id].treasury), 15)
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
	for house_id in houses:
		var location := str(houses[house_id].get("army_location", ""))
		if location == "" or not counties.has(location) or house_of(str(counties[location].holder)) != str(house_id):
			for county_id in counties:
				if house_of(str(counties[county_id].holder)) == str(house_id):
					houses[house_id].army_location = str(county_id); break
	log.clear()
	if int(parsed.get("version", 1)) < 2:
		log.append("旧版のセーブデータを日本語版に移行した。")
	else:
		for entry in parsed.get("log", []): log.append(str(entry))
	selected_person = str(parsed.get("selected_person", "p1"))
	treaties = parsed.get("treaties", {})
	wars = parsed.get("wars", {})
	pending_event = parsed.get("pending_event", {})
	if not realms.has(current_realm_id):
		var capital_name := "王冠の地"
		for county_id in counties:
			if house_of(str(counties[county_id].holder)) == player_house_id:
				capital_name = str(counties[county_id].name)
				break
		realms[current_realm_id] = {"name":"%s領" % capital_name,"house":player_house_id,"description":"自ら旗揚げした家の領国。"}
	_ensure_simulation_data()
	state_changed.emit()
	return true
