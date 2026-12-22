#Requires AutoHotkey v2.0
#SingleInstance Force
if FileExist(A_ScriptDir "\favicon.ico") {
    TraySetIcon(A_ScriptDir "\favicon.ico")
} else if A_IsCompiled {
    TraySetIcon(A_ScriptFullPath)
}

; ==========================================
; 提权为管理员权限
; ==========================================
if !A_IsAdmin {
    try {
        Run('*RunAs "' A_AhkPath '" "' A_ScriptFullPath '"')
    } catch {
        MsgBox("请以管理员权限运行脚本管理器！", "权限不足", "IconX")
    }
    ExitApp()
}

; ==========================================
; 编译为 exe 时的兼容设计
; ==========================================
;@Ahk2Exe-SetName AHK 脚本管理器
;@Ahk2Exe-SetDescription AHK脚本统一运行管理工具
;@Ahk2Exe-SetVersion 1.2.0.0
;@Ahk2Exe-SetOrigFilename ScriptManager
;@Ahk2Exe-SetCompanyName 秋风于渭水
;@Ahk2Exe-SetCopyright Copyright © 2026 去年夏天（tjsky）
;@Ahk2Exe-SetLanguage 0X0804

GetSystemAhkPath() {
    if !A_IsCompiled {
        return A_AhkPath
    }
    
    try {
        installDir := RegRead("HKLM\SOFTWARE\AutoHotkey", "InstallDir")
        if FileExist(installDir "\v2\AutoHotkey64.exe") {
            return installDir "\v2\AutoHotkey64.exe"
        }
        if FileExist(installDir "\AutoHotkey64.exe") {
            return installDir "\AutoHotkey64.exe"
        }
    } catch {
    }
    
    if FileExist(A_ProgramFiles "\AutoHotkey\v2\AutoHotkey64.exe") {
        return A_ProgramFiles "\AutoHotkey\v2\AutoHotkey64.exe"
    }
    
    return ""
}

; ==========================================
; 模块一：初始化
; ==========================================
Global SystemAhkPath := GetSystemAhkPath()
Global ScriptDir := A_ScriptDir "\scripts"
Global ConfigFile := A_ScriptDir "\config.ini"
Global BackupDir := A_ScriptDir "\backup"
Global ManagedScripts := []  
Global ProcessGuard := Map() 
Global CurrentLang := "zh" 
Global MainGui := ""
Global LV := ""
Global IL_Status := 0 
Global bRetainScriptsOnExit := false 
Global UpdateRepo := "tjsky/AHKScriptManager"
Global AutoStartRegKey := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
Global AutoStartRegValue := "AHKScriptManager"

Global L := Map()
L["zh"] := Map("Status", "状态", "Name", "名称", "Type", "类型", "HK", "快捷键", "PID", "PID", "Run", "运行", "Stop", "关闭", "Restart", "重启", "Daemon", "自启", "Once", "一次性", "Normal", "常规", "SetHK", "设置快捷键", "Edit", "编辑", "ChangeType", "修改类型", "SubMenu", "触发原生菜单", "DblClick", "触发原生双击", "Reload", "重载", "ExitRetain", "退出管理器 (保留脚本运行)", "ExitAll", "完全退出 (结束所有子脚本)", "CloseAll", "关闭所有", "Close", "关闭", "Scripts", "原脚本菜单", "DblMenu", "原脚本双击", "Manager", "AHK脚本管理器", "LangSwitch", "Switch to English", "MenuHook", "启用菜单穿透", "HookMsg", "该脚本未开启菜单穿透，请通过系统原生托盘图标操作，或在管理器中右键开启菜单穿透。", "RunAsAdmin", "以管理员权限运行", "OpenDir", "脚本目录", "Locate", "定位脚本", "AddExternal", "添加外部脚本...", "RemoveExternal", "移出列表", "SelectScripts", "选择要添加的脚本", "AlreadyManaged", "所选脚本已在管理列表中，或位于 scripts 目录内（会自动扫描）。", "RemoveConfirm", "仅从管理列表移出，不会删除脚本文件。`n若已开启菜单穿透，会同时还原脚本源码。`n`n确定移出 {1} 吗？", "InsideScripts", "scripts 目录内的脚本会自动扫描，无需手动添加，已跳过。", "CheckUpdate", "检查更新", "UpdateTitle", "检查更新", "UpdateFound", "发现新版本 {1}（当前版本 {2}）。`n`n是否打开下载页面？", "UpdateLatest", "当前已是最新版本（{1}）。", "UpdateFail", "检查更新失败：`n{1}", "About", "关于", "AboutTitle", "关于 AHK 脚本管理器", "AboutProduct", "AHK 脚本管理器 (ScriptManager)", "AboutDesc", "统一管理 AutoHotkey 脚本的托盘工具", "Version", "版本", "Copyright", "版权", "Tutorial", "使用说明 (README)", "ReleasePage", "发布页面 (Releases)", "AutoStart", "开机自启", "AutoStartFailed", "设置开机自启失败：`n{1}")
L["en"] := Map("Status", "Status", "Name", "Name", "Type", "Type", "HK", "Hotkey", "PID", "PID", "Run", "Run", "Stop", "Close", "Restart", "Restart", "Daemon", "Daemon", "Once", "One-shot", "Normal", "Normal", "SetHK", "Set Hotkey", "Edit", "Edit", "ChangeType", "Change Type", "SubMenu", "Original Menu", "DblClick", "Native Double Click", "Reload", "Reload", "ExitRetain", "Exit Manager (Retain Scripts)", "ExitAll", "Exit All (Close Scripts)", "CloseAll", "Close All", "Close", "Close", "Scripts", "Original Menus", "DblMenu", "Double Click Menu", "Manager", "AHK Process Manager", "LangSwitch", "切换为中文", "MenuHook", "Enable Menu Hook", "HookMsg", "Menu Hook disabled for this script. Use its native tray icon or enable the hook in the manager.", "RunAsAdmin", "Run as Administrator", "OpenDir", "Scripts Folder", "Locate", "Locate Script", "AddExternal", "Add External Scripts...", "RemoveExternal", "Remove from List", "SelectScripts", "Select Scripts to Add", "AlreadyManaged", "Selected script(s) are already managed, or inside the scripts folder (scanned automatically).", "RemoveConfirm", "This only removes it from the manager list; the script file is NOT deleted.`nIf Menu Hook is enabled, the script source will also be restored.`n`nRemove {1} from the list?", "InsideScripts", "Scripts inside the scripts folder are scanned automatically and were skipped.", "CheckUpdate", "Check for Updates", "UpdateTitle", "Check for Updates", "UpdateFound", "New version {1} is available (current: {2}).`n`nOpen the download page?", "UpdateLatest", "You are running the latest version ({1}).", "UpdateFail", "Failed to check for updates:`n{1}", "About", "About", "AboutTitle", "About AHK Script Manager", "AboutProduct", "AHK Script Manager (ScriptManager)", "AboutDesc", "A tray tool for managing AutoHotkey scripts in one place", "Version", "Version", "Copyright", "Copyright", "Tutorial", "Documentation (README)", "ReleasePage", "Releases", "AutoStart", "Run at Startup", "AutoStartFailed", "Failed to set auto-start:`n{1}")

EnsureConfigEncoding() {
    Global ConfigFile
    defaultText := "[Types]`r`n[External]`r`n[Hotkeys]`r`n[Hooks]`r`n[Admin]`r`n[Settings]`r`nLang=zh`r`nSchema=2`r`n"
    if !FileExist(ConfigFile) {
        out := FileOpen(ConfigFile, "w", "UTF-16")
        out.Write(defaultText)
        out.Close()
        return
    }

    try {
        f := FileOpen(ConfigFile, "r")
        len := f.Length
        if (len == 0) {
            f.Close()
            out := FileOpen(ConfigFile, "w", "UTF-16")
            out.Write(defaultText)
            out.Close()
            return
        }
        buf := Buffer(len + 2, 0)
        ; 解决配置文件的字符编码问题
        n := f.RawRead(buf, len)
        f.Close()
        if (n < 2) {
            return
        }

        if (NumGet(buf, 1, "UChar") == 0) {
            if ((len - n) >= 2) {
                return
            }
            text := StrGet(buf.Ptr, n // 2, "UTF-16")
        } else {
            text := StrGet(buf.Ptr, n, "CP0")
        }

        out := FileOpen(ConfigFile, "w", "UTF-16")
        out.Write(text)
        out.Close()
    } catch {
    }
}

if !DirExist(ScriptDir) {
    DirCreate(ScriptDir)
}

if !DirExist(BackupDir) {
    DirCreate(BackupDir)
}

EnsureConfigEncoding()

CurrentLang := IniRead(ConfigFile, "Settings", "Lang", "zh")

IsDarkMode() {
    try {
        return !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 1)
    } catch {
        return false
    }
}

; ==========================================
; 模块二：核心逻辑
; ==========================================
ReadIniSection(section) {
    result := Map()
    data := IniRead(ConfigFile, section, , "")
    for line in StrSplit(data, "`n", "`r") {
        if (line == "") {
            continue
        }
        pos := InStr(line, "=")
        if (pos) {
            k := SubStr(line, 1, pos - 1)
            v := SubStr(line, pos + 1)
        } else {
            k := line
            v := ""
        }
        if (k != "") {
            result[k] := v
        }
    }
    return result
}

ScanScripts() {
    Global ManagedScripts
    oldScripts := ManagedScripts
    ManagedScripts := []

    KnownTypes := ReadIniSection("Types")
    KnownExternal := ReadIniSection("External")
    LegacyDaemons := ReadIniSection("Daemons")
    KnownHotkeys := ReadIniSection("Hotkeys")
    KnownHooks := ReadIniSection("Hooks")
    KnownAdmins := ReadIniSection("Admin")
    legacySchema := IniRead(ConfigFile, "Settings", "Schema", "1") != "2"

    entries := []

    ; 1. scripts 目录内递归扫描（最多两层）
    Loop Files, ScriptDir "\*.*", "R" {
        ext := StrLower(A_LoopFileExt)
        if (ext != "ahk" && ext != "exe") {
            continue
        }

        relPath := StrReplace(A_LoopFileFullPath, ScriptDir "\", "")
        StrReplace(relPath, "\", "", , &dirDepth)
        if (dirDepth > 2) {
            continue
        }

        entries.Push({Path: A_LoopFileFullPath, FileName: A_LoopFileName, Ext: ext, IsExternal: false, RelPath: relPath})
    }

    ; 2. [External] 中手动添加的外部脚本
    for path, v in KnownExternal {
        if (path == "" || !FileExist(path)) {
            continue
        }
        SplitPath(path, &fileName, , &extRaw)
        ext := StrLower(extRaw)
        if (ext != "ahk" && ext != "exe") {
            continue
        }

        duplicated := false
        for idx, e in entries {
            if (StrLower(e.Path) == StrLower(path)) {
                duplicated := true
                break
            }
        }
        if (!duplicated) {
            entries.Push({Path: path, FileName: fileName, Ext: ext, IsExternal: true, RelPath: ""})
        }
    }

    for idx, e in entries {
        fullPath := e.Path
        fileName := e.FileName
        ext := e.Ext
        isExternal := e.IsExternal
        key := isExternal ? fullPath : fileName

        ; 启动类型，旧版前缀做参考
        type := ""
        if KnownTypes.Has(key) {
            t := KnownTypes[key]
            if (t == "Daemon" || t == "Normal" || t == "Once") {
                type := t
            }
        }
        if (type == "") {
            type := "Normal"
            if (legacySchema && !isExternal) {
                prefix := SubStr(fileName, 1, 1)
                if (prefix == "!") {
                    type := "Once"
                } else if (prefix != "+" && LegacyDaemons.Has(fileName)) {
                    type := "Daemon"
                }
            }
            IniWrite(type, ConfigFile, "Types", key)
            KnownTypes[key] := type
        }

        SplitPath(fileName, , , , &nameNoExt)
        rawName := RegExReplace(nameNoExt, "^[!+]+")
        displayName := rawName
        if (isExternal) {
            SplitPath(fullPath, , &exDir)
            SplitPath(exDir, , , , &dirName)
            if (dirName != "") {
                displayName := rawName " (" dirName ")"
            }
        } else {
            SplitPath(e.RelPath, , &outDir)
            if (outDir != "") {
                if (outDir != rawName && outDir != nameNoExt) {
                    displayName := outDir "\" rawName
                }
            }
        }

        ; 不要注入 exe 文件！
        isHookedPhysically := false
        isHookedConfig := false

        if (ext == "ahk") {
            scriptContent := FileRead(fullPath, "UTF-8")
            isHookedPhysically := InStr(scriptContent, "; === AHKManager Hook Start ===")
            isHookedConfig := KnownHooks.Has(key)

            if (isHookedPhysically != isHookedConfig) {
                if (isHookedPhysically) {
                    IniWrite("1", ConfigFile, "Hooks", key)
                } else {
                    IniDelete(ConfigFile, "Hooks", key)
                }
            }
        }

        currPID := 0
        for oIdx, s in oldScripts {
            if (s.Path == fullPath && s.PID && ProcessExist(s.PID)) {
                currPID := s.PID
                break
            }
        }

        boundHK := ""
        if KnownHotkeys.Has(key) {
            boundHK := KnownHotkeys[key]
        }

        scriptObj := {}
        scriptObj.Name := fileName
        scriptObj.Key := key
        scriptObj.DisplayName := displayName
        scriptObj.Path := fullPath
        scriptObj.Ext := ext
        scriptObj.Type := type
        scriptObj.PID := currPID
        scriptObj.Hotkey := boundHK
        scriptObj.Hooked := isHookedPhysically
        scriptObj.IsAdmin := KnownAdmins.Has(key)
        scriptObj.IsExternal := isExternal

        ManagedScripts.Push(scriptObj)

        if (boundHK != "") {
            RegisterScriptHotkey(scriptObj, boundHK)
        }
    }

    if (legacySchema) {
        IniWrite("2", ConfigFile, "Settings", "Schema")
    }

    UpdateTrayMenu()
}

BackupScript(filePath, content) {
    SplitPath(filePath, &nameOnly)
    Loop Files, BackupDir "\" nameOnly ".*.bak" {
        try {
            bakContent := FileRead(A_LoopFileFullPath, "UTF-8")
            if (bakContent == content) {
                return
            }
        }
    }
    timestamp := FormatTime(, "yyyyMMdd_HHmmss")
    dest := BackupDir "\" nameOnly "." timestamp ".bak"
    try {
        FileAppend(content, dest, "UTF-8")
    }
}

ApplyHook(s, enable) {
    if (s.Ext == "exe") {
        MsgBox("只支持注入AHK脚本，编译后的可执行文件(.exe)不支持自动注入菜单穿透！", "操作限制", "Iconi T2")
        return
    }
    if (s.Hooked == enable) {
        return
    }
    
    c := FileRead(s.Path, "UTF-8")
    
    if (enable) {
        BackupScript(s.Path, c)
        isV2 := RegExMatch(c, "i)#Requires\s+AutoHotkey\s+v2") || InStr(c, "A_TrayMenu")
        hookCode := "`r`n; === AHKManager Hook Start ===`r`n"
        if (isV2) {
            hookCode := hookCode "A_IconHidden := 1`r`nOnMessage(0x5555, __MenuHook)`r`n__MenuHook(w, l, msg, hwnd) {`r`n    if (w == 1) {`r`n        try A_TrayMenu.Show()`r`n    } else if (w == 2) {`r`n        A_IconHidden := 0`r`n        prev := A_DetectHiddenWindows`r`n        DetectHiddenWindows(true)`r`n        try PostMessage(0x404, 0, 0x0203,, `"ahk_id `" A_ScriptHwnd)`r`n        DetectHiddenWindows(prev)`r`n        SetTimer(() => (A_IconHidden := 1), -50)`r`n    }`r`n}`r`n"
        } else {
            hookCode := hookCode "Menu, Tray, NoIcon`r`nOnMessage(0x5555, `"__MenuHook`")`r`n__MenuHook(w, l) {`r`n    if (w == 1) {`r`n        try Menu, Tray, Show`r`n    } else if (w == 2) {`r`n        Menu, Tray, Icon`r`n        prev := A_DetectHiddenWindows`r`n        DetectHiddenWindows, On`r`n        try PostMessage, 0x404, 0, 0x0203,, ahk_id %A_ScriptHwnd%`r`n        DetectHiddenWindows, %prev%`r`n        SetTimer, __AHKMgr_HideIcon, -50`r`n    }`r`n}`r`n__AHKMgr_HideIcon:`r`nMenu, Tray, NoIcon`r`nreturn`r`n"
        }
        hookCode := hookCode "; === AHKManager Hook End ===`r`n"
        
        if RegExMatch(c, "i)(#Requires\s+AutoHotkey[^\r\n]+)", &match) {
            c := StrReplace(c, match[1], "")
            c := match[1] hookCode c
        } else {
            c := hookCode c
        }
        
        IniWrite("1", ConfigFile, "Hooks", s.Key)
    } else {
        c := RegExReplace(c, "s)\r?\n?; === AHKManager Hook Start ===.*?; === AHKManager Hook End ===\r?\n?", "")
        IniDelete(ConfigFile, "Hooks", s.Key)
    }
    
    try {
        FileOpen(s.Path, "w", "UTF-8").Write(c)
        s.Hooked := enable
    } catch as err {
        MsgBox("Hook 状态修改失败: " err.Message)
    }
}

; ==========================================
; exe 和 ahk 混合降权查询
; ==========================================
GetPIDByCommandLine(scriptPath, ext := "ahk") {
    try {
        wmi := ComObjGet("winmgmts:")
        query := "SELECT ProcessId, CommandLine FROM Win32_Process WHERE Name LIKE 'AutoHotkey%'"
        if (ext == "exe") {
            query := "SELECT ProcessId, ExecutablePath FROM Win32_Process"
        }
        
        for proc in wmi.ExecQuery(query) {
            if (ext == "exe") {
                if (proc.ExecutablePath && proc.ExecutablePath == scriptPath) {
                    return proc.ProcessId
                }
            } else {
                if (proc.CommandLine && InStr(proc.CommandLine, scriptPath)) {
                    return proc.ProcessId
                }
            }
        }
    }
    return 0
}

; ==========================================
; 启动尝试接管已有AHK进程
; ==========================================
AdoptOrphanedScripts() {
    Global ManagedScripts, ProcessGuard, ScriptDir
    
    myPID := DllCall("GetCurrentProcessId")
    ghostOrphans := []
    
    try {
        wmi := ComObjGet("winmgmts:")
        query := wmi.ExecQuery("SELECT ProcessId, CommandLine, ExecutablePath FROM Win32_Process")
        
        for proc in query {
            if (proc.ProcessId == myPID) {
                continue
            }
            
            cmd := proc.CommandLine
            exePath := proc.ExecutablePath
            
            if (!cmd && !exePath) {
                continue
            }
            
            matched := false
            for idx, s in ManagedScripts {
                if (s.Ext == "ahk") {
                    if (cmd && InStr(cmd, "AutoHotkey") && InStr(cmd, s.Path)) {
                        s.PID := proc.ProcessId
                        if (s.Type == "Daemon") {
                            ProcessGuard[s.PID] := {Obj: s, Crashes: 0, LastCrash: A_TickCount}
                        }
                        matched := true
                        break
                    }
                } else if (s.Ext == "exe") {
                    if (exePath && exePath == s.Path) {
                        s.PID := proc.ProcessId
                        if (s.Type == "Daemon") {
                            ProcessGuard[s.PID] := {Obj: s, Crashes: 0, LastCrash: A_TickCount}
                        }
                        matched := true
                        break
                    }
                }
            }
            
            if (!matched) {
                isAhkOrphan := (cmd && InStr(cmd, "AutoHotkey") && InStr(cmd, ScriptDir))
                isExeOrphan := (exePath && InStr(exePath, ScriptDir))
                
                if (isAhkOrphan || isExeOrphan) {
                    ghostOrphans.Push({PID: proc.ProcessId, Cmd: cmd, Exe: exePath})
                }
            }
        }
    }
    
    if (ghostOrphans.Length > 0) {
        msg := "发现异常遗留进程 (原文件在硬盘中已丢失或重命名)：`n`n"
        for idx, orphan in ghostOrphans {
            fileName := "未知进程"
            if (orphan.Exe) {
                SplitPath(orphan.Exe, &exeName)
                fileName := exeName
            } else if (orphan.Cmd) {
                if RegExMatch(orphan.Cmd, "([^\\\/\*\?\|\<\>]+\.ahk)", &match) {
                    fileName := match[1]
                }
            }
            msg .= "PID: " orphan.PID " [" fileName "]`n"
        }
        msg .= "`n是否清理它们？`n(倒计时 30 秒，默认选“否”并尝试将其注册到面板)"
        
        result := MsgBox(msg, "发现孤立进程", "YesNo Icon! Default2 T30")
        
        if (result == "Yes") {
            for idx, orphan in ghostOrphans {
                prev := A_DetectHiddenWindows
                DetectHiddenWindows(true)
                try {
                    WinClose("ahk_pid " orphan.PID)
                    WinWaitClose("ahk_pid " orphan.PID, , 3)
                }
                if ProcessExist(orphan.PID) {
                    ProcessClose(orphan.PID)
                }
                DetectHiddenWindows(prev)
            }
        } else {
            for idx, orphan in ghostOrphans {
                dummyName := "孤立进程_" orphan.PID
                if (orphan.Exe) {
                    SplitPath(orphan.Exe, &exeName)
                    dummyName := exeName " (已删除)"
                } else if (orphan.Cmd) {
                    if RegExMatch(orphan.Cmd, "([^\\\/\*\?\|\<\>]+\.ahk)", &match) {
                        dummyName := match[1] " (已删除)"
                    }
                }
                
                dummyObj := {}
                dummyObj.Name := dummyName
                dummyObj.Key := dummyName
                dummyObj.DisplayName := dummyName
                dummyObj.Path := ""
                dummyObj.Ext := ""
                dummyObj.Type := "Normal"
                dummyObj.PID := orphan.PID
                dummyObj.Hotkey := ""
                dummyObj.Hooked := false
                dummyObj.IsAdmin := false
                dummyObj.IsExternal := false

                ManagedScripts.Push(dummyObj)
            }
        }
    }
    UpdateTrayMenu()
}

; ==========================================
; 模块三：运行、守护、菜单穿透
; ==========================================
RunScript(s) {
    if (s.PID && ProcessExist(s.PID)) {
        return
    }
    
    if (s.Ext == "ahk" && SystemAhkPath == "") {
        MsgBox("无法定位系统 AutoHotkey64.exe 的安装路径，强行启动可能失败！", "环境异常", "IconX")
        return
    }
    
    try {
        if (s.IsAdmin) {
            if (s.Ext == "exe") {
                Run("`"" s.Path "`"", , , &pid)
            } else {
                Run("`"" SystemAhkPath "`" `"" s.Path "`"", , , &pid)
            }
            s.PID := pid
        } else {
            success := false
            runTarget := (s.Ext == "exe") ? s.Path : SystemAhkPath
            runArgs := (s.Ext == "exe") ? "" : '"' s.Path '"'
            
            try {
                shell := ComObject("Shell.Application")
                desktop := shell.Windows.FindWindowSW(0, "", 8, ComValue(3, 1), 1)
                desktop.Document.Application.ShellExecute(runTarget, runArgs, "", "open", 1)
                success := true
            } catch {
                try {
                    ComObject("Shell.Application").Windows.Item(ComValue(19, 8)).Document.Application.ShellExecute(runTarget, runArgs, "", "open", 1)
                    success := true
                }
            }
            
            if (!success) {
                if (s.Ext == "exe") {
                    Run("`"" s.Path "`"", , , &pid)
                } else {
                    Run("`"" SystemAhkPath "`" `"" s.Path "`"", , , &pid)
                }
                s.PID := pid
            } else {
                Sleep(500)
                s.PID := GetPIDByCommandLine(s.Path, s.Ext)
            }
        }
        
        if (s.Type == "Daemon" && s.PID) {
            ProcessGuard[s.PID] := {Obj: s, Crashes: 0, LastCrash: A_TickCount}
        }
        UpdateTrayMenu()
    }
}

StopScript(s) {
    if (s.PID && ProcessExist(s.PID)) {
        prev := A_DetectHiddenWindows
        DetectHiddenWindows(true)
        try {
            if (s.Ext == "exe") {
                WinClose("ahk_pid " s.PID)
                WinWaitClose("ahk_pid " s.PID, , 1)
            } else {
                WinClose("ahk_pid " s.PID " ahk_class AutoHotkey")
                WinWaitClose("ahk_pid " s.PID " ahk_class AutoHotkey", , 1)
            }
        }
        if ProcessExist(s.PID) {
            ProcessClose(s.PID)
        }
        DetectHiddenWindows(prev)
        
        if ProcessGuard.Has(s.PID) {
            ProcessGuard.Delete(s.PID)
        }
        s.PID := 0
        UpdateTrayMenu()
    }
}

CloseAllScripts(*) {
    for idx, s in ManagedScripts {
        StopScript(s)
    }
    RefreshList()
}

ShowSubMenu(pid) {
    if !ProcessExist(pid) {
        return
    }
    prev_Detect := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    try {
        PostMessage(0x5555, 1, 0, , "ahk_pid " pid " ahk_class AutoHotkey")
    }
    DetectHiddenWindows(prev_Detect)
}

TriggerDblClick(pid) {
    if !ProcessExist(pid) {
        return
    }
    prev_Detect := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    try {
        PostMessage(0x5555, 2, 0, , "ahk_pid " pid " ahk_class AutoHotkey")
    }
    DetectHiddenWindows(prev_Detect)
}

; ==========================================
; 安全回调包装
; ==========================================
RunAndRefresh(s, *) {
    RunScript(s)
    RefreshList()
}

StopAndRefresh(s, *) {
    StopScript(s)
    RefreshList()
}

RestartAndRefresh(s, *) {
    StopScript(s)
    Sleep(200)
    RunScript(s)
    RefreshList()
}

ShowSubMenuWrapper(pid, *) {
    ShowSubMenu(pid)
}

TriggerDblClickWrapper(pid, *) {
    TriggerDblClick(pid)
}

ShowHookWarning(s, *) {
    T := L[CurrentLang]
    MsgBox(T["HookMsg"], s.Name, "Iconi T2")
}

ToggleHookWrapper(s, *) {
    ApplyHook(s, !s.Hooked)
    if (s.PID && ProcessExist(s.PID)) {
        StopScript(s)
        Sleep(200)
        RunScript(s)
    }
    RefreshList()
}

ToggleAdminWrapper(s, *) {
    s.IsAdmin := !s.IsAdmin
    if (s.IsAdmin) {
        IniWrite("1", ConfigFile, "Admin", s.Key)
    } else {
        IniDelete(ConfigFile, "Admin", s.Key)
    }
    if (s.PID && ProcessExist(s.PID)) {
        StopScript(s)
        Sleep(200)
        RunScript(s)
    }
    RefreshList()
}

ChangeToDaemon(s, *) {
    ChangeScriptType(s, "Daemon")
}

ChangeToNormal(s, *) {
    ChangeScriptType(s, "Normal")
}

ChangeToOnce(s, *) {
    ChangeScriptType(s, "Once")
}

OpenDialogWrapper(s, *) {
    OpenHotkeyDialog(s)
}

EditScriptWrapper(s, *) {
    Run("notepad.exe `"" s.Path "`"")
}

DummyAction(*) {
    return
}

; ==========================================
; 模块四：托盘菜单
; ==========================================
UpdateTrayMenu() {
    T := L[CurrentLang]
    A_TrayMenu.Delete()
    
    scriptsMenu := Menu()
    dblMenu := Menu()
    runMenu := Menu()
    restartMenu := Menu()
    closeMenu := Menu()
    
    runCount := 0
    for idx, s in ManagedScripts {
        active := 0
        if (s.PID && ProcessExist(s.PID)) {
            active := 1
        }
        
        runMenu.Add(s.DisplayName, RunAndRefresh.Bind(s))
        
        if (active) {
            runCount := runCount + 1
            if (s.Hooked) {
                scriptsMenu.Add(s.DisplayName, ShowSubMenuWrapper.Bind(s.PID))
                dblMenu.Add(s.DisplayName, TriggerDblClickWrapper.Bind(s.PID))
            } else {
                scriptsMenu.Add(s.DisplayName, ShowHookWarning.Bind(s))
                dblMenu.Add(s.DisplayName, ShowHookWarning.Bind(s))
            }
            restartMenu.Add(s.DisplayName, RestartAndRefresh.Bind(s))
            closeMenu.Add(s.DisplayName, StopAndRefresh.Bind(s))
        }
    }
    
    if (runCount == 0) {
        scriptsMenu.Add("(" T["Stop"] ")", DummyAction)
        scriptsMenu.Disable("(" T["Stop"] ")")
        dblMenu.Add("(" T["Stop"] ")", DummyAction)
        dblMenu.Disable("(" T["Stop"] ")")
    }

    A_TrayMenu.Add(T["Scripts"], scriptsMenu)
    A_TrayMenu.Add(T["DblMenu"], dblMenu)
    A_TrayMenu.Add(T["Run"], runMenu)
    A_TrayMenu.Add(T["Restart"], restartMenu)
    A_TrayMenu.Add(T["Close"], closeMenu)
    A_TrayMenu.Add(T["CloseAll"], CloseAllScripts)
    A_TrayMenu.Add()
    
    A_TrayMenu.Add(T["OpenDir"], (*) => Run("explorer.exe `"" ScriptDir "`""))
    A_TrayMenu.Add(T["AddExternal"], AddExternalScript)
    A_TrayMenu.Add(T["AutoStart"], ToggleAutoStart)
    if IsAutoStartEnabled() {
        A_TrayMenu.Check(T["AutoStart"])
    }
    
    A_TrayMenu.Add(T["Manager"], ShowGUI)
    A_TrayMenu.Add(T["About"], ShowAbout)
    A_TrayMenu.Add(T["CheckUpdate"], CheckForUpdates)
    A_TrayMenu.Add(T["Reload"], (*) => Reload())
    A_TrayMenu.Add(T["LangSwitch"], SwitchLanguage)
    
    A_TrayMenu.Add(T["ExitRetain"], ExitRetain)
    A_TrayMenu.Add(T["ExitAll"], ExitAll)
    
    A_TrayMenu.Default := T["Manager"]
}

SwitchLanguage(*) {
    Global CurrentLang
    if (CurrentLang == "zh") {
        CurrentLang := "en"
    } else {
        CurrentLang := "zh"
    }
    IniWrite(CurrentLang, ConfigFile, "Settings", "Lang")
    Reload()
}

ExitRetain(*) {
    Global bRetainScriptsOnExit
    bRetainScriptsOnExit := true
    ExitApp()
}

ExitAll(*) {
    Global bRetainScriptsOnExit
    bRetainScriptsOnExit := false
    ExitApp()
}

ExitCleanup(ExitReason, ExitCode) {
    Global bRetainScriptsOnExit
    if (ExitReason == "Reload") {
        return
    }
    if (!bRetainScriptsOnExit) {
        CloseAllScripts()
    }
}
OnExit(ExitCleanup)

; ==========================================
; 模块五：GUI 面板 
; ==========================================
ShowGUI(*) {
    Global MainGui, LV, IL_Status, SystemAhkPath
    if (MainGui) {
        MainGui.Destroy()
    }
    
    T := L[CurrentLang]
    bgc := IsDarkMode() ? "202020" : "FFFFFF"
    tc  := IsDarkMode() ? "FFFFFF" : "000000"
    
    MainGui := Gui("+Resize", T["Manager"])
    MainGui.BackColor := bgc
    MainGui.SetFont("c" tc " s10", "Segoe UI") 
    
    if (!IL_Status && SystemAhkPath != "") {
        IL_Status := IL_Create(2)
        IL_Add(IL_Status, SystemAhkPath, 1)
        IL_Add(IL_Status, SystemAhkPath, 2)
    }
    
    LV := MainGui.Add("ListView", "r15 w700 Background" bgc " c" tc, [T["Status"], T["Name"], T["Type"], T["HK"], T["PID"]])
    if (IL_Status) {
        LV.SetImageList(IL_Status, 1)
    }
    
    LV.ModifyCol(1, 70)   
    LV.ModifyCol(2, 330)  
    LV.ModifyCol(3, 80)   
    LV.ModifyCol(4, 140)  
    LV.ModifyCol(5, 60)   
    
    MainGui.Add("Button", "xm y+8 w140", T["AddExternal"]).OnEvent("Click", AddExternalScript)
    MainGui.Add("Button", "x+10 yp w90", T["About"]).OnEvent("Click", ShowAbout)
    LV.OnEvent("ContextMenu", ShowContextMenu)
    RefreshList()
    MainGui.Show("AutoSize Center")
}

RefreshList() {
    ScanScripts()
    if (!LV) {
        return
    }
    
    T := L[CurrentLang]
    LV.Delete()
    
    for idx, s in ManagedScripts {
        active := 0
        if (s.PID && ProcessExist(s.PID)) {
            active := 1
        }
        
        iconIdx := active ? 1 : 2
        statusStr := active ? T["Run"] : T["Stop"]
        
        displayName := s.DisplayName
        if (s.IsAdmin) {
            displayName := displayName " 🛡️"
        }
        
        hkStr := "-"
        if (s.Hotkey != "") {
            hkStr := s.Hotkey
        }
        
        pidStr := "-"
        if (s.PID) {
            pidStr := s.PID
        }
        
        LV.Add("Icon" iconIdx, statusStr, displayName, T[s.Type], hkStr, pidStr)
    }
}

ShowContextMenu(LV, Item, IsRightClick, X, Y) {
    T := L[CurrentLang]
    if (Item == 0) {
        m := Menu()
        m.Add(T["AddExternal"], AddExternalScript)
        m.Add(T["OpenDir"], (*) => Run("explorer.exe `"" ScriptDir "`""))
        m.Add()
        m.Add(T["About"], ShowAbout)
        m.Show(X, Y)
        return
    }
    
    target := ManagedScripts.Has(Item) ? ManagedScripts[Item] : ""
    if (!IsObject(target)) {
        return
    }
    
    m := Menu()
    active := 0
    if (target.PID && ProcessExist(target.PID)) {
        active := 1
    }
    
    if (active) {
        m.Add(T["Stop"], StopAndRefresh.Bind(target))
        m.Add(T["Restart"], RestartAndRefresh.Bind(target))
        if (target.Hooked) {
            m.Add(T["SubMenu"], ShowSubMenuWrapper.Bind(target.PID))
            m.Add(T["DblClick"], TriggerDblClickWrapper.Bind(target.PID))
        }
    } else {
        m.Add(T["Run"], RunAndRefresh.Bind(target))
    }
    
    m.Add()
    m.Add(T["MenuHook"], ToggleHookWrapper.Bind(target))
    
    if (target.Ext == "exe") {
        m.Disable(T["MenuHook"])
    } else if (target.Hooked) {
        m.Check(T["MenuHook"])
    }
    
    m.Add(T["RunAsAdmin"], ToggleAdminWrapper.Bind(target))
    
    if (target.IsAdmin) {
        m.Check(T["RunAsAdmin"])
    }
    
    m.Add()
    typeM := Menu()
    typeM.Add(T["Daemon"], ChangeToDaemon.Bind(target))
    typeM.Add(T["Normal"], ChangeToNormal.Bind(target))
    typeM.Add(T["Once"], ChangeToOnce.Bind(target))
    m.Add(T["ChangeType"], typeM)
    
    m.Add(T["SetHK"], OpenDialogWrapper.Bind(target))
    
    if (target.Ext == "ahk") {
        m.Add(T["Edit"], EditScriptWrapper.Bind(target))
    }
    
    if (target.Path != "") {
        m.Add(T["Locate"], (*) => Run("explorer.exe /select,`"" target.Path "`""))
    }
    
    if (target.IsExternal) {
        m.Add()
        m.Add(T["RemoveExternal"], RemoveExternalWrapper.Bind(target))
    }
    
    m.Show(X, Y)
}

ChangeScriptType(s, newType) {
    if (s.Type == newType) {
        return
    }
    StopScript(s)
    IniWrite(newType, ConfigFile, "Types", s.Key)
    s.Type := newType
    RefreshList()
}

IsInScriptsDir(path) {
    dirPrefix := StrLower(RTrim(ScriptDir, "\")) "\"
    return SubStr(StrLower(path), 1, StrLen(dirPrefix)) == dirPrefix
}

AddExternalScript(*) {
    T := L[CurrentLang]
    files := FileSelect("M", , T["SelectScripts"], "AutoHotkey 脚本 (*.ahk;*.exe)")
    if (!IsObject(files) || files.Length == 0) {
        return
    }
    
    KnownExternal := ReadIniSection("External")
    added := 0
    skippedInside := 0
    
    for idx, f in files {
        SplitPath(f, , , &extRaw)
        ext := StrLower(extRaw)
        if (ext != "ahk" && ext != "exe") {
            continue
        }
        if (IsInScriptsDir(f)) {
            skippedInside++
            continue
        }
        if (KnownExternal.Has(f)) {
            continue
        }
        IniWrite("1", ConfigFile, "External", f)
        KnownExternal[f] := "1"
        added++
    }
    
    RefreshList()
    if (skippedInside > 0) {
        MsgBox(T["InsideScripts"], T["Manager"], "Iconi")
    } else if (added == 0) {
        MsgBox(T["AlreadyManaged"], T["Manager"], "Iconi")
    }
}

RemoveExternalScript(s) {
    T := L[CurrentLang]
    if (MsgBox(Format(T["RemoveConfirm"], s.DisplayName), T["RemoveExternal"], "YesNo Icon? Default2") != "Yes") {
        return
    }
    if (s.Hooked) {
        ApplyHook(s, false)
    }
    StopScript(s)
    if (s.Hotkey != "") {
        try {
            Hotkey(s.Hotkey, "Off")
        }
    }
    IniDelete(ConfigFile, "External", s.Key)
    IniDelete(ConfigFile, "Types", s.Key)
    IniDelete(ConfigFile, "Hotkeys", s.Key)
    IniDelete(ConfigFile, "Hooks", s.Key)
    IniDelete(ConfigFile, "Admin", s.Key)
    RefreshList()
}

RemoveExternalWrapper(s, *) {
    RemoveExternalScript(s)
}

ExecuteHotkey(s, *) {
    if (s.Type == "Normal") {
        active := 0
        if (s.PID && ProcessExist(s.PID)) {
            active := 1
        }
        
        if (active) {
            StopScript(s)
        } else {
            RunScript(s)
        }
    } else {
        RunScript(s)
    }
    RefreshList()
}

RegisterScriptHotkey(s, hk) {
    try {
        Hotkey(hk, ExecuteHotkey.Bind(s), "On")
    }
}

OpenHotkeyDialog(s) {
    T := L[CurrentLang]
    g := Gui("+ToolWindow +Owner" MainGui.Hwnd, T["SetHK"])
    g.Add("Text",, s.DisplayName)
    hkc := g.Add("Hotkey", "w200", s.Hotkey)
    g.Add("Button", "w90", "OK").OnEvent("Click", (*) => (SaveHK(g, hkc.Value, s)))
    g.Show()
}

SaveHK(g, v, s) {
    if (s.Hotkey != "") {
        try {
            Hotkey(s.Hotkey, "Off")
        }
    }
    if (v == "") {
        IniDelete(ConfigFile, "Hotkeys", s.Key)
    } else {
        IniWrite(v, ConfigFile, "Hotkeys", s.Key)
    }
    g.Destroy()
    RefreshList()
}

; ==========================================
; 模块六：版本、检查更新、关于与自启动
; ==========================================
GetAppVersion() {
    if A_IsCompiled {
        try {
            ver := FileGetVersion(A_ScriptFullPath)
            if (ver != "") {
                return ver
            }
        }
    }
    try {
        src := FileRead(A_ScriptFullPath, "UTF-8")
        if RegExMatch(src, 'm)^;@Ahk2Exe-SetVersion\s+([0-9.]+)', &m) {
            return m[1]
        }
    }
    return "0.0.0.0"
}

CompareVersions(a, b) {
    a := RegExReplace(Trim(a), '^[vV]')
    b := RegExReplace(Trim(b), '^[vV]')
    a := RegExReplace(a, '[^0-9.].*$')
    b := RegExReplace(b, '[^0-9.].*$')
    aParts := StrSplit(a, ".")
    bParts := StrSplit(b, ".")
    Loop 4 {
        av := (A_Index <= aParts.Length && aParts[A_Index] != "") ? Integer(aParts[A_Index]) : 0
        bv := (A_Index <= bParts.Length && bParts[A_Index] != "") ? Integer(bParts[A_Index]) : 0
        if (av > bv) {
            return 1
        }
        if (av < bv) {
            return -1
        }
    }
    return 0
}

CheckForUpdates(*) {
    T := L[CurrentLang]
    cur := GetAppVersion()
    try {
        req := ComObject("WinHttp.WinHttpRequest.5.1")
        req.SetTimeouts(3000, 3000, 5000, 5000)
        req.Open("GET", "https://api.github.com/repos/" UpdateRepo "/releases/latest", false)
        req.SetRequestHeader("User-Agent", "AHKScriptManager/" cur)
        req.SetRequestHeader("Accept", "application/vnd.github+json")
        req.Send()
        if (req.Status != 200) {
            throw Error("HTTP " req.Status)
        }
        body := req.ResponseText
    } catch as err {
        MsgBox(Format(T["UpdateFail"], err.Message), T["UpdateTitle"], "IconX")
        return
    }

    if (!RegExMatch(body, 'i)"tag_name"\s*:\s*"([^"]+)"', &tagMatch)) {
        MsgBox(Format(T["UpdateFail"], "tag_name not found"), T["UpdateTitle"], "IconX")
        return
    }
    latestTag := tagMatch[1]
    url := "https://github.com/" UpdateRepo "/releases/latest"
    if (RegExMatch(body, 'i)"html_url"\s*:\s*"([^"]+)"', &urlMatch)) {
        url := urlMatch[1]
    }

    if (CompareVersions(latestTag, cur) > 0) {
        if (MsgBox(Format(T["UpdateFound"], latestTag, cur), T["UpdateTitle"], "YesNo Iconi") == "Yes") {
            Run(url)
        }
    } else {
        MsgBox(Format(T["UpdateLatest"], cur), T["UpdateTitle"], "Iconi")
    }
}

ShowAbout(*) {
    T := L[CurrentLang]
    dark := IsDarkMode()
    bgc := dark ? "202020" : "FFFFFF"
    tc  := dark ? "FFFFFF" : "000000"
    linkColor := dark ? "6CB6FF" : "0969DA"
    readmeUrl := "https://github.com/" UpdateRepo "#readme"
    releasesUrl := "https://github.com/" UpdateRepo "/releases"

    g := Gui("+ToolWindow -MaximizeBox -MinimizeBox", T["AboutTitle"])
    g.BackColor := bgc
    g.MarginX := 18
    g.MarginY := 14

    g.SetFont("c" tc " s11 Bold", "Segoe UI")
    g.Add("Text", "xm ym w360", T["AboutProduct"])
    g.SetFont("c" tc " s10 norm", "Segoe UI")
    g.Add("Text", "xm y+10 w360", T["AboutDesc"])
    g.Add("Text", "xm y+10 w360", T["Version"] ": v" GetAppVersion())
    g.Add("Text", "xm y+6 w360", "Copyright © 2026 去年夏天（tjsky） · 秋风于渭水")

    g.SetFont("c" linkColor " s10 Underline", "Segoe UI")
    linkReadme := g.Add("Link", "xm y+12 w360", '<a href="' readmeUrl '">' T["Tutorial"] '</a>')
    linkReadme.OnEvent("Click", (*) => Run(readmeUrl))
    linkReleases := g.Add("Link", "xm y+6 w360", '<a href="' releasesUrl '">' T["ReleasePage"] '</a>')
    linkReleases.OnEvent("Click", (*) => Run(releasesUrl))

    g.SetFont("c" tc " s10 norm", "Segoe UI")
    btnUpdate := g.Add("Button", "xm y+16 w110 h30", T["CheckUpdate"])
    btnUpdate.OnEvent("Click", CheckForUpdates)
    btnClose := g.Add("Button", "x+10 yp w90 h30", T["Close"])
    btnClose.OnEvent("Click", (*) => g.Destroy())

    g.Show("AutoSize Center")
}

GetAutoStartCommand() {
    q := Chr(34)
    if A_IsCompiled {
        return q A_ScriptFullPath q
    }
    ; 未编译的 .ahk 需要通过 AutoHotkey 解释器启动
    return q A_AhkPath q " " q A_ScriptFullPath q
}

IsAutoStartEnabled() {
    try {
        val := RegRead(AutoStartRegKey, AutoStartRegValue)
        return val != ""
    } catch {
        return false
    }
}

ToggleAutoStart(*) {
    T := L[CurrentLang]
    try {
        if IsAutoStartEnabled() {
            RegDelete(AutoStartRegKey, AutoStartRegValue)
        } else {
            RegWrite(GetAutoStartCommand(), "REG_SZ", AutoStartRegKey, AutoStartRegValue)
        }
    } catch as err {
        MsgBox(Format(T["AutoStartFailed"], err.Message), T["Manager"], "IconX")
        return
    }
    UpdateTrayMenu()
}

; ==========================================
; 启动引导与热接管
; ==========================================
ScanScripts()
AdoptOrphanedScripts()

for idx, s in ManagedScripts {
    if (s.Type == "Daemon" && s.PID == 0) {
        RunScript(s)
    }
}

GuardianCheck() {
    Global ProcessGuard
    for pid, data in ProcessGuard.Clone() {
        if !ProcessExist(pid) {
            if (A_TickCount - data.LastCrash < 60000) {
                data.Crashes := data.Crashes + 1
            } else {
                data.Crashes := 1
            }
            
            data.LastCrash := A_TickCount
            ProcessGuard.Delete(pid)
            
            if (data.Crashes < 3) {
                RunScript(data.Obj)
                np := data.Obj.PID
                if (np) {
                    data.LastCrash := A_TickCount
                    ProcessGuard[np] := data
                }
            }
        }
    }
}
SetTimer(GuardianCheck, 3000)