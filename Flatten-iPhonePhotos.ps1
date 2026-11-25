<#
.SYNOPSIS
    Flatten iPhone DCIM folders into one folder, ready for Android / Xiaomi gallery import.
    将 iPhone 的 DCIM 嵌套目录拉平到单一目录，便于导入安卓 / 小米相册。

.DESCRIPTION
    iPhone exports come in two layouts, and both scatter photos across dozens of
    subfolders:

      * Legacy DCIM     100APPLE, 101APPLE, 102APPLE ...  (split by file count)
      * Year-month      201507_a, 201604_a, 202511_b ...  (YYYYMM + batch letter)

    Android gallery apps turn every folder into one album, so a straight copy leaves
    you with dozens of meaningless albums named "100APPLE" or "202511_b".

    This script copies every media file into ONE flat folder, never overwrites an
    existing file, keeps the original file timestamps, and optionally verifies EXIF
    capture dates with ExifTool so the target gallery sorts photos by the real
    shooting date instead of the transfer date.

    The year-month layout carries a bonus: the folder name alone tells you which
    month a photo belongs to. With -FillDate, files that have no EXIF capture date
    (screenshots, chat images, app caches) get their date written back from the
    folder name, so they land in the right month instead of piling up on the
    transfer day.

    Run it with no arguments to get an interactive wizard. Drag and drop is supported,
    and the wizard asks about every switch below, so a double-click run can do
    everything a hand-typed command line can.
    不带参数运行时进入交互式向导，可以把文件夹直接拖进窗口。向导会把下面每个开关都问
    一遍，所以双击运行能干的事和手敲参数完全一样。

    iPhone 导出的目录有两种常见布局，都会把照片摊在几十个子文件夹里：

      * 老式 DCIM    100APPLE、101APPLE、102APPLE…（按文件数量切分）
      * 年月命名     201507_a、201604_a、202511_b…（年月 + 批次字母）

    安卓相册会为每个目录生成一个相册分组，直接整目录复制的结果是一堆叫「100APPLE」
    或「202511_b」的无意义相册。

    本脚本把所有媒体文件复制到单一目录，绝不覆盖任何已存在文件，保留原始文件时间戳，
    并可调用 ExifTool 校验 EXIF 拍摄时间，确保目标相册按真实拍摄日期排序，而不是按
    传输日期堆在一起。

    年月命名布局还带来一个额外好处：文件夹名本身就说明了照片属于哪个月。加上 -FillDate
    参数后，没有 EXIF 拍摄时间的文件（截图、聊天图片、App 缓存）会按文件夹名回填日期，
    从而落在正确的月份里，而不是全部堆在迁移当天。

.PARAMETER Source
    Folder exported from iPhone, e.g. D:\iPhoneRaw  (should contain 100APPLE ...)
    iPhone 导出目录，例如 D:\iPhoneRaw（内部应包含 100APPLE 等子目录）

.PARAMETER Destination
    Output folder. Defaults to "<Source parent>\iPhoneFlat"
    输出目录，默认为「源目录的上一级\iPhoneFlat」

.PARAMETER Move
    Move files instead of copying. The source folder gets emptied.
    移动而不是复制，源目录会被清空。默认是复制，源文件不动，更安全。

.PARAMETER DryRun
    Print the plan only, write nothing to disk.
    只打印执行计划，不写入任何文件。

.PARAMETER SkipEdited
    Skip iPhone edited copies (IMG_E0001.HEIC) when the matching original exists.
    跳过 iPhone 的编辑版副本（IMG_E0001.HEIC），前提是同名原图存在。

.PARAMETER Dedupe
    Keep only one file when name AND content are identical (SHA256). Slower on big sets.
    同名且内容完全相同的文件只保留一份（SHA256 校验），文件多时较慢。

.PARAMETER AllExtensions
    Copy every non-hidden file instead of only known media extensions.
    不按扩展名过滤，复制所有非隐藏文件。

.PARAMETER NoExif
    Skip the optional ExifTool verification and report generation step.
    跳过可选的 ExifTool 校验与报告生成步骤。

.PARAMETER FillDate
    Write a capture date into files that have none, taken from the year-month folder
    name (201507_a -> 2015-07). Only touches files with no EXIF DateTimeOriginal, so
    real photos are never modified. Requires ExifTool; silently skipped without it.
    给没有拍摄时间的文件按「所在文件夹的年月」回填日期（201507_a -> 2015-07）。只处理
    没有 EXIF DateTimeOriginal 的文件，真实照片一个字节都不动。需要 ExifTool，没装则跳过。

.PARAMETER Report
    CSV report path. Defaults to <Destination>\photo-report.csv
    CSV 报告输出路径，默认写入「目标目录\photo-report.csv」

.PARAMETER Lang
    auto | zh | en. auto follows the system UI language.
    界面语言，auto 表示跟随系统。

.PARAMETER Yes
    Skip the confirmation prompt, for automation.
    跳过确认提示，便于自动化调用。

.PARAMETER Open
    Open the output folder when finished.
    结束后自动打开输出目录。

.EXAMPLE
    .\Flatten-iPhonePhotos.ps1

    Interactive wizard. Drag a folder into the window when asked.
    交互式向导，提示时把文件夹拖进窗口即可。

.EXAMPLE
    .\Flatten-iPhonePhotos.ps1 -Source D:\iPhoneRaw -Destination D:\iPhoneFlat -DryRun

    Preview what would happen. No file is written.
    预览执行计划，不写任何文件。

.EXAMPLE
    .\Flatten-iPhonePhotos.ps1 D:\iPhoneRaw D:\iPhoneFlat -SkipEdited -Dedupe -Yes

    Unattended run: copy, skip edited copies, drop byte-identical duplicates.
    无人值守运行：复制、跳过编辑版副本、去掉内容完全相同的重复文件。

.EXAMPLE
    .\Flatten-iPhonePhotos.ps1 D:\iPhoneRaw D:\iPhoneFlat -FillDate -Yes

    Year-month export (201507_a ...). Files with no EXIF capture date get one
    written from their folder name, so screenshots stop clustering on the
    transfer day.
    年月命名的导出目录（201507_a…）。没有 EXIF 拍摄时间的文件会按文件夹名补上日期，
    截图不会再全挤在迁移当天。

.NOTES
    Version : 1.4.0
    Author  : neverno
    License : MIT
    Repo    : https://github.com/neverno/iphone-to-android-photos
    Requires: Windows PowerShell 5.1+ or PowerShell 7+
    Optional: ExifTool (https://exiftool.org) — looked up on PATH, then next to
    this script, then in .\tools\, then in .\_tools\
    See tools\README.md for the download link and the required folder layout.

    Sorting note / 排序说明:
    Android galleries sort by the EXIF DateTimeOriginal inside the file, not by the
    file name and not by the file modification time. That is why renaming a duplicate
    to IMG_0001_2.HEIC is harmless. What actually destroys the sorting is re-encoding
    (WeChat / QQ / "compress" tools), which strips the EXIF block.
    安卓相册的排序依据是文件内部的 EXIF 拍摄时间，既不看文件名，也不看文件修改时间。
    所以把重名文件改成 IMG_0001_2.HEIC 完全无害。真正会毁掉排序的是重新编码
    （微信 / QQ / 各类「压缩传输」工具），那会把 EXIF 段整块剥掉。
#>

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Source,

    [Parameter(Position = 1)]
    [string]$Destination,

    [switch]$Move,
    [switch]$DryRun,
    [switch]$SkipEdited,
    [switch]$Dedupe,
    [switch]$AllExtensions,
    [switch]$NoExif,
    [switch]$FillDate,
    [string]$Report,

    [ValidateSet('auto', 'zh', 'en')]
    [string]$Lang = 'auto',

    [switch]$Yes,
    [switch]$Open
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

# CJK characters occupy two terminal columns / 中日韩字符占两个终端列宽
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

# Fixed-width label/value block. No box borders on purpose: CJK glyph width varies
# between terminal fonts, so borders never line up reliably. Padding to a fixed
# column is immune to that.
# 固定宽度的标签/数值块。故意不画闭合框线：不同终端的 CJK 字宽不同，框线永远对不齐，
# 而对齐到固定列则不受影响。
function Write-Card {
    param(
        [string]$Heading,
        [object[]]$Rows,
        [int]$Width = 36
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

    $barWidth = 28
    $filled = [int]($barWidth * $percent / 100)
    $bar = ('#' * $filled) + ('-' * ($barWidth - $filled))
    $line = '    [{0}] {1,3}%  {2} / {3}' -f $bar, $percent, $Done, $Total

    if ($script:Interactive) {
        Write-Host ("`r" + $line) -NoNewline
    } elseif (($percent - $script:LastPercent) -ge 10 -or $Done -eq $Total) {
        Write-Host $line
        $script:LastPercent = $percent
    }
}

# ============================================================
#  Interactive helpers / 交互助手
# ============================================================

function Read-FolderPath {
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
        $raw = $raw.TrimEnd('\')

        if (Test-Path -LiteralPath $raw -PathType Container) {
            return (Resolve-Path -LiteralPath $raw).Path
        }
        if (Test-Path -LiteralPath $raw -PathType Leaf) {
            Write-Warn (T '这是一个文件，不是文件夹，请拖入整个文件夹。' 'That is a file, not a folder. Drag the folder instead.')
            continue
        }
        Write-Warn (T ('路径不存在：' + $raw) ('Path not found: ' + $raw))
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

# Same idea as Confirm-Action, but the empty answer follows a declared default
# instead of always meaning yes. The switches this asks about are opt-in, and a
# blank Enter silently turning them on is how people lose their source folder.
# 与 Confirm-Action 同样的思路，但空回车按声明的默认值走，而不是一律算「是」。
# 这里问的开关都是可选项，空回车悄悄打开它们，就是用户弄丢源目录的方式。
function Read-YesNo {
    param(
        [string]$PromptText,
        [bool]$Default = $false
    )
    while ($true) {
        $answer = Read-Host -Prompt $PromptText
        if ($null -eq $answer) { return $Default }
        $answer = $answer.Trim().ToLowerInvariant()
        if ($answer -eq '') { return $Default }
        if ($answer -match '^(y|yes|是|好|1)$') { return $true }
        if ($answer -match '^(n|no|否|不|0)$') { return $false }
        Write-Warn (T '请输入 y 或 n，直接回车用方括号里的默认值。' 'Answer y or n, or press Enter for the default shown in brackets.')
    }
}

# ============================================================
#  Core helpers / 核心辅助
# ============================================================
$MediaExtensions = @(
    '.jpg', '.jpeg', '.jpe', '.png', '.gif', '.bmp', '.webp', '.avif',
    '.heic', '.heif', '.tif', '.tiff', '.dng', '.raw', '.cr2', '.nef', '.arw',
    '.mov', '.mp4', '.m4v', '.avi', '.3gp', '.mkv'
)

$JunkNames = @('thumbs.db', 'desktop.ini', '.ds_store')

function Test-IsMediaFile {
    param(
        [Parameter(Mandatory = $true)][System.IO.FileInfo]$File,
        [switch]$AllExtensions
    )
    if ($File.Name.StartsWith('._')) { return $false }
    if ($JunkNames -contains $File.Name.ToLowerInvariant()) { return $false }
    if ($AllExtensions) { return $true }
    return $MediaExtensions -contains $File.Extension.ToLowerInvariant()
}

function Find-ExifTool {
    $cmd = Get-Command -Name 'exiftool' -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    # Same lookup order as Find-Copier in Pull-PhonePhotos.ps1, so both tools can
    # live in one folder. .\tools\ is the repo-local home; see tools\README.md
    # for where to download them.
    # The current-folder fallback matters when the script is packed into an exe.
    # 与 Pull-PhonePhotos.ps1 的 Find-Copier 使用同一套查找顺序，两个工具可以放在
    # 同一个目录。.\tools\ 是仓库内的固定位置，下载地址见 tools\README.md。
    # 打包成 exe 后当前目录兜底很有用。
    $candidates = @(
        (Join-Path -Path $PSScriptRoot -ChildPath 'exiftool.exe'),
        (Join-Path -Path $PSScriptRoot -ChildPath 'exiftool(-k).exe'),
        (Join-Path -Path $PSScriptRoot -ChildPath 'tools\exiftool.exe'),
        (Join-Path -Path $PSScriptRoot -ChildPath '_tools\exiftool.exe'),
        (Join-Path -Path (Get-Location).Path -ChildPath 'exiftool.exe'),
        (Join-Path -Path (Get-Location).Path -ChildPath 'tools\exiftool.exe')
    )
    foreach ($item in $candidates) {
        if ($item -and (Test-Path -LiteralPath $item -PathType Leaf)) { return $item }
    }
    return $null
}

# External tools write warnings to stderr (perl locale notices, for one) and under
# $ErrorActionPreference = 'Stop' that becomes a terminating error. Run them in a
# Continue scope with stderr dropped, so stdout stays clean and parseable.
# 外部工具的 stderr（比如 perl 的 locale 提示）在 Stop 模式下会直接抛终止错误。
# 这里放到 Continue 作用域里跑并丢掉 stderr，保证 stdout 干净、可解析。
function Invoke-NativeQuiet {
    param(
        [Parameter(Mandatory = $true)][string]$Tool,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & $Tool @Arguments 2>$null
        $code = $LASTEXITCODE
        return [PSCustomObject]@{ Output = $output; ExitCode = $code }
    } finally {
        $ErrorActionPreference = $prev
    }
}

function Get-CaptureDateMap {
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [Parameter(Mandatory = $true)][string]$ExifTool
    )
    $map = @{}
    $arguments = @(
        '-csv', '-FileName', '-DateTimeOriginal', '-MediaCreateDate',
        '-charset', 'filename=utf8', '-r', '-q', '-q', $Folder
    )
    $raw = (Invoke-NativeQuiet -Tool $ExifTool -Arguments $arguments).Output
    if (-not $raw) { return $map }

    $rows = $raw | ConvertFrom-Csv
    foreach ($row in $rows) {
        if (-not $row.FileName) { continue }
        # ConvertFrom-Csv drops a column entirely when no row has it, and StrictMode
        # makes touching a missing property fatal. / 整列都为空时 ConvertFrom-Csv
        # 不会创建该属性，而 StrictMode 下访问它直接报错。
        $stamp = ''
        if ($row.PSObject.Properties['DateTimeOriginal']) { $stamp = $row.DateTimeOriginal }
        if (-not $stamp -and $row.PSObject.Properties['MediaCreateDate']) { $stamp = $row.MediaCreateDate }
        if (-not $stamp) { continue }
        $stamp = [regex]::Replace($stamp, '^(\d{4}):(\d{2}):(\d{2})', '$1-$2-$3')
        $map[$row.FileName.ToLowerInvariant()] = $stamp
    }
    return $map
}

# Same data, keyed by full path instead of file name. Needed whenever two folders
# can hold same-named files, which is exactly the DCIM / year-month case.
# 同样的数据，但用完整路径做键。当不同文件夹里存在同名文件时必须用它。
function Get-CapturePathMap {
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [Parameter(Mandatory = $true)][string]$ExifTool
    )
    $map = @{}
    $raw = (Invoke-NativeQuiet -Tool $ExifTool -Arguments @('-j', '-FileName', '-DateTimeOriginal', '-MediaCreateDate', '-r', '-q', '-q', $Folder)).Output
    if (-not $raw) { return $map }

    $text = ($raw -join '')
    if (-not $text.Trim()) { return $map }

    try {
        $rows = $text | ConvertFrom-Json
    } catch {
        return $map
    }

    foreach ($row in @($rows)) {
        if (-not $row.SourceFile) { continue }
        # StrictMode turns a missing property into a terminating error, and exiftool
        # omits keys a file does not have. / StrictMode 下访问不存在的属性会报错，
        # 而 exiftool 对没有的标签直接省略这个键。
        $stamp = ''
        if ($row.PSObject.Properties['DateTimeOriginal']) { $stamp = $row.DateTimeOriginal }
        if (-not $stamp -and $row.PSObject.Properties['MediaCreateDate']) { $stamp = $row.MediaCreateDate }
        if (-not $stamp) { continue }
        # exiftool always reports forward slashes, Windows paths use backslashes,
        # so normalize before using the path as a key.
        # exiftool 输出的路径固定用正斜杠，而 Windows 路径是反斜杠，做键之前先归一化。
        $pathKey = $row.SourceFile.Replace('/', '\').ToLowerInvariant()
        $map[$pathKey] = $stamp
    }
    return $map
}

# ------------------------------------------------------------
#  Folder-name date parsing / 从文件夹名解析日期
# ------------------------------------------------------------
# Handles the layouts seen in iPhone exports:
#   201507_a / 201507 / 2015-07 / 2015_07     -> month precision
#   20150712 / 2015-07-12 / 2015_07_12_a      -> day precision
# Anything else (100APPLE, Camera, Screenshots) returns $null, so no date is
# invented where none is implied.
# 支持年月与日月两种精度；100APPLE、Camera 这类名字返回 $null，绝不凭空造日期。
function Get-DateFromFolderName {
    param([string]$Name)

    if (-not $Name) { return $null }

    # Full date first, otherwise "2015-07" would match the month pattern and the
    # day would be lost. / 先匹配完整日期，否则「2015-07-12」会先撞上年月模式而丢掉日。
    if ($Name -match '^(\d{4})[-_.]?(\d{2})[-_.]?(\d{2})(?!\d)') {
        $y = [int]$Matches[1]; $m = [int]$Matches[2]; $d = [int]$Matches[3]
        if ($m -ge 1 -and $m -le 12 -and $d -ge 1 -and $d -le 31 -and $y -ge 1990 -and $y -le 2100) {
            try { return (New-Object DateTime($y, $m, $d)) } catch { return $null }
        }
        return $null
    }

    if ($Name -match '^(\d{4})[-_.]?(\d{2})(?!\d)') {
        $y = [int]$Matches[1]; $m = [int]$Matches[2]
        if ($m -ge 1 -and $m -le 12 -and $y -ge 1990 -and $y -le 2100) {
            try { return (New-Object DateTime($y, $m, 1)) } catch { return $null }
        }
    }

    return $null
}

# Classify the top-level folders so the wizard can say "42 year-month folders,
# 201507_a ... 202611_b" instead of listing six arbitrary names.
# 识别目录布局，让向导能直接说「42 个年月文件夹，201507_a … 202611_b」。
function Get-SourceLayout {
    param([string]$Folder)

    $dirs = @(Get-ChildItem -LiteralPath $Folder -Directory -ErrorAction SilentlyContinue)
    $result = [PSCustomObject]@{
        Kind       = 'unknown'
        Dirs       = $dirs
        MonthDirs  = @()
        AppleDirs  = @()
        Dated      = $false
    }
    if ($dirs.Count -eq 0) { return $result }

    $monthDirs = @()
    $appleDirs = @()
    foreach ($dir in $dirs) {
        if ($dir.Name -match '^\d{3}APPLE$') { $appleDirs += $dir; continue }
        if ($null -ne (Get-DateFromFolderName -Name $dir.Name)) { $monthDirs += $dir }
    }

    $result.MonthDirs = $monthDirs
    $result.AppleDirs = $appleDirs

    if ($monthDirs.Count -gt 0 -and $monthDirs.Count -ge $appleDirs.Count) {
        $result.Kind = 'yearmonth'
        $result.Dated = $true
    } elseif ($appleDirs.Count -gt 0) {
        $result.Kind = 'apple'
    }

    return $result
}

# Walk up from the file to the nearest folder whose name encodes a date. Covers
# exports that nest one extra level (202511_a\IMG_0001.JPG vs 202511_a\x\...).
# 从文件向上找最近的「名字里带日期」的目录，兼容多套一层的情况。
function Get-NearestFolderDate {
    param(
        [Parameter(Mandatory = $true)][System.IO.FileInfo]$File,
        [int]$MaxLevels = 3
    )
    $dir = $File.Directory
    $level = 0
    while ($null -ne $dir -and $level -lt $MaxLevels) {
        $parsed = Get-DateFromFolderName -Name $dir.Name
        if ($null -ne $parsed) { return $parsed }
        $dir = $dir.Parent
        $level++
    }
    return $null
}

# Month precision only. When the file's own modification time falls inside that
# month it is trusted down to the second; otherwise the day is unknowable, so the
# file gets the 1st at noon. Everything that lands on the same timestamp is written
# in one batch, which is what makes this fast: exiftool costs ~0.9 s per launch on
# Windows, so one launch per distinct date instead of one per file is the whole game.
# 只有「月」精度：文件自身的修改时间落在该月内就精确到秒采用；否则日不可知，给 1 号中午。
# 同一时间值的文件合并成一次写入 —— Windows 上 exiftool 每次启动约 0.9 秒，按日期分批
# 而不是按文件逐个调用，是这套做法能跑得动的关键。
function Get-InferredStamp {
    param(
        [Parameter(Mandatory = $true)][System.IO.FileInfo]$File,
        [Parameter(Mandatory = $true)][DateTime]$FolderDate
    )

    $mtime = $File.LastWriteTime
    if ($mtime.Year -eq $FolderDate.Year -and $mtime.Month -eq $FolderDate.Month) {
        return [PSCustomObject]@{ Time = $mtime; From = 'mtime' }
    }

    $firstOfMonth = New-Object DateTime($FolderDate.Year, $FolderDate.Month, 1, 12, 0, 0)
    return [PSCustomObject]@{ Time = $firstOfMonth; From = 'folder' }
}

# ------------------------------------------------------------
#  Backfill capture dates / 回填拍摄时间
# ------------------------------------------------------------
# Writes a date into files that carry no EXIF DateTimeOriginal. Two rules matter:
#
#   1. Only files that are missing the tag are touched. A real photo keeps its
#      original capture time to the second.
#   2. exiftool applies -TAG=value to every file on the command line and the last
#      one wins (verified: passing different values per file does not work, and
#      an -@ argfile behaves the same). So files are grouped by their target
#      timestamp and written one batch per distinct date. Individual launches
#      would cost ~0.9 s each on Windows, which turns a few thousand screenshots
#      into a quarter of an hour.
#
# 只改缺少 DateTimeOriginal 的文件，原有拍摄时间一秒都不动。exiftool 会把命令行上的
# -TAG=value 应用到所有文件、最后一个值生效（已实测：给不同文件传不同值不管用，改用
# argfile 也一样）。所以按目标时间分组，每个日期调用一次。逐个调用在 Windows 上每次
# 约 0.9 秒，几千张截图要跑十几分钟。
function Write-CaptureDates {
    param(
        [Parameter(Mandatory = $true)][object[]]$Targets,   # @{ Path, Stamp }
        [Parameter(Mandatory = $true)][string]$ExifTool
    )
    if ($Targets.Count -eq 0) { return 0 }

    $groups = @{}
    foreach ($t in $Targets) {
        if (-not $groups.ContainsKey($t.Stamp)) {
            $groups[$t.Stamp] = New-Object 'System.Collections.ArrayList'
        }
        [void]$groups[$t.Stamp].Add($t.Path)
    }

    $written = 0
    $unwritable = 0
    $batchSize = 150   # stay clear of the Windows 32K command-line limit
    try {
        foreach ($stamp in $groups.Keys) {
            $paths = @($groups[$stamp])
            $start = 0
            while ($start -lt $paths.Count) {
                $end = [Math]::Min($start + $batchSize - 1, $paths.Count - 1)
                $chunk = @($paths[$start..$end])
                # -P keeps the file timestamps we just synchronized; QuickTimeUTC makes
                # the write symmetric with how phones read video dates back.
                # -P 保留刚同步好的文件时间；QuickTimeUTC 让视频写入与手机读取一致。
                $arguments = @(
                    '-overwrite_original', '-P', '-api', 'QuickTimeUTC',
                    ('-AllDates=' + $stamp), '-charset', 'filename=utf8'
                ) + $chunk
                $result = Invoke-NativeQuiet -Tool $ExifTool -Arguments $arguments
                # exiftool exits 1 when a batch mixed in something it cannot write —
                # a .MP4 whose bytes are not really an MP4, a half-finished download.
                # The healthy files in that same batch are still updated, so treating
                # any non-zero code as fatal throws away thousands of good writes over
                # one bad file. Only 2 and above mean exiftool itself could not run.
                # exiftool 退出码 1 表示这批里混了写不进去的文件（扩展名是 .MP4 但字节
                # 不是 MP4、下载残片）。同批的好文件照样写成功了，所以只要有非 0 就整体
                # 判失败，会因为一个坏文件丢掉几千次有效写入。只有 >= 2 才是 exiftool
                # 自己跑不起来。
                if ($result.ExitCode -gt 1) { return -1 }

                $updatedThisBatch = 0
                $sawSummary = $false
                foreach ($line in @($result.Output)) {
                    if ($line -match '(\d+) image files? updated') {
                        $updatedThisBatch += [int]$Matches[1]
                        $sawSummary = $true
                    }
                }
                if (-not $sawSummary) { $updatedThisBatch = $chunk.Count }
                $written += $updatedThisBatch
                $unwritable += ($chunk.Count - $updatedThisBatch)
                $start += $batchSize
            }
        }
        if ($unwritable -gt 0) {
            Write-Warn (T ('有 ' + $unwritable + ' 个文件写不进日期（文件损坏或格式不支持），已跳过，其余不受影响') ($unwritable.ToString() + ' file(s) could not take a date (corrupt or unsupported container), skipped; the rest are unaffected'))
        }
        return $written
    } catch {
        return -1
    }
}

# ============================================================
#  Banner / 标题
# ============================================================
if ($script:Interactive) { Clear-Host }
Write-Host ''
Write-Host '  iPhone Photos Flattener  v1.4.0' -ForegroundColor White
Write-Host ('  ' + (T '把 iPhone 的一堆 DCIM 子文件夹，整理成一个干净的目录' 'Merge scattered iPhone DCIM folders into one clean folder')) -ForegroundColor DarkGray
Write-Rule '='

# ============================================================
#  1. Resolve Source / 确定源目录
# ============================================================
$wizardMode = $false

if (-not $Source) {
    $wizardMode = $true
    Write-Step (T '[1/4] 源目录 — iPhone 导出的那个文件夹' '[1/4] Source — the folder exported from iPhone')
    Write-Note (T '把文件夹直接拖进这个窗口，路径会自动填入，也可以手动输入后回车。' 'Drag the folder into this window, or type the path and press Enter.')
    Write-Note (T '要选含有 100APPLE、101APPLE 或 201507_a、201604_a 这类子文件夹的那一层。' 'Pick the level holding subfolders like 100APPLE / 101APPLE or 201507_a / 201604_a.')
    Write-Host ''
    $Source = Read-FolderPath -PromptText (T '  路径' '  Path')
    if (-not $Source) {
        Write-Err (T '已取消。' 'Cancelled.')
        Wait-Exit; return
    }
} else {
    Write-Step (T '[1/4] 源目录' '[1/4] Source')
    if (-not (Test-Path -LiteralPath $Source -PathType Container)) {
        Write-Err (T ('源目录不存在：' + $Source) ('Source folder not found: ' + $Source))
        Wait-Exit; return
    }
    $Source = (Resolve-Path -LiteralPath $Source).Path
}

# Show what was found, so the user can confirm the right level was picked
# 展示目录内容，让用户确认层级没选错
$layout = Get-SourceLayout -Folder $Source
Write-Ok (T ('源目录：' + $Source) ('Source: ' + $Source))

if ($layout.Kind -eq 'yearmonth') {
    $names = @($layout.MonthDirs | ForEach-Object { $_.Name })
    $first = $names[0]
    $last = $names[$names.Count - 1]
    $zh = '检测到年月文件夹 ' + $names.Count + ' 个：' + $first + ' … ' + $last
    $en = 'Found ' + $names.Count + ' year-month folders: ' + $first + ' ... ' + $last
    Write-Note (T $zh $en)
    if ($FillDate) {
        Write-Note (T '文件夹名可用来给缺拍摄时间的文件补日期' 'Folder names can supply a date for files without one')
    } elseif ($wizardMode -and -not $Yes) {
        Write-Note (T '下一步会问你要不要按文件夹日期补上缺失的拍摄时间' 'Next step asks whether to backfill missing dates from these folder names')
    } else {
        Write-Note (T '加 -FillDate 可以让缺拍摄时间的文件按文件夹名补上日期' 'Add -FillDate to backfill dates from these folder names')
    }
} elseif ($layout.Kind -eq 'apple') {
    $names = @($layout.AppleDirs | ForEach-Object { $_.Name } | Select-Object -First 6)
    $joined = $names -join ', '
    $zh = '检测到老式 DCIM 文件夹 ' + $layout.AppleDirs.Count + ' 个：' + $joined
    $en = 'Found ' + $layout.AppleDirs.Count + ' legacy DCIM folder(s): ' + $joined
    Write-Note (T $zh $en)
    if ($FillDate) {
        Write-Warn (T '这种目录名里没有日期，-FillDate 无从下手，将被忽略' 'These names carry no date, so -FillDate has nothing to work with')
    }
} elseif ($layout.Dirs.Count -gt 0) {
    $names = @($layout.Dirs | ForEach-Object { $_.Name } | Select-Object -First 6)
    $joined = $names -join ', '
    Write-Note (T ('包含子目录：' + $joined) ('Subfolders: ' + $joined))
} else {
    Write-Warn (T '源目录里没有子文件夹，可能选错了层级。' 'No subfolder found, you may have picked the wrong level.')
    if ($wizardMode -and -not $Yes) {
        if (-not (Confirm-Action -PromptText (T '  仍然继续？[y/N]' '  Continue anyway? [y/N]'))) { Wait-Exit; return }
    }
}

# ============================================================
#  2. Resolve Destination / 确定输出目录
# ============================================================
$defaultDest = Join-Path -Path (Split-Path -Path $Source -Parent) -ChildPath 'iPhoneFlat'

if (-not $Destination) {
    if ($wizardMode) {
        Write-Step (T '[2/4] 输出目录 — 整理后的文件放哪' '[2/4] Destination — where the flat folder goes')
        Write-Note (T ('直接回车使用默认：' + $defaultDest) ('Press Enter for default: ' + $defaultDest))
        Write-Host ''
        $Destination = Read-FolderPath -PromptText (T '  路径' '  Path') -DefaultPath $defaultDest
        if (-not $Destination) { $Destination = $defaultDest }
    } else {
        $Destination = $defaultDest
    }
}

$dstPath = [System.IO.Path]::GetFullPath($Destination).TrimEnd('\')
$srcPrefix = $Source.TrimEnd('\') + '\'

if ($dstPath.StartsWith($srcPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    Write-Err (T '输出目录不能位于源目录内部，否则会自我嵌套。' 'Destination must not be inside Source.')
    Wait-Exit; return
}
if ($Source.Equals($dstPath, [System.StringComparison]::OrdinalIgnoreCase)) {
    Write-Err (T '输出目录与源目录相同。' 'Destination is the same as Source.')
    Wait-Exit; return
}

Write-Ok (T ('输出目录：' + $dstPath) ('Destination: ' + $dstPath))
$modeText = T '复制（源文件不动）' 'Copy (source untouched)'
if ($Move) { $modeText = T '移动（源目录会被清空）' 'Move (source will be emptied)' }
Write-Note (T ('模式：' + $modeText) ('Mode: ' + $modeText))

# ============================================================
#  3. Options / 选项
# ============================================================
# These switches are the whole point of the tool, and until now they were
# reachable only from a command line. Asking here is what makes a double-click
# run equal to a hand-typed one — the reason the pull script gets driven by
# menu rather than by arguments.
# 这几个开关才是本工具的重点，以前只有敲命令行才打得开。在这里问一遍，双击运行才和
# 手敲参数等价 —— 这也是拉取脚本用菜单而不是参数的理由。
if ($wizardMode -and -not $Yes) {
    Write-Step (T '[3/4] 选项 — 直接回车就用方括号里的默认值' '[3/4] Options — press Enter to take the default in brackets')
    Write-Host ''

    if ($layout.Kind -eq 'yearmonth') {
        $askFill = T '  缺拍摄时间的文件，按文件夹日期补一个？[Y/n]' '  Give files without a capture date one from their folder? [Y/n]'
        $FillDate = Read-YesNo -PromptText $askFill -Default $true
    } else {
        Write-Note (T '目录名里没有日期，「补日期」这项跳过' 'Folder names carry no date, so the date backfill does not apply')
    }

    $askEdited = T '  跳过编辑版副本（IMG_E0001，同目录有原图时才跳过）？[y/N]' '  Skip edited copies (IMG_E0001) where the original sits beside them? [y/N]'
    $SkipEdited = Read-YesNo -PromptText $askEdited -Default $false

    $askDedupe = T '  去掉同名且内容完全相同的重复文件（要算 SHA256，比较慢）？[y/N]' '  Drop files that match in both name and bytes (SHA256, slower)? [y/N]'
    $Dedupe = Read-YesNo -PromptText $askDedupe -Default $false

    $askMove = T '  移动而不是复制（跑完源目录会被清空）？[y/N]' '  Move instead of copy (the source folder gets emptied)? [y/N]'
    $Move = Read-YesNo -PromptText $askMove -Default $false

    Write-Host ''
    $chosen = New-Object 'System.Collections.ArrayList'
    if ($FillDate) { [void]$chosen.Add((T '补日期' 'fill dates')) }
    if ($SkipEdited) { [void]$chosen.Add((T '跳过编辑版' 'skip edited')) }
    if ($Dedupe) { [void]$chosen.Add((T '去重' 'dedupe')) }
    if ($Move) { [void]$chosen.Add((T '移动' 'move')) }
    if ($chosen.Count -eq 0) {
        Write-Ok (T '全部按默认：只复制，不动任何文件的日期。' 'All defaults: plain copy, no file dates touched.')
    } else {
        Write-Ok (T ('已选：' + ($chosen -join '、')) ('Chosen: ' + ($chosen -join ', ')))
    }
}

# ============================================================
#  4. Scan and build plan / 扫描并生成计划
# ============================================================
Write-Step (T '[4/4] 扫描文件…' '[4/4] Scanning...')

$allFiles = @(Get-ChildItem -LiteralPath $Source -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { Test-IsMediaFile -File $_ -AllExtensions:$AllExtensions })

$totalScanned = $allFiles.Count

if ($totalScanned -eq 0) {
    Write-Warn (T '没有找到任何照片或视频。' 'No photo or video found.')
    Write-Note (T '确认选的是 DCIM 那一层，或者加上 -AllExtensions 参数。' 'Check that you picked the DCIM level, or add -AllExtensions.')
    Wait-Exit; return
}

Write-Ok (T ('找到 ' + $totalScanned + ' 个媒体文件') ($totalScanned.ToString() + ' media file(s) found'))

$skippedEdited = 0
if ($SkipEdited) {
    $nameSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $allFiles) { [void]$nameSet.Add($file.Name) }

    $kept = New-Object 'System.Collections.ArrayList'
    foreach ($file in $allFiles) {
        if ($file.Name -match '^(IMG|MVIMG)_E(\d+)(\.[^.]+)$') {
            $originalName = '{0}_{1}{2}' -f $Matches[1], $Matches[2], $Matches[3]
            if ($nameSet.Contains($originalName)) {
                $skippedEdited++
                continue
            }
        }
        [void]$kept.Add($file)
    }
    $allFiles = $kept.ToArray()
    if ($skippedEdited -gt 0) {
        Write-Note (T ('跳过 ' + $skippedEdited + ' 个编辑版副本，原图已存在') ('Skipped ' + $skippedEdited + ' edited cop(ies), original exists'))
    }
}

$usedNames = @{}
$plan = New-Object 'System.Collections.ArrayList'
$skippedDuplicate = 0
$renamed = 0

# Resolve the folder date once per file up front. Cheap, and it keeps the main
# planning loop readable.
# 先给每个文件解析一次所在目录的日期，开销很小，主循环能保持清爽。
$folderDateMap = @{}
$datedCount = 0
foreach ($file in $allFiles) {
    $folderDate = Get-NearestFolderDate -File $file
    if ($null -eq $folderDate) { continue }
    $datedCount++
    $folderDateMap[$file.FullName.Replace('/', '\').ToLowerInvariant()] = $folderDate
}

if ($datedCount -gt 0 -and -not $FillDate) {
    $zh = $datedCount.ToString() + ' 个文件位于年月命名的文件夹里，可用 -FillDate 回填缺失的拍摄时间'
    $en = $datedCount.ToString() + ' file(s) sit in year-month folders, -FillDate can backfill missing dates'
    Write-Note (T $zh $en)
}

foreach ($file in $allFiles) {
    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
    $extension = $file.Extension
    $targetName = $file.Name
    $index = 2
    $isDuplicate = $false
    $suffixAdded = $false

    $slotInfo = $null
    $fileKey = $file.FullName.Replace('/', '\').ToLowerInvariant()
    if ($folderDateMap.ContainsKey($fileKey)) { $slotInfo = $folderDateMap[$fileKey] }

    while ($true) {
        $key = $targetName.ToLowerInvariant()
        if (-not $usedNames.ContainsKey($key)) { break }

        $existing = $usedNames[$key]

        if ($Dedupe -and $existing.Length -eq $file.Length) {
            if (-not $existing.Hash) {
                $existing.Hash = (Get-FileHash -LiteralPath $existing.Path -Algorithm SHA256).Hash
            }
            $currentHash = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
            if ($existing.Hash -eq $currentHash) {
                $isDuplicate = $true
                break
            }
        }

        $targetName = '{0}_{1}{2}' -f $baseName, $index, $extension
        $index++
        $suffixAdded = $true
    }

    if ($isDuplicate) {
        $skippedDuplicate++
        continue
    }
    if ($suffixAdded) { $renamed++ }

    $usedNames[$targetName.ToLowerInvariant()] = [PSCustomObject]@{
        Length = $file.Length
        Path   = $file.FullName
        Hash   = $null
    }

    $inferred = $null
    $inferredFrom = ''
    if ($null -ne $slotInfo) {
        $stamp = Get-InferredStamp -File $file -FolderDate $slotInfo
        $inferred = $stamp.Time
        $inferredFrom = $stamp.From
    }

    [void]$plan.Add([PSCustomObject]@{
        SourceFile   = $file
        TargetName   = $targetName
        SourceFolder = $file.Directory.Name
        FolderDate   = $slotInfo
        InferredTime = $inferred
        InferredFrom = $inferredFrom
    })
}

$planned = $plan.Count

# ============================================================
#  5. Confirm / 确认
# ============================================================
$confirmRows = New-Object 'System.Collections.ArrayList'
[void]$confirmRows.Add([PSCustomObject]@{ Label = (T '媒体文件' 'Media files'); Value = $totalScanned.ToString() })
if ($Move) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '计划移动' 'To move'); Value = $planned.ToString() })
} else {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '计划复制' 'To copy'); Value = $planned.ToString() })
}
if ($SkipEdited) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '跳过编辑版' 'Skip edited'); Value = (T '开' 'on') })
}
if ($Dedupe) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '内容去重' 'Dedupe'); Value = (T '开' 'on') })
}
if ($renamed -gt 0) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '重名加后缀' 'Renamed'); Value = $renamed.ToString() })
}
if ($skippedDuplicate -gt 0) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '内容重复跳过' 'Duplicates'); Value = $skippedDuplicate.ToString() })
}
if ($FillDate -and $datedCount -gt 0) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '可补日期的文件' 'Date-fillable'); Value = $datedCount.ToString() })
}

Write-Card -Heading (T '即将执行' 'Ready to run') -Rows $confirmRows.ToArray()

if ($DryRun) {
    Write-Host ''
    Write-Note (T '预览模式，不会写入任何文件，下面最多列出 15 条' 'Dry run, nothing is written, first 15 entries below')
    $plan | Select-Object -First 15 | ForEach-Object {
        $from = '{0}\{1}' -f $_.SourceFolder, $_.SourceFile.Name
        $tag = ''
        if ($null -ne $_.FolderDate) {
            $tag = '  [' + $_.FolderDate.ToString('yyyy-MM') + ']'
        }
        if ($from -eq $_.TargetName) {
            Write-Host ('      ' + $_.TargetName + $tag) -ForegroundColor DarkGray
        } else {
            Write-Host ('      ' + $from + '  ->  ' + $_.TargetName + $tag) -ForegroundColor DarkGray
        }
    }
    if ($FillDate) {
        # A dry run should tell the truth about which files would actually change,
        # so the source folders get scanned for existing capture dates too.
        # 预览要说实话：只列出真会被改的文件，所以这里也扫一遍源目录里已有的拍摄时间。
        $dryTool = Find-ExifTool
        $existingDates = @{}
        if ($dryTool) { $existingDates = Get-CapturePathMap -Folder $Source -ExifTool $dryTool }

        $candidates = New-Object 'System.Collections.ArrayList'
        $alreadyHad = 0
        foreach ($p in $plan) {
            if ($null -eq $p.InferredTime) { continue }
            $pathKey = $p.SourceFile.FullName.Replace('/', '\').ToLowerInvariant()
            if ($existingDates.ContainsKey($pathKey)) { $alreadyHad++; continue }
            [void]$candidates.Add($p)
        }

        Write-Host ''
        if (-not $dryTool) {
            Write-Warn (T '-FillDate 需要 ExifTool，未找到，正式执行时也会跳过' '-FillDate needs ExifTool, not found, it would be skipped too')
        } elseif ($candidates.Count -gt 0) {
            $zh = '将回填 ' + $candidates.Count + ' 个文件的拍摄时间：'
            $en = 'Would fill a capture date into ' + $candidates.Count + ' file(s):'
            Write-Note (T $zh $en)
            $candidates | Select-Object -First 5 | ForEach-Object {
                $line = '      ' + $_.TargetName + '  ->  ' + $_.InferredTime.ToString('yyyy-MM-dd HH:mm:ss')
                Write-Host $line -ForegroundColor DarkGray
            }
            if ($candidates.Count -gt 5) {
                Write-Host ('      ' + (T ('…另有 ' + ($candidates.Count - 5) + ' 个') ('...and ' + ($candidates.Count - 5) + ' more'))) -ForegroundColor DarkGray
            }
        } else {
            Write-Note (T '所有文件都已有拍摄时间，无需回填' 'Every file already has a capture date, nothing to fill')
        }
        if ($alreadyHad -gt 0) {
            $zh = '另有 ' + $alreadyHad + ' 个文件自带拍摄时间，原样保留'
            $en = $alreadyHad.ToString() + ' file(s) already carry a capture date and stay untouched'
            Write-Note (T $zh $en)
        }
    }
    Write-Host ''
    Write-Ok (T '预览结束，没有写入任何文件。' 'Dry run finished, nothing written.')
    Wait-Exit; return
}

if ($wizardMode -and -not $Yes) {
    Write-Host ''
    if (-not (Confirm-Action -PromptText (T '  开始传输？[Y/n]' '  Start? [Y/n]'))) {
        Write-Note (T '已取消，未做任何改动。' 'Cancelled, nothing changed.')
        Wait-Exit; return
    }
}

# ============================================================
#  6. Transfer / 执行传输
# ============================================================
Write-Host ''
if (-not (Test-Path -LiteralPath $dstPath -PathType Container)) {
    New-Item -ItemType Directory -Path $dstPath -Force | Out-Null
}

$copied = 0
$existed = 0
$failed = 0
$done = 0
$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

foreach ($item in $plan) {
    $done++
    $targetPath = Join-Path -Path $dstPath -ChildPath $item.TargetName

    Write-ProgressBar -Done $done -Total $planned

    if (Test-Path -LiteralPath $targetPath) {
        $existed++
        continue
    }

    try {
        if ($Move) {
            Move-Item -LiteralPath $item.SourceFile.FullName -Destination $targetPath
        } else {
            Copy-Item -LiteralPath $item.SourceFile.FullName -Destination $targetPath
        }

        # Explicitly carry over all three timestamps / 显式同步三个时间属性
        $targetItem = Get-Item -LiteralPath $targetPath
        $targetItem.CreationTime   = $item.SourceFile.CreationTime
        $targetItem.LastWriteTime  = $item.SourceFile.LastWriteTime
        $targetItem.LastAccessTime = $item.SourceFile.LastAccessTime

        $copied++
    } catch {
        $failed++
        if ($script:Interactive) { Write-Host '' }
        Write-Err (T ('失败：' + $item.SourceFile.Name + ' — ' + $_.Exception.Message) ('Failed: ' + $item.SourceFile.Name + ' — ' + $_.Exception.Message))
    }
}

if ($script:Interactive) { Write-Host '' }
$stopwatch.Stop()

# ============================================================
#  7. Optional EXIF verification and date backfill / EXIF 校验与日期回填
# ============================================================
$exifTool = $null
$captureMap = @{}
$noExifCount = -1
$filledCount = 0
$fillFailed = $false
$filledSources = @{}

if ((-not $NoExif) -or $FillDate) {
    $exifTool = Find-ExifTool
}

if ($exifTool) {
    Write-Host ''
    Write-Note (T '检查拍摄时间…' 'Checking capture dates...')
    $captureMap = Get-CaptureDateMap -Folder $dstPath -ExifTool $exifTool
    $noExifCount = 0
    foreach ($item in $plan) {
        if (-not $captureMap.ContainsKey($item.TargetName.ToLowerInvariant())) { $noExifCount++ }
    }
}

if ($FillDate) {
    if (-not $exifTool) {
        Write-Host ''
        Write-Warn (T '-FillDate 需要 ExifTool，未找到，已跳过回填' '-FillDate needs ExifTool, not found, backfill skipped')
    } else {
        $fillTargets = New-Object 'System.Collections.ArrayList'
        foreach ($item in $plan) {
            if ($null -eq $item.InferredTime) { continue }
            $nameKey = $item.TargetName.ToLowerInvariant()
            # A file that already carries a capture date is never rewritten
            # 本来就有拍摄时间的文件一个都不改
            if ($captureMap.ContainsKey($nameKey)) { continue }

            $targetPath = Join-Path -Path $dstPath -ChildPath $item.TargetName
            if (-not (Test-Path -LiteralPath $targetPath)) { continue }

            [void]$fillTargets.Add([PSCustomObject]@{
                Path  = $targetPath
                Stamp = $item.InferredTime.ToString('yyyy:MM:dd HH:mm:ss')
                Name  = $item.TargetName
                From  = $item.InferredFrom
            })
        }

        if ($fillTargets.Count -gt 0) {
            Write-Note (T ('按文件夹名回填 ' + $fillTargets.Count + ' 个文件的拍摄时间…') ('Backfilling capture dates from folder names for ' + $fillTargets.Count + ' file(s)...'))
            $written = Write-CaptureDates -Targets $fillTargets.ToArray() -ExifTool $exifTool
            if ($written -lt 0) {
                $fillFailed = $true
                Write-Warn (T '回填失败，建议把 ExifTool 更新到 12.x 以上再试' 'Backfill failed, try a newer ExifTool (12.x+)')
            } else {
                $filledCount = $written
                if ($noExifCount -ge 0) { $noExifCount -= $written }
                if ($noExifCount -lt 0) { $noExifCount = 0 }
                foreach ($t in $fillTargets) {
                    $nameKey = $t.Name.ToLowerInvariant()
                    $captureMap[$nameKey] = [regex]::Replace($t.Stamp, '^(\d{4}):(\d{2}):(\d{2})', '$1-$2-$3')
                    $filledSources[$nameKey] = $t.From
                }
            }
        }
    }
}

# ============================================================
#  8. CSV report / CSV 报告
# ============================================================
$reportPath = $Report
if (-not $reportPath) { $reportPath = Join-Path -Path $dstPath -ChildPath 'photo-report.csv' }
$reportWritten = $false

if (-not $NoExif -and $plan.Count -gt 0) {
    $rows = foreach ($item in $plan) {
        $rowKey = $item.TargetName.ToLowerInvariant()
        $capture = ''
        if ($captureMap.ContainsKey($rowKey)) { $capture = $captureMap[$rowKey] }

        $hasExif = 'N'
        if ($capture) { $hasExif = 'Y' }

        $folderDate = ''
        if ($null -ne $item.FolderDate) { $folderDate = $item.FolderDate.ToString('yyyy-MM') }

        $filledFrom = ''
        if ($capture) {
            if ($filledSources.ContainsKey($rowKey)) { $filledFrom = $filledSources[$rowKey] }
            else { $filledFrom = 'exif' }
        }

        [PSCustomObject]@{
            TargetName   = $item.TargetName
            SourceName   = $item.SourceFile.Name
            SourceFolder = $item.SourceFolder
            FolderDate   = $folderDate
            CaptureTime  = $capture
            HasExif      = $hasExif
            DateSource   = $filledFrom
            SizeMB       = [math]::Round($item.SourceFile.Length / 1MB, 2)
            FileTime     = $item.SourceFile.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')
            SourcePath   = $item.SourceFile.FullName
        }
    }
    try {
        $rows | Export-Csv -LiteralPath $reportPath -NoTypeInformation -Encoding UTF8
        $reportWritten = $true
    } catch {
        Write-Warn (T ('报告写入失败：' + $_.Exception.Message) ('Could not write report: ' + $_.Exception.Message))
    }
}

# ============================================================
#  9. Result card / 结果
# ============================================================
$resultRows = New-Object 'System.Collections.ArrayList'
[void]$resultRows.Add([PSCustomObject]@{ Label = (T '媒体文件' 'Media files'); Value = $totalScanned.ToString() })
[void]$resultRows.Add([PSCustomObject]@{ Label = (T '已复制' 'Copied'); Value = $copied.ToString(); Color = 'Green' })
if ($renamed -gt 0) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '重名加后缀' 'Renamed'); Value = $renamed.ToString() })
}
[void]$resultRows.Add([PSCustomObject]@{ Label = (T '已存在跳过' 'Skipped (exists)'); Value = $existed.ToString() })
if ($skippedEdited -gt 0) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '编辑版跳过' 'Skipped (edited)'); Value = $skippedEdited.ToString() })
}
if ($skippedDuplicate -gt 0) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '重复跳过' 'Skipped (duplicate)'); Value = $skippedDuplicate.ToString() })
}
if ($filledCount -gt 0) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '已回填日期' 'Date filled'); Value = $filledCount.ToString(); Color = 'Green' })
}
if ($noExifCount -ge 0) {
    $color = $null
    if ($noExifCount -gt 0) { $color = 'Yellow' }
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '缺失拍摄时间' 'Missing EXIF'); Value = $noExifCount.ToString(); Color = $color })
}
if ($failed -gt 0) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '失败' 'Failed'); Value = $failed.ToString(); Color = 'Red' })
}
if ($fillFailed) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '回填失败' 'Backfill failed'); Value = '!'; Color = 'Red' })
}
[void]$resultRows.Add([PSCustomObject]@{ Label = (T '耗时（秒）' 'Elapsed (s)'); Value = ([math]::Round($stopwatch.Elapsed.TotalSeconds, 1)).ToString() })

Write-Card -Heading (T '处理结果' 'Result') -Rows $resultRows.ToArray()

if ($failed -eq 0) {
    Write-Host ''
    Write-Ok (T '传输完成。' 'All done.')
} else {
    Write-Host ''
    Write-Err (T ($failed.ToString() + ' 个文件复制失败，上面有具体原因。') ($failed.ToString() + ' file(s) failed, see details above.'))
}

if ($reportWritten) {
    Write-Host ''
    Write-Note (T ('报表：' + $reportPath) ('Report: ' + $reportPath))
    Write-Note (T '用 Excel 打开，按 HasExif 筛 N，就是需要手工补时间的图片' 'Open in Excel, filter HasExif = N to find images needing a manual date')
}

if ($noExifCount -gt 0) {
    Write-Host ''
    Write-Warn (T ($noExifCount.ToString() + ' 个文件没有拍摄时间，比如截图、聊天图片、App 缓存') ($noExifCount.ToString() + ' file(s) have no capture date (screenshots, chat images)'))
    if ($FillDate) {
        Write-Note (T '这些文件没有可用的日期线索，只能用报表里的 SourcePath 手工补' 'These files carry no usable date clue, use SourcePath in the report to fix them by hand')
    } else {
        Write-Note (T '这些在手机相册里会按文件时间排，可能堆在迁移当天' 'These fall back to file time on the phone and may cluster on the transfer day')
        if ($layout.Kind -eq 'yearmonth') {
            Write-Note (T '目录名里带年月，重新运行并加上 -FillDate 可以自动补上' 'Your folders carry year-month names, re-run with -FillDate to fill these automatically')
        }
    }
}

if (-not $exifTool -and ((-not $NoExif) -or $FillDate)) {
    Write-Host ''
    Write-Note (T '未安装 ExifTool，已跳过拍摄时间校验，不影响复制结果' 'ExifTool not found, capture-date check skipped, copy is unaffected')
    Write-Note (T '需要的话从 exiftool.org 下载 exiftool.exe 放到本脚本同一目录' 'Get exiftool.exe from exiftool.org and put it next to this script')
}

# ============================================================
#  10. Next steps / 收尾
# ============================================================
Write-Host ''
Write-Rule
Write-Host ('  ' + (T '下一步' 'Next step')) -ForegroundColor White
Write-Note (T '把整个输出目录拷进手机的内部存储 \ Pictures \ iPhone' 'Copy the whole output folder to Internal storage \ Pictures \ iPhone')
Write-Note (T '然后在小米相册里下拉刷新，等缩略图重建完成' 'Then pull to refresh the gallery and let thumbnails rebuild')
Write-Note (T '不要用微信 / QQ 传这些文件，会重新编码并丢掉拍摄时间' 'Never re-send these files via WeChat / QQ, they re-encode and drop EXIF')

$shouldOpen = [bool]$Open
if (-not $shouldOpen -and $wizardMode -and $script:Interactive -and -not $Yes) {
    $shouldOpen = Confirm-Action -PromptText (T '  现在打开输出目录？[Y/n]' '  Open the output folder now? [Y/n]')
}
if ($shouldOpen -and (Test-Path -LiteralPath $dstPath)) {
    Invoke-Item -LiteralPath $dstPath
}

# 跑完别直接关窗 / keep the window open when finished.
Write-Host ''
Wait-Exit
