#Requires AutoHotkey v2.0
#SingleInstance Force
; Shows what the remote's power button sends: a key, a consumer control button
; (usage page 0x0C) or a system control button (usage page 0x01, usage 0x80).
; Logs to power_probe_log.txt next to this file. Close it from the tray icon.

logFile := A_ScriptDir "\power_probe_log.txt"
Note(text) {
    global logFile
    FileAppend(FormatTime(, "HH:mm:ss") "." Format("{:03}", A_MSec) "  " text "`n", logFile, "UTF-8")
    ToolTip(text)
    SetTimer(() => ToolTip(), -2000)
}

Note("Probe started: hold CH+ and CH- together for 1 second, 3 times.")

; Keys with a virtual key code.
ih := InputHook("V L0")
ih.KeyOpt("{All}", "N")
ih.OnKeyDown := (hook, vk, sc) => Note(Format("DOWN {} (vk 0x{:02X}, sc 0x{:03X})", GetKeyName(Format("vk{:x}sc{:x}", vk, sc)), vk, sc))
ih.OnKeyUp := (hook, vk, sc) => Note("UP " GetKeyName(Format("vk{:x}sc{:x}", vk, sc)))
ih.Start()

; HID buttons without a key: consumer control and system control.
RegisterPage(page, usage) {
    size := 8 + A_PtrSize
    device := Buffer(size, 0)
    NumPut("UShort", page, device, 0)
    NumPut("UShort", usage, device, 2)
    NumPut("UInt", 0x100, device, 4)                    ; RIDEV_INPUTSINK
    NumPut("Ptr", A_ScriptHwnd, device, 8)
    return DllCall("RegisterRawInputDevices", "Ptr", device, "UInt", 1, "UInt", size)
}
Note("Consumer control: " (RegisterPage(0x0C, 0x01) ? "listening" : "unavailable"))
Note("System control: " (RegisterPage(0x01, 0x80) ? "listening" : "unavailable"))
OnMessage(0x00FF, OnRawInput)                          ; WM_INPUT

OnRawInput(wParam, lParam, *) {
    headerSize := 8 + 2 * A_PtrSize
    size := 0
    DllCall("GetRawInputData", "Ptr", lParam, "UInt", 0x10000003, "Ptr", 0, "UInt*", &size, "UInt", headerSize)
    data := Buffer(size, 0)
    DllCall("GetRawInputData", "Ptr", lParam, "UInt", 0x10000003, "Ptr", data, "UInt*", &size, "UInt", headerSize)
    if (NumGet(data, 0, "UInt") != 2)                   ; RIM_TYPEHID only
        return
    reportSize := NumGet(data, headerSize, "UInt")
    count := NumGet(data, headerSize + 4, "UInt")
    bytes := ""
    loop Min(reportSize, 8)
        bytes .= Format("{:02X} ", NumGet(data, headerSize + 8 + A_Index - 1, "UChar"))
    ; Which kind of button: the device's usage page and usage.
    info := Buffer(32, 0)
    NumPut("UInt", 32, info, 0)
    infoSize := 32
    DllCall("GetRawInputDeviceInfo", "Ptr", NumGet(data, 8, "Ptr"), "UInt", 0x2000000B, "Ptr", info, "UInt*", &infoSize)
    kind := Format("page 0x{:02X} usage 0x{:02X}", NumGet(info, 20, "UShort"), NumGet(info, 22, "UShort"))
    Note("HID " kind " report (" reportSize " bytes x " count "): " bytes)
}
