extends RefCounted
## Equipment cabinet drawn in the existing HUD's logical coordinates.

const Gear = preload("res://game/gear.gd")
const Data = preload("res://game/gear_catalog.gd")
const Stats = preload("res://game/combat_stats.gd")
const CLOSE := Rect2(981, 38, 125, 42)
const EQUIP := Rect2(754, 532, 178, 47)
const DISCARD := Rect2(943, 532, 151, 47)
const ALL := Rect2(51, 494, 281, 45)
const PREV := Rect2(374, 533, 66, 45)
const NEXT := Rect2(642, 533, 66, 45)
const PAGE_SIZE := 6
const GOLD := Color("#dbb380")
const IVORY := Color("#f8ecd6")
const MUTED := Color("#c0aab0")
const EDGE := Color("#6a4d60")
const CARD := Color("#211a25")
const READY := Color("#aedbc1")
const ALERT := Color("#f29b9e")
const SILHOUETTES := {
	"blade": [[3,28],[8,23],[5,19],[8,16],[12,19],[24,6],[31,3],[29,11],[16,24],[19,28],[16,31],[12,27],[7,32]],
	"wand": [[3,30],[20,12],[19,7],[23,3],[28,4],[32,8],[31,13],[27,17],[22,16],[6,33]],
	"shield": [[5,5],[16,2],[28,5],[28,16],[24,24],[16,31],[8,24],[5,16]],
	"focus": [[17,2],[26,9],[24,18],[19,22],[19,29],[23,31],[11,31],[15,29],[15,22],[10,18],[8,9]],
	"armor": [[10,3],[14,8],[20,8],[24,3],[32,8],[27,18],[24,17],[24,30],[10,30],[10,17],[7,18],[2,8]],
	"robe": [[11,3],[17,8],[23,3],[30,10],[26,17],[23,16],[28,31],[6,31],[11,16],[8,17],[4,10]],
	"boot": [[13,3],[24,3],[24,18],[28,23],[32,24],[32,31],[6,31],[3,27],[6,24],[12,21]],
	"greave": [[12,3],[25,3],[22,11],[24,21],[31,25],[32,31],[5,31],[4,26],[11,21],[10,13]],
	"ring": [[9,3],[23,3],[28,8],[24,14],[21,14],[22,9],[10,9],[11,14],[8,14],[4,8]],
	"signet": [[8,3],[24,3],[28,8],[24,14],[8,14],[4,8]],
}

var gear: Gear
var stats: Stats
var opened := false
var filter := ""
var selected := 0
var page := 0
var confirm := false
var items: Array[Dictionary] = []
var details: Dictionary = {}
var preview: Array = []
var notice := ""

func refresh() -> void:
	if gear == null:
		return
	items.clear()
	for i in range(gear.items.size() - 1, -1, -1):
		var item := gear.items[i]
		if filter.is_empty() or Data.BASES[item.base].slot == filter:
			items.append(item)
	page = clampi(page, 0, pages() - 1)
	details = gear.item_at(selected)
	preview = gear.preview(selected, stats)

func pages() -> int:
	return maxi(1, ceili(float(items.size()) / PAGE_SIZE))

func choose(id: int) -> void:
	selected = id
	confirm = false
	notice = ""
	details = gear.item_at(selected)
	preview = gear.preview(selected, stats)

func change_filter(slot: String) -> void:
	filter = slot
	page = 0
	choose(gear.equipped.get(slot, 0))
	refresh()

func slot_rect(index: int) -> Rect2:
	return Rect2(51, 155 + index * 65, 281, 56)

func item_rect(index: int) -> Rect2:
	return Rect2(374, 155 + index * 60, 334, 53)

func press(point: Vector2) -> String:
	if CLOSE.has_point(point):
		return "close"
	for i in Data.SLOTS.size():
		if slot_rect(i).has_point(point):
			change_filter(Data.SLOTS[i])
			return ""
	if ALL.has_point(point):
		change_filter("")
	elif PREV.has_point(point) or NEXT.has_point(point):
		page = clampi(page + (-1 if PREV.has_point(point) else 1), 0, pages() - 1)
		choose(0)
	elif EQUIP.has_point(point) and not details.is_empty():
		confirm = false
		return "equip"
	elif DISCARD.has_point(point) and not details.is_empty() and not selected in gear.equipped.values():
		if not confirm:
			confirm = true
			notice = "再次點選確認丟棄"
		else:
			gear.discard(selected)
			choose(0)
			notice = "已丟棄裝備"
			refresh()
	else:
		for i in PAGE_SIZE:
			if item_rect(i).has_point(point) and page * PAGE_SIZE + i < items.size():
				choose(items[page * PAGE_SIZE + i].id)
				break
	return ""

func draw(hud: Control) -> void:
	hud.draw_rect(Rect2(0, 0, 1152, 648), Color("#0d0b13d9"))
	hud.panel(Rect2(30, 24, 1092, 600), Color("#1a141ef7"), GOLD)
	hud.write("灰鐵裝備櫃", Vector2(51, 74), 33, IVORY, hud.title_face)
	hud.write("地窖戰利品", Vector2(374, 73), 17, MUTED)
	hud.write("%d / %d" % [gear.items.size(), Gear.CAPACITY], Vector2(483, 73), 17, GOLD)
	hud.button(CLOSE, "返回戰鬥", false)
	hud.draw_line(Vector2(53, 101), Vector2(1093, 101), EDGE, 1.0)
	hud.write("已穿戴", Vector2(51, 135), 18, GOLD)
	hud.write("全部裝備" if filter.is_empty() else Data.SLOT_LABELS[Data.SLOTS.find(filter)], Vector2(374, 135), 18, GOLD)
	hud.write("裝備比較", Vector2(754, 135), 18, GOLD)
	for i in Data.SLOTS.size():
		var slot: String = Data.SLOTS[i]
		var rect := slot_rect(i)
		var item := gear.worn(slot)
		hud.panel(rect, CARD, GOLD if filter == slot else EDGE)
		var tint := MUTED if item.is_empty() else rarity_color(item)
		var available := { "weapon":"blade", "offhand":"shield", "body":"armor", "boots":"boot", "ring":"ring" }
		icon(hud, available[slot] if item.is_empty() else Data.BASES[item.base].icon, rect.position + Vector2(13,11), tint)
		hud.write(Data.SLOT_LABELS[i], rect.position + Vector2(54,34), 16, IVORY)
		hud.write("未穿戴" if item.is_empty() else Data.label(item), rect.position + Vector2(121,34), 17, tint)
	hud.button(ALL, "顯示全部", filter.is_empty())
	for i in PAGE_SIZE:
		var index := page * PAGE_SIZE + i
		if index >= items.size():
			break
		var item := items[index]
		var rect := item_rect(i)
		var tint := rarity_color(item)
		hud.panel(rect, Color("#3a2735") if item.id == selected else CARD, GOLD if item.id == selected else EDGE)
		icon(hud, Data.BASES[item.base].icon, rect.position + Vector2(12,8), tint)
		hud.write(Data.label(item), rect.position + Vector2(55,24), 17, tint)
		var rarity: String = Data.RARITIES[item.rarity][0]
		hud.write(rarity + "  ·  階 %d" % item.level, rect.position + Vector2(55,44), 13, MUTED)
		if item.id in gear.equipped.values():
			hud.write("已穿戴", rect.position + Vector2(270,33), 14, READY)
	if items.is_empty():
		hud.write("此欄目前沒有裝備", Vector2(384, 198), 17, MUTED)
	hud.button(PREV, "‹", false)
	hud.centered("%d / %d" % [page + 1, pages()], Vector2(541, 561), 17, IVORY)
	hud.button(NEXT, "›", false)
	hud.draw_line(Vector2(733, 117), Vector2(733, 581), EDGE, 1.0)
	draw_details(hud)
	var feedback := notice if gear.save_ok else "裝備保存失敗"
	if not feedback.is_empty():
		hud.write(feedback, Vector2(754, 605), 16, ALERT if confirm or not gear.save_ok else READY)

func draw_details(hud: Control) -> void:
	if details.is_empty():
		hud.write("點選一件裝備查看屬性", Vector2(754, 183), 17, MUTED)
		hud.write("擊倒敵群後，走近裝備即可拾取", Vector2(754, 218), 15, MUTED)
		return
	var base: Dictionary = Data.BASES[details.base]
	var tint := rarity_color(details)
	icon(hud, base.icon, Vector2(755,157), tint)
	hud.write(Data.label(details), Vector2(800, 181), 27, tint, hud.title_face)
	var worn: bool = details.id in gear.equipped.values()
	var current := gear.worn(base.slot)
	hud.write("目前  " + ("未穿戴" if current.is_empty() else Data.label(current)), Vector2(754, 213), 15, MUTED)
	var terms := Data.gear_stats(details)
	var y := 241.0
	for stat: StringName in terms:
		var value: float = terms[stat].get("flat", 0.0) + terms[stat].get("increased", 0.0)
		hud.write(Data.LABELS[stat] + "  " + Data.amount(stat, value), Vector2(754,y), 14, IVORY)
		y += 19
	if not details.unique.is_empty():
		hud.write(Data.UNIQUES[details.unique].description, Vector2(754,y + 2), 14, tint)
	else:
		for i in details.affixes.size():
			var affix: Dictionary = details.affixes[i]
			hud.write(Data.AFFIXES[affix.id][0] + " " + str(int(affix.tier)), Vector2(972, 241 + i * 19), 14, tint)
	hud.draw_line(Vector2(754, 364), Vector2(1094, 364), EDGE, 1.0)
	hud.write("卸下後變化" if worn else "穿戴後變化", Vector2(754, 388), 16, GOLD)
	for i in mini(preview.size(), 12):
		var col := floori(float(i) / 6.0)
		var stat: StringName = preview[i][0]
		var value: float = preview[i][1]
		hud.write(Data.LABELS[stat] + "  " + Data.amount(stat, value), Vector2(754 + col * 172, 412 + i % 6 * 19), 14, READY if value > 0 else ALERT)
	if preview.is_empty():
		hud.write("屬性維持原值", Vector2(754, 415), 15, MUTED)
	hud.button(EQUIP, "卸下" if worn else "穿戴", true)
	if not worn:
		hud.button(DISCARD, "確認丟棄" if confirm else "丟棄", confirm)

static func rarity_color(item: Dictionary) -> Color:
	return Data.RARITIES[item.rarity][1]

func icon(hud: Control, kind: String, at: Vector2, tint: Color) -> void:
	if kind in ["ring", "signet"]:
		hud.draw_arc(at + Vector2(16,21), 9, 0, TAU, 16, tint, 3.5, true)
	var points := PackedVector2Array()
	for point: Array in SILHOUETTES[kind]:
		points.append(at + Vector2(point[0], point[1]))
	hud.draw_colored_polygon(points, Color(tint, 0.32))
	points.append(points[0])
	hud.draw_polyline(points, tint, 1.8, true)
