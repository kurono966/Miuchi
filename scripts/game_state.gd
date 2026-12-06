extends Node

signal state_changed

const SAVE_PATH := "user://crownlands_save.json"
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
		"h1": {"name":"House Ashford", "color":"#a7433f", "head":"p1"},
		"h2": {"name":"House Wycliffe", "color":"#477c9b", "head":"p5"},
		"h3": {"name":"House Fenwick", "color":"#85804b", "head":"p8"}
	}
	people = {
		"p1":{"name":"Edmund Ashford","age":54,"sex":"M","house":"h1","father":"","mother":"","spouse":"p2","children":["p3","p4"],"alive":true,"max_age":69,"traits":"Steadfast · Ambitious","titles":["Ashford","Merevale"]},
		"p2":{"name":"Matilda Ashford","age":49,"sex":"F","house":"h1","father":"","mother":"","spouse":"p1","children":["p3","p4"],"alive":true,"max_age":78,"traits":"Patient · Learned","titles":[]},
		"p3":{"name":"Robert Ashford","age":27,"sex":"M","house":"h1","father":"p1","mother":"p2","spouse":"","children":[],"alive":true,"max_age":75,"traits":"Bold · Just","titles":[]},
		"p4":{"name":"Alice Ashford","age":22,"sex":"F","house":"h1","father":"p1","mother":"p2","spouse":"","children":[],"alive":true,"max_age":81,"traits":"Witty · Compassionate","titles":[]},
		"p5":{"name":"Hugh Wycliffe","age":41,"sex":"M","house":"h2","father":"","mother":"","spouse":"p6","children":["p7"],"alive":true,"max_age":76,"traits":"Cautious · Shrewd","titles":["Wycliffe"]},
		"p6":{"name":"Eleanor Wycliffe","age":38,"sex":"F","house":"h2","father":"","mother":"","spouse":"p5","children":["p7"],"alive":true,"max_age":79,"traits":"Diplomatic · Patient","titles":[]},
		"p7":{"name":"Thomas Wycliffe","age":16,"sex":"M","house":"h2","father":"p5","mother":"p6","spouse":"","children":[],"alive":true,"max_age":78,"traits":"Curious · Brave","titles":[]},
		"p8":{"name":"Agnes Fenwick","age":35,"sex":"F","house":"h3","father":"","mother":"","spouse":"","children":["p9"],"alive":true,"max_age":80,"traits":"Ambitious · Cunning","titles":["Fenwick"]},
		"p9":{"name":"Isabel Fenwick","age":13,"sex":"F","house":"h3","father":"","mother":"p8","spouse":"","children":[],"alive":true,"max_age":82,"traits":"Observant · Kind","titles":[]}
	}
	counties = {
		"c1":{"name":"Ashford","holder":"p1","income":7,"population":4200,"development":3,"fort":2,"site":"Keep","points":[Vector2(0.08,0.27),Vector2(0.27,0.18),Vector2(0.37,0.36),Vector2(0.29,0.59),Vector2(0.09,0.54)]},
		"c2":{"name":"Merevale","holder":"p1","income":5,"population":3100,"development":2,"fort":1,"site":"Market town","points":[Vector2(0.37,0.36),Vector2(0.54,0.25),Vector2(0.64,0.40),Vector2(0.57,0.64),Vector2(0.29,0.59)]},
		"c3":{"name":"Northwatch","holder":"p5","income":6,"population":3600,"development":2,"fort":3,"site":"Hill keep","points":[Vector2(0.27,0.18),Vector2(0.43,0.08),Vector2(0.63,0.13),Vector2(0.54,0.25),Vector2(0.37,0.36)]},
		"c4":{"name":"Wycliffe","holder":"p5","income":8,"population":5100,"development":4,"fort":2,"site":"Walled town","points":[Vector2(0.54,0.25),Vector2(0.63,0.13),Vector2(0.85,0.24),Vector2(0.91,0.46),Vector2(0.75,0.56),Vector2(0.64,0.40)]},
		"c5":{"name":"Fenmarch","holder":"p8","income":5,"population":2800,"development":2,"fort":1,"site":"River village","points":[Vector2(0.09,0.54),Vector2(0.29,0.59),Vector2(0.42,0.78),Vector2(0.28,0.91),Vector2(0.11,0.83)]},
		"c6":{"name":"Greyfen","holder":"p8","income":4,"population":2400,"development":1,"fort":2,"site":"Watchtower","points":[Vector2(0.29,0.59),Vector2(0.57,0.64),Vector2(0.72,0.78),Vector2(0.60,0.92),Vector2(0.42,0.78)]},
		"c7":{"name":"Ravensmoor","holder":"p5","income":4,"population":2200,"development":1,"fort":1,"site":"Hamlet","points":[Vector2(0.64,0.40),Vector2(0.75,0.56),Vector2(0.72,0.78),Vector2(0.57,0.64)]}
	}
	log = ["The coronation bells ring across the Marches.", "Edmund Ashford holds two counties; his heir Robert is of age."]
	selected_person = "p1"
	state_changed.emit()

func house_of(person_id: String) -> String:
	return str(people.get(person_id, {}).get("house", ""))

func advance_year() -> void:
	year += 1
	var deaths: Array[String] = []
	for id in people:
		var p: Dictionary = people[id]
		if p.alive:
			p.age += 1
			if p.age >= int(p.max_age): deaths.append(id)
	for id in deaths: _kill_and_inherit(id)
	log.push_front("Year %d begins. %d winter death(s) recorded." % [year, deaths.size()])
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
		log.push_front("%s died; the %s line ended and its lands were redistributed." % [p.name, houses.get(house_id, {}).get("name", "house")])
		return
	var heir_id := str(heirs[0])
	for county_id in counties:
		if counties[county_id].holder == id: counties[county_id].holder = heir_id
	if houses.has(house_id) and (houses[house_id].head == id): houses[house_id].head = heir_id
	log.push_front("%s died. %s inherited the lands and headship." % [p.name, people[heir_id].name])
	if selected_person == id: selected_person = heir_id

func save_game() -> bool:
	var save_counties: Dictionary = counties.duplicate(true)
	for county_id in save_counties:
		var encoded_points: Array = []
		for point in save_counties[county_id].points:
			encoded_points.append([point.x, point.y])
		save_counties[county_id].points = encoded_points
	var data := {"year":year,"houses":houses,"people":people,"counties":save_counties,"log":log,"selected_person":selected_person}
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
	for county_id in counties:
		var points: Array = []
		for point in counties[county_id].get("points", []):
			if point is Array and point.size() == 2: points.append(Vector2(float(point[0]), float(point[1])))
		counties[county_id].points = points
	log.clear()
	for entry in parsed.get("log", []): log.append(str(entry))
	selected_person = str(parsed.get("selected_person", "p1"))
	state_changed.emit()
	return true
