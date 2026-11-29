<#
.SYNOPSIS
    Manages the IPTVnator remote-control script (iptvnator_g20s.ahk).
.DESCRIPTION
    status     State: process, active or suspended, last start, autostart, IPTVnator and API
    start      Start the script (after a check)
    stop       Stop the script
    restart    Check, then restart; if the check fails, the running script is kept
    suspend    Disable the shortcuts (to type in the search box)
    resume     Enable the shortcuts again
    check      Validate the script syntax and the profiles file
    deploy     check + autostart + restart + status
    install    Check, then start the script at Windows logon (warns about IPTVnator and its API)
    uninstall  Remove the autostart
    logs       Last log lines (-Lines 50, -Follow)
    mode       Show the mode, or switch it: mode cursor | mode tvjs (restarts IPTVnator)
.EXAMPLE
    .\g20s.ps1 status
.EXAMPLE
    .\g20s.ps1 logs -Lines 100 -Follow
.EXAMPLE
    .\g20s.ps1 deploy -NoAutostart
.EXAMPLE
    .\g20s.ps1 mode tvjs
#>
[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [ValidateSet('status', 'start', 'stop', 'restart', 'suspend', 'resume', 'check', 'deploy', 'install', 'uninstall', 'logs', 'mode', 'help')]
    [string]$Command = 'help',
    [Parameter(Position = 1)]
    [ValidateSet('cursor', 'tvjs')]
    [string]$Mode,
    [int]$Lines = 30,
    [switch]$Follow,
    [switch]$NoAutostart
)

$ErrorActionPreference = 'Stop'

$ScriptName = 'iptvnator_g20s.ahk'
$ScriptPath = Join-Path $PSScriptRoot $ScriptName
$ProfilePath = Join-Path $PSScriptRoot 'input-profiles.json'
$CheckPath = Join-Path $PSScriptRoot 'lib\check_profiles.ahk'
$LogPath = Join-Path $PSScriptRoot 'g20s_script.log'
$ShortcutPath = Join-Path ([Environment]::GetFolderPath('Startup')) 'iptvnator-g20s.lnk'
$LauncherPath = Join-Path $PSScriptRoot 'tvjs\launcher.mjs'
$TvLogPath = Join-Path $PSScriptRoot 'g20s_tvjs.log'
$AppPath = Join-Path $env:LOCALAPPDATA 'Programs\iptvnator\IPTVnator.exe'
$TvJsVersion = '0.25.0'

Add-Type -Namespace G20S -Name Win32 -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)]
public static extern IntPtr FindWindowEx(IntPtr parent, IntPtr after, string className, string title);
[DllImport("user32.dll")]
public static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);
[DllImport("user32.dll", CharSet = CharSet.Unicode)]
public static extern uint RegisterWindowMessage(string name);
[DllImport("user32.dll")]
public static extern IntPtr SendMessageTimeout(IntPtr window, uint message, IntPtr wParam, IntPtr lParam, uint flags, uint timeout, out IntPtr result);
'@

function Get-AutoHotkeyPath {
    $candidates = @(
        (Join-Path $env:ProgramFiles 'AutoHotkey\v2\AutoHotkey64.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\AutoHotkey\v2\AutoHotkey64.exe')
    )
    foreach ($path in $candidates) {
        if (Test-Path $path) { return $path }
    }
    throw "AutoHotkey v2 not found. Install it: winget install AutoHotkey.AutoHotkey"
}

function Test-Elevated {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Called before anything is stopped, so a refusal leaves the running script alone
function Assert-NotElevated {
    if (Test-Elevated) {
        throw "This terminal is elevated: Windows would block keys sent to IPTVnator. Run again from a normal terminal."
    }
}

function Test-IPTVnatorInstalled {
    if (Get-Process IPTVnator -ErrorAction SilentlyContinue) { return $true }
    $keys = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    [bool](Get-ItemProperty $keys -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like 'IPTVnator*' })
}

# Url is the script's API_BASE; StatusCode is empty when nothing answers
function Get-RemoteApiStatus {
    $match = Select-String -Path $ScriptPath -Pattern 'API_BASE\s*:=\s*"([^"]+)"' | Select-Object -First 1
    $api = $match.Matches[0].Groups[1].Value
    $code = $null
    try { $code = (Invoke-WebRequest -Uri "$api/status" -UseBasicParsing -TimeoutSec 2).StatusCode }
    catch { }
    [pscustomobject]@{ Url = $api; StatusCode = $code }
}

# Warnings only: the autostart is still useful if IPTVnator is set up later
function Show-IPTVnatorWarnings {
    if (-not (Test-IPTVnatorInstalled)) {
        Write-Warning "IPTVnator was not found. Install it, or ignore this if you use a portable copy."
        return
    }
    $api = Get-RemoteApiStatus
    if ($api.StatusCode) { return }
    if (Get-Process IPTVnator -ErrorAction SilentlyContinue) {
        Write-Warning "Remote API unreachable ($($api.Url)). In IPTVnator: Settings > Remote control > on."
    }
    else {
        Write-Warning "IPTVnator is closed: its remote API was not tested. Open it, then run: .\g20s.ps1 status"
    }
}

# Instances of this script only: other AutoHotkey scripts are left alone
function Get-G20SProcess {
    @(Get-CimInstance Win32_Process -Filter "Name LIKE 'AutoHotkey%'" |
        Where-Object { $_.CommandLine -and $_.CommandLine -like "*$ScriptName*" })
}

# Processes with an unreadable command line: started as administrator
function Get-HiddenAutoHotkey {
    @(Get-CimInstance Win32_Process -Filter "Name LIKE 'AutoHotkey%'" | Where-Object { -not $_.CommandLine })
}

# Sends an order to the script's hidden window. 0 = state, 1 = suspend, 2 = resume
function Send-G20SControl([int]$ProcessId, [int]$Action) {
    $message = [G20S.Win32]::RegisterWindowMessage('iptvnator-g20s.control')
    $window = [IntPtr]::Zero
    while ($true) {
        $window = [G20S.Win32]::FindWindowEx([IntPtr]::Zero, $window, 'AutoHotkey', [NullString]::Value)
        if ($window -eq [IntPtr]::Zero) { return 'unknown' }
        $owner = [uint32]0
        [void][G20S.Win32]::GetWindowThreadProcessId($window, [ref]$owner)
        if ($owner -ne $ProcessId) { continue }
        $result = [IntPtr]::Zero
        [void][G20S.Win32]::SendMessageTimeout($window, $message, [IntPtr]$Action, [IntPtr]::Zero, 2, 2000, [ref]$result)
        switch ($result.ToInt64()) {
            1 { return 'active' }
            2 { return 'suspended' }
            default { return 'unknown' }
        }
    }
}

function Get-LogLines {
    if (Test-Path $LogPath) { return @(Get-Content $LogPath -Encoding UTF8) }
    return @()
}

function Invoke-Check {
    $ahk = Get-AutoHotkeyPath
    $output = & $ahk /ErrorStdOut=UTF-8 /Validate $ScriptPath 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Invalid script:`n$output" -ForegroundColor Red
        return $false
    }
    $output = & $ahk /ErrorStdOut=UTF-8 $CheckPath $ProfilePath 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Invalid profiles: $($output.Trim())" -ForegroundColor Red
        return $false
    }
    Write-Host "Check passed: valid script, valid profiles ($($output.Trim()))." -ForegroundColor Green
    return $true
}

function Stop-G20S {
    $processes = Get-G20SProcess
    if (-not $processes) {
        Write-Host "The script is not running."
    }
    foreach ($process in $processes) {
        Stop-Process -Id $process.ProcessId -Force -Confirm:$false
        Wait-Process -Id $process.ProcessId -Timeout 5 -ErrorAction SilentlyContinue
        Write-Host "Script stopped (process $($process.ProcessId))."
    }
    if (Get-HiddenAutoHotkey) {
        Write-Warning "An AutoHotkey running as administrator was found: quit it from its tray icon."
    }
}

# 'tvjs' or 'cursor', from the command line of a running script
function Get-ScriptMode($Process) {
    if ($Process.CommandLine -match [regex]::Escape($ScriptName) + '"?\s+"?tvjs') { return 'tvjs' }
    return 'cursor'
}

function Get-CurrentMode {
    $process = @(Get-G20SProcess) | Select-Object -First 1
    if ($process) { return Get-ScriptMode $process }
    return 'cursor'
}

# The Node process that started IPTVnator with tv.js
function Get-TvLauncher {
    @(Get-CimInstance Win32_Process -Filter "Name='node.exe'" |
        Where-Object { $_.CommandLine -and $_.CommandLine.Contains($LauncherPath) })
}

function Close-IPTVnator {
    Get-Process IPTVnator -ErrorAction SilentlyContinue | Where-Object MainWindowHandle -ne 0 |
        ForEach-Object { [void]$_.CloseMainWindow() }
    for ($i = 0; $i -lt 30 -and (Get-Process IPTVnator -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 500 }
    if (Get-Process IPTVnator -ErrorAction SilentlyContinue) {
        throw "IPTVnator did not close. Close it yourself, then run the command again."
    }
}

function Enable-TvMode {
    if (Get-TvLauncher) {
        if ((Get-CurrentMode) -ne 'tvjs') { Stop-G20S; Start-G20S 'tvjs' }
        Write-Host "Already in tv.js mode."
        return
    }
    $node = Get-Command node -ErrorAction SilentlyContinue
    if (-not $node) { throw "Node.js not found. Install it: winget install OpenJS.NodeJS.LTS" }
    if (-not (Test-Path $AppPath)) { throw "IPTVnator not found: $AppPath" }
    $version = (Get-Item $AppPath).VersionInfo.ProductVersion
    if ($version -notlike "$TvJsVersion*") { Write-Warning "IPTVnator $version but tv.js $TvJsVersion, they may not match." }

    Write-Host "Restarting IPTVnator with tv.js..."
    Close-IPTVnator
    $before = 0
    if (Test-Path $TvLogPath) { $before = @(Get-Content $TvLogPath -Encoding UTF8).Count }
    Start-Process -FilePath $node.Source -WindowStyle Hidden -WorkingDirectory $PSScriptRoot `
        -ArgumentList "`"$LauncherPath`" `"$(Get-AutoHotkeyPath)`" `"$ScriptPath`""
    for ($i = 0; $i -lt 120; $i++) {
        Start-Sleep -Milliseconds 500
        if (-not (Test-Path $TvLogPath)) { continue }
        $new = @(Get-Content $TvLogPath -Encoding UTF8 | Select-Object -Skip $before)
        if ($new -match 'ERROR') { throw "tv.js mode failed, back to cursor mode: $(@($new -match 'ERROR')[0])" }
        if ($new -match 'ready:' -and (Get-CurrentMode) -eq 'tvjs') {
            Write-Host "tv.js mode active. Closing IPTVnator returns to cursor mode." -ForegroundColor Green
            return
        }
    }
    throw "tv.js mode did not start. See $TvLogPath"
}

function Enable-CursorMode {
    $launcher = Get-TvLauncher
    if ($launcher) {
        Write-Host "Restarting IPTVnator without tv.js..."
        Close-IPTVnator
        foreach ($process in $launcher) {
            Wait-Process -Id $process.ProcessId -Timeout 10 -ErrorAction SilentlyContinue
            Stop-Process -Id $process.ProcessId -Force -Confirm:$false -ErrorAction SilentlyContinue
        }
        Start-Sleep -Seconds 1
    }
    Stop-G20S
    Start-G20S 'cursor'
    if ($launcher) { Start-Process -FilePath $AppPath }
    Write-Host "Cursor mode active." -ForegroundColor Green
}

function Start-G20S([string]$ScriptMode = 'cursor') {
    if (Get-G20SProcess) {
        Write-Host "The script is already running. Use restart to relaunch it."
        return
    }
    Assert-NotElevated
    $before = (Get-LogLines).Count
    $arguments = "`"$ScriptPath`""
    if ($ScriptMode -eq 'tvjs') { $arguments += ' tvjs' }
    Start-Process -FilePath (Get-AutoHotkeyPath) -ArgumentList $arguments -WorkingDirectory $PSScriptRoot
    for ($i = 0; $i -lt 20; $i++) {
        Start-Sleep -Milliseconds 250
        $new = @(Get-LogLines | Select-Object -Skip $before)
        if ($new -match 'PROFILE ERROR') { throw "The script started with invalid profiles: $($new -match 'PROFILE ERROR')" }
        if ($new -match 'Profiles:') {
            Write-Host "Script started: $(@($new -match 'Profiles:')[0])" -ForegroundColor Green
            return
        }
    }
    throw "No startup confirmation in the log. Check whether AutoHotkey shows an error window."
}

function Set-Suspension([int]$Action) {
    $process = @(Get-G20SProcess) | Select-Object -First 1
    if (-not $process) { throw "The script is not running." }
    $state = Send-G20SControl $process.ProcessId $Action
    if ($state -eq 'unknown') { throw "The script does not answer. Restart it: .\g20s.ps1 restart" }
    Write-Host "Script $state."
}

function Install-Autostart {
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($ShortcutPath)
    $shortcut.TargetPath = Get-AutoHotkeyPath
    $shortcut.Arguments = "`"$ScriptPath`""
    $shortcut.WorkingDirectory = $PSScriptRoot
    $shortcut.Description = 'IPTVnator remote control'
    $shortcut.Save()
    Write-Host "Autostart enabled: $ShortcutPath"
}

function Uninstall-Autostart {
    if (-not (Test-Path $ShortcutPath)) {
        Write-Host "No autostart to remove."
        return
    }
    Remove-Item $ShortcutPath -Confirm:$false
    Write-Host "Autostart removed."
}

function Show-Status {
    $processes = Get-G20SProcess
    if ($processes) {
        foreach ($process in $processes) {
            $state = Send-G20SControl $process.ProcessId 0
            Write-Host ("Script      : running, {0} (process {1}, since {2:yyyy-MM-dd HH:mm})" -f $state, $process.ProcessId, $process.CreationDate)
        }
    }
    else {
        Write-Host "Script      : stopped" -ForegroundColor Yellow
    }
    if (Get-HiddenAutoHotkey) {
        Write-Warning "An AutoHotkey running as administrator was also found."
    }

    $current = Get-CurrentMode
    $launcher = [bool](Get-TvLauncher)
    if ($current -eq 'tvjs' -or $launcher) { Write-Host "Mode        : tvjs (tv.js loaded: $(if ($launcher) { 'yes' } else { 'no' }))" }
    else { Write-Host "Mode        : cursor" }
    if ($processes -and ($current -eq 'tvjs') -ne $launcher) {
        Write-Warning "The script and IPTVnator are not in the same mode. Run: .\g20s.ps1 mode cursor"
    }

    $log = Get-LogLines
    $start = @($log -match '=== Script started') | Select-Object -Last 1
    $profiles = @($log -match 'Profiles:|PROFILE ERROR') | Select-Object -Last 1
    if ($start) { Write-Host "Last log    : $start" }
    if ($profiles) { Write-Host "              $profiles" }

    if (Test-Path $ShortcutPath) { Write-Host "Autostart   : enabled" }
    else { Write-Host "Autostart   : disabled" }

    if (Get-Process IPTVnator -ErrorAction SilentlyContinue) { Write-Host "IPTVnator   : open" }
    else { Write-Host "IPTVnator   : closed" }

    $api = Get-RemoteApiStatus
    if ($api.StatusCode) { Write-Host "Remote API  : answering (HTTP $($api.StatusCode))" }
    else { Write-Host "Remote API  : unreachable ($($api.Url))" -ForegroundColor Yellow }
}

try {
    switch ($Command) {
        'status' { Show-Status }
        'start' {
            if (-not (Invoke-Check)) { exit 1 }
            if (Get-TvLauncher) { Start-G20S 'tvjs' } else { Start-G20S }
        }
        'stop' { Stop-G20S }
        'restart' {
            Assert-NotElevated
            if (-not (Invoke-Check)) { exit 1 }
            $current = Get-CurrentMode
            Stop-G20S
            Start-G20S $current
        }
        'suspend' { Set-Suspension 1 }
        'resume' { Set-Suspension 2 }
        'check' { if (-not (Invoke-Check)) { exit 1 } }
        'deploy' {
            Assert-NotElevated
            if (-not (Invoke-Check)) { exit 1 }
            if (-not $NoAutostart) { Install-Autostart }
            $current = Get-CurrentMode
            Stop-G20S
            Start-G20S $current
            Show-Status
        }
        'install' {
            if (-not (Invoke-Check)) { exit 1 }
            Install-Autostart
            Show-IPTVnatorWarnings
        }
        'uninstall' { Uninstall-Autostart }
        'mode' {
            if (-not $Mode) {
                Write-Host "Mode: $(if (Get-TvLauncher) { 'tvjs' } else { Get-CurrentMode })"
            }
            else {
                Assert-NotElevated
                if (-not (Invoke-Check)) { exit 1 }
                if ($Mode -eq 'tvjs') { Enable-TvMode } else { Enable-CursorMode }
            }
        }
        'logs' {
            if (-not (Test-Path $LogPath)) { Write-Host "No log yet." }
            else { Get-Content $LogPath -Encoding UTF8 -Tail $Lines -Wait:$Follow }
        }
        'help' { Get-Help $PSCommandPath -Detailed }
    }
}
catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
