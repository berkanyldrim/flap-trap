@tool
extends EditorPlugin

var _exports: Array[EditorExportPlugin] = [Android.new(), Ios.new()]


func _enter_tree() -> void:
	for e in _exports:
		add_export_plugin(e)


func _exit_tree() -> void:
	for e in _exports:
		remove_export_plugin(e)


## android/build is made from Godot's template and not in the repo, so everything goes in at every export.
class Android extends EditorExportPlugin:
	const BUILD := "res://android/build/"
	const CODE := BUILD + "src/main/java/com/berkanyldrim/noobducky"
	const VALUES := BUILD + "res/values/firebase.xml"
	const PICTURES := BUILD + "res/drawable-xxhdpi"
	const FIREBASE := "res://google-services.json" ## from the Firebase console (docs/PUSH.md)

	func _get_name() -> String:
		return "PushAndroid"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		if not features.has("android"):
			return
		for folder in [CODE, PICTURES, VALUES.get_base_dir()]:
			DirAccess.make_dir_recursive_absolute(folder)
		var icon := Image.new()
		icon.load_svg_from_string(FileAccess.get_file_as_string("res://icons/wing.svg"))
		icon.resize(72, 72, Image.INTERPOLATE_LANCZOS)
		var file := FileAccess.open(VALUES, FileAccess.WRITE)
		if not file or icon.save_png(PICTURES + "/notice.png") != OK or DirAccess.copy_absolute("res://addons/push/Push.java", CODE + "/Push.java") != OK:
			push_error("Push: cannot write into the Android build")
			return
		file.store_string(_values())

	## What Google's Gradle plugin would make of the file. Firebase starts itself with these.
	func _values() -> String:
		var out := ""
		if FileAccess.file_exists(FIREBASE):
			var package: String = get_option("package/unique_name")
			var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIREBASE))
			for app: Dictionary in all.client:
				if app.client_info.android_client_info.package_name == package:
					var values := {"google_app_id": app.client_info.mobilesdk_app_id, "google_api_key": app.api_key[0].current_key,
						"gcm_defaultSenderId": all.project_info.project_number, "project_id": all.project_info.project_id}
					for key: String in values:
						out += '<string name="%s" translatable="false">%s</string>\n' % [key, str(values[key]).xml_escape()]
			if not out:
				push_error("Push: google-services.json is not for %s" % package)
		else:
			push_warning("Push: no google-services.json, this build gets no notices (docs/PUSH.md)")
		return '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n%s</resources>\n' % out

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return ["com.google.firebase:firebase-messaging:26.0.3"]

	func _get_android_manifest_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		return '<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />\n'

	# Without auto init the phone is not made known to Google before the player agrees.
	func _get_android_manifest_application_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
		return """<meta-data android:name="com.google.firebase.messaging.default_notification_icon" android:resource="@drawable/notice" />
<meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="match" />
<meta-data android:name="firebase_messaging_auto_init_enabled" android:value="false" />
"""


## The code goes into the dummy.cpp that every Xcode project of Godot carries.
class Ios extends EditorExportPlugin:
	const CPP := "lastKnownFileType = sourcecode.cpp.cpp; path = dummy.cpp;"

	func _get_name() -> String:
		return "PushIos"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformIOS

	func _export_begin(features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		if features.has("ios"):
			add_apple_embedded_platform_framework("UserNotifications.framework")
			add_apple_embedded_platform_cpp_code(FileAccess.get_file_as_string("res://addons/push/push.mm"))

	# Xcode must read the file as Objective-C++.
	func _end_generate_apple_embedded_project(path: String, _archive: bool) -> void:
		var project := path.get_basename() + ".xcodeproj/project.pbxproj"
		var text := FileAccess.get_file_as_string(project)
		if not text.contains(CPP):
			push_error("Push: dummy.cpp not found in %s" % project)
			return
		var file := FileAccess.open(project, FileAccess.WRITE)
		file.store_string(text.replace(CPP, CPP.replace("cpp.cpp;", "cpp.objcpp;")))
