<#
.SYNOPSIS
    Installs and manages tv_power.ahk (remote buttons for sleep, screen off, lock, shutdown).
.DESCRIPTION
    (no option)  Check, start the script at Windows logon, start it now, show the state
    -DryRun      Check, then run it once in test mode: nothing is really done, the autostart is untouched
    -Status      Show whether it runs and whether it starts at logon
    -Uninstall   Remove the autostart and stop the script
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\install.ps1
.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun
#>
[CmdletBinding()]
param(
    [switch]$Uninstall,
    [switch]$Status,
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'

$ScriptName = 'tv_power.ahk'
$ScriptPath = Join-Path $PSScriptRoot $ScriptName
$LogPath = Join-Path $PSScriptRoot 'tv_power.log'
$ShortcutPath = Join-Path ([Environment]::GetFolderPath('Startup')) 'tv-power.lnk'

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

function Assert-NotElevated {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    if (([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw "This terminal is elevated: the script would not see the keys of normal programs. Run again from a normal terminal."
    }
}

function Get-LogLines {
    if (Test-Path $LogPath) { return @(Get-Content $LogPath -Encoding UTF8) }
    return @()
}

# Instances of this script only: other AutoHotkey scripts are left alone
function Get-TvPowerProcess {
    @(Get-CimInstance Win32_Process -Filter "Name LIKE 'AutoHotkey%'" |
        Where-Object { $_.CommandLine -and $_.CommandLine -like "*$ScriptName*" -and $_.CommandLine -notlike '* check' })
}

function Stop-TvPower {
    $processes = Get-TvPowerProcess
    if (-not $processes) { Write-Host "The script is not running." }
    foreach ($process in $processes) {
        Stop-Process -Id $process.ProcessId -Force -Confirm:$false
        Wait-Process -Id $process.ProcessId -Timeout 5 -ErrorAction SilentlyContinue
        Write-Host "Script stopped (process $($process.ProcessId))."
    }
}

function Invoke-Check {
    $ahk = Get-AutoHotkeyPath
    $output = & $ahk /ErrorStdOut=UTF-8 /Validate $ScriptPath 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Invalid script:`n$output" -ForegroundColor Red
        return $false
    }
    $process = Start-Process -FilePath $ahk -ArgumentList "`"$ScriptPath`" check" -WorkingDirectory $PSScriptRoot -Wait -PassThru
    if ($process.ExitCode -ne 0) {
        $error = @(Get-LogLines -match 'CONFIG ERROR') | Select-Object -Last 1
        Write-Host "Invalid tv_power.json: $error" -ForegroundColor Red
        return $false
    }
    Write-Host "Check passed: valid script, valid tv_power.json." -ForegroundColor Green
    return $true
}

function Start-TvPower([string]$Argument = '') {
    Assert-NotElevated
    $before = (Get-LogLines).Count
    $arguments = "`"$ScriptPath`""
    if ($Argument) { $arguments += " $Argument" }
    Start-Process -FilePath (Get-AutoHotkeyPath) -ArgumentList $arguments -WorkingDirectory $PSScriptRoot
    for ($i = 0; $i -lt 20; $i++) {
        Start-Sleep -Milliseconds 250
        $new = @(Get-LogLines | Select-Object -Skip $before)
        if ($new -match 'CONFIG ERROR') { throw "The script refused its settings: $(@($new -match 'CONFIG ERROR')[0])" }
        if ($new -match '=== Started') {
            Write-Host "Script started: $(@($new -match '=== Started')[0])" -ForegroundColor Green
            return
        }
    }
    throw "No startup confirmation in the log. Check whether AutoHotkey shows an error window."
}

function Install-Autostart {
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($ShortcutPath)
    $shortcut.TargetPath = Get-AutoHotkeyPath
    $shortcut.Arguments = "`"$ScriptPath`""
    $shortcut.WorkingDirectory = $PSScriptRoot
    $shortcut.Description = 'TV power (remote buttons for sleep and shutdown)'
    $shortcut.Save()
    Write-Host "Autostart enabled: $ShortcutPath"
}

function Show-Status {
    $processes = Get-TvPowerProcess
    if ($processes) {
        foreach ($process in $processes) {
            Write-Host ("Script    : running (process {0}, since {1:yyyy-MM-dd HH:mm})" -f $process.ProcessId, $process.CreationDate)
        }
    }
    else { Write-Host "Script    : stopped" -ForegroundColor Yellow }
    if (Test-Path $ShortcutPath) { Write-Host "Autostart : enabled" } else { Write-Host "Autostart : disabled" }
    $start = @(Get-LogLines -match '=== Started') | Select-Object -Last 1
    if ($start) { Write-Host "Last log  : $start" }
}

try {
    if ($Status) { Show-Status }
    elseif ($Uninstall) {
        if (Test-Path $ShortcutPath) {
            Remove-Item $ShortcutPath -Confirm:$false
            Write-Host "Autostart removed."
        }
        else { Write-Host "No autostart to remove." }
        Stop-TvPower
    }
    elseif ($DryRun) {
        Assert-NotElevated
        if (-not (Invoke-Check)) { exit 1 }
        Stop-TvPower
        Start-TvPower 'dryrun'
        Write-Host "Test mode: hold the key on the remote, a message says what would happen. Nothing is done."
        Write-Host "Run this script again without -DryRun to install for real."
    }
    else {
        Assert-NotElevated
        if (-not (Invoke-Check)) { exit 1 }
        Install-Autostart
        Stop-TvPower
        Start-TvPower
        Show-Status
    }
}
catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    exit 1
}
