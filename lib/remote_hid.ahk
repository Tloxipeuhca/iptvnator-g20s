; Remote buttons that Windows does not turn into keys (e.g. the voice button): they arrive
; as "consumer control" HID reports, read through Raw Input. Reading only: nothing is blocked.

; Calls callback(usage) at each press of a consumer control button
ListenConsumerButtons(callback) {
    device := Buffer(8 + A_PtrSize, 0)
    ; Usage page 0x0C (consumer), usage 1, RIDEV_INPUTSINK: also when another window is active
    NumPut("UShort", 0x0C, "UShort", 0x01, "UInt", 0x100, "Ptr", A_ScriptHwnd, device)
    if !DllCall("RegisterRawInputDevices", "Ptr", device, "UInt", 1, "UInt", device.Size)
        throw Error("Raw input registration failed (" A_LastError ")")
    OnMessage(0x00FF, OnConsumerInput.Bind(callback))        ; WM_INPUT
}

OnConsumerInput(callback, wParam, lParam, *) {
    header := 8 + 2 * A_PtrSize, size := 0
    DllCall("GetRawInputData", "Ptr", lParam, "UInt", 0x10000003, "Ptr", 0, "UInt*", &size, "UInt", header)
    if !size
        return
    data := Buffer(size, 0)
    DllCall("GetRawInputData", "Ptr", lParam, "UInt", 0x10000003, "Ptr", data, "UInt*", &size, "UInt", header)
    if (usage := ConsumerUsage(data, header))
        callback(usage)
}

; Usage code of a button press in a RAWINPUT structure, 0 for anything else or a release.
; Report layout of the G20S Pro: report id, then the 16-bit usage (low byte first).
ConsumerUsage(data, header) {
    if (NumGet(data, 0, "UInt") != 2 || NumGet(data, header, "UInt") < 3)    ; 2 = HID
        return 0
    return NumGet(data, header + 9, "UChar") | (NumGet(data, header + 10, "UChar") << 8)
}
