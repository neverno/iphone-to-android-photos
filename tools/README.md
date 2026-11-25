# tools/

Two companion binaries live here. They are **not committed** — download them
yourself from the official sources below and drop them in this folder.

这个目录放两个配套二进制。它们**不进 git**，请从下面的官方地址自行下载后放进本目录。

## What goes here

```text
tools\
├── MediaDeviceCopier.exe      pull photos off the iPhone (WPD / MTP)
├── exiftool.exe               read and backfill capture dates
└── exiftool_files\            exiftool's Perl runtime — required, do not skip
```

| File | Used by | Required for |
|---|---|---|
| `MediaDeviceCopier.exe` | `Pull-PhonePhotos.ps1` | pulling photos off a connected iPhone |
| `exiftool.exe` + `exiftool_files\` | `Flatten-iPhonePhotos.ps1` | reading and backfilling capture dates (`-FillDate`) |

`exiftool` is optional if you only want to flatten an existing folder: without
it the flattener still runs, it just cannot read or repair embedded dates.

只想要摊平已有目录时，`exiftool` 是可选的：没有它摊平照样能跑，只是读不到、也补不了内嵌日期。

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

## Where else the scripts look

Both scripts search in the same order, so you can keep the binaries outside the
checkout if you prefer:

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
| Device shows fewer folders than expected | an Apple driver package is intercepting USB — see the main README |

中文对照：

| 现象 | 原因 |
|---|---|
| `MediaDeviceCopier.exe` 一闪就退、无输出 | 缺 .NET 10 桌面运行时 |
| `exiftool.exe` 报 Perl 错误后退出 | `exiftool_files\` 没和它放在一起 |
| 脚本提示找不到工具 | 二进制不在上面四个位置中的任何一个 |
| 设备枚举出的文件夹比预期少 | 有 Apple 驱动包在拦 USB，见主 README |
