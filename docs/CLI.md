# OnexExplorer command line

`OnexExplorer.exe` runs headless when its first argument is a command
(`--import`, `--list`, `--glb-import`...). No window, no splash: the command
runs, prints what it did, and the process exits with a code you can test in a
script. Without a command the exe opens the window as before (any `.NOS` paths
given are opened in the explorer).

Everything the CLI does is the same code the window runs: `--import` is the
Import tab, `--import-files` is *Import custom* / drag-and-drop, `--glb-import`
is the model picker's *Import .glb...*. A folder that imports in one imports
the same in the other.

- [Running it](#running-it)
- [Commands](#commands)
  - [--import](#--import-the-import-tab)
  - [--import-files](#--import-files-files-into-one-archive)
  - [--list](#--list)
  - [--export](#--export)
  - [--glb-import / --glb-check](#--glb-import----glb-check)
  - [--glb-export](#--glb-export)
- [Options for every command](#options-for-every-command)
- [The custom folder layout](#the-custom-folder-layout)
- [.glb files](#glb-files)
- [Exit codes](#exit-codes)
- [onex-cli.ps1](#onex-cli-ps1-the-powershell-wrapper)
- [Recipes](#recipes)

## Running it

`OnexExplorer.exe` is a Windows GUI program, so how you call it matters:

| From | Write | Why |
|---|---|---|
| PowerShell | `.\onex-cli.ps1 ...` or `& OnexExplorer.exe --list x.NOS \| Out-Host` | Piping the output makes PowerShell wait for the exe and fill `$LASTEXITCODE`. Called bare, PowerShell does not wait. |
| .bat file | `OnexExplorer.exe --list x.NOS > out.txt` | Inside a batch file cmd waits for the exe and sets `%ERRORLEVEL%`; output redirects normally. |
| cmd prompt | `OnexExplorer.exe --list x.NOS \| more` | Piping makes the prompt wait. (`start /wait` keeps the exit code but loses the output.) |
| Any language | spawn the process, read stdout, wait for exit | stdout carries the text, the exit code the result. |

Called bare at an interactive prompt (`OnexExplorer.exe --help` in cmd or
PowerShell), the output still appears in that console, only after the prompt
came back: press Enter.

Output is UTF-8 when redirected. Errors start with `error: `, warnings with
`warning: `.

Everything that would have been a message box in the window (a question from a
shared import step, a warning) is written as `[dialog] Title: text` and answered
at once: **No / Cancel** by default, **Yes** with `--yes`. When the Qt
`offscreen` platform plugin is deployed (`platforms\qoffscreen.dll`, copied by
`build-release.bat`), not even those boxes are ever drawn.

Read-only mode (*View > Read-only mode* in the window) applies to the CLI too:
with it on, every write is refused.

## Commands

The leading `--` is optional: `OnexExplorer.exe list x.NOS` works as well.
`OnexExplorer.exe --help <command>` prints one command's help.

### `--import` (the Import tab)

```
OnexExplorer.exe --import <customFolder> <nosFolder>
                 [--no-backup] [--dry-run] [--only A,B] [--glb-textures auto|new|keep] [--game <folder>]
```

Every subfolder of `<customFolder>` is named after an archive of `<nosFolder>`
(see [the layout](#the-custom-folder-layout)). Its files are merged into that
archive and the archive is written back.

| Option | |
|---|---|
| `--no-backup` | no `<archive>.bak` copy next to each archive written. (A timestamped copy still goes to `OnexBackups\`, as for every save of the app; 30 kept per file.) |
| `--dry-run` | read and merge everything in memory, report, write **nothing** (not even `.glb` pictures). |
| `--only A,B` | only these subfolders, with or without `.NOS`: `--only NSipData,NStgData00`. |
| `--glb-textures` | what a `.glb` does with its pictures, see [.glb files](#glb-files). Default `auto`. |
| `--game` | the NostaleData folder the `.glb` pictures are written to (texture volumes). Default: the one the app remembers. |

```
> OnexExplorer.exe --import D:\Mods\Custom E:\NosTale\NostaleData
Import D:\Mods\Custom -> E:\NosTale\NostaleData
NSipData.NOS - 3 entry(ies) replaced, 0 added, 3 entry(ies) set from .json
NStgData00.NOS - 1 entry(ies) replaced, 1 added
Done: 2 archive(s) written, 4 entry(ies) replaced, 1 added, 0 record(s) merged, 3 set from .json.
```

A subfolder with no matching archive is reported and the exit code is 1; the
other archives are still written.

### `--import-files` (files into one archive)

```
OnexExplorer.exe --import-files <archive.NOS> <file|folder>...
                 [--out <path>] [--replace-text] [--no-backup] [--dry-run] [--glb-textures ...]
```

*Import custom* of the explorer: each file goes into the entry its name points
at. A folder argument means every file in it (not recursive).

- Images and models by the first number of the name: `2064.png`,
  `2064_64x64.png`, `item_2064.png`, `1234.obj`, `1234.glb`. An NSmp frame is
  `330_2.png` (frame 2 of entry 330).
- Text entries by file name: `Item.dat`, `_code_fr_Item.txt`.
- `<entry>.json` sets the fields of an entry (Date, isCompressed, Center-X...).
  `.json` files are applied last, after the entry they describe exists.

Text entries are **merged** record by record (VNUM / first field), like the
Import tab. `--replace-text` rewrites them whole, like a drop on the window.

`--out` writes the result to another file and leaves `<archive.NOS>` untouched
(no backup is made then).

### `--list`

```
OnexExplorer.exe --list <archive.NOS> [--json]
```

One line per entry: id (and the name when it is not the id), stored raw or
zlib, the date stamp, the size, the type it exports as. `--json` prints an
array of `{id, name, size, type, date, compressed}` (text archives:
`{name, fileNumber, compressed, size, type}`) for scripts:

```powershell
$entries = & OnexExplorer.exe --list NSipData.NOS --json | Out-String | ConvertFrom-Json
```

### `--export`

```
OnexExplorer.exe --export <archive.NOS> <outFolder> [--ids 1,5,10-20,Item.dat] [--raw] [--glb] [--game <folder>]
```

Writes the entries to `<outFolder>\<archive file name>\`, each with its `.json`
sidecar: exactly the layout `--import` reads back, so export, edit, import is a
round trip.

| Option | |
|---|---|
| `--ids` | only these: ids, ranges `10-20`, or entry names, comma separated. |
| `--raw` | the stored bytes as `.bin` instead of the converted file. |
| `--glb` | NStg / NStge models as `.glb` (textures embedded, read from `--game`) instead of `.obj`. |

### `--glb-import` / `--glb-check`

```
OnexExplorer.exe --glb-import <file.glb> [--id N] [--effect] [--force] [--keep-textures] [--dry-run] [--game <folder>]
OnexExplorer.exe --glb-check  <file.glb>
```

A `.glb` as a **new** model in the volumes of the NostaleData folder, as the
model picker's *Import .glb...* does: the mesh in `NStgData0<id & 3>.NOS`
(`NStgeData` with `--effect`), each embedded picture as a new page of the
`NStpData` (`NStpeData`) volumes.

| Option | |
|---|---|
| `--id N` | model id. Default: one past the highest id in use. |
| `--force` | replace a model already under that id (refused otherwise). |
| `--effect` | VFX geometry (NStge / NStpe) instead of scenery (NStg / NStp). |
| `--keep-textures` | write no picture; every triangle list on page 0. |
| `--dry-run` | same as `--glb-check`. |

The file is read and checked against the format **before** anything is
written: a mesh past a limit (65535 vertices, 255 lists, 255 children...) is
refused with every limit it breaks, and no page is written for it.

`--glb-check` only reads and checks:

```
> OnexExplorer.exe --glb-check chair.glb
4802 vertices, 3568 triangles, 6 list(s), 1 part(s) (0 animated), 6 picture(s)
OK: the file fits the game format (nothing written)
```

To replace an entry of an archive you have open rather than add a model to the
volumes, name the file after the entry and use `--import-files`
(`--import-files NStgData00.NOS 1808.glb`).

### `--glb-export`

```
OnexExplorer.exe --glb-export <modelId> <out.glb> [--effect] [--game <folder>]
```

A model of the volumes as `.glb`, its pages embedded as PNG, its node tree and
keyframes kept. `--effect` reads the VFX volumes.

## Options for every command

| Option | |
|---|---|
| `--game <folder>` | the NostaleData folder (the one holding `NStgData*.NOS`) for this run only; the folder the app remembers is not changed. Without it, the remembered one. The CLI never asks for it: missing, the command fails. |
| `--log <file>` | also append every line (errors included) to this file. |
| `--quiet` | print errors only. |
| `--yes` | answer **Yes** to questions instead of No. |
| `--help [command]` | the built-in help. |
| `--version` | `OnexExplorer v1.0.4`. |

Options take their value as the next argument or after `=`:
`--ids=1-50`, `--game "E:\NosTale\NostaleData"`.

## The custom folder layout

```
Custom\
  NSipData.NOS\          <- named after the archive (".NOS" optional)
    2064.png             <- entry 2064, replaced (or added if unknown)
    2064.json            <- its fields: {"Date": "22/08/2003", "isCompressed": true}
  NSmpData00.NOS\
    330_0.png  330_1.png <- frames 0 and 1 of entry 330
  NStgData00.NOS\
    1808.glb             <- model 1808 replaced from a .glb
    9000.obj             <- or from an .obj (+ its .mtl, ignored)
  NSgtdData.NOS\
    Item.dat             <- merged record by record into Item.dat
```

`--export` writes this layout, so the simplest way to start is to export the
entries you want to change.

## .glb files

- glTF 2.0 **binary** (`.glb`), one file. Blender: *File > Export > glTF 2.0*,
  format *glTF Binary*, **Compression off** (Draco / meshopt are refused with a
  clear message), images as PNG or JPEG.
- What is read: positions, normals, UV 0, one triangle list per primitive, the
  node tree (one part per node), translation / rotation / scale keyframes
  (`LINEAR`, `STEP`, `CUBICSPLINE`), the base colour texture of each material.
- Lists past 21000 triangles are split. Limits of the format are checked before
  any write.
- `--glb-textures` (import of a `.glb` into an archive entry):
  - `auto` (default): an entry the import **creates** gets the file's pictures
    as new pages; an entry it **replaces** keeps the pages it uses today.
  - `new`: always write the file's pictures as new pages.
  - `keep`: never write pictures.
  New pages go to the texture volumes of the `--game` folder (`NStpData` /
  `NStpeData`), each volume keeping a one-time `.bak`.
- A broken file (cut-short download, a node listed under two parents, counts
  past the data) is refused or read as far as it is valid; it no longer crashes.

## Exit codes

| Code | Meaning |
|---|---|
| 0 | done |
| 1 | failed, or done with problems (a skipped file, a missing archive, a model id taken) |
| 2 | bad usage: unknown command or option, wrong argument count |

## onex-cli.ps1, the PowerShell wrapper

`onex-cli.ps1` at the root of the repository starts the exe, waits for it,
colours errors and warnings, and passes the exit code on.

```powershell
# the Import tab
.\onex-cli.ps1 -Custom D:\Mods\Custom -Nos E:\NosTale\NostaleData
.\onex-cli.ps1 -Custom D:\Mods\Custom -Nos E:\NosTale\NostaleData -DryRun
.\onex-cli.ps1 -Custom D:\Mods\Custom -Nos E:\NosTale\NostaleData -Only NSipData,NStgData00 -NoBackup
.\onex-cli.ps1 -Custom D:\Mods\Custom -Nos E:\NosTale\NostaleData -GlbTextures keep -Log import.log

# any other command, passed through as is
.\onex-cli.ps1 --glb-import .\chair.glb --id 9000 -Game E:\NosTale\NostaleData
.\onex-cli.ps1 --export E:\NosTale\NostaleData\NSipData.NOS D:\Mods\Custom --ids 2064
.\onex-cli.ps1 --help
```

| Parameter | |
|---|---|
| `-Custom`, `-Nos` | run `--import <Custom> <Nos>`. |
| `-Game` | NostaleData folder; with `-Custom/-Nos` it defaults to `-Nos`. |
| `-Only` | archive subfolders to take. |
| `-GlbTextures` | `auto`, `new`, `keep`. |
| `-NoBackup`, `-DryRun`, `-Log` | as the CLI options. |
| `-Exe` | the exe to run. Default: `OnexExplorer_x64\OnexExplorer.exe` next to the script, else `OnexExplorer.exe` on the PATH. |

If PowerShell refuses to run scripts:
`powershell -ExecutionPolicy Bypass -File .\onex-cli.ps1 -Custom ... -Nos ...`

## Recipes

Edit some icons and put them back:

```powershell
OnexExplorer.exe --export E:\NosTale\NostaleData\NSipData.NOS D:\Mods\Custom --ids 2064,2065 | Out-Host
# edit D:\Mods\Custom\NSipData.NOS\2064.png ...
.\onex-cli.ps1 -Custom D:\Mods\Custom -Nos E:\NosTale\NostaleData
```

Check a folder of models before a release:

```powershell
Get-ChildItem .\models\*.glb | ForEach-Object {
    & OnexExplorer.exe --glb-check $_.FullName | Out-Host
    if ($LASTEXITCODE -ne 0) { Write-Warning "$($_.Name) does not fit" }
}
```

Import on a copy, never on the live client:

```powershell
Copy-Item E:\NosTale\NostaleData\NSipData.NOS D:\work\
OnexExplorer.exe --import-files D:\work\NSipData.NOS D:\Mods\Custom\NSipData.NOS --out D:\work\NSipData.new.NOS | Out-Host
```
