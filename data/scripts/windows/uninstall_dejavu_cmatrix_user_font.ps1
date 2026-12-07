#Requires -Version 5.1
# ------------------------------------------------------------------------------
# Remove cmatrix per-user DejaVu Sans Mono (Windows 10/11).
# Reverses install_dejavu_cmatrix_user_font.ps1:
# - Deletes HKCU\...\Fonts value "DejaVu Sans Mono (TrueType)"
# - Removes $env:LOCALAPPDATA\Microsoft\Windows\Fonts\DejaVuSansMono.ttf
# - Broadcasts WM_FONTCHANGE
# Safe to run if already uninstalled (missing file/registry is reported, exit 0).
# Log:   %TEMP%\cmatrix-<script>-<timestamp>.log
# ------------------------------------------------------------------------------

param(
    [ValidateSet('User', 'System')]
    [string]$Scope = 'System'
)

$script:CMatrixFontLogFile = Join-Path $env:TEMP ('cmatrix-{0}-{1:yyyyMMddHHmmss}.log' -f @(
    [IO.Path]::GetFileNameWithoutExtension($MyInvocation.MyCommand.Name),
    (Get-Date)
))

function Write-StepLog {
    param(
        [Parameter(Mandatory)]
        [string]$Message,
        [ValidateSet('INFO', 'WARN', 'ERROR', 'OK')]
        [string]$Level = 'INFO'
    )
    $ts = Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'
    $line = "[$ts] [$Level] $Message"
    Add-Content -LiteralPath $script:CMatrixFontLogFile -Value $line -Encoding utf8
    $fc = switch ($Level) {
        'ERROR' { 'Red' }
        'WARN'  { 'Yellow' }
        'OK'    { 'Green' }
        default { $null }
    }
    if ($fc) {
        Write-Host $line -ForegroundColor $fc
    } else {
        Write-Host $line
    }
}

function Test-IsAdmin {
    $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentIdentity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Ensure-ElevatedIfSystemScope {
    param(
        [Parameter(Mandatory)]
        [string]$Scope
    )

    if ($Scope -ne 'System') { return }
    if (Test-IsAdmin) { return }

    $argList = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', ('"{0}"' -f $PSCommandPath),
        '-Scope', 'System'
    )

    Write-StepLog 'System scope requested but session is not elevated; relaunching with UAC prompt...' 'WARN'
    try {
        Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -Verb RunAs | Out-Null
        Write-StepLog 'Elevation request sent; exiting unelevated instance.' 'OK'
        exit 0
    } catch {
        Write-StepLog "Unable to self-elevate (UAC canceled or blocked): $($_.Exception.Message)" 'ERROR'
        exit 1
    }
}

function Send-FontChangeBroadcast {
    if (-not ('Win32.FontNotify' -as [type])) {
        Write-StepLog 'Step: load Win32.FontNotify P/Invoke (user32.dll PostMessage)'
        Add-Type -Namespace Win32 -Name FontNotify -MemberDefinition @'
[DllImport("user32.dll")]
public static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);
'@
        Write-StepLog 'P/Invoke Win32.FontNotify registered' 'OK'
    } else {
        Write-StepLog 'Win32.FontNotify already present in session; skipping Add-Type'
    }
    Write-StepLog 'Step: PostMessage(HWND_BROADCAST, WM_FONTCHANGE, 0, 0)'
    [void][Win32.FontNotify]::PostMessage([IntPtr]0xffff, 0x1d, [IntPtr]::Zero, [IntPtr]::Zero)
    Write-StepLog 'WM_FONTCHANGE broadcast completed' 'OK'
}

$scriptName = $MyInvocation.MyCommand.Name
Write-StepLog "=== $scriptName start ==="
Write-StepLog "Log file: $script:CMatrixFontLogFile"
Write-StepLog "User: $env:USERNAME  Computer: $env:COMPUTERNAME  PowerShell: $($PSVersionTable.PSVersion)"
Write-StepLog "Scope: $Scope"
Ensure-ElevatedIfSystemScope -Scope $Scope

Write-StepLog 'Step: resolve paths for uninstall'
if ($Scope -eq 'System') {
    $fontsDir = Join-Path $env:WINDIR 'Fonts'
    $installedFileName = 'DejaVuSansMono_cmatrix.ttf'
    $installedFile = Join-Path $fontsDir $installedFileName
    $regPath = 'HKLM:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    $regName = 'DejaVu Sans Mono (cmatrix patched) (TrueType)'
} else {
    $fontsDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $installedFileName = 'DejaVuSansMono.ttf'
    $installedFile = Join-Path $fontsDir $installedFileName
    $regPath = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    $regName = 'DejaVu Sans Mono (TrueType)'
}
Write-StepLog "FontsDir=$fontsDir"
Write-StepLog "InstalledFile=$installedFile"
Write-StepLog "RegPath=$regPath  RegName=$regName"

Write-StepLog "Step: remove font registry value `"$regName`""
try {
    Remove-ItemProperty -LiteralPath $regPath -Name $regName -ErrorAction Stop
    Write-StepLog "Font registry value removed: $regName" 'OK'
} catch {
    Write-StepLog "Font registry value not removed (missing or error): $($_.Exception.Message)" 'WARN'
}

if (Test-Path -LiteralPath $installedFile) {
    Write-StepLog "Step: delete font file $installedFile"
    try {
        Remove-Item -LiteralPath $installedFile -Force -ErrorAction Stop
        Write-StepLog 'Font file deleted' 'OK'
    } catch {
        Write-StepLog "Font file delete failed: $($_.Exception.Message)" 'WARN'
        Write-Warning 'Could not delete file (it may be in use):'
        Write-Warning "  $installedFile"
        Write-Warning 'Close apps using the font, then delete manually or re-run this script.'
    }
} else {
    Write-StepLog "Font file not present (skip delete): $installedFile"
}

Write-StepLog 'Step: notify running applications (WM_FONTCHANGE)'
try {
    Send-FontChangeBroadcast
} catch {
    Write-StepLog "WM_FONTCHANGE failed: $($_.Exception.Message)" 'WARN'
    Write-Warning 'WM_FONTCHANGE notification failed; restart applications or sign out.'
}

Write-StepLog "=== $scriptName finished (exit 0) ===" 'OK'
Write-Host ''
Write-Host 'Uninstall step finished for current user.'
Write-Host "  Log: $script:CMatrixFontLogFile"
exit 0
