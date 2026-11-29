; Minimal JSON reader (AutoHotkey has none).
; Objects -> Map, arrays -> Array, true/false -> 1/0, null -> "".

JsonParse(text) {
    pos := 1
    value := JsonValue(text, &pos)
    JsonSkip(text, &pos)
    if (pos <= StrLen(text))
        throw Error(JsonWhere(text, pos, "unexpected trailing text"))
    return value
}

JsonValue(text, &pos) {
    JsonSkip(text, &pos)
    c := SubStr(text, pos, 1)
    if (c = "{") {
        result := Map()
        pos++
        if JsonTake(text, &pos, "}")
            return result
        loop {
            JsonSkip(text, &pos)
            name := JsonString(text, &pos)
            if !JsonTake(text, &pos, ":")
                throw Error(JsonWhere(text, pos, "':' expected"))
            result[name] := JsonValue(text, &pos)
            if JsonTake(text, &pos, "}")
                return result
            if !JsonTake(text, &pos, ",")
                throw Error(JsonWhere(text, pos, "',' or '}' expected"))
        }
    }
    if (c = "[") {
        result := []
        pos++
        if JsonTake(text, &pos, "]")
            return result
        loop {
            result.Push(JsonValue(text, &pos))
            if JsonTake(text, &pos, "]")
                return result
            if !JsonTake(text, &pos, ",")
                throw Error(JsonWhere(text, pos, "',' or ']' expected"))
        }
    }
    if (c == '"')
        return JsonString(text, &pos)
    if RegExMatch(text, "\G-?\d+(\.\d+)?([eE][+-]?\d+)?", &m, pos) {
        pos += m.Len
        return Number(m[0])
    }
    if RegExMatch(text, "\G(true|false|null)", &m, pos) {
        pos += m.Len
        return m[0] == "true" ? 1 : m[0] == "false" ? 0 : ""
    }
    throw Error(JsonWhere(text, pos, "value expected"))
}

JsonString(text, &pos) {
    if !RegExMatch(text, '\G"((?:[^"\\]|\\.)*)"', &m, pos)
        throw Error(JsonWhere(text, pos, "quoted string expected"))
    pos += m.Len
    raw := m[1], result := "", from := 1
    while RegExMatch(raw, "\\(u[0-9a-fA-F]{4}|.)", &e, from) {
        code := e[1]
        if (StrLen(code) = 5) {
            char := Chr(Integer("0x" SubStr(code, 2)))
        } else {
            switch code, true {
                case "n": char := "`n"
                case "r": char := "`r"
                case "t": char := "`t"
                case "b": char := "`b"
                case "f": char := Chr(12)
                default:  char := code
            }
        }
        result .= SubStr(raw, from, e.Pos - from) char
        from := e.Pos + e.Len
    }
    return result SubStr(raw, from)
}

JsonSkip(text, &pos) {
    RegExMatch(text, "\G\s*", &m, pos)
    pos += m.Len
}

; Consumes the expected character if present (after blanks)
JsonTake(text, &pos, char) {
    JsonSkip(text, &pos)
    if (SubStr(text, pos, 1) != char)
        return false
    pos++
    return true
}

JsonWhere(text, pos, message) {
    StrReplace(SubStr(text, 1, pos - 1), "`n", "`n", , &lines)
    return "JSON line " (lines + 1) ": " message
}
