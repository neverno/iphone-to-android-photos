<#
.SYNOPSIS
    Pull every photo/video off a connected phone (iPhone or Android) over MTP.
    通过 MTP 把连接的手机（iPhone / 安卓）里的照片和视频全部拉到本地。

.DESCRIPTION
    iPhones and Android phones expose no drive letter. They show up under
    "This PC" as a portable device (WPD/MTP), which means Copy-Item, robocopy and
    every IO-based script simply cannot see them. This script drives
    MediaDeviceCopier (https://github.com/drittich/media-device-copier), which
    talks to the Windows WPD API directly -- no driver replacement, the phone keeps
    working in Explorer as usual.

    It pulls batch by batch (one month at a time) instead of one giant run,
    because MTP connections drop: the phone locks, the cable wiggles, iOS closes
    the session. A batch that dies never leaves a half-written file behind
    pretending to be complete: its local folders are wiped and that batch is
    pulled again from scratch on the next run. Finished batches are recorded in a
    state file and skipped.

    Run it with no arguments for a guided wizard. Drag and drop the destination
    folder straight into the window.

    苹果和安卓手机都不会分配盘符，只作为「便携设备」（WPD/MTP）出现在「此电脑」下，
    因此 Copy-Item、robocopy 和所有基于文件 IO 的脚本都看不到它们。本脚本调用
    MediaDeviceCopier（https://github.com/drittich/media-device-copier），直接走
    Windows 的 WPD 接口 —— 不需要更换驱动，手机在资源管理器里照常可用。

    它按批次拉取（一个月一批），而不是一次跑到底，因为 MTP 连接会断：手机锁屏、
    线材松动、iOS 主动关闭会话。中断的批次不会留下「假装完整」的半截文件：它的本地
    目录会被清空，下次从头重拉；已经完成的批次写入状态文件后直接跳过。

    不带参数运行时进入交互式向导，目标文件夹可以直接拖进窗口。

.PARAMETER Destination
    Local folder to receive the files. Created if missing.
    接收文件的本地目录，不存在会自动创建。

.PARAMETER Device
    Device name exactly as shown by list-devices, e.g. "Apple iPhone".
    Skips the device picker.
    设备名称，与 list-devices 显示的一致，例如 "Apple iPhone"。指定后跳过设备选择。

.PARAMETER Source
    Folder inside the device. Defaults to "Internal Storage".
    设备内的源目录，默认为 "Internal Storage"。

.PARAMETER StartYear
    Oldest year to pull. Defaults to 2010. Months older than this are left out of
    the list and never enter the plan, on the normal path as well.
    最早拉取的年份，默认 2010。更早的年月不会进入列表，也不会进计划——
    正常路径同样生效。

.PARAMETER IncludeLegacy
    Also pull the old "100APPLE / 101APPLE" DCIM layout. Only those 3-digit
    APPLE-style names are included; any other non-YYYYMM folder (Downloads,
    PhotoData...) must be named explicitly with -Months.
    同时拉取老式的 "100APPLE / 101APPLE" 目录。只包含这种「三位数字 + APPLE」
    的名字；其它非年月的目录（Downloads、PhotoData…）必须在 -Months 里点名。

.PARAMETER Force
    Re-pull batches already marked done. Every selected batch is wiped first, so
    this costs a full transfer of everything in range.
    重新拉取已标记完成的批次。所选批次都会先清空再从头拉，代价是范围内全量重传。

.PARAMETER NoVerify
    Skip the post-batch zero-byte scan.
    跳过批次结束后的 0 字节扫描。

.PARAMETER KeepPartial
    Default behaviour is to wipe a batch's local folders before every attempt, so
    a batch that was cut off mid-transfer restarts from nothing instead of
    resuming around a half-written file. That means real deletion of files that
    had already arrived. This switch turns it off: partial batches are kept and
    only the zero-byte sweep runs.
    默认行为是在每次（重）试之前清空该批次的本地目录，让传输中断的批次从头
    重来，而不是绕过半截文件续传 —— 这会真的删掉已经传好的文件。本开关关闭
    该行为：保留未完成的批次，只做 0 字节扫描。

.PARAMETER OnlyYear
    Pull a single year only, e.g. -OnlyYear 2025. Useful for testing one batch.
    只拉取指定年份，例如 -OnlyYear 2025，便于单独验证某个批次。

.PARAMETER Months
    Which months to pull, as shown by the folder list, e.g.
    -Months 202504,202505  or  -Months 202504-202507  or  -Months all.
    A bare year (2025) means every month of that year.
    指定要拉取的年月，写法与脚本列出的列表一致，例如 -Months 202504,202505、
    -Months 202504-202507 或 -Months all。只写年份（2025）表示该年全部月份。

.PARAMETER All
    Skip the month picker and pull every month the device exposes.
    跳过月份选择，拉取设备上存在的全部月份。

.PARAMETER Lang
    auto | zh | en
    界面语言。

.PARAMETER Yes
    Skip the final confirmation prompt. When no -Months / -OnlyYear / -All is
    given, it also means "every month", same as -All.
    跳过最终确认。没有同时给 -Months / -OnlyYear / -All 时，它也等于「全部月份」，
    与 -All 等效。

.EXAMPLE
    .\Pull-PhonePhotos.ps1
    Interactive wizard. 交互式向导。

.EXAMPLE
    .\Pull-PhonePhotos.ps1 -Destination E:\iPhoneRaw -Device "Apple iPhone" -Yes
    Unattended pull of every month on the device (prompt-free).
    免交互拉取设备上的全部月份。

.EXAMPLE
    .\Pull-PhonePhotos.ps1 -Destination E:\iPhoneRaw -Months 202504,202505 -Yes
    Unattended, but only the months you name.
    免交互，但只拉指定的月份。

.NOTES
    Requires MediaDeviceCopier.exe on PATH, next to this script, in .\tools\,
    or in .\_tools\. v0.8.0+ needs the .NET 10 desktop runtime.
    Download link and checksum: see tools\README.md.
    需要 MediaDeviceCopier.exe：放在 PATH、脚本目录、.\tools\ 或 .\_tools\ 中。
    v0.8.0 及以上需要 .NET 10 桌面运行时。下载地址与校验值见 tools\README.md。
#>

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Destination,

    [string]$Device,

    [string]$Source = 'Internal Storage',

    [int]$StartYear = 2010,

    [int]$OnlyYear = 0,

    [string[]]$Months = @(),
    [switch]$All,

    [switch]$IncludeLegacy,
    [switch]$Force,
    [switch]$NoVerify,
    [switch]$KeepPartial,

    # Content check: after a batch lands, read every file's first bytes and
    # compare them against its extension. Catches files that were counted but
    # hold someone else's data. -Audit does the same over everything already on
    # disk without pulling; -NoVerify turns it, the zero-byte sweep and the
    # iCloud retry off.
    # 内容校验：每批落地后读每个文件的头几个字节，和扩展名比对，抓出「数量对得上、
    # 内容却是别人的」那种文件。-Audit 只对现有目录做同样的事、不拉取；
    # -NoVerify 把它、0 字节清理和 iCloud 补取一起关掉。
    [switch]$Audit,

    [ValidateSet('auto', 'zh', 'en')]
    [string]$Lang = 'auto',

    [switch]$Yes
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



# ============================================================
#  Runtime flags / 运行时开关
# ============================================================
$script:Interactive = -not [Console]::IsOutputRedirected
$script:LastPercent = -1
$script:BarOpen = $false

# ============================================================
#  Localization / 多语言
# ============================================================
if ($Lang -eq 'auto') {
    if ((Get-UICulture).Name -like 'zh*') { $script:UiLang = 'zh' } else { $script:UiLang = 'en' }
} else {
    $script:UiLang = $Lang
}

function T {
    param(
        [Parameter(Mandatory = $true, Position = 0)][string]$Zh,
        [Parameter(Position = 1)][string]$En = ''
    )
    if ($script:UiLang -eq 'zh') { return $Zh }
    if ($En) { return $En }
    return $Zh
}

# ============================================================
#  Layout helpers / 排版助手
# ============================================================
function Get-TextWidth {
    param([string]$Text)
    $width = 0
    foreach ($ch in $Text.ToCharArray()) {
        if ([int]$ch -gt 127) { $width += 2 } else { $width += 1 }
    }
    return $width
}

function Write-Rule {
    param([string]$Char = '-', [int]$Width = 62)
    Write-Host ('  ' + ($Char * $Width)) -ForegroundColor DarkGray
}

function Write-Step {
    param([string]$Text)
    Write-Host ''
    Write-Host ('  ' + $Text) -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Text)
    Write-Host ('    ' + $Text) -ForegroundColor Green
}

function Write-Note {
    param([string]$Text)
    Write-Host ('    ' + $Text) -ForegroundColor DarkGray
}

function Write-Warn {
    param([string]$Text)
    Write-Host ('    [!] ' + $Text) -ForegroundColor Yellow
}

function Write-Err {
    param([string]$Text)
    Write-Host ('    [x] ' + $Text) -ForegroundColor Red
}

function Write-Card {
    param(
        [string]$Heading,
        [object[]]$Rows,
        [int]$Width = 40
    )
    Write-Host ''
    Write-Host ('  ' + $Heading) -ForegroundColor White
    Write-Host ('  ' + ('-' * $Width)) -ForegroundColor DarkGray

    foreach ($row in $Rows) {
        $pad = $Width - (Get-TextWidth -Text $row.Label) - (Get-TextWidth -Text $row.Value)
        if ($pad -lt 2) { $pad = 2 }
        $line = '  ' + $row.Label + (' ' * $pad) + $row.Value
        if ($row.PSObject.Properties['Color'] -and $row.Color) {
            Write-Host $line -ForegroundColor $row.Color
        } else {
            Write-Host $line
        }
    }
    Write-Host ('  ' + ('-' * $Width)) -ForegroundColor DarkGray
}

function Write-ProgressBar {
    param([int]$Done, [int]$Total)
    $percent = 0
    if ($Total -gt 0) { $percent = [int](($Done / [double]$Total) * 100) }
    if ($percent -gt 100) { $percent = 100 }

    $barWidth = 28
    $filled = [int]($barWidth * $percent / 100)
    $bar = ('#' * $filled) + ('-' * ($barWidth - $filled))
    $line = '    [{0}] {1,3}%  {2} / {3}' -f $bar, $percent, $Done, $Total

    if ($script:Interactive) {
        Write-Host ("`r" + $line) -NoNewline
        $script:BarOpen = $true
    } elseif (($percent - $script:LastPercent) -ge 10 -or $Done -eq $Total) {
        Write-Host $line
        $script:LastPercent = $percent
    }
}

function Close-Bar {
    if ($script:BarOpen) {
        Write-Host ''
        $script:BarOpen = $false
        $script:LastPercent = -1
    }
}

function Format-Bytes {
    param([double]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N2} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N1} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ('{0:N0} KB' -f ($Bytes / 1KB)) }
    return ('{0:N0} B' -f $Bytes)
}

function Format-SizeText {
    param([string]$Text)
    if (-not $Text) { return '' }
    if ($Text -match '^([\d.]+)\s*([KMGT]?B)') {
        $n = [double]$Matches[1]
        switch ($Matches[2]) {
            'KB' { $n = $n * 1KB }
            'MB' { $n = $n * 1MB }
            'GB' { $n = $n * 1GB }
            'TB' { $n = $n * 1TB }
        }
        return (Format-Bytes -Bytes $n)
    }
    return $Text
}

# ============================================================
#  Interactive helpers / 交互助手
# ============================================================
function Read-AnyPath {
    param(
        [string]$PromptText,
        [string]$DefaultPath = ''
    )
    while ($true) {
        $raw = Read-Host -Prompt $PromptText
        if ($null -eq $raw) { return $null }
        $raw = $raw.Trim()

        if ($raw -eq '') {
            if ($DefaultPath) { return $DefaultPath }
            continue
        }

        # Strip the "& " prefix and quotes PowerShell adds on drag and drop
        # 清理拖拽时自动添加的 & 前缀和引号
        $raw = $raw -replace '^&\s*', ''
        $raw = $raw.Trim('"', "'", ' ')
        $raw = $raw.TrimEnd('\', '/')

        if (Test-Path -LiteralPath $raw -PathType Container) {
            return (Resolve-Path -LiteralPath $raw).Path
        }
        if (Test-Path -LiteralPath $raw -PathType Leaf) {
            Write-Warn (T '这是一个文件，不是文件夹，请拖入整个文件夹。' 'That is a file, not a folder. Drag the folder instead.')
            continue
        }
        # A folder that does not exist yet is fine here: we are about to create it
        # 目标目录可以尚不存在，本脚本会创建它
        if ($raw -match '^[A-Za-z]:[\\/]') {
            return $raw
        }
        Write-Warn (T '请输入完整路径，例如 E:\iPhoneRaw' 'Enter a full path, e.g. E:\iPhoneRaw')
    }
}

function Confirm-Action {
    param([string]$PromptText)
    $answer = Read-Host -Prompt $PromptText
    if ($null -eq $answer) { return $false }
    $answer = $answer.Trim()
    if ($answer -eq '') { return $true }
    return ($answer -match '^(y|yes|是|好)')
}

# ============================================================
#  Tool discovery / 工具定位
# ============================================================
# $PSScriptRoot turns into an EMPTY string once ps2exe packs the script into an
# exe, and Join-Path then throws "Cannot bind argument to parameter 'Path'
# because it is an empty string" — one lookup call takes the whole run down.
# Collect only non-empty bases first: script folder → the exe's own folder → cwd.
# ps2exe 打包后 $PSScriptRoot 会变成空字符串，Join-Path 随即抛「参数 Path 为空字符串」，
# 一次查找就能把整个流程带崩。所以先收集「非空」的候选目录：脚本目录 → exe 所在目录 →
# 当前目录。
function Get-ToolSearchDirs {
    $dirs = New-Object 'System.Collections.ArrayList'

    if ($PSScriptRoot) { [void]$dirs.Add($PSScriptRoot) }

    if (-not $PSScriptRoot) {
        try {
            $exe = [System.Diagnostics.Process]::GetCurrentProcess().MainModule.FileName
            if ($exe) { [void]$dirs.Add((Split-Path -Parent $exe)) }
        } catch { }
    }

    try {
        $cwd = (Get-Location).Path
        if ($cwd) { [void]$dirs.Add($cwd) }
    } catch { }

    return $dirs
}

function Find-Copier {
    # Same lookup order as Find-ExifTool in Flatten-iPhonePhotos.ps1, so both tools
    # can live in one folder. .\tools\ is the repo-local home; see tools\README.md
    # for where to download them.
    # 与 Flatten-iPhonePhotos.ps1 的 Find-ExifTool 使用同一套查找顺序，两个工具可以
    # 放在同一个目录。.\tools\ 是仓库内的固定位置，下载地址见 tools\README.md。
    $onPath = Get-Command 'MediaDeviceCopier.exe' -ErrorAction SilentlyContinue
    if ($onPath) { return $onPath.Source }

    $names = @('MediaDeviceCopier.exe', 'tools\MediaDeviceCopier.exe', '_tools\MediaDeviceCopier.exe')
    foreach ($dir in (Get-ToolSearchDirs)) {
        if (-not $dir) { continue }
        $base = $dir.TrimEnd('\')
        foreach ($name in $names) {
            $candidate = $base + '\' + $name
            if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
        }
    }
    return $null
}

function Initialize-DotNet {
    # MediaDeviceCopier v0.8.0 targets net10.0-windows. If no .NET 10 is registered
    # system-wide, a user-local install is enough -- no admin rights needed.
    # 如果系统没有 .NET 10，用用户目录下的安装即可，无需管理员权限。
    $hasTen = $false
    $shared = 'C:\Program Files\dotnet\shared\Microsoft.WindowsDesktop.App'
    if (Test-Path -LiteralPath $shared) {
        if (Get-ChildItem -LiteralPath $shared -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like '10.*' }) { $hasTen = $true }
    }

    $local = Join-Path $env:LOCALAPPDATA 'dotnet10'
    $localShared = Join-Path $local 'shared\Microsoft.WindowsDesktop.App'
    if (-not $hasTen -and (Test-Path -LiteralPath $localShared)) {
        if (Get-ChildItem -LiteralPath $localShared -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -like '10.*' }) {
            $env:DOTNET_ROOT = $local
            return 'user-local:' + $local
        }
    }
    if ($hasTen) { return 'system' }
    return 'missing'
}

# ============================================================
#  Device enumeration / 设备枚举
# ============================================================
function Get-Devices {
    param([string]$CopierPath)

    $lines = @()
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $lines = & $CopierPath list-devices 2>&1 | ForEach-Object { "$_" }
    } catch {
        return @()
    } finally {
        $ErrorActionPreference = $prevEap
    }

    $devices = @()
    foreach ($ln in $lines) {
        if ($ln -match '^\s*Device:\s*(.+?)\s*$') { $devices += $Matches[1] }
    }
    return $devices
}

function Select-Device {
    param([string]$CopierPath, [string]$Wanted)

    $devices = @(Get-Devices -CopierPath $CopierPath)

    if ($devices.Count -eq 0) {
        Write-Err (T '没有检测到任何便携设备。' 'No portable device detected.')
        Write-Note (T '请确认：数据线已连接、手机已解锁、屏幕上点了「信任此电脑」。' 'Check: cable connected, phone unlocked, "Trust this computer" tapped.')
        return $null
    }

    if ($Wanted) {
        foreach ($d in $devices) {
            if ($d -eq $Wanted) { return $d }
        }
        Write-Err (T ('找不到设备「' + $Wanted + '」') ('Device not found: ' + $Wanted))
        Write-Note (T ('当前可用：' + ($devices -join ' / ')) ('Available: ' + ($devices -join ' / ')))
        return $null
    }

    if ($devices.Count -eq 1) {
        Write-Ok (T ('检测到设备：' + $devices[0]) ('Device found: ' + $devices[0]))
        return $devices[0]
    }

    Write-Host ''
    Write-Host ('  ' + (T '检测到多个设备，请选择：' 'Multiple devices found, pick one:')) -ForegroundColor White
    for ($i = 0; $i -lt $devices.Count; $i++) {
        Write-Host ('    ' + ($i + 1) + ') ' + $devices[$i])
    }
    while ($true) {
        $pick = Read-Host -Prompt ('  ' + (T '编号' 'Number'))
        if ($pick -match '^\d+$') {
            $idx = [int]$pick - 1
            if ($idx -ge 0 -and $idx -lt $devices.Count) { return $devices[$idx] }
        }
        Write-Warn (T '请输入列表中的编号。' 'Enter one of the numbers listed.')
    }
}

# ============================================================
#  State file / 状态文件
# ============================================================
function Get-StatePath {
    param([string]$Root)
    return (Join-Path $Root '.pull-state.json')
}

function Read-State {
    param([string]$Root)
    $path = Get-StatePath -Root $Root
    $empty = [pscustomobject]@{ version = 1; device = ''; source = ''; updated = ''; batches = [pscustomobject]@{} }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return $empty }
    try {
        $raw = Get-Content -LiteralPath $path -Raw -Encoding UTF8
        if (-not $raw) { return $empty }
        $obj = $raw | ConvertFrom-Json
        if (-not $obj.PSObject.Properties['batches']) { return $empty }
        return $obj
    } catch {
        return $empty
    }
}

function Save-State {
    param([string]$Root, [object]$State)
    $path = Get-StatePath -Root $Root
    $State | Add-Member -NotePropertyName updated -NotePropertyValue ((Get-Date).ToString('s')) -Force
    $json = $State | ConvertTo-Json -Depth 6
    # UTF-8 without BOM keeps ConvertFrom-Json happy on re-read
    # 不带 BOM 的 UTF-8，便于再次读取
    [System.IO.File]::WriteAllText($path, $json, (New-Object System.Text.UTF8Encoding($false)))
}

function Get-BatchState {
    param([object]$State, [string]$Key)

    if (-not $State -or -not $State.PSObject.Properties['batches']) { return $null }
    $b = $State.batches
    if (-not $b -or -not $b.PSObject.Properties[$Key]) { return $null }

    $v = $b.PSObject.Properties[$Key].Value
    if (-not $v -or -not ($v -is [pscustomobject])) { return $null }

    # Set-StrictMode turns "property does not exist" into a terminating error, so
    # one truncated or hand-edited entry would blow up the whole plan phase with
    # an error nobody can act on. Fill in the defaults here, once, for every
    # caller instead of sprinkling guards at each read site.
    # StrictMode 下访问缺失属性会直接抛错：state 里只要有一条条目被写坏，
    # 整个计划阶段就会崩，而且报错信息完全没法看。在这里一次性补默认值，
    # 比在每个读取点撒判断更省事。
    # cloud = files this batch could not get because the original never left
    # iCloud. Kept by name so the next run can retry exactly those files instead
    # of pulling the whole month again.
    # cloud = 本批因原图还没出 iCloud 而没拿到的文件。按名字记下来，下次运行可以
    # 只重试这几个文件，不必整月重拉。
    $defaults = [ordered]@{ status = ''; expected = 0; done = 0; copied = ''; at = ''; bad = 0; unnamed = 0; cloud = @() }
    foreach ($k in @($defaults.Keys)) {
        if (-not $v.PSObject.Properties[$k]) {
            $v | Add-Member -NotePropertyName $k -NotePropertyValue $defaults[$k] -Force
        }
    }
    return $v
}

function Set-BatchState {
    param([object]$State, [string]$Key, [object]$Value)
    if (-not $State.PSObject.Properties['batches']) { return }
    $State.batches | Add-Member -NotePropertyName $Key -NotePropertyValue $Value -Force
}

# ============================================================
#  Batch runner / 批次执行
# ============================================================

# One download-files call for one filter. Parses the tool's own progress lines so
# the caller gets a trustworthy count of what actually landed.
# 一次 download-files 调用对应一个过滤器。解析工具自己的进度行，
# 让调用方拿到「实际落地了多少」的可信数字。
function Invoke-Batch {
    param(
        [string]$CopierPath,
        [string]$DeviceName,
        [string]$SourcePath,
        [string]$DestPath,
        [string]$FilterRegex,
        [string]$Label
    )

    $argList = @(
        'download-files',
        '-n', $DeviceName,
        '-s', $SourcePath,
        '-t', $DestPath,
        '-r',
        '-sf', $FilterRegex
    )

    # Counters live in script scope on purpose: the pipeline block of ForEach-Object
    # runs in its own scope, and property writes to a caller-local object are lost
    # there without any error. Script scope is the only reliable channel.
    # 计数器刻意放在脚本作用域：ForEach-Object 的管道块有独立作用域，
    # 在其中给调用方局部对象的属性赋值会静默丢失，且不报错。
    $script:BatchExpected = 0
    $script:BatchSuccess = 0
    $script:BatchSkip = 0
    $script:BatchFail = 0          # 工具汇总里的 ", failed N" / from the tool's summary
    $script:BatchUnnamed = 0       # 无名条目（iOS 缺陷）/ entries the device exposes without a name
    $script:BatchCopied = ''
    $script:BatchErrors = New-Object System.Collections.ArrayList
    $script:BatchSeen = 0
    $exitCode = 0

    $script:LastPercent = -1
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'

    try {
        & $CopierPath @argList 2>&1 | ForEach-Object {
            $line = "$_"

            if ($line -match 'Copying (\d+) files') {
                # One "Copying N files..." line per matched subfolder, plus a
                # trailing "Copying 0 files..." when the tool wraps up. A month
                # that spans 202610_a (456) and 202610_b (3) reports 456 and 3
                # separately. Keeping only the first made the denominator 456
                # while the landed counter summed both folders (459), so the
                # comparison could never fail and a short copy went unnoticed.
                # Sum them instead: the trailing 0 adds nothing.
                # 工具给每个匹配到的子文件夹各打印一行 "Copying N files..."，收尾时
                # 再补一行 "Copying 0 files..."。像 202610 这种跨 202610_a(456) 和
                # 202610_b(3) 的月份会分别报 456 和 3。只留第一个会让分母变成 456，
                # 而落地计数却把两个文件夹加在一起(459) —— 这个比较永远不可能失败，
                # 少拷了文件也查不出来。改成累加：末尾那个 0 加不加都一样。
                $n = [int]$Matches[1]
                if ($n -gt 0) {
                    $script:BatchExpected += $n
                    Write-Note (T ('设备端报告 ' + $n + ' 个文件') ('Device reports ' + $n + ' file(s)'))
                }
                return
            }

            if ($line -match '^Done, copied (.+?), skipped (.+?)(?:, failed (\d+))?\s*$') {
                # Keep the first summary only. The trailing "Copying 0 files..." block
                # prints another "Done, copied 0B" that would erase the real number.
                # 只保留第一次汇总。末尾 "Copying 0 files..." 那段还会再打一次
                # "Done, copied 0B"，会把真实数值抹掉。
                if (-not $script:BatchCopied) { $script:BatchCopied = $Matches[1] }
                # The tool appends ", failed N" only when something actually failed,
                # so this is the authoritative failure count. Keep it apart from the
                # per-file error lines: those also match a transient device error that
                # the tool retries and recovers from, and treating those as failures
                # would pin a perfectly good batch at "incomplete" forever.
                # 工具只在真有失败时才补一句 ", failed N"，所以这个数才可信。不能和
                # 单文件错误行混在一起：可自动重试的 Transient error 也在那些行里，
                # 一旦算成失败，正常的批次会被永久钉死在「未完成」。
                if ($Matches[3]) { $script:BatchFail = [int]$Matches[3] }
                return
            }

            if ($line -match 'Elapsed time') { return }

            # Per-file lines end with "...<outcome>"
            # 单文件行以 "...<结果>" 结尾
            if ($line -match '\.\.\.(.*)$') {
                $tail = $Matches[1]
                if ($tail -match 'Success') {
                    $script:BatchSuccess++
                } elseif ($tail -match 'skipped') {
                    $script:BatchSkip++
                } elseif ($tail -match 'FAILED|Error|Exception') {
                    # Kept for the user to read, deliberately NOT counted as a
                    # failure: this also matches transient device errors the tool
                    # retries and recovers from, and -match ignores case.
                    # 只留着给用户看，刻意不计入失败数：可自愈的瞬时错误也落在这里，
                    # 而 -match 又不区分大小写。
                    [void]$script:BatchErrors.Add($line)

                    # iOS occasionally exposes a DCIM entry with no name at all.
                    # The copier counts it in "Copying N files" but can never
                    # fetch it, so the batch is permanently one short: every run
                    # wipes the folder, re-downloads everything, and still ends
                    # up "incomplete". Nothing can be done about such an entry,
                    # so it has to be excluded from the expected count.
                    # iOS 偶尔会在 DCIM 里暴露一个完全没有名字的条目。复制工具把它算进
                    # "Copying N files"，却永远拷不出来，于是这一批永远差一个：每轮都
                    # 清空目录、整批重下，跑完还是「未完成」。这种条目无法挽救，只能从
                    # 应到数量里排除。
                    if ($line -match 'device object has no name|has no name') {
                        $script:BatchUnnamed++
                    }
                } else {
                    return
                }

                # Every per-file outcome advances the bar, failures included.
                # Counting only good files means the bar can never reach 100% and
                # a batch that is actually moving looks stuck.
                # 每一种单文件结果都推进进度条，失败也算。只算成功的话进度条永远
                # 到不了 100%，明明在跑的一批看起来像卡死了。
                $script:BatchSeen++
                if ($script:BatchExpected -gt 0 -and ($script:BatchSeen % 5 -eq 0 -or $script:BatchSeen -eq $script:BatchExpected)) {
                    Write-ProgressBar -Done $script:BatchSeen -Total $script:BatchExpected
                }
                return
            }

            if ($line -match 'ERROR:|Transient device error') {
                [void]$script:BatchErrors.Add($line)
                return
            }
        }

        $exitCode = $LASTEXITCODE
    } catch {
        [void]$script:BatchErrors.Add($_.Exception.Message)
        $exitCode = -1
    } finally {
        $ErrorActionPreference = $prevEap
        Close-Bar
    }

    return [pscustomobject]@{
        Label     = $Label
        Expected  = $script:BatchExpected
        Succeeded = $script:BatchSuccess
        Skipped   = $script:BatchSkip
        Failed    = $script:BatchFail
        Unnamed   = $script:BatchUnnamed
        Copied    = $script:BatchCopied
        Errors    = @($script:BatchErrors)
        ExitCode  = $exitCode
        Started   = (Get-Date)
    }
}

# Turn one batch run into a terminal status.
#
# The rule is what landed on disk, not how the process exited. Requiring a zero
# exit code used to pin a batch at "incomplete" forever: a month whose files had
# all been copied got wiped and re-downloaded on every run, then still reported
# as unfinished. A short copy is already caught by the count comparison.
#
# 把一次批次运行换算成最终状态。依据是磁盘上实际落地了多少，不是进程怎么退出。
# 原先要求退出码为零，会把一批永久钉在「未完成」：文件明明都拷完了，每次重跑都先
# 清空再整批重下，跑完还是报未完成。少拷的情况已经由计数比较兜住了。
function Get-BatchStatus {
    param(
        [object]$Result,
        [int]$Expected,
        [int]$Landed,
        # Entries the device lists but exposes with no name. They are counted by
        # the tool and can never be copied, so they must not count as missing.
        # 设备列出但没有名字的条目。工具会把它们计入总数，却永远拷不出来，
        # 因此不能算作「少了」。
        [int]$Unnamed = 0,
        # Files the device lists but cannot hand over because the original is
        # still in iCloud. They are not a transfer failure and retrying them on
        # this side never works, so they must not hold the batch at "partial"
        # forever -- that was the endless re-download loop.
        # 设备列着、却因为原图还在 iCloud 而拿不出来的文件。它们不是传输失败，
        # 在这边重试永远不会成功，所以不能让它们把批次永久钉在「未完成」上
        # —— 那正是反复整批重下的死循环来源。
        [int]$Unreachable = 0,
        [switch]$Quiet
    )

    # Wipe failed, so nothing ran at all. Calling that "done" would retire it forever.
    # 清空失败，等于一次都没跑。判成完成会让这一批被永久退休。
    if (-not $Result) { return 'partial' }

    $eff = $Expected - $Unnamed - $Unreachable
    if ($eff -lt 0) { $eff = 0 }

    if ($eff -le 0) { return 'empty' }

    if ($Landed -lt $eff) { return 'partial' }

    # The tool's own failure count. Catches the case where a file failed but the
    # totals still add up because another one was skipped. Failures that are just
    # the un-nameable entries do not count -- those are expected and permanent.
    # 工具自报的失败数。用于「有一个失败、但另一个被跳过所以总数对得上」的情况。
    # 仅由无名条目造成的失败不计入 —— 那是必然的、无法改变的。
    $realFail = $Result.Failed - $Unnamed - $Unreachable
    if ($realFail -gt 0) {
        if (-not $Quiet) {
            Write-Warn (T ('工具报告 ' + $realFail + ' 个文件失败') ($realFail.ToString() + ' file(s) reported failed by the tool'))
        }
        return 'partial'
    }

    if ($Result.ExitCode -ne 0 -and -not $Quiet) {
        Write-Note (T ('工具退出码 ' + $Result.ExitCode + '，但文件已全部落地，按完成处理') ('Tool exit code ' + $Result.ExitCode + ', yet every file landed; treating as complete'))
    }
    return 'done'
}

# A dropped MTP session leaves zero-byte files behind. They look copied but are
# empty, and the tool will skip them forever after because the name matches.
# 连接中断会留下 0 字节文件：名字对、内容空，而且此后工具会一直跳过它们。
function Get-ZeroByteFiles {
    param([string]$Root, [string]$FilterRegex)
    $hits = @()
    if (-not (Test-Path -LiteralPath $Root)) { return $hits }
    foreach ($dir in (Get-ChildItem -LiteralPath $Root -Directory -ErrorAction SilentlyContinue)) {
        if ($dir.Name -notmatch $FilterRegex) { continue }
        $hits += @(Get-ChildItem -LiteralPath $dir.FullName -File -Recurse -ErrorAction SilentlyContinue |
            Where-Object { $_.Length -eq 0 })
    }
    return $hits
}

# ------------------------------------------------------------------
#  Content check / 内容校验
# ------------------------------------------------------------------
# Counting files proves the right NUMBER landed. It says nothing about what is
# inside them. The copier has been observed handing one file's name to the next
# file's byte stream: a batch can report 250/250, every file can be the right
# size, and the folder is still wrong -- .AAE holding a JPEG, .HEIC holding the
# XML sidecar, .JPG holding HEIC data.
#
# Extension plus the first few bytes is enough to catch all of that. Anything
# that is still wrong after a one-file-at-a-time re-fetch gets written to
# _异常文件清单_YYYYMMDD.csv instead of being silently counted as done.
#
# 数文件只能证明「数量对」，证明不了「里面是什么」。实测复制工具会把一个文件的
# 名字配到下一个文件的数据流上：一批可以报 250/250、每个文件大小都正常，整个
# 目录却全是错的 —— .AAE 里装 JPEG、.HEIC 里装 XML 副档、.JPG 里装 HEIC 数据。
#
# 用扩展名加头几个字节就能全部抓出来。逐个重取之后仍然不对的，写进
# _异常文件清单_YYYYMMDD.csv，而不是悄悄算作完成。
function Get-FileContentKind {
    param([string]$Path)

    $bytes = New-Object byte[] 12
    $n = 0
    try {
        # Share ReadWrite: the copier may still hold a handle when this runs.
        # 用 ReadWrite 共享：校验时复制工具可能还握着这个文件。
        $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        try { $n = $fs.Read($bytes, 0, 12) } finally { $fs.Dispose() }
    } catch {
        return 'unreadable'
    }

    if ($n -le 0) { return 'empty' }
    if ($n -ge 3 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xD8 -and $bytes[2] -eq 0xFF) { return 'jpeg' }
    # HEIC / HEIF / MP4 / MOV all start with a box whose type is "ftyp" at 4..8
    # HEIC / HEIF / MP4 / MOV 都是第 4-8 字节为 "ftyp" 的 box
    if ($n -ge 8 -and $bytes[4] -eq 0x66 -and $bytes[5] -eq 0x74 -and $bytes[6] -eq 0x79 -and $bytes[7] -eq 0x70) { return 'isobmff' }

    $head = [System.Text.Encoding]::ASCII.GetString($bytes, 0, $n)
    # AAE is a plist; old ones are XML, some are binary plists
    # AAE 是 plist，老的是 XML，也有二进制 plist
    if ($head.StartsWith('<?xml') -or $head.StartsWith('bplist')) { return 'xml' }
    if ($n -ge 4 -and $bytes[0] -eq 0x89 -and $head.Substring(1, 3) -eq 'PNG') { return 'png' }
    if ($head.StartsWith('GIF8')) { return 'gif' }
    if ($head.StartsWith('II*')) { return 'tiff' }
    if ($n -ge 4 -and $bytes[0] -eq 0x4D -and $bytes[1] -eq 0x4D -and $bytes[2] -eq 0 -and $bytes[3] -eq 0x2A) { return 'tiff' }
    return 'other'
}

# What the extension promises. Anything not listed is left alone: guessing at an
# unknown extension is how a healthy file gets "repaired" into a broken one.
# 扩展名承诺的内容。没列出来的一律不碰：对未知扩展名靠猜，会把好文件「修」坏。
function Get-ExpectedContentKind {
    param([string]$Path)

    switch ([System.IO.Path]::GetExtension($Path).ToLowerInvariant()) {
        '.jpg'   { return 'jpeg' }
        '.jpeg'  { return 'jpeg' }
        '.heic'  { return 'isobmff' }
        '.heif'  { return 'isobmff' }
        '.mov'   { return 'isobmff' }
        '.mp4'   { return 'isobmff' }
        '.m4v'   { return 'isobmff' }
        '.aae'   { return 'xml' }
        '.png'   { return 'png' }
        '.gif'   { return 'gif' }
        '.dng'   { return 'tiff' }
        '.tif'   { return 'tiff' }
        '.tiff'  { return 'tiff' }
        default  { return '' }
    }
}

function Get-MismatchedFiles {
    param([string]$Root, [string]$FilterRegex)

    $hits = @()
    if (-not (Test-Path -LiteralPath $Root)) { return $hits }

    foreach ($dir in (Get-ChildItem -LiteralPath $Root -Directory -ErrorAction SilentlyContinue)) {
        if ($dir.Name -like '.*') { continue }
        if ($dir.Name -notmatch $FilterRegex) { continue }

        foreach ($f in (Get-ChildItem -LiteralPath $dir.FullName -File -Recurse -ErrorAction SilentlyContinue)) {
            $want = Get-ExpectedContentKind -Path $f.FullName
            if (-not $want) { continue }
            $got = Get-FileContentKind -Path $f.FullName
            # Empty files belong to the zero-byte pass: it deletes and re-pulls
            # them, and a per-file retry here would only repeat the failure.
            # 0 字节归上面的清理逻辑管：它删掉重拉，这里再试只是重演同一次失败。
            if ($got -eq $want -or $got -eq 'empty') { continue }
            $hits += [pscustomobject]@{
                File     = $f
                Folder   = $dir.Name
                Expected = $want
                Actual   = $got
            }
        }
    }
    return $hits
}

# The extension is wrong, the bytes are fine: rename and move on.
#
# iOS really does hand out a PNG under a .JPG name -- an edited screenshot is
# the usual case (1125x2436, PNG, no JPEG anywhere in it). Re-fetching that name
# gets the same bytes back, so the old code reported it as unfixable forever.
# Only formats whose first bytes pin down exactly one extension are renamed:
# "ftyp" could be HEIC or MOV, a plist could be an AAE or something else, and
# guessing on those would be worse than reporting.
#
# 扩展名错了、内容没错：改名就好，不用报异常。
#
# iOS 确实会把 PNG 挂在 .JPG 名下，典型是编辑过的截图（1125x2436，纯 PNG，没有
# 一点 JPEG）。按原名重取回来的还是同样的字节，所以以前的逻辑只能一直报「修不好」。
# 只处理「头字节能唯一确定扩展名」的类型：ftyp 可能是 HEIC 也可能是 MOV，plist
# 可能是 AAE 也可能是别的，对这些靠猜比报出来更糟。
function Rename-ToActualExtension {
    param([object]$Hit)

    $map = @{ jpeg = '.JPG'; png = '.PNG'; gif = '.GIF'; tiff = '.TIF' }
    $empty = [pscustomobject]@{ Ok = $false; NewName = ''; Error = ''; Duplicate = $false }
    if (-not $map.ContainsKey($Hit.Actual)) { return $empty }

    $dir  = [System.IO.Path]::GetDirectoryName($Hit.File.FullName)
    $stem = [System.IO.Path]::GetFileNameWithoutExtension($Hit.File.Name)
    $newName = $stem + $map[$Hit.Actual]
    $dest = Join-Path $dir $newName

    # Never clobber: if the correctly-named file already exists, the wrong-named
    # one is a duplicate and deleting it is a decision for the user.
    # 绝不覆盖：正名的文件已经在了，说明带错名的是重复品，删不删由人决定。
    if (Test-Path -LiteralPath $dest) {
        return [pscustomobject]@{ Ok = $false; NewName = $newName; Error = ('already have ' + $newName); Duplicate = $true }
    }

    try {
        Rename-Item -LiteralPath $Hit.File.FullName -NewName $newName -ErrorAction Stop
        return [pscustomobject]@{ Ok = $true; NewName = $newName; Error = ''; Duplicate = $false }
    } catch {
        return [pscustomobject]@{ Ok = $false; NewName = ''; Error = $_.Exception.Message; Duplicate = $false }
    }
}

# A sidecar's bytes stored under a photo's name are a duplicate of the .AAE that
# already sits beside it. Nothing can be fetched for that name -- the device has
# no photo there -- so say what it is instead of retrying it every run.
# 把边车文件的内容存成照片名，等于旁边那个 .AAE 又存了一份。那个名字在设备上根本
# 没有照片，重取永远不会成功，所以直接说明它是什么，别再每次白试一遍。
function Get-DuplicateSidecar {
    param([object]$Hit)

    if ($Hit.Actual -ne 'xml') { return '' }

    $dir  = [System.IO.Path]::GetDirectoryName($Hit.File.FullName)
    $stem = [System.IO.Path]::GetFileNameWithoutExtension($Hit.File.Name)
    foreach ($ext in @('.AAE', '.aae')) {
        $sib = Join-Path $dir ($stem + $ext)
        if (-not (Test-Path -LiteralPath $sib)) { continue }
        $sibItem = Get-Item -LiteralPath $sib
        if ($sibItem.Length -ne $Hit.File.Length) { continue }
        try {
            $h1 = (Get-FileHash -LiteralPath $sib -Algorithm SHA256).Hash
            $h2 = (Get-FileHash -LiteralPath $Hit.File.FullName -Algorithm SHA256).Hash
            if ($h1 -eq $h2) { return $sibItem.Name }
        } catch {
            continue
        }
    }
    return ''
}

# Re-fetch exactly one file by name into a temp folder, check what came back,
# and only then put it in place. One file per copier run on purpose: asking for
# several at once is what paired the wrong name with the wrong bytes, so the
# repair must not repeat that.
# 按名字只重取一个文件到临时目录，确认内容对了再放回原位。刻意一次只跑一个文件：
# 当初正是「一次要多个」把名字和数据流配错了，修复不能重蹈覆辙。
function Repair-MismatchedFile {
    param(
        [string]$CopierPath,
        [string]$DeviceName,
        [string]$Source,
        [object]$Hit
    )

    $folder = $Hit.Folder
    $name   = $Hit.File.Name
    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('ifp_fix_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $ok = $false
    $err = ''

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        New-Item -ItemType Directory -Path $tmp -Force | Out-Null

        $argList = @(
            'download-files',
            '-n', $DeviceName,
            '-s', $Source,
            '-t', $tmp,
            '-r',
            '-se', 'false',
            '-sf', ('^' + [regex]::Escape($folder) + '$'),
            '-f', ('^' + [regex]::Escape($name) + '$')
        )

        $lines = @()
        try {
            $lines = @(& $CopierPath @argList 2>&1 | ForEach-Object { "$_" })
        } catch {
            $err = $_.Exception.Message
        }

        $got = Join-Path (Join-Path $tmp $folder) $name
        if (Test-Path -LiteralPath $got) {
            $kind = Get-FileContentKind -Path $got
            $len = (Get-Item -LiteralPath $got).Length
            if ($kind -eq $Hit.Expected -and $len -gt 0) {
                # Replace only after the fetched copy checks out: overwriting
                # first and verifying later destroys the original when the fetch
                # is bad.
                # 先校验再替换：先覆盖再校验，一旦取回的是坏内容，原文件也没了。
                Move-Item -LiteralPath $got -Destination $Hit.File.FullName -Force
                $ok = ((Get-FileContentKind -Path $Hit.File.FullName) -eq $Hit.Expected)
                if (-not $ok) { $err = 'replaced file still mismatches' }
            } else {
                $err = ('fetched content is ' + $kind + ', expected ' + $Hit.Expected)
            }
        } else {
            $hitLine = @($lines | Where-Object { $_ -match 'ERROR|FAILED|Exception|no name' } | Select-Object -First 1)
            if ($hitLine.Count -gt 0) { $err = $hitLine[0] } else { $err = 'device returned no file' }
        }
    } catch {
        $err = $_.Exception.Message
    } finally {
        $ErrorActionPreference = $prevEap
        if (Test-Path -LiteralPath $tmp) {
            Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    return [pscustomobject]@{ Ok = $ok; Error = $err }
}

# Check one batch and repair what can be repaired.
# 校验一个批次，能修的都修掉。
function Repair-BatchContent {
    param(
        [string]$CopierPath,
        [string]$DeviceName,
        [string]$Source,
        [string]$Destination,
        [string]$FilterRegex,
        [string]$Label
    )

    $bad = @(Get-MismatchedFiles -Root $Destination -FilterRegex $FilterRegex)
    if ($bad.Count -eq 0) {
        return [pscustomobject]@{ Found = 0; Repaired = 0; Renamed = 0; Left = @() }
    }

    Write-Warn (T ('内容校验：' + $Label + ' 有 ' + $bad.Count + ' 个文件的头字节和扩展名不符') ('Content check: ' + $bad.Count + ' file(s) in ' + $Label + ' hold data that does not match their extension'))

    $repaired = 0
    $renamed = 0
    $left = @()
    $i = 0
    foreach ($h in $bad) {
        $i++
        Write-Host ('    [' + $i + '/' + $bad.Count + '] ' + $h.Folder + '\' + $h.File.Name + '  ' + $h.Actual + ' -> ' + $h.Expected) -ForegroundColor DarkGray

        # Real image, wrong name: renaming is lossless and needs no device trip.
        # 内容是真图片、只是名字错，改名即可，无损也不用再碰设备。
        $ren = Rename-ToActualExtension -Hit $h
        if ($ren.Ok) {
            $renamed++
            Write-Ok (T ('改名：' + $h.File.Name + ' -> ' + $ren.NewName + '（内容本来就是 ' + $h.Actual + '）') ('Renamed ' + $h.File.Name + ' -> ' + $ren.NewName + ' (the data was ' + $h.Actual + ' all along)'))
            continue
        }

        # Sidecar bytes under a photo's name: duplicate, nothing to fetch.
        # 边车内容占了照片的名字：重复品，没有东西可取。
        $dup = Get-DuplicateSidecar -Hit $h
        if (-not $dup -and $ren.Duplicate) { $dup = $ren.NewName }
        if ($dup) {
            $left += [pscustomobject]@{
                folder   = $h.Folder
                file     = $h.File.Name
                size     = $h.File.Length
                actual   = $h.Actual
                expected = $h.Expected
                note     = ('duplicate of ' + $dup + ' (identical bytes, safe to delete)')
            }
            continue
        }

        $r = Repair-MismatchedFile -CopierPath $CopierPath -DeviceName $DeviceName -Source $Source -Hit $h
        if ($r.Ok) {
            $repaired++
        } else {
            $left += [pscustomobject]@{
                folder   = $h.Folder
                file     = $h.File.Name
                size     = $h.File.Length
                actual   = $h.Actual
                expected = $h.Expected
                note     = $r.Error
            }
        }
    }

    if ($renamed -gt 0) {
        Write-Ok (T ('按内容改名 ' + $renamed + ' 个，扩展名和实际格式现在一致了') ($renamed.ToString() + ' file(s) renamed to match their real format'))
    }
    if ($repaired -gt 0) {
        Write-Ok (T ('按名字重取修好 ' + $repaired + ' 个') ($repaired.ToString() + ' file(s) re-fetched by name and repaired'))
    }
    if ($left.Count -gt 0) {
        Write-Warn (T ('仍有 ' + $left.Count + ' 个修不好，已记入异常清单') ($left.Count.ToString() + ' file(s) still wrong; logged'))
    }

    return [pscustomobject]@{ Found = $bad.Count; Repaired = $repaired; Renamed = $renamed; Left = $left }
}

function Export-ContentIssues {
    param([string]$Destination, [object[]]$Issues)

    if (-not $Issues -or $Issues.Count -eq 0) { return '' }
    $path = Join-Path $Destination ('_异常文件清单_' + (Get-Date -Format 'yyyyMMdd') + '.csv')
    try {
        $Issues | Export-Csv -LiteralPath $path -NoTypeInformation -Encoding UTF8
        return $path
    } catch {
        return ''
    }
}

# ------------------------------------------------------------------
#  iCloud pending / 原图还在 iCloud
# ------------------------------------------------------------------
# A zero-byte file that is still zero after the delete-and-re-pull pass is not
# a transfer problem. The device lists the entry but hands over nothing,
# because the original was uploaded to iCloud and evicted from the phone. No
# flag, retry or cable on this side changes that: the phone has to download the
# original first. So such files are recorded by name, removed from disk (a
# 0-byte file is worse than a missing one -- the copier skips it forever by
# name), and retried by name on the next run.
# 0 字节文件在「删掉重拉」之后仍然是 0 字节，就不是传输问题。设备列着这个条目，
# 却什么都交不出来，因为原图传到 iCloud 后已经从手机上清掉了。这边的任何开关、
# 重试、换线都改变不了：必须让手机先把原图下回来。所以这些文件按名字记下来，
# 从磁盘上删掉（0 字节文件比缺文件更糟 —— 复制工具会按名字永远跳过它），
# 下次运行时按名字重试。

function Write-PhoneTips {
    param([switch]$Cloud)

    Write-Host ''
    Write-Host ('  ' + (T '手机上的设置（照着点一遍，以后就不用再猜）' 'Phone settings (check once, then stop guessing)')) -ForegroundColor Cyan
    Write-Host ('  ' + ('-' * 68)) -ForegroundColor DarkGray

    Write-Host ('   ' + (T '① 传原片' '1) Send originals')) -ForegroundColor White
    Write-Note (T '设置 > 照片 > 滑到底「传输到 Mac 或 PC」> 选「保留原件」' 'Settings > Photos > Transfer to Mac or PC > Keep Originals')
    Write-Note (T '选「自动」时，iOS 会先把 HEIC 转成 JPG 再交给电脑；转换失败就落成一个 0 字节的空文件。' 'On "Automatic", iOS converts HEIC to JPG before handing it over; a failed conversion lands as a 0-byte file.')

    Write-Host ('   ' + (T '② 下原图' '2) Download originals')) -ForegroundColor White
    Write-Note (T '设置 > 照片 > 选「下载并保留原件」（不要用「优化 iPhone 存储空间」）' 'Settings > Photos > Download and Keep Originals (not Optimize iPhone Storage)')
    Write-Note (T '选「优化」时旧照片的原图只存在 iCloud，手机上只有缩略图，电脑连上去也取不到 —— 就是本脚本单独列出来的那一批。' 'With "Optimize", older originals live only in iCloud and the phone holds a thumbnail; a PC cannot pull them. Those are the files listed separately.')

    Write-Host ('   ' + (T '③ 数据线' '3) The cable')) -ForegroundColor White
    Write-Note (T '插上线后手机会弹「要信任此电脑吗？」> 点「信任」并输入锁屏密码；没弹就拔掉重插一次。' 'On plugging in, the phone asks "Trust This Computer?" > tap Trust and enter the passcode. No prompt? Unplug and plug again.')
    Write-Note (T '拉取期间手机要保持解锁、别锁屏、别拔线。想省事：设置 > 显示与亮度 > 自动锁定 >「永不」。' 'Keep it unlocked and connected while running. Easiest: Settings > Display & Brightness > Auto-Lock > Never.')
    Write-Note (T '直插机箱后面的 USB 口，别过 hub 或延长线：接触不良的表现就是中途掉线、留下一堆 0 字节文件。' 'Plug straight into a rear USB port, not a hub or extension: a flaky contact shows up as mid-transfer drops and 0-byte files.')

    if ($Cloud) {
        Write-Host ''
        Write-Host ('   ' + (T '☁ 本次有原图还没出 iCloud' 'Cloud: some originals never left iCloud')) -ForegroundColor Yellow
        Write-Note (T '做完 ② 后，在手机「照片」里翻到那些老照片，等转圈把原图下载完（连 Wi-Fi 更快）。' 'After step 2, scroll to those older pictures in Photos and wait for the spinner to finish (Wi-Fi is faster).')
        Write-Note (T '下完重新运行本脚本：它只按名字补这几个文件，不会整月重拉。' 'Then re-run this script: it re-fetches only those names, not whole months.')
    }

    Write-Host ('  ' + ('-' * 68)) -ForegroundColor DarkGray
}

function Export-CloudPending {
    param([string]$Destination, [object[]]$Items)

    if (-not $Items -or $Items.Count -eq 0) { return '' }
    $path = Join-Path $Destination ('_iCloud待下载_' + (Get-Date -Format 'yyyyMMdd') + '.csv')
    try {
        $Items | Export-Csv -LiteralPath $path -NoTypeInformation -Encoding UTF8
        return $path
    } catch {
        return ''
    }
}

# Fetch one named file the phone previously could not hand over.
# 按名字重取一个上次没能交出来的文件。
function Fetch-CloudFile {
    param(
        [string]$CopierPath,
        [string]$DeviceName,
        [string]$Source,
        [string]$Destination,
        [string]$Folder,
        [string]$Name
    )

    $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('ifp_cloud_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $ok = $false
    $err = ''

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        New-Item -ItemType Directory -Path $tmp -Force | Out-Null

        $argList = @(
            'download-files',
            '-n', $DeviceName,
            '-s', $Source,
            '-t', $tmp,
            '-r',
            '-se', 'false',
            '-sf', ('^' + [regex]::Escape($Folder) + '$'),
            '-f', ('^' + [regex]::Escape($Name) + '$')
        )
        try {
            $null = @(& $CopierPath @argList 2>&1 | ForEach-Object { "$_" })
        } catch {
            $err = $_.Exception.Message
        }

        $got = Join-Path (Join-Path $tmp $Folder) $Name
        if (Test-Path -LiteralPath $got) {
            $len  = (Get-Item -LiteralPath $got).Length
            $kind = Get-FileContentKind -Path $got
            $want = Get-ExpectedContentKind -Path $Name
            if ($len -gt 0 -and (-not $want -or $kind -eq $want)) {
                $dir = Join-Path $Destination $Folder
                if (-not (Test-Path -LiteralPath $dir)) {
                    New-Item -ItemType Directory -Path $dir -Force | Out-Null
                }
                Move-Item -LiteralPath $got -Destination (Join-Path $dir $Name) -Force
                $ok = $true
            } else {
                $err = ('came back ' + $len + ' byte(s) / ' + $kind)
            }
        } elseif (-not $err) {
            $err = 'device returned nothing'
        }
    } catch {
        $err = $_.Exception.Message
    } finally {
        $ErrorActionPreference = $prevEap
        if (Test-Path -LiteralPath $tmp) {
            Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    return [pscustomobject]@{ Ok = $ok; Error = $err }
}

# Try every file that was left behind in iCloud, one process per file.
# 对每个留在 iCloud 里的文件单独试一次，一个进程只取一个文件。
function Invoke-CloudRetry {
    param(
        [object]$State,
        [string]$CopierPath,
        [string]$DeviceName,
        [string]$Source,
        [string]$Destination
    )

    $tried = 0
    $restored = 0
    $still = New-Object System.Collections.ArrayList
    if (-not $State -or -not $State.PSObject.Properties['batches']) {
        return [pscustomobject]@{ Tried = 0; Restored = 0; Still = @() }
    }

    foreach ($prop in @($State.batches.PSObject.Properties)) {
        $key = $prop.Name
        $v = Get-BatchState -State $State -Key $key
        if (-not $v) { continue }

        $pend = @($v.cloud | Where-Object { "$_" })
        if ($pend.Count -eq 0) { continue }

        $keep = New-Object System.Collections.ArrayList
        foreach ($entry in $pend) {
            $folder = ''
            $name = ''
            if ("$entry" -match '^(.*)\\([^\\]+)$') {
                $folder = $Matches[1]
                $name = $Matches[2]
            }
            if (-not $folder -or -not $name) { continue }

            # Something already put it back: just drop the mark.
            # 已经补回来了：直接把标记去掉。
            $local = Join-Path (Join-Path $Destination $folder) $name
            if ((Test-Path -LiteralPath $local) -and ((Get-Item -LiteralPath $local).Length -gt 0)) {
                $restored++
                continue
            }

            $tried++
            Write-Host ('    [' + $tried + '] ' + $folder + '\' + $name) -ForegroundColor DarkGray
            $r = Fetch-CloudFile -CopierPath $CopierPath -DeviceName $DeviceName -Source $Source `
                                 -Destination $Destination -Folder $folder -Name $name
            if ($r.Ok) {
                $restored++
                Write-Ok (T ('补回来了：' + $name) ('Recovered ' + $name))
            } else {
                [void]$keep.Add($entry)
                [void]$still.Add([pscustomobject]@{
                    batch  = $key
                    file   = $entry
                    reason = $r.Error
                })
            }
        }
        $v.cloud = @($keep)
    }

    return [pscustomobject]@{ Tried = $tried; Restored = $restored; Still = @($still) }
}

# Wipe the local copy of one batch before a (re)try.
#
# Why: a dropped MTP session leaves files that exist but are only half written.
# The copier skips anything whose name already exists, so on the next pass those
# files are never looked at again -- a batch can report 100/100 and still hold a
# truncated photo. Starting every attempt from an empty folder is the only way to
# make the counts mean something.
#
# Scope is deliberately narrow: direct children of $Root only, and the name must
# match the batch regex. Nothing outside the destination is reachable, and no
# other batch is reachable either.
#
# 每次（重）试前清空该批次的本地目录。
#
# 原因：MTP 会话断开后会留下「名字在、内容只写了一半」的文件，而复制工具只要
# 看到同名文件就跳过，这些文件此后永远不会再被读取 —— 一批可以报 100/100 却
# 藏着半张照片。让每次尝试都从空目录开始，是让这些计数变得可信的唯一办法。
#
# 范围刻意收得很窄：只动 $Root 的直接子目录，且名字必须匹配批次正则。碰不到
# 目标目录以外的任何东西，也碰不到别的批次的任何东西。
#
# Returns the number of folders that could not be removed. Non-zero means this
# batch must not be attempted: the leftovers would be skipped and counted as
# complete.
# 返回删不掉的文件夹数量。非零表示这一批不能继续尝试：残留文件会被跳过，并被
# 计入「已完成」。
function Remove-BatchFolders {
    param(
        [string]$Root,
        [string]$FilterRegex,
        [string]$Label
    )

    if (-not (Test-Path -LiteralPath $Root)) { return 0 }

    $targets = @()
    foreach ($d in (Get-ChildItem -LiteralPath $Root -Directory -ErrorAction SilentlyContinue)) {
        if ($d.Name -like '.*') { continue }
        if ($d.Name -notmatch $FilterRegex) { continue }
        $targets += $d
    }
    if ($targets.Count -eq 0) { return 0 }

    # Measure first so the message states the real cost. Walking metadata over a
    # few tens of GB takes well under a second.
    # 先量一遍，让提示说出真实代价。几十 GB 的元数据遍历远不到一秒。
    $files = 0
    $bytes = 0
    foreach ($d in $targets) {
        foreach ($f in (Get-ChildItem -LiteralPath $d.FullName -File -Recurse -ErrorAction SilentlyContinue)) {
            $files++
            $bytes += $f.Length
        }
    }

    if ($files -gt 0) {
        $msg = T ('整批重来 ' + $Label + '：清空本地 ' + $targets.Count + ' 个文件夹 / ' + $files + ' 个文件 / ' + (Format-Bytes $bytes)) ('Restarting ' + $Label + ': wiping ' + $targets.Count + ' local folder(s), ' + $files + ' file(s), ' + (Format-Bytes $bytes))
        Write-Warn $msg
    }

    $failed = 0
    foreach ($d in $targets) {
        try {
            Remove-Item -LiteralPath $d.FullName -Recurse -Force -ErrorAction Stop
        } catch {
            $failed++
            Write-Warn (T ('删不掉：' + $d.FullName) ('Could not delete: ' + $d.FullName))
        }
    }
    return $failed
}

# ============================================================
#  Device folder enumeration / 设备文件夹枚举
# ============================================================

# A filter that matches nothing makes the tool walk every DCIM subfolder and
# print each name while copying zero bytes. That is by far the cheapest way to
# learn what the device actually exposes — about half a second for 52 folders.
# 用一个匹配不到任何东西的过滤器，工具会把每个 DCIM 子文件夹走一遍、只打印名字、
# 不复制任何字节。这是了解设备实际暴露了什么的最便宜方式：52 个文件夹约半秒。
function Get-DeviceFolders {
    param(
        [string]$CopierPath,
        [string]$DeviceName,
        [string]$SourcePath
    )

    $probe = Join-Path ([System.IO.Path]::GetTempPath()) ('ifp_probe_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    $found = New-Object System.Collections.ArrayList
    $announced = -1
    $ok = $false
    $err = ''

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        New-Item -ItemType Directory -Path $probe -Force | Out-Null

        $argList = @(
            'download-files',
            '-n', $DeviceName,
            '-s', $SourcePath,
            '-t', $probe,
            '-r',
            '-sf', '^ifp_no_such_folder$'
        )

        & $CopierPath @argList 2>&1 | ForEach-Object {
            $line = "$_"
            if ($line -match '^Found (\d+) subfolders') {
                $announced = [int]$Matches[1]
                return
            }
            if ($line -match 'Skipping subfolder:\s*(.+?)\s*$') {
                [void]$found.Add($Matches[1])
                return
            }
            if ($line -match 'ERROR:|error:|Transient device error|no device') {
                $err = $line.Trim()
                return
            }
        }
        $ok = $true
    } catch {
        $err = $_.Exception.Message
    } finally {
        $ErrorActionPreference = $prevEap
        if (Test-Path -LiteralPath $probe) {
            Remove-Item -LiteralPath $probe -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    return [pscustomobject]@{
        Ok        = $ok
        Folders   = @($found)
        Count     = $found.Count
        Announced = $announced
        Error     = $err
    }
}

# Old iPhone exports used 100APPLE / 101APPLE ... instead of YYYYMM_x. Both the
# month path and the year-fallback path test against this one pattern, so
# "-IncludeLegacy" means the same thing everywhere and can never sweep up an
# unrelated folder that happens to sit next to DCIM (Downloads, PhotoData...).
# 老式 iPhone 导出目录是 100APPLE / 101APPLE 这种。月份路径和年份回退路径共用
# 同一个模式，"-IncludeLegacy" 的含义才一致，也不会顺手把 DCIM 旁边的无关目录
#（Downloads、PhotoData 之类）一起拉下来。
$script:LegacyFolderRegex = '^\d{3}[A-Z]+$'

# Collapse "202504_a" and "202504_b" into one month bucket. Anything that is not
# in YYYYMM_x form (legacy 100APPLE, for instance) becomes its own bucket so no
# folder can silently disappear from the list.
# 把 "202504_a" 和 "202504_b" 归到同一个年月桶。不是 YYYYMM_x 形式的（例如老式
# 100APPLE）单独成桶，保证不会有文件夹从列表里悄悄消失。
function Group-FoldersByMonth {
    param([string[]]$Folders)

    $map = @{}
    $order = New-Object System.Collections.ArrayList

    foreach ($f in $Folders) {
        if ($f -match '^(\d{4})(\d{2})_[a-z]$') {
            $key   = $Matches[1] + $Matches[2]
            $year  = [int]$Matches[1]
            $month = [int]$Matches[2]
        } else {
            $key   = $f
            $year  = 9999      # legacy buckets sort last / 老式目录排在最后
            $month = 0
        }

        if (-not $map.ContainsKey($key)) {
            $map[$key] = [pscustomobject]@{
                Key     = $key
                Year    = $year
                Month   = $month
                Folders = New-Object System.Collections.ArrayList
            }
            [void]$order.Add($key)
        }
        [void]$map[$key].Folders.Add($f)
    }

    $list = @()
    foreach ($k in $order) {
        $item = $map[$k]
        $list += [pscustomobject]@{
            Key     = $item.Key
            Year    = $item.Year
            Month   = $item.Month
            Folders = @($item.Folders)
        }
    }

    return @($list | Sort-Object -Property Year, Month, Key)
}

# One line per year keeps 50+ months readable without turning it into a table.
# 一年一行，50 多个月份也不会撑成一张难读的大表。
function Write-MonthList {
    param([object[]]$Groups)

    $byYear = [ordered]@{}
    foreach ($g in $Groups) {
        $y = if ($g.Year -ge 9999) { 'other' } else { $g.Year.ToString() }
        if (-not $byYear.Contains($y)) { $byYear[$y] = New-Object System.Collections.ArrayList }
        # Mark months backed by more than one folder, so "202504(a,b)" hints that
        # the month is split across suffixes.
        # 该年月有多个后缀文件夹时标出来，例如 202504(a,b)。
        $text = $g.Key
        if ($g.Folders.Count -gt 1) {
            $suffixes = @()
            foreach ($f in $g.Folders) {
                if ($f -match '_([a-z])$') { $suffixes += $Matches[1] } else { $suffixes += $f }
            }
            $text = $g.Key + '(' + ($suffixes -join ',') + ')'
        }
        [void]$byYear[$y].Add($text)
    }

    # A year with twelve months runs past 80 columns on a default console and
    # wraps mid-token, which makes the list look broken. Wrap it ourselves and
    # indent the continuation to sit under the month column.
    # 某年有 12 个月时会超过 80 列，终端会在半个词中间折行，看起来像坏掉了。
    # 自己折行，续行缩进到月份列下方。
    $indent = '  '
    $cont = ' ' * 9
    $maxWidth = 68

    Write-Host ''
    Write-Host ('  ' + (T '设备上的年月' 'Months on the device')) -ForegroundColor White
    Write-Host ('  ' + ('-' * $maxWidth)) -ForegroundColor DarkGray

    foreach ($y in $byYear.Keys) {
        $line = ($indent + $y).PadRight(9)
        $first = $true
        foreach ($text in $byYear[$y]) {
            if ($first) {
                $line += $text
                $first = $false
                continue
            }
            if (($line.Length + 2 + $text.Length) -gt $maxWidth) {
                Write-Host $line
                $line = $cont + $text
            } else {
                $line += '  ' + $text
            }
        }
        Write-Host $line
    }

    Write-Host ('  ' + ('-' * $maxWidth)) -ForegroundColor DarkGray
}

# Accepts everything a user might reasonably type: all, 202504, 202504,202505,
# 202504-202507, 2025, 2025-04, or a legacy folder name. Unknown tokens are
# reported back instead of being dropped in silence.
# 接受用户可能输入的几种写法：all、202504、202504,202505、202504-202507、2025、
# 2025-04，或老式文件夹名。无法识别的 token 会回报，绝不静默丢弃。
function Resolve-MonthTokens {
    param(
        [string[]]$Tokens,
        [object[]]$Groups
    )

    $allKeys = @()
    foreach ($g in $Groups) { $allKeys += $g.Key }

    $keys = New-Object System.Collections.ArrayList
    $bad = New-Object System.Collections.ArrayList
    $wantAll = $false

    foreach ($raw in $Tokens) {
        if (-not $raw) { continue }
        # Split on commas and whitespace so -Months "202504, 202505" works too
        # 逗号和空格都当分隔符，所以 -Months "202504, 202505" 也能用
        foreach ($token in ($raw -split '[,;\s]+')) {
            $t = $token.Trim()
            if (-not $t) { continue }

            if ($t -match '^(all|a|\*|全部)$') { $wantAll = $true; continue }

            # Range: 202504-202507
            if ($t -match '^(\d{6})\s*[-~]\s*(\d{6})$') {
                $lo = $Matches[1]; $hi = $Matches[2]
                if ($lo -gt $hi) { $swap = $lo; $lo = $hi; $hi = $swap }
                $hit = $false
                foreach ($k in $allKeys) {
                    if ($k -match '^\d{6}$' -and $k -ge $lo -and $k -le $hi) {
                        [void]$keys.Add($k); $hit = $true
                    }
                }
                if (-not $hit) { [void]$bad.Add($t) }
                continue
            }

            # YYYY-MM  →  YYYYMM
            if ($t -match '^\d{4}-\d{2}$') { $t = $t -replace '-', '' }

            # Bare year: every month of that year
            if ($t -match '^\d{4}$') {
                $hit = $false
                foreach ($k in $allKeys) {
                    if ($k -match '^\d{6}$' -and $k.Substring(0, 4) -eq $t) {
                        [void]$keys.Add($k); $hit = $true
                    }
                }
                if (-not $hit) { [void]$bad.Add($token.Trim()) }
                continue
            }

            # Exact month, or an exact legacy folder name
            if ($allKeys -contains $t) {
                [void]$keys.Add($t)
                continue
            }

            [void]$bad.Add($token.Trim())
        }
    }

    if ($wantAll) { $keys = New-Object System.Collections.ArrayList; foreach ($k in $allKeys) { [void]$keys.Add($k) } }

    return [pscustomobject]@{
        Keys     = @($keys | Select-Object -Unique)
        NotFound = @($bad)
        WantAll  = $wantAll
    }
}

# Interactive picker. Empty input means all, matching what most people want on
# a first run.
# 交互式选择。直接回车等于全部，这也符合首次使用时多数人的选择。
function Read-MonthSelection {
    param(
        [object[]]$Groups,
        [string]$Default = 'all'
    )

    while ($true) {
        Write-Host ''
        $prompt = '  ' + (T '拉取范围（回车=全部；或输入 202504、202504,202505、2025、202504-202507）: ' 'Which months? (Enter = all; or 202504, 202504,202505, 2025, 202504-202507): ')
        $raw = Read-Host -Prompt $prompt
        if ($null -eq $raw) { return @($Default) }
        $raw = $raw.Trim()
        if ($raw -eq '') { return @($Default) }

        $res = Resolve-MonthTokens -Tokens @($raw) -Groups $Groups
        if ($res.NotFound.Count -gt 0) {
            Write-Warn (T ('无法识别：' + ($res.NotFound -join ', ')) ('Not recognised: ' + ($res.NotFound -join ', ')))
            Write-Note (T '按上面列出的年月原样输入，例如 202504。' 'Type a month exactly as listed above, e.g. 202504.')
            continue
        }
        if ($res.Keys.Count -eq 0) {
            Write-Warn (T '没有匹配到任何月份，请重新输入。' 'That matched no months, try again.')
            continue
        }
        return @($res.Keys)
    }
}

# ============================================================
#  Banner / 标题
# ============================================================
Write-Host ''
Write-Host '  Pull-PhonePhotos  ·  MTP photo puller' -ForegroundColor White
Write-Host '  从手机拉取全部照片和视频' -ForegroundColor DarkGray
Write-Rule

# ============================================================
#  Step 1: tools / 第一步：工具
# ============================================================
Write-Step (T '[1/6] 检查运行环境' '[1/6] Checking prerequisites')

$copier = Find-Copier
if (-not $copier) {
    Write-Err (T '找不到 MediaDeviceCopier.exe' 'MediaDeviceCopier.exe not found')
    Write-Note (T '请从下面的地址自行下载，放进 .\tools\ 或脚本同目录。' 'Download it from the link below into .\tools\, or put it next to this script.')
    Write-Note (T '下载：https://github.com/drittich/media-device-copier/releases' 'Download: https://github.com/drittich/media-device-copier/releases')
    Write-Note (T '需要 .NET 10 桌面运行时：https://dotnet.microsoft.com/download/dotnet/10.0' 'Needs the .NET 10 desktop runtime: https://dotnet.microsoft.com/download/dotnet/10.0')
    Wait-Exit; return
}
Write-Ok (T ('工具：' + $copier) ('Tool: ' + $copier))

$runtime = Initialize-DotNet
if ($runtime -eq 'missing') {
    Write-Err (T '缺少 .NET 10 桌面运行时' 'The .NET 10 desktop runtime is missing')
    Write-Note (T '在 PowerShell 里执行下面两行即可安装到用户目录（无需管理员）：' 'Run these two lines in PowerShell, no admin needed:')
    Write-Host ''
    Write-Host '    Invoke-WebRequest https://dot.net/v1/dotnet-install.ps1 -OutFile $env:TEMP\dotnet-install.ps1' -ForegroundColor Yellow
    Write-Host '    & $env:TEMP\dotnet-install.ps1 -Runtime windowsdesktop -Channel 10.0 -InstallDir "$env:LOCALAPPDATA\dotnet10" -NoPath' -ForegroundColor Yellow
    Write-Host '    & $env:TEMP\dotnet-install.ps1 -Runtime dotnet -Channel 10.0 -InstallDir "$env:LOCALAPPDATA\dotnet10" -NoPath' -ForegroundColor Yellow
    Write-Host ''
    Wait-Exit; return
}
if ($runtime -like 'user-local:*') {
    Write-Ok (T '运行时：用户目录 .NET 10' 'Runtime: user-local .NET 10')
} else {
    Write-Ok (T '运行时：系统 .NET 10' 'Runtime: system .NET 10')
}

# ============================================================
#  Step 2: destination / 第二步：目标目录
# ============================================================
Write-Step (T '[2/6] 选择目标目录' '[2/6] Choosing the destination')

if (-not $Destination) {
    Write-Note (T '照片会按原样落地到这个目录（不会覆盖、不会改名）。' 'Files land here as-is: nothing is overwritten or renamed.')
    $Destination = Read-AnyPath -PromptText ('  ' + (T '目标目录（可直接拖入窗口）: ' 'Destination folder (drag it in): '))
    if (-not $Destination) { Wait-Exit; return }
}

$Destination = $Destination.TrimEnd('\', '/')
# "E:\" must stay "E:\". Bare "E:" means "the current directory on E:", not the
# root, and the copier would then write to wherever that happens to point.
# "E:\" 不能被削成 "E:"——后者是「E 盘的当前目录」而不是根目录，
# 工具会写到一个完全不确定的位置去。
if ($Destination -match '^[A-Za-z]:$') { $Destination += '\' }
if (-not (Test-Path -LiteralPath $Destination)) {
    New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    Write-Ok (T ('已创建：' + $Destination) ('Created: ' + $Destination))
} else {
    Write-Ok (T ('使用现有目录：' + $Destination) ('Using: ' + $Destination))
}

$drive = (Get-Item -LiteralPath $Destination).PSDrive
if ($drive) {
    $freeGB = [math]::Round($drive.Free / 1GB, 1)
    Write-Note (T ('该盘剩余空间：' + $freeGB + ' GB') ('Free space: ' + $freeGB + ' GB'))
    if ($freeGB -lt 5) {
        Write-Warn (T '剩余空间偏少，照片可能放不下。' 'Low free space, the pull may not fit.')
    }
}

# ============================================================
#  Step 3: device / 第三步：设备
# ============================================================
Write-Step (T '[3/6] 连接设备' '[3/6] Finding the device')

$deviceName = Select-Device -CopierPath $copier -Wanted $Device
if (-not $deviceName) { Wait-Exit; return }

# ============================================================
#  Step 4: plan / 第四步：批次计划
# ============================================================
Write-Step (T '[4/6] 生成批次计划' '[4/6] Building the batch plan')

if ($StartYear -lt 2000) { $StartYear = 2000 }
$currentYear = (Get-Date).Year
if ($StartYear -gt $currentYear) { $StartYear = $currentYear }

$state = Read-State -Root $Destination
# Both of these must be Add-Member: a plain assignment to a property the JSON
# object does not have throws, so any older state file missing these keys would
# kill the script on startup with an unreadable error.
# 这两行必须用 Add-Member：给 JSON 对象上不存在的属性直接赋值会抛异常，
# 任何缺少这两个字段的旧 state 文件都会让脚本一启动就崩，报错还看不懂。
$state | Add-Member -NotePropertyName device -NotePropertyValue $deviceName -Force
$state | Add-Member -NotePropertyName source -NotePropertyValue $Source -Force

# -OnlyYear is kept as a shorthand for "every month of that year".
# -OnlyYear 保留为「该年全部月份」的简写。
$monthTokens = @($Months)
if ($monthTokens.Count -eq 0) {
    if ($OnlyYear -gt 0) { $monthTokens = @($OnlyYear.ToString()) }
} elseif ($OnlyYear -gt 0) {
    # Silently dropping one of two conflicting range options is how people end up
    # pulling the wrong thing and not noticing until the disk fills up.
    # 两个范围参数冲突时静默丢掉一个，用户会拉错东西还不自知。
    Write-Warn (T '-Months 已指定，-OnlyYear 被忽略。' '-Months wins; -OnlyYear ignored.')
}

Write-Note (T '正在读取设备上的文件夹…' 'Reading the folder list off the device...')
$scan = Get-DeviceFolders -CopierPath $copier -DeviceName $deviceName -SourcePath $Source

# Android mounts its storage as "Internal shared storage" and keeps the camera
# roll one level down in DCIM, so an iPhone-shaped default comes back empty.
# Retry once with the DCIM path before falling back to the year sweep.
# 安卓的存储叫 "Internal shared storage"，相册还在下面一层 DCIM，
# 用 iPhone 那套默认值会读不到东西。回退到按年遍历之前，先按 DCIM 试一次。
if ((-not $scan.Ok -or $scan.Count -eq 0) -and $Source -eq 'Internal Storage') {
    $altSource = 'Internal Storage\DCIM'
    Write-Note (T ('换一个源目录再试：' + $altSource) ('Retrying with source: ' + $altSource))
    $scanAlt = Get-DeviceFolders -CopierPath $copier -DeviceName $deviceName -SourcePath $altSource
    if ($scanAlt.Ok -and $scanAlt.Count -gt 0) {
        $scan = $scanAlt
        $Source = $altSource
        Write-Ok (T ('改用源目录：' + $altSource) ('Source switched to: ' + $altSource))
    }
}

$plan = @()
$rangeText = ''

if ($scan.Ok -and $scan.Count -gt 0) {
    $groups = @(Group-FoldersByMonth -Folders $scan.Folders)

    # -StartYear used to only apply to the year-by-year fallback below, so on a
    # normal run it did nothing at all and every month got listed and pulled.
    # -StartYear 以前只在下面那条按年遍历的回退分支里生效，正常路径等于没写，
    # 结果全部月份照样进计划。
    $dropped = @($groups | Where-Object { $_.Year -lt 9999 -and $_.Year -lt $StartYear })
    if ($dropped.Count -gt 0) {
        $groups = @($groups | Where-Object { -not ($_.Year -lt 9999 -and $_.Year -lt $StartYear) })
        Write-Note (T ('已按 -StartYear ' + $StartYear + ' 忽略 ' + $dropped.Count + ' 个更早的年月') ('Ignoring ' + $dropped.Count + ' month(s) before ' + $StartYear))
    }

    Write-MonthList -Groups $groups

    $monthTotal = @($groups | Where-Object { $_.Year -lt 9999 }).Count
    Write-Note (T ('共 ' + $scan.Count + ' 个文件夹，' + $monthTotal + ' 个年月') (' ' + $scan.Count + ' folder(s), ' + $monthTotal + ' month(s)'))

    if ($monthTokens.Count -gt 0) {
        $sel = Resolve-MonthTokens -Tokens $monthTokens -Groups $groups
    } elseif ($All -or $Yes -or -not $script:Interactive) {
        # -Yes / -All / a non-interactive host all mean "take everything". Say so
        # out loud: someone passing -Yes only to skip the confirmation prompt will
        # otherwise not realise they just queued every month on the device.
        # -Yes / -All / 非交互宿主都等于「全都要」。这里明确说一句：只想跳过
        # 确认提示的人，否则不知道自己刚把设备上所有月份都排进了计划。
        $why = if ($All) { T '-All' '-All' } elseif ($Yes) { T '-Yes' '-Yes' } else { T '非交互运行' 'non-interactive run' }
        Write-Note (T ('未指定范围（' + $why + '），按全部月份处理。') ('No range given (' + $why + '), taking every month.'))
        $sel = Resolve-MonthTokens -Tokens @('all') -Groups $groups
    } else {
        $sel = Resolve-MonthTokens -Tokens @(Read-MonthSelection -Groups $groups) -Groups $groups
    }

    if ($sel.NotFound.Count -gt 0) {
        Write-Warn (T ('这些月份设备上没有，已忽略：' + ($sel.NotFound -join ', ')) ('Not on the device, ignored: ' + ($sel.NotFound -join ', ')))
    }
    if ($sel.Keys.Count -eq 0) {
        Write-Err (T '没有选中任何月份，退出。' 'Nothing selected, exiting.')
        Wait-Exit; return
    }

    foreach ($g in $groups) {
        if ($sel.Keys -notcontains $g.Key) { continue }
        # Legacy buckets are opt-in, and "-All" keeps a narrow edge on purpose: it
        # only picks up real old-style DCIM folders (100APPLE, 101APPLE...). Any
        # other non-YYYYMM_x name -- Downloads, PhotoData, whatever the vendor
        # leaves next to DCIM -- has to be named explicitly with -Months.
        # 老式目录需要显式开启，且 "-All" 的边界很窄：只认真正的老式 DCIM 目录
        #（100APPLE、101APPLE…）。其它非 YYYYMM_x 的名字（Downloads、PhotoData
        # 这类厂商留在 DCIM 旁边的目录）必须在 -Months 里点名才拉。
        if ($g.Year -ge 9999 -and $sel.WantAll) {
            if (-not $IncludeLegacy) { continue }
            $isLegacyName = @($g.Folders | Where-Object { $_ -match $script:LegacyFolderRegex }).Count -gt 0
            if (-not $isLegacyName) {
                Write-Note (T ('跳过非 DCIM 目录：' + $g.Key) ('Skipped non-DCIM folder: ' + $g.Key))
                continue
            }
        }

        $pattern = (($g.Folders | ForEach-Object { [regex]::Escape($_) }) -join '|')
        $plan += [pscustomobject]@{
            Key   = $g.Key
            Regex = ('^(' + $pattern + ')$')
            Label = $g.Key
            Kind  = if ($g.Year -ge 9999) { 'legacy' } else { 'month' }
        }
    }

    # Everything may have been filtered out above (-All -IncludeLegacy on a device
    # whose extra folders are all non-DCIM). Reporting "all batches already done"
    # in that case would be a plain lie, so stop and say why.
    # 上面可能把东西全过滤掉了（设备上的额外目录都不是 DCIM，却给了
    # -All -IncludeLegacy）。这种情况报「所有批次都已完成」是骗人，直接说明原因。
    if ($plan.Count -eq 0) {
        Write-Err (T '没有可拉取的批次。' 'Nothing to pull.')
        Write-Note (T '-All 只认年月和 DCIM 目录，上面那些名字都被排除了：加 -IncludeLegacy 纳入老式 DCIM，或用 -Months 点名。' '-All only takes month and DCIM folders, so the names above were all excluded: add -IncludeLegacy for old DCIM layouts, or name them with -Months.')
        Wait-Exit; return
    }

    if ($sel.WantAll) {
        $rangeText = (T ('全部 ' + $plan.Count + ' 个月') ('all ' + $plan.Count + ' month(s)'))
    } elseif ($plan.Count -le 4) {
        $rangeText = (($plan | ForEach-Object { $_.Key }) -join ', ')
    } else {
        $rangeText = ($plan[0].Key + ' … ' + $plan[-1].Key + (T (' 共 ' + $plan.Count + ' 个月') (' (' + $plan.Count + ' months)')))
    }
} else {
    # Enumeration failed — the device may still be reachable, so fall back to the
    # old year-by-year sweep, which does not depend on knowing the folder list.
    # 枚举失败但设备可能仍可访问时，退回旧的按年份遍历，它不依赖文件夹清单。
    if ($scan.Ok -and $scan.Count -eq 0) {
        # Enumeration worked, the device just has nothing that looks like a DCIM
        # subfolder. Sweeping 17 empty years afterwards just buries the real
        # problem, so name it.
        # 枚举成功但设备上没有像个 DCIM 子文件夹的东西。这时候再空跑 17 个
        # 年份批次只会把真正的问题埋掉，直接把问题点出来。
        Write-Warn (T '设备上没读到任何子文件夹。' 'The device exposed no subfolders at all.')
        Write-Note (T '确认 -Source 是否应为 Internal Storage\DCIM，以及手机上是否允许访问照片。' 'Check whether -Source should be Internal Storage\DCIM, and that photo access is allowed on the phone.')
    } else {
        Write-Warn (T '读不到文件夹清单，改为按年份遍历。' 'Could not read the folder list; falling back to year-by-year.')
    }
    if ($scan.Error) { Write-Note ('  ' + $scan.Error) }

    if ($OnlyYear -gt 0) {
        $plan += [pscustomobject]@{
            Key   = "$OnlyYear"
            Regex = ('^{0}\d{{2}}_[a-z]$' -f $OnlyYear)
            Label = (T ($OnlyYear.ToString() + ' 年') ('' + $OnlyYear))
            Kind  = 'year'
        }
        $rangeText = $OnlyYear.ToString()
    } else {
        for ($y = $StartYear; $y -le $currentYear; $y++) {
            $plan += [pscustomobject]@{
                Key   = "$y"
                Regex = ('^{0}\d{{2}}_[a-z]$' -f $y)
                Label = (T ($y.ToString() + ' 年') ('' + $y))
                Kind  = 'year'
            }
        }
        $rangeText = ('{0} - {1}' -f $StartYear, $currentYear)
    }
    if ($IncludeLegacy) {
        $plan += [pscustomobject]@{
            Key     = 'legacy'
            Regex   = $script:LegacyFolderRegex
            Label   = (T '老式 DCIM（100APPLE…）' 'Legacy DCIM (100APPLE...)')
            Kind    = 'legacy'
        }
    }
}

# -Audit: verify and repair what is already on disk, pull nothing.
#
# A normal run skips every batch whose state says "done", and "done" was decided
# by counting files. So a batch that is complete by count but wrong in content
# would never be looked at again. This is the way back in.
#
# -Audit：只校验和修复已经落盘的内容，不拉取任何东西。
#
# 正常运行时，state 标为 done 的批次全部跳过，而 done 是按文件数量判的。于是
# 「数量够、内容错」的批次永远不会再被看一眼。这个开关就是回头查它的入口。
if ($Audit) {
    Write-Step (T '[审计] 校验已落盘的文件' '[Audit] Checking files already on disk')

    $auditIssues = New-Object System.Collections.ArrayList
    $auditFound = 0
    $auditFixed = 0
    $auditRenamed = 0
    foreach ($b in $plan) {
        $cr = Repair-BatchContent -CopierPath $copier -DeviceName $deviceName -Source $Source `
                                  -Destination $Destination -FilterRegex $b.Regex -Label $b.Label
        $auditFound += $cr.Found
        $auditFixed += $cr.Repaired
        $auditRenamed += $cr.Renamed
        foreach ($x in @($cr.Left)) { [void]$auditIssues.Add($x) }
    }

    Write-Host ''
    if ($auditFound -eq 0) {
        Write-Ok (T '所有文件的内容都与扩展名相符。' 'Every file matches its extension.')
    } else {
        Write-Ok (T ('发现 ' + $auditFound + ' 个不符：改名 ' + $auditRenamed + ' 个、重取修好 ' + $auditFixed + ' 个、未解决 ' + $auditIssues.Count + ' 个') ($auditFound.ToString() + ' mismatch(es): ' + $auditRenamed.ToString() + ' renamed, ' + $auditFixed.ToString() + ' repaired by re-fetch, ' + $auditIssues.Count.ToString() + ' left'))
        $csv = Export-ContentIssues -Destination $Destination -Issues @($auditIssues)
        if ($csv) {
            Write-Note (T ('异常清单：' + $csv) ('Issue list: ' + $csv))
        } else {
            Write-Ok (T '没有遗留问题。' 'Nothing left unresolved.')
        }
    }

    Wait-Exit; return
}


# Runs recorded before the month picker existed stored state per year. Inherit
# those marks so switching to month granularity does not re-copy files that are
# already on disk. The inherited marks stay in memory only: the state file keeps
# recording what was actually pulled, so this mapping is recomputed on every run
# and can never leave stale entries behind.
# 月份选择器出现之前，状态是按年份记录的。继承这些标记，避免改成月粒度后把已经
# 落盘的内容重新拉一遍。继承只在内存里，state 文件仍然只记真实拉取的结果，所以
# 每次运行都会重新推导，不会留下过期条目。
foreach ($b in $plan) {
    # Capture the year into a local right away. Reading $Matches after an
    # intervening call is fragile: any -match inside that call would overwrite it
    # and the inheritance would silently key off the wrong value.
    # 立刻把年份落到局部变量。中间隔一次函数调用再读 $Matches 很脆弱——那个函数
    # 里只要有一处 -match，$Matches 就被覆盖，继承会静默地取错值。
    if ($b.Key -match '^(\d{4})(\d{2})$') { $yearKey = $Matches[1] } else { continue }
    if (Get-BatchState -State $state -Key $b.Key) { continue }
    $old = Get-BatchState -State $state -Key $yearKey
    if ($old -and $old.status -eq 'done') {
        Set-BatchState -State $state -Key $b.Key -Value ([pscustomobject]@{
            status    = 'done'
            expected  = 0
            done      = 0
            copied    = ''
            at        = $old.at
            inherited = $true
        })
    }
}

$doneList = @()
# $runQueue is the only thing the pull loop walks: batches already marked done
# never enter it. Progress has to be measured against this queue, not against
# $plan -- on a resumed run the plan still lists every month, so a counter that
# includes the skipped ones shows [3/49] beside the first batch that actually
# runs and looks stuck.
# $runQueue 是拉取循环唯一遍历的东西：已标记完成的批次根本不会进来。
# 进度必须以它为分母，不能用 $plan —— 断点续传时计划里仍列着全部月份，
# 把跳过的批次算进去，第一个真正在跑的批次就会显示成 [3/49]，像是卡住了。
$runQueue = New-Object System.Collections.ArrayList
foreach ($b in $plan) {
    $st = Get-BatchState -State $state -Key $b.Key
    if ($st -and $st.status -eq 'done' -and -not $Force) {
        $doneList += $b.Key
    } else {
        $null = $runQueue.Add($b)
    }
}

Write-Card -Heading (T '计划' 'Plan') -Rows @(
    [pscustomobject]@{ Label = (T '设备' 'Device'); Value = $deviceName },
    [pscustomobject]@{ Label = (T '源' 'Source'); Value = $Source },
    [pscustomobject]@{ Label = (T '目标' 'Dest'); Value = $Destination },
    [pscustomobject]@{ Label = (T '范围 Range' 'Range'); Value = $rangeText },
    [pscustomobject]@{ Label = (T '待拉取 To pull' 'To pull'); Value = ($runQueue.Count.ToString() + (T ' 个批次' ' batch(es)')); Color = 'Yellow' }
)

if ($doneList.Count -gt 0) {
    $shown = ($doneList | Select-Object -First 6) -join ', '
    if ($doneList.Count -gt 6) { $shown += (T (' … 共 ' + $doneList.Count + ' 个') (' ... ' + $doneList.Count + ' total')) }
    Write-Note (T ('已完成的批次会跳过：' + $shown) ('Already done, will be skipped: ' + $shown))
}

# Anything left behind in iCloud gets one more try, by name, before the plan
# decides there is nothing left to do. This is the only path that can make
# progress on a library that is already complete by count: the batch is marked
# done, so the pull loop skips it forever, yet the file really is missing.
# 在计划判定「没事可做」之前，先按名字把 iCloud 里留下的文件再试一次。对一个
# 按数量早已完成的库来说，这是唯一还能前进的路径：批次标着完成，拉取循环会永远
# 跳过它，可文件确实缺着。
$cloudPending = @()
if (-not $NoVerify) {
    $pendingNow = New-Object System.Collections.ArrayList
    foreach ($b in $plan) {
        $st = Get-BatchState -State $state -Key $b.Key
        if (-not $st) { continue }
        foreach ($c in @($st.cloud | Where-Object { "$_" })) {
            [void]$pendingNow.Add([pscustomobject]@{ batch = $b.Key; file = $c; reason = '' })
        }
    }
    $cloudPending = @($pendingNow)

    if ($cloudPending.Count -gt 0) {
        Write-Step (T ('[iCloud] 补取 ' + $cloudPending.Count + ' 个上次留在云端的文件') ('[iCloud] Retrying ' + $cloudPending.Count + ' file(s) left in iCloud'))
        Write-Note (T '按名字逐个重取，不会重拉整个月份。' 'Fetched one by one by name; no month is pulled again.')
        $cloudRetry = Invoke-CloudRetry -State $state -CopierPath $copier -DeviceName $deviceName `
                                       -Source $Source -Destination $Destination
        Save-State -Root $Destination -State $state
        if ($cloudRetry.Restored -gt 0) {
            Write-Ok (T ('补回 ' + $cloudRetry.Restored + ' 个') ($cloudRetry.Restored.ToString() + ' recovered'))
        }
        if (@($cloudRetry.Still).Count -gt 0) {
            Write-Warn (T ('仍有 ' + @($cloudRetry.Still).Count + ' 个取不到，原图还在 iCloud') (@($cloudRetry.Still).Count.ToString() + ' still unreachable; the originals are still in iCloud'))
            $cloudPending = @($cloudRetry.Still)
        } else {
            $cloudPending = @()
        }
    }
}

if ($runQueue.Count -eq 0 -and -not $Force) {
    Write-Ok (T '所有批次都已完成，无需拉取。加 -Force 可强制重拉。' 'All batches already done. Use -Force to re-pull.')
    if ($cloudPending.Count -gt 0) {
        Write-Host ''
        $cloudCsv = Export-CloudPending -Destination $Destination -Items $cloudPending
        Write-Warn (T ('但还有 ' + $cloudPending.Count + ' 个文件的原图没出 iCloud，电脑这边取不到。') ($cloudPending.Count.ToString() + ' file(s) still have their original in iCloud and cannot be fetched from this side.'))
        Write-PhoneTips -Cloud
        if ($cloudCsv) { Write-Note (T ('清单：' + $cloudCsv) ('List: ' + $cloudCsv)) }
    }
    Wait-Exit; return
}

# ============================================================
#  Step 5: pull / 第五步：拉取
# ============================================================
Write-Step (T '[5/6] 开始拉取' '[5/6] Pulling')

Write-Note (T 'MTP 很慢，几个小时很正常。中途断了重跑本脚本即可，已完成的批次会跳过。' 'MTP is slow: hours is normal. If it drops, just re-run: finished batches are skipped.')

# The settings that decide whether a photo arrives at all, printed here instead
# of buried in the README: getting them wrong is exactly what produces 0-byte
# files and unreachable originals, and the symptom then looks like a broken
# script rather than a phone setting.
# 决定「照片到底能不能到手」的几个设置，就印在这里而不是埋在 README 里：设错了
# 正是产生 0 字节文件和取不到原图的原因，而症状看起来像脚本坏了，不像手机设置。
Write-PhoneTips -Cloud:($cloudPending.Count -gt 0)

# Say this before the confirmation prompt, not after the damage.
# 这句话必须出现在确认之前，而不是删完之后。
if (-not $KeepPartial) {
    Write-Note (T '某一批中途断了会整批重来：先清空该批次的本地目录，再从头拉。哪怕只差最后一张，也重下整批 —— 这样半截文件不会被当成完整。要保留已传好的部分，加 -KeepPartial。' 'A batch cut off mid-transfer restarts from scratch: its local folders are wiped, then pulled again -- even if only the last file was missing. That is what keeps a half-written file from being counted as complete. Add -KeepPartial to keep what already arrived.')
}

if (-not $Yes) {
    Write-Host ''
    if (-not (Confirm-Action -PromptText ('  ' + (T '开始？(Y/n): ' 'Start? (Y/n): ')))) {
        Write-Note (T '已取消。' 'Cancelled.')
        Wait-Exit; return
    }
}

$summary = @()
# Unresolved content mismatches, collected across batches for one CSV at the end.
# 跨批次收集「内容仍不符」的文件，最后一次性写成一个 CSV。
$contentIssues = New-Object System.Collections.ArrayList
# Files whose originals never left iCloud, collected across batches.
# 原图还留在 iCloud、本次取不到的文件，跨批次汇总。
$cloudPendingAll = New-Object System.Collections.ArrayList
$bIndex = 0

foreach ($b in $runQueue) {
    $bIndex++

    Write-Host ''
    Write-Host ('  [' + $bIndex + '/' + $runQueue.Count + '] ' + $b.Label) -ForegroundColor White

    $attempt = 0
    $maxAttempts = 3
    $r = $null
    $r2 = $null          # only set by the zero-byte re-pull / 仅 0 字节重拉时赋值
    $wipeFailed = 0
    $prevLanded = -1
    $prevEff = -1
    while ($attempt -lt $maxAttempts) {
        $attempt++
        if ($attempt -gt 1) {
            Write-Warn (T ('第 ' + $attempt + ' 次重试…') ('Retry #' + $attempt + '...'))
            # MTP sessions need time to come back after a drop; a flat 3s just
            # burns an attempt. 4s, then 6s.
            # MTP 会话断开后需要时间恢复，固定 3 秒等于白费一次重试。改用 4s、6s。
            Start-Sleep -Seconds (2 + $attempt * 2)
        }

        # Every attempt starts from an empty folder. Resuming around a
        # half-written file is exactly how a batch ends up reporting 100/100 with
        # a truncated photo inside it: the copier only compares names.
        # 每次尝试都从空目录开始。绕过半截文件续传，正是一批报 100/100 却藏着
        # 半张照片的原因：复制工具只比对文件名。
        if (-not $KeepPartial) {
            $wipeFailed = Remove-BatchFolders -Root $Destination -FilterRegex $b.Regex -Label $b.Label
            if ($wipeFailed -gt 0) {
                Write-Warn (T ('有 ' + $wipeFailed + ' 个文件夹删不掉，本批中止 —— 继续跑只会把残留文件当成已复制') ($wipeFailed.ToString() + ' folder(s) could not be wiped, aborting this batch -- running anyway would count the leftovers as copied'))
                break
            }
        }

        $r = Invoke-Batch -CopierPath $copier -DeviceName $deviceName -SourcePath $Source `
                        -DestPath $Destination -FilterRegex $b.Regex -Label $b.Label

        if ($r.Unnamed -gt 0) {
            Write-Warn (T ('设备端有 ' + $r.Unnamed + ' 个无名条目（iOS 缺陷，工具拷不出来），已从应到数量里排除') ($r.Unnamed.ToString() + ' un-nameable entr(y/ies) on the device (an iOS defect the copier cannot fetch); excluded from the expected count'))
        }

        # The device counts entries that have no name, but nothing can copy them,
        # so the target is what is actually reachable.
        # 设备会把无名条目算进总数，但它们没有可复制的实体，应到数量按实际可达的算。
        $eff = $r.Expected - $r.Unnamed
        if ($eff -lt 0) { $eff = 0 }
        if ($eff -eq 0) { break }   # nothing on the device for this batch / 该批次设备端为空

        $landed = $r.Succeeded + $r.Skipped
        if ($landed -ge $eff) { break }
        Write-Warn (T ('落地 ' + $landed + ' / ' + $eff) ('landed ' + $landed + ' / ' + $eff))

        # Identical shortfall twice: wiping and re-downloading the whole batch
        # again would only reproduce it, at the cost of another full download.
        # 两次缺口完全一样：再清空重下一整遍只会重演同一结果，代价是又一次整批下载。
        if ($landed -eq $prevLanded -and $eff -eq $prevEff) {
            Write-Warn (T '两次结果完全相同，不再重试' 'Same result twice, not retrying again')
            break
        }
        $prevLanded = $landed
        $prevEff = $eff
    }

    # A failed wipe leaves $r untouched, so nothing ran at all. Treating that as
    # "done with 0 files" would silently retire the batch forever.
    # 清空失败时 $r 还是 $null，等于一次都没跑。把这判成「0 个文件已完成」
    # 会让这一批被永久退休。
    $rExpected = 0
    $rCopied = ''
    $landed = 0
    $rUnnamed = 0
    if ($r) {
        $rUnnamed = $r.Unnamed
        $rExpected = $r.Expected - $rUnnamed
        if ($rExpected -lt 0) { $rExpected = 0 }
        $rCopied = $r.Copied
        $landed = $r.Succeeded + $r.Skipped
    }

    # Hand the raw device count to Get-BatchStatus: it subtracts the un-nameable
    # and iCloud-only entries itself now. Passing the pre-subtracted number
    # subtracted them twice, which made a short batch look complete.
    # 把设备原始计数交给 Get-BatchStatus：无名条目和 iCloud 条目现在由它自己扣。
    # 传已经扣过的数会扣两次，让少拷的批次看起来是完整的。
    $rawExpected = 0
    if ($r) { $rawExpected = $r.Expected }
    $status = Get-BatchStatus -Result $r -Expected $rawExpected -Landed $landed -Unnamed $rUnnamed

    # Zero-byte sweep: a dropped session leaves empty files that the tool then
    # skips forever. Delete them and pull again.
    #
    # Whatever is STILL zero bytes after a clean re-pull cannot be fetched at
    # all: the original never left iCloud, so the phone has nothing to hand
    # over. Counting that as a transfer failure is what made a handful of stuck
    # files wipe and re-download the same month forever. Instead: remember the
    # names, delete the empty shells (the copier would skip them by name for
    # good) and let the next run retry exactly those files.
    # 0 字节清理：连接中断留下的空文件会被工具永久跳过，删掉再拉。
    #
    # 清空重拉之后依然是 0 字节的，就是彻底取不到：原图还没出 iCloud，手机没有
    # 内容可给。把它算成传输失败，正是几个卡住的文件让同一个月份反复清空重下的
    # 原因。改成：记下名字、删掉空壳（否则工具会按名字永久跳过）、下次只重试
    # 这几个文件。
    $rCloud = @()
    if (-not $NoVerify -and $status -ne 'empty') {
        $zero = @(Get-ZeroByteFiles -Root $Destination -FilterRegex $b.Regex)
        if ($zero.Count -gt 0) {
            Write-Warn (T ('发现 ' + $zero.Count + ' 个 0 字节文件，删除后重拉') ('Found ' + $zero.Count + ' zero-byte file(s), deleting to re-fetch'))
            # A file that will not delete (locked, denied) stays zero-byte, gets
            # skipped by the tool next time, and makes the count look complete.
            # Swallowing that error is how a broken file gets marked done forever.
            # 删不掉的文件（被占用、没权限）会一直是 0 字节，下次工具照样跳过它，
            # 计数看起来却是满的。把这个错误吞掉，坏文件就会被永久标记为完成。
            $delFailed = 0
            foreach ($z in $zero) {
                try {
                    Remove-Item -LiteralPath $z.FullName -Force -ErrorAction Stop
                } catch {
                    $delFailed++
                    Write-Warn (T ('删不掉：' + $z.FullName) ('Could not delete: ' + $z.FullName))
                }
            }
            $r2 = Invoke-Batch -CopierPath $copier -DeviceName $deviceName -SourcePath $Source `
                             -DestPath $Destination -FilterRegex $b.Regex -Label $b.Label
            $landed = $r2.Succeeded + $r2.Skipped
            $rUnnamed = $r2.Unnamed
            $rExpected = $r2.Expected - $rUnnamed
            if ($rExpected -lt 0) { $rExpected = 0 }
            $rCopied = $r2.Copied
            if ($delFailed -gt 0) {
                $status = 'partial'
                Write-Warn (T ('有 ' + $delFailed + ' 个 0 字节文件没能删掉，该批次保留为未完成') ($delFailed.ToString() + ' zero-byte file(s) could not be removed; keeping the batch incomplete'))
            } else {
                $still0 = @(Get-ZeroByteFiles -Root $Destination -FilterRegex $b.Regex)
                if ($still0.Count -gt 0) {
                    $names = New-Object System.Collections.ArrayList
                    foreach ($z in $still0) {
                        $leaf = Split-Path -Leaf $z.Directory.FullName
                        [void]$names.Add($leaf + '\' + $z.Name)
                        # An empty shell is worse than nothing: the copier skips
                        # by name, so it would stay empty on every future run.
                        # 空壳比没有更糟：工具按名字跳过，它以后每一轮都会是空的。
                        try { Remove-Item -LiteralPath $z.FullName -Force -ErrorAction Stop } catch { }
                    }
                    $rCloud = @($names)
                    Write-Warn (T ('其中 ' + $rCloud.Count + ' 个文件的原图还在 iCloud，手机交不出来；已记下，下次运行单独重试') ($rCloud.Count.ToString() + ' original(s) still in iCloud and cannot be handed over; remembered for a separate retry next run'))
                }
                $status = Get-BatchStatus -Result $r2 -Expected $r2.Expected -Landed $landed -Unnamed $rUnnamed -Unreachable $rCloud.Count
                # This pass only runs because the folder was just rewritten, so it
                # cannot be "empty" -- that status would retire it by mistake.
                # 这一遍是因为刚刚重写过文件夹才跑的，不可能是「空」，否则会误退休。
                if ($status -eq 'empty') { $status = 'done' }
            }
        }
    }

    # What should be on disk, after excluding the ones that are not coming.
    # 真正应该落盘的数目：iCloud 里那批不会来。
    $rExpected = $rExpected - $rCloud.Count
    if ($rExpected -lt 0) { $rExpected = 0 }

    # Content check, only for batches the count calls complete. A partial batch
    # is wiped and pulled again next run, so anything repaired inside it would
    # be thrown away.
    # 只对「计数已经完整」的批次做内容校验。未完成的批次下次会整批清空重下，
    # 在它里面修文件是白做。
    $contentLeft = @()
    if (-not $NoVerify -and $status -eq 'done') {
        $cr = Repair-BatchContent -CopierPath $copier -DeviceName $deviceName -Source $Source `
                                  -Destination $Destination -FilterRegex $b.Regex -Label $b.Label
        if ($cr.Left.Count -gt 0) {
            $contentLeft = @($cr.Left)
            foreach ($x in $contentLeft) { [void]$contentIssues.Add($x) }
        }
    }

    $doneCount = $landed
    Set-BatchState -State $state -Key $b.Key -Value ([pscustomobject]@{
        status = $status
        expected = $rExpected
        done = $doneCount
        unnamed = $rUnnamed
        bad = $contentLeft.Count
        cloud = @($rCloud)
        copied = $rCopied
        at = (Get-Date).ToString('s')
    })
    Save-State -Root $Destination -State $state

    foreach ($c in @($rCloud)) {
        [void]$cloudPendingAll.Add([pscustomobject]@{
            batch  = $b.Key
            file   = $c
            reason = 'original not downloaded from iCloud'
        })
    }

    switch ($status) {
        'done'    {
            Write-Ok (T ('完成，' + $doneCount + ' 个文件，' + (Format-SizeText $rCopied)) ('Done, ' + $doneCount + ' file(s), ' + (Format-SizeText $rCopied)))
            if ($contentLeft.Count -gt 0) {
                Write-Warn (T ('其中 ' + $contentLeft.Count + ' 个文件的内容仍与扩展名不符（重取和改名都没解决），见汇总里的异常清单') ($contentLeft.Count.ToString() + ' file(s) still hold content that does not match their extension, even after a re-fetch and a rename; see the CSV noted in the summary'))
            }
            if ($rUnnamed -gt 0) {
                Write-Note (T ('其中 ' + $rUnnamed + ' 个设备端条目没有名字，无法复制，已跳过（不影响其他文件）') ($rUnnamed.ToString() + ' device entr(y/ies) had no name and cannot be copied; skipped without affecting the rest'))
            }
            if ($rCloud.Count -gt 0) {
                Write-Warn (T ('其中 ' + $rCloud.Count + ' 个的原图还在 iCloud，本次取不到 —— 已单独记下，手机下载完再跑一次即可') ($rCloud.Count.ToString() + ' original(s) are still in iCloud and could not be fetched -- recorded separately; re-run once the phone has downloaded them'))
            }
        }
        'empty'   { Write-Note (T '该批次设备端没有文件' 'No files on the device for this batch') }
        'partial' {
            $shortBy = if ($rExpected -gt $doneCount) { '（差 ' + ($rExpected - $doneCount) + ' 个）' } else { '' }
            $shortEn = if ($rExpected -gt $doneCount) { ' (' + ($rExpected - $doneCount) + ' short)' } else { '' }
            Write-Warn (T ('未完成：' + $doneCount + ' / ' + $rExpected + $shortBy + '，下次会整批重来') ('Incomplete: ' + $doneCount + ' / ' + $rExpected + $shortEn + '; the whole batch restarts next run'))
            # Without the failing lines a repeated partial batch is an endless loop
            # with no visible cause: the user sees "incomplete" and nothing else.
            # 不打印失败明细的话，反复未完成的批次就成了看不见原因的死循环。
            $errs = @()
            if ($r -and $r.Errors) { $errs += @($r.Errors) }
            if ($r2 -and $r2.Errors) { $errs += @($r2.Errors) }
            foreach ($e in @($errs | Select-Object -First 5)) { Write-Note ('    ' + $e) }
            if ($errs.Count -gt 5) { Write-Note (T ('    …另有 ' + ($errs.Count - 5) + ' 行') ('    ...and ' + ($errs.Count - 5) + ' more line(s)')) }
        }
    }

    $summary += [pscustomobject]@{ Label = $b.Label; Status = $status; Files = $doneCount; Note = (Format-SizeText $rCopied) }
}

# ============================================================
#  Step 6: summary / 第六步：汇总
# ============================================================
Write-Step (T '[6/6] 汇总' '[6/6] Summary')

$partialList = @()
foreach ($s in $summary) {
    if ($s.Status -eq 'partial') { $partialList += $s.Label }
}

$onDisk = 0
$bytes = 0
foreach ($dir in (Get-ChildItem -LiteralPath $Destination -Directory -ErrorAction SilentlyContinue)) {
    if ($dir.Name -like '.*') { continue }
    $f = @(Get-ChildItem -LiteralPath $dir.FullName -File -Recurse -ErrorAction SilentlyContinue)
    $onDisk += $f.Count
    foreach ($x in $f) { $bytes += $x.Length }
}

# Merge the two sources: what the retry pass could not recover (older marks)
# and what this run discovered. Same file can appear in both.
# 两个来源合并：补取阶段仍没修好的（旧标记）和本次新发现的。同一个文件可能两边都有。
$cloudFinal = @()
$cloudSeen = @{}
foreach ($x in (@($cloudPending) + @($cloudPendingAll))) {
    if (-not $x -or -not $x.file) { continue }
    if ($cloudSeen.ContainsKey($x.file)) { continue }
    $cloudSeen[$x.file] = $true
    $cloudFinal += $x
}

$resultRows = New-Object System.Collections.ArrayList
[void]$resultRows.Add([pscustomobject]@{ Label = (T '目标目录' 'Destination'); Value = $Destination })
[void]$resultRows.Add([pscustomobject]@{ Label = (T '文件夹' 'Folders'); Value = (@(Get-ChildItem -LiteralPath $Destination -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -notlike '.*' }).Count.ToString()) })
[void]$resultRows.Add([pscustomobject]@{ Label = (T '磁盘上的文件' 'Files on disk'); Value = $onDisk.ToString() })
[void]$resultRows.Add([pscustomobject]@{ Label = (T '总体积' 'Total size'); Value = (Format-Bytes -Bytes $bytes) })
if ($cloudFinal.Count -gt 0) {
    [void]$resultRows.Add([pscustomobject]@{
        Label = (T '☁ 原图还在 iCloud' 'In iCloud')
        Value = ($cloudFinal.Count.ToString() + (T ' 个，需手机下载后重跑' ' file(s); retry after the phone downloads them'))
        Color = 'Yellow'
    })
}

Write-Card -Heading (T '结果' 'Result') -Rows @($resultRows) -Width 46

if ($partialList.Count -gt 0) {
    Write-Host ''
    Write-Warn (T '以下批次未拉全，重跑本脚本会继续：' 'These batches are incomplete, re-run to continue:')
    foreach ($p in $partialList) { Write-Note ('  - ' + $p) }
} else {
    Write-Host ''
    Write-Ok (T '全部批次已完成。' 'All batches complete.')
}

# The one thing that still stands between the user and a complete library, and
# the only one this script cannot fix on its own. Worth its own block: buried in
# a list of warnings it reads like a transfer hiccup and gets ignored.
# 这是「库是否完整」剩下的唯一障碍，也是脚本自己解决不了的那部分。值得单独一块：
# 混在一堆警告里读起来像传输小故障，然后就被忽略了。
if ($cloudFinal.Count -gt 0) {
    Write-Host ''
    Write-Warn (T ('有 ' + $cloudFinal.Count + ' 个文件的原图还在 iCloud，手机没有把它们下载到本地，所以电脑取不到。') ($cloudFinal.Count.ToString() + ' original(s) are still only in iCloud; the phone never downloaded them, so a PC cannot fetch them.'))
    foreach ($x in @($cloudFinal | Select-Object -First 6)) {
        Write-Note ('  - ' + $x.file + '   (' + $x.batch + ')')
    }
    if ($cloudFinal.Count -gt 6) {
        Write-Note (T ('  …另有 ' + ($cloudFinal.Count - 6) + ' 个') ('  ...and ' + ($cloudFinal.Count - 6) + ' more'))
    }
    Write-Note (T '这些不是坏文件，也没有丢：它们在手机上、只是只有缩略图。' 'These are not broken and not lost: they are on the phone, but only as thumbnails.')
    $cloudCsv = Export-CloudPending -Destination $Destination -Items @($cloudFinal)
    if ($cloudCsv) { Write-Note (T ('清单：' + $cloudCsv) ('List: ' + $cloudCsv)) }
    Write-PhoneTips -Cloud
}

if ($contentIssues.Count -gt 0) {
    Write-Host ''
    $issueCsv = Export-ContentIssues -Destination $Destination -Issues @($contentIssues)
    Write-Warn (T ('有 ' + $contentIssues.Count + ' 个文件按名字重取后内容仍与扩展名不符。') ($contentIssues.Count.ToString() + ' file(s) still hold content that does not match their extension, even after a re-fetch by name.'))
    foreach ($x in @($contentIssues | Select-Object -First 5)) {
        Write-Note ('  - ' + $x.folder + '\' + $x.file + '  ' + $x.actual + ' -> ' + $x.expected)
    }
    if ($contentIssues.Count -gt 5) {
        Write-Note (T ('  …另有 ' + ($contentIssues.Count - 5) + ' 个') ('  ...and ' + ($contentIssues.Count - 5) + ' more'))
    }
    if ($issueCsv) {
        Write-Note (T ('异常清单：' + $issueCsv) ('Issue list: ' + $issueCsv))
    }
}

Write-Host ''
Write-Note (T ('状态文件：' + (Get-StatePath -Root $Destination)) ('State file: ' + (Get-StatePath -Root $Destination)))
Write-Host ''

# 跑完别直接关窗 / keep the window open when finished.
Wait-Exit
