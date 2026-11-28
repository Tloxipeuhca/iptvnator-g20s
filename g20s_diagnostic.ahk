#Requires AutoHotkey v2.0
#SingleInstance Force
; Diagnostic G20S Pro : enregistre chaque touche reçue + la fenêtre active
; Fichier produit : g20s_log.txt (dans le même dossier que ce script)
; Ctrl+Alt+Q pour quitter

global logFile := A_ScriptDir "\g20s_log.txt"
FileAppend("=== Démarrage " FormatTime(, "yyyy-MM-dd HH:mm:ss") " ===`n", logFile, "UTF-8")

ih := InputHook("V")
ih.KeyOpt("{All}", "N")
ih.OnKeyDown := LogKey
ih.Start()

TrayTip("Diagnostic G20S actif", "Appuie sur les boutons de la télécommande. Ctrl+Alt+Q pour quitter.", "Iconi")

^!q::ExitApp()

LogKey(hook, vk, sc) {
    global logFile
    name := GetKeyName(Format("vk{:x}sc{:x}", vk, sc))
    exe := "?", title := "", cls := ""
    try exe := WinGetProcessName("A")
    try title := WinGetTitle("A")
    try cls := WinGetClass("A")
    line := Format("{} | VK={:02X} SC={:03X} | {} | exe={} | classe={} | titre={}"
        , FormatTime(, "HH:mm:ss"), vk, sc, name, exe, cls, title)
    FileAppend(line "`n", logFile, "UTF-8")
    ToolTip(line)
    SetTimer(() => ToolTip(), -2500)
}
