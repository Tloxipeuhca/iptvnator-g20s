; Input profiles: input-profiles.json maps triggers (key, combination,
; long press, double press) to commands. This file turns the JSON into AutoHotkey
; hotkeys. It knows no behaviour.

; Commands the script can run
global INPUT_COMMANDS := ["up", "down", "left", "right", "goToList", "goToGuide", "ok",
    "toggleFullscreen", "back", "home", "channelNext", "channelPrevious", "playPause", "channelNumber",
    "seekForward", "seekBackward", "voiceSearch"]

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

; Buttons that are not keys, by HID consumer usage code (see lib\remote_hid.ahk)
global INPUT_BUTTONS := Map("VoiceCommand", 0x00CF)

; Triggers IPTVnator already understands: left untouched, otherwise these characters
; could no longer be typed in the search box.
global INPUT_NATIVE := Map("toggleFullscreen:KeyF", true, "playPause:Space", true, "playPause:KeyK", true)

; Reads the file and returns
; Map("holdMs", n, "doublePressMs", n, "seekSeconds", n, "arrowSeconds", [...], "multiPressMs", n,
;     "zapSettleMs", n, "zapGapMs", n, "numberOffset", n, "homeDoubleMs", n,
;     "names", [...], "bindings", Map, "buttons", Map(usage code, command))
LoadInputProfiles(path) {
    data := JsonParse(FileRead(path, "UTF-8"))
    if !(data is Map) || !data.Has("profiles") || !data.Has("activeProfiles")
        throw Error("'activeProfiles' and 'profiles' are required.")
    timings := data.Has("timings") ? data["timings"] : Map()
    seekSeconds := data.Has("seekSeconds") ? data["seekSeconds"] : 60
    if !IsJumpLength(seekSeconds)
        throw Error("'seekSeconds' must be a multiple of 5 between 5 and 600.")
    ; Left / right on the picture: jump length for one, two, three... quick presses
    arrows := data.Has("arrowSeek") ? data["arrowSeek"] : Map()
    arrowSeconds := arrows.Has("seconds") ? arrows["seconds"] : [10, 60, 600]
    multiPressMs := arrows.Has("multiPressMs") ? arrows["multiPressMs"] : 400
    if !(arrowSeconds is Array) || arrowSeconds.Length < 1 || arrowSeconds.Length > 5
        throw Error("'arrowSeek.seconds' must list 1 to 5 durations.")
    for length in arrowSeconds
        if !IsJumpLength(length)
            throw Error("'arrowSeek.seconds' durations must be multiples of 5 between 5 and 600.")
    if !IsInteger(multiPressMs) || multiPressMs < 150 || multiPressMs > 2000
        throw Error("'arrowSeek.multiPressMs' must be between 150 and 2000.")
    ; CH+ / CH-: wait for the presses to end, and leave time between two channel loads
    zap := data.Has("zap") ? data["zap"] : Map()
    zapSettleMs := zap.Has("settleMs") ? zap["settleMs"] : 600
    zapGapMs := zap.Has("minGapMs") ? zap["minGapMs"] : 2000
    if !IsInteger(zapSettleMs) || zapSettleMs < 0 || zapSettleMs > 3000
        throw Error("'zap.settleMs' must be between 0 and 3000.")
    if !IsInteger(zapGapMs) || zapGapMs < 0 || zapGapMs > 10000
        throw Error("'zap.minGapMs' must be between 0 and 10000.")
    ; Typed channel number = position in the list + offset
    numberOffset := data.Has("channelNumberOffset") ? data["channelNumberOffset"] : 0
    if !IsInteger(numberOffset) || Abs(numberOffset) > 1000
        throw Error("'channelNumberOffset' must be a whole number between -1000 and 1000.")
    result := Map(
        "seekSeconds", seekSeconds,
        "numberOffset", numberOffset,
        "zapSettleMs", zapSettleMs,
        "zapGapMs", zapGapMs,
        "arrowSeconds", arrowSeconds,
        "multiPressMs", multiPressMs,
        "holdMs", timings.Has("holdMs") ? timings["holdMs"] : 450,
        "doublePressMs", timings.Has("doublePressMs") ? timings["doublePressMs"] : 350,
        "homeDoubleMs", timings.Has("homeDoubleMs") ? timings["homeDoubleMs"] : 500,
        "names", data["activeProfiles"],
        "bindings", Map(), "buttons", Map())
    for name in data["activeProfiles"] {
        if !data["profiles"].Has(name)
            throw Error("Unknown profile in 'activeProfiles': " name)
        for command, triggers in data["profiles"][name] {
            if !IsInputCommand(command)
                throw Error("Profile " name ": unknown command '" command "'")
            for trigger in triggers {
                if INPUT_BUTTONS.Has(trigger)
                    AddButton(result["buttons"], command, trigger)
                else
                    AddTrigger(result["bindings"], command, trigger)
            }
        }
    }
    return result
}

AddButton(buttons, command, trigger) {
    usage := INPUT_BUTTONS[trigger]
    if (buttons.Has(usage) && buttons[usage] != command)
        throw Error("'" trigger "' triggers both " buttons[usage] " and " command)
    buttons[usage] := command
}

; IPTVnator seeks in steps of 5 seconds
IsJumpLength(value) => IsInteger(value) && value >= 5 && value <= 600 && !Mod(value, 5)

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
