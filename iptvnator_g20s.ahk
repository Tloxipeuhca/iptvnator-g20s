#Requires AutoHotkey v2.0
#SingleInstance Force
; Pilotage d'IPTVnator avec la télécommande G20S Pro (Windows 11, AZERTY)
; Changement de chaîne via l'API "Télécommande" intégrée d'IPTVnator
; -> À activer dans IPTVnator : Paramètres > Remote Control (port 8765 par défaut)

; ===================== Réglages =====================
global API_BASE      := "http://localhost:8765/api/remote-control"
global DIGIT_TIMEOUT := 1500   ; ms d'attente après le dernier chiffre avant de zapper
global MAX_DIGITS    := 4
global DOUBLE_OK_MS  := 350     ; deux OK dans ce delai = plein ecran / fenetre

; --- Mode navigation (positions mesurees sur IPTVnator maximise, ecran 4K) ---
; Valeurs dans un repere de 1456 px de large ; converties a la taille reelle de l'ecran.
global LONG_PRESS_MS := 450     ; duree d'un appui long
global NAV_TIMEOUT   := 60000   ; sortie auto du mode navigation apres inactivite (ms)
; Reperes : cat/ch = colonnes de gauche ; prg = bandeau des programmes ; grid = affiches Films/Series ;
; ep = episodes (fiche serie), season = puces de saison, btn = boutons Lire/Bande-annonce ; park = pointeur range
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
; Icones de la barre de gauche (y dans le repere 1456) : separateurs => pas irreguliers
global RAIL_Y := [44, 70, 96, 122, 154, 181, 207, 238, 264, 773]
global RAIL_START := 6     ; icone de depart (TV en direct)
global RAIL_SECTION := Map(5, "films", 6, "live", 7, "series")
global section := "live"   ; section affichee : "live", "films" ou "series"
; Repere de mesure : capture de 1456 x 792 (zone utile) d'un ecran 4K a 150 %.
; Les positions sont converties en pixels CSS puis remises a l'echelle de l'ecran et
; de la fenetre reels ; elements ancres a gauche/haut ou a droite/bas selon le cas.
global REF_W := 1456, REF_H := 792
global REF_PX_PER_UNIT := 3840 / 1456   ; pixels physiques par unite du repere, sur le poste de mesure
global REF_DPI_SCALE   := 1.5           ; mise a l'echelle Windows du poste de mesure (150 %)
; =====================================================

global digitBuffer := ""
global lastOk := 0, okCanDouble := false
global pageKind := ""      ; "player" quand un episode/film joue dans la fiche (le lecteur pousse la liste)
global epY0 := 398         ; position de la 1re rangee d'episodes pour la page affichee
global navMode := ""      ; "", "cat", "ch", "prg"
global navX := 0, navY := 0, railIdx := 6
global navMem := Map()   ; derniere position par colonne (on la retrouve en revenant)
global LOG_FILE := A_ScriptDir "\g20s_script.log"
Log("=== Démarrage du script (AHK " A_AhkVersion ", écran " A_ScreenWidth "x" A_ScreenHeight " à " Round(A_ScreenDPI / 96 * 100) " %) ===")

GroupAdd("IPTV", "ahk_exe IPTVnator.exe")
TrayTip("Script G20S actif", "Ctrl+Alt+S : pause  |  Ctrl+Alt+T : tester l'API", "Iconi Mute")

; --- Outils (actifs partout, même en pause) ---
#SuspendExempt
^!s::Suspend()                        ; pause / reprise (pour taper au clavier dans la recherche)
^!k::KeyHistory()                     ; historique des touches reçues
^!r::Reload()                         ; recharger le script
^!t::TestApi()                        ; vérifier que l'API d'IPTVnator répond
^!n::NavEnter("ch")                   ; entrer dans la liste des chaînes (équivalent appui long Gauche)
^!p::NavEnter("prg")                  ; entrer dans le bandeau des programmes (équivalent appui long Bas)
#SuspendExempt False

#HotIf WinActive("ahk_group IPTV")

; --- Chiffres : saisie d'un numéro de chaîne (rangée du haut AZERTY par scan code) ---
$SC002::AddDigit("1")
$SC003::AddDigit("2")
$SC004::AddDigit("3")
$SC005::AddDigit("4")
$SC006::AddDigit("5")
$SC007::AddDigit("6")
$SC008::AddDigit("7")
$SC009::AddDigit("8")
$SC00A::AddDigit("9")
$SC00B::AddDigit("0")

; OK : valide tout de suite un numéro en cours de saisie, sinon Entrée normale
$Enter::OkPressed()

; --- Programme + / Programme - (PG+/PG- et ⏭/⏮) ---
PgUp::ChannelNext()
PgDn::ChannelPrev()
Media_Next::ChannelNext()
Media_Prev::ChannelPrev()

; --- Navigation & actions de base ---
Browser_Back::NavBack()
Browser_Home::Send("{Escape}")

AppsKey::Send("f")
Media_Play_Pause::Send("{Space}")

; --- Navigation : appui long = entrer dans une zone, fleches = se deplacer ---
; Desactivee en plein ecran : les fleches gardent leur role normal (avance/recul, volume).
#HotIf WinActive("ahk_group IPTV") && !IsFullscreen()
$Left::NavKey("Left")
$Right::NavKey("Right")
$Up::NavKey("Up")
$Down::NavKey("Down")

#HotIf

; ===================== Fonctions =====================

; Dans l'API IPTVnator : "down" = chaîne suivante, "up" = chaîne précédente
ChannelNext() => ApiPost("/channel/down")
ChannelPrev() => ApiPost("/channel/up")

AddDigit(d) {
    global digitBuffer
    Log("Chiffre " d)
    digitBuffer .= d
    ToolTip("Chaîne : " digitBuffer, A_ScreenWidth // 2, A_ScreenHeight // 8)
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
    if ApiPost("/channel/select-number", '{"number":' n '}')
        ToolTip("→ Chaîne " n, A_ScreenWidth // 2, A_ScreenHeight // 8)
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
        ShowError("IPTVnator a répondu " req.Status " : " req.ResponseText)
    } catch as e {
        Log("  -> ERREUR " e.Message)
        ShowError("API injoignable. Active « Remote Control » dans les paramètres d'IPTVnator.`n" e.Message)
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
        MsgBox("HTTP " req.Status "`n`n" req.ResponseText, "Test API IPTVnator")
    } catch as e {
        MsgBox("API injoignable sur " API_BASE "`n`n" e.Message
            . "`n`nActive « Remote Control » dans les paramètres d'IPTVnator.", "Test API IPTVnator", "Icon!")
    }
}

ShowError(msg) {
    ToolTip()
    TrayTip("Télécommande G20S", msg, "Icon!")
}

Log(msg) {
    try FileAppend(FormatTime(, "HH:mm:ss") " " msg "`n", LOG_FILE, "UTF-8")
}

; ===================== Mode navigation =====================
; Ecran : appui long Gauche -> liste des chaines ; appui long Bas -> bandeau des programmes
; Chaines : Haut/Bas = ligne, Gauche = categories, Droite/Retour = ecran, OK = ouvrir la chaine
; Categories : Haut/Bas = ligne, OK = choisir la categorie (on reste ici), Droite = chaines/affiches, Gauche = menu d'icones
; Menu d'icones : Haut/Bas = icone, OK = ouvrir la section (on reste ici), Droite = categories
; Affiches (Films/Series) : fleches = case par case, Gauche en 1re colonne = categories, OK = ouvrir la fiche
; Fiche serie (episodes) : fleches = episode par episode, Haut = saisons puis bouton Lire, OK = lancer (puis sortie),
;   Gauche en 1re colonne = categories, Retour = affiches
; Fiche film (pointeur libre) : fleches = deplacer le pointeur, OK = cliquer, Retour = revenir aux affiches
; Programmes : Gauche/Droite = se deplacer, OK = ouvrir, Haut/Retour = ecran

NavKey(key) {
    global navMode, navX, navY
    if (navMode = "") {
        ; Hors navigation : appui court = touche normale, appui long = entree en navigation
        if !KeyWait(key, "T" LONG_PRESS_MS / 1000) {
            KeyWait(key)
            if (key = "Left")
                return NavEnter(EntryMode())
            if (key = "Down")                    ; bandeau des programmes : TV en direct seulement
                return NavEnter(DetectSection() = "live" ? "prg" : ContentMode())
        }
        return Send("{" key "}")
    }
    NavTouch()
    Log("  [" navMode "] " key)
    switch navMode {
        case "ch":
            switch key {
                case "Up":    NavStep(-1)
                case "Down":  NavStep(1)
                case "Left":  NavEnter("cat")
                case "Right": NavExit("droite")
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
            if (navX < NAV["ptrMinX"]) {             ; sorti a gauche du contenu -> categories
                navX += d                            ; on memorise la derniere position valide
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
                case "Up":    NavExit("haut")
                case "Down":  NavStep(0)      ; reste sur place (re-survole le programme)
            }
    }
}

; --- Conversion repere de mesure -> ecran reel ---
; Geo() : [x, y, largeur, hauteur] de la zone client d'IPTVnator + k = pixels par unite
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
FB(fy) {                       ; valeur mesuree depuis le BAS -> position depuis le haut
    g := Geo()
    return g[4] / g[5] - REF_H + fy
}
FR(fx) {                       ; valeur mesuree depuis la DROITE -> position depuis la gauche
    g := Geo()
    return g[3] / g[5] - REF_W + fx
}
RailY(i) => (i = RAIL_Y.Length ? FB(RAIL_Y[i]) : RAIL_Y[i])   ; Parametres est ancre en bas

NavEnter(mode) {
    global navMode, navX, navY, railIdx
    if (navMode != "")
        navMem[navMode] := [navX, navY, railIdx]      ; memorise la colonne qu'on quitte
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
    Log("Navigation : " mode)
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
                Click(dir > 0 ? "WheelRight" : "WheelLeft")   ; fait defiler le bandeau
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
        ; En bord de liste : on fait defiler sous le pointeur au lieu de bouger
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
    labels := Map("ch", "Chaînes", "cat", "Catégories", "prg", "Programmes", "rail", "Menu", "grid", "Affiches", "ptr", "Pointeur", "ep", "Épisodes")
    CoordMode("ToolTip", "Screen")
    ToolTip("◀ " labels[navMode] " ▶", p[1] + 30, p[2] - 20, 2)
}

NavOk() {
    global section, pageKind, epY0, okCanDouble
    Critical()                                   ; pas d'autre touche traitee pendant le clic
    Log("  [" navMode "] OK")
    p := ToScreen(navX, navY)
    CoordMode("Mouse", "Screen")
    Click(p[1], p[2])
    NavTouch()
    switch navMode {
        case "cat":                              ; categorie choisie : on reste sur les categories,
            pageKind := ""
            target := section = "live" ? "ch" : "grid"  ; Droite ira en haut de la nouvelle liste
            if navMem.Has(target)
                navMem.Delete(target)
            NavMove()
        case "grid":                             ; fiche : episodes pour une serie, pointeur pour un film
            pageKind := "", epY0 := NAV["epY0"]
            target := section = "series" ? "ep" : "ptr"
            if navMem.Has(target)
                navMem.Delete(target)
            Sleep(800), NavEnter(target)
        case "ch":  NavMove()                    ; chaine lancee : on reste dans la liste (Droite/Retour = ecran)
        case "ep":
            if (EpRow() = "season") {                ; saison choisie : nouvelle liste, on y reste
                NavMove()
            } else {                                 ; episode ou bouton Lire -> lecture
                pageKind := "player", epY0 := NAV["epY0Player"]
                if navMem.Has("ep")
                    navMem.Delete("ep")
                okCanDouble := true                  ; OK, OK = lancer + plein ecran
                NavExit("épisode lancé")
            }
        case "rail":                             ; nouvelle section : on reste sur le menu,
            navMem.Clear()                       ; Droite ira dans ses categories
            if RAIL_SECTION.Has(railIdx)
                section := RAIL_SECTION[railIdx]
            NavMove()
    }
}

NavExit(reason := "délai", closePopup := false) {
    global navMode, navX, navY, railIdx
    Log("Navigation : sortie (" reason ")")
    if (navMode != "")
        navMem[navMode] := [navX, navY, railIdx]
    if closePopup
        Send("{Escape}")                         ; ferme un detail de programme ouvert
    navMode := ""
    SetTimer(NavExit, 0)
    ToolTip(, , , 2)
    p := ToScreen(FR(NAV["parkX"]), NAV["parkY"])
    CoordMode("Mouse", "Screen")
    MouseMove(p[1], p[2], 0)
    if (reason = "délai") {                      ; prevenir que les fleches ne naviguent plus
        CoordMode("ToolTip", "Screen")
        ToolTip("Navigation terminée", A_ScreenWidth // 2, A_ScreenHeight // 8, 3)
        SetTimer(() => ToolTip(, , , 3), -2000)
    }
}

NavTouch() => SetTimer(NavExit, -NAV_TIMEOUT)

; Retour : depuis une fiche (pointeur) -> page precedente + grille ; sinon sortie du mode
NavBack() {
    global pageKind
    if IsFullscreen() {                          ; plein ecran : Retour = Echap (quitter le plein ecran)
        if (navMode != "")
            NavExit("plein écran")
        return Send("{Escape}")
    }
    if (navMode = "ptr" || navMode = "ep") {
        pageKind := ""
        Send("!{Left}")                          ; Alt+Gauche = retour dans IPTVnator
        Sleep(600)
        return NavEnter("grid")
    }
    if (navMode != "")
        return NavExit("retour", navMode = "prg")
    Send("{Escape}")
}

; Deplacement case par case dans la grille d'affiches (Films / Series)
NavGrid(dx, dy) {
    global navX, navY
    if dx {
        nx := navX + dx * NAV["gridPitchX"]
        if (nx < NAV["gridX0"] - 1)
            return NavEnter("cat")                ; a gauche de la 1re colonne -> categories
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

; Section affichee, d'apres l'icone allumee dans la barre de gauche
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
    ; on ne change que si une icone se detache nettement des autres
    sorted := scores.Clone()
    lo := 255
    for v in sorted
        lo := Min(lo, v)
    if (bestB - lo > 20)
        section := best
    Log("Section : " section " (bleus " scores[1] "/" scores[2] "/" scores[3] ")")
    return section
}

; ===================== OK : simple / double =====================
; Double OK = bascule plein ecran (touche F). Fonctionne pendant la lecture,
; et juste apres avoir lance une chaine depuis la liste (OK, OK = lancer + plein ecran).
OkPressed() {
    global lastOk, okCanDouble
    if (okCanDouble && A_TickCount - lastOk < DOUBLE_OK_MS) {
        SetTimer(SendPlainEnter, 0)              ; annule l'Entree en attente
        okCanDouble := false
        Log("Double OK -> plein écran")
        if (navMode != "")
            NavExit("plein écran")
        return Send("f")
    }
    lastOk := A_TickCount
    if (digitBuffer != "") {
        okCanDouble := false
        return SubmitNumber()
    }
    if (navMode != "") {
        okCanDouble := (navMode = "ch")          ; lancement d'une chaine (ou d'un episode) -> OK, OK = plein ecran
        return NavOk()
    }
    ; Ecran : on attend un eventuel 2e OK avant d'envoyer Entree
    okCanDouble := true
    SetTimer(SendPlainEnter, -DOUBLE_OK_MS)
}

SendPlainEnter() {
    global okCanDouble
    okCanDouble := false
    Send("{Enter}")
}

; Fiche d'une serie : [boutons Lire...] / puces de saison / grille d'episodes 5 colonnes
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
        if (dy > 0)                                  ; Bas -> puces de saison
            navX := NAV["seasonX"], navY := epY0 - NAV["seasonDY"]
        else if (dx < 0 && navX <= NAV["btnX"])      ; Gauche sur le 1er bouton -> categories
            return NavEnter("cat")
        else if dx                                   ; Gauche/Droite -> bouton voisin
            navX := Max(NAV["btnX"], Min(navX + dx * NAV["btnStep"], NAV["btnX"] + 3 * NAV["btnStep"]))
        return NavMove()
    }
    if (row = "season") {
        if (dy > 0)                                  ; Bas -> 1er episode
            navX := NAV["epX0"], navY := epY0
        else if (dy < 0 && pageKind != "player")     ; Haut -> bouton Lire (absent quand le lecteur est ouvert)
            navX := NAV["btnX"], navY := NAV["btnY"]
        else if (dx < 0 && navX <= NAV["seasonX"])
            return NavEnter("cat")
        else if dx
            navX := Max(NAV["seasonX"], Min(navX + dx * NAV["seasonStep"], NAV["seasonX"] + 15 * NAV["seasonStep"]))
        return NavMove()
    }
    if dx {
        col := Round((navX - NAV["epX0"]) / NAV["epPitchX"]) + dx
        if (col < 0)                                 ; Gauche sur la 1re colonne -> categories
            return NavEnter("cat")
        if (col >= NAV["epCols"])
            return
        navX := NAV["epX0"] + col * NAV["epPitchX"]
        return NavMove()
    }
    ny := navY + dy * NAV["epPitchY"]
    if (ny < epY0 - 20) {                            ; Haut depuis la 1re rangee -> saisons
        navX := NAV["seasonX"], navY := epY0 - NAV["seasonDY"]
        return NavMove()
    }
    if (ny > FB(NAV["epMaxY"])) {                    ; bas de l'ecran -> on fait defiler
        NavMove()
        Click("WheelDown")
        return
    }
    navY := ny
    NavMove()
}

; Mode d'entree selon la page affichee
EntryMode() {
    DetectSection()
    return ContentMode()
}

; Colonne de contenu de la page affichee (sans redetecter la section)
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
    if (prev != epY0 && navMem.Has("ep"))       ; la liste a bouge : on oublie l'ancienne position
        navMem.Delete("ep")
    return m
}
_ContentKind() {
    global pageKind, epY0
    kind := DetectPage()
    if (kind = "detail") {                   ; fiche sans lecteur
        pageKind := "", epY0 := NAV["epY0"]
        return section = "series" ? "ep" : "ptr"
    }
    if (kind = "player" || pageKind = "player") {   ; fiche avec le lecteur ouvert au-dessus
        pageKind := "player", epY0 := NAV["epY0Player"]
        return section = "series" ? "ep" : "ptr"
    }
    return "grid"
}

; Fiche film/serie = image de fond en haut de page ; grille = bande de couleur unie.
; On compare plusieurs points d'une meme ligne : s'ils different nettement, c'est une image.
IsDetailPage() => DetectPage() = "detail"

; Type de page d'apres une ligne de pixels en haut du contenu :
;   image (couleurs variees) = fiche ; uni clair (232840) = grille d'affiches ; uni sombre (161A22) = lecteur ouvert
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
    Log("Page : " kind " (écart " spread ", luminosité " Round(bright) " | " txt ")")
    return kind
}

; Plein ecran = la fenetre d'IPTVnator couvre tout l'ecran (barre des taches comprise)
IsFullscreen() {
    try {
        WinGetPos(&x, &y, &w, &h, "ahk_exe IPTVnator.exe")
        return (w >= A_ScreenWidth && h >= A_ScreenHeight)
    }
    return false
}
