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
const LootField = preload("res://game/loot_field.gd")
const Gems = preload("res://game/gems.gd")
const RARITY_FILTER := Rect2(51, 550, 281, 42)
const SORT := Rect2(587, 111, 121, 34)
const LOCK := Rect2(1007, 187, 86, 34)
const FAVORITE := Rect2(916, 187, 83, 34)
const FLOOR_FILTER := Rect2(374, 586, 334, 30)
const TABS := [Rect2(524,40,106,39),Rect2(639,40,106,39),Rect2(754,40,106,39),Rect2(869,40,106,39)]
const TAB_NAMES := ["背包","寶石收藏","構築台","待領"]
const RANKS := ["","normal","magic","rare","unique"]
const SORT_NAMES := ["取得順序","稀有度","裝備部位"]
const FLOOR_NAMES := ["全部","魔法以上","稀有以上"]

var gear: Gear
var gems: Gems
var icons: Dictionary = {}
var live_rewards: Dictionary
var rarity_filter := 0
var sort_mode := 0
var tab := 0
var selected_gem := ""
var gem_page := 0
var gem_category := 0
var gem_ownership := 0
var gem_query := ""

func gem_results() -> Array:
	var all: Array = Gems.ACTIVE + Gems.SUPPORT.keys()
	var results := []
	for id in all:
		if gem_category == 1 and not id in Gems.ACTIVE or gem_category == 2 and id in Gems.ACTIVE:
			continue
		if gem_ownership == 1 and not id in gear.unlocked or gem_ownership == 2 and id in gear.unlocked:
			continue
		if not gem_query.is_empty() and not (Gems.label(id).contains(gem_query) or id.contains(gem_query.to_lower())):
			continue
		results.append(id)
	return results

var rewards: Array[Dictionary] = []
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
		var slot: String = Data.BASES[item.base].slot
		if (filter.is_empty() or slot == filter) and (rarity_filter == 0 or item.rarity == RANKS[rarity_filter]):
			items.append(item)
	if sort_mode != 0:
		items.sort_custom(item_before)
	rewards.assign(gear.pending)
	rewards.reverse()
	page = clampi(page, 0, pages() - 1)
	details = gear.item_at(selected)
	preview = gear.preview(selected, stats)

func item_before(a: Dictionary, b: Dictionary) -> bool:
	if a.get("favorite",false) != b.get("favorite",false):
		return a.get("favorite",false)
	if sort_mode == 1 and a.rarity != b.rarity:
		return RANKS.find(a.rarity) > RANKS.find(b.rarity)
	var a_slot: String = Data.BASES[a.base].slot
	var b_slot: String = Data.BASES[b.base].slot
	if sort_mode == 2 and a_slot != b_slot:
		return Data.SLOTS.find(a_slot) < Data.SLOTS.find(b_slot)
	return a.id > b.id

func pages() -> int:
	return maxi(1, ceili(float(rewards.size() if tab == 3 else items.size()) / PAGE_SIZE))

func change_tab(index: int) -> void:
	tab = index
	page = 0
	choose(0)
	refresh()

func gem_rect(i: int) -> Rect2:
	return Rect2(52 + (i % 4) * 169, 150 + floori(i / 4.0) * 73, 155, 61)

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
	for i in TABS.size():
		if TABS[i].has_point(point):
			if i == 2:
				return "build"
			change_tab(i)
			return ""
	if tab == 1:
		var ids := gem_results()
		if Rect2(510,93,96,42).has_point(point):
			gem_category = (gem_category+1)%3
			gem_page = 0
			return ""
		if Rect2(610,93,110,42).has_point(point):
			gem_ownership = (gem_ownership+1)%3
			gem_page = 0
			return ""
		if PREV.has_point(point) or NEXT.has_point(point):
			gem_page = posmod(gem_page + (1 if NEXT.has_point(point) else -1),maxi(1,ceili(ids.size()/20.0)))
			return ""
		for i in mini(20,maxi(0,ids.size()-gem_page*20)):
			if gem_rect(i).has_point(point):
				selected_gem = ids[gem_page*20+i]
				break
		return ""
	if tab == 3:
		return rewards_press(point)
	if RARITY_FILTER.has_point(point):
		rarity_filter = (rarity_filter + 1) % RANKS.size()
		page = 0
		choose(0)
		refresh()
		return ""
	if SORT.has_point(point):
		sort_mode = (sort_mode + 1) % SORT_NAMES.size()
		page = 0
		refresh()
		return ""
	if FLOOR_FILTER.has_point(point):
		gear.set_filter((gear.floor_filter + 1) % FLOOR_NAMES.size())
		return ""
	if not details.is_empty() and (FAVORITE.has_point(point) or LOCK.has_point(point)):
		gear.toggle_flag(selected, "favorite" if FAVORITE.has_point(point) else "locked")
		confirm = false
		notice = ""
		refresh()
		return ""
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
	elif DISCARD.has_point(point) and not details.is_empty() and not gear.protected_item(details):
		if not confirm:
			confirm = true
			notice = "再次點選確認回收"
		else:
			var value: int = Gear.RECYCLE[details.rarity]
			if gear.discard(selected):
				choose(0)
				notice = "已回收 · 餘燼 +%d" % value
			refresh()
	else:
		for i in PAGE_SIZE:
			if item_rect(i).has_point(point) and page * PAGE_SIZE + i < items.size():
				choose(items[page * PAGE_SIZE + i].id)
				break
	return ""

func rewards_press(point: Vector2) -> String:
	if PREV.has_point(point) or NEXT.has_point(point):
		page = clampi(page + (-1 if PREV.has_point(point) else 1),0,pages()-1)
		choose(0)
	elif EQUIP.has_point(point) and selected > 0 and not live_rewards.has(selected):
		return "redeem"
	else:
		for i in PAGE_SIZE:
			var index := page * PAGE_SIZE + i
			if item_rect(i).has_point(point) and index < rewards.size():
				selected = rewards[index].id
				notice = ""
				break
	return ""

func draw_feedback(hud: Control) -> void:
	var feedback := notice if gear.save_ok else "存檔失敗，請稍後重試"
	if not feedback.is_empty():
		hud.write(feedback, Vector2(754, 605), 16, ALERT if confirm or not gear.save_ok else READY)

func draw_gem_collection(hud: Control) -> void:
	var ids := gem_results()
	gem_page = clampi(gem_page,0,maxi(0,ceili(ids.size()/20.0)-1))
	hud.write("收藏 %d / %d" % [gear.unlocked.size(), Gems.ACTIVE.size()+Gems.SUPPORT.size()],Vector2(52,132),18,GOLD)
	hud.button(Rect2(510,93,96,42),["全部","主動","輔助"][gem_category],gem_category!=0)
	hud.button(Rect2(610,93,110,42),["全部","已解鎖","未解鎖"][gem_ownership],gem_ownership!=0)
	hud.button(PREV,"‹",false)
	hud.button(NEXT,"›",false)
	hud.write("%d / %d" % [gem_page+1,maxi(1,ceili(ids.size()/20.0))],Vector2(480,561),17,GOLD)
	for i in mini(20,maxi(0,ids.size()-gem_page*20)):
		var id: String = ids[gem_page*20+i]
		var rect := gem_rect(i)
		var owned: bool = id in gear.unlocked
		var color := READY if owned else MUTED
		hud.panel(rect,CARD,GOLD if selected_gem == id else EDGE)
		if hud.gem_icons.has(id):
			hud.draw_texture_rect(hud.gem_icons[id],Rect2(rect.position + Vector2(8,12),Vector2(31,31)),false,color)
		hud.write(Gems.label(id),rect.position + Vector2(45,26),17,color)
		hud.write("已解鎖" if owned else "待解鎖",rect.position + Vector2(45,49),13,MUTED)
	hud.panel(Rect2(754,143,339,397),CARD,EDGE)
	if selected_gem.is_empty():
		hud.write("點選查看寶石",Vector2(773,190),20,IVORY)
	else:
		var id := selected_gem
		var active := id in Gems.ACTIVE
		hud.write(Gems.label(id),Vector2(773,190),25,IVORY,hud.title_face)
		hud.write("主動寶石" if active else "輔助寶石",Vector2(773,223),17,GOLD)
		var desc: String = Gems.ACTIVE_INFO[Gems.ACTIVE.find(id)] if active else Gems.SUPPORT[id].desc
		hud.write(desc.substr(0,19),Vector2(773,268),16,IVORY)
		hud.write(desc.substr(19),Vector2(773,294),16,IVORY)
		hud.write("可在構築台安裝" if id in gear.unlocked else "擊倒敵人後有機會掉落",Vector2(773,343),17,MUTED)
	hud.write("重複寶石自動回收為 3 餘燼",Vector2(773,492),16,MUTED)

func draw_rewards(hud: Control) -> void:
	hud.write("待領 %d" % rewards.size(),Vector2(52,132),22,GOLD)
	hud.write("走近地上的物品即可拾取",Vector2(52,184),16,IVORY)
	hud.write("結束或重整後可從這裡領取",Vector2(52,215),16,IVORY)
	hud.write("背包滿時裝備仍會保留",Vector2(52,246),16,MUTED)
	for i in PAGE_SIZE:
		var index := page * PAGE_SIZE + i
		if index >= rewards.size():
			break
		var offer := rewards[index]
		var rect := item_rect(i)
		var tint := LootField.tint(offer)
		hud.panel(rect,CARD,tint if offer.id == selected else EDGE)
		if offer.kind == "gear":
			icon(hud,LootField.icon(offer),rect.position + Vector2(11,10),tint)
		else:
			hud.draw_texture_rect(hud.gem_icons[offer.gem],Rect2(rect.position + Vector2(11,10),Vector2(32,32)),false,tint)
		hud.write(LootField.title(offer),rect.position + Vector2(54,32),18,tint)
		if live_rewards.has(offer.id):
			hud.write("在地面",rect.position + Vector2(262,32),14,MUTED)
	draw_pager(hud)
	var selected_reward := gear.find_offer(selected)
	if not selected_reward.is_empty():
		hud.write(LootField.title(selected_reward),Vector2(754,195),23,LootField.tint(selected_reward),hud.title_face)
		if live_rewards.has(selected):
			hud.write("請走近地面物品拾取",Vector2(754,234),17,MUTED)
		else:
			hud.button(EQUIP,"領取",true)

func draw_pager(hud: Control) -> void:
	hud.button(PREV, "‹", false)
	hud.centered("%d / %d" % [page + 1, pages()], Vector2(541, 561), 17, IVORY)
	hud.button(NEXT, "›", false)

func draw(hud: Control) -> void:
	hud.draw_rect(Rect2(0, 0, 1152, 648), Color("#0d0b13d9"))
	hud.panel(Rect2(30, 24, 1092, 600), Color("#1a141ef7"), GOLD)
	hud.write("灰鐵背包", Vector2(51, 74), 33, IVORY, hud.title_face)
	hud.write("餘燼 %d" % gear.ember_total, Vector2(241, 72), 16, GOLD)
	hud.write("%d / %d" % [gear.items.size(), Gear.CAPACITY], Vector2(423, 72), 16, MUTED)
	for i in TABS.size():
		hud.button(TABS[i], TAB_NAMES[i], tab == i)
	hud.button(CLOSE, "返回戰鬥", false)
	hud.draw_line(Vector2(53, 101), Vector2(1093, 101), EDGE, 1.0)
	if tab == 1:
		draw_gem_collection(hud)
		return
	if tab == 3:
		draw_rewards(hud)
		draw_feedback(hud)
		return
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
	hud.button(ALL, "顯示全部部位", filter.is_empty())
	var rarity_name: String = "全部" if rarity_filter == 0 else Data.RARITIES[RANKS[rarity_filter]][0]
	hud.button(RARITY_FILTER,"稀有度 · " + rarity_name,rarity_filter != 0)
	hud.button(SORT,SORT_NAMES[sort_mode],sort_mode != 0)
	hud.button(FLOOR_FILTER,"地面標示 · " + FLOOR_NAMES[gear.floor_filter],gear.floor_filter != 0)
	for i in PAGE_SIZE:
		var index := page * PAGE_SIZE + i
		if index >= items.size():
			break
		var item := items[index]
		var rect := item_rect(i)
		var tint := rarity_color(item)
		hud.panel(rect, Color("#3a2735") if item.id == selected else CARD, tint if item.rarity != "normal" else GOLD if item.id == selected else EDGE)
		if item.rarity in ["rare","unique"]:
			hud.draw_rect(Rect2(rect.position + Vector2(5,8),Vector2(3,37)),tint)
		if item.rarity == "unique":
			hud.draw_rect(Rect2(rect.end - Vector2(8,45),Vector2(3,37)),tint)
		icon(hud, Data.BASES[item.base].icon, rect.position + Vector2(12,8), tint)
		hud.write(Data.label(item), rect.position + Vector2(55,24), 17, tint)
		var rarity: String = Data.RARITIES[item.rarity][0]
		hud.write(rarity + "  ·  階 %d" % item.level, rect.position + Vector2(55,44), 13, MUTED)
		var state := "已穿戴" if item.id in gear.equipped.values() else "已鎖定" if item.get("locked",false) else "已收藏" if item.get("favorite",false) else ""
		hud.write(state, rect.position + Vector2(257,33), 14, READY)
	if items.is_empty():
		hud.write("此欄目前沒有裝備", Vector2(384, 198), 17, MUTED)
	draw_pager(hud)
	hud.draw_line(Vector2(733, 117), Vector2(733, 581), EDGE, 1.0)
	draw_details(hud)
	draw_feedback(hud)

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
	hud.button(LOCK,"解鎖" if details.get("locked",false) else "鎖定",details.get("locked",false))
	hud.button(FAVORITE,"取消收藏" if details.get("favorite",false) else "收藏",details.get("favorite",false))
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
	if not gear.protected_item(details):
		hud.button(DISCARD, "確認回收" if confirm else "回收 +%d" % Gear.RECYCLE[details.rarity], confirm)
	elif not worn:
		hud.write("已保護",Vector2(969,561),16,MUTED)

static func rarity_color(item: Dictionary) -> Color:
	return Data.RARITIES[item.rarity][1]

func icon(hud: Control, kind: String, at: Vector2, tint: Color) -> void:
	if icons.has(kind):
		hud.draw_texture_rect(icons[kind],Rect2(at,Vector2(33,33)),false,tint)
