param(
    [string]$Bg3DataDir = ""
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$repoLoca = Join-Path $repoRoot "Mod Configuration Menu\Localization\English\BG3MCM_English.loca.xml"
if (-not (Test-Path -LiteralPath $repoLoca -PathType Leaf)) {
    Write-Error "Repo localization file not found: $repoLoca"
    exit 2
}

if ($Bg3DataDir -eq "") {
    $candidates = @(
        "C:\Program Files (x86)\Steam\steamapps\common\Baldurs Gate 3\Data",
        "D:\SteamLibrary\steamapps\common\Baldurs Gate 3\Data",
        "E:\SteamLibrary\steamapps\common\Baldurs Gate 3\Data"
    )
    foreach ($c in $candidates) {
        if (Test-Path -LiteralPath $c -PathType Container) {
            $Bg3DataDir = $c
            break
        }
    }
}

if ($Bg3DataDir -eq "") {
    Write-Output "SKIP: BG3 Data directory not found automatically; pass -Bg3DataDir to verify the English loca hard link."
    exit 0
}

$gameLoca = Join-Path $Bg3DataDir "Localization\English\BG3MCM_English.loca.xml"
if (-not (Test-Path -LiteralPath $gameLoca -PathType Leaf)) {
    Write-Output "SKIP: No loose override at $gameLoca."
    exit 0
}

$repoHash = (Get-FileHash -LiteralPath $repoLoca -Algorithm SHA256).Hash
$gameHash = (Get-FileHash -LiteralPath $gameLoca -Algorithm SHA256).Hash
$links = & fsutil hardlink list $repoLoca 2>&1 | Out-String
$linked = $links -match [regex]::Escape("Localization\English\BG3MCM_English.loca.xml") -and ($links -split "`n").Count -ge 2

if ($repoHash -ne $gameHash -or -not $linked) {
    Write-Error ("BG3MCM_English.loca.xml hard link is broken or stale (repo=$repoHash, game=$gameHash). " +
        "Relink with: cmd /c del `"$gameLoca`" && mklink /H `"$gameLoca`" `"$repoLoca`" (then restart BG3).")
    exit 1
}

Write-Output "OK: BG3MCM_English.loca.xml hard link matches repo ($repoHash)."
exit 0
