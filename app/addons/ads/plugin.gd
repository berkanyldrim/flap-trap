@tool
extends EditorPlugin

var _exports: Array[EditorExportPlugin] = [
	preload("res://addons/admob/internal/exporters/android/export_plugin.gd").new(),
	preload("res://addons/admob/internal/exporters/ios/export_plugin.gd").new(),
	Check.new(),
]


func _enter_tree() -> void:
	for e in _exports:
		add_export_plugin(e)


func _exit_tree() -> void:
	for e in _exports:
		remove_export_plugin(e)


class Check extends EditorExportPlugin:
	const TEST := "ca-app-pub-3940256099942544" ## Google's public test publisher

	func _get_name() -> String:
		return "Ads"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid or platform is EditorExportPlatformIOS

	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		var phone := "android" if features.has("android") else "ios"
		var app: String = ProjectSettings.get_setting("admob/general/%s/app_id" % phone)
		for kind in ["interstitial", "rewarded"]:
			if app.get_slice("~", 0) != ProjectSettings.get_setting("ads/%s/%s" % [phone, kind]).get_slice("/", 0):
				push_error("Ads: app_id and %s belong to different accounts (docs/ADS.md)" % kind)
		if app.begins_with(TEST):
			push_warning("Ads: this build shows Google's test ads (docs/ADS.md)")

	# Google Play compares the advertising ID form with this permission; Pirateria was refused once without it.
	func _get_android_manifest_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		return '<uses-permission android:name="com.google.android.gms.permission.AD_ID" />\n'
