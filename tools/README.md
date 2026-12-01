# tools/

Three companion binaries live here. They are **not committed** — download them
yourself from the official sources below and drop them in this folder.

这个目录放三个配套二进制。它们**不进 git**，请从下面的官方地址自行下载后放进本目录。

## What goes here

```text
tools\
├── MediaDeviceCopier.exe      pull photos off the iPhone (WPD / MTP)
├── exiftool.exe               read and backfill capture dates
├── exiftool_files\            exiftool's Perl runtime — required, do not skip
└── magick.exe                 convert HEIC screenshots to JPEG
```

| File | Used by | Required for |
|---|---|---|
| `MediaDeviceCopier.exe` | `Pull-PhonePhotos.ps1` | pulling photos off a connected iPhone |
| `exiftool.exe` + `exiftool_files\` | `Flatten-iPhonePhotos.ps1` | reading and backfilling capture dates (`-FillDate`), and repairing zeroed video container dates |
| `magick.exe` | `Flatten-iPhonePhotos.ps1` | converting the HEIC screenshots the phone cannot open |

`exiftool` is optional if you only want to flatten an existing folder: without
it the flattener still runs, it just cannot read or repair embedded dates —
including the video container dates, so an MP4 whose header was zeroed keeps
sorting under the day it was copied.

`magick.exe` is optional too, in the same sense: without it the HEICs are copied
untouched and the run says so — including the ones the phone will refuse to open.

只想要摊平已有目录时，`exiftool` 是可选的：没有它摊平照样能跑，只是读不到、也补不了内嵌日期 ——
包括视频容器里的日期，头部清零的 MP4 会一直排在「拷贝进来的那天」。

`magick.exe` 同样是可选的：没有它 HEIC 会原样复制并在运行中说明 —— 包括手机上打不开的那些。

## Download

### 1. MediaDeviceCopier

```text
https://github.com/drittich/media-device-copier/releases
```

Take `MediaDeviceCopier.exe` from the latest release. Verified working version
and checksum:

| | |
|---|---|
| Version | **v0.8.0** |
| File | `MediaDeviceCopier.exe` |
| Size | 813,768 bytes |
| SHA-256 | `70439c693d1b73b9b1917fb8b9808de5fc9b4dd271f445b171dd3f1f9450ba06` |

Check it after downloading:

```powershell
Get-FileHash .\tools\MediaDeviceCopier.exe -Algorithm SHA256
```

**v0.6.0 and newer need the .NET 10 desktop runtime**, which is a separate
install:

```text
https://dotnet.microsoft.com/download/dotnet/10.0
```

Pick **.NET Desktop Runtime 10.0 — Windows x64**. Without it the exe exits
immediately with a "framework not found" error. `dotnet --list-runtimes` shows
what you already have; look for `Microsoft.WindowsDesktop.App 10.x`.

**v0.6.0 及以上需要 .NET 10 桌面运行时**，要单独装。选 **.NET Desktop Runtime 10.0 —
Windows x64**。没装的话 exe 会立刻退出并报找不到框架。用 `dotnet --list-runtimes`
看已装了什么，找 `Microsoft.WindowsDesktop.App 10.x`。

> A note on versions: v0.5.1 is the last build that runs on .NET 9, but it lacks
> the device-enumeration retry that v0.8.0 added and crashes with `0x8007001E`
> on flaky USB connections. Prefer v0.8.0 plus the .NET 10 runtime.
>
> v0.5.1 是最后一个跑在 .NET 9 上的版本，但它没有 v0.8.0 新增的设备枚举重试，
> USB 连接不稳时会以 `0x8007001E` 崩溃。建议用 v0.8.0 加 .NET 10 运行时。

### 2. ExifTool

```text
https://exiftool.org/
```

Download the **Windows Executable** zip (verified: `exiftool-13.64_64.zip`),
then unpack it so the layout matches the tree above:

1. Rename `exiftool(-k).exe` to `exiftool.exe` — the parentheses are only a
   drag-and-drop trick, not part of the real name.
2. Keep `exiftool_files\` right beside it. `exiftool.exe` on its own does
   nothing; it needs that folder.
3. Confirm with `.\tools\exiftool.exe -ver` → should print `13.64`.

`exiftool_files\` 必须和 `exiftool.exe` 放在一起 —— 单独的 exe 跑不起来。

### 3. ImageMagick (`magick.exe`)

```text
https://github.com/ImageMagick/ImageMagick/releases
```

Only the HEIC → JPEG conversion needs this. Take the **portable, static** build
for Windows x64 — the file is named
`ImageMagick-7.1.2-36-portable-Q16-x64.7z` (12.2 MB) — and from inside the
archive keep **only `magick.exe`**; the other executables and config files in
there belong to the full suite and this script never touches them. Verified:

| | |
|---|---|
| Version | **ImageMagick 7.1.2-36 Q16 x64** |
| File kept | `magick.exe` (static, no DLLs beside it) |
| Size | 32,596,144 bytes |
| SHA-256 | `e57b41509ed6efdf2310091c73e213531bb95f726091beab7ccdf25ac0d7b976` |

`magick.exe` reports its own delegates; the line that matters is `heic`:

```powershell
.\tools\magick.exe -version
# Delegates (built-in): ... heic ... lcms ... jpeg ... tiff ... webp ...
```

That `heic` comes from libheif + libde265 compiled into the binary, which is why
this works on a machine that has never installed the Store's HEVC extension.
Nothing is installed, no registry key is written, and the file can sit next to
the script (or be deleted again) like any other tool here.

**Why not the Windows HEVC extension?** Because it is a per-machine Store
install that is not present everywhere; on a machine without it the system's
imaging stack cannot open a HEIC at all, so the conversion silently degraded to
a plain copy. One bundled binary behaves the same everywhere, and it decodes the
`Format Range Extensions` profile that Xiaomi's decoder rejects.

只有 HEIC → JPEG 转换需要它。取 **portable / static** 的 Windows x64 构建
（`ImageMagick-7.1.2-36-portable-Q16-x64.7z`，12.2 MB），解开后**只留 `magick.exe`** ——
包里其他 exe 和配置文件属于完整套件，本脚本一个都不碰。

`heic` 那一项来自编进二进制的 libheif + libde265，所以在一台从没装过商店版 HEVC 扩展的
机器上也能用。不安装任何东西、不写注册表，和本目录其他工具一样，放旁边即可、删掉也行。

**为什么不用 Windows 那个 HEVC 扩展？** 因为它是「一台机器一次」的商店安装，不是每台都有；
没装的机器上系统图像栈根本打不开 HEIC，转换会静默退化成原样复制。一个自带的二进制在哪都
一样，而且认得出小米拒绝的 `Format Range Extensions` 档位。

> Licence note if you redistribute: ImageMagick itself is under the ImageMagick
> licence, but the portable build links x265 (GPL) for HEIC *encoding*. This
> script only ever decodes, so keeping the binary out of your repo — as
> `tools/` already does — is the simplest arrangement.
>
> 再分发时的许可提醒：ImageMagick 本身是 ImageMagick 许可，但这个 portable 构建为了
> HEIC **编码**链了 x265（GPL）。本脚本只解码，所以像 `tools/` 现在这样把二进制留在仓库外
> 是最简单的做法。

## Where else the scripts look

All three tools are searched in the same order, so you can keep the binaries
outside the checkout if you prefer:

```text
PATH  →  script folder  →  .\tools\  →  .\_tools\
```

1. `PATH`
2. the folder holding the `.ps1`
3. `.\tools\` — this folder
4. `.\_tools\`

## Troubleshooting

| Symptom | Cause |
|---|---|
| `MediaDeviceCopier.exe` exits with no output | .NET 10 desktop runtime missing |
| `exiftool.exe` prints a Perl error and quits | `exiftool_files\` not beside it |
| Script says the tool was not found | binary is not in any of the four locations above |
| Script says "no usable ImageMagick" | `magick.exe` missing, or the copy is truncated — `magick -version` must print a version |
| HEIC conversion is skipped but `magick.exe` is there | it sits in a subfolder the lookup does not know about; `tools\` and `tools\ImageMagick\` are the two it checks |
| Device shows fewer folders than expected | an Apple driver package is intercepting USB — see the main README |

中文对照：

| 现象 | 原因 |
|---|---|
| `MediaDeviceCopier.exe` 一闪就退、无输出 | 缺 .NET 10 桌面运行时 |
| `exiftool.exe` 报 Perl 错误后退出 | `exiftool_files\` 没和它放在一起 |
| 脚本提示找不到工具 | 二进制不在上面四个位置中的任何一个 |
| 脚本提示「没有可用的 ImageMagick」 | `magick.exe` 没放进来，或者那份没下完整 —— `magick -version` 必须能打出正常版本号 |
| `magick.exe` 明明在，转换却被跳过 | 放到了查找路径不认识的子目录；只认 `tools\` 和 `tools\ImageMagick\` 两处 |
| 设备枚举出的文件夹比预期少 | 有 Apple 驱动包在拦 USB，见主 README |
