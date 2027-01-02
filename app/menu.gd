class_name Menu
extends Control
## Everything outside a match: the ways to play, the wardrobe, the shop, the
## settings, the account, the leaderboard and the wait for a rival. One of them
## is open at a time; the bar at the bottom leads to five. Only the home screen
## and the wardrobe lie over the world: the others are pages of their own.

signal play_bot(level: String)
signal learn ## how to play
signal look_changed(loadout: Dictionary)
signal preview(loadout: Dictionary) ## of the VS screen
signal petted ## the chicken was tapped
signal spun(by: float) ## a finger turns the chicken, in radians
signal released
signal arranged ## the free space for the chicken changed

const SLOTS := {"chicken": "Tavuk", "color": "Renk", "face": "Yüz", "hat": "Şapka", "neck": "Fular", "splash": "GÜM!", "theme": "Tema", "versus": "VS"} ## the tabs of the wardrobe and the shop
const MODES := {
	"ranked": "Boss yok, lig puanı var. Elmas lige tırman!",
	"online": "Hemen bir rakip bul, boss'a dikkat et.",
	"friend": "Linkle davet et, birlikte oynayın.",
	"bot": "İnternetsiz, hesapsız. Rahatça çalış.",
}
const PROBLEMS := {
	"offline": "Sunucuya ulaşılamadı. Bota karşı internetsiz oynayabilirsin.",
	"not_open": "Online oyun henüz açılmadı. Şimdilik bota karşı oynayabilirsin.",
	"no_provider": "Google ve Apple ile giriş henüz açılmadı, yakında buradan girebileceksin.",
	"no_google": "Telefonunda Google hesabı bulunamadı.",
	"google_failed": "Google ile giriş olmadı, tekrar dene.",
	"bad_sign_in": "Giriş doğrulanamadı, tekrar dene.",
	"signed_out": "Oturumun kapandı, yeniden giriş yap.",
	"banned": "Bu hesap kapatıldı. İtirazın varsa support@flaptrap.site adresine yaz.",
	"too_many": "Çok fazla deneme oldu, biraz bekleyip tekrar dene.",
	"no_mail": "Şu an e-posta gönderemiyoruz, sonra tekrar dene.",
	"bad_email": "E-posta adresini kontrol et.",
	"bad_code": "Kod yanlış ya da süresi dolmuş.",
	"bad_login": "E-posta ya da şifre yanlış.",
	"bad_password": "Şifre en az 8 karakter olmalı.",
	"bad_username": "Tavuğunun adı 3-16 harf, rakam ya da _ olmalı.",
	"username_taken": "Bu tavuk adı alınmış, başka bir ad dene.",
	"bad_name": "Profil ismini yaz (en fazla 16 karakter).",
	"no_room": "Bu kodla açık bir oda yok.",
	"room_full": "Bu oda dolu.",
	"no_chat": "Bu maçta sohbet kapalı.",
	"bad_text": "Mesajın gönderilemedi, kısaltıp tekrar dene.",
	"stale": "Artık yapılamıyor, maç ilerledi.",
	"wrong_name": "Tavuğunun adı bu değil.",
	"in_match": "Önce süren maçını bitir.",
	"poor": "Paran bu eşyaya yetmiyor.",
	"pending": "Ödemen onaylanınca İncilerin kendiliğinden gelecek.",
	"owed": "Bu paketin önceki ödemesi tamamlanıyor. İncilerin gelmezse ödemeyi yaptığın hesapla giriş yap.",
	"store_failed": "Ödeme yapılamadı, tekrar dene.",
	"claim_later": "Ödemen alındı ama sunucuya ulaşamadık. İncilerin bağlantı kurulunca eklenecek.",
	"not_yours": "Bu ödeme başka bir Flap Trap hesabıyla yapılmış. İnciler o hesapla girince eklenir.",
	"bad_purchase": "Mağaza bu ödemeyi onaylamadı.",
	"server_full": "Sunucu şu an dolu, birazdan tekrar dene.",
}

## What the account sheet asks for at each step, and what it does then.
const STEPS := {
	"signup": {"title": "Kayıt ol", "hint": "Online oynamak için bir hesap aç.", "fields": ["Email"], "go": "Kod gönder", "left": ["Hesabım var", "login"]},
	"register": {"title": "Kaydı tamamla", "hint": "%s adresine gelen kodu yaz ve tavuğuna bir ad ver. Rakiplerin bu adı görür.", "fields": ["MailCode", "Username", "Password"], "go": "Hesabı aç"},
	"names": {"title": "Kaydı tamamla", "hint": "Tavuğuna bir ad ver. Rakiplerin bu adı görür.", "fields": ["Username"], "go": "Hesabı aç"},
	"login": {"title": "Giriş yap", "hint": "", "fields": ["Email", "Password"], "go": "Giriş yap", "left": ["Kayıt ol", "signup"], "right": ["Şifremi unuttum", "forgot"]},
	"forgot": {"title": "Şifremi unuttum", "hint": "Hesabının e-postasını yaz, yeni şifre için kod gönderelim.", "fields": ["Email"], "go": "Kod gönder", "left": ["Giriş yap", "login"]},
	"reset": {"title": "Yeni şifre", "hint": "%s adresinde bir hesap varsa kod gönderdik. Kodu ve yeni şifreni yaz.", "fields": ["MailCode", "Password"], "go": "Şifreyi değiştir"},
	"delete": {"title": "Hesabı sil", "hint": "Hesabın, puanların ve eşyaların kalıcı olarak silinir, geri alınamaz. Onaylamak için tavuğunun adını yaz: %s", "fields": ["Username"], "go": "Hesabı kalıcı olarak sil", "danger": true},
}
const NOTES := { ## under the shelf, for the chosen item
	"versus": "Maç başlarken VS ekranında senin yarında görünür.",
	"ads": "Maç aralarındaki reklamlar bir daha çıkmaz. Kırıntı veren videoları yine izleyebilirsin.",
}
const WAYS := {"ranked": ["Dereceli", "trophy"], "online": ["Online", "globe"], "friend": ["Arkadaş", "friends"], "bot": ["Bot", "bot"]} ## name and icon in the history
const LEVELS := {"easy": "kolay", "medium": "orta", "hard": "zor"}
const RESEND_MS := 60_000 ## the server sends no second code before

static var _mode := "" ## the way to play that is chosen; stays while the player looks around

var _wearing := {}
var _slot := "color" ## the open tab of the wardrobe
var _dragged := 0.0 ## how far the finger went since it came down
var _step := ""
var _proof := {} ## who Google says a new player is, until the names are chosen
var _offer := {} ## the item chosen in the shop
var _then := Callable() ## what the player wanted before having to sign in
var _code_sent := 0
var _waiting_since := 0
var _seeking := "" ## the mode being looked for
var _asking := 0 ## goes up when a request is given up, so its answer is ignored


func _ready() -> void:
	for b: Button in %Modes.get_children():
		b.pressed.connect(_choose_mode.bind(String(b.name)))
	%Play.pressed.connect(_play)
	%Pill.pressed.connect(func() -> void:
		if Online.token:
			open_settings()
		else:
			sign_in_first(Callable()))
	%ToHome.pressed.connect(func() -> void: show_sheet(%Home))
	%ToDress.pressed.connect(open_wardrobe)
	%ToShop.pressed.connect(open_shop)
	%ToBoard.pressed.connect(open_leaderboard)
	%ToSettings.pressed.connect(open_settings)
	for b: Button in [%Crumbs, %Pearls]:
		b.pressed.connect(func() -> void:
			if not %Shop.visible:
				open_shop()
			_tell_money(b == %Pearls))
	%Space.gui_input.connect(_on_space)
	%Space.resized.connect(arranged.emit)
	resized.connect(_measure)
	_measure()
	_draw_slots()
	%Host.pressed.connect(func() -> void: enter("friend", "/v1/rooms", {"mode": "friend"}))
	%Join.pressed.connect(_join)
	%Code.text_submitted.connect(func(_t: String) -> void: _join())
	%FriendBack.pressed.connect(back)
	%Copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(Online.invite_link(%WaitCode.text))
		%Copy.text = "Link kopyalandı")
	%BoardBack.pressed.connect(back)
	%Account.pressed.connect(func() -> void:
		if Online.token:
			Online.sign_out()
			show_sheet(%Home)
		else:
			sign_in_first(Callable()))
	%Effects.pressed.connect(func() -> void:
		Sound.turn(not Sound.effects)
		_draw_sound())
	%Learn.pressed.connect(learn.emit)
	%AdChoices.pressed.connect(func() -> void: Ads.shared().open_choices())
	%Watch.pressed.connect(func() -> void: Ads.shared().watch(Online.profile.ads.user))
	Ads.shared().changed.connect(_draw_video)
	Ads.shared().watched.connect(_watched)
	Till.shared().changed.connect(func() -> void:
		if %Shop.visible:
			_draw_offer())
	Till.shared().stopped.connect(func(why: String) -> void:
		if %Shop.visible:
			say(PROBLEMS.get(why, "")))
	Online.credited.connect(func(pearls: int, wrong: String) -> void:
		if visible:
			say(PROBLEMS[wrong] if wrong else "+%d İnci hesabında!" % pearls))
	%Blocks.pressed.connect(open_blocks)
	%History.pressed.connect(open_history)
	%Delete.pressed.connect(func() -> void:
		show_sheet(%AccountSheet)
		_account_step("delete"))
	%AccountGo.pressed.connect(_account_go)
	%Left.pressed.connect(func() -> void: _account_step(STEPS[_step].left[1]))
	%Right.pressed.connect(_account_right)
	%AccountBack.pressed.connect(back)
	%Google.pressed.connect(_google)
	%Apple.pressed.connect(func() -> void: say(PROBLEMS.no_provider)) # shortcut: needs Apple's IDs, and on Android a web page of ours
	for field in ["Email", "MailCode", "Username", "Password"]:
		get_node("%" + field).text_submitted.connect(func(_t: String) -> void: _account_go())
	%Cancel.pressed.connect(back)
	%Buy.pressed.connect(_buy)
	%Buy.gui_input.connect(func(event: InputEvent) -> void:
		if %Buy.disabled and event is InputEventMouseButton and event.pressed:
			_refuse(%Buy))
	Online.profile_changed.connect(func() -> void:
		_draw_card()
		if %Shop.visible:
			_draw_offer())


## The wardrobe leaves more than half of the screen to the chicken.
func _measure() -> void:
	%Dress.custom_minimum_size.y = size.y * .41
	%Page.position = -global_position
	%Page.size = get_viewport_rect().size


func _choose_mode(mode: String) -> void:
	_mode = mode
	_draw_mode()


func _draw_mode() -> void:
	if not _mode: # whoever has no account can play at once
		_mode = "ranked" if Online.token else "bot"
	for b: Button in %Modes.get_children():
		b.set_pressed_no_signal(b.name == _mode)
	%ModeHint.text = MODES[_mode]
	%Levels.visible = _mode == "bot"


func _play() -> void:
	match _mode:
		"friend":
			show_sheet(%FriendSheet)
		"bot":
			for b: Button in %Levels.get_children():
				if b.button_pressed:
					play_bot.emit(String(b.name))
		_:
			seek(_mode)


## The space above the sheets: a tap pets the chicken, a drag turns it.
func _on_space(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_dragged += absf(event.relative.x)
		spun.emit(event.relative.x * .012)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragged = 0
		elif _dragged < 12:
			petted.emit()
		released.emit()


## Nothing but the first sheet is open: no invite is being taken.
func idle() -> bool:
	return visible and %Home.visible


## Where the chicken can be seen whole.
func free_space() -> Rect2:
	var room: Rect2 = %Space.get_global_rect()
	return room.merge(%Say.get_global_rect()) if %Say.visible else room # words must not make it jump


## A button that cannot be used says no.
func _refuse(b: Control) -> void:
	if DisplayServer.accessibility_should_reduce_animation() == 1:
		return
	var at := b.position.x
	var t := b.create_tween()
	for x: float in [-6, 6, -4, 4, 0]:
		t.tween_property(b, "position:x", at + x, .045)


## The player is trying looks on.
func dressing() -> bool:
	return %Dress.visible


## The pages do without the chicken and its farm, which are heavy to draw.
func shows_chicken() -> bool:
	return %Home.visible or %Dress.visible


func open() -> void:
	show()
	show_sheet(%Home)
	say("")
	_draw_card()
	Online.sync()
	open_invite()


## A link brought the player here: straight to the friend's room.
func open_invite() -> void:
	var code := Online.opened_with()
	if code:
		join(code)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready() and visible:
		open_invite()


func close() -> void:
	_asking += 1
	_seeking = ""
	hide()


func say(text: String) -> void:
	%Say.text = text
	%Say.visible = text != ""


func show_sheet(sheet: Control) -> void:
	_keep(sheet)
	var fresh := not sheet.visible
	for s in [%Home, %Dress, %Settings, %FriendSheet, %WaitSheet, %AccountSheet, %Board, %Shop]:
		s.visible = s == sheet
	%Pill.visible = sheet == %Home
	var page := not shows_chicken()
	%Page.visible = page
	%Page.color = Look.color("card")
	%Space.visible = not page
	%Logo.visible = not page
	%Title.visible = page
	%Title.text = {%Shop: "Mağaza", %Settings: "Ayarlar", %FriendSheet: "Arkadaşınla oyna", %WaitSheet: WAYS.get(_seeking, [""])[0]}.get(sheet, "")
	for purse: Button in [%Crumbs, %Pearls]:
		purse.visible = not page or sheet == %Shop
	var tabs := {%Home: %ToHome, %Dress: %ToDress, %Shop: %ToShop, %Board: %ToBoard, %Settings: %ToSettings}
	%Nav.visible = tabs.has(sheet)
	for leads: Control in tabs:
		tabs[leads].set_pressed_no_signal(leads == sheet)
	if sheet == %Home:
		_draw_card()
		_draw_mode()
	say("")
	arranged.emit()
	if fresh and visible and not page:
		_spring(sheet)


## What was changed on a sheet is saved when it closes.
func _keep(next: Control) -> void:
	if %Dress.visible and next != %Dress:
		if _wearing != Chicken.catalog()["default"].merged(Online.profile.loadout, true):
			Online.edit(Online.profile.name, _wearing.duplicate())
	elif %Settings.visible and next != %Settings:
		var called: String = %NameEdit.text.strip_edges()
		if called and called != Online.profile.name:
			Online.edit(called, Online.profile.loadout.duplicate())


## A sheet pops open.
func _spring(sheet: Control) -> void:
	if DisplayServer.accessibility_should_reduce_animation() == 1:
		return
	await get_tree().process_frame # it has its size
	sheet.pivot_offset = Vector2(sheet.size.x / 2, sheet.size.y)
	sheet.create_tween().tween_property(sheet, "scale", Vector2.ONE, .28).from(Vector2(.96, .9)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## False when there is nothing to go back from.
func back() -> bool:
	if %Home.visible:
		return false
	if %Board.visible and %BoardBack.visible:
		open_settings()
		return true
	if %AccountSheet.visible or %Nav.visible:
		show_sheet(%Home)
		return true
	_asking += 1
	_seeking = ""
	Online.leave()
	show_sheet(%Home)
	return true


func _process(_dt: float) -> void:
	if %WaitSheet.visible and _seeking != "friend":
		%WaitTitle.text = "Rakip aranıyor… %d sn" % ((Time.get_ticks_msec() - _waiting_since) / 1000)
	if %AccountSheet.visible and _step in ["register", "reset"]:
		var left := _code_sent + RESEND_MS - Time.get_ticks_msec()
		%Right.disabled = left > 0
		%Right.text = "Yeniden gönder (%d)" % ceili(left / 1000.0) if left > 0 else "Kodu yeniden gönder"
	# Keeps the text fields above the phone's keyboard.
	if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return
	var high := get_viewport_rect().size.y
	var keys := DisplayServer.virtual_keyboard_get_height() * high / DisplayServer.window_get_size().y
	var field := get_viewport().gui_get_focus_owner() as LineEdit
	var under: float = field.get_global_rect().end.y - %Sheets.position.y if field else 0.0
	%Sheets.position.y = -maxf(0, under + 70 - (high - keys)) if keys > 0 else 0.0 # the button below it shows too


# ---- finding a match ----

func seek(mode: String) -> void:
	enter(mode, "/v1/rooms", {"mode": mode})


func _join() -> void:
	var code := Online.room_in(%Code.text)
	if code:
		join(code)
	else:
		say("Arkadaşının linkini ya da 6 harflik kodu yaz.")


func join(code: String) -> void:
	enter("friend", "/v1/rooms/%s/join" % code.uri_encode(), {})


func enter(mode: String, path: String, body: Dictionary) -> void:
	if not Online.token:
		sign_in_first(enter.bind(mode, path, body))
		return
	_asking += 1
	var id := _asking
	_seeking = mode
	_waiting_since = Time.get_ticks_msec()
	show_sheet(%WaitSheet)
	%WaitCode.hide()
	%Copy.hide()
	%WaitTitle.text = "Bağlanıyor…"
	%WaitHint.text = {"ranked": "Kazanınca lig puanı alırsın, kaybedince verirsin.", "online": "10 saniyede kimse gelmezse karşına bot çıkar.", "friend": ""}[mode]
	var wrong := await Online.enter(path, body)
	if id != _asking: # given up meanwhile
		if not wrong and not _seeking:
			Online.leave()
		return
	if wrong == "signed_out":
		_seeking = ""
		sign_in_first(enter.bind(mode, path, body))
		_account_step("login")
		say(PROBLEMS[wrong])
	elif wrong:
		_seeking = ""
		show_sheet(%FriendSheet if mode == "friend" else %Home)
		say(PROBLEMS.get(wrong, "Bir sorun oldu, tekrar dene."))


## The room is open and nobody has come yet.
func waiting(s: Dictionary) -> void:
	if s.mode != "friend":
		return
	%WaitTitle.text = "Arkadaşın bekleniyor"
	var joined: bool = s.players.size() == 2 # one of the two is in another app
	%WaitHint.text = "İkiniz de oyuna dönünce maç başlayacak." if joined else "Linki arkadaşına gönder, dokununca odana girer. Kodu yazarak da girebilir."
	%WaitCode.text = s.code
	%WaitCode.visible = not joined
	%Copy.text = "Linki kopyala"
	%Copy.visible = not joined
	if not joined:
		Push.ask() # the player is about to leave the app to send the link


func room_closed() -> void:
	if not %WaitSheet.visible:
		return
	if _seeking == "friend":
		show_sheet(%FriendSheet)
		say("Odanın süresi doldu, yeni bir oda kur.")
	else: # the connection dropped while waiting: get back in line
		seek(_seeking)


# ---- profile ----

func _draw_card() -> void:
	var p := Online.profile
	%Face.draw_chicken(p.loadout)
	%Name.text = p.username if p.username else "Kayıt ol ya da giriş yap" if not Online.token else p.name
	%Badge.visible = Online.token != ""
	%Badge.texture = Online.league_badge(p.rank)
	%Rank.visible = Online.token != ""
	%Rank.text = str(int(p.rank.points)) + (" · Dünya %d." % p.place if p.place else "")
	%Rank.accessibility_name = "%s ligi, %d puan" % [Online.league_name(p.rank), p.rank.points]
	%Crumbs.text = str(int(p.crumbs))
	%Crumbs.accessibility_name = "%d Ekmek kırıntısı" % p.crumbs
	%Pearls.text = str(int(p.pearls))
	%Pearls.accessibility_name = "%d İnci" % p.pearls


func open_settings() -> void:
	show_sheet(%Settings)
	var p := Online.profile
	%NameEdit.text = p.name
	%BigBadge.texture = Online.league_badge(p.rank)
	%BigRank.text = "%s · %d puan" % [Online.league_name(p.rank), p.rank.points]
	Online.fill(%BigBar, p.rank)
	%Chicken.text = "Tavuğunun adı: %s  ·  Profil ismin:" % p.username if p.username else "Profil ismin:"
	%Account.text = "Çıkış yap" if Online.token else "Giriş yap ya da kayıt ol"
	%Account.theme_type_variation = "Second" if Online.token else ""
	%Blocks.visible = Online.token != ""
	%Delete.visible = Online.token != ""
	%AdChoices.visible = Ads.shared().has_choices()
	%Stats.text = "%d maç · %d galibiyet" % [p.played, p.won]
	_draw_sound()


func _draw_sound() -> void:
	%Effects.text = "Sesler: açık" if Sound.effects else "Sesler: kapalı"
	%Effects.icon = load("res://icons/sound.svg" if Sound.effects else "res://icons/sound_off.svg")


func _owns(item: Dictionary) -> bool:
	return item.get("starter", false) or Online.profile.owned.any(func(o: Dictionary) -> bool: return o.slot == item.slot and o.id == item.id)


func open_wardrobe() -> void:
	show_sheet(%Dress)
	_wearing = Chicken.catalog()["default"].merged(Online.profile.loadout, true)
	_draw_wardrobe()


## A tab for every slot with something to choose.
func _draw_slots() -> void:
	var one := ButtonGroup.new()
	for slot: String in SLOTS:
		if Chicken.catalog().items.filter(func(i: Dictionary) -> bool: return i.slot == slot).size() < 2:
			continue
		var tab := _tab(SLOTS[slot], one, slot == _slot)
		%Slots.add_child(tab)
		tab.pressed.connect(func() -> void:
			_slot = slot
			_draw_wardrobe())


func _tab(called: String, one: ButtonGroup, on: bool) -> Button:
	var tab := Button.new()
	tab.theme_type_variation = "Tab"
	tab.toggle_mode = true
	tab.button_group = one
	tab.button_pressed = on
	tab.text = called
	tab.custom_minimum_size.y = 40
	tab.size_flags_horizontal = SIZE_EXPAND_FILL
	return tab


func _draw_wardrobe() -> void:
	for c in %Wardrobe.get_children():
		%Wardrobe.remove_child(c)
		c.queue_free() # not at once: one of them may have been tapped just now
	var one := ButtonGroup.new()
	for item in Chicken.catalog().items:
		if item.slot == _slot:
			_add_tile(item, one)


func _try_on(item: Dictionary) -> void:
	_wearing[item.slot] = item.id
	look_changed.emit(_wearing)


## The player's own chicken with the item on. A hat would hide what tells chickens apart.
func _shown(item: Dictionary) -> Dictionary:
	return Online.profile.loadout.merged({"chicken": {"chicken": item.id, "hat": "none"}}.get(item.slot, {item.slot: item.id}), true)


## Shows an item on a tile. Returns the label with its name.
func _picture(tile: Button, item: Dictionary) -> Label:
	var called: Label = tile.get_node("Box/Name")
	called.text = item.name.tr
	tile.accessibility_name = item.name.tr
	if item.slot in ["pack", "ads"]:
		tile.get_node("Box/Picture").color = Color.TRANSPARENT
		var icon: TextureRect = tile.get_node("Box/Picture/Goods")
		icon.show()
		icon.texture = load("res://icons/%s.svg" % ("pearls" if item.slot == "pack" else "no_ads"))
		return called
	if item.slot == "versus":
		Look.backdrop(tile.get_node("Box/Picture"), item)
	elif item.slot != "theme":
		tile.get_node("Box/Picture").color = Color.TRANSPARENT
		var face: Face = tile.get_node("Box/Picture/Face")
		face.show()
		face.aim(item.slot)
		face.draw_chicken(_shown(item))
	return called


## Something to wear, a theme or a background of the VS screen, as a small picture of itself.
func _add_tile(item: Dictionary, one: ButtonGroup) -> void:
	var tile: Button = preload("res://tile.tscn").instantiate()
	%Wardrobe.add_child(tile)
	var called := _picture(tile, item)
	if item.slot == "theme":
		for color in Look.THEMES[item.id].swatch:
			var stripe := ColorRect.new()
			stripe.color = Color(color)
			stripe.size_flags_horizontal = SIZE_EXPAND_FILL
			stripe.mouse_filter = MOUSE_FILTER_IGNORE
			tile.get_node("Box/Picture/Stripes").add_child(stripe)
	if not _owns(item):
		tile.get_node("Box/Picture/Lock").show()
		tile.accessibility_name += ", kilitli"
		tile.pressed.connect(func() -> void: open_shop(item))
		return
	tile.toggle_mode = true
	tile.button_group = one
	tile.toggled.connect(func(on: bool) -> void: called.add_theme_color_override("font_color", Look.ink(on)))
	tile.button_pressed = item.id == _wearing[item.slot]
	tile.pressed.connect(func() -> void:
		say("")
		_try_on(item)
		if item.slot == "theme": # the tiles change their colours
			_draw_wardrobe()
		_preview(item))


# ---- shop ----

## What a shelf holds. The one for İnci has what the phone's store sells, and
## what İnci buys but nobody wears.
func _goods(slot: String) -> Array:
	if slot != "pack":
		return Chicken.catalog().items.filter(func(i: Dictionary) -> bool: return i.has("price") and i.slot == slot)
	var goods: Array = Chicken.catalog().packs.map(func(p: Dictionary) -> Dictionary:
		return {"slot": "pack", "id": p.id, "name": {"tr": "%d İnci" % p.pearls}})
	goods.append({"slot": "ads", "id": "free", "price": Chicken.catalog().ads.free, "currency": "pearls", "name": {"tr": "Reklamsız"}})
	return goods


## first: the item to show, or nothing for the first one that is not owned.
func open_shop(first := {}) -> void:
	show_sheet(%Shop)
	for c in %Shelves.get_children():
		%Shelves.remove_child(c)
		c.queue_free()
	var items: Array = Chicken.catalog().items.filter(func(i: Dictionary) -> bool: return i.has("price"))
	if not first:
		var news := items.filter(func(i: Dictionary) -> bool: return not _owns(i))
		first = news[0] if news else items[0]
	var tabs := ButtonGroup.new()
	var shelf: String = "pack" if first.slot == "ads" else first.slot
	for slot: String in ["pack"] + SLOTS.keys():
		if slot == "pack" or items.any(func(i: Dictionary) -> bool: return i.slot == slot):
			var tab := _tab(SLOTS.get(slot, "İnci"), tabs, slot == shelf)
			%Shelves.add_child(tab)
			tab.pressed.connect(_draw_shelf.bind(slot))
	_choose(first)
	_draw_shelf(shelf)
	if _pays_for_videos():
		Ads.shared().load_video()


## One kind of item at a time: every tile draws a chicken of its own.
func _draw_shelf(slot: String) -> void:
	for c in %Shelf.get_children():
		%Shelf.remove_child(c)
		c.queue_free()
	var items := _goods(slot)
	var one := ButtonGroup.new()
	var chosen: Button
	for item: Dictionary in items:
		var tile: Button = preload("res://tile.tscn").instantiate()
		tile.custom_minimum_size.y = 152
		var face: Face = tile.get_node("Box/Picture/Face")
		face.across = 88
		face.set_anchors_and_offsets_preset(PRESET_CENTER)
		face.grow_horizontal = GROW_DIRECTION_BOTH
		face.grow_vertical = GROW_DIRECTION_BOTH
		%Shelf.add_child(tile)
		var called := _picture(tile, item)
		var amount: Label = tile.get_node("Box/Price/Amount")
		tile.get_node("Box/Price").show()
		tile.set_meta("item", item)
		tile.toggle_mode = true
		tile.button_group = one
		tile.toggled.connect(func(on: bool) -> void:
			for l: Label in [called, amount]:
				l.add_theme_color_override("font_color", Look.ink(on)))
		if item == _offer:
			tile.button_pressed = true
			chosen = tile
		tile.pressed.connect(func() -> void:
			say("")
			_choose(item))
	_draw_offer()
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(chosen) and chosen.is_inside_tree():
		%Shelf.get_parent().ensure_control_visible(chosen)


func _pays_for_videos() -> bool:
	return Online.token != "" and Ads.shared().can_watch() and Online.profile.get("ads", {}).get("left", 0) > 0


func _draw_video() -> void:
	var ads: Dictionary = Online.profile.get("ads", {})
	%Watch.theme_type_variation = "" if %Buy.disabled else "Second" # the way on when the money is short
	%Watch.visible = _pays_for_videos() and Ads.shared().video != Ads.NONE
	%Watch.disabled = Ads.shared().video != Ads.READY
	if %Watch.visible:
		%Watch.text = "Reklam izle: +%d kırıntı (bugün %d)" % [ads.reward, ads.left] if Ads.shared().video == Ads.READY else "Reklam hazırlanıyor…"


## Google tells the server about the video, which takes a few seconds.
func _watched() -> void:
	var left: int = Online.profile.ads.left
	say("Ödülün geliyor…")
	for i in 6:
		await get_tree().create_timer(2).timeout
		if not await Online.sync() or Online.profile.get("ads", {}).get("left", 0) >= left:
			continue
		if %Shop.visible:
			say("+%d Ekmek kırıntısı kazandın!" % Online.profile.ads.reward)
			_draw_offer()
			Ads.shared().load_video()
		return
	if %Shop.visible:
		say("Ödülün birazdan hesabına eklenecek.")


func _choose(item: Dictionary) -> void:
	_offer = item
	_draw_offer()
	_preview(item)


func _preview(item: Dictionary) -> void:
	if item.slot == "versus":
		preview.emit(Online.profile.loadout.merged({"versus": item.id}, true))


## Balances, prices, and what the button does for the chosen item.
func _draw_offer() -> void:
	var p := Online.profile
	for tile in %Shelf.get_children():
		var item: Dictionary = tile.get_meta("item")
		if item.slot == "pack":
			tile.get_node("Box/Price/Icon").hide()
			tile.get_node("Box/Price/Amount").text = Till.shared().prices.get(item.id, "Yakında")
			continue
		var mine := _owns(item)
		tile.get_node("Box/Price/Icon").visible = not mine
		tile.get_node("Box/Price/Check").visible = mine
		tile.get_node("Box/Price/Icon").texture = load("res://icons/%s.svg" % item.currency)
		tile.get_node("Box/Price/Amount").text = "Senin" if mine else str(int(item.price))
	var worn: bool = Chicken.catalog()["default"].merged(p.loadout, true).get(_offer.slot) == _offer.id
	var short := 0 if _offer.slot == "pack" else int(_offer.price - p[_offer.currency])
	%ShopNote.text = NOTES.get(_offer.slot, "")
	%ShopNote.visible = %ShopNote.text != ""
	%Buy.disabled = false
	if _owns(_offer):
		%Buy.text = "Reklamsız oynuyorsun" if _offer.slot == "ads" else "Kullanıyorsun" if worn else "Kullan"
		%Buy.disabled = worn or _offer.slot == "ads"
	elif not Online.url:
		%Buy.text = "Mağaza yakında açılıyor"
		%Buy.disabled = true
	elif not Online.token:
		%Buy.text = "Almak için giriş yap"
	elif _offer.slot == "pack" or short > 0 and _offer.currency == "pearls":
		var till := Till.shared()
		%Buy.disabled = till.busy or not till.sells() or _offer.slot == "pack" and not till.prices.has(_offer.id)
		%Buy.text = "Ödeme bekleniyor…" if till.busy else "İnci satışı yakında" if %Buy.disabled \
			else "%s al: %s" % [_offer.name.tr, till.prices[_offer.id]] if _offer.slot == "pack" else "%d İnci daha gerek" % short
	elif short > 0:
		%Buy.text = "%d kırıntı daha gerek" % short
		%Buy.disabled = true
	else:
		%Buy.text = "%s al: %d %s" % [_offer.name.tr, _offer.price, "İnci" if _offer.currency == "pearls" else "kırıntı"]
	%Buy.icon = preload("res://icons/lock.svg") if %Buy.disabled and not worn else null
	_draw_video()


## Where the money comes from.
func _tell_money(pearls: bool) -> void:
	var earn: Dictionary = Chicken.catalog().earn
	if pearls:
		open_shop(_goods("pack")[0])
	say("İnci ile özel eşyalar ve reklamsız oyun alınır." if pearls else "Online maçı kazanan %d, kaybeden %d Ekmek kırıntısı alır. Günde en çok %d." % [earn.win, earn.loss, earn.day])


func _buy() -> void:
	var item := _offer
	if _owns(item):
		Online.edit(Online.profile.name, Online.profile.loadout.merged({item.slot: item.id}, true))
		return
	if not Online.token:
		sign_in_first(open_shop.bind(item))
		return
	if item.slot == "pack":
		say("")
		Till.shared().buy(item.id)
		return
	if item.currency == "pearls" and item.price > Online.profile.pearls:
		open_shop(_goods("pack")[0])
		return
	%Buy.disabled = true
	var wrong := await Online.buy(item)
	if not %Shop.visible:
		return
	_draw_offer()
	say(PROBLEMS.get(wrong, "Bir sorun oldu, tekrar dene.") if wrong else "Artık maç aralarında reklam yok!" if item.slot == "ads" else "%s artık senin!" % item.name.tr)


# ---- account ----

## Asks for an account, then does what the player wanted.
func sign_in_first(then: Callable) -> void:
	_then = then
	show_sheet(%AccountSheet)
	_account_step("signup")


func _account_step(step: String) -> void:
	_step = step
	var s: Dictionary = STEPS[step]
	say("")
	%Title.text = s.title
	%AccountHint.text = s.hint % (Online.profile.username if step == "delete" else %Email.text) if "%s" in s.hint else s.hint
	%AccountHint.visible = s.hint != ""
	%Password.text = ""
	%Password.placeholder_text = "Şifre" if step == "login" else "Şifre (en az 8 karakter)"
	%MailCode.text = ""
	if step == "delete":
		%Username.text = ""
	%Others.visible = step in ["signup", "login"]
	for field in ["Email", "MailCode", "Username", "Password"]:
		get_node("%" + field).visible = field in s.fields
	%AccountGo.text = s.go
	%AccountGo.theme_type_variation = "Danger" if s.has("danger") else ""
	%Left.visible = s.has("left")
	%Left.text = s.left[0] if s.has("left") else ""
	%Right.visible = s.has("right") or "MailCode" in s.fields
	%Right.disabled = false
	%Right.text = s.right[0] if s.has("right") else ""


func _account_right() -> void:
	if STEPS[_step].has("right"):
		_account_step(STEPS[_step].right[1])
	else:
		_send_code("signup" if _step == "register" else "reset", _step)


func _account_go() -> void:
	var email: String = %Email.text.strip_edges()
	match _step:
		"signup":
			_send_code("signup", "register")
		"forgot":
			_send_code("reset", "reset")
		"login":
			_sign_in("login", {"email": email, "password": %Password.text})
		"register":
			_sign_in("register", {"email": email, "code": %MailCode.text, "password": %Password.text, "username": %Username.text.strip_edges(), "name": %Username.text.strip_edges()})
		"names":
			_sign_in("with/google", _proof.merged({"username": %Username.text.strip_edges(), "name": %Username.text.strip_edges()}))
		"delete":
			_erase()
		"reset":
			_sign_in("reset", {"email": email, "code": %MailCode.text, "password": %Password.text})


func _erase() -> void:
	if %AccountGo.disabled:
		return
	%AccountGo.disabled = true
	var wrong := await Online.erase(%Username.text.strip_edges())
	%AccountGo.disabled = false
	if wrong:
		say(PROBLEMS.get(wrong, "Bir sorun oldu, tekrar dene."))
		return
	%Username.text = ""
	show_sheet(%Home)
	look_changed.emit(Chicken.catalog()["default"])
	say("Hesabın silindi.")


func _send_code(purpose: String, next: String) -> void:
	if %AccountGo.disabled:
		return
	%AccountGo.disabled = true
	var wrong := await Online.send_code(%Email.text, purpose)
	%AccountGo.disabled = false
	if not %AccountSheet.visible:
		return
	if wrong:
		say(PROBLEMS.get(wrong, "Bir sorun oldu, tekrar dene."))
		return
	_code_sent = Time.get_ticks_msec()
	_account_step(next)


func _google() -> void:
	if %AccountGo.disabled:
		return
	%AccountGo.disabled = true
	say("")
	var proof := await Online.ask_google()
	%AccountGo.disabled = false
	if not %AccountSheet.visible or proof.get("error") == "cancelled":
		return
	if proof.has("error"):
		say(PROBLEMS[proof.error])
	else:
		_sign_in("with/google", proof)


func _sign_in(how: String, body: Dictionary) -> void:
	if %AccountGo.disabled:
		return
	%AccountGo.disabled = true
	var wrong := await Online.sign_in(how, body)
	%AccountGo.disabled = false
	if wrong == "sign_up_needed" and %AccountSheet.visible:
		_proof = body
		_account_step("names")
		return
	if wrong:
		if %AccountSheet.visible:
			say(PROBLEMS.get(wrong, "Bir sorun oldu, tekrar dene."))
		return
	%Password.text = ""
	_mode = ""
	if not %AccountSheet.visible: # walked away meanwhile
		return
	show_sheet(%Home)
	look_changed.emit(Chicken.catalog()["default"].merged(Online.profile.loadout, true))
	if _then:
		_then.call()


# ---- leaderboard ----

func open_leaderboard() -> void:
	if not Online.token:
		sign_in_first(open_leaderboard)
		return
	_open_board("Dünya sıralaması")
	%BoardBack.hide()
	var id := _asking
	var res := await Online.leaderboard()
	if not %Board.visible or id != _asking:
		return
	if res.status != 200:
		%BoardNote.text = PROBLEMS.offline
		return
	%BoardNote.text = "Henüz kimse maç yapmadı. İlk sen ol!"
	%BoardNote.visible = res.body.players.is_empty()
	var first: Array = res.body.players.slice(0, 3)
	%Podium.visible = not first.is_empty()
	for i: int in [1, 0, 2]: # the winner stands in the middle
		if i < first.size():
			_add_stand(first[i], i)
	var mine: Control
	for p: Dictionary in res.body.players.slice(3):
		var row := _add_row(p, %Rows)
		if p.get("you", false):
			mine = row
	if not Online.profile.place or not Online.profile.played or first.any(func(p: Dictionary) -> bool: return p.get("you", false)):
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if id != _asking or not %Board.visible:
		return
	# The player's own place stays in sight below the list.
	if not mine or mine.position.y + mine.size.y > %BoardScroll.size.y:
		_add_row(Online.profile.merged({"you": true}), %Mine)


func _open_board(title: String) -> void:
	show_sheet(%Board)
	_asking += 1
	%Title.text = title
	for box: Control in [%Rows, %Podium, %Mine]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free() # not at once: one of them may have been tapped just now
	%Podium.hide()
	%BoardBack.show()
	%BoardNote.text = "Yükleniyor…"
	%BoardNote.show()


## The players this one has blocked; a tap lets one back.
func open_blocks() -> void:
	_open_board("Engellediklerin")
	%ToBoard.set_pressed_no_signal(false)
	%ToSettings.set_pressed_no_signal(true)
	var id := _asking
	var res := await Online.blocks()
	if not %Board.visible or id != _asking:
		return
	if res.status != 200:
		%BoardNote.text = PROBLEMS.offline
		return
	%BoardNote.text = "Engeli kaldırmak için ada dokun." if res.body.blocks else "Kimseyi engellemedin."
	for called: String in res.body.blocks:
		var b := Button.new()
		b.theme_type_variation = "Chip"
		b.text = called
		b.custom_minimum_size.y = 46
		b.pressed.connect(func() -> void:
			b.disabled = true
			await Online.unblock(called)
			if %Board.visible and id == _asking:
				open_blocks())
		%Rows.add_child(b)


## The player's last matches: the server's, and those with the bot on this phone.
func open_history() -> void:
	_open_board("Maç geçmişi")
	%ToBoard.set_pressed_no_signal(false)
	%ToSettings.set_pressed_no_signal(true)
	var id := _asking
	var all: Array = Online.history.duplicate()
	var reached := true
	if Online.token:
		var res := await Online.played()
		if not %Board.visible or id != _asking:
			return
		reached = res.status == 200
		if reached:
			all.append_array(res.body.matches)
	all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at > b.at)
	%BoardNote.text = "Henüz maçın yok. İlk maçını oyna!" if reached else PROBLEMS.offline
	%BoardNote.visible = not reached or all.is_empty()
	for m: Dictionary in all.slice(0, 50):
		_add_match(m)


func _add_match(m: Dictionary) -> void:
	var row: PanelContainer = preload("res://board_row.tscn").instantiate()
	%Rows.add_child(row)
	Look.light_up(row, false)
	var way: Array = WAYS.get(m.mode, ["Online", "globe"])
	var line: Node = row.get_node("Row")
	for unused in ["Place", "Face"]:
		line.get_node(unused).hide()
	line.move_child(line.get_node("Badge"), 0)
	line.get_node("Badge").texture = load("res://icons/%s.svg" % way[1])
	line.get_node("Badge").self_modulate = Look.ink()
	var rival: String = m.get("rival", "")
	line.get_node("Name").text = "%s\n%s · %s" % [rival if rival else "Bot", LEVELS[m.level] if m.has("level") else way[0], ago(m.at)]
	line.get_node("Points").text = "Kazandın" if m.won else "Kaybettin"
	line.get_node("Points").add_theme_color_override("font_color", Look.color("good" if m.won else "soft"))


static func ago(at: float) -> String:
	var minutes := int(Time.get_unix_time_from_system() - at) / 60
	return "az önce" if minutes < 1 else "%d dk önce" % minutes if minutes < 60 else "%d saat önce" % (minutes / 60) if minutes < 1440 else "%d gün önce" % (minutes / 1440)


func _add_row(p: Dictionary, to: Control) -> Control:
	var row: PanelContainer = preload("res://board_row.tscn").instantiate()
	to.add_child(row)
	Look.light_up(row, p.get("you", false))
	row.get_node("Row/Place").text = "%d." % p.place
	row.get_node("Row/Name").text = p.username
	row.get_node("Row/Badge").texture = Online.league_badge(p.rank)
	row.get_node("Row/Points").text = str(int(p.rank.points))
	row.get_node("Row/Points").accessibility_name = "%s, %d puan" % [Online.league_name(p.rank), p.rank.points]
	if to.get_child_count() <= 10: # every picture is a scene of its own, too heavy for a hundred
		row.get_node("Row/Face").draw_chicken(p.loadout)
	else:
		row.get_node("Row/Face").hide()
	return row


## One of the first three. `at` is 0 for the best.
func _add_stand(p: Dictionary, at: int) -> void:
	var stand: PanelContainer = preload("res://board_stand.tscn").instantiate()
	%Podium.add_child(stand)
	Look.light_up(stand, p.get("you", false))
	if not p.get("you", false):
		stand.theme_type_variation = "Said"
	stand.get_node("Box/Lift").custom_minimum_size.y = [26, 12, 0][at]
	stand.get_node("Box/Place").text = str(at + 1)
	stand.get_node("Box/Place").add_theme_color_override("font_color", Color.WHITE)
	stand.get_node("Box/Place").add_theme_color_override("font_outline_color", [Color("c98a00"), Color("71818f"), Color("9a5a24")][at])
	stand.get_node("Box/Name").text = p.username
	stand.get_node("Box/Rank/Badge").texture = Online.league_badge(p.rank)
	stand.get_node("Box/Rank/Points").text = str(int(p.rank.points))
	stand.get_node("Box/Face").draw_chicken(p.loadout)