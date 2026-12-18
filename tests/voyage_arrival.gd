extends RefCounted
## Let the actual post-clear timer run; no write to the voyage or combat states.
static func wait_for_dock(game: Node) -> bool:
	for tick in 900:
		if game.voyage_phase == "docked":
			return game.dock_console.is_visible_in_tree() and not game._wave_active()
		await game.get_tree().physics_frame
	return false

static func labels(section: Control) -> PackedStringArray:
	var words := PackedStringArray()
	for label: Label in section.find_children("*", "Label", true, false):
		if label.is_visible_in_tree(): words.append(label.text)
	return words

static func below(words: PackedStringArray, heading: String) -> String:
	var index := words.find(heading)
	return words[index + 1] if index >= 0 and index + 1 < words.size() else ""

## Activate a visible button through the viewport (no pressed.emit or handler shortcuts).
static func press(console: Control, id: String) -> bool:
	var button := console.find_child(id, true, false) as Button
	if not button or not button.is_visible_in_tree() or button.disabled: return false
	button.grab_focus()
	if not button.has_focus(): return false
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER; key.pressed = down
		console.get_viewport().push_input(key, true)
	return true

static func install(console: Control) -> bool:
	if not press(console, "Install") or not console.busy: return false
	for tick in 600:
		await console.get_tree().physics_frame
		if not console.busy: return true
	return false
