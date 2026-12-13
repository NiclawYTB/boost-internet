#Requires -Version 5.1
# Construit BoostInternet.exe, un EXE autonome, avec le compilateur C# fourni par Windows.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

$compilerCandidates = @(
    (Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'),
    (Join-Path $env:WINDIR 'Microsoft.NET\Framework\v4.0.30319\csc.exe')
)
$csc = $compilerCandidates | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
if (-not $csc) { throw 'Compilateur C# .NET Framework introuvable. Vérifie que .NET Framework 4.x est installé.' }

# Liste explicite : chaque script/module appelé par le dashboard doit être embarqué.
$scripts = @(
    'Boost-Connexion.ps1',
    'Diagnostic-Reseau.ps1',
    'Diagnostic-Intelligent.ps1',
    'Suivi-Connexion.ps1',
    'Dashboard-Boost.ps1',
    'Dashboard-Tools.psm1',
    'Network-Quality.psm1',
    'Benchmark-History.psm1',
    'Network-Diagnostics.psm1'
)
$missing = @($scripts | Where-Object { -not (Test-Path -LiteralPath (Join-Path $root $_) -PathType Leaf) })
if ($missing.Count) { throw ('Packaging incomplet. Fichier(s) requis manquant(s) : ' + ($missing -join ', ')) }
if (@($scripts | Select-Object -Unique).Count -ne $scripts.Count) { throw 'La liste des ressources contient des doublons.' }

$launcher = Join-Path $root 'launcher\BoostInternet.cs'
if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) { throw 'Source du lanceur introuvable : launcher\BoostInternet.cs' }

$resources = @($scripts | ForEach-Object {
    '/resource:"' + (Join-Path $root $_) + '",' + $_
})
$output = Join-Path $root 'BoostInternet.exe'
$staging = Join-Path $root '.BoostInternet.build.exe'
if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Force }

try {
    & $csc /nologo /target:winexe /optimize+ /debug- /platform:anycpu "/out:$staging" /reference:System.Windows.Forms.dll /reference:System.Drawing.dll @resources $launcher
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $staging -PathType Leaf)) {
        throw 'La compilation de BoostInternet.exe a échoué. Le binaire précédent est conservé.'
    }

    $bytes = [System.IO.File]::ReadAllBytes($staging)
    if ($bytes.Length -lt 2 -or $bytes[0] -ne 0x4D -or $bytes[1] -ne 0x5A) {
        throw 'Le fichier compilé ne possède pas un en-tête Windows EXE valide.'
    }

    # Remplacement uniquement après compilation et validation réussies.
    if (Test-Path -LiteralPath $output) { [System.IO.File]::Replace($staging, $output, [NullString]::Value) }
    else { [System.IO.File]::Move($staging, $output) }
    $file = Get-Item -LiteralPath $output
    [pscustomobject]@{
        Name = $file.Name
        Length = $file.Length
        SHA256 = (Get-FileHash -LiteralPath $output -Algorithm SHA256).Hash
        LastWriteTime = $file.LastWriteTime
        EmbeddedResources = $scripts.Count
    }
}
finally {
    if (Test-Path -LiteralPath $staging) { Remove-Item -LiteralPath $staging -Force -ErrorAction SilentlyContinue }
}
