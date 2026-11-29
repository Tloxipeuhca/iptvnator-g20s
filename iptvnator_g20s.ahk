#Requires AutoHotkey v2.0
#SingleInstance Force
; Drives IPTVnator with the G20S Pro remote (Windows 11, AZERTY)
; Channel changes go through IPTVnator's built-in "Remote Control" API
; -> Enable it in IPTVnator: Settings > Remote Control (port 8765 by default)
; Keys are described in input-profiles.json; this script defines the behaviours.

#Include lib\json.ahk
#Include lib\input_profiles.ahk
#Include lib\remote_hid.ahk

; ===================== Settings =====================
global API_BASE      := "http://localhost:8765/api/remote-control"
global DIGIT_TIMEOUT := 1500   ; ms to wait after the last digit before switching channel
global MAX_DIGITS    := 4
global PROFILE_FILE  := A_ScriptDir "\input-profiles.json"
global holdMs        := 450    ; long press duration (overridden by the profiles file)
global doublePressMs := 350    ; maximum gap of a double press (same)
global homeDoubleMs  := 500    ; Home pressed twice within this time = icon menu (same)
global seekSeconds   := 60     ; length of a seek jump, in seconds (same)
global SEEK_STEP     := 5      ; seconds moved by one arrow press in IPTVnator
global SEEK_KEY_MS   := 30     ; pause between two arrow presses of a jump
global arrowSeconds  := [10, 60, 600]  ; picture: jump for 1, 2, 3 quick left/right presses (profiles file)
global multiPressMs  := 400    ; time left to press again before the jump starts (same)
global zapSettleMs   := 600    ; CH+/CH-: pause after the last press before changing channel (same)
global zapGapMs      := 2000   ; minimum time between two channel changes (same)
global numberOffset  := 0      ; typed channel number = position in the list + offset (same)

; --- Navigation mode (positions measured on a maximised IPTVnator, 4K screen) ---
; Values in a 1456 px wide reference frame, converted to the real screen size.
global NAV_TIMEOUT   := 0      ; end navigation mode after this much inactivity (ms), 0 = never
; Keys: cat/ch = left columns; prg = programme strip; grid = movie/series posters;
; ep = episodes (series page), season = season chips, btn = Play/Trailer buttons; park = parked pointer
global NAV := Map(
    "catX", 110,  "catPitch", 18.35, "catMinY", 60,  "catMaxY", 772,
    "chX",  320,  "chPitch",  38.7,  "chMinY",  60,  "chMaxY",  768,
    "prgY", 745,  "prgStep",  45,    "prgMinX", 470, "prgMaxX", 1440,
    "railX", 16,
    "gridX0", 271, "gridPitchX", 93.75, "gridMaxX", 1400,
    "gridY0", 135, "gridPitchY", 169.3, "gridMinY", 100, "gridMaxY", 700,
    "ptrStep", 25, "ptrMinX", 225,
    "epX0", 513, "epPitchX", 161, "epCols", 5,
    "epY0", 398, "epY0Player", 595, "epPitchY", 135, "epMaxY", 760,
    "seasonX", 505, "seasonStep", 40, "seasonDY", 62,
    "btnX", 650, "btnY", 278, "btnStep", 100,
    "parkX", 1440, "parkY", 300)
; Left rail icons (y in the 1456 frame): separators => uneven spacing
global RAIL_Y := [44, 70, 96, 122, 154, 181, 207, 238, 264, 773]
global RAIL_START := 6     ; starting icon (Live TV)
global RAIL_SECTION := Map(5, "films", 6, "live", 7, "series")
global section := "live"   ; section on screen: "live", "films" or "series"
; Measurement frame: 1456 x 792 capture (client area) of a 4K screen at 150 %.
; Positions are converted to CSS pixels, then scaled to the real screen and
; window; elements anchored left/top or right/bottom as appropriate.
global REF_W := 1456, REF_H := 792
global REF_PX_PER_UNIT := 3840 / 1456   ; physical pixels per frame unit, on the measurement PC
global REF_DPI_SCALE   := 1.5           ; Windows scaling of the measurement PC (150 %)
; =====================================================

global digitBuffer := ""
global lastOk := 0, okCanDouble := false
global pendingPress := ""  ; single press waiting for a possible double press
global seekQueue := 0      ; arrow presses still to send: positive = forward, negative = back
global arrowDir := 0, arrowCount := 0  ; quick left/right presses being counted
global onPicture := false  ; true after Home went to the picture: arrows must skip the lists
global lastList := ""      ; column left last, where Home on the picture goes back to
global lastHomeAt := 0, homeCount := 0
global buttonCommands := Map()  ; HID usage code -> command, for buttons that are not keys
global zapDelta := 0, lastZapAt := 0   ; CH+/CH- presses being counted, time of the last change
global pageKind := ""      ; "player" when an episode/movie plays inside its page (the player pushes the list down)
global epY0 := 398         ; position of the first episode row on the current page
global navMode := ""      ; "", "cat", "ch", "prg"
global navX := 0, navY := 0, railIdx := 6
global navMem := Map()   ; last position per column (restored when coming back)
global LOG_FILE := A_ScriptDir "\g20s_script.log"
; "cursor": the script moves the mouse pointer (default). "tvjs": tv.js, loaded in IPTVnator by
; tvjs\launcher.mjs, handles the navigation and the script only adds what tv.js lacks.
global APP_MODE := A_Args.Length && A_Args[1] = "tvjs" ? "tvjs" : "cursor"
; Commands the script handles in tv.js mode; every other key goes to the application
global TV_PIPE := "\\.\pipe\iptvnator-g20s"   ; served by tvjs\launcher.mjs
global heldKeys := Map(), isRepeat := false    ; to tell a held key from a new press
global TV_COMMANDS := Map("up", true, "down", true, "left", true, "right", true, "ok", true,
    "back", true, "home", true, "toggleFullscreen", true, "playPause", true,
    "channelNext", true, "channelPrevious", true, "channelNumber", true,
    "seekForward", true, "seekBackward", true, "voiceSearch", true)
Log("=== Script started (AHK " A_AhkVersion ", screen " A_ScreenWidth "x" A_ScreenHeight " at " Round(A_ScreenDPI / 96 * 100) " %) ===")
Log("Mode: " APP_MODE)

GroupAdd("IPTV", "ahk_exe IPTVnator.exe")
TrayTip("G20S script running (" APP_MODE " mode)", "Ctrl+Alt+S: pause  |  Ctrl+Alt+T: test the API", "Iconi Mute")

; IPTVnator hotkeys read from the profiles file
RegisterInputs()
; Keys must reach IPTVnator's interface, not the video window drawn over it
SetTimer(KeepKeyboardOnPage, 300)
; Control from g20s.ps1: suspend, resume, read the state
OnMessage(DllCall("RegisterWindowMessage", "Str", "iptvnator-g20s.control", "UInt"), OnControl)

; --- Tools (active everywhere, even when suspended) ---
#SuspendExempt
^!s::Suspend()                        ; pause / resume (to type in the search box)
^!k::KeyHistory()                     ; history of received keys
^!r::Reload()                         ; reload the script
^!t::TestApi()                        ; check that IPTVnator's API answers
^!n::NavEnter("ch")                   ; enter the channel list
^!p::NavEnter("prg")                  ; enter the programme strip
#SuspendExempt False

; ===================== Functions =====================

; ===================== External control =====================
; action: 0 = state, 1 = suspend, 2 = resume. Reply: 1 = active, 2 = suspended
OnControl(action, *) {
    if (action = 1 || action = 2) {
        Suspend(action = 1)
        Log(action = 1 ? "Suspended (g20s.ps1)" : "Resumed (g20s.ps1)")
    }
    return A_IsSuspended ? 2 : 1
}

; ===================== Input: trigger -> command =====================
; Creates the hotkeys described by the profiles, active when IPTVnator is in the foreground
RegisterInputs() {
    global holdMs, doublePressMs, seekSeconds, arrowSeconds, multiPressMs, zapSettleMs, zapGapMs
    global numberOffset, homeDoubleMs, buttonCommands
    try {
        profiles := LoadInputProfiles(PROFILE_FILE)
        holdMs := profiles["holdMs"], doublePressMs := profiles["doublePressMs"]
        seekSeconds := profiles["seekSeconds"]
        arrowSeconds := profiles["arrowSeconds"], multiPressMs := profiles["multiPressMs"]
        zapSettleMs := profiles["zapSettleMs"], zapGapMs := profiles["zapGapMs"]
        numberOffset := profiles["numberOffset"], homeDoubleMs := profiles["homeDoubleMs"]
        HotIfWinActive("ahk_group IPTV")
        registered := 0
        for hotkeyName, binding in profiles["bindings"] {
            if (APP_MODE = "tvjs" && !(binding := TvBinding(binding)))
                continue
            ; A second Home must get through while the first one is still working
            threads := binding.Has("press") && binding["press"] = "home" ? "T2" : ""
            Hotkey(hotkeyName, InputHandler(binding), threads)
            if (APP_MODE = "tvjs")
                Hotkey(hotkeyName " up", ReleaseHandler(binding["key"]))
            registered++
        }
        HotIfWinActive()
        buttonCommands := profiles["buttons"]
        if buttonCommands.Count
            ListenConsumerButtons(OnButton)
        names := ""
        for name in profiles["names"]
            names .= (A_Index > 1 ? ", " : "") name
        Log("Profiles: " names " (" registered " shortcuts)")
    } catch as e {
        HotIfWinActive()
        Log("PROFILE ERROR: " e.Message)
        MsgBox("Invalid profiles file:`n" PROFILE_FILE "`n`n" e.Message
            . "`n`nFix it, then reload with Ctrl+Alt+R.", "G20S remote", "Icon!")
    }
}

InputHandler(binding) => (*) => HandleInput(binding)
ReleaseHandler(key) => (*) => heldKeys.Has(key) ? heldKeys.Delete(key) : ""

; A button that is not a key: same rules as the hotkeys (IPTVnator in front, not suspended)
OnButton(usage) {
    if (buttonCommands.Has(usage) && !A_IsSuspended && WinActive("ahk_group IPTV")) {
        Log("Button " Format("{:04X}", usage) " -> " buttonCommands[usage])
        ; Run outside the message handler: the command may wait
        SetTimer(RunCommand.Bind(buttonCommands[usage]), -1)
    }
}

; The part of a binding that applies in tv.js mode ("" if none): single presses only, and
; only for the commands tv.js does not already handle from the native key
TvBinding(binding) {
    command := binding.Has("press") ? binding["press"] : ""
    if !TV_COMMANDS.Has(command)
        return ""
    if (command = "back" && binding["key"] != "Browser_Back")    ; Esc and Alt+Left stay native
        return ""
    return Map("hotkey", binding["hotkey"], "key", binding["key"], "digit", binding["digit"], "press", command)
}

; Behaviours in tv.js mode. The embedded video window can keep keys from reaching the
; interface, so they go to the application through the launcher's channel instead.
RunTvCommand(command, digit) {
    Log("  [tvjs] " command)
    switch command, true {
        case "up":               PageKey("ArrowUp")
        case "down":             PageKey("ArrowDown")
        case "left":             PageKey("ArrowLeft")
        case "right":            PageKey("ArrowRight")
        case "ok":               TvOk()
        case "back":             PageKey("F9")                  ; tv.js "Back" in a desktop browser
        case "home":             PageKey("Home", true)          ; Ctrl+Home, see tvjs\desktop.js
        case "toggleFullscreen": PageSend("fullscreen", "f")
        case "playPause":        PageKey("k")                   ; unlike Space, never presses a button
        case "channelNext":      ChannelNext()
        case "channelPrevious":  ChannelPrev()
        case "channelNumber":    AddDigit(digit)
        case "seekForward":      PageKey("F13")                 ; one jump
        case "seekBackward":     PageKey("F14")
    }
}

; OK validates a channel number being typed, otherwise goes to the application
TvOk() {
    if (digitBuffer != "")
        return SubmitNumber()
    PageKey("Enter")
}

; A key press inside the application
PageKey(key, ctrl := false) {
    fallback := (ctrl ? "^" : "") (StrLen(key) > 1 ? "{" StrReplace(key, "Arrow") "}" : key)
    PageSend("key " key " " (ctrl ? 1 : 0) " " (isRepeat ? 1 : 0), fallback)
}

; One line to tvjs\launcher.mjs; the ordinary key is sent if the channel is not available
PageSend(message, fallback) {
    try {
        channel := FileOpen(TV_PIPE, "w", "UTF-8-RAW")
        channel.Write(message "`n")
        channel.Close()
    } catch as e {
        Log("  -> channel unavailable (" e.Message "), key sent instead")
        Send(fallback)
    }
}

; Embedded MPV draws the video in child windows. When one of them takes the keyboard, the
; interface no longer receives any key (Menu, arrows, OK...): give the focus back.
KeepKeyboardOnPage() {
    if !(window := WinActive("ahk_group IPTV"))
        return
    focus := FocusedWindow()
    if (focus && IsVideoWindow(focus)) {
        try {
            ControlFocus(window)
            Log("Keyboard was on the video window: given back to IPTVnator")
        } catch as e {
            Log("  -> ERROR focus " e.Message)
        }
    }
}

; Window holding the keyboard in the foreground application, 0 if unknown
FocusedWindow() {
    info := Buffer(8 + 6 * A_PtrSize + 16, 0)            ; GUITHREADINFO
    NumPut("UInt", info.Size, info)
    return DllCall("GetGUIThreadInfo", "UInt", 0, "Ptr", info) ? NumGet(info, 8 + A_PtrSize, "Ptr") : 0
}

IsVideoWindow(hwnd) {
    try return WinGetClass("ahk_id " hwnd) ~= "^(mpv|IPTVnatorEmbeddedMpvHostWindow)$"
    return false
}

; Class of the active window and of the window holding the keyboard, for the log
FocusInfo() {
    try {
        window := WinExist("A")
        focus := FocusedWindow()
        return "window " WinGetClass(window) ", focus " (focus ? WinGetClass("ahk_id " focus) : "none")
    } catch as e {
        return "focus unknown (" e.Message ")"
    }
}

; Recognises the gesture (press, long press or double press), then runs the mapped command
HandleInput(binding) {
    global isRepeat
    key := binding["key"]
    if (APP_MODE = "tvjs")
        isRepeat := heldKeys.Has(key), heldKeys[key] := true
    if binding.Has("hold") && navMode = "" && !IsFullscreen() {
        if !KeyWait(key, "T" holdMs / 1000) {
            KeyWait(key)
            return RunCommand(binding["hold"])
        }
    }
    command := binding.Has("press") ? binding["press"] : ""
    if (APP_MODE = "cursor" && (command = "left" || command = "right") && (navMode = "" || IsFullscreen()))
        KeyWait(key)                             ; holding the key counts as a single press
    if binding.Has("double")
        return PressOrDouble(binding)
    if binding.Has("press")
        return RunCommand(binding["press"], binding["digit"])
    Send("{Blind}{" key "}")                     ; only a gesture is declared: short press unchanged
}

; Single or double press on one key (e.g. OK then OK = fullscreen)
PressOrDouble(binding) {
    global lastOk, okCanDouble, pendingPress
    if (okCanDouble && A_TickCount - lastOk < doublePressMs) {
        if pendingPress
            SetTimer(pendingPress, 0)            ; cancel the pending single press
        pendingPress := "", okCanDouble := false
        Log("Double press -> " binding["double"])
        return RunCommand(binding["double"])
    }
    lastOk := A_TickCount
    command := binding.Has("press") ? binding["press"] : ""
    if (command = "ok" && (digitBuffer != "" || navMode != "")) {
        ; OK acts at once; a double OK is still possible after starting a channel
        okCanDouble := digitBuffer = "" && navMode = "ch"
        return RunCommand(command)
    }
    ; On the picture: wait for a possible second press before running the single command
    okCanDouble := true
    pendingPress := RunPending.Bind(command)
    SetTimer(pendingPress, -doublePressMs)
}

RunPending(command) {
    global okCanDouble, pendingPress
    okCanDouble := false, pendingPress := ""
    if (command != "")
        RunCommand(command)
}

; ===================== Commands =====================
; Behaviours depend on the command and the column, never on the key used.
RunCommand(command, digit := "") {
    if (APP_MODE = "tvjs")
        return RunTvCommand(command, digit)
    switch command, true {
        case "up":               Direction("Up")
        case "down":             Direction("Down")
        case "left":             Direction("Left")
        case "right":            Direction("Right")
        case "ok":               OkAction()
        case "back":             NavBack()
        case "home":             GoHome()
        case "goToList":         GoToList()
        case "goToGuide":        GoToGuide()
        case "toggleFullscreen": ToggleFullscreen()
        case "channelNext":      ChannelNext()
        case "channelPrevious":  ChannelPrev()
        case "playPause":        Send("{Space}")
        case "channelNumber":    AddDigit(digit)
        case "seekForward":      Seek(1)
        case "seekBackward":     Seek(-1)
        case "voiceSearch":      VoiceSearch()
    }
}

; Left / right on the picture: counts quick presses, then jumps by the matching duration
ArrowSeek(direction) {
    global arrowDir, arrowCount
    if (arrowCount && arrowDir != direction)
        FlushArrows()                            ; the other direction ends the count
    arrowDir := direction
    arrowCount += 1
    if (arrowCount >= arrowSeconds.Length)
        return FlushArrows()                     ; longest jump reached: no need to wait
    SetTimer(FlushArrows, -multiPressMs)
}

FlushArrows() {
    global arrowCount
    SetTimer(FlushArrows, 0)
    if !arrowCount
        return
    length := arrowSeconds[arrowCount]
    arrowCount := 0
    Jump(arrowDir, length)
}

; Previous / Next keys: one fixed jump
Seek(direction) => Jump(direction, seekSeconds)

; Jumps in the video with IPTVnator's own arrow shortcuts, one press per timer tick:
; the script keeps reacting meanwhile, and repeated jumps add up
Jump(direction, seconds) {
    global seekQueue
    Log("Seek " (direction > 0 ? "+" : "-") seconds " s")
    seekQueue += direction * (seconds // SEEK_STEP)
    SetTimer(SeekStep, SEEK_KEY_MS)
}

SeekStep() {
    global seekQueue
    if (seekQueue = 0 || !WinActive("ahk_group IPTV")) {
        seekQueue := 0                           ; never send arrows to another application
        return SetTimer(SeekStep, 0)
    }
    ; Ctrl+arrow reaches the player even when a list (or tv.js) would keep a plain arrow
    Send(seekQueue > 0 ? "^{Right}" : "^{Left}")
    seekQueue += seekQueue > 0 ? -1 : 1
}

; On the picture and in fullscreen: left / right seek, up / down change the volume
Direction(key) {
    if (navMode = "" || IsFullscreen()) {
        if (key = "Left" || key = "Right")
            return ArrowSeek(key = "Right" ? 1 : -1)
        ; After Home, a list may still have the keyboard focus: Ctrl+arrow skips it
        return Send(onPicture ? "^{" key "}" : "{" key "}")
    }
    NavKey(key)
}

; Sends a number being typed at once, otherwise selects the item
OkAction() {
    if (digitBuffer != "")
        return SubmitNumber()
    if (navMode != "")
        return NavOk()
    Send("{Enter}")
}

; From the picture to the channel list, the posters or the episodes
GoToList() {
    if !IsFullscreen()
        NavEnter(EntryMode())
}

; From the picture to the programme strip (outside Live TV: same as GoToList)
GoToGuide() {
    if !IsFullscreen()
        NavEnter(DetectSection() = "live" ? "prg" : ContentMode())
}

; One press: from a list to the picture, from the picture back to the list.
; Two quick presses: the icon menu.
GoHome() {
    global lastHomeAt, homeCount
    double := lastHomeAt && A_TickCount - lastHomeAt < homeDoubleMs
    lastHomeAt := double ? 0 : A_TickCount
    press := ++homeCount
    if IsFullscreen() {
        if (navMode != "")
            NavExit("fullscreen")
        Send("{Escape}")
        Sleep(600)
        if (press != homeCount || IsFullscreen())    ; a newer Home press took over
            return
        return double ? GoRail() : GoList()
    }
    if double
        return GoRail()
    if (navMode = "")
        return GoList()
    GoPicture()
}

; Back to the column left last, on the item that was selected there
GoList() => lastList != "" ? NavEnter(lastList) : GoToList()

GoPicture() {
    global onPicture
    NavExit("home", navMode = "prg")
    onPicture := true
}

; Icon menu, on the icon of the section on screen
GoRail() {
    global railIdx
    current := DetectSection()
    for idx, name in RAIL_SECTION
        if (name = current)
            railIdx := idx, navMem["rail"] := [NAV["railX"], RailY(idx), idx]
    NavEnter("rail")
}

; Opens IPTVnator's search and starts Windows voice typing (it uses the PC's microphone).
; Pressing again stops or restarts the dictation.
VoiceSearch() {
    if (navMode != "")
        NavExit("voice search")
    if IsFullscreen() {
        Send("{Escape}")
        Sleep(600)
    }
    Send("^f")                                   ; IPTVnator: global search
    Sleep(700)
    Send("#h")                                   ; Windows: voice typing
}

ToggleFullscreen() {
    if (navMode != "")
        NavExit("fullscreen")
    Send("f")
}

ChannelNext() => Zap(1)
ChannelPrev() => Zap(-1)

; Loading channels in quick succession makes the player fail ("loading failed"): count the
; presses, then change channel once, and never sooner than zapGapMs after the previous change
Zap(step) {
    global zapDelta
    zapDelta += step
    ToolTip("Channel " (zapDelta > 0 ? "+" : "") zapDelta, A_ScreenWidth // 2, A_ScreenHeight // 8)
    wait := lastZapAt ? Max(zapSettleMs, zapGapMs - (A_TickCount - lastZapAt)) : zapSettleMs
    SetTimer(FlushZap, -Max(wait, 1))
}

FlushZap() {
    global zapDelta, lastZapAt
    delta := zapDelta, zapDelta := 0
    ToolTip()
    if !delta                                    ; back and forth: stay on the channel
        return
    lastZapAt := A_TickCount
    if (Abs(delta) > 1 && (current := CurrentChannel()))
        return ApiPost("/channel/select-number", '{"number":' Max(current + delta, 1) '}')
    ; In IPTVnator's API, "down" = next channel, "up" = previous channel
    ApiPost(delta > 0 ? "/channel/down" : "/channel/up")
}

; Number of the live channel being played, 0 if unknown
CurrentChannel() {
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(500, 500, 1500, 1500)
        req.Open("GET", API_BASE "/status", false)
        req.Send()
        status := JsonParse(req.ResponseText)
        if status.Has("data")
            status := status["data"]
        if (status["isLiveView"] && IsInteger(status["channelNumber"]))
            return status["channelNumber"]
    } catch as e {
        Log("  -> ERROR status " e.Message)
    }
    return 0
}

AddDigit(d) {
    global digitBuffer
    Log("Digit " d)
    digitBuffer .= d
    ToolTip("Channel: " digitBuffer, A_ScreenWidth // 2, A_ScreenHeight // 8)
    if (StrLen(digitBuffer) >= MAX_DIGITS)
        SubmitNumber()
    else
        SetTimer(SubmitNumber, -DIGIT_TIMEOUT)
}

SubmitNumber() {
    global digitBuffer
    SetTimer(SubmitNumber, 0)
    if (digitBuffer = "")
        return
    n := Integer(digitBuffer)
    digitBuffer := ""
    position := n - numberOffset                 ; IPTVnator counts positions in the list from 1
    if (position < 1)
        ToolTip("No channel " n, A_ScreenWidth // 2, A_ScreenHeight // 8)
    else if ApiPost("/channel/select-number", '{"number":' position '}')
        ToolTip("→ Channel " n, A_ScreenWidth // 2, A_ScreenHeight // 8)
    SetTimer(() => ToolTip(), -1500)
}

ApiPost(path, body := "{}") {
    Log("POST " path " " body)
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(500, 500, 1500, 1500)
        req.Open("POST", API_BASE path, false)
        req.SetRequestHeader("Content-Type", "application/json")
        req.Send(body)
        Log("  -> HTTP " req.Status " " req.ResponseText)
        if (req.Status = 200)
            return true
        ShowError("IPTVnator answered " req.Status ": " req.ResponseText)
    } catch as e {
        Log("  -> ERROR " e.Message)
        ShowError("API unreachable. Enable 'Remote Control' in IPTVnator's settings.`n" e.Message)
    }
    return false
}

TestApi() {
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(500, 500, 1500, 1500)
        req.Open("GET", API_BASE "/status", false)
        req.Send()
        Log("GET /status -> HTTP " req.Status " " req.ResponseText)
        MsgBox("HTTP " req.Status "`n`n" req.ResponseText, "IPTVnator API test")
    } catch as e {
        MsgBox("API unreachable at " API_BASE "`n`n" e.Message
            . "`n`nEnable 'Remote Control' in IPTVnator's settings.", "IPTVnator API test", "Icon!")
    }
}

ShowError(msg) {
    ToolTip()
    TrayTip("G20S remote", msg, "Icon!")
}

Log(msg) {
    try FileAppend(FormatTime(, "HH:mm:ss") " " msg "`n", LOG_FILE, "UTF-8")
}

; ===================== Navigation mode =====================
; Picture: goToList -> channel list; goToGuide -> programme strip; Back -> list
; Channels: Up/Down = row, Left/Back = categories, Right = picture, OK = play the channel
; Categories: Up/Down = row, OK = open the category (stay here), Right = channels/posters,
;   Left/Back = icon menu
; Icon menu: Up/Down = icon, OK = open the section (stay here), Right = categories, Back = picture
; Posters (movies/series): arrows = one poster, Left on first column or Back = categories, OK = open
; Series page (episodes): arrows = one episode, Up = seasons then Play button, OK = play (then exit),
;   Left on first column = categories, Back = posters
; Movie page (free pointer): arrows = move the pointer, OK = click, Back = back to the posters
; Programmes: Left/Right = move, OK = open, Up/Back = picture

NavKey(key) {
    global navMode, navX, navY
    NavTouch()
    Log("  [" navMode "] " key)
    switch navMode {
        case "ch":
            switch key {
                case "Up":    NavStep(-1)
                case "Down":  NavStep(1)
                case "Left":  NavEnter("cat")
                case "Right": NavExit("right")
            }
        case "cat":
            switch key {
                case "Up":    NavStep(-1)
                case "Down":  NavStep(1)
                case "Left":  NavEnter("rail")
                case "Right": NavEnter(ContentMode())
            }
        case "grid":
            switch key {
                case "Up":    NavGrid(0, -1)
                case "Down":  NavGrid(0, 1)
                case "Left":  NavGrid(-1, 0)
                case "Right": NavGrid(1, 0)
            }
        case "ep":
            switch key {
                case "Up":    NavEp(0, -1)
                case "Down":  NavEp(0, 1)
                case "Left":  NavEp(-1, 0)
                case "Right": NavEp(1, 0)
            }
        case "ptr":
            d := NAV["ptrStep"]
            switch key {
                case "Up":    navY -= d
                case "Down":  navY += d
                case "Left":  navX -= d
                case "Right": navX += d
            }
            if (navX < NAV["ptrMinX"]) {             ; left of the content -> categories
                navX += d                            ; remember the last valid position
                return NavEnter("cat")
            }
            NavMove()
        case "rail":
            switch key {
                case "Up":    NavStep(-1)
                case "Down":  NavStep(1)
                case "Right": NavEnter("cat")
            }
        case "prg":
            switch key {
                case "Left":  NavStep(-1)
                case "Right": NavStep(1)
                case "Up":    NavExit("up")
                case "Down":  NavStep(0)      ; stay in place (hover the programme again)
            }
    }
}

; --- Measurement frame -> real screen conversion ---
; Geo(): [x, y, width, height] of IPTVnator's client area + k = pixels per unit
Geo() {
    try {
        WinGetClientPos(&cx, &cy, &cw, &ch, "ahk_exe IPTVnator.exe")
    } catch {
        cx := 0, cy := 0, cw := A_ScreenWidth, ch := A_ScreenHeight
    }
    k := REF_PX_PER_UNIT / REF_DPI_SCALE * (A_ScreenDPI / 96)
    return [cx, cy, cw, ch, k]
}
ToScreen(fx, fy) {
    g := Geo()
    return [Round(g[1] + fx * g[5]), Round(g[2] + fy * g[5])]
}
FB(fy) {                       ; value measured from the BOTTOM -> position from the top
    g := Geo()
    return g[4] / g[5] - REF_H + fy
}
FR(fx) {                       ; value measured from the RIGHT -> position from the left
    g := Geo()
    return g[3] / g[5] - REF_W + fx
}
RailY(i) => (i = RAIL_Y.Length ? FB(RAIL_Y[i]) : RAIL_Y[i])   ; Settings is anchored at the bottom

NavEnter(mode) {
    global navMode, navX, navY, railIdx, onPicture
    if (APP_MODE = "tvjs")                            ; the cursor never moves in tv.js mode
        return
    onPicture := false
    if (navMode != "")
        navMem[navMode] := [navX, navY, railIdx]      ; remember the column being left
    navMode := mode
    if navMem.Has(mode) {
        m := navMem[mode]
        navX := m[1], navY := m[2]
        if (mode = "rail")
            railIdx := m[3]
    } else {
        switch mode {
            case "ch":  navX := NAV["chX"],  navY := (NAV["chMinY"] + FB(NAV["chMaxY"])) / 2
            case "cat": navX := NAV["catX"], navY := (NAV["catMinY"] + FB(NAV["catMaxY"])) / 2
            case "prg": navX := (NAV["prgMinX"] + FR(NAV["prgMaxX"])) / 2, navY := FB(NAV["prgY"])
            case "grid": navX := NAV["gridX0"], navY := NAV["gridY0"]
            case "ep":   navX := NAV["epX0"], navY := epY0
            case "ptr":  navX := 900, navY := 300
            case "rail":
                railIdx := RAIL_START
                navX := NAV["railX"], navY := RailY(railIdx)
        }
    }
    NavMove()
    NavTouch()
    Log("Navigation: " mode)
}

NavStep(dir) {
    global navX, navY, railIdx
    switch navMode {
        case "ch":  NavStepV(dir, "ch")
        case "cat": NavStepV(dir, "cat")
        case "rail":
            railIdx := Max(1, Min(RAIL_Y.Length, railIdx + dir))
            navY := RailY(railIdx)
            NavMove()
        case "prg":
            nx := navX + dir * NAV["prgStep"]
            if (nx < NAV["prgMinX"] || nx > FR(NAV["prgMaxX"])) {
                NavMove()
                Click(dir > 0 ? "WheelRight" : "WheelLeft")   ; scrolls the strip
                return
            }
            navX := nx
            NavMove()
    }
}

NavStepV(dir, p) {
    global navY
    ny := navY + dir * NAV[p "Pitch"]
    if (ny < NAV[p "MinY"] || ny > FB(NAV[p "MaxY"])) {
        ; At the edge of a list: scroll under the pointer instead of moving
        NavMove()
        Click(dir > 0 ? "WheelDown" : "WheelUp")
        return
    }
    navY := ny
    NavMove()
}

NavMove() {
    p := ToScreen(navX, navY)
    CoordMode("Mouse", "Screen")
    MouseMove(p[1], p[2], 0)
    labels := Map("ch", "Channels", "cat", "Categories", "prg", "Programmes", "rail", "Menu", "grid", "Posters", "ptr", "Pointer", "ep", "Episodes")
    CoordMode("ToolTip", "Screen")
    ToolTip("◀ " labels[navMode] " ▶", p[1] + 30, p[2] - 20, 2)
}

NavOk() {
    global section, pageKind, epY0, okCanDouble
    Critical()                                   ; no other key handled during the click
    Log("  [" navMode "] OK")
    p := ToScreen(navX, navY)
    CoordMode("Mouse", "Screen")
    Click(p[1], p[2])
    NavTouch()
    switch navMode {
        case "cat":                              ; category chosen: stay on the categories
            pageKind := ""
            target := section = "live" ? "ch" : "grid"  ; Right will go to the top of the new list
            if navMem.Has(target)
                navMem.Delete(target)
            NavMove()
        case "grid":                             ; details page: episodes for a series, pointer for a movie
            pageKind := "", epY0 := NAV["epY0"]
            target := section = "series" ? "ep" : "ptr"
            if navMem.Has(target)
                navMem.Delete(target)
            Sleep(800), NavEnter(target)
        case "ch":  NavMove()                    ; channel started: stay in the list (Right = picture)
        case "ep":
            if (EpRow() = "season") {                ; season chosen: new list, stay on it
                NavMove()
            } else {                                 ; episode or Play button -> playback
                pageKind := "player", epY0 := NAV["epY0Player"]
                if navMem.Has("ep")
                    navMem.Delete("ep")
                okCanDouble := true                  ; OK, OK = play + fullscreen
                NavExit("episode started")
            }
        case "rail":                             ; new section: stay on the menu,
            navMem.Clear()                       ; Right will go to its categories
            if RAIL_SECTION.Has(railIdx)
                section := RAIL_SECTION[railIdx]
            NavMove()
    }
}

NavExit(reason := "timeout", closePopup := false) {
    global lastList
    global navMode, navX, navY, railIdx
    Log("Navigation: exit (" reason ")")
    if (navMode != "")
        navMem[navMode] := [navX, navY, railIdx], lastList := navMode
    if closePopup
        Send("{Escape}")                         ; close an open programme detail
    navMode := ""
    SetTimer(NavExit, 0)
    ToolTip(, , , 2)
    p := ToScreen(FR(NAV["parkX"]), NAV["parkY"])
    CoordMode("Mouse", "Screen")
    MouseMove(p[1], p[2], 0)
    if (reason = "timeout") {                      ; tell the user that arrows no longer navigate
        CoordMode("ToolTip", "Screen")
        ToolTip("Navigation ended", A_ScreenWidth // 2, A_ScreenHeight // 8, 3)
        SetTimer(() => ToolTip(, , , 3), -2000)
    }
}

NavTouch() => NAV_TIMEOUT > 0 ? SetTimer(NavExit, -NAV_TIMEOUT) : ""

; Back: go up one level. Page -> posters -> categories -> icon menu -> picture -> list
NavBack() {
    global pageKind
    if IsFullscreen() {                          ; fullscreen: Back = Esc (leave fullscreen)
        if (navMode != "")
            NavExit("fullscreen")
        return Send("{Escape}")
    }
    if (navMode = "ptr" || navMode = "ep") {
        pageKind := ""
        Send("!{Left}")                          ; Alt+Left = back in IPTVnator
        Sleep(600)
        return NavEnter("grid")
    }
    switch navMode {
        case "grid", "ch": NavEnter("cat")
        case "cat":        NavEnter("rail")
        case "rail":       NavExit("back")
        case "prg":        NavExit("back", true)
        default:                                 ; picture: close an open window, then go to the list
            Send("{Escape}")
            Sleep(150)
            GoToList()
    }
}

; One poster at a time in the movie / series grid
NavGrid(dx, dy) {
    global navX, navY
    if dx {
        nx := navX + dx * NAV["gridPitchX"]
        if (nx < NAV["gridX0"] - 1)
            return NavEnter("cat")                ; left of the first column -> categories
        if (nx > FR(NAV["gridMaxX"]))
            return
        navX := nx
        return NavMove()
    }
    ny := navY + dy * NAV["gridPitchY"]
    if (ny < NAV["gridMinY"] || ny > FB(NAV["gridMaxY"])) {
        NavMove()
        Click(dy > 0 ? "WheelDown" : "WheelUp")
        return
    }
    navY := ny
    NavMove()
}

; Section on screen, from the highlighted icon of the left rail
DetectSection() {
    global section
    CoordMode("Pixel", "Screen")
    best := "", bestB := -1, scores := []
    for idx, sec in RAIL_SECTION {
        p := ToScreen(8, RAIL_Y[idx])
        c := PixelGetColor(p[1], p[2])
        b := c & 0xFF
        scores.Push(b)
        if (b > bestB)
            bestB := b, best := sec
    }
    ; change only if one icon clearly stands out
    sorted := scores.Clone()
    lo := 255
    for v in sorted
        lo := Min(lo, v)
    if (bestB - lo > 20)
        section := best
    Log("Section: " section " (blue " scores[1] "/" scores[2] "/" scores[3] ")")
    return section
}

; Series page: [Play buttons...] / season chips / 5-column episode grid
EpRow() {
    if (navY < epY0 - NAV["seasonDY"] - 20)
        return "buttons"
    if (navY < epY0 - 20)
        return "season"
    return "episodes"
}

NavEp(dx, dy) {
    global navX, navY
    row := EpRow()
    if (row = "buttons") {
        if (dy > 0)                                  ; Down -> season chips
            navX := NAV["seasonX"], navY := epY0 - NAV["seasonDY"]
        else if (dx < 0 && navX <= NAV["btnX"])      ; Left on the first button -> categories
            return NavEnter("cat")
        else if dx                                   ; Left/Right -> neighbouring button
            navX := Max(NAV["btnX"], Min(navX + dx * NAV["btnStep"], NAV["btnX"] + 3 * NAV["btnStep"]))
        return NavMove()
    }
    if (row = "season") {
        if (dy > 0)                                  ; Down -> first episode
            navX := NAV["epX0"], navY := epY0
        else if (dy < 0 && pageKind != "player")     ; Up -> Play button (absent when the player is open)
            navX := NAV["btnX"], navY := NAV["btnY"]
        else if (dx < 0 && navX <= NAV["seasonX"])
            return NavEnter("cat")
        else if dx
            navX := Max(NAV["seasonX"], Min(navX + dx * NAV["seasonStep"], NAV["seasonX"] + 15 * NAV["seasonStep"]))
        return NavMove()
    }
    if dx {
        col := Round((navX - NAV["epX0"]) / NAV["epPitchX"]) + dx
        if (col < 0)                                 ; Left on the first column -> categories
            return NavEnter("cat")
        if (col >= NAV["epCols"])
            return
        navX := NAV["epX0"] + col * NAV["epPitchX"]
        return NavMove()
    }
    ny := navY + dy * NAV["epPitchY"]
    if (ny < epY0 - 20) {                            ; Up from the first row -> seasons
        navX := NAV["seasonX"], navY := epY0 - NAV["seasonDY"]
        return NavMove()
    }
    if (ny > FB(NAV["epMaxY"])) {                    ; bottom of the screen -> scroll
        NavMove()
        Click("WheelDown")
        return
    }
    navY := ny
    NavMove()
}

; Column to enter, depending on the page on screen
EntryMode() {
    DetectSection()
    return ContentMode()
}

; Content column of the page on screen (without detecting the section again)
ContentMode() {
    global pageKind, epY0
    if (section = "live")
        return "ch"
    m := _ContentMode()
    return m
}
_ContentMode() {
    global pageKind, epY0
    prev := epY0
    m := _ContentKind()
    if (prev != epY0 && navMem.Has("ep"))       ; the list moved: forget the old position
        navMem.Delete("ep")
    return m
}
_ContentKind() {
    global pageKind, epY0
    kind := DetectPage()
    if (kind = "detail") {                   ; page without player
        pageKind := "", epY0 := NAV["epY0"]
        return section = "series" ? "ep" : "ptr"
    }
    if (kind = "player" || pageKind = "player") {   ; page with the player open above
        pageKind := "player", epY0 := NAV["epY0Player"]
        return section = "series" ? "ep" : "ptr"
    }
    return "grid"
}

; Movie/series page = background artwork at the top; grid = plain colour band.
; Several points of one row are compared: if they differ clearly, it is artwork.
IsDetailPage() => DetectPage() = "detail"

; Page type from a row of pixels at the top of the content:
;   artwork (varied colours) = page; plain light (232840) = posters; plain dark (161A22) = player open
DetectPage() {
    CoordMode("Pixel", "Screen")
    lo := [255, 255, 255], hi := [0, 0, 0], txt := "", sum := 0
    for fx in [760, 860, 960, 1060, 1160, 1260] {
        p := ToScreen(fx, 40)
        c := PixelGetColor(p[1], p[2])
        txt .= Format("{:06X} ", c)
        rgb := [(c >> 16) & 0xFF, (c >> 8) & 0xFF, c & 0xFF]
        sum += rgb[1] + rgb[2] + rgb[3]
        loop 3
            lo[A_Index] := Min(lo[A_Index], rgb[A_Index]), hi[A_Index] := Max(hi[A_Index], rgb[A_Index])
    }
    spread := Max(hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3])
    bright := sum / 6
    kind := spread > 24 ? "detail" : (bright < 110 ? "player" : "grid")
    Log("Page: " kind " (spread " spread ", brightness " Round(bright) " | " txt ")")
    return kind
}

; Fullscreen = IPTVnator's window covers the whole screen (taskbar included)
IsFullscreen() {
    try {
        WinGetPos(&x, &y, &w, &h, "ahk_exe IPTVnator.exe")
        return (w >= A_ScreenWidth && h >= A_ScreenHeight)
    }
    return false
}
