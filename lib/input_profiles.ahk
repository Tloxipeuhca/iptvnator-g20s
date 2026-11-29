; Input profiles: input-profiles.json maps triggers (key, combination,
; long press, double press) to commands. This file turns the JSON into AutoHotkey
; hotkeys. It knows no behaviour.

; Commands the script can run
global INPUT_COMMANDS := ["up", "down", "left", "right", "goToList", "goToGuide", "ok",
    "toggleFullscreen", "back", "home", "channelNext", "channelPrevious", "playPause", "channelNumber"]

; Physical key names (KeyboardEvent.code) -> AutoHotkey names.
; Letters and digits by scan code: independent of the keyboard layout (AZERTY, QWERTY).
global INPUT_KEYS := Map(
    "ArrowUp", "Up", "ArrowDown", "Down", "ArrowLeft", "Left", "ArrowRight", "Right",
    "Enter", "Enter", "NumpadEnter", "NumpadEnter", "Escape", "Escape", "Space", "Space",
    "Backspace", "Backspace", "Tab", "Tab", "Home", "Home", "End", "End",
    "PageUp", "PgUp", "PageDown", "PgDn", "Insert", "Insert", "Delete", "Delete",
    "ContextMenu", "AppsKey", "BrowserBack", "Browser_Back", "BrowserHome", "Browser_Home",
    "BrowserSearch", "Browser_Search", "MediaPlayPause", "Media_Play_Pause",
    "MediaTrackNext", "Media_Next", "MediaTrackPrevious", "Media_Prev", "MediaStop", "Media_Stop",
    "F1", "F1", "F2", "F2", "F3", "F3", "F4", "F4", "F5", "F5", "F6", "F6",
    "F7", "F7", "F8", "F8", "F9", "F9", "F10", "F10", "F11", "F11", "F12", "F12",
    "Digit1", "SC002", "Digit2", "SC003", "Digit3", "SC004", "Digit4", "SC005", "Digit5", "SC006",
    "Digit6", "SC007", "Digit7", "SC008", "Digit8", "SC009", "Digit9", "SC00A", "Digit0", "SC00B",
    "KeyQ", "SC010", "KeyW", "SC011", "KeyE", "SC012", "KeyR", "SC013", "KeyT", "SC014",
    "KeyY", "SC015", "KeyU", "SC016", "KeyI", "SC017", "KeyO", "SC018", "KeyP", "SC019",
    "KeyA", "SC01E", "KeyS", "SC01F", "KeyD", "SC020", "KeyF", "SC021", "KeyG", "SC022",
    "KeyH", "SC023", "KeyJ", "SC024", "KeyK", "SC025", "KeyL", "SC026", "KeyZ", "SC02C",
    "KeyX", "SC02D", "KeyC", "SC02E", "KeyV", "SC02F", "KeyB", "SC030", "KeyN", "SC031",
    "KeyM", "SC032")

; Triggers IPTVnator already understands: left untouched, otherwise these characters
; could no longer be typed in the search box.
global INPUT_NATIVE := Map("toggleFullscreen:KeyF", true, "playPause:Space", true, "playPause:KeyK", true)

; Reads the file and returns Map("holdMs", n, "doublePressMs", n, "names", [...], "bindings", Map)
LoadInputProfiles(path) {
    data := JsonParse(FileRead(path, "UTF-8"))
    if !(data is Map) || !data.Has("profiles") || !data.Has("activeProfiles")
        throw Error("'activeProfiles' and 'profiles' are required.")
    timings := data.Has("timings") ? data["timings"] : Map()
    result := Map(
        "holdMs", timings.Has("holdMs") ? timings["holdMs"] : 450,
        "doublePressMs", timings.Has("doublePressMs") ? timings["doublePressMs"] : 350,
        "names", data["activeProfiles"],
        "bindings", Map())
    for name in data["activeProfiles"] {
        if !data["profiles"].Has(name)
            throw Error("Unknown profile in 'activeProfiles': " name)
        for command, triggers in data["profiles"][name] {
            if !IsInputCommand(command)
                throw Error("Profile " name ": unknown command '" command "'")
            for trigger in triggers
                AddTrigger(result["bindings"], command, trigger)
        }
    }
    return result
}

IsInputCommand(command) {
    for known in INPUT_COMMANDS
        if (known == command)
            return true
    return false
}

; Adds a trigger: "ArrowUp", "Ctrl+ArrowLeft", "hold:ArrowDown", "double:Enter", "Digit0-9"
AddTrigger(bindings, command, trigger) {
    gesture := "press", text := trigger
    if RegExMatch(trigger, "^(hold|double):(.+)$", &m)
        gesture := m[1], text := m[2]
    parts := StrSplit(text, "+")
    code := parts.Pop()
    prefix := ""
    for modifier in parts {
        switch modifier, true {
            case "Ctrl":  prefix .= "^"
            case "Shift": prefix .= "+"
            case "Alt":   prefix .= "!"
            default: throw Error("Unknown modifier in '" trigger "'")
        }
    }
    if (code == "Digit0-9") {
        if (command != "channelNumber" || gesture != "press")
            throw Error("'Digit0-9' is reserved for channelNumber")
        loop 10
            AddBinding(bindings, command, trigger, gesture, prefix, INPUT_KEYS["Digit" (A_Index - 1)], A_Index - 1)
        return
    }
    if (command = "channelNumber")
        throw Error("channelNumber expects 'Digit0-9'")
    if !INPUT_KEYS.Has(code)
        throw Error("Unknown key in '" trigger "'")
    if (gesture = "press" && prefix = "" && INPUT_NATIVE.Has(command ":" code))
        return
    AddBinding(bindings, command, trigger, gesture, prefix, INPUT_KEYS[code], "")
}

AddBinding(bindings, command, trigger, gesture, prefix, key, digit) {
    hotkeyName := "$" prefix key
    if !bindings.Has(hotkeyName)
        bindings[hotkeyName] := Map("hotkey", hotkeyName, "key", key, "digit", digit)
    binding := bindings[hotkeyName]
    if (binding.Has(gesture) && binding[gesture] != command)
        throw Error("'" trigger "' triggers both " binding[gesture] " and " command)
    binding[gesture] := command
}
