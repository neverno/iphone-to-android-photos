<#
.SYNOPSIS
    Flatten iPhone DCIM folders into one folder, ready for Android / Xiaomi gallery import.
    将 iPhone 的 DCIM 嵌套目录拉平到单一目录，便于导入安卓 / 小米相册。

.DESCRIPTION
    iPhone stores photos in DCIM\100APPLE, 101APPLE, 102APPLE ... and Android gallery apps
    turn every folder into one album, so a straight copy leaves you with dozens of
    meaningless albums such as "100APPLE" and "101APPLE".

    This script copies every media file into ONE flat folder, never overwrites an
    existing file, keeps the original file timestamps, and optionally verifies EXIF
    capture dates with ExifTool so the target gallery sorts photos by the real
    shooting date instead of the transfer date.

    Run it with no arguments to get an interactive wizard. Drag and drop is supported.
    不带参数运行时进入交互式向导，可以把文件夹直接拖进窗口。

    iPhone 把照片按数量分散存放在 DCIM\100APPLE、101APPLE、102APPLE… 中，安卓相册会为
    每个目录生成一个相册分组，直接整目录复制的结果是一堆叫「100APPLE」「101APPLE」的
    无意义相册。

    本脚本把所有媒体文件复制到单一目录，绝不覆盖任何已存在文件，保留原始文件时间戳，
    并可调用 ExifTool 校验 EXIF 拍摄时间，确保目标相册按真实拍摄日期排序，而不是按
    传输日期堆在一起。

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

.NOTES
    Version : 1.2.0
    Author  : neverno
    License : MIT
    Repo    : https://github.com/neverno/iphone-to-android-photos
    Requires: Windows PowerShell 5.1+ or PowerShell 7+
    Optional: ExifTool (https://exiftool.org) placed next to this script or on PATH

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
    [string]$Report,

    [ValidateSet('auto', 'zh', 'en')]
    [string]$Lang = 'auto',

    [switch]$Yes,
    [switch]$Open
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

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

    # Try the script folder, the current folder, then a couple of common spots.
    # The current-folder fallback matters when the script is packed into an exe.
    # 依次查脚本目录、当前目录、常见位置。打包成 exe 后当前目录兜底很有用。
    $candidates = @(
        (Join-Path -Path $PSScriptRoot -ChildPath 'exiftool.exe'),
        (Join-Path -Path $PSScriptRoot -ChildPath 'exiftool(-k).exe'),
        (Join-Path -Path (Get-Location).Path -ChildPath 'exiftool.exe'),
        'C:\Windows\exiftool.exe'
    )
    foreach ($item in $candidates) {
        if ($item -and (Test-Path -LiteralPath $item -PathType Leaf)) { return $item }
    }
    return $null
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
    $raw = & $ExifTool @arguments 2>$null
    if (-not $raw) { return $map }

    $rows = $raw | ConvertFrom-Csv
    foreach ($row in $rows) {
        if (-not $row.FileName) { continue }
        $stamp = $row.DateTimeOriginal
        if (-not $stamp) { $stamp = $row.MediaCreateDate }
        if (-not $stamp) { continue }
        $stamp = [regex]::Replace($stamp, '^(\d{4}):(\d{2}):(\d{2})', '$1-$2-$3')
        $map[$row.FileName.ToLowerInvariant()] = $stamp
    }
    return $map
}

# ============================================================
#  Banner / 标题
# ============================================================
if ($script:Interactive) { Clear-Host }
Write-Host ''
Write-Host '  iPhone Photos Flattener  v1.2.0' -ForegroundColor White
Write-Host ('  ' + (T '把 iPhone 的一堆 DCIM 子文件夹，整理成一个干净的目录' 'Merge scattered iPhone DCIM folders into one clean folder')) -ForegroundColor DarkGray
Write-Rule '='

# ============================================================
#  1. Resolve Source / 确定源目录
# ============================================================
$wizardMode = $false

if (-not $Source) {
    $wizardMode = $true
    Write-Step (T '[1/3] 源目录 — iPhone 导出的那个文件夹' '[1/3] Source — the folder exported from iPhone')
    Write-Note (T '把文件夹直接拖进这个窗口，路径会自动填入，也可以手动输入后回车。' 'Drag the folder into this window, or type the path and press Enter.')
    Write-Note (T '要选含有 100APPLE、101APPLE 子文件夹的那一层。' 'Pick the level containing 100APPLE, 101APPLE subfolders.')
    Write-Host ''
    $Source = Read-FolderPath -PromptText (T '  路径' '  Path')
    if (-not $Source) {
        Write-Err (T '已取消。' 'Cancelled.')
        exit 2
    }
} else {
    Write-Step (T '[1/3] 源目录' '[1/3] Source')
    if (-not (Test-Path -LiteralPath $Source -PathType Container)) {
        Write-Err (T ('源目录不存在：' + $Source) ('Source folder not found: ' + $Source))
        exit 2
    }
    $Source = (Resolve-Path -LiteralPath $Source).Path
}

# Show what was found, so the user can confirm the right level was picked
# 展示目录内容，让用户确认层级没选错
$subDirs = @(Get-ChildItem -LiteralPath $Source -Directory -ErrorAction SilentlyContinue | Select-Object -First 6)
Write-Ok (T ('源目录：' + $Source) ('Source: ' + $Source))

if ($subDirs.Count -gt 0) {
    $previewNames = ($subDirs | ForEach-Object { $_.Name }) -join ', '
    Write-Note (T ('包含子目录：' + $previewNames) ('Subfolders: ' + $previewNames))
} else {
    Write-Warn (T '源目录里没有子文件夹，可能选错了层级。' 'No subfolder found, you may have picked the wrong level.')
    if ($wizardMode -and -not $Yes) {
        if (-not (Confirm-Action -PromptText (T '  仍然继续？[y/N]' '  Continue anyway? [y/N]'))) { exit 0 }
    }
}

# ============================================================
#  2. Resolve Destination / 确定输出目录
# ============================================================
$defaultDest = Join-Path -Path (Split-Path -Path $Source -Parent) -ChildPath 'iPhoneFlat'

if (-not $Destination) {
    if ($wizardMode) {
        Write-Step (T '[2/3] 输出目录 — 整理后的文件放哪' '[2/3] Destination — where the flat folder goes')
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
    exit 2
}
if ($Source.Equals($dstPath, [System.StringComparison]::OrdinalIgnoreCase)) {
    Write-Err (T '输出目录与源目录相同。' 'Destination is the same as Source.')
    exit 2
}

Write-Ok (T ('输出目录：' + $dstPath) ('Destination: ' + $dstPath))
$modeText = T '复制（源文件不动）' 'Copy (source untouched)'
if ($Move) { $modeText = T '移动（源目录会被清空）' 'Move (source will be emptied)' }
Write-Note (T ('模式：' + $modeText) ('Mode: ' + $modeText))

# ============================================================
#  3. Scan and build plan / 扫描并生成计划
# ============================================================
Write-Step (T '[3/3] 扫描文件…' '[3/3] Scanning...')

$allFiles = @(Get-ChildItem -LiteralPath $Source -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { Test-IsMediaFile -File $_ -AllExtensions:$AllExtensions })

$totalScanned = $allFiles.Count

if ($totalScanned -eq 0) {
    Write-Warn (T '没有找到任何照片或视频。' 'No photo or video found.')
    Write-Note (T '确认选的是 DCIM 那一层，或者加上 -AllExtensions 参数。' 'Check that you picked the DCIM level, or add -AllExtensions.')
    exit 0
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

foreach ($file in $allFiles) {
    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
    $extension = $file.Extension
    $targetName = $file.Name
    $index = 2
    $isDuplicate = $false
    $suffixAdded = $false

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

    [void]$plan.Add([PSCustomObject]@{
        SourceFile   = $file
        TargetName   = $targetName
        SourceFolder = $file.Directory.Name
    })
}

$planned = $plan.Count

# ============================================================
#  4. Confirm / 确认
# ============================================================
$confirmRows = New-Object 'System.Collections.ArrayList'
[void]$confirmRows.Add([PSCustomObject]@{ Label = (T '媒体文件' 'Media files'); Value = $totalScanned.ToString() })
[void]$confirmRows.Add([PSCustomObject]@{ Label = (T '计划复制' 'To copy'); Value = $planned.ToString() })
if ($renamed -gt 0) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '重名加后缀' 'Renamed'); Value = $renamed.ToString() })
}
if ($skippedDuplicate -gt 0) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '内容重复跳过' 'Duplicates'); Value = $skippedDuplicate.ToString() })
}

Write-Card -Heading (T '即将执行' 'Ready to run') -Rows $confirmRows.ToArray()

if ($DryRun) {
    Write-Host ''
    Write-Note (T '预览模式，不会写入任何文件，下面最多列出 15 条' 'Dry run, nothing is written, first 15 entries below')
    $plan | Select-Object -First 15 | ForEach-Object {
        $from = '{0}\{1}' -f $_.SourceFolder, $_.SourceFile.Name
        if ($from -eq $_.TargetName) {
            Write-Host ('      ' + $_.TargetName) -ForegroundColor DarkGray
        } else {
            Write-Host ('      ' + $from + '  ->  ' + $_.TargetName) -ForegroundColor DarkGray
        }
    }
    Write-Host ''
    Write-Ok (T '预览结束，没有写入任何文件。' 'Dry run finished, nothing written.')
    exit 0
}

if ($wizardMode -and -not $Yes) {
    Write-Host ''
    if (-not (Confirm-Action -PromptText (T '  开始传输？[Y/n]' '  Start? [Y/n]'))) {
        Write-Note (T '已取消，未做任何改动。' 'Cancelled, nothing changed.')
        exit 0
    }
}

# ============================================================
#  5. Transfer / 执行传输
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
#  6. Optional EXIF verification / 可选的 EXIF 校验
# ============================================================
$exifTool = $null
$captureMap = @{}
$noExifCount = -1

if (-not $NoExif) {
    $exifTool = Find-ExifTool
    if ($exifTool) {
        Write-Host ''
        Write-Note (T '检查拍摄时间…' 'Checking capture dates...')
        $captureMap = Get-CaptureDateMap -Folder $dstPath -ExifTool $exifTool
        $noExifCount = 0
        foreach ($item in $plan) {
            if (-not $captureMap.ContainsKey($item.TargetName.ToLowerInvariant())) { $noExifCount++ }
        }
    }
}

# ============================================================
#  7. CSV report / CSV 报告
# ============================================================
$reportPath = $Report
if (-not $reportPath) { $reportPath = Join-Path -Path $dstPath -ChildPath 'photo-report.csv' }
$reportWritten = $false

if (-not $NoExif -and $plan.Count -gt 0) {
    $rows = foreach ($item in $plan) {
        $key = $item.TargetName.ToLowerInvariant()
        $capture = ''
        if ($captureMap.ContainsKey($key)) { $capture = $captureMap[$key] }

        $hasExif = 'N'
        if ($capture) { $hasExif = 'Y' }

        [PSCustomObject]@{
            TargetName   = $item.TargetName
            SourceName   = $item.SourceFile.Name
            SourceFolder = $item.SourceFolder
            CaptureTime  = $capture
            HasExif      = $hasExif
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
#  8. Result card / 结果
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
if ($noExifCount -ge 0) {
    $color = $null
    if ($noExifCount -gt 0) { $color = 'Yellow' }
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '缺失拍摄时间' 'Missing EXIF'); Value = $noExifCount.ToString(); Color = $color })
}
if ($failed -gt 0) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '失败' 'Failed'); Value = $failed.ToString(); Color = 'Red' })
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
    Write-Note (T '这些在手机相册里会按文件时间排，可能堆在迁移当天，属正常现象' 'These fall back to file time on the phone and may cluster on the transfer day')
}

if (-not $exifTool -and -not $NoExif) {
    Write-Host ''
    Write-Note (T '未安装 ExifTool，已跳过拍摄时间校验，不影响复制结果' 'ExifTool not found, capture-date check skipped, copy is unaffected')
    Write-Note (T '需要的话从 exiftool.org 下载 exiftool.exe 放到本脚本同一目录' 'Get exiftool.exe from exiftool.org and put it next to this script')
}

# ============================================================
#  9. Next steps / 收尾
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

# Keep the window open when the script is packed into an exe and launched by
# double-click, otherwise the result flashes by and vanishes.
# 打包成 exe 双击运行时，留住窗口，否则结果一闪就没了。
if ($wizardMode -and $script:Interactive -and -not $Yes) {
    Write-Host ''
    Write-Host ('  ' + (T '按回车关闭窗口' 'Press Enter to close')) -ForegroundColor DarkGray
    $null = Read-Host
}

Write-Host ''
if ($failed -gt 0) { exit 1 }
exit 0
