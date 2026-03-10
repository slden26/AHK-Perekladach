#Requires AutoHotkey v2.0
#SingleInstance Force

; ===== НАСТРОЙКИ =====
ServerURL := "http://192.168.25.250:5230/translate"
WinID := 0
AutoStartEnabled := false

; ===== ТРЕЙ МЕНЮ =====
A_TrayMenu.Delete()
A_TrayMenu.Add("Переводчик", (*) => CreateTranslator())
A_TrayMenu.Add()  ; разделитель
A_TrayMenu.Add("Автозагрузка", AutoStart)
if FileExist(A_Startup . "\Переводчик.lnk")
    AutoStartEnabled := true
A_TrayMenu.Add()  ; разделитель
A_TrayMenu.Add("Выход", (*) => ExitApp())
A_TrayMenu.Default := "Переводчик"

; ===== ГОРЯЧАЯ КЛАВИША =====
^!t::{
    global WinID
    
    if WinExist("ahk_id " WinID)
        WinClose("ahk_id " WinID)
    else
        CreateTranslator()
}

; ===== СОЗДАНИЕ ОКНА =====
CreateTranslator() {
    global WinID, InputEdit, OutputEdit, FromCombo, ToCombo, ServerEdit

    TranslatorGui := Gui("+AlwaysOnTop -MaximizeBox -MinimizeBox", "Переводчик")
    TranslatorGui.SetFont("s12 cBlack")	
    TranslatorGui.BackColor := "F0F0F0"
    TranslatorGui.MarginX := 10
    TranslatorGui.MarginY := 10

    ; ===== СЕРВЕР =====
    TranslatorGui.Add("Text", "x10 y10", "Сервер:")
    ServerEdit := TranslatorGui.Add("Edit", "x70 y8 w320 h25 vServerEdit", ServerURL)

    ; ===== текст =====
    TranslatorGui.Add("Text", "x10 y45", "Текст:")
    InputEdit := TranslatorGui.Add("Edit", "x10 y65 w380 h80 Multi")

    ; ===== языки =====
    TranslatorGui.Add("Text", "x10 y155", "С:")
    FromCombo := TranslatorGui.Add("DropDownList", "x35 y153 w80 Choose1", ["Англ","Рус","Укр"])

    TranslatorGui.Add("Text", "x125 y155", "→")

    ToCombo := TranslatorGui.Add("DropDownList", "x145 y153 w80 Choose1", ["Рус","Укр","Англ"])

    ; ===== кнопки =====
    TranslateBtn := TranslatorGui.Add("Button", "x10 y185 w100 h30 +Default", "Перевести")
    TranslateBtn.OnEvent("Click", Translate)

    ClearBtn := TranslatorGui.Add("Button", "x120 y185 w100 h30", "Очистить")
    ClearBtn.OnEvent("Click", ClearText)

    CloseBtn := TranslatorGui.Add("Button", "x290 y185 w100 h30", "Закрыть")
    CloseBtn.OnEvent("Click", (*) => WinClose(TranslatorGui))

    ; ===== перевод =====
    TranslatorGui.Add("Text", "x10 y225", "Перевод:")
    OutputEdit := TranslatorGui.Add("Edit", "x10 y245 w380 h120 ReadOnly Multi BackgroundWhite")

    WinID := TranslatorGui.Show("w400 h380")
}

; ===== ПЕРЕВОД (ИСПРАВЛЕНО) =====
Translate(*) {
    global InputEdit, OutputEdit, FromCombo, ToCombo, ServerURL, ServerEdit

    ; Берем URL из поля
    ServerURL := ServerEdit.Text
    
    text := InputEdit.Text
    if !text {
        OutputEdit.Text := "Введи текст для перевода"
        return
    }

    fromText := FromCombo.Text
    toText := ToCombo.Text
    
    ; 🔧 МАППИНГ: текст → коды языков (ИСПРАВЛЕНО!)
    from := (fromText = "Англ") ? "en" : (fromText = "Рус") ? "ru" : "uk"
    to := (toText = "Рус") ? "ru" : (toText = "Укр") ? "uk" : "en"

    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.Open("POST", ServerURL, false)
        req.SetRequestHeader("Content-Type", "application/json; charset=utf-8")  ; ✅ charset добавлен

        safeText := JSONEscape(text)
        json := '{"q":"' . safeText . '","source":"' . from . '","target":"' . to . '","format":"text"}'

        req.Send(json)

        if (req.Status = 200) {
            response := UTF8Decode(req.ResponseBody)
            if InStr(response,'"translatedText":"') {
                result := StrSplit(response,'"translatedText":"')[2]
                result := StrSplit(result,'"')[1]
                OutputEdit.Text := result
            }
            else
                OutputEdit.Text := "Неожиданный ответ: " . SubStr(response, 1, 100)
        }
        else
            OutputEdit.Text := "HTTP ошибка " . req.Status . " (проверь URL/языки)"
    }
    catch as err {
        OutputEdit.Text := "Ошибка: " . err.Message
    }
}

; ===== ОЧИСТКА =====
ClearText(*) {
    global InputEdit, OutputEdit
    InputEdit.Text := ""
    OutputEdit.Text := ""
    InputEdit.Focus()
}

; ===== ТРЕЙ: АВТОЗАГРУЗКА =====
AutoStart(*) {
    global AutoStartEnabled
    
    AutoStartEnabled := !AutoStartEnabled
    
    if (AutoStartEnabled) {
        FileCreateShortcut(A_ScriptFullPath, A_Startup . "\Переводчик.lnk")
        A_TrayMenu.Check("Автозагрузка")
        ToolTip("Автозагрузка ВКЛ")
    } else {
        FileDelete(A_Startup . "\Переводчик.lnk")
        A_TrayMenu.Uncheck("Автозагрузка")
        ToolTip("Автозагрузка ВЫКЛ")
    }
    SetTimer(() => ToolTip(), -2000)
}

; ===== UTF8 ДЕКОДЕР =====
UTF8Decode(body) {
    stream := ComObject("ADODB.Stream")
    stream.Type := 1
    stream.Open()
    stream.Write(body)
    stream.Position := 0
    stream.Type := 2
    stream.Charset := "utf-8"
    text := stream.ReadText()
    stream.Close()
    return text
}

; ===== ЭКРАНИРОВАНИЕ JSON =====
JSONEscape(str) {
    str := StrReplace(str, "\\", "\\\\")
    str := StrReplace(str, '"', '\\"')
    str := StrReplace(str, "`r", "")
    str := StrReplace(str, "`n", "\\n")
    return str
}
