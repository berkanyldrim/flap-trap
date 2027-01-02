class_name Ads
extends RefCounted
## Google's ads: a full-screen one after every few matches, and videos that the
## player chooses to watch for crumbs. Only phones have the AdMob plugin:
## anywhere else, and offline, the game just goes on. Setup: docs/ADS.md.

signal changed ## a video is ready, or could not be had
signal watched ## to its end; the crumbs come from the server

enum { NONE, LOADING, READY, OPEN }

const COUNT := "user://matches.txt" ## matches since the last full-screen ad
const KEEP := 3300 ## seconds; Google drops a loaded ad after an hour
const REQUEST := {"extras": {}, "mediation_extras": {}, "google_request_agent": ""}
const REQUIRED := 2 ## in Google's consent form: an answer is needed, or can be changed

static var _shared: Ads

var video := NONE
var _sdk: Object
var _break: Object ## the full-screen ads
var _videos: Object
var _consent: Object
var _forms: Object
var _units := {}
var _break_id := -1
var _video_id := -1
var _pause := NONE ## the full-screen ad, as `video` is the video
var _break_at := 0
var _video_at := 0
var _started := false
var _earned := false


## One for the whole run.
static func shared() -> Ads:
	if not _shared:
		_shared = Ads.new()
		if Engine.has_singleton("PoingGodotAdMob"):
			var phone := OS.get_name().to_lower()
			_shared.start({"break": ProjectSettings.get_setting("ads/%s/interstitial" % phone), "video": ProjectSettings.get_setting("ads/%s/rewarded" % phone)},
				Engine.get_singleton("PoingGodotAdMob"), Engine.get_singleton("PoingGodotAdMobInterstitialAd"), Engine.get_singleton("PoingGodotAdMobRewardedAd"),
				Engine.get_singleton("PoingGodotAdMobConsentInformation"), Engine.get_singleton("PoingGodotAdMobUserMessagingPlatform"))
	return _shared


func start(units: Dictionary, sdk: Object, breaks: Object, videos: Object, consent: Object, forms: Object) -> void:
	_units = units
	_sdk = sdk
	_break = breaks
	_videos = videos
	_consent = consent
	_forms = forms
	_break_id = _break.create()
	_video_id = _videos.create()
	# The plugin calls from the phone's own thread, so everything is deferred.
	_sdk.on_initialization_complete.connect(func(_status: Dictionary) -> void: _load_break(), CONNECT_DEFERRED)
	_break.on_interstitial_ad_loaded.connect(func(_id: int) -> void:
		_pause = READY
		_break_at = now(), CONNECT_DEFERRED)
	_break.on_interstitial_ad_failed_to_load.connect(func(_id: int, _error: Dictionary) -> void: _pause = NONE, CONNECT_DEFERRED)
	_break.on_interstitial_ad_dismissed_full_screen_content.connect(func(_id: int) -> void: _break_done(), CONNECT_DEFERRED)
	_break.on_interstitial_ad_failed_to_show_full_screen_content.connect(func(_id: int, _error: Dictionary) -> void: _break_done(), CONNECT_DEFERRED)
	_videos.on_rewarded_ad_loaded.connect(func(_id: int) -> void:
		_video_at = now()
		_video_is(READY), CONNECT_DEFERRED)
	_videos.on_rewarded_ad_failed_to_load.connect(func(_id: int, _error: Dictionary) -> void: _video_is(NONE), CONNECT_DEFERRED)
	_videos.on_rewarded_ad_user_earned_reward.connect(func(_id: int, _item: Dictionary) -> void:
		_earned = true
		if video != OPEN: # it closed first
			_video_done(), CONNECT_DEFERRED)
	_videos.on_rewarded_ad_dismissed_full_screen_content.connect(func(_id: int) -> void: _video_done(), CONNECT_DEFERRED)
	_videos.on_rewarded_ad_failed_to_show_full_screen_content.connect(func(_id: int, _error: Dictionary) -> void: _video_done(), CONNECT_DEFERRED)
	# Google's consent form comes first where the law asks for it. Without a form set up in AdMob the update fails and the ads load anyway.
	_consent.on_consent_info_updated_success.connect(func() -> void:
		if _asks():
			_forms.load_consent_form()
		else:
			_begin(), CONNECT_DEFERRED)
	_consent.on_consent_info_updated_failure.connect(func(_error: Dictionary) -> void: _begin(), CONNECT_DEFERRED)
	_forms.on_consent_form_load_success_listener.connect(func(id: int) -> void: _forms.show(id), CONNECT_DEFERRED)
	_forms.on_consent_form_dismissed.connect(func(_id: int, _error: Dictionary) -> void: _begin(), CONNECT_DEFERRED)
	_consent.update({})


## Before the game ends: the plugin outlives GDScript, and letting go of a
## function of ours after that crashes the iPhone app.
static func close() -> void:
	if _shared:
		_shared.stop()


func stop() -> void:
	for plugin: Object in [_sdk, _break, _videos, _consent, _forms]:
		for s: Dictionary in plugin.get_signal_list() if plugin else []:
			for c: Dictionary in plugin.get_signal_connection_list(s.name):
				c.signal.disconnect(c.callable)


func now() -> int:
	return int(Time.get_ticks_msec() / 1000.0)


# ---- the full-screen ad ----

## Counts a finished match. True when it is time for an ad and one is ready;
## one that is not ready comes after the next match. every: 0 for none.
func due(every: int) -> bool:
	if not _sdk or every <= 0:
		return false
	var played := int(FileAccess.get_file_as_string(COUNT)) + 1 if FileAccess.file_exists(COUNT) else 1
	_count(played)
	if _pause == READY and now() - _break_at > KEEP:
		_pause = NONE
	if _pause == NONE: # after a failure, such as no network, every match is another try
		_load_break()
	return played >= every and _pause == READY


func show_break() -> void:
	if _pause != READY:
		return
	_count(0)
	_pause = OPEN
	_break.show(_break_id)


func _count(played: int) -> void:
	var f := FileAccess.open(COUNT, FileAccess.WRITE)
	if f:
		f.store_string(str(played))


func _load_break() -> void:
	if _started and _pause == NONE:
		_pause = LOADING
		_break.load(_units["break"], REQUEST, PackedStringArray(), _break_id)


func _break_done() -> void:
	_pause = NONE
	_load_break()


# ---- the video for crumbs ----

## This phone can show ads, and the player has not refused them.
func can_watch() -> bool:
	return _started


## Gets a video ready. Asked only where one is offered.
func load_video() -> void:
	if video == READY and now() - _video_at > KEEP:
		video = NONE
	if _started and video == NONE:
		_video_is(LOADING)
		_videos.load(_units.video, REQUEST, PackedStringArray(), _video_id)


## user: whom Google tells our server to pay.
func watch(user: String) -> void:
	if video != READY:
		return
	_earned = false
	_videos.set_server_side_verification_options(_video_id, {"user_id": user, "custom_data": ""})
	_video_is(OPEN)
	_videos.show(_video_id)


func _video_is(now_is: int) -> void:
	video = now_is
	changed.emit()


func _video_done() -> void:
	if _earned:
		_earned = false
		watched.emit()
	if video == OPEN:
		_video_is(NONE)


# ---- consent ----

## Where the law asks for it, the settings must let the player change the answer.
func has_choices() -> bool:
	return _consent != null and _consent.get_privacy_options_requirement_status() == REQUIRED


func open_choices() -> void:
	_forms.show_privacy_options_form()


func _asks() -> bool:
	return _consent.get_consent_status() == REQUIRED


func _begin() -> void:
	if _started or _asks():
		return
	_started = true
	_sdk.set_request_configuration({"max_ad_content_rating": "T", "tag_for_child_directed_treatment": -1, "tag_for_under_age_of_consent": -1}, PackedStringArray())
	_sdk.initialize()
