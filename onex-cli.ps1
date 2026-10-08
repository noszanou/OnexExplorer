<#
.PARAMETER Custom
    The custom folder: one subfolder per archive (Custom\NSipData.NOS\2064.png).
.PARAMETER Nos
    The folder holding the .NOS archives to write into.
.PARAMETER Game
    The NostaleData folder (NStgData*.NOS ...) for the model commands and for
    .glb files in the custom folder. Defaults to -Nos when importing.
.PARAMETER Only
    Only these archive subfolders, e.g. -Only NSipData,NStgData00.
.PARAMETER GlbTextures
    The pictures of a .glb: auto (new pages for new entries), new, keep.
.PARAMETER NoBackup
    Do not keep "<archive>.bak" next to every archive written.
.PARAMETER DryRun
    Merge in memory and report, write nothing.
.PARAMETER Exe
    The OnexExplorer.exe to run. Defaults to the one next to this script
    (OnexExplorer_x64\OnexExplorer.exe), else the one on the PATH.
.PARAMETER Log
    Also append the output to this file.
.PARAMETER Arguments
    Without -Custom/-Nos: the command line given to OnexExplorer.exe as is.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string]$Custom,
    [string]$Nos,
    [string]$Game,
    [string[]]$Only,
    [ValidateSet('auto', 'new', 'keep')]
    [string]$GlbTextures = 'auto',
    [switch]$NoBackup,
    [switch]$DryRun,
    [string]$Exe,
    [string]$Log,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Arguments
)

$ErrorActionPreference = 'Stop'

function Find-OnexExe {
    param([string]$Given)
    if ($Given) {
        if (-not (Test-Path -LiteralPath $Given)) { throw "OnexExplorer.exe not found: $Given" }
        return (Resolve-Path -LiteralPath $Given).Path
    }
    foreach ($candidate in @(
            (Join-Path $PSScriptRoot 'OnexExplorer_x64\OnexExplorer.exe'),
            (Join-Path $PSScriptRoot 'OnexExplorer.exe'))) {
        if (Test-Path -LiteralPath $candidate) { return $candidate }
    }
    $onPath = Get-Command OnexExplorer.exe -ErrorAction SilentlyContinue
    if ($onPath) { return $onPath.Source }
    throw 'OnexExplorer.exe not found: pass -Exe <path>.'
}

function Resolve-Folder {
    param([string]$Path, [string]$What)
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { throw "$What folder not found: $Path" }
    return (Resolve-Path -LiteralPath $Path).Path
}

$onex = Find-OnexExe $Exe

if ($Custom -or $Nos) {
    if (-not ($Custom -and $Nos)) { throw 'The import needs both -Custom and -Nos.' }
    $commandLine = @('--import', (Resolve-Folder $Custom 'Custom'), (Resolve-Folder $Nos '.NOS'))
    # a .glb with pictures writes them to the texture volumes: by default the
    # archive folder is the NostaleData folder
    if (-not $Game) { $Game = $Nos }
    $commandLine += @('--game', (Resolve-Folder $Game 'NostaleData'), '--glb-textures', $GlbTextures)
    if ($Only) { $commandLine += @('--only', ($Only -join ',')) }
    if ($NoBackup) { $commandLine += '--no-backup' }
    if ($DryRun) { $commandLine += '--dry-run' }
    if ($Arguments) { $commandLine += $Arguments }
} else {
    if (-not $Arguments) { $Arguments = @('--help') }
    $commandLine = @($Arguments)
    if ($Game) { $commandLine += @('--game', $Game) }
    if ($DryRun) { $commandLine += '--dry-run' }
    if ($NoBackup) { $commandLine += '--no-backup' }
}
if ($Log) { $commandLine += @('--log', $Log) }

# Piping the output makes PowerShell wait for the GUI exe and read its stdout;
# the exit code lands in $LASTEXITCODE as for a console program.
& $onex @commandLine | ForEach-Object {
    $line = "$_"
    if ($line.StartsWith('error: ')) {
        Write-Host $line -ForegroundColor Red
    } elseif ($line.StartsWith('warning: ') -or $line.StartsWith('[dialog]')) {
        Write-Host $line -ForegroundColor Yellow
    } else {
        Write-Host $line
    }
}
$code = $LASTEXITCODE
if ($null -eq $code) { $code = 1 }
exit $code
