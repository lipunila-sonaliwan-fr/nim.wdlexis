# CC BY-NC-SA 4.0 - jean-marc "jihem" quere 2026
# wdlexis+ : installe Zig 0.17.0 (officiel, ziglang.org) pour un hôte Windows dans
# zig\windows-<arch>\zig.exe, avec une bibliothèque zig\lib commune à tous les hôtes,
# et contrôle SHA-256.
#
#   powershell -ExecutionPolicy Bypass -File outils\preparer_zig.ps1 [x64|arm64]
#   (les anciens noms x86_64 et aarch64 sont acceptés)
param([string]$Arch = "")
$ErrorActionPreference = "Stop"
$Version = "0.17.0"
$Here = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if ($Arch -eq "") {
  if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64") { $Arch = "arm64" } else { $Arch = "x64" }
}
if ($Arch -eq "x86_64") { $Arch = "x64" }
if ($Arch -eq "aarch64") { $Arch = "arm64" }
$Hosts = @{ "x64" = "x86_64"; "arm64" = "aarch64" }
$Sums = @{
  "x64"   = "b5663f69581dcf391293fbf16c06cb80d81d806545ce618b4d0bab7f0eb8c428";
  "arm64" = "0a59d91fa1cb40cf068e9b0954434ce973500c7a2ea749f1e01af62cdab52d26"
}
if (-not $Sums.ContainsKey($Arch)) { throw "architecture inconnue : $Arch (x64 ou arm64)" }
$Name = "zig-" + $Hosts[$Arch] + "-windows-$Version"
$Tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("wdlexis-zig-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $Tmp | Out-Null
try {
  $Zip = Join-Path $Tmp "$Name.zip"
  $Url = "https://ziglang.org/download/$Version/$Name.zip"
  Write-Host "Téléchargement : $Url"
  Invoke-WebRequest -Uri $Url -OutFile $Zip
  $Got = (Get-FileHash -Algorithm SHA256 $Zip).Hash.ToLower()
  if ($Got -ne $Sums[$Arch]) { throw "empreinte SHA-256 incorrecte : $Got" }
  Write-Host "Empreinte SHA-256 vérifiée."
  Expand-Archive -Path $Zip -DestinationPath $Tmp
  $Zig = Join-Path $Here "zig"
  $Dest = Join-Path $Zig "windows-$Arch"
  if (Test-Path $Dest) { Remove-Item -Recurse -Force $Dest }
  New-Item -ItemType Directory -Force -Path $Dest | Out-Null
  Copy-Item (Join-Path $Tmp "$Name\zig.exe") (Join-Path $Dest "zig.exe") -Force
  Copy-Item (Join-Path $Tmp "$Name\LICENSE") (Join-Path $Zig "LICENSE") -Force
  if (-not (Test-Path (Join-Path $Zig "lib\std\std.zig"))) {
    # bibliothèque commune à tous les hôtes (non allégée ici : outils/elaguer_zig.sh sous sh)
    Copy-Item (Join-Path $Tmp "$Name\lib") (Join-Path $Zig "lib") -Recurse -Force
  }
  Write-Host "Zig $Version installé : zig\windows-$Arch\zig.exe"
  foreach ($d in "linZG", "macZG", "winZG") {
    if (Test-Path (Join-Path $Here $d)) { Write-Host "ancien dossier $d\ inutilisé : il peut être supprimé" }
  }
} finally {
  Remove-Item -Recurse -Force $Tmp
}
