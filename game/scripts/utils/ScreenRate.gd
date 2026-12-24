class_name ScreenRate

## Android 15 and newer hold a game at 60 fps unless it asks for more, and a 90 Hz screen can only show 90 or 45: the
## game then ran at 45 however quick it was. So it asks for 90. Not for the screen's highest rate: 90 leaves 11 ms
## per frame, and 120 and 144 Hz screens still show an even 60 or more for it.
## shortcut: slow phones with Android 15 ask for 90 too; ask for 60 there if one shows uneven frames on a 90 Hz screen.
const FPS := 90.0
const ANDROID_15 := 35

static func ask() -> void:
	if not Engine.has_singleton("AndroidRuntime") or JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT < ANDROID_15:
		return
	var runtime := Engine.get_singleton("AndroidRuntime")
	var activity: Object = runtime.getActivity()
	activity.runOnUiThread(runtime.createRunnableFromGodotCallable(func() -> void:
		var window: Object = activity.getWindow()
		var params: Object = window.getAttributes()
		# Godot can call Java methods but not set a field, hence the detour
		JavaClassWrapper.wrap("java.lang.Class").forName("android.view.WindowManager$LayoutParams").getField("preferredRefreshRate").setFloat(params, FPS)
		window.setAttributes(params)))
