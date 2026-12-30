extends Node
## Browser lifecycle only. Gameplay and save formats remain engine-owned.
signal capture_released
signal storage_unavailable
var _document: JavaScriptObject
var _pointer_callback: JavaScriptObject
var _captured := false

func _ready() -> void:
	if not OS.has_feature("web"): return
	_document = JavaScriptBridge.get_interface("document")
	_pointer_callback = JavaScriptBridge.create_callback(_on_pointer_lock)
	_document.addEventListener("pointerlockchange",_pointer_callback)
	if not OS.is_userfs_persistent(): storage_unavailable.emit()

## Drives the page's loading bar while shaders compile. 1.0 reveals the game.
func report_loading(fraction: float) -> void:
	if not OS.has_feature("web"): return
	var page: JavaScriptObject = JavaScriptBridge.get_interface("saltbound")
	if page != null: page.loading(fraction)

func _on_pointer_lock(_arguments: Array) -> void:
	var captured: bool = _document.pointerLockElement != null
	var released := _captured and not captured
	_captured = captured
	if released: capture_released.emit()

func _exit_tree() -> void:
	if _document != null:
		_document.removeEventListener("pointerlockchange",_pointer_callback)
	_pointer_callback = null
	_document = null
