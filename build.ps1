<#
.SYNOPSIS
    Package the tool scripts into standalone .exe files with ps2exe.
    用 ps2exe 把工具脚本打包成独立的 exe。

.DESCRIPTION
    -Target picks the tool, or All for both:

      Flatten  ->  Flatten-iPhonePhotos.exe
      Pull     ->  Pull-PhonePhotos.exe

    Each exe lands next to its script, so it can be started by double click with
    no console commands and no execution-policy error. The exe keeps a console
    window on purpose: the wizard and the result card are the whole interface.

    -Target 选择要打包的工具，All 表示两个都打。生成的 exe 落在脚本同级目录，双击即可
    启动，不需要敲命令，也不会撞上执行策略报错。exe 故意保留控制台窗口，因为向导和
    结果卡片就是它的全部界面。

    The version stamped into the exe comes from the source file's
    $script:AppVersion, so it cannot drift from what the tool prints at startup.
    Pull-PhonePhotos.ps1 declares no such constant; its version comes from the spec
    table below, which is then the one place to bump it.

    写入 exe 的版本号取自源脚本里的 $script:AppVersion，不会和工具启动时打印的那行
    走散。Pull-PhonePhotos.ps1 没有这个常量，它的版本号写在下面的 spec 表里，要改就
    改那一处。

    No requireAdministrator manifest is embedded: nothing here needs elevation, and
    popping UAC for a file copy only trains people to click through prompts.

    故意不内嵌 requireAdministrator 清单：本工具不需要提权，为了复制文件弹 UAC
    只会让人习惯性点「是」。

.PARAMETER Target
    Flatten | Pull | All. Defaults to Flatten.

    打哪个工具，默认 Flatten；All 表示两个都打。

.PARAMETER Version
    Version stamped into the exe, overriding what the source file says. With
    -Target All the same version is used for both, so only pass it when they
    genuinely share a number.

    写入 exe 的版本号，优先于源脚本里的值。打 All 时两个都用这一个号，所以只有两个
    工具确实同号时才该传。

.PARAMETER OutputPath
    Where to write the exe. Single target only — with -Target All each exe goes to
    its own place next to its script.

    exe 输出路径，仅限单个目标；打 All 时各回各家，放在各自脚本旁边。

.PARAMETER IconPath
    .ico file to embed. Defaults to .\assets\ifp_icon.ico (both tools share it).
    待嵌入的 .ico，默认 .\assets\ifp_icon.ico（两个工具共用）。

.PARAMETER Force
    Overwrite an existing exe. Without it, a single target stops with an error and
    -Target All skips the tool whose exe is already there.

    覆盖已存在的 exe。不加时：单目标直接报错中止；All 会跳过已经存在的那个，继续打
    另一个。

.EXAMPLE
    .\build.ps1

.EXAMPLE
    .\build.ps1 -Target Pull -Force

.EXAMPLE
    .\build.ps1 -Target All -Force

.EXAMPLE
    .\build.ps1 -Version 1.2.1 -IconPath .\assets\my.ico -Force

.NOTES
    Requires the ps2exe module: Install-Module ps2exe -Scope CurrentUser
#>

[CmdletBinding()]
param(
    [ValidateSet('Flatten', 'Pull', 'All')]
    [string]$Target = 'Flatten',
    [string]$Version,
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

# Everything that ends up in the exe's version resource, in one place.
# FallbackVersion is only consulted when the source file declares no
# $script:AppVersion — Pull has never had one.
# 要写进版本资源的信息集中在这里。FallbackVersion 只在源脚本没有声明
# $script:AppVersion 时才用得上 —— Pull 从来没有这个常量。
$specs = @{
    Flatten = @{
        File            = 'Flatten-iPhonePhotos.ps1'
        Exe             = 'Flatten-iPhonePhotos.exe'
        Title           = 'iPhone Photos Flattener'
        Description     = 'Flatten iPhone DCIM folders into one folder for Android gallery import'
        Product         = 'Flatten-iPhonePhotos'
        FallbackVersion = ''
    }
    Pull    = @{
        File            = 'Pull-PhonePhotos.ps1'
        Exe             = 'Pull-PhonePhotos.exe'
        Title           = 'Phone Photos Puller'
        Description     = 'Pull photos and videos off a connected phone over MTP'
        Product         = 'Pull-PhonePhotos'
        FallbackVersion = '1.0.0'
    }
}

function Fail {
    param([string]$Message)
    throw $Message
}

# ============================================================
#  1. Targets / 确定要打哪些
# ============================================================
$targets = @()
if ($Target -eq 'All') {
    $targets = @('Flatten', 'Pull')
    if ($OutputPath) {
        Fail '-OutputPath only works with a single -Target; -Target All writes each exe next to its script.'
    }
} else {
    $targets = @($Target)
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
    Write-Host '        powershell -NoProfile -ExecutionPolicy Bypass -File .\Pull-PhonePhotos.ps1' -ForegroundColor Cyan
    Wait-Exit; return
}

Import-Module ps2exe -ErrorAction Stop

# ============================================================
#  3. Icon, read once and shared / 图标只读一次，两个工具共用
# ============================================================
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
#  4. One tool / 打一个工具
# ============================================================
$built = @()

function Invoke-BuildOne {
    param(
        [string]$Name,
        [hashtable]$Spec,
        [string]$VersionOverride,
        [string]$OutPath,
        [bool]$Overwrite,
        [bool]$SkipIfPresent
    )

    $sourceFile = Join-Path $root $Spec['File']
    if (-not (Test-Path -LiteralPath $sourceFile -PathType Leaf)) {
        Fail ('Source script not found: ' + $sourceFile)
    }

    $exePath = Join-Path $root $Spec['Exe']
    if ($OutPath) { $exePath = [System.IO.Path]::GetFullPath($OutPath) }

    if ((Test-Path -LiteralPath $exePath) -and -not $Overwrite) {
        if ($SkipIfPresent) {
            Write-Host ''
            Write-Host ('  [--] Skipped ' + $Spec['Exe'] + ' : already there. Add -Force to rebuild.') -ForegroundColor Yellow
            Write-Host ('       已存在，跳过；要重打请加 -Force。') -ForegroundColor DarkGray
            return $null
        }
        Fail ($exePath + ' already exists. Re-run with -Force to overwrite.')
    }

    # The version lives in the source file, not in this script: one less place to
    # forget. -Version still wins when it is passed, for one-off builds.
    # 版本号写在源脚本里，不在这份构建脚本里 —— 少一处会忘记同步的地方。真要用别的
    # 版本号，-Version 照样优先。
    $ver = $VersionOverride
    if (-not $ver) {
        $sourceText = [System.IO.File]::ReadAllText($sourceFile, [System.Text.Encoding]::UTF8)
        $verMatch = [regex]::Match($sourceText, '\$script:AppVersion\s*=\s*''([0-9]+\.[0-9]+\.[0-9]+)''')
        if ($verMatch.Success) { $ver = $verMatch.Groups[1].Value }
    }
    if (-not $ver -and $Spec['FallbackVersion']) { $ver = $Spec['FallbackVersion'] }
    if (-not $ver) {
        Fail ('No -Version given and $script:AppVersion not found in ' + $sourceFile + '.')
    }

    $parsedVersion = $null
    if (-not [System.Version]::TryParse($ver, [ref]$parsedVersion)) {
        Fail ('Invalid -Version: ' + $ver + ' (expected something like 1.3.0)')
    }

    Write-Host ''
    Write-Host ('  Building ' + $Spec['Exe']) -ForegroundColor White
    Write-Host '  ----------------------------------------------' -ForegroundColor DarkGray
    Write-Host ('  ps2exe  : ' + $module.Version) -ForegroundColor DarkGray
    Write-Host ('  version : ' + $parsedVersion.ToString()) -ForegroundColor DarkGray
    Write-Host ('  source  : ' + $sourceFile) -ForegroundColor DarkGray
    Write-Host ('  icon    : ' + $iconFull) -ForegroundColor DarkGray
    Write-Host ('            ' + $iconFrames.Count + ' frames: ' + (($iconFrames | ForEach-Object { $_.Size }) -join ', ') + ' px') -ForegroundColor DarkGray
    Write-Host ('  output  : ' + $exePath) -ForegroundColor DarkGray

    $buildArgs = @{
        InputFile   = $sourceFile
        OutputFile  = $exePath
        Title       = $Spec['Title']
        Description = $Spec['Description']
        Product     = $Spec['Product']
        Company     = 'neverno'
        Copyright   = '(c) 2026 neverno'
        Version     = $parsedVersion.ToString()
    }
    if ($iconFull) { $buildArgs['IconFile'] = $iconFull }

    try {
        # Out-Host keeps ps2exe's own chatter on screen without mixing it into
        # this function's return value — the caller collects objects.
        # Out-Host 让 ps2exe 自己的输出照常显示，但不混进本函数的返回值 ——
        # 调用方要收集的是对象。
        Invoke-PS2EXE @buildArgs | Out-Host
    } catch {
        Fail ('Build failed: ' + $_.Exception.Message)
    }

    if (-not (Test-Path -LiteralPath $exePath -PathType Leaf)) {
        Fail 'Build reported success but the exe is missing.'
    }

    $exeItem = Get-Item -LiteralPath $exePath
    $sizeMb = [math]::Round($exeItem.Length / 1MB, 2)

    # The ico frames are embedded as raw RT_ICON resources, so every frame's bytes
    # must appear verbatim inside the exe. Search for a distinctive prefix.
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

    return [pscustomobject]@{ Name = $Name; Exe = $exePath; Version = $parsedVersion.ToString(); SizeMb = $sizeMb }
}

# ============================================================
#  5. Build all requested / 按需逐个编译
# ============================================================
foreach ($t in $targets) {
    $r = Invoke-BuildOne -Name $t -Spec $specs[$t] -VersionOverride $Version `
                         -OutPath $OutputPath -Overwrite ([bool]$Force) `
                         -SkipIfPresent ($targets.Count -gt 1)
    if ($r) { $built += $r }
}

if ($targets.Count -gt 1) {
    Write-Host ''
    Write-Host '  Summary / 汇总' -ForegroundColor White
    Write-Host '  ----------------------------------------------' -ForegroundColor DarkGray
    if ($built.Count -eq 0) {
        Write-Host '  nothing built / 一个都没打' -ForegroundColor Yellow
    }
    foreach ($b in $built) {
        Write-Host ('  ' + $b.Name.PadRight(8) + ' v' + $b.Version + '   ' + $b.SizeMb + ' MB   ' + $b.Exe) -ForegroundColor Green
    }
}

Wait-Exit
