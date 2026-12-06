param(
    # Repo-relative paths, or paths relative to the mod's Lua folder; comma-separated values are split.
    [string[]]$Files = @(),
    # Report only findings whose path contains this text.
    [string]$Filter = ""
)

# Strict type check through BG3-lint, so this, agent hooks and BG3-lint share one config: .bg3lint.toml (types = "strict") plus .luarc.json.

$ErrorActionPreference = "Stop"

$repoRoot = (Get-Location).Path
$modRoot = "Mod Configuration Menu"
$luaRootPrefix = "Mod Configuration Menu/Mods/BG3MCM/ScriptExtender/Lua/"

if (-not (Get-Command "bg3-lint" -ErrorAction SilentlyContinue)) {
    Write-Error "bg3-lint is not on PATH. Install it from ../BG3-lint (see its README), then run ``bg3-lint setup``."
    exit 2
}

# Validate requested -Files upfront so typos never silently report 0
$targets = @()
foreach ($entry in $Files) {
    foreach ($part in ($entry -split ',')) {
        $f = $part.Trim()
        if ($f -eq "") { continue }
        $norm = ($f -replace '\\', '/').TrimStart('./')
        if (Test-Path -LiteralPath (Join-Path $repoRoot $norm) -PathType Leaf) {
            $targets += $norm
        } elseif (Test-Path -LiteralPath (Join-Path $repoRoot ($luaRootPrefix + $norm)) -PathType Leaf) {
            $targets += ($luaRootPrefix + $norm)
        } else {
            Write-Error "Requested file does not exist on disk: $f"
            exit 2
        }
    }
}
if ($targets.Count -eq 0) { $targets = @($modRoot) }

$raw = & bg3-lint --types --format json @targets 2>&1
$exit = $LASTEXITCODE
$text = ($raw | Out-String)
$start = $text.IndexOf("{")
if ($start -lt 0) {
    # bg3-lint stops with a message, not JSON, when the checker crashes, stops early or is missing.
    Write-Output $text.Trim()
    Write-Error "bg3-lint --types did not produce a report (exit $exit)."
    exit 2
}
$data = $text.Substring($start) | ConvertFrom-Json

$total = 0
$seenFiles = @{}
foreach ($d in $data.diagnostics) {
    if ($d.rule -notmatch '^(EmmyLua|LuaLS)-') { continue }
    if ($Filter -ne "" -and $d.file.IndexOf($Filter, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }
    $total++
    $seenFiles[$d.file] = $true
    Write-Output "$($d.file):$($d.line):$($d.col) [$($d.rule)] $($d.message)"
}

Write-Output "Total type-check findings: $total across $($seenFiles.Count) files"
if ($total -eq 0) { exit 0 } else { exit 1 }
