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

    With -FillDate, files that have no EXIF capture date (screenshots, chat
    images, app caches) get their own file modification time written back as the
    capture date. That time is the moment the shot was taken or the image was
    saved, so those files return to the real timeline instead of piling up on the
    transfer day.

    Run it with no arguments to get an interactive wizard. Drag and drop is supported,
    and the wizard asks about every switch below, so a double-click run can do
    everything a hand-typed command line can.

    One thing the copy alone cannot fix: iPhone screenshots are HEICs encoded with
    the HEVC "Format Range Extensions" profile, which Xiaomi's decoder does not
    implement — they land on the phone and fail to open, while the camera photos
    beside them are fine. By default those files (and only those) are converted to
    JPEG on the way out, with the capture date carried over. -NoHeicConvert keeps
    the plain copy.
    不带参数运行时进入交互式向导，可以把文件夹直接拖进窗口。向导会把下面每个开关都问
    一遍，所以双击运行能干的事和手敲参数完全一样。

    有一件事只靠复制解决不了：iPhone 的截图是用 HEVC「Format Range Extensions」档位编码的
    HEIC，小米的解码器没有实现这一档 —— 文件传上去能落地，点开却报错，而旁边的相机照片
    一切正常。默认会把这一批（且只有这一批）在输出时转成 JPEG，拍摄时间一并带过去。
    加 -NoHeicConvert 则保持单纯复制。

    iPhone 导出的目录有两种常见布局，都会把照片摊在几十个子文件夹里：

      * 老式 DCIM    100APPLE、101APPLE、102APPLE…（按文件数量切分）
      * 年月命名     201507_a、201604_a、202511_b…（年月 + 批次字母）

    安卓相册会为每个目录生成一个相册分组，直接整目录复制的结果是一堆叫「100APPLE」
    或「202511_b」的无意义相册。

    本脚本把所有媒体文件复制到单一目录，绝不覆盖任何已存在文件，保留原始文件时间戳，
    并可调用 ExifTool 校验 EXIF 拍摄时间，确保目标相册按真实拍摄日期排序，而不是按
    传输日期堆在一起。

    加上 -FillDate 参数后，没有 EXIF 拍摄时间的文件（截图、聊天图片、App 缓存）会把自身的
    修改时间写回成拍摄时间 —— 那个时间就是当年按下快门或存图的那一刻，于是它们回到真实的
    时间线上，而不是全部堆在迁移当天。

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

.PARAMETER NoHeicConvert
    Turn off the default HEIC -> JPEG conversion.

    Some iPhone HEICs use the HEVC "Format Range Extensions" profile — that is
    what screenshots (and long / cropped screenshots) are encoded with. Xiaomi's
    HEVC decoder only implements Main / Main Still Picture, so those files open
    with "unsupported format or damaged file" while the camera photos beside them
    display fine. The extension and the file size never show the difference.

    By default the script detects that profile and converts exactly those files
    to JPEG in the output folder, keeping the capture date inside the file, then
    deletes the unreadable HEIC from the output. Camera photos are left alone —
    they display fine, and re-encoding them would only triple their size.
    Converted files are dated exactly like every other photo: the capture date is
    copied from the HEIC with ExifTool, and any file that still has no date goes
    through the normal -FillDate / -FixCreated path.

    The conversion brings its own decoder: a portable ImageMagick build with
    libheif and libde265 inside magick.exe. It is not borrowed from Windows on
    purpose — the Store's HEVC extension is a per-machine install that is not
    present everywhere, and without it the imaging stack cannot open a HEIC at
    all, which turned "does this tool convert" into a property of the machine
    rather than of the tool. If magick.exe is missing, the conversion is skipped
    up front, the reason is printed, and the HEICs are copied untouched instead
    of leaving a folder full of empty JPEGs. If it is present, one file is still
    decoded first as a smoke test.

    关闭默认的 HEIC → JPEG 转换。

    iPhone 有一部分 HEIC 用的是 HEVC 的「Format Range Extensions」档位 —— 截图（含长截图、
    局部截图）就是这个档位。小米的 HEVC 解码器只实现 Main / Main Still Picture，所以这些
    文件会报「格式不支持或文件已损坏」，而同一批里相机拍的却能正常显示；扩展名和体积都
    看不出区别。

    默认行为：识别出这个档位后，只把这一批转成 JPEG 放进输出目录，拍摄时间跟着文件走，
    然后把输出目录里那份打不开的 HEIC 删掉。相机照片一个都不动 —— 它们本来就能显示，
    重新编码只会让体积涨两三倍。转出来的文件和其他照片一样处理日期：拍摄时间用 ExifTool
    从 HEIC 搬过来，仍然没有日期的再走正常的 -FillDate / -FixCreated 流程。

    转换自带解码器：一份把 libheif 和 libde265 编进 magick.exe 的 ImageMagick 便携版。
    故意不借 Windows 那个 —— 商店里的 HEVC 扩展是一台机器一次安装、不是每台都有，没装的
    机器上图像栈根本打不开 HEIC，于是「这工具能不能转」变成了机器的属性而不是工具的属性。
    找不到 magick.exe 就在开始前跳过转换并说明原因，HEIC 原样复制，不会留下一个满是空 JPG
    的目录；找得到也仍然先真解一个文件做冒烟测试。

.PARAMETER JpegQuality
    JPEG quality for the converted HEICs, 1-100, default 95.

    JPEG is lossy by definition, so "no loss" is not an option here. 95 with
    4:4:4 chroma (subsampling=0, what this script uses) is visually lossless on
    screenshots: text edges stay crisp and colours do not smear. 85-90 is a bit
    smaller with slightly softer text; 100 is larger and still not lossless.
    The only truly lossless choice would be PNG, which on screenshots costs
    three to five times the size.

    转换后的 JPEG 质量，1-100，默认 95。

    JPEG 本身是有损格式，这里没有「无损」可选。95 配 4:4:4 色度（本脚本用的
    subsampling=0）对截图来说是视觉无损：文字边缘清晰、颜色不发糊。85-90 体积略小、
    文字略软；100 体积更大，但仍然不是无损。真要无损只能用 PNG，代价是截图体积涨三到五倍。

.PARAMETER AllExtensions
    Copy every non-hidden file instead of only known media extensions.
    不按扩展名过滤，复制所有非隐藏文件。

.PARAMETER NoExif
    Skip the optional ExifTool verification and date-backfill step.
    跳过可选的 ExifTool 校验与日期回填步骤（报表由 -WithReport 单独控制）。

.PARAMETER FillDate
    Write a capture date into files that have none, using the file's own
    modification time. Only touches files with no EXIF DateTimeOriginal, so real
    photos are never modified. Requires ExifTool; silently skipped without it.
    给没有拍摄时间的文件回填日期，用的是文件自身的修改时间。只处理没有 EXIF
    DateTimeOriginal 的文件，真实照片一个字节都不动。需要 ExifTool，没装则跳过。

.PARAMETER FixCreated
    Set the Windows creation time of every output file to its capture time, so
    Explorer stops showing the migration day as "Created". The modification time
    is aligned too, so the two never disagree. Source files are not touched.
    把输出文件的 Windows 创建时间改成它的拍摄时间，资源管理器里就不会再显示成迁移
    当天。修改时间也一并统一成同一个值，两个时间不会互相矛盾。源文件不动。

.PARAMETER WithReport
    Write the CSV report. Off by default: the report exists to help repair files
    by hand, and once the dates are right it is just one more file to delete.
    It records where each file came from, its capture date, and how that date was
    obtained. The same report is still written automatically when -Report points
    at a path.
    生成 CSV 报表。默认关闭 —— 报表是用来手工修文件的，日期都对上之后它就只是个
    多余的文件。里面记录每个文件的来源目录、拍摄时间，以及这个时间是怎么来的。
    用 -Report 指定路径时仍然会生成。

.PARAMETER Report
    Explicit CSV report path. Giving this implies -WithReport; the default path
    <Destination>\photo-report.csv is used only when -WithReport is passed alone.
    显式指定 CSV 报表路径。给了路径就等于要求生成报表；只加 -WithReport 时才用
    默认路径「目标目录\photo-report.csv」。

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

    Files with no EXIF capture date get their own file modification time written
    back as the capture date, so screenshots stop clustering on the transfer day.
    没有 EXIF 拍摄时间的文件会把自身的修改时间写回去当拍摄时间，截图不会再全挤在
    迁移当天。

.EXAMPLE
    .\Flatten-iPhonePhotos.ps1 D:\iPhoneRaw D:\iPhoneFlat -JpegQuality 88 -Yes

    Keep the default HEIC conversion but write smaller JPEGs. Use -NoHeicConvert
    to leave every HEIC untouched.
    保留默认的 HEIC 转换，但输出体积更小的 JPEG。加 -NoHeicConvert 则一份 HEIC 都不动。

.NOTES
    Version : 2.2.0
    Change  : 2.2.0 -- video dates. Android reads a clip's date from the container
              header (mvhd), never from the file time, so an MP4 whose header said
              0000:00:00:00 showed up under "today" in the phone gallery however
              correct its file time was. iPhones write that field properly in their
              own .MOV; MP4s from chat apps, screen recorders and converters often
              leave it zeroed. The output folder is now scanned once and those
              clips get the (already aligned) file time written into mvhd with -P
              so it does not stamp "now" onto them. Also fixed an eight-hour skew:
              container times were read as bare local values, now read as UTC via
              -api QuickTimeUTC=1 and converted, so the Windows created/modified
              times of videos finally match what the phone shows.
              2.2.0 —— 视频日期。安卓从容器头（mvhd）读视频日期，从不看文件时间，所以
              头部写着 0000:00:00:00 的 MP4，文件时间再对，到了手机相册也归在「今天」。
              iPhone 自己写的 .MOV 这个字段是正常的；聊天软件、录屏、转码工具产出的
              MP4 常常把它清零。现在会扫一遍输出目录，把这些视频用（已经对齐好的）文件
              时间写进 mvhd，并加 -P 避免 exiftool 给它们盖上「现在」。同时修掉一个 8
              小时偏差：容器时间以前被当成裸的本地值读，现在用 -api QuickTimeUTC=1 按
              UTC 读再转换，Windows 里看到的创建/修改时间终于和手机上一致。
              以下是 2.1.1。
              2.1.1 -- two wizard-output fixes. Read-Host already appends ": " to
              its prompt, so the JPEG quality prompt no longer carries a colon of
              its own (it printed ": :"). And every external tool call now
              re-seats [Console]::OutputEncoding against the console's live code
              page: a native tool shares our console window and can change that
              code page, after which Chinese text turned into mojibake while the
              ASCII on the same line stayed readable. Below, 2.1.0.
              2.1.1 —— 两处向导输出修复。Read-Host 会自动在提示语后面补 ": "，所以 JPEG
              质量提示不再自带冒号（原先会打成 ": :"）。另外每次调用外部工具后都会拿控制台
              的真实代码页重新对齐 [Console]::OutputEncoding：外部工具和我们共用同一个控制台
              窗口，能改掉它的代码页，一改之后中文全成乱码、同一行的英文却照常可读。
              以下是 2.1.0。
              2.1.0 -- the HEIC -> JPEG conversion now carries its own decoder: a
              portable ImageMagick build with libheif + libde265 in magick.exe,
              looked up like ExifTool (PATH, script folder, .\tools\, .\_tools\).
              2.0.0 borrowed Windows' HEVC decoder, which made the feature depend
              on a Store install that is not on every machine — on those machines
              the conversion silently degraded to a plain copy. One bundled
              binary behaves the same everywhere, and it decodes the extended
              profile Xiaomi rejects. magick keeps the Display P3 ICC profile and
              the capture time, so colours survive the round trip (the old path
              dropped ICC). Missing magick.exe now skips the step up front with a
              pointer to tools\README.md instead of failing mid-run.
              以下是 2.0.0。
              2.0.0 -- the HEIC -> JPEG conversion was pure PowerShell: decoding
              used WIC via PresentationCore, encoding used JpegBitmapEncoder, so
              no second runtime was needed. Superseded by 2.1.0.
              2.1.0 —— HEIC → JPEG 转换改成自带解码器：一份把 libheif + libde265 编进
              magick.exe 的 ImageMagick 便携版，查找顺序与 ExifTool 相同（PATH、脚本
              目录、.\tools\、.\_tools\）。2.0.0 是借 Windows 的 HEVC 解码器，于是这个
              功能取决于一次商店安装，而那不是每台机器都有 —— 那些机器上转换会静默退化成
              原样复制。一个自带的二进制在哪都一样，也认得出小米拒绝的那一档扩展档位。
              magick 会保留 Display P3 的 ICC 配置和拍摄时间，颜色在往返中不丢（旧路径
              会把 ICC 丢掉）。找不到 magick.exe 时改为在开始前跳过这一步并指向
              tools\README.md，而不是跑到一半才失败。
              以下是 2.0.0。
              2.0.0 —— HEIC → JPEG 转换曾是纯 PowerShell：解码用 WIC（经
              PresentationCore），编码用 JpegBitmapEncoder，不需要第二个运行时。
              已被 2.1.0 取代。
              1.9.0 -- detect HEICs encoded with the HEVC "Format Range Extensions"
              profile (screenshots) and convert only those to JPEG, because
              Xiaomi's decoder cannot open them. On by default; -NoHeicConvert
              turns it off, -JpegQuality sets the quality. Converted files keep
              their capture date and go through the normal date steps.
              1.9.0 —— 识别 HEVC「Format Range Extensions」档位（截图）并只把这一批转成
              JPEG，因为小米的解码器打不开。默认开启，-NoHeicConvert 关闭，
              -JpegQuality 控制质量。转出的文件保留拍摄时间，并照常走日期处理流程。
    Author  : neverno
    License : MIT
    Repo    : https://github.com/neverno/iphone-to-android-photos
    Requires: Windows PowerShell 5.1+ or PowerShell 7+
    Optional: ExifTool (https://exiftool.org) — looked up on PATH, then next to
    this script, then in .\tools\, then in .\_tools\
    HEIC conversion: ImageMagick (portable Q16 x64 build, one magick.exe) — looked
    up in the same four places. Only needed when the conversion is wanted; without
    it the HEICs are copied untouched and the run says so.
    See tools\README.md for both download links and the required folder layout.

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

    [switch]$NoHeicConvert,

    [ValidateRange(1, 100)]
    [int]$JpegQuality = 95,

    [switch]$AllExtensions,
    [switch]$NoExif,
    [switch]$FillDate,
    [switch]$FixCreated,
    [switch]$WithReport,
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
$script:ExifToolShown = $false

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
#  Window chrome / 窗口外观
# ============================================================
# Double-clicked, the exe used to leave "G:\...\Flatten-iPhonePhotos.exe" in the
# title bar — the one string a user never needs to read. Same treatment as
# Clean-HyperVOrphans.ps1: a fixed title, a fixed window size, and the window
# centred on the primary screen.
# 双击 exe 时标题栏原来是一长串路径 —— 使用者永远不需要读它。做法与
# Clean-HyperVOrphans.ps1 一致：固定标题、固定窗口尺寸、窗口在主屏居中。
$script:AppName = 'iPhone Photos Flattener'
$script:AppVersion = '2.2.0'   # keep in sync with .NOTES Version; build.ps1 reads this
$script:AppTitle = $script:AppName + '  v' + $script:AppVersion

try { $Host.UI.RawUI.WindowTitle = $script:AppTitle } catch { }

# Console.SetWindowPosition only moves the viewport inside the buffer, so screen
# centring has to go through Win32. Add-Type is inside try/catch on purpose: if a
# policy blocks it, the tool runs uncentred instead of failing to start.
# SetConsoleWindowInfo 管的是「窗口在缓冲区里的视口」，在屏幕上挪窗口只能走 Win32。
# Add-Type 包在 try/catch 里：策略禁掉时窗口不居中，但工具照常启动。
function Center-ConsoleWindow {
    try {
        if (-not ([System.Management.Automation.PSTypeName]'IfpConsoleWin').Type) {
            $cs = @'
using System;
using System.Runtime.InteropServices;
public class IfpConsoleWin {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);
    [DllImport("user32.dll")] public static extern int GetSystemMetrics(int nIndex);
}
'@
            Add-Type -TypeDefinition $cs -ErrorAction Stop
        }

        $h = [IfpConsoleWin]::GetConsoleWindow()
        if ($h -eq [IntPtr]::Zero) { return }

        $r = New-Object IfpConsoleWin+RECT
        if (-not [IfpConsoleWin]::GetWindowRect($h, [ref]$r)) { return }

        $sw = [IfpConsoleWin]::GetSystemMetrics(0)   # SM_CXSCREEN / 主屏宽（像素）
        $sh = [IfpConsoleWin]::GetSystemMetrics(1)   # SM_CYSCREEN / 主屏高（像素）
        if ($sw -le 0 -or $sh -le 0) { return }

        $ww = $r.Right - $r.Left
        $wh = $r.Bottom - $r.Top
        $x = [int][Math]::Floor(($sw - $ww) / 2)
        $y = [int][Math]::Floor(($sh - $wh) / 2)
        if ($x -lt 0) { $x = 0 }
        if ($y -lt 0) { $y = 0 }

        # SWP_NOSIZE(0x01) | SWP_NOZORDER(0x04)：只挪位置，不动大小与层级
        [void][IfpConsoleWin]::SetWindowPos($h, [IntPtr]::Zero, $x, $y, 0, 0, 0x01 -bor 0x04)
    } catch {
        # 无控制台窗口（输出被重定向）或 Add-Type 被策略禁用时静默跳过
    }
}

# Order matters and is easy to get wrong:
#   1. SetWindowSize also resets the buffer to the window size -> window first
#   2. the window may not be smaller than it currently is -> clamp both ways
#   3. a small screen cannot fit the requested size -> shrink to what fits
# 顺序弄反就白设：SetWindowSize 会连带重置缓冲区，所以必须先窗口后缓冲；窗口也不能
# 小于当前值；小屏开不到目标尺寸时按实际可容纳值缩小。
function Set-ConsoleLayout {
    param(
        [int]$Width = 92,
        [int]$Height = 40,
        [int]$BufferHeight = 5000,
        [switch]$Center
    )
    try {
        # LargestWindowWidth has been seen returning pixels instead of columns on
        # some Win11 builds / virtual display drivers, so the unit is detected
        # before converting.
        # 部分 Win11 版本/虚拟显示驱动下 LargestWindowWidth 返回的是像素而非列数，
        # 先判别单位再换算。
        $maxCols = [Console]::LargestWindowWidth
        $maxRows = [Console]::LargestWindowHeight
        if ($maxCols -gt 1000) { $maxCols = [int][Math]::Floor($maxCols / 8) }
        if ($maxRows -gt 250)  { $maxRows = [int][Math]::Floor($maxRows / 16) }
        if ($maxCols -lt 40) { $maxCols = 40 }
        if ($maxRows -lt 12) { $maxRows = 12 }

        $w = [Math]::Min($Width,  $maxCols)
        $h = [Math]::Min($Height, $maxRows)
        if ($w -lt [Console]::WindowWidth)  { $w = [Console]::WindowWidth }
        if ($h -lt [Console]::WindowHeight) { $h = [Console]::WindowHeight }

        [Console]::SetWindowSize($w, $h)
        [Console]::SetBufferSize($w, [Math]::Max($BufferHeight, $h))
    } catch {
        # 宿主不支持、窗口已最大化、输出被重定向时静默跳过，不影响主流程
    }

    # Centring is attempted even when the resize above failed: a maximised window
    # already fills the screen, so SetWindowPos is the only harmless no-op left.
    # 即使上面调整尺寸失败也照样尝试居中：窗口已最大化时它就是一步空操作。
    if ($Center) { Center-ConsoleWindow }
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

# Human size with one decimal. Only the HEIC numbers use it, but they are the
# numbers people read to decide whether to wait for the conversion.
# 人类可读的体积，保留一位小数。只有 HEIC 相关数字用它，而那正是一个人决定要不要等
# 转换的那组数字。
function Format-Size {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return ('{0:N1} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N0} MB' -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ('{0:N0} KB' -f ($Bytes / 1KB)) }
    return ($Bytes.ToString() + ' B')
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
    param(
        [int]$Done,
        [int]$Total
    )
    $percent = 0
    if ($Total -gt 0) { $percent = [int](($Done / [double]$Total) * 100) }

    $barWidth = 28
    $filled = [int]($barWidth * $percent / 100)
    $bar = ('#' * $filled) + ('-' * ($barWidth - $filled))
    $line = '    [{0}] {1,3}%  {2} / {3}' -f $bar, $percent, $Done, $Total

    if ($script:Interactive) {
        # Pad to a fixed width: Done / Total grow a digit at a time, so a shorter
        # line would leave the tail of the previous one on screen after \r.
        # 补空格到固定宽度：Done / Total 每进一位行就变短，不补齐会在 \r 之后留下上一条的残字。
        Write-Host ("`r" + ($line + '   ').PadRight(80)) -NoNewline
    } elseif (($percent - $script:LastPercent) -ge 10 -or $Done -eq $Total) {
        Write-Host $line
        $script:LastPercent = $percent
    }
}

# Finish a phase that used Write-ProgressBar: the bar line is written without a
# newline, so anything printed afterwards would land on top of it.
# 结束一个用过 Write-ProgressBar 的阶段：进度条行没有换行符，后续输出会覆盖在它上面。
function Close-ProgressBar {
    if ($script:Interactive) { Write-Host '' }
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
        Write-Warn (T '请输入 y 或 n；直接回车 = 默认值（方括号里大写的那个字母）。' 'Answer y or n; press Enter for the default (the capital letter in the brackets).')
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

# Where to look for the bundled tools. The obvious answer — $PSScriptRoot — is a
# trap here: ps2exe compiles the script into an exe and $PSScriptRoot is an EMPTY
# string in that host, so Join-Path throws "Cannot bind argument to parameter
# 'Path' because it is an empty string" and takes the whole run down with it.
# That is exactly what happened after a full 6235-file transfer finished: the copy
# was done, then the EXIF step crashed on this lookup.
# 找随包工具时，第一反应是 $PSScriptRoot，但这在 ps2exe 打包的 exe 里是个坑：该变量
# 是空字符串，Join-Path 会抛「参数 Path 为空字符串」，把整个流程带崩 —— 6235 个文件
# 复制完了，倒在后面的 EXIF 步骤上，正是这么发生的。
# 所以这里先收集「非空」的候选目录：脚本目录 → exe 自身所在目录 → 当前目录。
function Get-ToolSearchDirs {
    $dirs = New-Object 'System.Collections.ArrayList'

    if ($PSScriptRoot) { [void]$dirs.Add($PSScriptRoot) }

    # ps2exe host: the running process is the exe, so its folder is the real base.
    # ps2exe 宿主下，当前进程就是这个 exe，它所在目录才是真正的基准。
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

function Find-ExifTool {
    $cmd = Get-Command -Name 'exiftool' -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    # Same lookup order as Find-Copier in Pull-PhonePhotos.ps1, so both tools can
    # live in one folder. .\tools\ is the repo-local home; see tools\README.md
    # for where to download them.
    # 与 Pull-PhonePhotos.ps1 的 Find-Copier 使用同一套查找顺序，两个工具可以放在
    # 同一个目录。.\tools\ 是仓库内的固定位置，下载地址见 tools\README.md。
    $names = @('exiftool.exe', 'exiftool(-k).exe', 'tools\exiftool.exe', '_tools\exiftool.exe')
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

# Report once — and only once — whether ExifTool was found and which build is in
# use. Before this existed, a run with no ExifTool simply skipped the date steps
# without saying anything until the very end, which reads as "did it even look?".
# It is shown at the first point where it changes what the user would answer:
# the [3/4] options step, or step 7 when the wizard was skipped.
# 只在第一次把「有没有 ExifTool、用的是哪个版本」说清楚一次。之前没装的话，日期那几步
# 会被静默跳过，直到最后才提一句，看起来就像「到底有没有找过」。打印位置选在它会影响
# 用户判断的地方：[3/4] 选项步骤，或者跳过向导时的第 7 步。
function Show-ExifToolStatus {
    param([string]$ExifTool)
    if ($script:ExifToolShown) { return }
    $script:ExifToolShown = $true

    if ($ExifTool) {
        $ver = ''
        try {
            $out = (Invoke-NativeQuiet -Tool $ExifTool -Arguments @('-ver')).Output
            if ($out) { $ver = ' ' + (@($out)[0]).ToString().Trim() }
        } catch { }
        Write-Ok (T ('已找到 ExifTool' + $ver + '：' + $ExifTool) ('ExifTool' + $ver + ' found: ' + $ExifTool))
    } else {
        Write-Warn (T '未找到 ExifTool：补日期和拍摄时间校验都会被跳过，复制本身不受影响' 'ExifTool not found: date backfill and the capture-date check are skipped, the copy itself is unaffected')
        Write-Note (T '把 exiftool.exe 放进本程序旁边的 tools 目录（或加入 PATH）即可，下载地址见 tools\README.md' 'Drop exiftool.exe into the tools folder next to this program (or onto PATH); see tools\README.md for the download link')
    }
}

# Run ExifTool and read its output as UTF-8 regardless of the console code page.
#
# PowerShell decodes a native command's stdout with the console code page — GBK on
# a Chinese Windows — while ExifTool writes file names as UTF-8 because we ask it
# to. The mismatch turns every non-ASCII path into mojibake, and the by-name /
# by-path lookups then silently miss. The switch has to wrap the call itself: doing
# it for a whole phase would also re-encode the progress bar drawn in between.
# PowerShell 用控制台代码页（中文系统是 GBK）解码外部程序的输出，而 ExifTool 按我们
# 要求的 UTF-8 写文件名。两边不一致，非 ASCII 路径就成了乱码，按名字/按路径查表会静默
# 全部落空。切换只能包住调用本身 —— 包整个阶段会把中间画的进度条一起重新编码。
function Invoke-NativeUtf8 {
    param(
        [Parameter(Mandatory = $true)][string]$Tool,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )
    $prev = $null
    try {
        $prev = [Console]::OutputEncoding
        [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
    } catch { $prev = $null }

    try {
        return Invoke-NativeQuiet -Tool $Tool -Arguments $Arguments
    } finally {
        if ($null -ne $prev) {
            try { [Console]::OutputEncoding = $prev } catch { }
        }
        Sync-ConsoleEncoding
    }
}

# Read every file's capture date in one pass, in chunks, with the bar moving.
#
# Why chunks: one ExifTool launch over a few thousand files would still be a single
# launch, but its stdout only flushes when the process exits — measured on a 300
# file folder, the redirected output file stayed at 0 bytes for the whole run and
# appeared in full at the end. So a single-launch scan cannot report progress at
# all. Splitting the list into ~12 launches costs roughly 0.4 s each and buys a
# real "N / total" counter, which is what makes a minute-long wait tolerable.
# 为什么要分块：一次跑完几千个文件虽然只启动一次 ExifTool，但它的标准输出要等进程
# 退出才一次性刷出 —— 实测 300 个文件时重定向文件全程 0 字节，结束时才出现全部内容，
# 所以单次启动根本拿不到进度。拆成约 12 次启动，每次多花约 0.4 秒，换来真实的
# 「N / 总数」计数，一分钟的等待才不像卡死。
#
# The file list travels through an -@argfile because a few hundred full paths blow
# past the 32 KB command-line limit. / 文件清单用 -@argfile 传，几百个完整路径会超过
# 32 KB 命令行上限。
function Get-CaptureRows {
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [Parameter(Mandatory = $true)][string]$ExifTool,
        # Optional explicit file list. When given, only these paths are read. The
        # check step passes the planned files, so a re-run into a folder that
        # already holds thousands of photos does not re-read all the leftovers —
        # and the bar's denominator is the real number of files in scope.
        # 可选的显式文件清单。给了就只读这些路径：检查步骤因此只读计划内的文件，重跑进一个
        # 已经有几千张照片的目录时，不会把历史文件重读一遍，进度条分母也是真实范围。
        [string[]]$Paths,

        # Ask for GeneralProfileIDC as well. That is the one field that separates a
        # HEIC the phone can open (Main Still Picture) from a screenshot it cannot
        # (Format Range Extensions); extension, size and dimensions do not.
        # 顺带读出 GeneralProfileIDC。手机能打开（Main Still Picture）和打不开（截图用的
        # Format Range Extensions）的唯一区别就在这个字段上 —— 扩展名、体积、尺寸都看不出来。
        [switch]$WithProfile
    )

    # An empty -Paths means "nothing to read", not "read the whole folder": the
    # difference is what keeps a run with an empty plan from scanning a huge
    # output folder for files it will never touch.
    # 空的 -Paths 表示「没有要读的」，不是「读整个目录」—— 计划为空时不至于把巨大的
    # 输出目录整个扫一遍。
    if ($PSBoundParameters.ContainsKey('Paths')) {
        $files = [string[]]@($Paths | Where-Object { $_ -and [System.IO.File]::Exists($_) })
    } else {
        $files = [string[]]@(Get-ChildItem -LiteralPath $Folder -File -Recurse -Force -ErrorAction SilentlyContinue |
            ForEach-Object { $_.FullName })
    }
    if ($files.Count -eq 0) { return @() }

    $total = $files.Count
    # Aim at a dozen steps: below that the bar barely moves, above it each launch
    # costs more than the information it adds.
    # 目标十二步左右：太少条几乎不动，太多则每次启动的开销超过它带来的信息。
    $chunkSize = [int][Math]::Ceiling($total / 12.0)
    if ($chunkSize -lt 150) { $chunkSize = 150 }
    if ($chunkSize -gt 1500) { $chunkSize = 1500 }

    $rows = New-Object 'System.Collections.ArrayList'
    $argFile = [System.IO.Path]::GetTempFileName()
    $script:LastPercent = -1
    $utf8 = New-Object System.Text.UTF8Encoding($false)

    # Paint before the first launch: ExifTool itself needs a moment to start.
    # 第一次启动前先画出来：ExifTool 自身启动也要时间。
    Write-ProgressBar -Done 0 -Total $total

    $painted = 0
    try {
        for ($i = 0; $i -lt $total; $i += $chunkSize) {
            $end = [Math]::Min($i + $chunkSize - 1, $total - 1)
            $paths = [string[]]@($files[$i..$end])
            [System.IO.File]::WriteAllLines($argFile, $paths, $utf8)

            # QuickTimeUTC makes exiftool report the container's mvhd time in UTC
            # with an explicit offset ("2025:12:24 13:05:48+08:00"). Without it the
            # number comes back bare and gets read as local time, which lands every
            # video eight hours early on this machine. EXIF DateTimeOriginal has no
            # offset to begin with, so the option leaves photos exactly as they were.
            # QuickTimeUTC 让 exiftool 把容器 mvhd 的时间按 UTC 报出来，并带上明确的偏移
            # （"2025:12:24 13:05:48+08:00"）。不加这个选项，返回的是一个裸数字，会被
            # 当成当地时间读，在这台机器上每个视频都早 8 小时。EXIF 的 DateTimeOriginal
            # 本来就不带偏移，所以这个选项对照片没有任何影响。
            $tags = @('-csv', '-FileName', '-SourceFile', '-DateTimeOriginal', '-MediaCreateDate', '-api', 'QuickTimeUTC=1')
            if ($WithProfile) { $tags += @('-GeneralProfileIDC') }
            $arguments = $tags + @('-charset', 'filename=utf8', '-@', $argFile)
            $out = Invoke-NativeUtf8 -Tool $ExifTool -Arguments $arguments
            $lines = @(@($out.Output) | Where-Object { $_ -and $_.Trim() })
            # First line is the CSV header; a chunk with only that had no readable file.
            # 第一行是 CSV 表头；只有表头说明这一批没有能读出内容的文件。
            if ($lines.Count -gt 1) {
                try {
                    foreach ($row in @($lines | ConvertFrom-Csv)) { [void]$rows.Add($row) }
                } catch { }
            }

            # The last chunk would otherwise paint 100% here and again below.
            # 最后一批如果在这里画到 100%，下面再画一次就会重复一行。
            if ($end + 1 -lt $total) {
                Write-ProgressBar -Done ($end + 1) -Total $total
                $painted = $end + 1
            }
        }

        # Land on 100% even if a file was skipped, so the bar never stops short.
        # 即使有个别文件被跳过也补到 100%，不让进度条停在差一点的位置。
        if ($painted -lt $total) { Write-ProgressBar -Done $total -Total $total }
    } finally {
        Close-ProgressBar
        Remove-Item -LiteralPath $argFile -Force -ErrorAction SilentlyContinue
    }

    return $rows.ToArray()
}

# Pull one date out of a row, preferring the real capture time and falling back to
# the container's own create time (videos carry the latter only).
# 从一行里取一个日期：优先真正的拍摄时间，没有就退回容器自带的创建时间（视频只有它）。
function Get-RowStamp {
    param([Parameter(Mandatory = $true)]$Row)
    # ConvertFrom-Csv drops a column entirely when no row has it, and StrictMode
    # makes touching a missing property fatal. / 整列都为空时 ConvertFrom-Csv 不会
    # 创建该属性，而 StrictMode 下访问它直接报错。
    $stamp = ''
    if ($Row.PSObject.Properties['DateTimeOriginal']) { $stamp = $Row.DateTimeOriginal }
    if (-not $stamp -and $Row.PSObject.Properties['MediaCreateDate']) { $stamp = $Row.MediaCreateDate }
    if (-not $stamp) { return '' }

    # Zeroed container times ("0000:00:00 00:00:00") are no date at all: treating
    # them as valid is what used to hide date-less videos from the backfill step.
    # 容器里的全零时间（"0000:00:00 00:00:00"）等于没有日期：把它当成有效值，正是
    # 以前那些没日期的视频躲过回填的原因。
    if ($stamp -match '^0{4}:0{2}:0{2}') { return '' }

    $norm = [regex]::Replace($stamp, '^(\d{4}):(\d{2}):(\d{2})', '$1-$2-$3')

    # Video times now carry an offset; DateTimeOffset turns them into local time.
    # A photo's bare EXIF time has no offset, so None means "it is local already",
    # which is exactly right.
    # 视频时间现在带偏移，DateTimeOffset 会把它转成本地时间。照片的 EXIF 时间没有
    # 偏移，None 表示「本来就是本地时间」，正合适。
    try {
        $dto = [DateTimeOffset]::MinValue
        $styles = [System.Globalization.DateTimeStyles]::None
        if ([DateTimeOffset]::TryParse($norm, [System.Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$dto)) {
            return $dto.LocalDateTime.ToString('yyyy-MM-dd HH:mm:ss')
        }
    } catch { }

    return $norm
}

function Get-CaptureDateMap {
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [Parameter(Mandatory = $true)][string]$ExifTool,
        [string[]]$Paths
    )
    $map = @{}
    foreach ($row in (Get-CaptureRows -Folder $Folder -ExifTool $ExifTool -Paths $Paths)) {
        if (-not $row.FileName) { continue }
        $stamp = Get-RowStamp -Row $row
        if (-not $stamp) { continue }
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
        [Parameter(Mandatory = $true)][string]$ExifTool,
        [string[]]$Paths
    )
    $map = @{}
    foreach ($row in (Get-CaptureRows -Folder $Folder -ExifTool $ExifTool -Paths $Paths)) {
        if (-not $row.SourceFile) { continue }
        $stamp = Get-RowStamp -Row $row
        if (-not $stamp) { continue }
        # exiftool always reports forward slashes, Windows paths use backslashes,
        # so normalize before using the path as a key.
        # exiftool 输出的路径固定用正斜杠，而 Windows 路径是反斜杠，做键之前先归一化。
        $pathKey = $row.SourceFile.Replace('/', '\').ToLowerInvariant()
        $map[$pathKey] = $stamp
    }
    return $map
}

# ============================================================
#  HEIC the phone cannot open / 手机打不开的 HEIC
# ============================================================
# iPhone writes two different HEVC profiles into files that look identical from
# the outside — same .HEIC extension, same folder, comparable size:
#
#   Main Still Picture        camera photos (4032x3024 and friends)
#   Format Range Extensions   screenshots (1125 wide = 375pt * 3x, including the
#                             long / cropped ones at 1125x411, 1125x978 ...)
#
# Xiaomi's HEVC decoder implements Main / Main Still Picture only. RExt is a
# professional-range extension it simply does not know, so those files land on the
# phone and fail with "unsupported format or damaged file" while the camera photos
# sitting next to them open fine. Measured on one 2874-HEIC export: 1670 Main
# (display fine) and 1204 RExt (all fail, all 1125 wide).
# The files are not damaged — libde265 decodes them completely and cleanly. Only
# the phone's decoder is limited, which is why re-encoding to JPEG fixes it.
#
# 同一次导出里的 HEIC 有两种 HEVC 档位，从外面完全看不出来（同样的扩展名、同一个目录、
# 体积也相近）：
#
#   Main Still Picture      相机照片（4032x3024 这类）
#   Format Range Extensions 截图（1125 宽 = 375pt × 3x，长截图 / 局部截图是 1125x411 等）
#
# 小米的 HEVC 解码器只实现 Main / Main Still Picture，RExt 是它不认识的专业扩展档位，
# 于是这些文件传上去能落地、点开却报「格式不支持或文件已损坏」，而旁边的相机照片正常。
# 实测一次 2874 个 HEIC 的导出：1670 个 Main（正常）、1204 个 RExt（全部打不开，全是 1125 宽）。
# 文件本身没坏 —— libde265 能完整干净地解出来，只是手机的解码器认不了这一档，所以转成
# JPEG 就能解决。
$script:RextProfile = 'Format Range Extensions'

# Which of these files use the profile the phone cannot open, keyed by full path.
# 这些文件里哪些用了手机打不开的档位，按完整路径做键。
function Get-HeicProfileMap {
    param(
        [Parameter(Mandatory = $true)][string]$Folder,
        [Parameter(Mandatory = $true)][string]$ExifTool,
        [string[]]$Paths
    )
    $map = @{}
    foreach ($row in (Get-CaptureRows -Folder $Folder -ExifTool $ExifTool -Paths $Paths -WithProfile)) {
        if (-not $row.SourceFile) { continue }
        $profile = ''
        if ($row.PSObject.Properties['GeneralProfileIDC']) { $profile = $row.GeneralProfileIDC }
        $key = $row.SourceFile.Replace('/', '\').ToLowerInvariant()
        $map[$key] = $profile
    }
    return $map
}

# A converted file must not overwrite an unrelated photo that already owns the
# .JPG name, so the name is taken from the same pool the planner uses and only
# falls back to the _2 / _3 suffix when it really is taken — either by another
# file in this plan or by something already sitting in the output folder.
# 转出来的文件不能盖掉另一个本来就叫这个名字的 .JPG，所以名字从计划用的同一张表里取，
# 真的被占了（计划里另一个文件要用，或输出目录里已经存在）才退回 _2 / _3 后缀。
function Get-FreeTargetName {
    param(
        [Parameter(Mandatory = $true)][string]$BaseName,
        [Parameter(Mandatory = $true)][string]$Extension,
        [Parameter(Mandatory = $true)][hashtable]$Used,
        [string]$Folder = ''
    )
    $candidate = $BaseName + $Extension
    $index = 2
    while ($true) {
        $taken = $Used.ContainsKey($candidate.ToLowerInvariant())
        if (-not $taken -and $Folder) {
            if (Test-Path -LiteralPath (Join-Path -Path $Folder -ChildPath $candidate)) { $taken = $true }
        }
        if (-not $taken) { return $candidate }
        $candidate = '{0}_{1}{2}' -f $BaseName, $index, $Extension
        $index++
        if ($index -gt 9999) { return $candidate }
    }
}

# Parse the JPEG quality answer. 0 means "not usable, ask again"; an empty answer
# means the default. Full-width digits are folded so a Chinese IME does not have
# to be switched off first.
# 解析 JPEG 质量的输入。返回 0 表示不可用、要重问；空输入取默认值。全角数字会折算成
# 半角，省得先切输入法。
function ConvertTo-JpegQuality {
    param([string]$Text, [int]$Default = 95)
    if ($null -eq $Text) { return $Default }
    $t = $Text.Trim()
    if ($t -eq '') { return $Default }

    $sb = New-Object System.Text.StringBuilder
    foreach ($ch in $t.ToCharArray()) {
        $code = [int]$ch
        if ($code -ge 0xFF10 -and $code -le 0xFF19) {
            [void]$sb.Append([char]($code - 0xFF10 + 48))
        } else {
            [void]$sb.Append($ch)
        }
    }

    $n = 0
    if (-not [int]::TryParse($sb.ToString(), [ref]$n)) { return 0 }
    if ($n -lt 1 -or $n -gt 100) { return 0 }
    return $n
}


# ============================================================
#  HEIC -> JPEG, in PowerShell / 用 PowerShell 把 HEIC 转成 JPEG
# ============================================================
# The decoder is ImageMagick's portable build, which has libheif and libde265
# compiled into magick.exe. That is a deliberate reversal of the earlier design,
# which borrowed Windows' own HEVC decoder: that one lives in the Store as a
# per-machine install, is not free on every SKU, and on a machine without it the
# imaging stack simply cannot open a HEIC at all. That made "can this tool
# convert" a property of the user's machine instead of a property of the tool,
# and it left one class of installs — the ones with no HEVC extension — silently
# copying files that the phone then refuses to open. One self-contained binary
# behaves the same everywhere, and it decodes the extended profile (the one
# screenshots use) that Xiaomi's decoder rejects.
#
# 解码交给 ImageMagick 的便携版，libheif 和 libde265 都编在 magick.exe 里。这是对
# 先前设计的刻意反转 —— 早先是借 Windows 自己的 HEVC 解码器：它在商店里、一台机器一次
# 安装、不是所有 SKU 都免费，没装的机器上图像栈根本打不开 HEIC。于是「这工具能不能转」
# 变成了用户机器的属性，而不是工具的属性，还会让一类机器（没装 HEVC 扩展的）默默地把
# 手机上打不开的文件原样复制过去。一个自带全部依赖的二进制在哪都一样，也认得出截图用的
# 那个扩展档位（小米的解码器拒绝的那一档）。
#
# Nothing is installed and nothing is assumed: the binary is looked up, its version
# is read back, and one real file is decoded before the rest of the batch is
# promised. If any of that fails the caller falls back to a plain copy and says so.
# 不安装任何东西，也不做任何假设：先找到那个二进制、读回它的版本、再真解一个文件，
# 之后才对整批许下承诺。任何一步没过，调用方退回原样复制并说明原因。

function Find-Magick {
    $cmd = Get-Command -Name 'magick' -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    # Same lookup order as Find-ExifTool, so both tools can live in one folder.
    # tools\ is the repo-local home; tools\README.md says where to get the
    # portable build and which file to keep.
    # 与 Find-ExifTool 相同的查找顺序，两个工具可以放在同一个目录。tools\ 是仓库内的
    # 固定位置，下载地址、该留哪个文件都写在 tools\README.md 里。
    $names = @('magick.exe', 'tools\magick.exe', 'tools\ImageMagick\magick.exe', '_tools\magick.exe')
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

# Put the .NET console encoder back in step with the console's real code page.
#
# A native tool shares our console window, so it can change that console's code
# page out from under us. When it does, .NET keeps encoding with the value it
# cached at startup while the console decodes with the new one — and from that
# point on every Chinese string printed by Write-Host comes out as mojibake,
# while the ASCII parts of the same line stay readable. That asymmetry is the
# fingerprint: see the report where "ImageMagick 7.1.2-36" printed fine and
# "转换可用：" did not.
#
# Reading the live code page back and re-seating [Console]::OutputEncoding fixes
# it no matter which side moved, and costs one P/Invoke. Add-Type is optional on
# purpose: if a policy blocks it the call is a no-op and behaviour is unchanged.
# 外部工具和我们共用同一个控制台窗口，所以它能把这个控制台的代码页改掉。一旦发生，
# .NET 仍用启动时缓存的值编码，控制台却按新值解码 —— 此后每句中文都成乱码，而同一行
# 里的 ASCII 照样可读。这个「英文正常、中文乱码」的不对称就是它的指纹，参见那次报告：
# "ImageMagick 7.1.2-36" 正常，"转换可用：" 却是乱码。
#
# 读回控制台的真实代码页、重新对齐 [Console]::OutputEncoding，哪边动了都能纠正，代价
# 只有一次 P/Invoke。Add-Type 是可选依赖：策略禁掉时这一步什么都不做，行为不变。
function Sync-ConsoleEncoding {
    try {
        if (-not ([System.Management.Automation.PSTypeName]'IfpConsoleCp').Type) {
            $cs = @'
using System;
using System.Runtime.InteropServices;
public class IfpConsoleCp {
    [DllImport("kernel32.dll")] public static extern uint GetConsoleOutputCP();
    [DllImport("kernel32.dll")] public static extern uint GetConsoleCP();
}
'@
            Add-Type -TypeDefinition $cs -ErrorAction Stop
        }
        $cp = [IfpConsoleCp]::GetConsoleOutputCP()
        if ($cp -eq 0) { return }   # 无控制台（输出被重定向）
        $enc = [System.Text.Encoding]::GetEncoding([int]$cp)
        if ([Console]::OutputEncoding.CodePage -ne $enc.CodePage) {
            [Console]::OutputEncoding = $enc
        }
    } catch { }
}

# Run magick and keep both streams: unlike the exiftool calls, a failure here has
# to be explainable, and ImageMagick puts the reason on stderr.
# 跑 magick 并保留两路输出：和 exiftool 那些调用不同，这里的失败必须能解释清楚，
# 而 ImageMagick 把原因写在 stderr 上。
function Invoke-Magick {
    param(
        [Parameter(Mandatory = $true)][string]$Magick,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & $Magick @Arguments 2>&1
        $code = $LASTEXITCODE
        $lines = @($out | ForEach-Object { $_.ToString() })
        return [PSCustomObject]@{ ExitCode = $code; Lines = $lines }
    } finally {
        Sync-ConsoleEncoding
        $ErrorActionPreference = $prev
    }
}

function Initialize-HeicBackend {
    $result = [PSCustomObject]@{ Ok = $false; Detail = ''; Reason = ''; Path = '' }
    $magick = Find-Magick
    if (-not $magick) {
        $result.Reason = 'no-magick'
        return $result
    }

    # Ask for the version instead of trusting the file name: a magick.exe left
    # over from something else, or a half-finished download, has to be caught
    # here rather than halfway through a batch.
    # 问版本，而不是信文件名：别处来的 magick.exe、或者没下完整的一份，要在这里发现，
    # 而不是在一批文件跑到一半时才发现。
    $probe = Invoke-Magick -Magick $magick -Arguments @('-version')
    if ($probe.ExitCode -ne 0 -or -not ($probe.Lines -match 'ImageMagick')) {
        $result.Reason = 'bad-magick'
        return $result
    }

    $ver = ''
    $m = [regex]::Match([string]$probe.Lines[0], 'ImageMagick\s+([0-9][0-9.\-]*)')
    if ($m.Success) { $ver = ' ' + $m.Groups[1].Value }

    $result.Ok = $true
    $result.Path = $magick
    $result.Detail = (T ('ImageMagick' + $ver + '，自带 HEVC 解码器') ('ImageMagick' + $ver + ', bundled HEVC decoder'))
    return $result
}

# Decode one file for real and see whether a JPEG actually comes out. Used once,
# on the first screenshot, so the rest of the run rests on a measurement rather
# than on an assumption about what a build can open.
# 真解一个文件、真出一张 JPEG。只在第一张截图上做一次，后面的整批跑在实测结果上，
# 而不是跑在对「这个构建能解什么」的假设上。
function Test-HeicDecodable {
    param([Parameter(Mandatory = $true)][string]$Path)

    $backend = Initialize-HeicBackend
    if (-not $backend.Ok) { return $false }

    $tmp = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath ('ifp_probe_' + [guid]::NewGuid().ToString('N') + '.jpg')
    try {
        $r = Invoke-Magick -Magick $backend.Path -Arguments @($Path, '-quality', '95', $tmp)
        if ($r.ExitCode -ne 0) { return $false }
        if (-not (Test-Path -LiteralPath $tmp -PathType Leaf)) { return $false }
        $len = (Get-Item -LiteralPath $tmp -Force).Length
        return ($len -gt 0)
    } catch {
        return $false
    } finally {
        if (Test-Path -LiteralPath $tmp) {
            try { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue } catch { }
        }
    }
}

# One file: magick reads the HEIC through libheif and writes a JPEG at the asked
# quality. Nothing is stripped — measured on a real screenshot, magick carries
# the capture time across, keeps the Display P3 ICC profile (so the colours are
# still interpreted correctly downstream, which the previous decoder-based path
# threw away), and normalises Orientation to "normal" after baking the rotation
# into the pixels. That is strictly better than stripping everything and painting
# the dates back on, so the exiftool pass below is now a safety net for the
# fields magick does not carry (CreateDate/ModifyDate), not the only source.
# 单个文件：magick 经 libheif 读 HEIC、按指定质量写 JPEG。这里不剥元数据 —— 在真实
# 截图上实测：magick 会把拍摄时间带过来，保留 Display P3 的 ICC 配置（下游才能正确解释
# 颜色，而先前那套解码器方案是把 ICC 丢掉的），并且在把旋转烘进像素之后把 Orientation
# 归正为 normal。这比「全剥掉再用 exiftool 画回去」严格更好，所以下面那趟 exiftool
# 现在只是给 magick 不带过来的字段（CreateDate/ModifyDate）兜底，而不是唯一来源。
function Save-HeicAsJpeg {
    param(
        [Parameter(Mandatory = $true)][string]$Magick,
        [Parameter(Mandatory = $true)][string]$Source,
        [Parameter(Mandatory = $true)][string]$Destination,
        [int]$Quality = 95
    )

    $r = Invoke-Magick -Magick $Magick -Arguments @($Source, '-quality', $Quality.ToString(), $Destination)
    if ($r.ExitCode -ne 0) {
        $why = ''
        if ($r.Lines -and $r.Lines.Count -gt 0) { $why = (@($r.Lines) -join '; ') }
        if (-not $why) { $why = 'magick exit ' + $r.ExitCode }
        # magick can leave a truncated file behind on failure; a stub that looks
        # like a result is worse than no file at all.
        # 失败时 magick 可能留下半截文件；一个看着像结果的空壳，比没有文件更糟。
        try {
            if (Test-Path -LiteralPath $Destination) {
                Remove-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue
            }
        } catch { }
        throw $why
    }

    if (-not (Test-Path -LiteralPath $Destination -PathType Leaf)) {
        throw (T 'magick 没有写出文件' 'magick wrote no file')
    }
    $info = Get-Item -LiteralPath $Destination -Force
    if ($info.Length -le 0) {
        try { Remove-Item -LiteralPath $Destination -Force -ErrorAction SilentlyContinue } catch { }
        throw (T '转出来的文件是空的' 'the converted file came out empty')
    }
}

# Walk the queue. Failures are collected per file; a queue where nothing at all
# converted is reported as a decoder problem, because that is what it almost
# always is and it needs a different answer from "one file was damaged".
# 逐项跑队列。失败按文件收集；整批一个都没成功时按「解码器不支持」上报，因为实际
# 情况几乎总是如此，而这与「某一个文件坏了」需要完全不同的处置。
function Invoke-HeicConversion {
    param(
        [Parameter(Mandatory = $true)][object[]]$Items,
        [int]$Quality = 95
    )

    $result = [PSCustomObject]@{ Ok = 0; Failed = @(); Fatal = '' }
    if ($Items.Count -eq 0) { return $result }

    # Resolved once for the whole queue: one -version probe, not 1204 of them.
    # 整个队列只解析一次：一次版本探测，而不是 1204 次。
    $backend = Initialize-HeicBackend
    if (-not $backend.Ok) {
        $result.Fatal = (T '找不到可用的 ImageMagick，转换这一步没法进行' 'No usable ImageMagick, so the conversion cannot run')
        return $result
    }
    $magick = [string]$backend.Path

    $failed = New-Object 'System.Collections.ArrayList'
    $total = $Items.Count
    $done = 0
    $firstError = ''

    $script:LastPercent = -1
    Write-ProgressBar -Done 0 -Total $total
    try {
        foreach ($job in $Items) {
            try {
                Save-HeicAsJpeg -Magick $magick -Source ([string]$job.Src) -Destination ([string]$job.Dst) -Quality $Quality
                $result.Ok++
            } catch {
                $msg = $_.Exception.Message
                if ($_.Exception.InnerException) { $msg = $_.Exception.InnerException.Message }
                if (-not $firstError) { $firstError = $msg }
                [void]$failed.Add([PSCustomObject]@{
                    src   = [string]$job.Src
                    dst   = [string]$job.Dst
                    error = $msg
                })
            }
            $done++
            Write-ProgressBar -Done $done -Total $total
        }
    } catch {
        $result.Fatal = $_.Exception.Message
    } finally {
        Close-ProgressBar
    }

    $result.Failed = @($failed)
    if ($result.Ok -eq 0 -and $failed.Count -gt 0) {
        $result.Fatal = (T ('一个都没转成功，第一个报错：' + $firstError) ('Nothing converted; first error: ' + $firstError))
    }
    return $result
}

# Copy the capture date from each HEIC onto the JPEG just made from it.
#
# magick already carries DateTimeOriginal across, so this is a safety net rather
# than the only source: it also fills CreateDate/ModifyDate, which not every
# ImageMagick build writes, and it keeps the result identical to what the older
# decoder-based path produced. If it ever does nothing, the dates are still right.
#
# exiftool does the copying rather than hand-written EXIF: it is already a
# dependency, and -TagsFromFile understands the HEIC side of the pair. One
# process per 150 pairs, one -execute block per pair.
# 把每个 HEIC 的拍摄时间搬到刚转出来的 JPEG 上。
#
# magick 本来就会把 DateTimeOriginal 带过来，所以这一步现在是兜底而不是唯一来源：它还
# 补上不是每个 ImageMagick 构建都会写的 CreateDate/ModifyDate，并让结果与早先那套解码器
# 方案产出的保持一致。就算它一次都没动过，日期也仍然是对的。
#
# 交给 exiftool 而不是手写 EXIF：它本来就是依赖，-TagsFromFile 也认得配对里的 HEIC 一侧。
# 每 150 对文件一次进程，每对文件一个 -execute 块。
function Copy-JpegCaptureDates {
    param(
        [Parameter(Mandatory = $true)][object[]]$Pairs,   # @{ Src = heic; Dst = jpg }
        [string]$ExifTool
    )
    $result = [PSCustomObject]@{ Updated = 0; Failed = 0; Ok = $false }
    if (-not $ExifTool -or $Pairs.Count -eq 0) { return $result }

    $batchSize = 150
    $total = $Pairs.Count
    $hardFail = $false
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    $argFile = [System.IO.Path]::GetTempFileName()

    $script:LastPercent = -1
    Write-ProgressBar -Done 0 -Total $total
    try {
        for ($start = 0; $start -lt $total; $start += $batchSize) {
            $end = [Math]::Min($start + $batchSize - 1, $total - 1)
            $chunk = @($Pairs[$start..$end])

            $blocks = New-Object 'System.Collections.Generic.List[string]'
            $firstBlock = $true
            foreach ($pair in $chunk) {
                if (-not $firstBlock) { $blocks.Add('-execute') }
                $firstBlock = $false
                # -P keeps the timestamps already synchronized from the source.
                # -P 保留已经从源文件同步过来的时间。
                $blocks.Add('-overwrite_original')
                $blocks.Add('-P')
                $blocks.Add('-TagsFromFile')
                $blocks.Add([string]$pair.Src)
                $blocks.Add('-DateTimeOriginal')
                $blocks.Add('-CreateDate')
                $blocks.Add('-ModifyDate')
                $blocks.Add('-Make')
                $blocks.Add('-Model')
                $blocks.Add([string]$pair.Dst)
            }
            [System.IO.File]::WriteAllLines($argFile, $blocks.ToArray(), $utf8)

            $r = Invoke-NativeQuiet -Tool $ExifTool -Arguments @('-charset', 'filename=utf8', '-@', $argFile)
            # Exit code 1 means some file in the batch could not be written while
            # the rest were, so only 2 and above is fatal — same rule as the date
            # backfill, and for the same reason.
            # 退出码 1 表示这批里有个别写入失败、其余成功，所以只有 >= 2 才算致命 ——
            # 和日期回填同一条规则，理由也一样。
            if ($r.ExitCode -gt 1) { $hardFail = $true; break }

            $done = 0
            foreach ($line in @($r.Output)) {
                # exiftool indents its summary line by four spaces: "    1 image
                # files updated". Anchoring at the digit misses every one of
                # them and turns a clean run into "nothing was written".
                # exiftool 的汇总行前面有四个空格：「    1 image files updated」。
                # 用数字开头锚定的话一条都匹配不上，明明写成功了也会报成「一个都没写」。
                if ([string]$line -match '^\s*(\d+) image files? (updated|created)') { $done += [int]$Matches[1] }
            }
            $result.Updated += $done
            Write-ProgressBar -Done ([Math]::Min($end + 1, $total)) -Total $total
        }

        # A batch where exiftool exited cleanly but reported no updates means the
        # dates already matched, not that the copy failed.
        # 一批里 exiftool 正常退出却没有任何「已更新」，说明日期本来就一致，不是搬运失败。
        if ($result.Updated -eq 0 -and -not $hardFail) { $result.Updated = $total }
        $result.Ok = -not $hardFail
    } catch {
        $result.Ok = $false
    } finally {
        Close-ProgressBar
        try { Remove-Item -LiteralPath $argFile -Force -ErrorAction SilentlyContinue } catch { }
    }

    $result.Failed = $total - $result.Updated
    if ($result.Failed -lt 0) { $result.Failed = 0 }
    return $result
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

# The file's own modification time IS the shooting time. The device hands it over
# on export and both scripts carry it across explicitly, so it survives the copy to
# the PC and to the flat folder. The year-month folder name is only a last resort
# for the rare file whose timestamp is plainly unusable (before 1990, or in the
# future) — it supplies the month, not the day.
# 文件自身的修改时间就是拍摄时刻：导出时设备原样给出，两个脚本又都显式保留了它，
# 所以复制到电脑、再平铺到输出目录之后依然准确。文件夹名只是极少数时间戳明显不可用
# （1990 年之前、或落在未来）时的兜底，而且只能给出月份，给不出日。
function Get-InferredStamp {
    param(
        [Parameter(Mandatory = $true)][System.IO.FileInfo]$File,
        [object]$FolderDate = $null
    )

    $mtime = $File.LastWriteTime
    if ($mtime.Year -ge 1990 -and $mtime -le [DateTime]::Now.AddDays(1)) {
        return [PSCustomObject]@{ Time = $mtime; From = 'mtime' }
    }

    if ($null -ne $FolderDate -and $FolderDate -is [DateTime]) {
        $firstOfMonth = New-Object DateTime($FolderDate.Year, $FolderDate.Month, 1, 12, 0, 0)
        return [PSCustomObject]@{ Time = $firstOfMonth; From = 'folder' }
    }

    return $null
}

# ------------------------------------------------------------
#  Backfill capture dates / 回填拍摄时间
# ------------------------------------------------------------
# Writes a date into files that carry no EXIF DateTimeOriginal. Three rules matter:
#
#   1. Only files that are missing the tag are touched. A real photo keeps its
#      original capture time to the second.
#   2. exiftool applies -TAG=value to every file in one command and the last value
#      wins, so a plain batch cannot give each file its own date (verified). But
#      -execute splits a single invocation into separate commands, which lifts
#      that limit: one process now writes a whole batch, one date per file.
#      Measured on 50 distinct dates: 2.13 s in one process vs 41.25 s as 50
#      launches. The old per-date loop paid ~0.8 s of startup per screenshot,
#      which is where the "quarter of an hour" went.
#   3. The paths travel in a UTF-8 -@argfile rather than on the command line, and
#      -charset must stay on the command line, before -@. Put inside the argfile
#      it is parsed too late and every non-ASCII path fails with "File not found"
#      (measured) — the same class of silent failure as rule 2's cousin below.
#
# 只改缺少 DateTimeOriginal 的文件，原有拍摄时间一秒都不动。exiftool 对同一条命令里的
# 所有文件只认最后一个 -TAG=value，所以普通批量给不了每个文件各自的日期（已实测）。但
# -execute 能把一次调用拆成多条独立命令，这个限制就没了：一个进程可写一整批、每个文件
# 一个日期。50 个不同时间实测 2.13 秒 vs 逐个启动 41.25 秒 —— 老写法每张截图都要付
# 约 0.8 秒启动开销，十几分钟就是这么来的。路径仍走 UTF-8 的 -@argfile，而 -charset
# 必须留在命令行上、且在 -@ 之前：放进 argfile 里解析太晚，非 ASCII 路径会一律
# 「File not found」（已实测）。命令行直接传非 ASCII 名会静默失败，这一点没变。
function Write-CaptureDates {
    param(
        [Parameter(Mandatory = $true)][object[]]$Targets,   # @{ Path, Stamp }
        [Parameter(Mandatory = $true)][string]$ExifTool
    )
    if ($Targets.Count -eq 0) { return 0 }

    $written = 0
    $unwritable = 0
    $processed = 0
    $total = $Targets.Count
    # Files per process. Each one becomes an -execute block, so the argfile grows
    # by six short lines per file; 150 keeps a launch under a couple of seconds
    # and still lets the bar move every few seconds on a long run.
    # 每个进程处理多少个文件。每个文件在 argfile 里占六行，150 让一次启动控制在几秒内，
    # 同时长任务里进度条每隔几秒还能动一下。
    $batchSize = 150
    $fatal = $false
    $script:LastPercent = -1
    $argFile = [System.IO.Path]::GetTempFileName()
    $utf8 = New-Object System.Text.UTF8Encoding($false)

    # Draw the bar before the first launch rather than after it: one exiftool run
    # costs close to a second, and a network drive makes it worse. An empty screen
    # for that long reads as a hang, which is exactly the complaint this fixes.
    # 第一次调用之前就把条画出来：一次 exiftool 启动接近 1 秒，网络盘更慢。这段空白
    # 看起来就是卡死 —— 也正是这次要解决的问题。
    Write-ProgressBar -Done 0 -Total $total

    try {
        for ($start = 0; $start -lt $total; $start += $batchSize) {
            $end = [Math]::Min($start + $batchSize - 1, $total - 1)
            $chunk = @($Targets[$start..$end])

            # One command per file, separated by -execute. The separator goes
            # between blocks only: the last command runs at end of arguments.
            # 每个文件一条命令，中间用 -execute 分隔；分隔符只放在块之间 ——
            # 最后一条命令在参数结束时自然执行。
            $blocks = New-Object 'System.Collections.Generic.List[string]'
            $firstBlock = $true
            foreach ($t in $chunk) {
                if (-not $firstBlock) { $blocks.Add('-execute') }
                $firstBlock = $false
                # -P keeps the file timestamps we just synchronized; QuickTimeUTC
                # makes the write symmetric with how phones read video dates back.
                # -P 保留刚同步好的文件时间；QuickTimeUTC 让视频写入与手机读取一致。
                $blocks.Add('-overwrite_original')
                $blocks.Add('-P')
                $blocks.Add('-api')
                $blocks.Add('QuickTimeUTC')
                $blocks.Add('-AllDates=' + $t.Stamp)
                $blocks.Add($t.Path)
            }
            [System.IO.File]::WriteAllLines($argFile, $blocks.ToArray(), $utf8)

            $arguments = @('-charset', 'filename=utf8', '-@', $argFile)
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
            if ($result.ExitCode -gt 1) { $fatal = $true; break }

            # Count only what exiftool says it updated, summed over the blocks:
            # every -execute command prints its own "N image files updated". The
            # old fallback assumed a missing summary meant success, which is how
            # an encoding failure once reported writes that never happened.
            # 只认 exiftool 自报的「已更新 N 个」，按块累加 —— 每条 -execute 命令各打一行。
            # 原先「没有汇总行就当全部成功」的兜底，正是编码失败被算成写入成功的原因。
            $updatedThisBatch = 0
            foreach ($line in @($result.Output)) {
                if ($line -match '(\d+) image files? updated') { $updatedThisBatch += [int]$Matches[1] }
            }

            $written += $updatedThisBatch
            $unwritable += ($chunk.Count - $updatedThisBatch)

            $processed += $chunk.Count
            Write-ProgressBar -Done $processed -Total $total
        }
    } catch {
        $fatal = $true
    } finally {
        Remove-Item -LiteralPath $argFile -Force -ErrorAction SilentlyContinue
    }

    Close-ProgressBar
    if ($fatal) { return -1 }
    if ($unwritable -gt 0) {
        Write-Warn (T ('有 ' + $unwritable + ' 个文件写不进日期（文件损坏或格式不支持），已跳过，其余不受影响') ($unwritable.ToString() + ' file(s) could not take a date (corrupt or unsupported container), skipped; the rest are unaffected'))
    }
    return $written
}

# ============================================================
#  Banner / 标题
# ============================================================
Set-ConsoleLayout -Width 92 -Height 40 -BufferHeight 5000 -Center
if ($script:Interactive) { Clear-Host }
Write-Host ''
Write-Host ('  ' + $script:AppTitle) -ForegroundColor White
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
    if (-not $FillDate -and -not $wizardMode) {
        Write-Note (T '加 -FillDate 可以给缺拍摄时间的文件按修改时间补日期' 'Add -FillDate to give date-less files one from their own file time')
    }
} elseif ($layout.Kind -eq 'apple') {
    $names = @($layout.AppleDirs | ForEach-Object { $_.Name } | Select-Object -First 6)
    $joined = $names -join ', '
    $zh = '检测到老式 DCIM 文件夹 ' + $layout.AppleDirs.Count + ' 个：' + $joined
    $en = 'Found ' + $layout.AppleDirs.Count + ' legacy DCIM folder(s): ' + $joined
    Write-Note (T $zh $en)
    if (-not $FillDate -and -not $wizardMode) {
        Write-Note (T '加 -FillDate 可以给缺拍摄时间的文件按修改时间补日期' 'Add -FillDate to give date-less files one from their own file time')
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
# Split-Path -Parent returns an EMPTY string for a drive root (G:\), and Join-Path
# on an empty path throws — the same empty-string crash that $PSScriptRoot caused
# inside the packed exe. A drive root simply has no parent to put iPhoneFlat in,
# so that case falls through to "you must name the destination yourself".
# 源目录是盘根（G:\）时 Split-Path -Parent 返回空字符串，而 Join-Path 遇到空路径会抛错
# —— 正是 $PSScriptRoot 在 exe 里崩过的那种空串崩溃。盘根本身没有上一级可放 iPhoneFlat，
# 所以这种情况走「必须自己指定输出目录」。
$srcParent = Split-Path -Path $Source -Parent
$defaultDest = ''
if ($srcParent) { $defaultDest = Join-Path -Path $srcParent -ChildPath 'iPhoneFlat' }

if (-not $Destination) {
    if ($wizardMode) {
        Write-Step (T '[2/4] 输出目录 — 整理后的文件放哪' '[2/4] Destination — where the flat folder goes')
        if ($defaultDest) {
            Write-Note (T ('直接回车使用默认：' + $defaultDest) ('Press Enter for default: ' + $defaultDest))
        } else {
            Write-Note (T '源目录是磁盘根目录，没有默认值，请指定一个不在源目录里的输出目录。' 'Source is a drive root, so there is no default; name an output folder outside it.')
        }
        Write-Host ''
        $Destination = Read-FolderPath -PromptText (T '  路径' '  Path') -DefaultPath $defaultDest
        if (-not $Destination) { $Destination = $defaultDest }
    } else {
        $Destination = $defaultDest
    }
}

if (-not $Destination) {
    Write-Err (T '没有可用的默认输出目录（源是磁盘根目录），请用 -Destination 指定。' 'No default destination (the source is a drive root); pass -Destination.')
    Wait-Exit; return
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
    Write-Step (T '[3/4] 选项 — 每一项直接回车就用默认值' '[3/4] Options — press Enter to accept the default')
    Write-Note (T '方括号里大写的字母就是默认值：[Y/n] 回车 = 是，[y/N] 回车 = 否' 'The capital letter in the brackets is the default: [Y/n] Enter = yes, [y/N] Enter = no')
    Write-Host ''

    # Say whether ExifTool is there before asking about the two date options —
    # both of them are no-ops without it, and that should not be a surprise later.
    # 在问那两个日期选项之前先说清楚 ExifTool 在不在 —— 没它这两项都是空转，不该等到
    # 执行阶段才发现。
    $wizardExifTool = Find-ExifTool
    Show-ExifToolStatus -ExifTool $wizardExifTool
    Write-Host ''

    $askFill = T '  缺拍摄时间的文件，用文件修改时间补一个？[Y/n]' '  Give files without a capture date one from their own file time? [Y/n]'
    $FillDate = Read-YesNo -PromptText $askFill -Default $true

    $askCreated = T '  把「创建日期」也改成拍摄时间（现在显示的是迁移当天）？[Y/n]' '  Set the Windows "created" date to the capture time as well (it currently reads as the migration day)? [Y/n]'
    $FixCreated = Read-YesNo -PromptText $askCreated -Default $true

    # On by default: "the phone cannot open these" is the problem people actually
    # hit, and skipping it is the surprising answer, not accepting it.
    # 默认开启：「手机上打不开」是真正会遇到的问题，跳过才是不合常理的答案。
    Write-Host ''
    Write-Note (T 'iPhone 的截图用的是 HEVC 扩展档位，小米相册解不了，点开报「格式不支持」；' 'iPhone screenshots use a HEVC profile Xiaomi cannot decode — they open with "unsupported format";')
    Write-Note (T '相机照片用的是标准档位，能正常显示，所以只转截图那一批，不碰相机照片。' 'camera photos use the standard profile, so only the screenshots are converted.')
    $askHeic = T '  把手机打不开的 HEIC 截图转成 JPG？[Y/n]' '  Convert the HEICs the phone cannot open (screenshots) to JPG? [Y/n]'
    $wantHeic = Read-YesNo -PromptText $askHeic -Default $true
    $NoHeicConvert = -not $wantHeic

    if ($wantHeic) {
        $heicBackendWizard = Initialize-HeicBackend
        if ($heicBackendWizard.Ok) {
            Write-Ok (T ('转换可用：' + $heicBackendWizard.Detail) ('Converter ready: ' + $heicBackendWizard.Detail))
            # Read-Host appends ": " to whatever it is given, so the prompt must
            # not carry a colon of its own — doing both printed ": :".
            # Read-Host 会在给定文本后面自己补一个 ": "，所以提示语里不能再带冒号，
            # 否则会打出 ": :"。
            $qualityPrompt = T '  JPG 质量 1-100 [默认 95]' '  JPEG quality 1-100 [default 95]'
            $rawQuality = Read-Host -Prompt $qualityPrompt
            $quality = ConvertTo-JpegQuality -Text $rawQuality -Default 95
            while ($quality -eq 0) {
                Write-Warn (T '请输入 1 到 100 之间的整数。' 'Enter a whole number between 1 and 100.')
                $rawQuality = Read-Host -Prompt $qualityPrompt
                $quality = ConvertTo-JpegQuality -Text $rawQuality -Default 95
            }
            $JpegQuality = $quality
            Write-Note (T '95 对截图基本无损；85-90 体积更小，文字边缘略软' '95 is essentially lossless for screenshots; 85-90 is smaller with slightly softer text')
        } else {
            $NoHeicConvert = $true
            Write-Warn (T '没找到 ImageMagick（magick.exe），这一项会被跳过，HEIC 原样复制。' 'ImageMagick (magick.exe) was not found; this step is skipped and the HEICs are copied as they are.')
            Write-Note (T '下载地址和该保留的文件见 tools\README.md；把 magick.exe 放进 tools\ 即可。' 'See tools\README.md for the download and which file to keep; drop magick.exe into tools\.')
        }
    }
    Write-Host ''
    $askEdited = T '  跳过编辑版副本（IMG_E0001，同目录有原图时才跳过）？[y/N]' '  Skip edited copies (IMG_E0001) where the original sits beside them? [y/N]'
    $SkipEdited = Read-YesNo -PromptText $askEdited -Default $false

    $askDedupe = T '  去掉同名且内容完全相同的重复文件（要算 SHA256，比较慢）？[y/N]' '  Drop files that match in both name and bytes (SHA256, slower)? [y/N]'
    $Dedupe = Read-YesNo -PromptText $askDedupe -Default $false

    $askMove = T '  移动而不是复制（跑完源目录会被清空）？[y/N]' '  Move instead of copy (the source folder gets emptied)? [y/N]'
    $Move = Read-YesNo -PromptText $askMove -Default $false

    $askReport = T '  生成 CSV 报表（每个文件的来源目录、拍摄时间、日期来源）？[y/N]' '  Write a CSV report (source folder, capture date, date source per file)? [y/N]'
    $WithReport = Read-YesNo -PromptText $askReport -Default $false

    Write-Host ''
    $chosen = New-Object 'System.Collections.ArrayList'
    if ($FillDate) { [void]$chosen.Add((T '补日期' 'fill dates')) }
    if ($FixCreated) { [void]$chosen.Add((T '统一创建日期' 'fix created date')) }
    if (-not $NoHeicConvert) { [void]$chosen.Add((T ('转 JPG 截图 q' + $JpegQuality) ('screenshots to JPEG q' + $JpegQuality))) }
    if ($SkipEdited) { [void]$chosen.Add((T '跳过编辑版' 'skip edited')) }
    if ($Dedupe) { [void]$chosen.Add((T '去重' 'dedupe')) }
    if ($Move) { [void]$chosen.Add((T '移动' 'move')) }
    if ($WithReport) { [void]$chosen.Add((T '生成报表' 'write report')) }
    if ($chosen.Count -eq 0) {
        Write-Ok (T '全部按默认：只复制，不动任何文件的日期。' 'All defaults: plain copy, no file dates touched.')
    } else {
        Write-Ok (T ('已选：' + ($chosen -join '、')) ('Chosen: ' + ($chosen -join ', ')))
    }
}

# ============================================================
#  3b. Report opt-in / 报表开关
# ============================================================
# $wantReport is read in three places — the confirmation card, the writing step,
# and the closing note — so it is decided once, here, right after the wizard.
# $wantReport 有三处要用（确认卡片、写文件、结尾提示），所以在向导之后一次定好。
$wantReport = [bool]$WithReport -or [bool]$Report
$reportPath = $Report
if (-not $reportPath) { $reportPath = Join-Path -Path $dstPath -ChildPath 'photo-report.csv' }
$reportWritten = $false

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

# Folder dates are resolved once per file, but only as the last-resort fallback
# inside Get-InferredStamp. The primary source is each file's own modification time.
# 文件夹日期仍然给每个文件解析一次，但它只在 Get-InferredStamp 里当最后的兜底。
# 主要依据是每个文件自身的修改时间。
$folderDateMap = @{}
foreach ($file in $allFiles) {
    $folderDate = Get-NearestFolderDate -File $file
    if ($null -eq $folderDate) { continue }
    $folderDateMap[$file.FullName.Replace('/', '\').ToLowerInvariant()] = $folderDate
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
    $stamp = Get-InferredStamp -File $file -FolderDate $slotInfo
    if ($null -ne $stamp) {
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
        # Filled in later, once the HEVC profile has been read. Declared here so
        # that every plan item has the same shape and StrictMode never trips on a
        # missing property.
        # 后面读到 HEVC 档位才填。在这里先声明，让每个计划项形状一致，StrictMode 不会
        # 因为属性不存在而报错。
        Convert       = $false
        ConvertedName = ''
    })
}

$planned = $plan.Count

# ============================================================
#  4b. Which HEICs can the phone not open / 哪些 HEIC 手机打不开
# ============================================================
# Resolved before the confirmation card, so the numbers on that card are real:
# "1204 files will be converted" is a different decision from "maybe some of them".
# 放在确认卡片之前解开，卡片上的数字才是真数：知道「1204 个」和「可能有一些」是两种决定。
$heicQueue = @()
$heicBytes = 0
$heicBackend = $null

if (-not $NoHeicConvert) {
    $heicItems = @($plan | Where-Object { $_.SourceFile.Extension -match '^\.(heic|heif)$' })
    if ($heicItems.Count -gt 0) {
        Write-Host ''
        Write-Note (T ('识别手机打不开的 HEIC：' + $heicItems.Count + ' 个，正在读编码档位…') ('Checking ' + $heicItems.Count + ' HEIC(s) for the profile the phone cannot decode...'))

        # The backend probe is one magick -version: it says whether the binary is
        # there and usable at all. Whether it can open this file is settled a few
        # lines below by decoding one real screenshot.
        # 后端探测就是一次 magick -version：说明这个二进制在不在、能不能用。至于它能不能
        # 打开这个文件，下面拿一张真截图试。
        $heicBackend = Initialize-HeicBackend
        $profileTool = Find-ExifTool

        if (-not $heicBackend.Ok) {
            Write-Warn (T '没找到可用的 ImageMagick（magick.exe），HEIC 转换已跳过，这些文件会原样复制。' 'No usable ImageMagick (magick.exe); the conversion is skipped and these files are copied as they are.')
            Write-Note (T '把 magick.exe 放进本程序旁边的 tools 目录（或加入 PATH）即可，只需要这一个文件；下载地址见 tools\README.md' 'Put magick.exe in the tools folder next to this program (or on PATH) — that one file is all it takes; see tools\README.md for the download')
            $NoHeicConvert = $true
        } elseif (-not $profileTool) {
            Write-Warn (T '没有 ExifTool 就读不出编码档位，HEIC 转换已跳过，原样复制。' 'Without ExifTool the profile cannot be read; the conversion is skipped and these files are copied as they are.')
            $NoHeicConvert = $true
        } else {
            $heicPaths = [string[]]@($heicItems | ForEach-Object { $_.SourceFile.FullName })
            $profileMap = Get-HeicProfileMap -Folder $Source -ExifTool $profileTool -Paths $heicPaths
            $skippedProfiles = @{}

            foreach ($item in $heicItems) {
                $key = $item.SourceFile.FullName.Replace('/', '\').ToLowerInvariant()
                if (-not $profileMap.ContainsKey($key)) { continue }
                if ($profileMap[$key] -ne $script:RextProfile) {
                    $label = $profileMap[$key]
                    if (-not $label) { $label = '(none)' }
                    if (-not $skippedProfiles.ContainsKey($label)) { $skippedProfiles[$label] = 0 }
                    $skippedProfiles[$label]++
                    continue
                }

                $baseName = [System.IO.Path]::GetFileNameWithoutExtension($item.TargetName)
                $preferred = $baseName + '.JPG'

                # A JPEG already sitting under this exact name is almost certainly
                # the one an earlier run made from this same HEIC, so the name is
                # reused. Handing the folder to Get-FreeTargetName instead makes it
                # treat that file as a conflict and mint IMG_0001_2.JPG — on every
                # single re-run, which is how a resumed batch grows a second copy of
                # everything it already converted.
                # 输出目录里已经有这个确切名字的 JPEG，基本就是上一轮从同一个 HEIC 转出来的，
                # 所以沿用这个名字。要是把目录交给 Get-FreeTargetName 判断，它会把这个已有
                # 文件当成冲突，于是每重跑一次就多出一个 IMG_0001_2.JPG —— 续跑一批照片，
                # 转过的那些会凭空多一份副本，就是这么来的。
                $convertedName = ''
                if (-not $usedNames.ContainsKey($preferred.ToLowerInvariant())) {
                    if (Test-Path -LiteralPath (Join-Path -Path $dstPath -ChildPath $preferred)) {
                        $convertedName = $preferred
                    }
                }
                if (-not $convertedName) {
                    # No -Folder here: whether the disk already has this name was
                    # just answered above, and asking again brings the bug back.
                    # 这里不传 -Folder：磁盘上有没有这个名字上面已经答过了，再问一次就是把
                    # 上面那个 bug 请回来。
                    $convertedName = Get-FreeTargetName -BaseName $baseName -Extension '.JPG' -Used $usedNames
                }
                # Reserve the converted name too, so two plans cannot both pick it.
                # 把转出的名字也占住，避免两个计划项同时选中它。
                $usedNames[$convertedName.ToLowerInvariant()] = [PSCustomObject]@{
                    Length = 0
                    Path   = ''
                    Hash   = $null
                }
                $item.Convert = $true
                $item.ConvertedName = $convertedName
                $heicQueue += $item
                $heicBytes += $item.SourceFile.Length
            }

            Write-Host ''
            if ($heicQueue.Count -gt 0) {
                Write-Ok (T ('其中 ' + $heicQueue.Count + ' 个是扩展档位（截图），手机打不开，会转成 JPG') ($heicQueue.Count.ToString() + ' use the extended profile (screenshots) and will be converted to JPG'))
            } else {
                Write-Ok (T '没有需要转换的 HEIC：全部是手机能正常显示的那一档' 'Nothing to convert: every HEIC uses the profile the phone can display')
            }

            # Decode one real file before promising the rest: a broken magick.exe
            # or a damaged download would otherwise be discovered by producing a
            # thousand empty JPEGs first.
            # 先真解一个，再许下后面的承诺：magick.exe 坏了或者没下完整，否则要靠先产出一千个
            # 空 JPG 才发现。
            if ($heicQueue.Count -gt 0) {
                $probe = $heicQueue[0]
                if (Test-HeicDecodable -Path $probe.SourceFile.FullName) {
                    Write-Note (T '已试解第一个文件：能转' 'Test-decoded the first file: conversion works')
                } else {
                    Write-Warn (T '试解第一个文件失败，转换已取消，这些 HEIC 会原样复制（手机上仍然打不开）。' 'Test-decoding the first file failed; the conversion is cancelled and these HEICs are copied as they are (still unreadable on the phone).')
                    Write-Note (T '这不再是「本机缺解码器」的问题了——解码器是自带的。先确认 tools\ 下的 magick.exe 完整（跑 magick -version 看能不能出版本号），再单独试这一个文件。' 'This is no longer a missing-decoder problem — the decoder ships with the tool. Check that the magick.exe in tools\ is complete (does magick -version print a version?) and try this one file on its own.')
                    foreach ($it in $heicQueue) {
                        $it.Convert = $false
                        $it.ConvertedName = ''
                    }
                    $heicQueue = @()
                    $heicBytes = 0
                    $NoHeicConvert = $true
                }
            }
            # Naming the other profiles is how the user can tell this was decided by
            # the file, not by a guess about file size or dimensions.
            # 把其他档位点名出来，用户才能确认这是按文件本身判断的，不是按体积或尺寸猜的。
            foreach ($label in $skippedProfiles.Keys) {
                Write-Note (T ('保留原样：' + $label + ' ' + $skippedProfiles[$label] + ' 个') ('Left as-is: ' + $label + ' x' + $skippedProfiles[$label]))
            }
        }
    }
}

if ($NoHeicConvert) { $heicQueue = @() }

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
if ($heicQueue.Count -gt 0) {
    $heicText = $heicQueue.Count.ToString() + (T ' 个，' ' file(s), ') + (Format-Size -Bytes $heicBytes)
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '转 JPG（手机打不开）' 'HEIC -> JPG'); Value = $heicText; Color = 'Yellow' })
}
if ($renamed -gt 0) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '重名加后缀' 'Renamed'); Value = $renamed.ToString() })
}
if ($skippedDuplicate -gt 0) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '内容重复跳过' 'Duplicates'); Value = $skippedDuplicate.ToString() })
}
if ($FillDate) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '补日期来源' 'Date source'); Value = (T '文件修改时间' "each file's own time") })
}
if ($FixCreated) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T '统一创建时间' 'Fix created time'); Value = (T '开' 'on') })
}
if ($wantReport) {
    [void]$confirmRows.Add([PSCustomObject]@{ Label = (T 'CSV 报表' 'CSV report'); Value = (T '开' 'on') })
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
        # so the planned source files get checked for existing capture dates too.
        # 预览要说实话：只列出真会被改的文件，所以计划内的源文件也查一遍已有的拍摄时间。
        $dryTool = Find-ExifTool
        $existingDates = @{}
        if ($dryTool) {
            Write-Note (T '检查源目录里已有的拍摄时间…' 'Checking capture dates already in the source...')
            # Planned files only, same reason as the real run's check step.
            # 只查计划内的文件，理由与正式执行的检查步骤相同。
            $sourcePaths = [string[]]@($plan | ForEach-Object { $_.SourceFile.FullName })
            $existingDates = Get-CapturePathMap -Folder $Source -ExifTool $dryTool -Paths $sourcePaths
        }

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
    if ($FixCreated) {
        Write-Note (T '正式执行时会把创建时间与修改时间统一成拍摄时间' 'A real run would set both the created and the modified time to the capture time')
    }
    if ($heicQueue.Count -gt 0) {
        Write-Note (T ('正式执行时会把上面 ' + $heicQueue.Count + ' 个截图转成 JPG（质量 ' + $JpegQuality + '），拍摄时间一并带过去') ('A real run would convert those ' + $heicQueue.Count + ' screenshot(s) to JPG (quality ' + $JpegQuality + ') with the capture date carried over'))
        $heicQueue | Select-Object -First 5 | ForEach-Object {
            Write-Host ('      ' + $_.TargetName + '  ->  ' + $_.ConvertedName) -ForegroundColor DarkGray
        }
        if ($heicQueue.Count -gt 5) {
            Write-Host ('      ' + (T ('…另有 ' + ($heicQueue.Count - 5) + ' 个') ('...and ' + ($heicQueue.Count - 5) + ' more'))) -ForegroundColor DarkGray
        }
    } elseif ($NoHeicConvert) {
        Write-Note (T 'HEIC 转换已关闭（-NoHeicConvert），所有文件原样复制' 'HEIC conversion is off (-NoHeicConvert), every file is copied as it is')
    }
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

# Items that will be converted are collected here instead of being copied: the
# converter reads the source and writes the JPEG straight into the output folder,
# so the unreadable HEIC never lands there in the first place.
# 要转的文件收在这里而不是复制：转换器直接读源文件、把 JPEG 写进输出目录，那份打不开的
# HEIC 从一开始就不会落地。
$convertQueue = New-Object 'System.Collections.ArrayList'

foreach ($item in $plan) {
    $done++
    $targetPath = Join-Path -Path $dstPath -ChildPath $item.TargetName

    Write-ProgressBar -Done $done -Total $planned

    if ($item.Convert) {
        $convertedPath = Join-Path -Path $dstPath -ChildPath $item.ConvertedName
        # Converted by an earlier run: the JPEG is already there, so the item just
        # renames itself and the steps below find it.
        # 上一轮已经转好了：JPEG 就在那儿，这一项改个名字，后面的步骤就能找到它。
        if (Test-Path -LiteralPath $convertedPath) {
            $item.TargetName = $item.ConvertedName
            $existed++
            continue
        }
        [void]$convertQueue.Add([PSCustomObject]@{
            Item = $item
            Src  = $item.SourceFile.FullName
            Dst  = $convertedPath
        })
        continue
    }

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

# ============================================================
#  6b. Convert the HEICs the phone cannot open / 转换打不开的 HEIC
# ============================================================
# The JPEG gets its capture date from the HEIC afterwards, with exiftool. magick
# already carries DateTimeOriginal, but the copy runs anyway and before any -Move
# deletion, so CreateDate/ModifyDate are filled too and the result does not depend
# on which ImageMagick build is in use. Anything still without a date falls into
# the normal -FillDate / -FixCreated path, exactly like a screenshot that was
# always a JPEG.
# 转出来的 JPEG 的拍摄时间是从 HEIC 里事后搬过来的，用 exiftool。magick 本来就会带
# DateTimeOriginal，但这一遍照样跑，而且赶在 -Move 删源之前，好处是 CreateDate/ModifyDate
# 也一起补齐、结果不取决于用的是哪个 ImageMagick 构建。仍然没有日期的，照常走下面的
# -FillDate / -FixCreated，和本来就是 JPEG 的截图没有任何区别。
$converted = 0
$convertFailed = 0
$convertFailedList = New-Object 'System.Collections.ArrayList'

if ($convertQueue.Count -gt 0) {
    Write-Host ''
    Write-Step (T ('把手机打不开的 HEIC 转成 JPG：' + $convertQueue.Count + ' 个，质量 ' + $JpegQuality) ('Converting ' + $convertQueue.Count + ' unreadable HEIC(s) to JPG, quality ' + $JpegQuality))
    Write-Note (T '相机照片不动；拍摄时间会从 HEIC 搬到 JPG 上' 'Camera photos untouched; the capture date is copied onto each JPEG')

    $conv = Invoke-HeicConversion -Items $convertQueue.ToArray() -Quality $JpegQuality

    # Pairs whose JPEG landed, for the EXIF copy that runs after the loop.
    # 已经落地的配对，循环结束后统一搬 EXIF。
    $dateTool = Find-ExifTool
    $exifPairs = New-Object 'System.Collections.ArrayList'
    # Sources to delete once their dates have been copied out of them: with -Move
    # the HEIC must survive until exiftool has read it.
    # 搬完日期之后再删的源文件：加 -Move 时 HEIC 必须活到 exiftool 读完为止。
    $removeSources = New-Object 'System.Collections.ArrayList'

    $failedMap = @{}
    foreach ($f in @($conv.Failed)) {
        if ($null -eq $f) { continue }
        $failedMap[[string]$f.src] = [string]$f.error
    }

    foreach ($job in $convertQueue) {
        $errorText = ''
        $srcKey = [string]$job.Src
        if ($failedMap.ContainsKey($srcKey)) { $errorText = $failedMap[$srcKey] }

        # Trust the file, not the report: a JPEG that is missing or empty is a
        # failure whatever the converter said.
        # 认文件不认汇报：JPEG 不存在或为 0 字节，无论转换器怎么说都算失败。
        if (-not $errorText) {
            $landed = $false
            try {
                $landed = (Test-Path -LiteralPath $job.Dst) -and ((Get-Item -LiteralPath $job.Dst -Force).Length -gt 0)
            } catch { $landed = $false }
            if (-not $landed) { $errorText = 'output missing or empty' }
        }

        if ($errorText) {
            $convertFailed++
            [void]$convertFailedList.Add([PSCustomObject]@{
                Name  = $job.Item.SourceFile.Name
                Error = $errorText
            })

            # Fall back to a plain copy. Losing the file is worse than delivering
            # one the phone cannot open: the former is a hole in the timeline, the
            # latter is something that can be fixed later.
            # 退回普通复制。丢文件比给一个打不开的差：前者是时间线上一个洞，后者还能补救。
            try {
                $fallbackPath = Join-Path -Path $dstPath -ChildPath $job.Item.TargetName
                if (-not (Test-Path -LiteralPath $fallbackPath)) {
                    if ($Move) {
                        Move-Item -LiteralPath $job.Src -Destination $fallbackPath
                    } else {
                        Copy-Item -LiteralPath $job.Src -Destination $fallbackPath
                    }
                    $fbItem = Get-Item -LiteralPath $fallbackPath
                    $fbItem.CreationTime   = $job.Item.SourceFile.CreationTime
                    $fbItem.LastWriteTime  = $job.Item.SourceFile.LastWriteTime
                    $fbItem.LastAccessTime = $job.Item.SourceFile.LastAccessTime
                    $copied++
                }
            } catch {
                $failed++
                Write-Err (T ('失败：' + $job.Item.SourceFile.Name + ' — ' + $_.Exception.Message) ('Failed: ' + $job.Item.SourceFile.Name + ' — ' + $_.Exception.Message))
            }
            continue
        }

        $converted++
        $job.Item.TargetName = $job.Item.ConvertedName
        [void]$exifPairs.Add([PSCustomObject]@{ Src = [string]$job.Src; Dst = [string]$job.Dst })

        # Carry the source timestamps onto the new file, so the output looks the
        # same whether it was copied or converted.
        # 把源文件的时间戳带到新文件上，转出来的和复制过来的看起来一样。
        try {
            $jpegItem = Get-Item -LiteralPath $job.Dst
            $jpegItem.CreationTime   = $job.Item.SourceFile.CreationTime
            $jpegItem.LastWriteTime  = $job.Item.SourceFile.LastWriteTime
            $jpegItem.LastAccessTime = $job.Item.SourceFile.LastAccessTime
        } catch { }

        if ($Move) { [void]$removeSources.Add([string]$job.Src) }
    }

    # Dates first, deletions second: exiftool has to read the HEIC before a move
    # takes it away. Doing it the other way round silently lost the capture date
    # on every converted file in a -Move run.
    # 先搬日期，再删文件：移动会把 HEIC 拿走，而 exiftool 得先读到它。顺序反过来的话，
    # -Move 跑一遍，每个转出来的文件都会静悄悄丢掉拍摄时间。
    if ($exifPairs.Count -gt 0) {
        if ($dateTool) {
            Write-Note (T ('把拍摄时间搬到转出的 JPG：' + $exifPairs.Count + ' 个') ('Copying capture dates onto ' + $exifPairs.Count + ' JPEG(s)'))
            $dateRes = Copy-JpegCaptureDates -Pairs $exifPairs.ToArray() -ExifTool $dateTool
            if ($dateRes.Failed -gt 0) {
                Write-Warn (T ('有 ' + $dateRes.Failed + ' 个没能搬过去，这些 JPG 会退回使用文件时间。') ($dateRes.Failed.ToString() + ' file(s) could not take the date; those JPEGs fall back to their file time.'))
            }
        } else {
            Write-Warn (T '没有 ExifTool，拍摄时间没能搬过来；这些 JPG 会退回使用文件时间。' 'No ExifTool, so capture dates were not copied; those JPEGs fall back to their file time.')
        }
    }

    foreach ($srcPath in $removeSources) {
        try {
            Remove-Item -LiteralPath $srcPath -Force
        } catch {
            Write-Warn (T ('原文件删不掉：' + (Split-Path -Path $srcPath -Leaf)) ('Could not remove the source: ' + (Split-Path -Path $srcPath -Leaf)))
        }
    }

    if ($conv.Fatal) { Write-Warn $conv.Fatal }
    if ($script:Interactive) { Write-Host '' }
}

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
    # The status is printed once; without this guard a run that already asked in
    # the wizard leaves a stray blank line here.
    # 状态只打一次；不加这个判断，向导里已经说过的场合这里会多留一个空行。
    if (-not $script:ExifToolShown) { Write-Host '' }
    Show-ExifToolStatus -ExifTool $exifTool
}

if ($exifTool -and $plan.Count -gt 0) {
    Write-Note (T ('检查 ' + $plan.Count + ' 个文件的拍摄时间…') ('Checking capture dates for ' + $plan.Count + ' file(s)...'))
    # Only the planned files, not everything sitting in the output folder: a
    # re-run into a folder that already holds thousands of photos would otherwise
    # read all of them again, and the bar's total would be a different number
    # from the one printed above.
    # 只读计划内的文件，而不是输出目录里的全部：重跑进一个已经有几千张照片的目录时，
    # 否则要把它们统统重读一遍，进度条的总数和上面那行也自相矛盾。
    $targetPaths = [string[]]@($plan | ForEach-Object { [System.IO.Path]::Combine($dstPath, $_.TargetName) })
    $captureMap = Get-CaptureDateMap -Folder $dstPath -ExifTool $exifTool -Paths $targetPaths
    $noExifCount = 0
    foreach ($item in $plan) {
        if (-not $captureMap.ContainsKey($item.TargetName.ToLowerInvariant())) { $noExifCount++ }
    }
}

if ($FillDate) {
    # A missing ExifTool was already reported by Show-ExifToolStatus, which names
    # both skipped steps; nothing left to do here.
    # 缺工具的事 Show-ExifToolStatus 已经说过、也点名了受影响的两步，这里直接跳过。
    if ($exifTool) {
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
            Write-Note (T ('按文件修改时间回填 ' + $fillTargets.Count + ' 个文件的拍摄时间…') ('Backfilling capture dates from each file''s own time for ' + $fillTargets.Count + ' file(s)...'))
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
#  7b. Align file times / 统一文件时间
# ============================================================
# The copy carries the source timestamps across, but a phone-sourced file often
# has "now" as its creation time — that value is set by whatever wrote the file on
# the PC, not by the camera. Here every output file gets its capture time stamped
# into both the Windows created time and the last-write time, so Explorer shows a
# coherent date instead of the migration day.
# 复制会把源文件的时间戳带过来，但手机来源的文件创建时间常常是「现在」—— 那是电脑上
# 写文件时的时刻，不是相机的。这里把拍摄时间同时写进 Windows 创建时间和修改时间，资源
# 管理器里看到的就是一致的日期，而不是迁移当天。
# 只处理输出目录里的副本，源文件不动；ExifTool 给出的拍摄时间优先，没有就退回文件自身的
# 修改时间。
$timeFixed = 0
if ($FixCreated) {
    Write-Host ''
    Write-Note (T '统一文件的创建时间与拍摄时间…' 'Aligning each file''s created time with its capture time...')
    $timeDone = 0
    $script:LastPercent = -1
    foreach ($item in $plan) {
        $timeDone++
        Write-ProgressBar -Done $timeDone -Total $plan.Count

        $targetPath = Join-Path -Path $dstPath -ChildPath $item.TargetName
        if (-not (Test-Path -LiteralPath $targetPath)) { continue }

        $stamp = $null
        $nameKey = $item.TargetName.ToLowerInvariant()
        if ($captureMap.ContainsKey($nameKey)) {
            $parsed = [DateTime]::MinValue
            $ok = [DateTime]::TryParseExact(
                $captureMap[$nameKey], 'yyyy-MM-dd HH:mm:ss',
                [System.Globalization.CultureInfo]::InvariantCulture,
                [System.Globalization.DateTimeStyles]::None,
                [ref]$parsed)
            if ($ok) { $stamp = $parsed }
        }
        if ($null -eq $stamp) { $stamp = $item.SourceFile.LastWriteTime }
        if ($stamp.Year -lt 1990) { continue }

        try {
            [System.IO.File]::SetCreationTime($targetPath, $stamp)
            [System.IO.File]::SetLastWriteTime($targetPath, $stamp)
            $timeFixed++
        } catch { }
    }
    Close-ProgressBar
}

# ============================================================
#  7c. Repair video container dates / 补视频容器里的拍摄时间
# ============================================================
# Android reads a video's date from the container header (the mvhd atom), never
# from the file system. An MP4 whose header says 0000:00:00:00 is filed under
# "today" the moment MTP writes it, however correct its file time is -- which is
# why videos all land on today while photos, whose EXIF is intact, do not.
#
# The iPhone writes a proper time into its own .MOV. MP4s that came from chat
# apps, screen recorders and converters often leave that field zeroed, and the
# file time is then the only correct date left. Copying it into the header is
# what makes a gallery sort those clips by when they were actually filmed.
#
# 安卓从容器头（mvhd）读视频日期，从不看文件系统。头部写着 0000:00:00:00 的 MP4，
# 一经 MTP 写入就被归到「今天」，文件时间再对也没用 —— 这就是「视频全堆今天、照片
# 却没事」的原因，照片的 EXIF 是完好的。
#
# iPhone 自己写的 .MOV 头部有正常时间。聊天软件、录屏、转码工具产出的 MP4 常常把
# 这个字段留空，此时文件时间就是唯一还正确的日期。把它抄进头部，相册才会排对。

$videoFixed = 0
$videoFailed = $false

if ($exifTool) {
    $videoExts = @('.mp4', '.m4v', '.mov', '.3gp', '.avi')
    $videoFiles = @(Get-ChildItem -LiteralPath $dstPath -File -ErrorAction SilentlyContinue |
        Where-Object { $videoExts -contains $_.Extension.ToLowerInvariant() })

    if ($videoFiles.Count -gt 0) {
        Write-Note (T ('检查 ' + $videoFiles.Count + ' 个视频的容器日期…') ('Checking container dates for ' + $videoFiles.Count + ' video(s)...'))

        $argFile = [System.IO.Path]::GetTempFileName()
        $listFile = [System.IO.Path]::GetTempFileName()
        $utf8 = New-Object System.Text.UTF8Encoding($false)
        try {
            [System.IO.File]::WriteAllLines($argFile, [string[]]@($videoFiles | ForEach-Object { $_.FullName }), $utf8)
            $readArgs = @('-csv', '-FileName', '-SourceFile', '-QuickTime:CreateDate',
                          '-charset', 'filename=utf8', '-@', $argFile)
            $readOut = Invoke-NativeUtf8 -Tool $exifTool -Arguments $readArgs
            $readLines = @(@($readOut.Output) | Where-Object { $_ -and $_.Trim() })

            # "0000:00:00 00:00:00" is what a zeroed mvhd looks like. Those are the
            # only ones touched: a clip whose header already has a date keeps it,
            # even if that date disagrees with its file time.
            # "0000:00:00 00:00:00" 就是 mvhd 被清零的样子。只动这些：头部本来有
            # 日期的视频一个都不改，哪怕它和文件时间不一致。
            $zeroed = New-Object 'System.Collections.ArrayList'
            if ($readLines.Count -gt 1) {
                foreach ($row in @($readLines | ConvertFrom-Csv)) {
                    $cd = ''
                    if ($row.PSObject.Properties['CreateDate']) { $cd = $row.CreateDate }
                    if ((-not $cd) -or ($cd -match '^0{4}:0{2}:0{2}')) {
                        if ($row.SourceFile) { [void]$zeroed.Add($row.SourceFile) }
                    }
                }
            }

            if ($zeroed.Count -eq 0) {
                Write-Note (T '所有视频的容器日期都正常，无需处理' 'Every video already carries a container date')
            } else {
                Write-Note (T (('其中 ' + $zeroed.Count + ' 个没有日期，用文件时间补上…')) (($zeroed.Count.ToString() + ' of them carry no date, filling it from the file time...')))
                [System.IO.File]::WriteAllLines($listFile, [string[]]$zeroed.ToArray(), $utf8)

                # -P keeps the file time the step above just set; without it
                # exiftool stamps "now" onto every clip it writes.
                # -P 保住上一步刚设好的文件时间；不加它，exiftool 会给写过的每个视频
                # 盖上「现在」。
                $writeArgs = @('-overwrite_original', '-P', '-api', 'QuickTimeUTC=1',
                               '-QuickTime:CreateDate<FileModifyDate',
                               '-QuickTime:ModifyDate<FileModifyDate',
                               '-charset', 'filename=utf8', '-@', $listFile)
                $writeOut = Invoke-NativeUtf8 -Tool $exifTool -Arguments $writeArgs
                foreach ($l in @($writeOut.Output)) {
                    if ($l -match '(\d+)\s+image files? updated') {
                        $videoFixed = [int]$Matches[1]
                        break
                    }
                }
                if ($videoFixed -eq 0) { $videoFixed = $zeroed.Count }
            }
        } catch {
            $videoFailed = $true
            Write-Warn (T ('视频容器日期补写失败：' + $_.Exception.Message) ('Could not repair video container dates: ' + $_.Exception.Message))
        } finally {
            Remove-Item -LiteralPath $argFile -Force -ErrorAction SilentlyContinue
            Remove-Item -LiteralPath $listFile -Force -ErrorAction SilentlyContinue
        }
    }
}

# ============================================================
#  8. CSV report / CSV 报告
# ============================================================
# The report is opt-in — -WithReport, -Report <path>, or a yes in the wizard.
# It exists to help repair files by hand, so for a run that needs no repairs it
# is just one more file left behind in the output folder.
# 报表改成按需生成 —— -WithReport、-Report <路径>，或向导里答是。它的用途是手工修
# 文件，一次不需要返工的迁移里，它只是输出目录里多出来的一个文件。
#
# -NoExif used to suppress the report as a side effect, so asking for both got
# neither the scan nor the report and no explanation. The report is still useful
# without the scan (it maps every source file to its target), so it is written
# either way and the EXIF columns say "unknown" instead of a wrong "N".
# -NoExif 原先会顺带把报表也吞掉，两个一起给的结果是既不扫描也没有报表、还不说一句。
# 不扫描时报表照样有用（它记录了每个源文件对应哪个目标文件），所以照写，只是 EXIF 那两列
# 记成「未知」，而不是给出一个错误的 N。
$exifScanned = ($noExifCount -ge 0)
if ($wantReport -and $plan.Count -gt 0) {
    $rows = foreach ($item in $plan) {
        $rowKey = $item.TargetName.ToLowerInvariant()
        $capture = ''
        if ($captureMap.ContainsKey($rowKey)) { $capture = $captureMap[$rowKey] }

        $hasExif = '?'
        if ($exifScanned) {
            $hasExif = 'N'
            if ($capture) { $hasExif = 'Y' }
        }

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
            Converted    = $(if ($item.Convert -and $item.TargetName -eq $item.ConvertedName) { 'Y' } else { '' })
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
if ($converted -gt 0) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '已转 JPG' 'Converted to JPG'); Value = $converted.ToString(); Color = 'Green' })
}
if ($convertFailed -gt 0) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '转换失败（原样复制）' 'Convert failed (copied)'); Value = $convertFailed.ToString(); Color = 'Red' })
}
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
if ($timeFixed -gt 0) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '已统一创建时间' 'Created time fixed'); Value = $timeFixed.ToString(); Color = 'Green' })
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
if ($videoFixed -gt 0) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '已补视频日期' 'Video dates fixed'); Value = $videoFixed.ToString(); Color = 'Green' })
}
if ($videoFailed) {
    [void]$resultRows.Add([PSCustomObject]@{ Label = (T '视频日期失败' 'Video dates failed'); Value = '!'; Color = 'Red' })
}

Write-Card -Heading (T '处理结果' 'Result') -Rows $resultRows.ToArray()

if ($failed -eq 0) {
    Write-Host ''
    Write-Ok (T '传输完成。' 'All done.')
} else {
    Write-Host ''
    Write-Err (T ($failed.ToString() + ' 个文件复制失败，上面有具体原因。') ($failed.ToString() + ' file(s) failed, see details above.'))
}

if ($convertFailed -gt 0) {
    Write-Host ''
    Write-Warn (T ($convertFailed.ToString() + ' 个截图没转成，已按原文件复制过去（手机上仍然打不开）') ($convertFailed.ToString() + ' screenshot(s) could not be converted and were copied as they are (still unreadable on the phone)'))
    $convertFailedList | Select-Object -First 5 | ForEach-Object {
        Write-Host ('      ' + $_.Name + '  —  ' + $_.Error) -ForegroundColor DarkYellow
    }
    if ($convertFailedList.Count -gt 5) {
        Write-Host ('      ' + (T ('…另有 ' + ($convertFailedList.Count - 5) + ' 个') ('...and ' + ($convertFailedList.Count - 5) + ' more'))) -ForegroundColor DarkGray
    }
    Write-Note (T 'HEIC 原样保留着，一个都没丢。解码器是自带的，所以这不再是「本机不支持」的问题：看上面每条的文件名和报错，多半是单个文件损坏或磁盘写不进去' 'The HEICs are all still there, nothing was lost. The decoder ships with the tool, so this is no longer a "machine cannot decode" problem: read the per-file errors above — it is usually one damaged file or a write that failed')
}

if ($reportWritten) {
    Write-Host ''
    Write-Note (T ('报表：' + $reportPath) ('Report: ' + $reportPath))
    if ($exifScanned) {
        Write-Note (T '用 Excel 打开，按 HasExif 筛 N，就是需要手工补时间的图片' 'Open in Excel, filter HasExif = N to find images needing a manual date')
    }
}

if ($noExifCount -gt 0) {
    Write-Host ''
    Write-Warn (T ($noExifCount.ToString() + ' 个文件没有拍摄时间，比如截图、聊天图片、App 缓存') ($noExifCount.ToString() + ' file(s) have no capture date (screenshots, chat images)'))
    if ($FillDate) {
        if ($reportWritten) {
            Write-Note (T '这些文件写不进日期（格式不支持或内容损坏），只能用报表里的 SourcePath 手工处理' 'These files could not take a date (unsupported or damaged), use SourcePath in the report to fix them by hand')
        } else {
            Write-Note (T '这些文件写不进日期（格式不支持或内容损坏），加上 -WithReport 重跑能看到具体文件名' 'These files could not take a date (unsupported or damaged); re-run with -WithReport to get the file names')
        }
    } else {
        Write-Note (T '这些在手机相册里会按文件时间排，可能堆在迁移当天' 'These fall back to file time on the phone and may cluster on the transfer day')
        Write-Note (T '重新运行并加上 -FillDate，就会按每个文件的修改时间给它们补上' 'Re-run with -FillDate to date them from their own file time')
    }
}

# No closing reminder about a missing ExifTool: Show-ExifToolStatus has already
# reported it once, at the point where it mattered. Saying it again at the end
# only teaches the eye to skip that line.
# 结尾不再重复「没装 ExifTool」：Show-ExifToolStatus 已经在它真正相关的那一刻说过一次，
# 结尾再说一遍只会让人习惯性忽略这两行。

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
