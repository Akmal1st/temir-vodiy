class_name Player
extends RefCounted

const CATS: Array[String] = ["building", "defense", "infantry", "vehicle", "air", "naval"]

class Queue:
	var list: Array[String] = []
	var progress := 0.0
	var ready := false
	var retry_t := 0.0
	var warned := false

var owner: int
var faction: int
var colony := ""
var credits := 5000.0
var power := 0
var power_used := 0
var low_power := false
var batt := Economy.RESERVE  # minoralar zaxirasi: energiya yetmay qolsa shuncha soniya ishlaydi
var level := "normal"     # qiyinlik (kompyuter uchun)
var lost := false         # mag'lub bo'lgan
var income_mult := 1.0
var build_mult := 1.0
var queues := {}
var primary := {}         # turkum -> bino id
var counts := {}          # bino turi -> soni (har qadamda yangilanadi)
var upgrades := {}        # tugagan yaxshilashlar: id -> true
var research := ""        # hozir o'tkazilayotgani
var research_p := 0.0     # unga sarflangan pul
var research2 := ""       # ikkinchisi: faqat kuchaytirilgan Tadqiqot markazida
var research2_p := 0.0
var plus := {}            # ishlayotgan kuchaytirilgan binolar: turi -> soni (har qadamda)
var idle := {}            # hozir kuchaytirilayotganlari: ishlamaydi
var split := false        # tanklari fraksiyaniki (DB.forks); kampaniya, gen 1 va eski saqlashlarda umumiy
var perks := {}           # koloniyaning afzalligi, cheklovi va yordami (Support); kampaniya va eski saqlashlarda bo'sh
var sup := 0.0            # yordam shkalasi
var sup_on := false       # yordam to'lyapti (obyekt va Aerodrom bor)
var rush_t := 0.0         # Shiddat shu vaqtgacha
var aid_t := 0.0          # yig'uvchisiz va pulsiz o'tgan soniyalar
var aid_used := false     # Shtab zaxira yig'uvchisini yuborgan (bir o'yinda bir marta)
var stats := {units_built = 0, units_lost = 0, units_killed = 0, buildings_built = 0, buildings_lost = 0, buildings_destroyed = 0, harvested = 0.0, captured = 0}

## Turning shu o'yinchidagi xossalari
func def_of(kind: String) -> Dictionary:
	return DB.forks[kind][faction] if split and DB.forks.has(kind) else DB.def_of(kind)

## Yaxshilash koeffitsiyenti (o'tkazilmagan bo'lsa base)
func up(id: String, base := 1.0) -> float:
	return DB.upgrades[id].k if upgrades.has(id) and DB.upgrades.has(id) else base

func _init(p_owner: int, difficulty: String, p_faction: int, p_colony: String) -> void:
	owner = p_owner
	level = difficulty
	faction = p_faction
	colony = p_colony
	for c in CATS: queues[c] = Queue.new()
	if owner > 0:
		var d: Dictionary = DB.c.DIFFICULTY[difficulty]
		credits = d.credits
		income_mult = d.income
		build_mult = d.build
