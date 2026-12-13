#Requires -Version 5.1
# Construit BoostInternet-Client.exe : version simplifiee du tableau de bord (sans test de debit,
# sans outils de diagnostic ni recommandations ; un bouton ouvre speedtest.net).
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$csc = @((Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'), (Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe')) |
    Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
if (-not $csc) { throw 'Compilateur C# .NET Framework introuvable.' }

# Le lanceur attend une ressource nommee Dashboard-Boost.ps1 : on y embarque Dashboard-Client.ps1.
$resources = [ordered]@{
    'Dashboard-Boost.ps1'    = 'Dashboard-Client.ps1'
    'Dashboard-Tools.psm1'   = 'Dashboard-Tools.psm1'
    'Network-Quality.psm1'   = 'Network-Quality.psm1'
    'Benchmark-History.psm1' = 'Benchmark-History.psm1'
    'Boost-Connexion.ps1'    = 'Boost-Connexion.ps1'
}
foreach ($file in $resources.Values) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $file) -PathType Leaf)) { throw "Fichier requis manquant : $file" }
}
$launcher = Join-Path $root 'launcher\BoostInternet.cs'
$args = @($resources.GetEnumerator() | ForEach-Object { '/resource:"' + (Join-Path $root $_.Value) + '",' + $_.Key })
$output = Join-Path $root 'BoostInternet-Client.exe'
$staging = Join-Path $root '.BoostInternet-Client.build.exe'
if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Force }
try {
    & $csc /nologo /target:winexe /optimize+ /debug- /platform:anycpu "/out:$staging" /reference:System.Windows.Forms.dll /reference:System.Drawing.dll @args $launcher
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $staging -PathType Leaf)) { throw 'La compilation de BoostInternet-Client.exe a échoué.' }
    Move-Item -LiteralPath $staging -Destination $output -Force
    $f = Get-Item -LiteralPath $output
    [pscustomobject]@{ Name = $f.Name; Length = $f.Length; SHA256 = (Get-FileHash -LiteralPath $output -Algorithm SHA256).Hash; EmbeddedResources = $resources.Count }
}
finally { if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Force -ErrorAction SilentlyContinue } }
