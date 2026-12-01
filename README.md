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

This tool flattens everything into one folder, resolves every name clash by appending a suffix instead of overwriting, and carries the original timestamps across. Along the way it also converts the one class of HEIC that the phone refuses to open — screenshots — to JPEG, and fills in the dates Android cannot find on its own.

There is one gap, though. Files that carry no capture time of their own — screenshots, images saved out of chat apps, app caches — have nothing for the gallery to sort by. But their **file modification time is still the moment they were taken or saved**: the phone hands it over on export, and this tool carries it across the copy untouched. `-FillDate` writes that time into the file as the capture date, so those files return to the real timeline instead of piling up on the day you migrated.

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

### Backfilling dates from the file's own time

`-FillDate` covers the one case nothing else can: a file with no `DateTimeOriginal` at all. What it writes is the file's **own modification time** — the moment the shot was taken or the image was saved, carried over from the phone.

| What the file offers | What gets written |
|---|---|
| Already has `DateTimeOriginal` | Nothing. Untouched, down to the second. |
| A usable mtime | That mtime as-is, down to the second |
| mtime plainly broken (before 1990, or in the future) | The year-month folder name, 1st at noon — the only case where the folder is consulted |
| No usable mtime and a dateless folder (`100APPLE`) | Nothing. Flagged in the CSV for manual repair. |

Two details worth knowing:

- **exiftool applies `-TAG=value` to every file on the command line, and the last value wins.** Passing a different date per file does not work — it silently writes the same date to all of them, and an `-@` argfile behaves identically. `-execute` is what lifts that limit: it splits one invocation into independent commands, so a single process writes a whole batch with a different date per file, 150 files at a time. Measured on 50 distinct dates: 2.13 s in one process against 41.25 s when exiftool is launched once per file.
- **The folder name is a fallback, never the primary source.** It only supplies a month, so it is used solely for the rare file whose timestamp is obviously unusable. Everything else keeps its exact second.

### Video dates live inside the file, not beside it

Photos and videos are not dated the same way, and this is where a migration quietly goes wrong. Android reads a clip's date from the container header — the `mvhd` atom near the start of the file — and never from the file system. A `.MOV` written by the iPhone carries a proper timestamp there. MP4s that came out of a chat app, a screen recorder or a converter often leave that field zeroed, and `0000:00:00 00:00:00` is not treated as "no date": it is the date, so the clip is filed under the day it landed on the phone.

So after the copy — and only when ExifTool is present (`-NoExif` turns the whole date stage off, including this one, unless `-FillDate` is also given) — the tool scans the videos in the output folder and fills an empty `CreateDate` from the file's own modification time. Same reasoning as `-FillDate`, but automatic: there is no switch of its own, because a clip with a zeroed header is broken rather than a matter of taste. A clip whose header already carries a date is never touched, even when that date disagrees with its file time.

The ordering matters. MTP rewrites the modification time the moment the file lands on the phone, so after that the mtime is "today" and the last correct date is gone. The container header, by contrast, travels inside the file — whatever is written here survives the copy.

| What the clip offers | What happens |
|---|---|
| Container header has a date (every iPhone `.MOV`) | Nothing. Left exactly as it is. |
| Header zeroed (`0000:00:00 00:00:00`), file time usable | The file time is written into `CreateDate` and `ModifyDate` |
| Header zeroed, no ExifTool in `tools\` | Nothing — the step is skipped and the run says so |

The result card reports both counts: *videos dated* and, separately, failures. A failure here is worth reading — it means those clips will show up on the phone under today's date.

### Fixing the "created" date

Explorer shows three dates, and after a plain copy one of them is wrong: **created** is set by whatever wrote the file on the PC, so a photo pulled off a phone reads "today" even when it was shot in 2015. `-FixCreated` stamps the capture time into both the Windows created time and the last-write time, so the two agree and the file stops looking like it was made on the migration day. Files that were already copied are fixed too — you do not have to delete anything and start over.

One honest limit: this is a file-system attribute. Android's gallery keeps its own `date_added`, recorded when the file first appears on the device, and nothing can backdate it. It does not drive sorting — EXIF does — so the timeline stays correct either way.

### Workflow

```
[1/4] Source          Pick the exported folder, layout detected and reported back
                      ("Found 42 year-month folders: 201507_a ... 202611_b")
[2/4] Destination     Defaults to <source parent>\iPhoneFlat, press Enter to accept
[3/4] Options         Asked one by one, Enter takes the bracketed default:
                      backfill dates [Y/n] · fix created date [Y/n]
                      screenshots to JPG [Y/n] → JPEG quality [95]
                      skip edited [y/N] · dedupe by content [y/N] · move instead of copy [y/N]
                      CSV report [y/N]
[4/4] Scan and plan   Filter junk, apply the chosen options, resolve name clashes
      Confirm         Card view of what is about to happen
      Transfer        Copy with all three timestamps carried across
      Convert         HEIC screenshots the phone cannot open → JPEG, capture date carried over
      Verify          Optional ExifTool pass (chunked, with a progress bar), flags files with no capture date
      Backfill        With -FillDate, write each file's own time in as the capture date
      Fix created     With -FixCreated, set created and last-write to the capture time
      Video dates     Fill a zeroed container date from the file's own time (automatic)
      Report          Only with -WithReport: photo-report.csv, filter HasExif = N
```

The options step exists so a double-click run is equal to a hand-typed one: every switch has a prompt, and the safe answer is the default. The bracket shows which letter Enter takes — `[Y/n]` means Enter is yes, `[y/N]` means Enter is no. `-FillDate` is offered on every layout, because the date comes from the file itself, not from the folder name. The CSV report is **off by default** — it is a repair aid, and once the dates are right it is only one more file sitting in the output folder.

Two safeguards are built in and cannot be disabled: an existing target file is **never** overwritten, and the output folder may not sit inside the source tree.

The Verify step is the slowest read-only part — a few thousand files take a minute or more. It reads the folder in about a dozen ExifTool passes rather than one, which is what lets the progress bar move: inside a single pass ExifTool buffers its output until the process exits, so a one-pass scan has nothing to report until it is already done. The price is a fraction of a second per pass. It only reads the files in the plan, not everything already sitting in the output folder.

The backfill is not one launch per date any more. `-execute` splits a single ExifTool invocation into independent commands, so one process writes a whole batch with a different date per file. Measured on 400 distinct dates: 17 s against about five and a half minutes for the old per-date loop.

### Pulling off the phone

`Pull-PhonePhotos.ps1` reads the folder list off the device first — about half a second, no file contents touched — prints every month it found, then asks which ones to take:

```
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

Accepted forms:

| Input | Meaning |
|---|---|
| Enter / `all` | every month found |
| `202504` | that month only |
| `202504,202505` | several months |
| `202504-202507` | a range |
| `2025` | the whole year |

`(a,b)` marks a month split across two folders on the device. Each selected month becomes one batch, so an interrupted run only costs you the batch in flight — and that one restarts from scratch next time. For unattended use, pass `-Months 202504,202505` to skip the prompt, or `-All` to take everything; a non-interactive run with no arguments also defaults to everything.

Three things about the switches are worth knowing before you script around them:

- **`-Yes` is not just "don't ask".** With no `-Months` / `-OnlyYear` / `-All` alongside it, it means every month on the device — exactly like `-All`. Add `-Months` when you want silence without the full sweep; the script prints which of the two it assumed.
- **`-StartYear` (default 2010) applies to the normal path too**, not only the year-by-year fallback: months older than it are dropped from the list and never enter the plan.
- **`-IncludeLegacy` only covers the old `100APPLE` / `101APPLE` DCIM names.** Any other non-`YYYYMM_x` folder sitting next to DCIM (`Downloads`, `PhotoData`, whatever the vendor left there) has to be named explicitly with `-Months`; `-All` alone will not sweep it up.

**Every attempt starts from an empty folder.** If a batch dies mid-transfer, its local folders are wiped and the whole batch is pulled again — even when only the last file was missing. That is the only way the counts mean anything: the copier skips anything whose name already exists, so a half-written file would otherwise be skipped forever and the batch would report a full count sitting on top of a truncated photo. `-KeepPartial` turns the wipe off, if you would rather keep what already arrived and accept that risk.

**A full count is not proof of the right content.** When the copier walks several files in one pass it has been observed pairing one file's name with the next file's bytes: a batch can report 250/250, every file can be the right size, and the folder still holds `.AAE` files full of JPEG, `.HEIC` files full of the XML sidecar, `.JPG` files full of HEIC data. After a batch lands the script reads each file's first bytes and compares them with what the extension promises. Anything that does not match is re-fetched **one file at a time** by name, checked again, and only then swapped in. Whatever still does not match goes into `_异常文件清单_YYYYMMDD.csv` and is called out in the summary instead of being counted as done.

Because "done" is decided by counting, a batch that is complete but wrong would never be looked at again on a normal run. `-Audit` re-checks everything already on disk (honouring `-Months`) and repairs it without pulling whole batches. `-NoVerify` turns off the zero-byte sweep, the content check and the iCloud retry.

**A wrong name is fixed by renaming, not by re-fetching.** iOS does hand out a PNG under a `.JPG` name — an edited screenshot is the usual case (1125×2436, PNG bytes, no JPEG anywhere). Asking the device for that name again returns the same bytes, so re-fetching can never help. When the content is a format whose first bytes pin down exactly one extension (JPEG, PNG, GIF, TIFF), the script renames the file to match and counts it as fixed. Nothing is renamed when the target name already exists — that means the correctly-named copy is already there and the wrong-named one is a duplicate, which is reported instead so you can decide. HEIC/MOV (`ftyp`) and plist sidecars are never renamed by guess: each could be two different things.

**A file whose original never left iCloud cannot be fetched at all.** Some photos sit on the phone as a thumbnail only: the original was uploaded to iCloud and evicted locally. The device still lists the entry, the copier still counts it, and what arrives is 0 bytes — on every attempt, because there is nothing on the phone to hand over. Three settings decide whether this happens at all:

| Where | What | Pick |
|---|---|---|
| Settings > Photos > **Transfer to Mac or PC** | the format handed to a PC | **Keep Originals**. On "Automatic" iOS converts HEIC to JPG first, and a failed conversion lands as a 0-byte file |
| Settings > Photos | iCloud storage policy | **Download and Keep Originals**. On "Optimize iPhone Storage" the originals stay in iCloud and only thumbnails remain on the phone |
| The cable itself | trust and USB | Tap **Trust** and enter the passcode when asked; keep the phone unlocked (Auto-Lock → Never is easiest); plug into a rear USB port rather than a hub or extension |

The script makes one delete-and-re-pull attempt first. Anything *still* 0 bytes after that is not a transfer problem, so it stops treating it as a failure: the empty shell is deleted (the copier would skip that name forever), the name goes into the state file, and the batch is allowed to finish. That is what ended the loop where a few stuck files wiped and re-downloaded the same month on every run. The summary then reports how many files are waiting on iCloud, writes them to `_iCloud待下载_YYYYMMDD.csv`, and prints the settings above. On the next run, before deciding there is nothing left to do, the script retries exactly those names one process per file — so once the phone has downloaded the originals, one re-run fills them in without pulling a single month again.

#### Pull parameters

| Parameter | Effect |
|---|---|
| `-Destination <path>` | Where the months land. Omit it and the script asks. |
| `-Months <spec>` | `202504` · `202504,202505` · `202504-202507` · `2025` · `all`, or a mix of those |
| `-All` | Every month on the device, no month prompt |
| `-OnlyYear <year>` | One year only — handy for testing a single batch |
| `-StartYear <year>` | Oldest year that enters the plan. Default `2010` |
| `-IncludeLegacy` | Also take the old `100APPLE` / `101APPLE` folders |
| `-Device <name>` | Device name exactly as listed; skips the device picker |
| `-Source <folder>` | Folder inside the device. Default `Internal Storage` |
| `-Force` | Re-pull batches already marked done — they are wiped first |
| `-Audit` | Re-check and repair what is already on disk; pulls nothing new |
| `-NoVerify` | Turn off the zero-byte sweep, the content check and the iCloud retry |
| `-KeepPartial` | Keep a half-finished batch instead of wiping it before the next attempt |
| `-Lang auto\|zh\|en` | UI language |
| `-Yes` | Skip the final confirmation — read the `-Yes` caveat above before using it alone |

#### Which iOS versions this covers

The month folders the picker is built around are a relatively recent thing:

| iOS | DCIM subfolders | What it means here |
|---|---|---|
| up to 14.5 | `100APPLE`, `101APPLE`, `102APPLE`… | No date in the name. Needs `-IncludeLegacy`; dates come from EXIF only |
| 14.6 | `2021_06` / `2021__06` (year, underscores, month) | A short-lived experiment — reverted two releases later |
| 14.7 – 14.8 | back to `10xAPPLE` | As above |
| **15.0 and later** (15 / 16 / 17 / 18, the 26 line) | `202504_a`, `202504_b`… | What the month list, `-Months`, `-OnlyYear` and the per-month batches assume |

Two things follow:

- **iOS 14.6 is the odd one out.** It used year + underscores + month with no `_a` letter suffix, so it is *not* recognised as a month folder. Treat that device as legacy: `-IncludeLegacy`, and don't expect a month list.
- **A phone upgraded across the boundary has both layouts at once.** Old photos stay in the `100APPLE` folder they were written to; new ones go into a month folder. `-All` sweeps only the month folders — add `-IncludeLegacy` to take the old ones in the same run.

These names are generated by what the phone exposes over MTP/WPD, not by the on-device layout — which is why the same library can look completely different (and much shorter) when read over AFC instead.

### Getting started

Requires Windows PowerShell 5.1 or PowerShell 7. No administrator rights, no Hyper-V. The flattener uses two optional binaries from `tools\`: ExifTool (dates, including the video container repair) and ImageMagick's `magick.exe` (the HEIC → JPEG conversion). Without them it still runs — it just skips those two capabilities and says so. The puller needs a third, `MediaDeviceCopier.exe`, and that one is not optional.

ExifTool is looked up on `PATH`, next to the script, in `tools\`, and in the current folder. Whichever it finds, the run says so in one line — `ExifTool 13.64 found: <full path>` in green, or a warning naming the two steps that will be skipped. In wizard mode that line appears at the `[3/4]` options step, before the two date questions are asked; with arguments on the command line it appears at the verification step. Nothing is printed twice, and a run that needs no ExifTool prints nothing about it.

Both scripts **always** pause with `Press any key to exit`: on success, on a cancellation, and inside the error handler. Double-clicking, right-click → *Run with PowerShell*, and running from a terminal all end the same way — the window stays until you press a key. There is no opt-out switch: pipe input into a wrapper if you need it unattended.

#### Companion tools

None of the three binaries is committed: exiftool is ~36 MB of Perl plus DLLs, `magick.exe` is a 32 MB static build of ImageMagick, and `MediaDeviceCopier.exe` ships on GitHub Releases with its own version cadence. Download them yourself from the official sources and drop them into `tools\`:

| Tool | Download from | Notes |
|---|---|---|
| `MediaDeviceCopier.exe` | <https://github.com/drittich/media-device-copier/releases> | v0.8.0 verified. Needs the **.NET 10 desktop runtime** — <https://dotnet.microsoft.com/download/dotnet/10.0> |
| `exiftool.exe` + `exiftool_files\` | <https://exiftool.org/> | Take the Windows Executable zip, rename `exiftool(-k).exe` to `exiftool.exe`, keep `exiftool_files\` beside it |
| `magick.exe` | <https://github.com/ImageMagick/ImageMagick/releases> | `ImageMagick-7.1.2-36-portable-Q16-x64.7z`; keep **only `magick.exe`** from it. Only needed for the HEIC → JPEG conversion |

```text
tools\
├── MediaDeviceCopier.exe
├── exiftool.exe
├── exiftool_files\
└── magick.exe
```

See [`tools/README.md`](tools/README.md) for checksums, the exact folder layout, and the errors each missing piece produces.

Both scripts search in the same order — `PATH`, the script's own folder, `.\tools\`, `.\_tools\` — so you can keep the binaries outside the checkout if you prefer.

#### Option 1: run the script directly

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Flatten-iPhonePhotos.ps1

# force the English UI
powershell -NoProfile -ExecutionPolicy Bypass -File .\Flatten-iPhonePhotos.ps1 -Lang en
```

Run it with no arguments and you get the interactive wizard: it asks for the source folder (drag and drop works — quotes and the `& ` prefix are stripped automatically), offers a default destination, then asks about each switch one by one — backfill dates, fix the created date, convert the HEIC screenshots the phone cannot open (and at what JPEG quality), skip edited, dedupe by content, move instead of copy, write the CSV report — and only then shows what it found and asks for confirmation. **A double-click run can therefore do everything the command line can; there is no parameter to memorise.**

The window itself is dressed up as well: the title bar reads `iPhone Photos Flattener vX.Y.Z` instead of the full path to the exe, the console opens at a fixed size with a deep scrollback buffer, and it lands centred on the primary screen. Centring needs one Win32 call; if a policy blocks it the window simply opens uncentred and everything else still works.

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

The same script packages the puller, and one run can do both:

```powershell
.\build.ps1 -Target Pull     # Pull-PhonePhotos.exe
.\build.ps1 -Target All      # both, one after the other
```

`-Target` defaults to `Flatten`, so `.\build.ps1` on its own keeps doing what it always did. Pull declares no version constant of its own, so its number comes from the spec table near the top of `build.ps1`; Flatten's is read from `$script:AppVersion` in the source file. With `-Target All`, an exe that already exists is skipped instead of aborting the run — add `-Force` to rebuild both.

The exe also carries an app icon, embedded from `assets\ifp_icon.ico` — 7 frames from 16 to 256 px, so Explorer, the taskbar and Alt-Tab all get a sharp version instead of a blurry upscale. Rebuilding for a different icon is one switch:

```powershell
.\build.ps1 -IconPath C:\path\to\your.ico
```

A missing icon aborts the build with a clear message rather than quietly producing an icon-less exe, and the build reports how many frames actually landed in the binary.

No `requireAdministrator` manifest is embedded on purpose: nothing here needs elevation, and triggering UAC for a file copy only teaches people to click through prompts.

> If `Install-Module` returns 405 or is blocked by the network: `ps2exe.<version>.nupkg` is just a zip. Download it, extract, and drop the contents into `%USERPROFILE%\Documents\WindowsPowerShell\Modules\ps2exe\<version>\`, then `Import-Module ps2exe`.

### Repository layout

```
Flatten-iPhonePhotos.ps1    the flattener — one file, no dependencies
Pull-PhonePhotos.ps1        pull photos off a connected iPhone (WPD / MTP)
build.ps1                   ps2exe build for either script: -Target Flatten|Pull|All
assets\ifp_icon.ico         app icon, 7 frames from 16 to 256 px
tools\                      companion binaries, not tracked — see tools\README.md
tools\README.md             which binary to download, from where, checksums
README.md
LICENSE
```

Only source is tracked; `*.exe` is generated by `build.ps1` and stays out of the repo. Everything else is tracked apart from the downloaded binaries under `tools\`.

### Parameters

| Parameter | Effect |
|---|---|
| `-Source <path>` | The exported folder. Omit it to get the wizard. |
| `-Destination <path>` | Output folder. Defaults to `<source parent>\iPhoneFlat`. |
| `-Move` | Move instead of copy. Empties the source folder. Off by default. |
| `-DryRun` | Print the plan, write nothing. |
| `-SkipEdited` | Skip `IMG_E0001` edited copies when the original exists. |
| `-Dedupe` | Drop byte-identical duplicates (SHA256). Slower on large sets. |
| `-NoHeicConvert` | Copy the HEIC screenshots as they are instead of converting them to JPEG. Conversion is **on by default**. |
| `-JpegQuality <1-100>` | JPEG quality for that conversion. Default `95` — essentially lossless for screenshots; `85`–`90` is smaller with slightly softer text. |
| `-AllExtensions` | Copy every non-hidden file, not just known media types. |
| `-NoExif` | Skip the ExifTool verification, the date backfill and the video date repair. Does not affect the report. |
| `-FillDate` | Write a capture date into files that have none, taken from the file's own modification time. Requires ExifTool; skipped without it. |
| `-FixCreated` | Set the created and last-write time of every output file to its capture time, so Explorer stops showing the migration day. |
| `-WithReport` | Write the CSV report to the default path. **Off by default.** |
| `-Report <path>` | Explicit CSV report path. Passing it implies `-WithReport`. |
| `-Lang auto\|zh\|en` | UI language. `auto` follows the system locale. |
| `-Yes` | Skip the confirmation prompt, for automation. |
| `-Open` | Open the output folder when finished. |

Interactive keywords stay ASCII in both languages: `Y` / `n` for confirmations, an empty line accepts the default path.

### Known limitations

- **`date_added` cannot be preserved.** Android records it when the file lands on the device. Nothing can backdate it, and nothing needs to — sorting does not use it.
- **Photos without EXIF depend on their file time.** Screenshots, chat images and app-cache images carry no capture time at all, so they cluster on the transfer date. Their file modification time, however, still holds the moment they were taken or saved, and `-FillDate` writes it in to the second. This works on any layout. The only files left without a date are those whose mtime is itself broken and whose folder carries no month — for those the CSV report (`-WithReport`, filter `HasExif = N`) is all you get, and assigning dates is a manual decision.
- **Live Photos lose their motion.** Xiaomi's "dynamic photo" is a different format. The paired `.MOV` arrives as a separate video and shows up as a duplicate in the gallery. Use `-SkipEdited`-style filtering or delete the `.MOV` files by hand if that bothers you.
- **HEIC is passed through untouched — except screenshots.** Xiaomi and HyperOS read HEIC natively, but only the `Main Still Picture` profile. iPhone screenshots use `Format Range Extensions`, which the phone's decoder rejects, so exactly those are converted to JPEG (that is what `magick.exe` is for) and the rest are left alone. `-NoHeicConvert` turns that off; `-JpegQuality` sets the quality. Do not pre-convert the camera photos yourself: re-encoding them triples their size, and if you do convert anything by hand, carry the metadata over with `exiftool -tagsfromfile` or the dates go with it.
- **Video dates live in the container, not in the file system.** Photos sort by EXIF; videos sort by the `mvhd` atom inside the file. A `.MOV` from the iPhone always has one, but an MP4 that came out of a chat app, a screen recorder or a converter often has it zeroed, and a zeroed header reads as a real date — the clip lands under the day it arrived. The tool fills those from the file's own modification time (only when ExifTool is present), but nothing outside this tool does: copy such a clip to the phone with Explorer and it will show up as today.
- **Time zone offsets.** iPhone records an offset alongside the capture time. If the gallery shows times shifted by a few hours, that is the offset being reinterpreted — dates stay correct, so sorting is unaffected.
- **An iPhone has no drive letter.** A plugged-in iPhone shows up as a portable device (WPD/MTP) under `This PC`, not as `E:` or similar. That namespace is served by the shell rather than the file system, so `Apple iPhone\Internal Storage` is not a valid `-Source` — the script will report it as a missing folder. Drag `Internal Storage` out to a local disk first and point the script at that drop, then copy the result to the phone. MTP is also slow: expect minutes per few GB.
- **MTP resets mtime on the way into the phone.** Copying to the device via USB rewrites the file modification time. Photos do not care — their date is in EXIF, which is untouched. Videos do: their date is in the container header, which is also untouched, so a clip that carries one is fine and a clip whose header is zeroed needs it filled in here first (the tool does that automatically). Either way, do not pre-fix mtime for the phone — the copy overwrites it.
- **A DCIM entry occasionally has no name.** iOS sometimes exposes an entry with no name at all. The copier counts it in `Copying N files` and then reports `FAILED (device object has no name)`: it can never be fetched, so the batch looks one short forever and used to be wiped and re-downloaded on every run. The script now recognises such entries, excludes them from the expected count and mentions them once instead of retrying the whole batch.
- **Originals held only in iCloud must be downloaded by the phone first.** No switch, retry or cable makes a PC pull an original the phone keeps as a thumbnail. The script does detect the case — 0 bytes that survive a re-pull — records the names and retries them next run, but the actual download happens on the phone, in the Photos app, after "Download and Keep Originals" is set. Expect a few dozens of such files on a large library that was never fully downloaded.
- **The content check is format-level.** It compares a file's first bytes with what the extension promises, so it catches `.AAE` full of JPEG, `.HEIC` full of XML, `.JPG` full of HEIC data. It cannot tell one JPEG from another: the copier's batching bug has also been seen shifting same-format files by one position, and that is invisible without a second export to compare against. If you keep an older export, compare file sizes first — a shifted JPEG carries its neighbour's size, which is a one-minute check over the whole tree.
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

本工具把所有文件拉平到一个目录，重名一律加后缀而绝不覆盖，并把原始时间戳原样带过去。顺手还做两件事：把手机打不开的那一类 HEIC（截图）转成 JPG，以及补上安卓自己找不到的日期。

但有一类文件是例外：那些自己不带拍摄时间的 —— 截图、聊天软件里存的图、App 缓存 —— 相册没有任何东西可以拿来排序。可它们的**文件修改时间仍然是当初拍下或存下的那一刻**：导出时手机原样给出，本工具复制时又显式保留了它。`-FillDate` 做的就是把这个时间写进文件、当成拍摄时间，于是它们回到真实的时间线上，而不是全挤在迁移当天。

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

### 按文件自己的时间回填日期

`-FillDate` 专门处理唯一一类自己救不了的文件：身上完全没有 `DateTimeOriginal` 的。写进去的是文件的**修改时间** —— 也就是当初拍下或存下的那一刻，从手机一路带过来的。

| 文件自己提供了什么 | 写入什么 |
|---|---|
| 本来就有 `DateTimeOriginal` | 什么都不写，一秒都不动 |
| 修改时间可用 | 原样采用，精确到秒 |
| 修改时间明显坏了（1990 年之前，或落在未来） | 退回文件夹名里的年月，写 1 号 12:00 —— 只有这一种情况才会去看文件夹 |
| 修改时间不可用、文件夹名也没日期（`100APPLE`） | 不写。在 CSV 里标出来，由你手工补 |

两个值得知道的细节：

- **exiftool 会把命令行上的 `-TAG=value` 应用到所有文件，最后一个值生效。** 给不同文件传不同日期是行不通的，它会静默地把所有文件写成同一个日期；改用 `-@` argfile 也是一样的结果。真正解开这个限制的是 `-execute`：它把一次调用拆成多条独立命令，于是一个进程就能写一整批、每个文件各自的日期，每批 150 个。50 个不同日期实测 2.13 秒，逐个启动则要 41.25 秒。
- **文件夹名只是兜底，永远不是主要依据。** 它最多给出一个月份，所以只在极少数时间戳明显不可用的文件上才会用到。其余文件的时间都精确到秒。

### 视频的日期在文件里面，不在旁边

照片和视频的日期不是一个机制，迁移出问题多半出在这里。安卓从容器头（文件开头的 `mvhd` atom）读视频日期，从不看文件系统。iPhone 自己写的 `.MOV` 头部有正常时间；聊天软件、录屏、转码工具产出的 MP4 常常把这个字段留空，而 `0000:00:00 00:00:00` 不会被当成「没有日期」—— 它就是日期，于是这个视频被归到它落到手机上的那一天。

所以复制完成之后（前提是装了 ExifTool；加 `-NoExif` 会把整个日期环节关掉，包括这一步，除非同时给了 `-FillDate`），脚本会扫一遍输出目录里的视频，把空的 `CreateDate` 用文件自身的修改时间补上。道理和 `-FillDate` 一样，但这一步是自动的：它没有自己的开关，因为头部清零属于「文件坏了」，不是口味问题。头部本来就有日期的视频一个都不动，哪怕它和文件时间不一致。

顺序很关键。MTP 在文件落到手机上的那一刻就改写修改时间，此后 mtime 是「今天」，最后一个正确的日期已经没了。而容器头是文件内容的一部分 —— 在这里写进去的东西，会跟着文件一起过去。

| 视频自己提供了什么 | 处理方式 |
|---|---|
| 容器头有日期（iPhone 拍的 `.MOV` 都属于这种） | 不动，原样保留 |
| 头部清零（`0000:00:00 00:00:00`）、文件时间可用 | 把文件时间写进 `CreateDate` 和 `ModifyDate` |
| 头部清零，但 `tools\` 里没有 ExifTool | 不处理 —— 跳过这一步，并在运行中说明 |

结果卡会分别报出「已补视频日期」和失败数量。后者值得看一眼：那意味着这些视频在手机上会显示成今天。

### 修正「创建日期」

资源管理器会显示三个日期，普通复制之后其中之一是错的：**创建日期**由在电脑上写文件的那个程序决定，所以从手机导出来的照片，哪怕拍摄于 2015 年，创建日期也显示成「今天」。`-FixCreated` 会把拍摄时间同时写进 Windows 创建时间和修改时间，两者一致，文件就不再像是迁移当天才生成的。**已经复制过的文件也会被修正** —— 不需要删掉重来。

有一条诚实的限制：这是文件系统属性。安卓相册里那个「创建时间」是媒体库自己记的 `date_added`，记录的是文件第一次出现在设备上的时刻，任何工具都改不回去。但它不参与排序（排序看 EXIF），所以时间轴照样是对的。

### 工作流程

```
[1/4] 源目录         选导出的那一层，脚本会识别布局并报出来
                     （「检测到年月文件夹 42 个：201507_a … 202611_b」）
[2/4] 输出目录       默认同级的 iPhoneFlat，回车接受
[3/4] 选项           逐项询问，回车用默认值（方括号里大写的那个字母）：
                     补日期 [Y/n] · 统一创建日期 [Y/n]
                     截图转 JPG [Y/n] → JPG 质量 [95]
                     跳过编辑版 [y/N] · 内容去重 [y/N] · 移动而非复制 [y/N]
                     生成 CSV 报表 [y/N]
[4/4] 扫描与计划     过滤垃圾文件、按所选选项处理、处理重名
      确认           卡片式展示即将发生什么
      传输           复制并同步三个时间属性
      转码           手机打不开的 HEIC 截图 → JPEG，拍摄时间一并搬过去
      校验           可选的 ExifTool 扫描（分块读取、带进度条），标出没有拍摄时间的文件
      回填           加 -FillDate 时，把文件自己的修改时间写进缺日期的文件
      统一时间        加 -FixCreated 时，把创建时间和修改时间都设成拍摄时间
      视频日期        容器头清零的视频，用文件自身时间补上（自动，无需开关）
      报表           只有加 -WithReport 时才写 photo-report.csv
```

选项这一步的存在意义是：**双击运行与手敲参数等价**。每个开关都有对应的提问，默认值都是安全的那一个。方括号里大写的字母就是回车时采用的答案 —— `[Y/n]` 回车是「是」，`[y/N]` 回车是「否」。`-FillDate` 在任何布局下都会问，因为日期来自文件自己，不依赖目录名。CSV 报表**默认不生成** —— 它是修文件时的辅助，日期都对上之后只是输出目录里多出来的一个文件。

有两道护栏内置且无法关闭：已存在的目标文件**永不覆盖**，输出目录不允许位于源目录内部。

校验这一步是最慢的只读环节 —— 几千个文件要一两分钟。它把整个目录拆成十来次 ExifTool 读取而不是一次读完，进度条才有东西可动：一次读完时 ExifTool 会把输出攒到进程退出才吐出来，所以单次扫描从头到尾都报不出进度。代价是每批多花几分之一秒。它只读计划内的文件，不会把输出目录里已有的东西再读一遍。

回填不再是「每个日期启动一次」。`-execute` 能把一次 ExifTool 调用拆成多条独立命令，于是一个进程就能写一整批、每个文件各自的日期。400 个不同日期实测 17 秒，老写法约五分半。

### 从手机拉取

`Pull-PhonePhotos.ps1` 会先读设备上的文件夹清单 —— 约半秒，不碰任何文件内容 —— 把找到的年月全部列出来，再问你要哪些：

```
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

可以这样输入：

| 输入 | 含义 |
|---|---|
| 回车 / `all` | 找到的全部月份 |
| `202504` | 只拉这个月 |
| `202504,202505` | 多个月 |
| `202504-202507` | 一个区间 |
| `2025` | 整年 |

`(a,b)` 表示这个月在设备上分成了两个文件夹。每个选中的月份就是一个批次，所以中途断了只影响正在跑的那一批 —— 而那一批下次会从头重来。无人值守时用 `-Months 202504,202505` 跳过提问，或用 `-All` 全拿；非交互运行且不带参数时同样默认全拿。

写自动化脚本前，有三个开关的语义值得先确认：

- **`-Yes` 不只是「别问我」**。没有同时给 `-Months` / `-OnlyYear` / `-All` 时，它就等于「设备上所有月份」，与 `-All` 完全一样。只想免交互、不要全量，就把 `-Months` 一起写上；脚本会打印它按哪一种理解的。
- **`-StartYear`（默认 2010）在正常路径同样生效**，不只是按年遍历的兜底分支：比它更早的年月会从列表里剔除，不会进计划。
- **`-IncludeLegacy` 只覆盖老式的 `100APPLE` / `101APPLE`**。DCIM 旁边其它非 `YYYYMM_x` 的目录（`Downloads`、`PhotoData` 之类厂商留下的东西）必须在 `-Months` 里点名，光给 `-All` 不会把它们卷进来。

**每次尝试都从空目录开始。** 某一批在传输中途断了，它的本地目录会被清空，整批重新拉 —— 哪怕只差最后一张。这是让计数变得可信的唯一办法：复制工具只要看到同名文件就跳过，那个半截文件本来会被永久跳过，于是这一批会顶着一张残图报出满额数字。想保留已经传好的部分、接受这个风险，就加 `-KeepPartial`。

**数量够了不等于内容对了。** 复制工具一次遍历多个文件时，实测会把一个文件的名字配到下一个文件的数据流上：一批可以报 250/250、每个文件大小都正常，目录里却满是「`.AAE` 里装 JPEG」「`.HEIC` 里装 XML 副档」「`.JPG` 里装 HEIC 数据」这种情况。现在每一批落地后，脚本会读每个文件的头几个字节，和扩展名承诺的内容比对；对不上的按名字**一次只重取一个**，重新校验通过才替换回原位。仍然对不上的写进 `_异常文件清单_YYYYMMDD.csv` 并在汇总里点名，不会悄悄算作完成。

「完成」是按数量判的，所以一批「数量对、内容错」的记录在正常运行时永远不会再被看一眼。`-Audit` 就是回头查它的入口：只校验和修复已经落盘的内容（同样受 `-Months` 限制），不整批重拉。`-NoVerify` 会同时关掉 0 字节清理、内容校验和 iCloud 补取。

**名字错了就改名，不要再取一遍。** iOS 确实会把 PNG 挂在 `.JPG` 名下 —— 典型是编辑过的截图（1125×2436，纯 PNG 字节，没有一点 JPEG）。按这个名字再向设备要一次，回来的还是同样的字节，重取永远解决不了。所以当内容的头字节能唯一确定扩展名时（JPEG / PNG / GIF / TIFF），脚本直接把文件名改成对应的扩展名，算作已修复。目标名已经存在时不改名 —— 那说明正名的副本已经在了，带错名的是重复品，改为报出来由人决定。HEIC/MOV（`ftyp`）和 plist 边车**绝不靠猜改名**：这两种都可能对应不止一个扩展名。

**原图没出 iCloud 的文件，电脑这边怎么取都取不到。** 有些照片在手机上只剩缩略图：原图早就传到 iCloud、本地那份被清掉了。设备照样列着这个条目，工具照样把它算进总数，而拿回来的永远是 0 字节 —— 试几次都一样，因为手机上没有东西可交。三个设置决定这事会不会发生：

| 位置 | 作用 | 选什么 |
|---|---|---|
| 设置 > 照片 > **传输到 Mac 或 PC** | 交给电脑的格式 | **保留原件**。选「自动」时 iOS 会先把 HEIC 转成 JPG，转换失败就落成 0 字节文件 |
| 设置 > 照片 | iCloud 存储策略 | **下载并保留原件**。选「优化 iPhone 存储空间」时原图留在云端，手机上只有缩略图 |
| 数据线 | 信任与接口 | 插上后点**信任**并输入锁屏密码；保持解锁（自动锁定改「永不」最省事）；直插机箱后排 USB 口，别过 hub 或延长线 |

脚本会先「删掉重拉」试一次。重拉之后**仍然是** 0 字节的，就不是传输问题，于是不再把它算成失败：空壳删掉（留着的话工具会按名字永久跳过）、名字记进状态文件、这一批允许判定完成 —— 这就是终止「几个卡住的文件让同一月份反复清空重下」那个死循环的地方。汇总里会报出有多少个文件在等 iCloud、写进 `_iCloud待下载_YYYYMMDD.csv`，并把上面三个设置再打印一遍。下次运行在判定「没事可做」之前，会按名字逐个重试这些文件 —— 所以只要手机把原图下回来了，重跑一次就能补齐，不用重拉任何一个月。

#### 拉取脚本参数

| 参数 | 作用 |
|---|---|
| `-Destination <路径>` | 拉到哪个本地目录。省略则提问 |
| `-Months <写法>` | `202504` · `202504,202505` · `202504-202507` · `2025` · `all`，可以混着写 |
| `-All` | 设备上全部月份，不再问月份 |
| `-OnlyYear <年份>` | 只拉一年，适合单独验证一个批次 |
| `-StartYear <年份>` | 进入计划的最早年份，默认 `2010` |
| `-IncludeLegacy` | 连老式的 `100APPLE` / `101APPLE` 一起拉 |
| `-Device <名称>` | 设备名，按列表里显示的原样写；跳过设备选择 |
| `-Source <目录>` | 设备内的目录，默认 `Internal Storage` |
| `-Force` | 重拉已标记完成的批次 —— 会先清空再拉 |
| `-Audit` | 只校验和修复已经落盘的内容，不拉新东西 |
| `-NoVerify` | 关掉 0 字节清理、内容校验和 iCloud 补取 |
| `-KeepPartial` | 保留没传完的批次，不在下次尝试前清空 |
| `-Lang auto\|zh\|en` | 界面语言 |
| `-Yes` | 跳过最终确认 —— 单独用它之前请先看上面 `-Yes` 那段 |

#### 适用的 iOS 版本

脚本赖以分组的年月目录，并不是 iPhone 一直就有的：

| iOS | DCIM 子目录 | 在本仓库里的表现 |
|---|---|---|
| 14.5 及更早 | `100APPLE`、`101APPLE`、`102APPLE`… | 名字里没有日期，要加 `-IncludeLegacy`，日期只能靠 EXIF |
| 14.6 | `2021_06` / `2021__06`（年 + 下划线 + 月） | 只活了两个版本就被收回去了 |
| 14.7 – 14.8 | 退回 `10xAPPLE` | 同上 |
| **15.0 及以后**（15 / 16 / 17 / 18，以及 26 系列） | `202504_a`、`202504_b`… | 月份列表、`-Months`、`-OnlyYear`、按月分批全部按这个形态写 |

由此有两点要留意：

- **14.6 是个例外**：它是「年 + 下划线 + 月」，没有 `_a` 这种字母后缀，所以**不会被识别成年月目录**。这种设备按老式目录处理，用 `-IncludeLegacy`，别指望它出现月份列表。
- **跨版本升级过的手机，两种目录会同时存在**：老照片留在当年写入的 `100APPLE` 里，新照片进年月目录。`-All` 只卷年月目录，要一起拿就再加 `-IncludeLegacy`。

这些名字是手机通过 MTP/WPD 暴露时生成的，不是设备内部的真实目录结构 —— 所以同一批照片换一种协议（比如 AFC）看过去，文件夹数量会完全不同、而且少得多。

### 快速开始

需要 Windows PowerShell 5.1 或 PowerShell 7。不需要管理员权限，不需要 Hyper-V。摊平脚本用两个可选的配套二进制，都放在 `tools\`：ExifTool（管日期，包括视频容器头修复）和 ImageMagick 的 `magick.exe`（管 HEIC → JPEG 转换）。没有它们脚本照样能跑，只是跳过这两项能力并明确说明。拉取脚本还要第三个 `MediaDeviceCopier.exe`，那个不可省。

ExifTool 的查找顺序是：`PATH` → 脚本同目录 → `tools\` → 当前目录。找到哪个，运行时就明说一句 —— 绿色 `已找到 ExifTool 13.64：<完整路径>`；没找到则给一条黄色警告，并点名会因此跳过的两步。向导模式下这句话出现在 `[3/4]` 选项步骤、两个日期问题之前；用命令行参数跑时出现在校验步骤。不会重复打印，用不到 ExifTool 的运行一个字都不提。

两个脚本结束时**一定**停在「按任意键退出」：正常跑完、中途取消、出错退出都停。双击运行、右键「使用 PowerShell 运行」、从终端调用，三种方式表现一致，窗口不会自己消失。没有跳过等待的开关，需要无人值守请在外面套一层包装。

#### 配套工具

三个二进制都不进 git：exiftool 是 36 MB 的 Perl 加一堆 DLL，`magick.exe` 是 32 MB 的 ImageMagick 静态构建，`MediaDeviceCopier.exe` 发布在 GitHub Releases 上、跟随它自己的版本节奏。请从官方地址自行下载，放进 `tools\`：

| 工具 | 下载地址 | 说明 |
|---|---|---|
| `MediaDeviceCopier.exe` | <https://github.com/drittich/media-device-copier/releases> | 已验证 v0.8.0。需要 **.NET 10 桌面运行时**：<https://dotnet.microsoft.com/download/dotnet/10.0> |
| `exiftool.exe` + `exiftool_files\` | <https://exiftool.org/> | 下 Windows Executable 那个 zip，把 `exiftool(-k).exe` 改名为 `exiftool.exe`，`exiftool_files\` 要和它放一起 |
| `magick.exe` | <https://github.com/ImageMagick/ImageMagick/releases> | 下 `ImageMagick-7.1.2-36-portable-Q16-x64.7z`，从里面**只留 `magick.exe`**。只在 HEIC → JPEG 转换时需要 |

```text
tools\
├── MediaDeviceCopier.exe
├── exiftool.exe
├── exiftool_files\
└── magick.exe
```

校验值、目录结构的完整要求、以及缺了哪一块会报什么错，见 [`tools/README.md`](tools/README.md)。

两个脚本的查找顺序一致 —— `PATH`、脚本所在目录、`.\tools\`、`.\_tools\` —— 所以想把手里的二进制放在检出目录之外也可以。

#### 方式一：直接运行脚本

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Flatten-iPhonePhotos.ps1

# 强制使用英文界面
powershell -NoProfile -ExecutionPolicy Bypass -File .\Flatten-iPhonePhotos.ps1 -Lang en
```

不带参数运行会进入交互式向导：先问源目录（支持把文件夹直接拖进窗口，引号和 `& ` 前缀会自动清掉），再给一个默认输出目录，然后逐项问每个开关 —— 补日期、统一创建日期、要不要把手机打不开的 HEIC 截图转成 JPG（以及 JPG 质量）、跳过编辑版、内容去重、移动而非复制、生成 CSV 报表 —— 最后列出扫描到的内容，动手之前先征求确认。**这意味着双击运行和手敲参数能干的事完全一样，不用记参数。**

窗口本身也做了收拾：标题栏显示 `iPhone Photos Flattener vX.Y.Z`，不再是 exe 的完整路径；控制台按固定尺寸打开，并留了很深的回滚缓冲；窗口在主屏居中落位。居中要用到一个 Win32 调用，被策略挡掉时窗口就只是不居中，其余功能不受影响。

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

同一个脚本也能打包拉取工具，两个一起打也行：

```powershell
.\build.ps1 -Target Pull     # Pull-PhonePhotos.exe
.\build.ps1 -Target All      # 两个依次打
```

`-Target` 默认是 `Flatten`，所以单独敲 `.\build.ps1` 行为和以前完全一样。Pull 自己没有版本常量，版本号取自 `build.ps1` 顶部的 spec 表；Flatten 的版本号从源脚本的 `$script:AppVersion` 读。用 `-Target All` 时，已经存在的 exe 会被跳过而不是中断整轮，要重打就加 `-Force`。

exe 自带图标，从 `assets\ifp_icon.ico` 内嵌，包含 16 到 256 像素共 7 个尺寸，所以资源管理器、任务栏、Alt-Tab 拿到的都是对应尺寸的原图，不是放大的糊图。想换成自己的图标，一个参数就够：

```powershell
.\build.ps1 -IconPath C:\path\to\your.ico
```

图标缺失会直接中断编译并报错，不会悄悄产出一个没图标的 exe；编译结束还会打印实际嵌入了多少帧。

**故意没有**内嵌 `requireAdministrator` 清单：这个工具不需要提权，为了复制文件弹 UAC 只会让人习惯性点「是」。

> 如果 `Install-Module` 报 405 或网络受限：`ps2exe.<版本>.nupkg` 本质就是个 zip，下载后解压，把内容放到 `%USERPROFILE%\Documents\WindowsPowerShell\Modules\ps2exe\<版本>\`，再 `Import-Module ps2exe` 即可。

### 仓库结构

```
Flatten-iPhonePhotos.ps1    摊平脚本，整个工具就这一个文件，无外部依赖
Pull-PhonePhotos.ps1        从连接的 iPhone 拉取照片（WPD / MTP）
build.ps1                   两个脚本共用的编译脚本：-Target Flatten|Pull|All
assets\ifp_icon.ico         应用图标，16 到 256 像素共 7 个尺寸
tools\                      配套二进制，不进 git（见 tools\README.md）
tools\README.md             哪个工具从哪下载、怎么校验
README.md
LICENSE
```

仓库里只放源码；`*.exe` 由 `build.ps1` 生成，不进仓库。除了 `tools\` 下自行下载的二进制，其余全部入库。

### 参数说明

| 参数 | 作用 |
|---|---|
| `-Source <路径>` | 导出目录。省略则进入向导。 |
| `-Destination <路径>` | 输出目录，默认「源目录上一级\iPhoneFlat」。 |
| `-Move` | 移动而非复制，会清空源目录。默认关闭。 |
| `-DryRun` | 只打印计划，不写任何文件。 |
| `-SkipEdited` | 原图存在时，跳过 `IMG_E0001` 编辑版副本。 |
| `-Dedupe` | 丢弃字节级完全相同的重复文件（SHA256），大库较慢。 |
| `-NoHeicConvert` | HEIC 截图原样复制，不转 JPG。**转换默认是开的**。 |
| `-JpegQuality <1-100>` | 转换用的 JPG 质量，默认 `95`（对截图基本无损）；`85`–`90` 体积更小、文字边缘略软。 |
| `-AllExtensions` | 不按扩展名过滤，复制所有非隐藏文件。 |
| `-NoExif` | 跳过 ExifTool 校验、日期回填和视频日期修复，不影响报表。 |
| `-FillDate` | 给没有拍摄时间的文件写入日期，取的是文件自身的修改时间。需要 ExifTool，没装则跳过。 |
| `-FixCreated` | 把输出文件的创建时间和修改时间都设成拍摄时间，资源管理器里不再显示成迁移当天。 |
| `-WithReport` | 生成 CSV 报表到默认路径。**默认关闭。** |
| `-Report <路径>` | 显式指定 CSV 报表路径，给了路径就等于要求生成报表。 |
| `-Lang auto\|zh\|en` | 界面语言，`auto` 跟随系统。 |
| `-Yes` | 跳过确认提示，便于自动化。 |
| `-Open` | 结束后打开输出目录。 |

交互环节的关键字两种语言下都保持 ASCII：确认用 `Y` / `n`，路径直接回车则接受默认值。

### 已知限制

- **`date_added` 无法保留。** 安卓在文件落到设备上的那一刻记录它，任何工具都改不了，也不需要改，因为排序不看它。
- **没有 EXIF 的照片靠文件自己的时间来补。** 截图、聊天图片、App 缓存图片压根没有拍摄时间，它们会在相册里堆在传输当天。但它们的文件修改时间仍然保留着当初拍下或存下的那一刻，`-FillDate` 会把这个时间精确到秒地写进去，任何布局都适用。只有「修改时间本身坏了、文件夹名也没有月份」这种情况才真的补不上，那部分只能加 `-WithReport` 生成 CSV 报表（`HasExif = N`）手工处理。
- **实况照片（Live Photo）会丢掉动效。** 小米的「动态照片」是另一套格式。配对的 `.MOV` 会作为独立视频出现，在相册里看起来像重复项，嫌乱可以手工删掉。
- **HEIC 默认原样通过 —— 截图是例外。** 小米 / HyperOS 原生支持 HEIC，但只支持 `Main Still Picture` 这一档。iPhone 截图用的是 `Format Range Extensions`，手机解码器认不了，所以只把这一批转成 JPEG（`magick.exe` 就是干这个的），其余一个都不动。`-NoHeicConvert` 关掉转换，`-JpegQuality` 改质量。相机照片不要自己提前转 JPG：重新编码会让体积涨两三倍；真要手工转，记得用 `exiftool -tagsfromfile` 把元数据带过去，否则日期跟着一起丢。
- **视频的日期在容器里，不在文件系统里。** 照片按 EXIF 排序，视频按文件内部的 `mvhd` atom 排序。iPhone 拍的 `.MOV` 一定有，但聊天软件、录屏、转码工具产出的 MP4 常常是清零的，而清零后读出来是一个「真实的」日期 —— 视频就被归到它到达的那天。本工具会用文件自身的修改时间把这些补上（前提是装了 ExifTool），但别的途径不会：这样的视频如果用资源管理器直接拷进手机，一样显示成今天。
- **时区偏移。** iPhone 会在拍摄时间旁记录时区偏移。如果相册里显示的小时数差了几个，那是偏移被重新解释，日期本身是对的，排序不受影响。
- **iPhone 没有盘符。** 手机插上电脑后是「便携设备」（WPD/MTP），出现在「此电脑」下面，而不是 `E:` 这种盘符。这个命名空间由外壳提供，文件系统看不见，所以 `Apple iPhone\Internal Storage` 不能直接当 `-Source`，脚本只会报「路径不存在」。先在资源管理器里把 `Internal Storage` 整个拖到本地硬盘，脚本指向这份落地副本，处理完再拷进手机。MTP 还慢，几个 GB 就要等好几分钟。
- **MTP 传输会重置 mtime。** 通过 USB 拷进手机时文件修改时间会被改写。照片不受影响 —— 日期在 EXIF 里，没动；视频受影响 —— 日期在容器头里，容器头同样没动，所以本来就有日期的视频没事，头部清零的那些必须在电脑上先补好（脚本会自动做）。总之不必为传手机而预先修 mtime，拷过去就被覆盖了。
- **设备上偶尔会有「没有名字」的条目。** iOS 有时会暴露一个完全没有名字的条目。工具把它算进 `Copying N files`，随后报 `FAILED (device object has no name)` —— 它永远拷不出来，于是这一批永远差一个，以前每轮都会清空再整批重下。现在脚本能识别这种条目，把它从应到数量里排除，并只提示一次，不再整批重试。
- **只存在 iCloud 里的原图，必须由手机先下载。** 任何开关、重试、换线都不能让电脑拉到一个手机只存着缩略图的原始文件。脚本能识别这种情况（删除重拉后仍然 0 字节）、记下名字并在下次运行时重试，但真正的下载动作发生在手机上、在「照片」App 里 —— 前提是上面那个设置已经改成「下载并保留原件」。一个从没完整下载过的库，几十个文件卡在这里是正常的。
- **内容校验只到「格式」这一层。** 它拿文件头几个字节和扩展名承诺的类型比对，能抓出「`.AAE` 里装 JPEG」「`.HEIC` 里装 XML」「`.JPG` 里装 HEIC 数据」。但它分不出两张 JPEG：实测复制工具的批量 bug 还会把同格式文件整体错位一格，这种错位只有拿另一份导出做参照才看得出来。如果手上有旧的一份，先比文件体积 —— 错位的 JPEG 会带着邻居的体积，全库扫一遍只要一分钟。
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
