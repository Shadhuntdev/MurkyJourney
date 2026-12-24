<#
  MurkyJourney - scripts/deploy.ps1

  Copia el addon a las carpetas AddOns de los clientes instalados (Retail y
  Forever), igual que se mantiene TooltipExtraData: copias normales, sin enlaces.
  Solo copia lo que el juego necesita: el TOC, los archivos .lua que lista el TOC,
  Assets/*.tga, Assets/*.ogg y CHANGELOG.md. Los archivos que sobran en el destino se borran,
  para que la carpeta del juego quede igual que el repositorio.

  Uso:
    powershell -ExecutionPolicy Bypass -File scripts\deploy.ps1
    powershell -ExecutionPolicy Bypass -File scripts\deploy.ps1 -Flavors _retail_
    powershell -ExecutionPolicy Bypass -File scripts\deploy.ps1 -WowRoot "D:\Games\World of Warcraft"

  Después, /reload en el juego (si solo cambian archivos .lua o .tga; si cambia
  el TOC o se añaden archivos nuevos, hay que reiniciar el cliente).
#>
[CmdletBinding()]
param(
    [string]$WowRoot = "C:\Blizzard\World of Warcraft",
    [string[]]$Flavors = @("_retail_", "_forever_")
)

$ErrorActionPreference = "Stop"

$Root = Split-Path -Parent $PSScriptRoot
$AddonName = "MurkyJourney"
$Toc = Join-Path $Root "$AddonName.toc"

# Archivos del paquete, como rutas relativas
$files = New-Object System.Collections.Generic.List[string]
$files.Add("$AddonName.toc")
$files.Add("CHANGELOG.md")
foreach ($line in Get-Content -LiteralPath $Toc) {
    $t = $line.Trim()
    if ($t -eq "" -or $t.StartsWith("#")) { continue }
    $files.Add(($t -replace '/', '\'))
}
foreach ($asset in Get-ChildItem -LiteralPath (Join-Path $Root "Assets") -File | Where-Object { $_.Extension -in ".tga", ".ogg" }) {
    $files.Add("Assets\" + $asset.Name)
}

foreach ($rel in $files) {
    if (-not (Test-Path -LiteralPath (Join-Path $Root $rel))) {
        throw "Falta el archivo: $rel"
    }
}

foreach ($flavor in $Flavors) {
    $addons = Join-Path $WowRoot "$flavor\Interface\AddOns"
    if (-not (Test-Path -LiteralPath $addons)) {
        Write-Warning "No existe $addons (se omite)"
        continue
    }
    $dest = Join-Path $addons $AddonName
    $copied = 0
    foreach ($rel in $files) {
        $src = Join-Path $Root $rel
        $dst = Join-Path $dest $rel
        $dir = Split-Path -Parent $dst
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Copy-Item -LiteralPath $src -Destination $dst -Force
        $copied++
    }

    # Quitar lo que ya no forma parte del addon
    $wanted = New-Object System.Collections.Generic.HashSet[string]([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($rel in $files) { [void]$wanted.Add($rel) }
    $removed = 0
    foreach ($f in Get-ChildItem -LiteralPath $dest -Recurse -File) {
        $rel = $f.FullName.Substring($dest.Length + 1)
        if (-not $wanted.Contains($rel)) {
            Remove-Item -LiteralPath $f.FullName -Force
            $removed++
        }
    }
    Get-ChildItem -LiteralPath $dest -Recurse -Directory | Sort-Object { $_.FullName.Length } -Descending |
        Where-Object { -not (Get-ChildItem -LiteralPath $_.FullName -Force) } |
        ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force }

    Write-Host ("{0}: {1} archivos copiados, {2} borrados -> {3}" -f $flavor, $copied, $removed, $dest)
}
