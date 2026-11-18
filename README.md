# Flatten-iPhonePhotos

[English](#english) · [简体中文](#简体中文)

Flatten the scattered DCIM folders exported from an iPhone into one clean folder, keeping every capture date intact so the Android gallery sorts correctly.

* * *

## English

[简体中文](#简体中文)

Merge the dozens of folders an iPhone export scatters photos across — `DCIM\100APPLE`, `101APPLE` … in the legacy layout, or `201507_a`, `201604_a` … in the year-month one — into **one flat folder**, without overwriting a single file and without losing the capture time that Android galleries sort by.

> **Why this tool exists**
>
> Copying the iPhone folder straight into an Android phone does not fail loudly — it fails quietly. You end up with forty meaningless albums named `100APPLE` or `202511_b`, and when a filename repeats (iPhone restarts numbering after `IMG_9999`) one photo silently replaces another. Nothing warns you. You only find out months later, when a specific photo is missing.

### The problem it solves

iPhone exports are never organised by date in a way a gallery can use. Two layouts show up in practice, and both scatter a library across dozens of folders:

```
DCIM/                          legacy: split by file count
├── 100APPLE/     ~1000 files, may mix 2019 and 2024 photos
├── 101APPLE/
├── 102APPLE/
└── ...           tens of folders for a large library

Export/                        year-month: split by month
├── 201507_a/
├── 201604_a/
├── 202511_b/     the trailing letter is just a batch suffix
└── ...           one or two folders per month, ~130 for a decade
```

Android gallery apps treat **every folder as an album**. Copy that structure over and the Photos tab looks fine, but the Albums tab fills up with `100APPLE`, `101APPLE` … or `201507_a`, `202511_b` … — groups that mean nothing, are painful to delete, and make finding anything harder than before.

There is a second, quieter problem. iPhone filenames run `IMG_0001` to `IMG_9999` and then **wrap around**. A library of a few tens of thousands of photos is guaranteed to contain duplicate names. Explorer asks whether to replace; pick the wrong answer and that photo is gone.

This tool flattens everything into one folder, resolves every name clash by appending a suffix instead of overwriting, and carries the original timestamps across.

The year-month layout has one real advantage, though: **the folder name is a date.** Files that carry no capture time of their own — screenshots, images saved out of chat apps, app caches — can get one written back from the folder they came from, so they land in the right month instead of piling up on the day you migrated. That is what `-FillDate` does, and it only works on this layout.

### Why not just copy the folder in Explorer

Three traps, all of them real:

**1. The album structure becomes unusable.** Every subfolder becomes an album. You get forty of them, named after a counter that tells you nothing.

**2. Duplicate names quietly overwrite.** `IMG_0001.HEIC` exists in both `100APPLE` and `103APPLE` because the counter wrapped. Explorer's default prompt is easy to answer wrong, and the loss is invisible after the fact.

**3. The junk files come along.** `IMG_0001.AAE` (iPhone edit recipe, useless on Android), `._IMG_0001.HEIC` (macOS AppleDouble stubs, zero-byte fake images that the gallery shows as unreadable), `Thumbs.db`, `desktop.ini`. Filtering these by hand across forty folders is not a reasonable thing to ask of anyone.

### The core: the gallery sorts by EXIF, nothing else

This is the part worth understanding, because it decides whether you need any repair work at all. There are three different "times" attached to a photo, and only one of them matters for sorting:

| Layer | Where it lives | Survives a copy | Drives sorting |
|---|---|---|---|
| File name | Directory entry | Yes, unless it clashes | **No** — never read |
| File mtime / ctime | File system metadata | mtime yes, `date_added` no | Fallback only |
| EXIF `DateTimeOriginal` | Inside the file bytes | Yes, if not re-encoded | **Yes** — the only real signal |

Two consequences follow:

- **Renaming a duplicate to `IMG_0001_2.HEIC` is completely harmless.** The rename touches a string in the directory entry, not the file contents. The EXIF block is byte-identical, so the photo lands in the right place on the timeline.
- **The only thing that actually destroys sorting is re-encoding.** WeChat, QQ, and every "compress before sending" tool rewrite the pixels and drop the EXIF block along the way. Those photos lose their date permanently. File names do not matter; the transfer channel does.

The third row also explains something no tool can fix: Android's "creation time" in file details is `date_added` from the media store, recorded when the file first appeared **on that device**. It cannot be backdated, by this tool or any other. It is also not used for sorting, so it does not matter.

### Backfilling dates from folder names

`-FillDate` covers the one case nothing else can: a file with no `DateTimeOriginal` at all. The year-month layout hands you a month, so that month gets written into the file.

| What the file offers | What gets written |
|---|---|
| Already has `DateTimeOriginal` | Nothing. Untouched, down to the second. |
| mtime falls inside the folder's month | mtime as-is — at that point it is trustworthy |
| mtime is outside it, or was reset by a transfer | the 1st of that month, 12:00 |
| Folder name carries no date (`100APPLE`) | Nothing. Flagged in the CSV for manual repair. |

Two details worth knowing:

- **exiftool applies `-TAG=value` to every file on the command line, and the last value wins.** Passing a different date per file does not work — it silently writes the same date to all of them. An `-@` argfile behaves identically. This was verified before the code was written, which is why files are grouped by their target timestamp and written one batch per distinct date. Launching exiftool once per file costs ~0.9 s each on Windows, turning a few thousand screenshots into a quarter of an hour.
- **Month precision is the honest limit.** The folder says `201507`; it does not say the 12th. When the file's own mtime lands inside that month it is used as-is, so most real photos keep their exact second. Only the files whose mtime is useless collapse onto the 1st at noon.

### Workflow

```
[1/3] Source          Pick the exported folder, layout detected and reported back
                      ("Found 42 year-month folders: 201507_a ... 202611_b")
[2/3] Destination     Defaults to <source parent>\iPhoneFlat, press Enter to accept
[3/3] Scan and plan   Filter junk, skip edited copies, resolve name clashes, dedupe
      Confirm         Card view of what is about to happen
      Transfer        Copy with all three timestamps carried across
      Verify          Optional ExifTool pass, flags files with no capture date
      Backfill        With -FillDate, write folder-name dates into files lacking one
      Report          photo-report.csv, filter HasExif = N to find the problem photos
```

Two safeguards are built in and cannot be disabled: an existing target file is **never** overwritten, and the output folder may not sit inside the source tree.

### Getting started

Requires Windows PowerShell 5.1 or PowerShell 7. No administrator rights, no Hyper-V, no external dependency — ExifTool is optional.

#### Option 1: run the script directly

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Flatten-iPhonePhotos.ps1

# force the English UI
powershell -NoProfile -ExecutionPolicy Bypass -File .\Flatten-iPhonePhotos.ps1 -Lang en
```

Run it with no arguments and you get the interactive wizard: it asks for the source folder (drag and drop works — quotes and the `& ` prefix are stripped automatically), offers a default destination, shows what it found, and asks before touching anything.

#### Option 2: compile to an exe (recommended, double-click and go)

Requires the `ps2exe` module:

```powershell
Install-Module ps2exe -Scope CurrentUser
```

Then:

```powershell
.\build.ps1
```

`Flatten-iPhonePhotos.exe` lands next to the script. Double-click it and the wizard starts — no console commands, no execution-policy error. The exe takes the same switches: `Flatten-iPhonePhotos.exe -Lang en`.

The exe also carries an app icon, embedded from `assets\ifp_icon.ico` — 7 frames from 16 to 256 px, so Explorer, the taskbar and Alt-Tab all get a sharp version instead of a blurry upscale. Rebuilding for a different icon is one switch:

```powershell
.\build.ps1 -IconPath C:\path\to\your.ico
```

A missing icon aborts the build with a clear message rather than quietly producing an icon-less exe, and the build reports how many frames actually landed in the binary.

No `requireAdministrator` manifest is embedded on purpose: nothing here needs elevation, and triggering UAC for a file copy only teaches people to click through prompts.

> If `Install-Module` returns 405 or is blocked by the network: `ps2exe.<version>.nupkg` is just a zip. Download it, extract, and drop the contents into `%USERPROFILE%\Documents\WindowsPowerShell\Modules\ps2exe\<version>\`, then `Import-Module ps2exe`.

### Repository layout

```
Flatten-iPhonePhotos.ps1    the whole tool, one file
build.ps1                   ps2exe build: icon, version, product metadata
assets\ifp_icon.ico         app icon, 7 frames from 16 to 256 px
README.md
LICENSE
```

Only source is tracked; `*.exe` is generated by `build.ps1` and stays out of the repo.

### Parameters

| Parameter | Effect |
|---|---|
| `-Source <path>` | The exported folder. Omit it to get the wizard. |
| `-Destination <path>` | Output folder. Defaults to `<source parent>\iPhoneFlat`. |
| `-Move` | Move instead of copy. Empties the source folder. Off by default. |
| `-DryRun` | Print the plan, write nothing. |
| `-SkipEdited` | Skip `IMG_E0001` edited copies when the original exists. |
| `-Dedupe` | Drop byte-identical duplicates (SHA256). Slower on large sets. |
| `-AllExtensions` | Copy every non-hidden file, not just known media types. |
| `-NoExif` | Skip the ExifTool verification and the CSV report. |
| `-FillDate` | Write a capture date into files that have none, taken from the year-month folder name. Requires ExifTool; skipped without it. |
| `-Report <path>` | CSV report path. Defaults to `<destination>\photo-report.csv`. |
| `-Lang auto\|zh\|en` | UI language. `auto` follows the system locale. |
| `-Yes` | Skip the confirmation prompt, for automation. |
| `-Open` | Open the output folder when finished. |

Interactive keywords stay ASCII in both languages: `Y` / `n` for confirmations, an empty line accepts the default path.

### Known limitations

- **`date_added` cannot be preserved.** Android records it when the file lands on the device. Nothing can backdate it, and nothing needs to — sorting does not use it.
- **Photos without EXIF only get month precision.** Screenshots, chat images and app-cache images carry no capture time at all, so they cluster on the transfer date. On a year-month export, `-FillDate` writes that folder's month into them — enough to put them in the right place on the timeline, but not enough to say which day. On a legacy `100APPLE` export there is no date to recover from at all; the CSV report (`HasExif = N`) is everything you get, and assigning dates is a manual decision.
- **Live Photos lose their motion.** Xiaomi's "dynamic photo" is a different format. The paired `.MOV` arrives as a separate video and shows up as a duplicate in the gallery. Use `-SkipEdited`-style filtering or delete the `.MOV` files by hand if that bothers you.
- **HEIC is passed through untouched.** Xiaomi and HyperOS read HEIC natively. Do not pre-convert to JPG; if you must, carry the metadata over with `exiftool -tagsfromfile`, otherwise the dates go with it.
- **Time zone offsets.** iPhone records an offset alongside the capture time. If the gallery shows times shifted by a few hours, that is the offset being reinterpreted — dates stay correct, so sorting is unaffected.
- **An iPhone has no drive letter.** A plugged-in iPhone shows up as a portable device (WPD/MTP) under `This PC`, not as `E:` or similar. That namespace is served by the shell rather than the file system, so `Apple iPhone\Internal Storage` is not a valid `-Source` — the script will report it as a missing folder. Drag `Internal Storage` out to a local disk first and point the script at that drop, then copy the result to the phone. MTP is also slow: expect minutes per few GB.
- **MTP resets mtime on the way into the phone.** Copying to the device via USB rewrites the file modification time. EXIF is untouched, so sorting still works; do not bother pre-fixing mtime for the phone.
- **Only known media extensions are processed by default.** RAW variants outside the built-in list need `-AllExtensions`.
- **CJK column alignment.** Widths are computed assuming two terminal columns per CJK glyph. Rare fonts render them at a slightly different width, which can shift the number column by one character. Cosmetic only.
- **No deduplication by default.** `-Dedupe` hashes files, which is slow on tens of thousands of photos. The default only resolves name clashes, never overwrites.

### Disclaimer

This tool **copies** files by default and does not modify the source in any way. The destructive paths are opt-in:

- `-Move` empties the source folder after a successful transfer. Try `-DryRun` first.
- `-FillDate` is the only switch that writes inside the files, and it writes into the **copies in the destination folder** — never the source. It only touches files that have no capture date, so a real photo is never altered.
- Never transfer these files with WeChat or QQ afterwards — re-encoding destroys the capture dates this tool worked to preserve.
- Verify a handful of old photos in the phone's timeline before deleting anything from the computer.

[↑ Back to top](#flatten-iphonephotos)

* * *

## 简体中文

[English](#english)

把 iPhone 导出时摊在几十个子文件夹里的照片，拼成**一个干净的目录**，不覆盖任何一个文件，也不丢失安卓相册赖以排序的拍摄时间。这些子文件夹有两种布局：老式的 `DCIM\100APPLE`、`101APPLE` …，以及年月命名的 `201507_a`、`201604_a` …

> **为什么需要这个工具**
>
> 把 iPhone 的文件夹直接拷进安卓手机，不会报错，只会悄悄出错。你会得到四十个叫 `100APPLE` 或 `202511_b` 的无意义相册；当文件名重复时（iPhone 的编号在 `IMG_9999` 之后会绕回），一张照片会静默覆盖另一张。整个过程没有任何提示，等你几个月后想找某张照片，才发现它已经不在了。

### 解决什么问题

iPhone 导出的目录从来不按相册能用的方式组织日期。实际能见到两种布局，都会把图库摊在几十个文件夹里：

```
DCIM/                          老式：按文件数量切分
├── 100APPLE/    约 1000 个文件，可能混着 2019 和 2024 的照片
├── 101APPLE/
├── 102APPLE/
└── ...          图库大一点就是几十个这种文件夹

Export/                        年月：按月份切分
├── 201507_a/
├── 201604_a/
├── 202511_b/    末尾的字母只是批次后缀
└── ...          每个月一到两个文件夹，十年下来约 130 个
```

安卓相册把**每一个文件夹都当成一个相册**。原样拷过去，「照片」页看着正常，但切到「相册」页会冒出 `100APPLE`、`101APPLE`…… 或者 `201507_a`、`202511_b`…… 这些分组毫无意义，删起来麻烦，找照片反而更难。

还有第二个更隐蔽的问题。iPhone 的文件名从 `IMG_0001` 排到 `IMG_9999`，然后**从头绕回**。几万张的照片库必然出现重名。资源管理器会问你要不要替换，选错一次，那张照片就没了。

本工具把所有文件拉平到一个目录，重名一律加后缀而绝不覆盖，并把原始时间戳原样带过去。

不过年月布局有个实实在在的好处：**文件夹名本身就是一个日期**。那些自己不带拍摄时间的文件 —— 截图、聊天软件里存的图、App 缓存 —— 可以从它所在的文件夹把日期补回去，于是它们落在正确的月份，而不是全挤在迁移当天。这就是 `-FillDate` 干的事，而且只在这种布局下有效。

### 为什么不能直接在资源管理器里手工拷

三个坑，全会踩到：

**一、相册结构会变得没法用。** 每个子文件夹都变成一个相册，四十个相册，名字是一个读数器，什么信息都不带。

**二、重名会悄悄覆盖。** `IMG_0001.HEIC` 同时存在于 `100APPLE` 和 `103APPLE`，因为计数器绕回了。资源管理器的默认选项很容易点错，而文件丢失之后你根本发现不了。

**三、垃圾文件会一起过来。** `IMG_0001.AAE`（iPhone 的编辑配方，安卓完全不认）、`._IMG_0001.HEIC`（macOS 的 AppleDouble 残渣，0 字节，相册里显示成打不开的假图片）、`Thumbs.db`、`desktop.ini`。手工在四十个文件夹里筛这些，不现实。

### 核心：相册只认 EXIF，别的都不认

这一段值得看懂，因为它决定了你到底需不需要做修复工作。一张照片身上挂了三个不同的「时间」，只有一个是排序依据：

| 层次 | 存在哪 | 复制后还在吗 | 影响排序吗 |
|---|---|---|---|
| 文件名 | 目录项 | 在，除非重名 | **不影响**，相册从不读它 |
| 文件时间 mtime / ctime | 文件系统元数据 | mtime 在，`date_added` 不在 | 仅作兜底 |
| EXIF `DateTimeOriginal` | 文件内容里 | 只要没重新编码就在 | **影响**，唯一真实信号 |

由此可以推出两个结论：

- **把重名文件改成 `IMG_0001_2.HEIC` 完全无害。** 重命名动的是目录项里的一串字符，不碰文件内容。EXIF 段字节级不变，照片在时间轴上仍然落在正确的位置。
- **真正毁掉排序的只有重新编码。** 微信、QQ、各类「发送前压缩」工具会重写像素并顺手丢掉 EXIF 段，这些照片的日期会永久消失。所以关键在传输通道，不在文件名。

表格第三行还解释了一件任何工具都做不到的事：安卓文件详情里的「创建时间」是媒体库的 `date_added`，记录的是文件**第一次出现在这台设备上**的时刻。它不能往回改，本工具不行，别的工具也不行。它也不参与排序，所以不必纠结。

### 按文件夹名回填日期

`-FillDate` 专门处理唯一一类自己救不了的文件：身上完全没有 `DateTimeOriginal` 的。年月布局会给出一个月份，这个月份就被写进文件里。

| 文件自己提供了什么 | 写入什么 |
|---|---|
| 本来就有 `DateTimeOriginal` | 什么都不写，一秒都不动 |
| mtime 落在文件夹对应的月份内 | 直接采用 mtime —— 在这个前提下它是可信的 |
| mtime 不在该月内，或已被传输重置 | 该月 1 号 12:00 |
| 文件夹名里没有日期（`100APPLE`） | 不写。在 CSV 里标出来，由你手工补 |

两个值得知道的细节：

- **exiftool 会把命令行上的 `-TAG=value` 应用到所有文件，最后一个值生效。** 给不同文件传不同日期是行不通的，它会静默地把所有文件写成同一个日期；改用 `-@` argfile 结果一模一样。这是写代码之前实测确认的，所以实现上按目标时间分组、每个日期调用一次。逐个文件调用在 Windows 上每次约 0.9 秒，几千张截图要跑十几分钟。
- **月精度是诚实的上限。** 文件夹只说了 `201507`，没说 12 号。当文件自己的 mtime 落在这个月内，就原样采用，所以大多数真实照片能保住精确到秒的时间；只有 mtime 已经不可用的那些，才会塌缩到 1 号中午。

### 工作流程

```
[1/3] 源目录       选导出的那一层，脚本会识别布局并报出来
                   （「检测到年月文件夹 42 个：201507_a … 202611_b」）
[2/3] 输出目录     默认同级的 iPhoneFlat，回车接受
[3/3] 扫描与计划   过滤垃圾文件、跳过编辑版、处理重名、去重
      确认         卡片式展示即将发生什么
      传输         复制并同步三个时间属性
      校验         可选的 ExifTool 扫描，标出没有拍摄时间的文件
      回填         加 -FillDate 时，把文件夹名里的日期写进缺日期的文件
      报表         photo-report.csv，按 HasExif 筛 N 就是需要手工补时间的图
```

有两道护栏内置且无法关闭：已存在的目标文件**永不覆盖**，输出目录不允许位于源目录内部。

### 快速开始

需要 Windows PowerShell 5.1 或 PowerShell 7。不需要管理员权限，不需要 Hyper-V，没有外部依赖，ExifTool 是可选的。

#### 方式一：直接运行脚本

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Flatten-iPhonePhotos.ps1

# 强制使用英文界面
powershell -NoProfile -ExecutionPolicy Bypass -File .\Flatten-iPhonePhotos.ps1 -Lang en
```

不带参数运行会进入交互式向导：先问源目录（支持把文件夹直接拖进窗口，引号和 `& ` 前缀会自动清掉），再给一个默认输出目录，列出扫描到的内容，动手之前先征求确认。

#### 方式二：编译成 exe（推荐，双击即用）

需要 `ps2exe` 模块：

```powershell
Install-Module ps2exe -Scope CurrentUser
```

然后：

```powershell
.\build.ps1
```

`Flatten-iPhonePhotos.exe` 会生成在脚本旁边。双击就进入向导，不用敲命令，也不会撞上执行策略报错。exe 支持同一套开关：`Flatten-iPhonePhotos.exe -Lang en`。

exe 自带图标，从 `assets\ifp_icon.ico` 内嵌，包含 16 到 256 像素共 7 个尺寸，所以资源管理器、任务栏、Alt-Tab 拿到的都是对应尺寸的原图，不是放大的糊图。想换成自己的图标，一个参数就够：

```powershell
.\build.ps1 -IconPath C:\path\to\your.ico
```

图标缺失会直接中断编译并报错，不会悄悄产出一个没图标的 exe；编译结束还会打印实际嵌入了多少帧。

**故意没有**内嵌 `requireAdministrator` 清单：这个工具不需要提权，为了复制文件弹 UAC 只会让人习惯性点「是」。

> 如果 `Install-Module` 报 405 或网络受限：`ps2exe.<版本>.nupkg` 本质就是个 zip，下载后解压，把内容放到 `%USERPROFILE%\Documents\WindowsPowerShell\Modules\ps2exe\<版本>\`，再 `Import-Module ps2exe` 即可。

### 仓库结构

```
Flatten-iPhonePhotos.ps1    主脚本，整个工具就这一个文件
build.ps1                   编译脚本：图标、版本号、产品信息
assets\ifp_icon.ico         应用图标，16 到 256 像素共 7 个尺寸
README.md
LICENSE
```

仓库里只放源码；`*.exe` 由 `build.ps1` 生成，不进仓库。

### 参数说明

| 参数 | 作用 |
|---|---|
| `-Source <路径>` | 导出目录。省略则进入向导。 |
| `-Destination <路径>` | 输出目录，默认「源目录上一级\iPhoneFlat」。 |
| `-Move` | 移动而非复制，会清空源目录。默认关闭。 |
| `-DryRun` | 只打印计划，不写任何文件。 |
| `-SkipEdited` | 原图存在时，跳过 `IMG_E0001` 编辑版副本。 |
| `-Dedupe` | 丢弃字节级完全相同的重复文件（SHA256），大库较慢。 |
| `-AllExtensions` | 不按扩展名过滤，复制所有非隐藏文件。 |
| `-NoExif` | 跳过 ExifTool 校验和 CSV 报表。 |
| `-FillDate` | 给没有拍摄时间的文件按所在文件夹的年月写入日期。需要 ExifTool，没装则跳过。 |
| `-Report <路径>` | CSV 报表路径，默认「输出目录\photo-report.csv」。 |
| `-Lang auto\|zh\|en` | 界面语言，`auto` 跟随系统。 |
| `-Yes` | 跳过确认提示，便于自动化。 |
| `-Open` | 结束后打开输出目录。 |

交互环节的关键字两种语言下都保持 ASCII：确认用 `Y` / `n`，路径直接回车则接受默认值。

### 已知限制

- **`date_added` 无法保留。** 安卓在文件落到设备上的那一刻记录它，任何工具都改不了，也不需要改，因为排序不看它。
- **没有 EXIF 的照片只能补到「月」。** 截图、聊天图片、App 缓存图片压根没有拍摄时间，它们会在相册里堆在传输当天。年月布局下 `-FillDate` 会把文件夹的月份写进去，足以让它们回到时间轴上正确的位置，但说不出具体是哪一天。老式 `100APPLE` 布局里根本没有日期可挖，只有 CSV 报表（`HasExif = N`）能告诉你哪些需要补，补什么值属于人工判断。
- **实况照片（Live Photo）会丢掉动效。** 小米的「动态照片」是另一套格式。配对的 `.MOV` 会作为独立视频出现，在相册里看起来像重复项，嫌乱可以手工删掉。
- **HEIC 原样通过。** 小米 / HyperOS 原生支持 HEIC，不要提前转 JPG；非要转就记得用 `exiftool -tagsfromfile` 把元数据带过去，否则日期跟着一起丢。
- **时区偏移。** iPhone 会在拍摄时间旁记录时区偏移。如果相册里显示的小时数差了几个，那是偏移被重新解释，日期本身是对的，排序不受影响。
- **iPhone 没有盘符。** 手机插上电脑后是「便携设备」（WPD/MTP），出现在「此电脑」下面，而不是 `E:` 这种盘符。这个命名空间由外壳提供，文件系统看不见，所以 `Apple iPhone\Internal Storage` 不能直接当 `-Source`，脚本只会报「路径不存在」。先在资源管理器里把 `Internal Storage` 整个拖到本地硬盘，脚本指向这份落地副本，处理完再拷进手机。MTP 还慢，几个 GB 就要等好几分钟。
- **MTP 传输会重置 mtime。** 通过 USB 拷进手机时文件修改时间会被改写。EXIF 没动，排序照样正确，所以不必为传手机而预先修 mtime。
- **默认只处理已知的媒体扩展名。** 列表之外的 RAW 变体需要加 `-AllExtensions`。
- **中日韩字符的对齐。** 宽度按每个 CJK 字符占两列计算。少数终端字体渲染宽度略有差异，数值列可能偏一格。纯属观感问题。
- **默认不做内容去重。** `-Dedupe` 要算哈希，几万张照片会很慢。默认只处理重名，且绝不覆盖。

### 免责

本工具默认是**复制**，不会以任何方式修改源目录。有破坏性的路径都需要显式开启：

- `-Move` 会在传输成功后清空源目录，先用 `-DryRun` 看一眼。
- `-FillDate` 是唯一会往文件内部写东西的开关，而且它写的是**输出目录里的副本**，源文件不动。它只碰没有拍摄时间的文件，真实照片一个字节都不会被改。
- 传完之后**不要**再用微信或 QQ 发送这些文件，重新编码会让本工具好不容易保住的拍摄时间归零。
- 从电脑上删除任何东西之前，先在手机时间轴上核对几张老照片的位置。

[↑ 回到顶部](#flatten-iphonephotos)

* * *

## License

MIT — see [LICENSE](LICENSE).
