#Requires -Version 5.1
# Construit BoostInternet.exe avec le compilateur C# fourni par Windows.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

$compilerCandidates = @(
    (Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'),
    (Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe')
)
$csc = $compilerCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $csc) { throw 'Compilateur C# .NET Framework introuvable. Verifie que .NET Framework 4.x est installe.' }

$scripts = @('Boost-Connexion.ps1', 'Diagnostic-Reseau.ps1', 'Diagnostic-Intelligent.ps1', 'Suivi-Connexion.ps1', 'Dashboard-Boost.ps1', 'Dashboard-Tools.psm1', 'Network-Quality.psm1', 'Benchmark-History.psm1', 'Network-Diagnostics.psm1')
foreach ($script in $scripts) {
    $path = Join-Path $root $script
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Fichier requis introuvable : $script" }
}

$launcher = Join-Path $root 'launcher\BoostInternet.cs'
if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) { throw "Source du lanceur introuvable : $launcher" }
$resources = @($scripts | ForEach-Object { "/resource:`"$(Join-Path $root $_)`",$_" })
$output = Join-Path $root 'BoostInternet.exe'
& $csc /nologo /target:winexe /optimize+ /platform:anycpu "/out:$output" /reference:System.Windows.Forms.dll /reference:System.Drawing.dll @resources $launcher
if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $output -PathType Leaf)) { throw 'La compilation de BoostInternet.exe a echoue.' }
Get-Item -LiteralPath $output | Select-Object Name, Length, LastWriteTime
