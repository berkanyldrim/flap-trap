extends Node
## The player's account and the live match on the server (autoload "Online").
## Without a server the profile is kept on the phone and sent later.

signal profile_changed
signal snapshot(s: Dictionary) ## every state of the match being watched
signal room_closed ## the watched match is gone
signal cut_off ## `cut` changed
signal credited(pearls: int, wrong: String) ## a purchase of pearls reached the server, or what kept it

const ACCOUNT := "user://account.json"
const SILENCE_MS := 7_000 ## the server says something every 3 s; a phone that changes networks is told nothing
const NOBODY := {"username": "", "name": "Tavuk", "loadout": {}, "owned": [], "rank": {"league": "bronze", "points": 0, "goal": 100}, "played": 0, "won": 0, "place": 0, "crumbs": 0, "pearls": 0}
const LEAGUES := {
	"bronze": ["Bronz", Color("c98a4b")],
	"silver": ["Gümüş", Color("9fb0bd")],
	"gold": ["Altın", Color("f2b705")],
	"platinum": ["Platin", Color("3fb8a9")],
	"diamond": ["Elmas", Color("5b9df0")],
}

var url: String = OS.get_environment("ORDEK_SERVER") if OS.has_environment("ORDEK_SERVER") else ProjectSettings.get_setting("flaptrap/server_url", "")
var token := "" ## of the session; empty when nobody is signed in
var profile := NOBODY.duplicate(true)
var agreed := false ## to the rules of the chat
var matches := 0 ## begun on this phone, against the bot too
var history: Array = [] ## the last matches with the bot on this phone, the newest first
var taught := false ## the lesson was finished or skipped
var unsent := false ## the player changed the profile and the server does not know
var connected := false ## the last call reached the server
var room := "" ## the match being watched

var cut := false ## the watched match cannot be reached; it is tried again and again

var _opened := "" ## the last invite link taken
var _http := HTTPClient.new()
var _step := 0 ## 0 waits to connect, 1 connects, 2 asks, 3 reads
var _retry_at := 0
var _heard := 0 ## when the stream last said something
var _buf := PackedByteArray()
var _away := false ## the app is in the background
var _reached := "" ## the session and the phone's address that the server knows


func _ready() -> void:
	Till.shared().claimed.connect(_claim)
	if Push.platform():
		var often := Timer.new()
		often.timeout.connect(_tell_phone)
		add_child(often)
		often.start(1.0)
	if OS.has_environment("ORDEK_FRESH"): # tests: two players on one machine
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(ACCOUNT)) if FileAccess.file_exists(ACCOUNT) else null
	if saved is Dictionary:
		token = saved.token
		profile.merge(saved.profile, true)
		profile.loadout = Chicken.outfit(profile.loadout)
		if not token and profile.name == "Ördek": # the default until 0.9.0
			profile.name = NOBODY.name
		unsent = saved.unsent
		agreed = saved.get("agreed", false)
		matches = saved.get("matches", int(profile.played))
		taught = saved.get("taught", matches > 0)
		history = saved.get("history", [])


func _exit_tree() -> void:
	Ads.close()


func _save() -> void:
	if OS.has_environment("ORDEK_FRESH"):
		return
	var f := FileAccess.open(ACCOUNT, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"token": token, "profile": profile, "unsent": unsent, "agreed": agreed, "matches": matches, "taught": taught, "history": history}))


func count_match() -> void:
	matches += 1
	_save()


## The server does not hear of matches with the bot on this phone.
func remember(won: bool, level: String) -> void:
	history.push_front({"mode": "bot", "level": level, "won": won, "at": int(Time.get_unix_time_from_system())})
	history.resize(mini(history.size(), 50))
	_save()


func end_lesson() -> void:
	taught = true
	_save()


static func league_name(rank: Dictionary) -> String:
	return LEAGUES[rank.league][0] if LEAGUES.has(rank.league) else rank.league


static func league_badge(rank: Dictionary) -> Texture2D:
	return load("res://icons/league_%s.svg" % (rank.league if LEAGUES.has(rank.league) else "bronze"))


static func league_color(rank: Dictionary) -> Color:
	return LEAGUES[rank.league][1] if LEAGUES.has(rank.league) else Color.WHITE


## Shows how far a player is on the way to the next league. Diamond has no end.
static func fill(bar: ProgressBar, rank: Dictionary) -> void:
	bar.visible = rank.has("goal")
	bar.max_value = rank.get("goal", 1)
	bar.step = 0
	bar.value = rank.points
	var full := StyleBoxFlat.new()
	full.bg_color = league_color(rank)
	full.set_corner_radius_all(7)
	full.set_border_width_all(2)
	full.border_color = Look.color("line")
	bar.add_theme_stylebox_override("fill", full)


# ---- calls ----

## status 0 means that the server was not reached.
func ask(method: HTTPClient.Method, path: String, body: Variant = null) -> Dictionary:
	if not url:
		return {"status": 0, "body": {"error": "not_open"}}
	var http := HTTPRequest.new()
	http.timeout = 10
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + token])
	var out := {"status": 0, "body": {}}
	if http.request(url + path, headers, method, JSON.stringify(body) if body != null else "") == OK:
		var res: Array = await http.request_completed
		if res[0] == HTTPRequest.RESULT_SUCCESS:
			out.status = res[1]
			var parsed: Variant = JSON.parse_string(res[3].get_string_from_utf8()) if res[3].size() else null
			if parsed is Dictionary:
				out.body = parsed
	http.queue_free()
	connected = out.status != 0
	return out


## Brings the profile up to date. False when nobody is signed in or the
## server cannot be reached.
func sync() -> bool:
	if not token:
		return false
	var used := token
	var res: Dictionary
	if unsent:
		var sent := {"name": profile.name, "loadout": profile.loadout}
		res = await ask(HTTPClient.METHOD_PUT, "/v1/me", sent)
		if res.status == 422 or res.status == 200 and sent == {"name": profile.name, "loadout": profile.loadout}:
			unsent = false # taken, or never will be
	if res.get("status") != 200:
		res = await ask(HTTPClient.METHOD_GET, "/v1/me")
	if used != token: # signed out or in again meanwhile
		return false
	if res.status == 401: # the session ended
		_forget()
		return false
	if res.status != 200:
		return false
	if not unsent:
		profile = res.body
	_save()
	profile_changed.emit()
	if Till.shared().store in res.body.get("stores", []):
		Till.shared().open(res.body.account, Chicken.catalog().packs.map(func(p: Dictionary) -> String: return p.id))
	return true


## Signs in with one of the /v1/auth calls. Returns "" or what went wrong.
func sign_in(how: String, body: Dictionary) -> String:
	var res := await ask(HTTPClient.METHOD_POST, "/v1/auth/" + how, body)
	if res.status != 200:
		return res.body.get("error", "offline")
	token = res.body.token
	if body.has("name"): # a new account keeps the look chosen before it
		profile.name = body.name
		unsent = true
	else:
		unsent = false
	_save()
	await sync()
	return ""


## Opens Google's window. Returns what the server needs to know the player by,
## or what went wrong.
func ask_google() -> Dictionary:
	var nonce := Crypto.new().generate_random_bytes(16).hex_encode()
	if ClassDB.class_exists("ASWebAuthenticationSession") and OS.has_feature("ios"):
		return await _ask_google_ios(nonce)
	var client: String = ProjectSettings.get_setting("flaptrap/google_client_id", "")
	if not client or not Engine.has_singleton("AndroidRuntime"):
		return {"error": "no_provider"}
	var google: JavaClass = Engine.get_singleton("JavaClassWrapper").wrap("com.berkanyldrim.flaptrap.GoogleSignIn")
	google.start(Engine.get_singleton("AndroidRuntime").getActivity(), client, nonce.sha256_text())
	while google.answer() == "":
		await get_tree().process_frame
	var answer: String = google.answer()
	return {"id_token": answer.trim_prefix("ok:"), "nonce": nonce} if answer.begins_with("ok:") else {"error": answer}


## On the iPhone Google's page opens in a window of the phone's browser and
## answers with a code, which Google changes for the token (OAuth with PKCE).
func _ask_google_ios(nonce: String) -> Dictionary:
	var client: String = ProjectSettings.get_setting("flaptrap/google_ios_client_id", "")
	if not client:
		return {"error": "no_provider"}
	var scheme := "com.googleusercontent.apps." + client.trim_suffix(".apps.googleusercontent.com")
	var verifier := Crypto.new().generate_random_bytes(32).hex_encode()
	var back := scheme + ":/oauth2redirect"
	var session: Object = ClassDB.instantiate("ASWebAuthenticationSession") # by name: only iPhone builds carry it
	var got := [] # filled once
	session.completed.connect(func(link: String) -> void: got.append(link))
	session.failed.connect(func(_why: String) -> void: got.append("google_failed"))
	session.canceled.connect(func() -> void: got.append("cancelled"))
	if not session.start("https://accounts.google.com/o/oauth2/v2/auth?" + HTTPClient.new().query_string_from_dict({
			"client_id": client, "redirect_uri": back, "response_type": "code", "scope": "openid email",
			"code_challenge": pkce(verifier), "code_challenge_method": "S256", "nonce": nonce.sha256_text()}), scheme, false):
		return {"error": "google_failed"}
	while not got:
		await get_tree().process_frame
	if not got[0].begins_with(scheme):
		return {"error": got[0]}
	var code := code_in(got[0])
	if not code:
		return {"error": "google_failed"}
	var http := HTTPRequest.new()
	http.timeout = 10
	add_child(http)
	http.request("https://oauth2.googleapis.com/token", ["Content-Type: application/x-www-form-urlencoded"], HTTPClient.METHOD_POST,
		HTTPClient.new().query_string_from_dict({"client_id": client, "code": code, "code_verifier": verifier, "redirect_uri": back, "grant_type": "authorization_code"}))
	var res: Array = await http.request_completed
	http.queue_free()
	var body: Variant = JSON.parse_string(res[3].get_string_from_utf8()) if res[1] == 200 else null
	return {"id_token": body.id_token, "nonce": nonce} if body is Dictionary and body.has("id_token") else {"error": "google_failed"}


static func pkce(verifier: String) -> String:
	return Marshalls.raw_to_base64(verifier.sha256_buffer()).replace("+", "-").replace("/", "_").trim_suffix("=")


## The code in the link with which Google's page comes back, or "".
static func code_in(link: String) -> String:
	for part in link.get_slice("?", 1).get_slice("#", 0).split("&"):
		if part.begins_with("code="):
			return part.trim_prefix("code=").uri_decode()
	return ""


func send_code(email: String, purpose: String) -> String:
	var res := await ask(HTTPClient.METHOD_POST, "/v1/auth/code", {"email": email, "purpose": purpose})
	return "" if res.status == 204 else res.body.get("error", "offline")


func sign_out() -> void:
	ask(HTTPClient.METHOD_POST, "/v1/auth/logout")
	_forget()


func _forget() -> void:
	token = ""
	unsent = false
	profile = NOBODY.duplicate(true)
	history.clear()
	_save()
	profile_changed.emit()


## Buys an item and puts it on. Returns "" or what went wrong.
func buy(item: Dictionary) -> String:
	var res := await ask(HTTPClient.METHOD_POST, "/v1/shop", {"slot": item.slot, "id": item.id})
	if res.status != 200:
		return res.body.get("error", "offline")
	_take_wallet(res.body)
	if item.slot != "ads":
		edit(profile.name, profile.loadout.merged({item.slot: item.id}, true))
	else: # nothing to wear
		_save()
		profile_changed.emit()
	return ""


func _take_wallet(from: Dictionary) -> void:
	for key in ["owned", "crumbs", "pearls", "ads"]:
		profile[key] = from[key]


## Tells the server of a paid purchase. The money is spent, so a server that
## cannot answer is asked a few more times now, and at every sync after that.
func _claim(claim: Dictionary) -> void:
	var used := token
	var res := {"status": 0, "body": {}}
	for wait: int in [0, 3, 10]:
		if wait:
			await get_tree().create_timer(wait).timeout
		if not used or used != token:
			break
		res = await ask(HTTPClient.METHOD_POST, "/v1/purchases", {"store": claim.store, "product": claim.product, "proof": claim.proof})
		if res.status in [200, 401, 409, 422]:
			break
	var paid: bool = res.status == 200
	var gained := 0
	if paid and used == token:
		gained = int(res.body.pearls - profile.pearls)
		_take_wallet(res.body)
		_save()
		profile_changed.emit()
	Till.shared().settle(claim, paid, not res.status in [409, 422])
	if paid or claim.asked:
		credited.emit(gained, "" if paid else "not_yours" if res.status == 409 else "bad_purchase" if res.status == 422 else "claim_later")


## Tells the server where to send notices, as soon as the phone has an address.
func _tell_phone() -> void:
	var phone := Push.token() if token else ""
	if not phone or _reached == token + phone:
		return
	var now := token + phone
	_reached = now # not again while this is on its way
	var res := await ask(HTTPClient.METHOD_PUT, "/v1/phone", {"platform": Push.platform(), "token": phone})
	if res.status != 204 and _reached == now:
		await get_tree().create_timer(30).timeout
		if _reached == now:
			_reached = ""


func agree() -> void:
	agreed = true
	_save()


## Deletes the account for good. Returns "" or what went wrong.
func erase(username: String) -> String:
	var res := await ask(HTTPClient.METHOD_DELETE, "/v1/me", {"username": username})
	if res.status != 204:
		return res.body.get("error", "offline")
	_forget()
	return ""


func blocks() -> Dictionary:
	return await ask(HTTPClient.METHOD_GET, "/v1/blocks")


func unblock(username: String) -> bool:
	return (await ask(HTTPClient.METHOD_DELETE, "/v1/blocks/" + username.uri_encode())).status == 204


## The last matches on the server.
func played() -> Dictionary:
	return await ask(HTTPClient.METHOD_GET, "/v1/matches")


func leaderboard() -> Dictionary:
	return await ask(HTTPClient.METHOD_GET, "/v1/leaderboard")


# ---- invite links ----

func invite_link(code: String) -> String:
	return url + "/j/" + code


## The room code in a link, or in what a friend typed. "" when there is none.
static func room_in(text: String) -> String:
	var code := text.strip_edges().get_file().to_upper()
	return code if code.length() == 6 else ""


## The room of the link or the notice that opened the app, once.
func opened_with() -> String:
	var called := Push.tapped()
	if called:
		return called if called != room else "" # already there
	if not Engine.has_singleton("AndroidRuntime"):
		return "" # shortcut: the iPhone needs a deep link plugin for this, add it with the iOS build
	var intent: Variant = Engine.get_singleton("AndroidRuntime").getActivity().getIntent()
	var link: Variant = intent.getDataString() if intent else null
	if not link or link == _opened:
		return ""
	_opened = link
	intent.setData(null) # or a restart from the recent apps would find it again
	return room_in(link)


func edit(called: String, loadout: Dictionary) -> void:
	profile.name = called
	profile.loadout = loadout
	unsent = true
	_save()
	profile_changed.emit()
	sync()


## Opens or joins a room and watches it. Returns "" or what went wrong.
func enter(path: String, body: Dictionary) -> String:
	if not await sync():
		return "offline" if token else "signed_out"
	var res := await ask(HTTPClient.METHOD_POST, path, body)
	if res.status == 409 and res.body.get("error") == "in_match" and res.body.has("room"):
		watch(res.body.room) # back to the match that is still on
		return ""
	if res.status != 200:
		return res.body.get("error", "offline")
	watch(res.body.code)
	return ""


func move(seq: int, to: int) -> bool:
	var here := room
	var res := await ask(HTTPClient.METHOD_POST, "/v1/rooms/%s/moves" % here, {"seq": seq, "to": to})
	if res.status == 0 and room == here:
		_again() # the stream is no better off, it just does not know yet
	return res.status == 204


## Says, blocks or reports something in the match. Returns "" or what went wrong.
func tell(what: String, body := {}) -> String:
	var res := await ask(HTTPClient.METHOD_POST, "/v1/rooms/%s/%s" % [room, what], body)
	return "" if res.status == 204 else res.body.get("error", "offline")


## Gives up the room, and the match when it has started.
func leave() -> void:
	if room:
		var code := room
		unwatch()
		await ask(HTTPClient.METHOD_POST, "/v1/rooms/%s/leave" % code)
		sync() # a lost match changes the profile


# ---- the live match: server-sent events ----

func watch(code: String) -> void:
	unwatch()
	room = code


func unwatch() -> void:
	if room:
		Push.tapped() # a notice about the room that is over now
	room = ""
	cut = false
	_http.close()
	_step = 0
	_retry_at = 0


## A phone keeps the connection of an app in the background open, so the server
## would think that the player is still looking.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_away = true
		_http.close()
		_step = 0
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_away = false
		_retry_at = 0


func _process(_dt: float) -> void:
	if not room or _away:
		return
	if _step == 0:
		if Time.get_ticks_msec() >= _retry_at:
			_connect()
		return
	if Time.get_ticks_msec() - _heard > SILENCE_MS:
		_again()
		return
	_http.poll()
	var status := _http.get_status()
	match _step:
		1:
			if status == HTTPClient.STATUS_CONNECTED:
				var path := "/v1/rooms/%s/stream" % room
				_step = 2 if _http.request(HTTPClient.METHOD_GET, path, ["Authorization: Bearer " + token]) == OK else _again()
			elif status != HTTPClient.STATUS_CONNECTING and status != HTTPClient.STATUS_RESOLVING:
				_again()
		2:
			if status == HTTPClient.STATUS_BODY or status == HTTPClient.STATUS_CONNECTED:
				if _http.get_response_code() in [401, 403, 404]:
					unwatch()
					room_closed.emit()
				elif _http.get_response_code() != 200:
					_again()
				else:
					_step = 3
			elif status != HTTPClient.STATUS_REQUESTING:
				_again()
		3:
			if status == HTTPClient.STATUS_BODY:
				var chunk := _http.read_response_body_chunk()
				if chunk.size():
					_heard = Time.get_ticks_msec()
					_set_cut(false)
				while chunk.size():
					_buf.append_array(chunk)
					chunk = _http.read_response_body_chunk()
				_read()
			else:
				_again()


func _connect() -> void:
	var tls := url.begins_with("https://")
	var host := url.get_slice("://", 1).get_slice("/", 0)
	var port := int(host.get_slice(":", 1)) if ":" in host else -1
	_buf.clear()
	_step = 1
	_heard = Time.get_ticks_msec()
	if _http.connect_to_host(host.get_slice(":", 0), port, TLSOptions.client() if tls else null) != OK:
		_again()


func _again() -> int:
	_http.close()
	_step = 0
	_retry_at = Time.get_ticks_msec() + 1000
	_set_cut(true)
	return 0


func _set_cut(now: bool) -> void:
	if cut != now:
		cut = now
		cut_off.emit()


## Takes every whole event; the newest state is enough.
func _read() -> void:
	var text := _buf.get_string_from_ascii() # only looks for line ends, so any encoding does
	var end := text.rfind("\n\n")
	if end < 0:
		return
	var events := _buf.slice(0, end).get_string_from_utf8().split("\n\n")
	_buf = _buf.slice(end + 2)
	for i in range(events.size() - 1, -1, -1):
		if events[i].begins_with("data: "):
			var s: Variant = JSON.parse_string(events[i].trim_prefix("data: "))
			if s is Dictionary:
				snapshot.emit(s)
			return
