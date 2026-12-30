class_name Lesson
## The lesson that shows a new player how to play: small boards with one thing to do
## on each. main.gd plays them with the real rules; here is what they say and look like.

## me, rival: the cells of the chickens; without them the board of the last step stays.
## eggs: blocked cells. to: the only cells open to the player, "walk", "fly" or a list;
## without it every move is. lane: the tiles that the bull runs over next, the last one is its goal.
const STEPS: Array[Dictionary] = [
	{"title": "Yürü", "icon": "foot", "tint": "06b4f0", "me": 20, "rival": 5, "to": "walk",
		"text": "Yanındaki karelerden birine yürürsün, çapraz da olur. Mavi bir kareye dokun."},
	{"title": "Uç", "icon": "wing", "tint": "ffb300", "to": "fly",
		"text": "Bıraktığın yumurtaya artık kimse basamaz. Şimdi uç: düz çizgide tam 3 kare. Sarı bir kareye dokun."},
	{"title": "GÜM!", "icon": "hit", "me": 25, "rival": 28, "eggs": [15, 20, 24, 22], "to": [28],
		"text": "Rakibinin üstüne konan raundu kazanır. Kırmızı işaretli rakibine dokun!"},
	{"title": "Kaçacak yer bırakma", "icon": "egg", "me": 26, "rival": 5, "eggs": [2, 4, 9, 10, 11, 16, 23],
		"text": "Hamlesi kalmayan raundu kaybeder. Rakibinin gidebileceği her yer yumurta dolu. Bir hamle yap, raunt senin!"},
	{"title": "Boss'tan kaç", "icon": "boss_bull", "me": 21, "rival": 4, "eggs": [2, 9], "boss": "bull", "at": 18, "lane": [19, 20, 21, 22, 23], "to": [14, 15, 16, 26, 27, 28],
		"text": "Boss mor kareleri vurur, orada duran raundu kaybeder. Üstteki sayı kalan hamledir. Mordan çık!"},
	{"title": "Güç topla", "me": 20, "rival": 4, "eggs": [2, 9], "items": {25: "wings", 26: "shield", 27: "corn"}, "to": [25, 26, 27],
		"text": "Bazen tahtada güçler belirir, üstüne konan alır. Birini seç!"},
	{"title": "Hazırsın!",
		"text": "2 raunt alan maçı kazanır. Online maçta her hamle için 10 saniyen var. Dereceli maçta boss ve güç yoktur."},
]


## The board of a step, the player to move.
static func board(step: Dictionary) -> Duel:
	var d := Duel.new(0, 0)
	d.pos = [step.me, step.rival]
	for c: int in step.get("eggs", []):
		d.blocked |= 1 << c
	d.items = step.get("items", {}).duplicate()
	if step.has("boss"):
		d.boss = step.boss
		d.boss_at = step.at
		d.goal = step.lane[-1]
		d.boss_wait = 1
		for c: int in step.lane:
			d.danger |= 1 << c
	return d


## The moves that a step leaves to the player.
static func moves(step: Dictionary, duel: Duel) -> PackedInt32Array:
	var to: Variant = step.get("to")
	return PackedInt32Array(Array(duel.moves(0)).filter(func(c: int) -> bool:
		return to == null or (to.has(c) if to is Array else Duel.is_fly(duel.pos[0], c) == (to == "fly"))))
