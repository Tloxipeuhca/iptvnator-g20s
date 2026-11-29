#Requires AutoHotkey v2.0
#SingleInstance Force
; G20S Pro diagnostic: logs every key received + the active window
; Output file: g20s_log.txt (next to this script)
; Ctrl+Alt+Q to quit

global logFile := A_ScriptDir "\g20s_log.txt"
FileAppend("=== Started " FormatTime(, "yyyy-MM-dd HH:mm:ss") " ===`n", logFile, "UTF-8")

ih := InputHook("V")
ih.KeyOpt("{All}", "N")
ih.OnKeyDown := LogKey
ih.Start()

TrayTip("G20S diagnostic running", "Press the remote buttons. Ctrl+Alt+Q to quit.", "Iconi")

^!q::ExitApp()

LogKey(hook, vk, sc) {
    global logFile
    name := GetKeyName(Format("vk{:x}sc{:x}", vk, sc))
    exe := "?", title := "", cls := ""
    try exe := WinGetProcessName("A")
    try title := WinGetTitle("A")
    try cls := WinGetClass("A")
    line := Format("{} | VK={:02X} SC={:03X} | {} | exe={} | class={} | title={}"
        , FormatTime(, "HH:mm:ss"), vk, sc, name, exe, cls, title)
    FileAppend(line "`n", logFile, "UTF-8")
    ToolTip(line)
    SetTimer(() => ToolTip(), -2500)
}
