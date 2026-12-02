# iPhone to Android photos

[English](#english) · [简体中文](#简体中文)

Two PowerShell scripts that move an iPhone photo library onto an Android phone so the gallery sorts it by the day each photo was **shot**, not the day it was copied.

* * *

## English

[简体中文](#简体中文)

### Three steps

```text
     iPhone ── USB ──► PC                              PC ── USB ──► phone

① pull          Pull-PhonePhotos.ps1            D:\iPhoneRaw\202504_a\…
   copy the month folders off the device        one folder per month, bytes untouched

② flatten       Flatten-iPhonePhotos.ps1        D:\iPhoneFlat\
   merge into one folder, repair the dates      flat, de-duplicated, dates fixed

③ hand over     Explorer, drag and drop         \DCIM\iPhoneFlat\
   copy that one folder onto the phone          one album, correct timeline
```

This repository automates ① and ②. ③ needs no code — by then nothing is left to repair.

- **Pull first.** MTP is read-once and slow; a run that dies halfway leaves nothing local to retry. On disk, every later step can be re-run and compared.
- **Flatten the whole library at once.** Names repeat across folders, junk has to go, and the dates must be written *inside* the files. None of that works folder by folder, or after the copy has landed on the phone.
- **Hand over with Explorer.** The folder is flat and the dates are inside the files, so a byte copy is all that is left — no app on the phone, no companion service.

### Quick start

```powershell
.\Pull-PhonePhotos.ps1 -Destination D:\iPhoneRaw -All
.\Flatten-iPhonePhotos.ps1 D:\iPhoneRaw D:\iPhoneFlat -FillDate -FixCreated -Yes
# then connect the phone and drag D:\iPhoneFlat into its DCIM folder
```

Already have an export on disk? Skip ① — the flattener takes any folder, legacy `100APPLE` layout or year-month.

### Before you start

Windows PowerShell 5.1 or PowerShell 7. No admin rights, no installation — both scripts are single files. Three companion binaries go in `tools\` and are not committed:

| Tool | From | For |
|---|---|---|
| `MediaDeviceCopier.exe` | <https://github.com/drittich/media-device-copier/releases> | **①** — required. v0.8.0 verified; needs the [.NET 10 desktop runtime](https://dotnet.microsoft.com/download/dotnet/10.0) |
| `exiftool.exe` + `exiftool_files\` | <https://exiftool.org/> | **②** — reading, backfilling and repairing dates. Optional, but the run is much worse without it |
| `magick.exe` | <https://github.com/ImageMagick/ImageMagick/releases> | **②** — converting the HEIC screenshots the phone cannot open. Optional |

```text
tools\
├── MediaDeviceCopier.exe
├── exiftool.exe
├── exiftool_files\
└── magick.exe
```

From `ImageMagick-7.1.2-36-portable-Q16-x64.7z` keep **only `magick.exe`**; rename `exiftool(-k).exe` to `exiftool.exe` and leave `exiftool_files\` beside it. Checksums and the exact layout are in [`tools/README.md`](tools/README.md).

Lookup order is `PATH` → script folder → `.\tools\` → `.\_tools\`. Whatever is found, the run says so in one line, or warns which steps it will skip. Both scripts end with `Press any key to exit` on every path — success, cancel, error — and there is no opt-out.

#### Run the .ps1

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Pull-PhonePhotos.ps1
```

No arguments gives you a wizard: folder (drag and drop works), a default, then one question per switch, then a summary before anything is touched. A double-click therefore equals a hand-typed run — no parameter to memorise.

#### Build an exe (optional)

```powershell
Install-Module ps2exe -Scope CurrentUser
.\build.ps1                 # Flatten-iPhonePhotos.exe
.\build.ps1 -Target Pull    # Pull-PhonePhotos.exe
.\build.ps1 -Target All     # both; existing exes are skipped, -Force rebuilds
```

About a minute. The result still needs `tools\` beside it. The icon comes from `assets\ifp_icon.ico` (7 frames, 16–256 px); `-IconPath` overrides it, and a missing icon aborts the build rather than producing an icon-less exe.

> `Install-Module` blocked? The `.nupkg` is a zip — extract it into `%USERPROFILE%\Documents\WindowsPowerShell\Modules\ps2exe\<version>\`, then `Import-Module ps2exe`.

### Step ① — pull the library off the phone

The script reads the device's folder list first (about half a second, no file contents), prints every month it found, then asks which to take:

```text
  设备上的年月
  --------------------------------------------------------------------
  2015   201507
  2016   201604  201605  201609  201610  201612
  2025   202501  202502  202503  202504  202505  202506  202507
         202508  202509  202510  202511(a,b)  202512
  --------------------------------------------------------------------
    共 52 个文件夹，49 个年月

  拉取范围（回车=全部；或输入 202504、202504,202505、2025、202504-202507）:
```

| Input | Meaning |
|---|---|
| Enter / `all` | every month found |
| `202504` | that one month |
| `202504,202505` | several months |
| `202504-202507` | a range |
| `2025` | the whole year |

`(a,b)` marks a month split across two folders. Each month is one batch, so an interrupted run costs only the batch in flight — and that one restarts from scratch. Unattended, use `-Months 202504,202505` or `-All`.

Three switch details worth knowing before scripting around them:

- **`-Yes` alone means "every month"**, exactly like `-All`. Add `-Months` for silence without the full sweep; the script prints which it assumed.
- **`-StartYear` (default 2010) applies to the normal path too** — older months never enter the plan.
- **`-IncludeLegacy` covers only `100APPLE` / `101APPLE`.** Other vendor folders next to DCIM have to be named with `-Months`.

**A retried batch starts empty.** If a batch dies mid-transfer, its local folders are wiped and the batch is pulled again — because the copier skips names that already exist, a half-written file would otherwise be skipped forever and the batch would report a full count on top of a truncated photo. `-KeepPartial` keeps what arrived instead.

**A full count is not proof of good content.** The copier has been seen pairing one file's name with the next file's bytes: 250/250, every size right, and `.AAE` files full of JPEG. After each batch the script compares every file's first bytes with what its extension promises and re-fetches mismatches **one file at a time**; anything still wrong goes to `_异常文件清单_YYYYMMDD.csv`. `-Audit` re-checks what is already on disk without re-pulling; `-NoVerify` turns the whole check off.

**A wrong name is renamed, not re-fetched.** iOS does hand out a PNG under a `.JPG` name — edited screenshots, 1125×2436, no JPEG bytes anywhere. Asking again returns the same bytes, so when the header pins down exactly one extension (JPEG/PNG/GIF/TIFF) the file is renamed and counted as fixed. HEIC/MOV and plist sidecars are never renamed: their headers allow more than one name.

**Originals that never left iCloud cannot be fetched.** The device lists the entry, the copier counts it, and 0 bytes arrive every time. Three settings decide whether it happens:

| Setting | Pick |
|---|---|
| Photos › **Transfer to Mac or PC** | **Keep Originals** — on "Automatic", a failed HEIC conversion lands as 0 bytes |
| Photos › iCloud | **Download and Keep Originals** — on "Optimize iPhone Storage" only thumbnails remain on the phone |
| The cable | **Trust** the phone, keep it unlocked, plug into a rear port rather than a hub |

The script deletes and re-pulls once; anything still 0 bytes is dropped from the count and recorded, so one stuck file no longer wipes and re-downloads a month on every run. The names go to `_iCloud待下载_YYYYMMDD.csv` and are retried on the next run.

#### Pull parameters

| Parameter | Effect |
|---|---|
| `-Destination <path>` | Where the months land. Omit it and the script asks. |
| `-Months <spec>` | `202504` · `202504,202505` · `202504-202507` · `2025` · `all`, or a mix |
| `-All` | Every month on the device, no month prompt |
| `-OnlyYear <year>` | One year only — handy for testing a single batch |
| `-StartYear <year>` | Oldest year that enters the plan. Default `2010` |
| `-IncludeLegacy` | Also take the old `100APPLE` / `101APPLE` folders |
| `-Device <name>` | Device name exactly as listed; skips the device picker |
| `-Source <folder>` | Folder inside the device. Default `Internal Storage` |
| `-Force` | Re-pull batches already marked done — they are wiped first |
| `-Audit` | Re-check and repair what is on disk; pulls nothing new |
| `-NoVerify` | Turn off the zero-byte sweep, content check and iCloud retry |
| `-KeepPartial` | Keep a half-finished batch instead of wiping it |
| `-Lang auto\|zh\|en` | UI language |
| `-Yes` | Skip the final confirmation — read the `-Yes` caveat above |

#### Which iOS versions this covers

| iOS | DCIM subfolders | Here |
|---|---|---|
| up to 14.5 | `100APPLE`, `101APPLE`… | no date in the name; needs `-IncludeLegacy` |
| 14.6 | `2021_06` / `2021__06` | not recognised as a month folder — treat as legacy |
| 14.7 – 14.8 | back to `10xAPPLE` | as above |
| **15.0 and later** (15 / 16 / 17 / 18, the 26 line) | `202504_a`, `202504_b`… | what the month list, `-Months` and the batches assume |

A phone upgraded across the boundary has both layouts at once: `-All` sweeps only month folders, so add `-IncludeLegacy` for the old ones. These names come from what MTP/WPD exposes, not from the on-device layout — over AFC the same library looks completely different.

### Step ② — flatten and repair

Merges everything into one folder, resolves every clash by suffix instead of overwriting, carries the timestamps across, converts the one class of HEIC the phone rejects, and writes in the dates Android cannot work out for itself.

#### Why the raw folders cannot go over as they are

```text
DCIM/                      legacy: split by file count
├── 100APPLE/   ~1000 files, may mix 2019 and 2024
├── 101APPLE/
└── …           tens of folders

Export/                    year-month: split by month
├── 201507_a/
├── 202511_b/   the letter is just a batch suffix
└── …           one or two per month, ~130 for a decade
```

Android treats **every folder as an album**, so you end up with forty albums named after a counter. Two worse things come with it:

- **Names repeat.** `IMG_0001`–`IMG_9999` then wraps, so a large library always has clashes — `IMG_0001.HEIC` exists in both `100APPLE` and `103APPLE`. Explorer asks to replace, and the wrong answer loses a photo invisibly.
- **Junk comes along.** `.AAE` edit recipes, `._IMG_…` AppleDouble stubs (zero-byte fake images), `Thumbs.db`, `desktop.ini`.

#### The gallery sorts by EXIF, nothing else

| Layer | Lives in | Survives a copy | Drives sorting |
|---|---|---|---|
| File name | directory entry | yes, unless it clashes | **no** |
| mtime / ctime | file system metadata | mtime yes, `date_added` no | fallback only |
| EXIF `DateTimeOriginal` | the file bytes | yes, if not re-encoded | **yes — the only real signal** |

So renaming a duplicate to `IMG_0001_2.HEIC` is harmless, and only re-encoding destroys a date: WeChat, QQ and every "compress before sending" path rewrite the pixels and drop EXIF. The channel matters, not the name.

#### Backfilling from the file's own time

`-FillDate` covers the one case nothing else can — a file with no `DateTimeOriginal` — by writing its **own modification time**, the moment it was shot or saved, carried over from the phone.

| What the file offers | What is written |
|---|---|
| already has `DateTimeOriginal` | nothing; untouched to the second |
| a usable mtime | that mtime, to the second |
| mtime plainly broken (before 1990, or future) | year-month from the folder name, 1st at noon |
| no usable mtime, dateless folder | nothing; flagged in the CSV |

`exiftool` applies `-TAG=value` to every file on the command line and the last value wins, so per-file dates are impossible with plain arguments or an `-@` argfile. `-execute` lifts that: it splits one invocation into independent commands, so one process writes a batch at 150 files a go, each with its own date. 50 distinct dates: 2.13 s, against 41.25 s launching exiftool once per file.

#### Videos date from the container, not the file system

Android reads a clip's date from the `mvhd` atom at the head of the file. An iPhone `.MOV` always has one; an MP4 from a chat app, a screen recorder or a converter often leaves it zeroed — and `0000:00:00 00:00:00` is not "no date", it is the date, so the clip is filed under the day it landed.

So after the copy (ExifTool present — `-NoExif` turns this off too) the tool fills an empty `CreateDate` from the file's own modification time. No switch of its own: a zeroed header is broken, not a matter of taste. A header that already carries a date is never touched, even when it disagrees with the file time.

| What the clip offers | What happens |
|---|---|
| header has a date (every iPhone `.MOV`) | nothing |
| zeroed header, usable file time | file time into `CreateDate` and `ModifyDate` |
| zeroed header, no ExifTool | skipped, and the run says so |

The order matters: MTP rewrites mtime the moment the file lands on the phone, while the container header travels inside the file.

#### Fixing "created"

**created** is set by whatever wrote the file on the PC, so a 2015 shot reads "today". `-FixCreated` stamps the capture time into both created and last-write, and it fixes files that were already copied — nothing has to be deleted and redone.

#### What the wizard runs

```text
[1/4] Source        layout detected and reported back
[2/4] Destination   defaults to <source parent>\iPhoneFlat
[3/4] Options       backfill dates [Y/n] · fix created [Y/n]
                    screenshots to JPG [Y/n] → quality [95]
                    skip edited [y/N] · dedupe [y/N] · move [y/N] · CSV [y/N]
[4/4] Scan and plan · Confirm · Transfer · Convert · Verify
      Backfill · Fix created · Video dates · Report
```

Every switch has a prompt, so a double-click equals a hand-typed run; the bracketed letter is what Enter takes, and the CSV report is off by default. Two safeguards cannot be disabled: an existing file is **never** overwritten, and the destination may not sit inside the source.

Verify is the slow read-only part. It reads in about a dozen ExifTool passes rather than one, which is the only way the progress bar can move — a single pass buffers its output until the process exits.

### Step ③ — copy the folder onto the phone

1. Unlock the phone, connect the cable, tap **Trust**. Keep it unlocked — Auto-Lock › Never.
2. In Explorer open **This phone › Internal Storage › DCIM**.
3. Drag the whole `iPhoneFlat` folder in. Do not open it and pick files — the folder *is* the album.

Nothing here needs a script: the dates are inside the files, the names are resolved, the junk is gone. MTP writes are slow — a few GB takes minutes — and a folder copy shows no useful progress. If the dialog looks stuck near the end it is still writing; do not unplug.

You get one album, a correct timeline interleaved by shooting date, and working thumbnails. File details will still report **created: today** — that is the media store's `date_added`, which nothing can backdate and nothing sorts by.

**The chat apps are fine**, contrary to what gets claimed. Tested after a plain Explorer copy, WeChat's and DingTalk's "send a photo" pickers ordered the library by shooting date exactly like the gallery. What piles them under today is a file that *arrives* with its timestamps already overwritten — which is what an MTP upload tool does when it resets mtime on write.

Adding a batch later: run ② on the new photos, repeat ③. The flattener never overwrites, so flattening into the same folder twice is safe.

### Repository layout

```text
Flatten-iPhonePhotos.ps1   step ② — one file, no dependencies
Pull-PhonePhotos.ps1       step ① — pull over WPD/MTP
build.ps1                  ps2exe build: -Target Flatten|Pull|All
assets\ifp_icon.ico        app icon, 7 frames 16–256 px
tools\                     companion binaries, not tracked
tools\README.md            which binary, from where, checksums
```

### Flatten parameters

| Parameter | Effect |
|---|---|
| `-Source <path>` | The exported folder. Omit it for the wizard. |
| `-Destination <path>` | Output folder. Defaults to `<source parent>\iPhoneFlat`. |
| `-Move` | Move instead of copy. Empties the source. Off by default. |
| `-DryRun` | Print the plan, write nothing. |
| `-SkipEdited` | Skip `IMG_E0001` edited copies when the original exists. |
| `-Dedupe` | Drop byte-identical duplicates (SHA256). Slow on large sets. |
| `-NoHeicConvert` | Copy the HEIC screenshots as they are. Conversion is **on by default**. |
| `-JpegQuality <1-100>` | Quality for that conversion. Default `95`, near-lossless for screenshots; `85`–`90` is smaller with softer text. |
| `-AllExtensions` | Copy every non-hidden file, not just known media types. |
| `-NoExif` | Skip the ExifTool verification, backfill and video date repair. The report is unaffected. |
| `-FillDate` | Write a capture date into files that have none, from their own modification time. Needs ExifTool. |
| `-FixCreated` | Set created and last-write of every output file to its capture time. |
| `-WithReport` | Write the CSV report. **Off by default.** |
| `-Report <path>` | Explicit CSV path; implies `-WithReport`. |
| `-Lang auto\|zh\|en` | UI language. |
| `-Yes` | Skip the confirmation prompt. |
| `-Open` | Open the output folder when finished. |

Interactive keywords stay ASCII in both languages: `Y` / `n`, and an empty line accepts the default path.

### Known limitations

- **`date_added` cannot be preserved.** Android records it when the file lands. It only shows up as "created" in file details, and nothing sorts by it.
- **Photos without EXIF depend on their file time.** Screenshots, chat images and app caches carry no capture time, so they cluster on the transfer date — until `-FillDate` writes in the moment they were saved. Only files whose mtime is itself broken *and* whose folder has no month stay dateless; `-WithReport` flags them as `HasExif = N`.
- **Live Photos lose their motion.** Xiaomi's "dynamic photo" is another format; the paired `.MOV` shows up as a separate video that looks like a duplicate.
- **HEIC passes through untouched — screenshots excepted.** Xiaomi reads `Main Still Picture`, not the `Format Range Extensions` profile iPhone screenshots use, so exactly those are converted (that is what `magick.exe` is for). Do not pre-convert camera photos: re-encoding triples their size, and if you must, carry the metadata with `exiftool -tagsfromfile`.
- **An iPhone has no drive letter.** It appears as a portable device (WPD/MTP), not as `E:`, so `Apple iPhone\Internal Storage` is not a valid `-Source` — that is why ① exists. MTP is also slow, and it rewrites mtime on write, which is why the video date has to be correct *before* the copy.
- **Rare device quirks.** iOS sometimes exposes a nameless entry the copier can never fetch (the script excludes it from the count instead of retrying the batch), and originals held only in iCloud arrive as 0 bytes until the phone downloads them.
- **The content check is format-level.** It catches `.AAE` full of JPEG but cannot tell one JPEG from another; a same-format shift is invisible without a second export to compare against.
- **Defaults.** Only known media extensions (RAW variants need `-AllExtensions`), no hashing (`-Dedupe` is opt-in, slow on tens of thousands of files), never overwrite. CJK column widths assume two terminal columns per glyph; rare fonts may shift a number column by one character.

### Disclaimer

This tool **copies** by default and never touches the source. The destructive paths are opt-in:

- `-Move` empties the source after a successful transfer — try `-DryRun` first.
- `-FillDate` is the only switch that writes inside a file, and only into the **copies in the destination**. Files that already have a capture date are never altered.
- Do not re-send these files through WeChat or QQ afterwards — re-encoding destroys the dates this tool preserved.
- Check a few old photos in the phone's timeline before deleting anything from the PC.

[↑ Back to top](#iphone-to-android-photos)

* * *

## 简体中文

[English](#english)

把 iPhone 的照片库搬到安卓手机上，让相册按**拍摄那天**排序，而不是按拷贝进来的那天。

### 整个流程就三步

```text
     iPhone ── USB ──► 电脑                              电脑 ── USB ──► 手机

① 拉取          Pull-PhonePhotos.ps1              D:\iPhoneRaw\202504_a\…
   把设备上的年月文件夹拷下来                      一个月一个文件夹，字节不动

② 摊平          Flatten-iPhonePhotos.ps1          D:\iPhoneFlat\
   合并成一个目录，顺便修日期                      单层、去重、日期修好

③ 交给手机      资源管理器拖拽                      \DCIM\iPhoneFlat\
   把这一个文件夹拷进手机                          一个相册，时间轴正确
```

① 和 ② 是本仓库自动化的部分，③ 不需要代码 —— 到那一步已经没什么可修的了。

- **先拉取。** MTP 是一次性的、还慢；中途断掉手上什么都没有。落到硬盘之后，后面每一步都能重跑、对比、核对。
- **摊平必须一次拿到整个库。** 文件名跨文件夹重复，垃圾要筛掉，日期必须写进**文件内部**。这些都不能一个文件夹一个文件夹地做，也不能等拷进手机之后补。
- **最后一步用资源管理器就够。** 目录已经摊平、日期已经在文件里，剩下的只是搬字节 —— 手机端不装任何东西。

### 快速开始

```powershell
.\Pull-PhonePhotos.ps1 -Destination D:\iPhoneRaw -All
.\Flatten-iPhonePhotos.ps1 D:\iPhoneRaw D:\iPhoneFlat -FillDate -FixCreated -Yes
# 然后插上手机，把 D:\iPhoneFlat 拖进它的 DCIM 目录
```

手上已经有导出好的目录？① 可以整个跳过 —— 摊平脚本接受任何文件夹，老式 `100APPLE` 和年月布局都认。

### 开始之前

Windows PowerShell 5.1 或 PowerShell 7。不需要管理员权限，也没有安装步骤 —— 两个脚本都是单文件。三个配套二进制放在 `tools\`，不进 git：

| 工具 | 从哪下载 | 用在哪 |
|---|---|---|
| `MediaDeviceCopier.exe` | <https://github.com/drittich/media-device-copier/releases> | **①**，不可省。已验证 v0.8.0；需要 [.NET 10 桌面运行时](https://dotnet.microsoft.com/download/dotnet/10.0) |
| `exiftool.exe` + `exiftool_files\` | <https://exiftool.org/> | **②**，读日期、补日期、修视频容器头。可选，但没有它体验会差很多 |
| `magick.exe` | <https://github.com/ImageMagick/ImageMagick/releases> | **②**，把手机打不开的 HEIC 截图转成 JPG。可选 |

```text
tools\
├── MediaDeviceCopier.exe
├── exiftool.exe
├── exiftool_files\
└── magick.exe
```

`ImageMagick-7.1.2-36-portable-Q16-x64.7z` 解开后**只留 `magick.exe`**；`exiftool(-k).exe` 改名为 `exiftool.exe`，`exiftool_files\` 放在它旁边。校验值和完整目录要求见 [`tools/README.md`](tools/README.md)。

查找顺序是 `PATH` → 脚本所在目录 → `.\tools\` → `.\_tools\`。找到哪个，运行时就明说一句，没找到则点名会跳过哪些步骤。两个脚本在任何路径下都停在「按任意键退出」—— 正常结束、取消、出错都停，没有关掉的开关。

#### 直接运行 .ps1

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Pull-PhonePhotos.ps1
```

不带参数就是向导：先问目录（支持拖拽），给一个默认值，再逐项问每个开关，动手前先把扫描结果列出来。**双击运行和手敲参数等价，不用记参数。**

#### 编译成 exe（可选）

```powershell
Install-Module ps2exe -Scope CurrentUser
.\build.ps1                 # Flatten-iPhonePhotos.exe
.\build.ps1 -Target Pull    # Pull-PhonePhotos.exe
.\build.ps1 -Target All     # 两个依次打；已存在的会跳过，-Force 重打
```

约一分钟。产物仍然需要旁边的 `tools\`。图标从 `assets\ifp_icon.ico` 内嵌（16–256 像素共 7 帧），`-IconPath` 可换；图标缺失会直接中断编译，不会悄悄产出没图标的 exe。

> `Install-Module` 报 405 或被网络挡？`.nupkg` 就是个 zip —— 解压到 `%USERPROFILE%\Documents\WindowsPowerShell\Modules\ps2exe\<版本>\`，再 `Import-Module ps2exe`。

### 第 ① 步 —— 把图库从手机拉下来

脚本先读设备上的文件夹清单（约半秒，不碰文件内容），把找到的年月全部列出来，再问要哪些：

```text
  设备上的年月
  --------------------------------------------------------------------
  2015   201507
  2016   201604  201605  201609  201610  201612
  2025   202501  202502  202503  202504  202505  202506  202507
         202508  202509  202510  202511(a,b)  202512
  --------------------------------------------------------------------
    共 52 个文件夹，49 个年月

  拉取范围（回车=全部；或输入 202504、202504,202505、2025、202504-202507）:
```

| 输入 | 含义 |
|---|---|
| 回车 / `all` | 找到的全部月份 |
| `202504` | 只拉这个月 |
| `202504,202505` | 多个月 |
| `202504-202507` | 一个区间 |
| `2025` | 整年 |

`(a,b)` 表示这个月在设备上分成了两个文件夹。每个选中的月份是一个批次，所以中断只影响正在跑的那一批 —— 而那一批下次从头重来。无人值守用 `-Months 202504,202505`，或 `-All` 全拿。

写自动化之前，三个开关的语义值得先确认：

- **`-Yes` 单独用就等于「全部月份」**，和 `-All` 一样。只想免交互、不要全量，就把 `-Months` 一起写上；脚本会打印它按哪种理解。
- **`-StartYear`（默认 2010）在正常路径也生效** —— 更早的年月不会进计划。
- **`-IncludeLegacy` 只覆盖 `100APPLE` / `101APPLE`。** DCIM 旁边其它厂商目录必须在 `-Months` 里点名。

**重试的批次从空目录开始。** 某一批中途断了，本地目录会被清空、整批重拉 —— 因为复制工具看到同名文件就跳过，半截文件本来会被永久跳过，于是这一批会顶着一张残图报出满额数字。想保留已传好的部分就加 `-KeepPartial`。

**数量够了不等于内容对了。** 实测过复制工具把一个文件的名字配到下一个文件的数据流上：250/250、每张体积正常，目录里却满是「`.AAE` 里装 JPEG」。每批落地后脚本会读每个文件的头几个字节和扩展名比对，对不上的按名字**一次只重取一个**；仍然对不上的写进 `_异常文件清单_YYYYMMDD.csv`。`-Audit` 回头查已落盘的内容而不重拉；`-NoVerify` 关掉整套检查。

**名字错了就改名，不要再取一遍。** iOS 确实会把 PNG 挂在 `.JPG` 名下（编辑过的截图，1125×2436）。再要一次回来的还是同样的字节，所以只要头字节能唯一确定扩展名（JPEG/PNG/GIF/TIFF）就直接改名，算作已修复。HEIC/MOV 和 plist 边车绝不靠猜改名 —— 它们可能对应不止一个扩展名。

**原图没出 iCloud 的，电脑这边怎么取都取不到。** 设备照样列着这个条目，工具照样算进总数，拿回来的永远是 0 字节。三个设置决定这事会不会发生：

| 位置 | 选什么 |
|---|---|
| 设置 › 照片 › **传输到 Mac 或 PC** | **保留原件** —— 选「自动」时转换失败会落成 0 字节 |
| 设置 › 照片 › iCloud | **下载并保留原件** —— 选「优化存储空间」时手机上只剩缩略图 |
| 数据线 | 点**信任**、保持解锁、直插机箱后置 USB 口而不过 hub |

脚本会先删掉重拉一次；重拉后仍是 0 字节的就不再算失败：空壳删掉、名字记进状态文件、这一批允许判定完成 —— 这样单个卡住的文件不会让同一个月反复清空重下。名字写进 `_iCloud待下载_YYYYMMDD.csv`，下次运行逐个重试。

#### 拉取脚本参数

| 参数 | 作用 |
|---|---|
| `-Destination <路径>` | 拉到哪个本地目录。省略则提问 |
| `-Months <写法>` | `202504` · `202504,202505` · `202504-202507` · `2025` · `all`，可混写 |
| `-All` | 设备上全部月份，不问月份 |
| `-OnlyYear <年份>` | 只拉一年，适合验证单个批次 |
| `-StartYear <年份>` | 进入计划的最早年份，默认 `2010` |
| `-IncludeLegacy` | 连老式的 `100APPLE` / `101APPLE` 一起拉 |
| `-Device <名称>` | 设备名，按列表里显示的原样写；跳过设备选择 |
| `-Source <目录>` | 设备内的目录，默认 `Internal Storage` |
| `-Force` | 重拉已标记完成的批次 —— 会先清空 |
| `-Audit` | 只校验和修复已落盘的内容，不拉新东西 |
| `-NoVerify` | 关掉 0 字节清理、内容校验和 iCloud 补取 |
| `-KeepPartial` | 保留没传完的批次，不清空 |
| `-Lang auto\|zh\|en` | 界面语言 |
| `-Yes` | 跳过最终确认 —— 单独用之前先看上面那段 |

#### 适用的 iOS 版本

| iOS | DCIM 子目录 | 在本仓库里 |
|---|---|---|
| 14.5 及更早 | `100APPLE`、`101APPLE`… | 名字里没有日期，要加 `-IncludeLegacy` |
| 14.6 | `2021_06` / `2021__06` | 不被识别成年月目录 —— 按老式处理 |
| 14.7 – 14.8 | 退回 `10xAPPLE` | 同上 |
| **15.0 及以后**（15 / 16 / 17 / 18，以及 26 系列） | `202504_a`、`202504_b`… | 月份列表、`-Months`、按月分批都按这个形态写 |

跨版本升级过的手机两种目录会同时存在：`-All` 只卷年月目录，要一起拿就再加 `-IncludeLegacy`。这些名字是手机通过 MTP/WPD 暴露时生成的，不是设备内部的真实结构 —— 换 AFC 看过去，同一个库的文件夹数量会完全不同。

### 第 ② 步 —— 摊平、修复

把文件合并到一个目录、重名一律加后缀而绝不覆盖、原始时间戳原样带过去、把手机打不开的那一类 HEIC 转成 JPG，并把安卓自己算不出来的日期写进文件。

#### 为什么原始目录不能直接放进手机

```text
DCIM/                      老式：按文件数量切分
├── 100APPLE/   约 1000 个文件，可能混着 2019 和 2024
├── 101APPLE/
└── …           几十个这种文件夹

Export/                    年月：按月份切分
├── 201507_a/
├── 202511_b/   末尾字母只是批次后缀
└── …           每月一到两个，十年约 130 个
```

安卓相册把**每一个文件夹都当成一个相册**，原样拷过去就得到四十个名字是读数的相册。另外两个坑更麻烦：

- **重名会悄悄覆盖。** 文件名从 `IMG_0001` 排到 `IMG_9999` 然后**从头绕回**，几万张必然重名 —— `IMG_0001.HEIC` 同时存在于 `100APPLE` 和 `103APPLE`。资源管理器会问要不要替换，选错一次那张就没了，事后发现不了。
- **垃圾文件会一起过来。** `.AAE` 编辑配方、`._IMG_…` AppleDouble 残渣（0 字节假图片）、`Thumbs.db`、`desktop.ini`。

#### 相册只认 EXIF，别的都不认

| 层次 | 存在哪 | 复制后还在吗 | 影响排序吗 |
|---|---|---|---|
| 文件名 | 目录项 | 在，除非重名 | **不影响** |
| mtime / ctime | 文件系统元数据 | mtime 在，`date_added` 不在 | 仅作兜底 |
| EXIF `DateTimeOriginal` | 文件内容里 | 只要没重新编码就在 | **影响，唯一真实信号** |

所以把重名文件改成 `IMG_0001_2.HEIC` 完全无害，而真正毁掉排序的只有重新编码 —— 微信、QQ、任何「发送前压缩」都会重写像素并丢掉 EXIF。关键在通道，不在文件名。

#### 按文件自己的时间回填日期

`-FillDate` 处理唯一一类自己救不了的文件：身上完全没有 `DateTimeOriginal` 的。写进去的是文件的**修改时间**，也就是当初拍下或存下的那一刻，从手机一路带过来的。

| 文件自己提供了什么 | 写入什么 |
|---|---|
| 本来就有 `DateTimeOriginal` | 什么都不写，一秒都不动 |
| 修改时间可用 | 原样采用，精确到秒 |
| 修改时间明显坏了（1990 年前，或未来） | 退回文件夹名里的年月，写 1 号 12:00 |
| 修改时间不可用、文件夹名也没日期 | 不写，在 CSV 里标出来 |

`exiftool` 会把命令行上的 `-TAG=value` 应用到所有文件、最后一个值生效，所以给不同文件传不同日期用普通参数或 `-@` argfile 都行不通。`-execute` 解开了这个限制：它把一次调用拆成多条独立命令，于是一个进程就能写一整批、每批 150 个、各写各自的日期。50 个不同日期实测 2.13 秒，逐个启动要 41.25 秒。

#### 视频的日期在容器里，不在文件系统里

安卓从文件开头的 `mvhd` atom 读视频日期。iPhone 拍的 `.MOV` 一定有；聊天软件、录屏、转码工具产出的 MP4 常常清零 —— 而 `0000:00:00 00:00:00` 不会被当成「没有日期」，它就是日期，于是这个视频被归到它落到手机上的那一天。

所以复制完成之后（前提是装了 ExifTool，加 `-NoExif` 会把这一步也关掉），脚本会用文件自身的修改时间把空的 `CreateDate` 补上。没有自己的开关：头部清零属于「文件坏了」，不是口味问题。头部本来就有日期的视频一个都不动，哪怕它和文件时间不一致。

| 视频自己提供了什么 | 处理方式 |
|---|---|
| 容器头有日期（iPhone 拍的 `.MOV` 都是） | 不动 |
| 头部清零、文件时间可用 | 把文件时间写进 `CreateDate` 和 `ModifyDate` |
| 头部清零、`tools\` 里没有 ExifTool | 跳过，并在运行中说明 |

顺序很关键：MTP 在文件落到手机的那一刻就改写 mtime，而容器头是文件内容的一部分，写进去的东西会跟着文件过去。

#### 修正「创建日期」

**创建日期**由在电脑上写文件的那个程序决定，所以 2015 年拍的照片也显示「今天」。`-FixCreated` 把拍摄时间同时写进创建时间和修改时间；已经复制过的文件同样会被修正，不需要删掉重来。

#### 向导实际做了什么

```text
[1/4] 源目录       识别布局并回报
[2/4] 输出目录     默认同级的 iPhoneFlat
[3/4] 选项         补日期 [Y/n] · 统一创建日期 [Y/n]
                   截图转 JPG [Y/n] → 质量 [95]
                   跳过编辑版 [y/N] · 去重 [y/N] · 移动 [y/N] · CSV [y/N]
[4/4] 扫描与计划 · 确认 · 传输 · 转码 · 校验
      回填 · 统一时间 · 视频日期 · 报表
```

每个开关都有对应提问，所以双击运行与手敲参数等价；方括号里大写的字母就是回车采用的答案，CSV 报表默认不生成。两道护栏无法关闭：已存在的目标文件**永不覆盖**，输出目录不允许位于源目录内部。

校验是最慢的只读环节。它把目录拆成十来次 ExifTool 读取而不是一次读完，这是进度条能动的前提 —— 一次读完时 ExifTool 会把输出攒到进程退出才吐出来。

### 第 ③ 步 —— 把文件夹拷进手机

1. 解锁手机，插上数据线，点**信任**。整个过程保持解锁 —— 自动锁定 › 永不。
2. 资源管理器打开 **此电脑 › <你的手机> › Internal Storage › DCIM**。
3. 把整个 `iPhoneFlat` 文件夹拖进去。不要点进去挑文件 —— **这个文件夹本身就是一个相册**。

这一步已经没什么值得写成脚本：日期在文件里，重名解决了，垃圾筛掉了。MTP 写入很慢 —— 几个 GB 要几分钟，而且文件夹复制没有像样的进度条；看着像卡在最后不动，它其实还在写，别拔线。

手机上会得到一个相册、按拍摄时间穿插的正确时间轴、以及能正常显示的缩略图。文件详情里的「创建时间」还是「今天」—— 那是媒体库的 `date_added`，谁也改不回去，但没有任何相册或选图界面拿它排序。

**微信、钉钉的选图界面是正常的**，与常见的说法相反。实测用资源管理器这样整文件夹拷进去之后，它们的「发送图片」界面跟系统相册一样按拍摄日期排。会让它们堆在今天的是**文件落地时自带时间就已经被改写** —— 这恰好是某些 MTP 上传工具干的事。

以后再补一批照片：对新照片重跑 ②，再重复 ③。摊平脚本永不覆盖，往同一个目录再摊一次是安全的。

### 仓库结构

```text
Flatten-iPhonePhotos.ps1   第 ② 步 —— 一个文件，无外部依赖
Pull-PhonePhotos.ps1       第 ① 步 —— 走 WPD/MTP 拉取
build.ps1                  两个脚本共用的编译脚本：-Target Flatten|Pull|All
assets\ifp_icon.ico        应用图标，16–256 像素共 7 帧
tools\                     配套二进制，不进 git
tools\README.md            哪个工具、从哪下载、怎么校验
```

### 摊平脚本参数

| 参数 | 作用 |
|---|---|
| `-Source <路径>` | 导出目录。省略则进入向导 |
| `-Destination <路径>` | 输出目录，默认「源目录上一级\iPhoneFlat」 |
| `-Move` | 移动而非复制，会清空源目录。默认关闭 |
| `-DryRun` | 只打印计划，不写文件 |
| `-SkipEdited` | 原图存在时跳过 `IMG_E0001` 编辑版 |
| `-Dedupe` | 丢弃字节级相同的重复文件（SHA256），大库较慢 |
| `-NoHeicConvert` | HEIC 截图原样复制。**转换默认是开的** |
| `-JpegQuality <1-100>` | 转换用的 JPG 质量，默认 `95`（对截图基本无损）；`85`–`90` 体积更小、文字略软 |
| `-AllExtensions` | 不按扩展名过滤，复制所有非隐藏文件 |
| `-NoExif` | 跳过校验、日期回填和视频日期修复，不影响报表 |
| `-FillDate` | 给没有拍摄时间的文件写入日期，取文件自身的修改时间。需要 ExifTool |
| `-FixCreated` | 把输出文件的创建时间和修改时间都设成拍摄时间 |
| `-WithReport` | 生成 CSV 报表。**默认关闭** |
| `-Report <路径>` | 指定 CSV 路径，给了就等于要求生成 |
| `-Lang auto\|zh\|en` | 界面语言 |
| `-Yes` | 跳过确认提示 |
| `-Open` | 结束后打开输出目录 |

交互环节的关键字两种语言下都保持 ASCII：确认用 `Y` / `n`，路径直接回车则接受默认值。

### 已知限制

- **`date_added` 无法保留。** 安卓在文件落到设备时记录它，只体现在「创建时间」上，没有相册或选图界面拿它排序。
- **没有 EXIF 的照片靠文件自己的时间补。** 截图、聊天图片、App 缓存没有拍摄时间，会堆在传输当天 —— 直到 `-FillDate` 把它们存下那一刻写进去。只有「修改时间本身坏了、文件夹名也没有月份」才真的补不上，`-WithReport` 会标成 `HasExif = N`。
- **实况照片会丢掉动效。** 小米的「动态照片」是另一套格式，配对的 `.MOV` 会作为独立视频出现，看起来像重复项。
- **HEIC 原样通过，截图是例外。** 小米只认 `Main Still Picture`，不认 iPhone 截图用的 `Format Range Extensions`，所以只把这一批转成 JPG（`magick.exe` 干这个）。相机照片不要提前转：重新编码体积涨两三倍，真要转就用 `exiftool -tagsfromfile` 带上元数据。
- **iPhone 没有盘符。** 它作为便携设备（WPD/MTP）出现，不是 `E:`，所以 `Apple iPhone\Internal Storage` 不能当 `-Source` —— 这正是 ① 存在的理由。MTP 还慢，而且写入时会重置 mtime，所以视频日期必须在复制**之前**就修对。
- **偶发的设备怪癖。** iOS 偶尔暴露一个没有名字、永远拷不出来的条目（脚本把它排除在应到数量外，而不是整批重试）；只存在 iCloud 的原图会一直是 0 字节，直到手机自己下载下来。
- **内容校验只到「格式」这一层。** 能抓出「`.AAE` 里装 JPEG」，但分不出两张 JPEG；同格式整体错位只有拿另一份导出做参照才看得出来。
- **默认行为。** 只处理已知媒体扩展名（RAW 变体要 `-AllExtensions`），不算哈希（`-Dedupe` 是可选项，几万张很慢），绝不覆盖。CJK 列宽按每字两列计算，少数字体可能偏一格。

### 免责

本工具默认是**复制**，不会修改源目录。有破坏性的路径都需要显式开启：

- `-Move` 在传输成功后清空源目录，先用 `-DryRun` 看一眼。
- `-FillDate` 是唯一往文件内部写东西的开关，而且只写**输出目录里的副本**；本来就有拍摄时间的文件一个字节都不会被改。
- 传完之后**不要**再用微信或 QQ 发送这些文件，重新编码会让保住的拍摄时间归零。
- 从电脑上删除任何东西之前，先在手机时间轴上核对几张老照片。

[↑ 回到顶部](#iphone-to-android-photos)

* * *

## License

MIT — see [LICENSE](LICENSE).
