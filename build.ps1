<#
.SYNOPSIS
    Package Flatten-iPhonePhotos.ps1 into a standalone .exe with ps2exe.
    用 ps2exe 把主脚本打包成独立的 exe。

.DESCRIPTION
    Produces Flatten-iPhonePhotos.exe next to the script, so the tool can be started
    by double-click with no console commands and no execution-policy error.
    The exe keeps a console window on purpose: the wizard and the result card are
    the whole interface.

    在脚本同级生成 Flatten-iPhonePhotos.exe，双击即可启动，不需要敲命令，也不会撞上
    执行策略报错。exe 故意保留控制台窗口，因为向导和结果卡片就是它的全部界面。

    No requireAdministrator manifest is embedded: nothing here needs elevation, and
    popping UAC for a file copy only trains people to click through prompts.

    故意不内嵌 requireAdministrator 清单：本工具不需要提权，为了复制文件弹 UAC
    只会让人习惯性点「是」。

.PARAMETER Version
    Version stamped into the exe. Defaults to 1.3.0

    写入 exe 的版本号，默认 1.3.0。

.PARAMETER OutputPath
    Where to write the exe. Defaults to .\Flatten-iPhonePhotos.exe

    exe 输出路径，默认脚本同级目录。

.PARAMETER IconPath
    .ico file to embed. Defaults to .\assets\ifp_icon.ico (9 frames, 16-256 px).
    待嵌入的 .ico，默认 .\assets\ifp_icon.ico（9 个尺寸，16-256 像素）。

.PARAMETER Force
    Overwrite an existing exe.
    覆盖已存在的 exe。

.EXAMPLE
    .\build.ps1

.EXAMPLE
    .\build.ps1 -Version 1.2.1 -IconPath .\assets\my.ico -Force

.NOTES
    Requires the ps2exe module: Install-Module ps2exe -Scope CurrentUser
#>

[CmdletBinding()]
param(
    [string]$Version = '1.3.0',
    [string]$OutputPath,
    [string]$IconPath,
    [switch]$Force
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

# --- Exit handling / 退出处理 --------------------------------------------
# Same shape as Clean-HyperVOrphans.ps1, on purpose: the pause is just the
# pause. No guessing whether the host is interactive, no exit codes, every exit
# point calls Wait-Exit and returns.
# 与 Clean-HyperVOrphans.ps1 保持一致：暂停就是暂停。不去猜宿主是否交互，
# 也不用退出码，每个退出点都是 Wait-Exit 然后 return。
function Wait-Exit {
    param([string]$Message = '')
    if (-not $Message) { $Message = '按任意键退出... / Press any key to exit...' }
    Write-Host "`n  $Message" -ForegroundColor Yellow
    try {
        $null = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown')
    } catch {
        $null = Read-Host
    }
}

# 没有这段，未捕获的异常会就地杀掉脚本并把窗口关掉，报错根本看不到。
# 用 break 而不是 exit：trap 是语句级结构，break 才是从里面停止执行的方式。
trap {
    Write-Host ''
    Write-Host ('  脚本出错 / Script error: ' + $_) -ForegroundColor Red
    Wait-Exit
    break
}



$root = $PSScriptRoot
$sourceFile = Join-Path $root 'Flatten-iPhonePhotos.ps1'

function Fail {
    param([string]$Message)
    throw $Message
}

# ============================================================
#  1. Source script / 检查主脚本
# ============================================================
if (-not (Test-Path -LiteralPath $sourceFile -PathType Leaf)) {
    Fail ('Source script not found: ' + $sourceFile)
}

$exePath = Join-Path $root 'Flatten-iPhonePhotos.exe'
if ($OutputPath) {
    $exePath = [System.IO.Path]::GetFullPath($OutputPath)
}

# ============================================================
#  2. ps2exe module / 检查 ps2exe
# ============================================================
$module = Get-Module -ListAvailable -Name ps2exe |
    Sort-Object -Property Version -Descending |
    Select-Object -First 1

if (-not $module) {
    Write-Host '  [x] ps2exe is not installed.' -ForegroundColor Red
    Write-Host ''
    Write-Host '      Install it with:' -ForegroundColor Gray
    Write-Host '        Install-Module ps2exe -Scope CurrentUser' -ForegroundColor Cyan
    Write-Host ''
    Write-Host '      Blocked by the network (405)? ps2exe.<version>.nupkg is a plain zip.' -ForegroundColor Gray
    Write-Host '      Extract it into:' -ForegroundColor Gray
    Write-Host '        %USERPROFILE%\Documents\WindowsPowerShell\Modules\ps2exe\<version>\' -ForegroundColor Gray
    Write-Host '      then run: Import-Module ps2exe' -ForegroundColor Gray
    Write-Host ''
    Write-Host '      也可以直接运行脚本，不需要编译：' -ForegroundColor Gray
    Write-Host '        powershell -NoProfile -ExecutionPolicy Bypass -File .\Flatten-iPhonePhotos.ps1' -ForegroundColor Cyan
    Wait-Exit; return
}

Import-Module ps2exe -ErrorAction Stop

# ============================================================
#  3. Validate inputs / 校验参数
# ============================================================
if ((Test-Path -LiteralPath $exePath) -and -not $Force) {
    Fail ($exePath + ' already exists. Re-run with -Force to overwrite.')
}

$parsedVersion = $null
if (-not [System.Version]::TryParse($Version, [ref]$parsedVersion)) {
    Fail ('Invalid -Version: ' + $Version + ' (expected something like 1.3.0)')
}

$iconFull = ''
$iconFrames = @()
if (-not $IconPath) {
    $IconPath = Join-Path $root 'assets\ifp_icon.ico'
}
if (-not (Test-Path -LiteralPath $IconPath -PathType Leaf)) {
    Write-Host ('  [x] Icon not found: ' + $IconPath) -ForegroundColor Red
    Write-Host ''
    Write-Host '      The icon lives in .\assets\ifp_icon.ico and is part of the repo.' -ForegroundColor Gray
    Write-Host '      If it is missing, restore it from git, or point elsewhere:' -ForegroundColor Gray
    Write-Host '        .\build.ps1 -IconPath C:\path\to\your.ico' -ForegroundColor Cyan
    Write-Host ''
    Wait-Exit; return
}
$iconFull = (Resolve-Path -LiteralPath $IconPath).Path

# Read the ICO directory so the build can report, and later prove, what got embedded
$icoBytes = [System.IO.File]::ReadAllBytes($iconFull)
if ($icoBytes.Length -lt 6 -or $icoBytes[0] -ne 0 -or $icoBytes[1] -ne 0 -or $icoBytes[2] -ne 1 -or $icoBytes[3] -ne 0) {
    Fail ('Not a valid .ico file: ' + $iconFull)
}
$frameCount = [System.BitConverter]::ToUInt16($icoBytes, 4)
for ($i = 0; $i -lt $frameCount; $i++) {
    $entry = 6 + 16 * $i
    $dim = [int]$icoBytes[$entry]
    if ($dim -eq 0) { $dim = 256 }
    $iconFrames += [pscustomobject]@{
        Size   = $dim
        Length = [System.BitConverter]::ToInt32($icoBytes, $entry + 8)
        Offset = [System.BitConverter]::ToInt32($icoBytes, $entry + 12)
    }
}

# ============================================================
#  4. Build / 编译
# ============================================================
Write-Host ''
Write-Host '  Building Flatten-iPhonePhotos.exe' -ForegroundColor White
Write-Host '  ----------------------------------------------' -ForegroundColor DarkGray
Write-Host ('  ps2exe  : ' + $module.Version) -ForegroundColor DarkGray
Write-Host ('  version : ' + $parsedVersion.ToString()) -ForegroundColor DarkGray
Write-Host ('  source  : ' + $sourceFile) -ForegroundColor DarkGray
Write-Host ('  icon    : ' + $iconFull) -ForegroundColor DarkGray
Write-Host ('            ' + $iconFrames.Count + ' frames: ' + (($iconFrames | ForEach-Object { $_.Size }) -join ', ') + ' px') -ForegroundColor DarkGray
Write-Host ('  output  : ' + $exePath) -ForegroundColor DarkGray
Write-Host ''

$buildArgs = @{
    InputFile   = $sourceFile
    OutputFile  = $exePath
    Title       = 'iPhone Photos Flattener'
    Description = 'Flatten iPhone DCIM folders into one folder for Android gallery import'
    Product     = 'Flatten-iPhonePhotos'
    Company     = 'neverno'
    Copyright   = '(c) 2026 neverno'
    Version     = $parsedVersion.ToString()
}
if ($iconFull) { $buildArgs['IconFile'] = $iconFull }

try {
    Invoke-PS2EXE @buildArgs
} catch {
    Fail ('Build failed: ' + $_.Exception.Message)
}

# ============================================================
#  5. Verify / 结果校验
# ============================================================
if (-not (Test-Path -LiteralPath $exePath -PathType Leaf)) {
    Fail 'Build reported success but the exe is missing.'
}

$exeItem = Get-Item -LiteralPath $exePath
$sizeMb = [math]::Round($exeItem.Length / 1MB, 2)

# The ico frames are embedded as raw RT_ICON resources, so every frame's bytes must
# appear verbatim inside the exe. Search for a distinctive prefix of each frame.
$latin1 = [System.Text.Encoding]::GetEncoding(28591)
$exeText = $latin1.GetString([System.IO.File]::ReadAllBytes($exePath))
$missing = @()
foreach ($frame in $iconFrames) {
    $probeLength = [math]::Min(64, $frame.Length)
    $probe = $latin1.GetString($icoBytes, $frame.Offset, $probeLength)
    if ($exeText.IndexOf($probe, [System.StringComparison]::Ordinal) -lt 0) {
        $missing += $frame.Size
    }
}

Write-Host ''
Write-Host ('  [OK] Built : ' + $exePath + '  (' + $sizeMb + ' MB)') -ForegroundColor Green
$sizeMin = ($iconFrames | Measure-Object -Property Size -Minimum).Minimum
$sizeMax = ($iconFrames | Measure-Object -Property Size -Maximum).Maximum
if ($missing.Count -eq 0) {
    Write-Host ('  [OK] Icon  : ' + $iconFrames.Count + ' / ' + $iconFrames.Count + ' frames embedded, ' + $sizeMin + '-' + $sizeMax + ' px') -ForegroundColor Green
} else {
    Write-Host ('  [!!] Icon  : frames missing from the exe -> ' + ($missing -join ', ') + ' px') -ForegroundColor Yellow
    Write-Host '       The exe still runs; Windows will fall back to a lower resolution.' -ForegroundColor DarkGray
    Write-Host '       exe 仍可运行，只是资源管理器会用较低分辨率的图标。' -ForegroundColor DarkGray
}
Write-Host '       Double-click it to start the wizard.' -ForegroundColor DarkGray
Write-Host '       双击即可启动向导。' -ForegroundColor DarkGray
Wait-Exit
