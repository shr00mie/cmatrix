#Requires -Version 5.1
# ------------------------------------------------------------------------------
# Install cmatrix patched DejaVu Sans Mono for the current user (Windows 10/11).
# - Copies repo data\fonts\DejaVuSansMono_patched.ttf to
#   $env:LOCALAPPDATA\Microsoft\Windows\Fonts\DejaVuSansMono.ttf
# - Registers the face under HKCU\...\Fonts (no elevation)
# - Broadcasts WM_FONTCHANGE so running apps refresh their font lists
# Run:  powershell -NoProfile -ExecutionPolicy Bypass -File install_dejavu_cmatrix_user_font.ps1
# Or open in Explorer -> right-click -> Run with PowerShell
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

Write-StepLog 'Step: resolve repository root and source font path'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..')).Path
$src = Join-Path $repoRoot 'data\fonts\DejaVuSansMono_patched.ttf'
if ($Scope -eq 'System') {
    $fontsDir = Join-Path $env:WINDIR 'Fonts'
    $installedFileName = 'DejaVuSansMono_cmatrix.ttf'
    $installedFile = Join-Path $fontsDir $installedFileName
    $regPath = 'HKLM:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    $regName = 'DejaVu Sans Mono (cmatrix patched) (TrueType)'
    $regData = $installedFileName
} else {
    $fontsDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $installedFileName = 'DejaVuSansMono.ttf'
    $installedFile = Join-Path $fontsDir $installedFileName
    $regPath = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    $regName = 'DejaVu Sans Mono (TrueType)'
    $regData = $installedFileName
}
Write-StepLog "RepoRoot=$repoRoot"
Write-StepLog "SourceFont=$src"
Write-StepLog "FontsDir=$fontsDir"
Write-StepLog "InstalledFile=$installedFile"
Write-StepLog "RegPath=$regPath"
Write-StepLog "RegValueName=$regName"
Write-StepLog "RegValueData=$regData"

if (-not (Test-Path -LiteralPath $src)) {
    Write-StepLog "Source font missing; exiting. $src" 'ERROR'
    Write-Host 'Run this script from the cmatrix repo (data\scripts\windows).'
    exit 1
}
Write-StepLog 'Source font file exists' 'OK'

if (-not (Test-Path -LiteralPath $fontsDir)) {
    Write-StepLog "Step: create fonts directory: $fontsDir"
    try {
        New-Item -ItemType Directory -Path $fontsDir -Force | Out-Null
        Write-StepLog 'Fonts directory created' 'OK'
    } catch {
        Write-StepLog "Could not create fonts folder: $fontsDir  $($_.Exception.Message)" 'ERROR'
        exit 1
    }
} else {
    Write-StepLog 'Fonts directory already exists' 'OK'
}

Write-StepLog "Step: copy patched font to $installedFile"
try {
    Copy-Item -LiteralPath $src -Destination $installedFile -Force -ErrorAction Stop
    Write-StepLog 'Font file copied successfully' 'OK'
} catch {
    Write-StepLog "Copy failed: $($_.Exception.Message)" 'ERROR'
    exit 1
}

Write-StepLog "Step: set Fonts registry value `"$regName`" = $regData"
try {
    Set-ItemProperty -LiteralPath $regPath -Name $regName -Value $regData -Type String -Force -ErrorAction Stop
    Write-StepLog 'Font registry value written' 'OK'
} catch {
    Write-StepLog "Fonts registry update failed: $($_.Exception.Message)" 'ERROR'
    exit 1
}

Write-StepLog 'Step: notify running applications (WM_FONTCHANGE)'
try {
    Send-FontChangeBroadcast
} catch {
    Write-StepLog "WM_FONTCHANGE failed: $($_.Exception.Message)" 'WARN'
    Write-Warning 'WM_FONTCHANGE notification failed; restart applications or sign out if the font does not appear.'
}

Write-StepLog "=== $scriptName finished successfully | Installed: $installedFile ===" 'OK'
Write-Host ''
Write-Host 'Done. DejaVu Sans Mono (cmatrix patched) is installed:'
Write-Host "  $installedFile"
Write-Host "  Log: $script:CMatrixFontLogFile"
exit 0
