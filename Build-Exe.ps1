#Requires -Version 5.1
# Construit BoostInternet.exe : un lanceur .NET Framework qui embarque tous les scripts.
# Aucun outil a installer : utilise le compilateur C# fourni avec Windows.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$csc = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (-not (Test-Path $csc)) { throw "Compilateur introuvable : $csc" }
$scripts = 'Boost-Connexion.ps1','Diagnostic-Reseau.ps1','Suivi-Connexion.ps1','Dashboard-Boost.ps1','Dashboard-Tools.psm1'
$res = $scripts | ForEach-Object { "/resource:`"$(Join-Path $root $_)`",$_" }
$out = Join-Path $root 'BoostInternet.exe'
& $csc /nologo /target:winexe /optimize+ /platform:anycpu "/out:$out" `
  /reference:System.Windows.Forms.dll /reference:System.Drawing.dll @res (Join-Path $root 'launcher\BoostInternet.cs')
if ($LASTEXITCODE -ne 0) { throw 'La compilation a echoue.' }
Get-Item $out | Select-Object Name, Length
