#Requires -Version 5.1
<#
  TEST DNS - compare plusieurs resolvers sans modifier la configuration Windows.
  Utilisation : double-clic sur TEST-DNS.bat
#>
$ErrorActionPreference = 'Stop'

$Resolvers = @(
  [pscustomobject]@{ Name = 'Cloudflare'; Address = '1.1.1.1' },
  [pscustomobject]@{ Name = 'Google'; Address = '8.8.8.8' },
  [pscustomobject]@{ Name = 'Quad9'; Address = '9.9.9.9' }
)
$Domains = @('example.com', 'wikipedia.org', 'github.com', 'microsoft.com', 'cloudflare.com', 'amazon.fr')
$Passes = 3

function Get-Median($Values) {
  $sorted = @($Values | Sort-Object)
  if ($sorted.Count -eq 0) { return $null }
  $middle = [int][math]::Floor($sorted.Count / 2)
  if (($sorted.Count % 2) -eq 0) {
    return ([double]$sorted[$middle - 1] + [double]$sorted[$middle]) / 2
  }
  return [double]$sorted[$middle]
}

Write-Host ''
Write-Host '=== COMPARAISON DNS (LECTURE SEULE) ===' -ForegroundColor Cyan
Write-Host 'Aucun DNS Windows ne sera modifie.' -ForegroundColor Green
Write-Host 'Le test envoie des requetes DNS aux serveurs publics selectionnes.'
Write-Host ''

$results = New-Object System.Collections.Generic.List[object]
foreach ($resolver in $Resolvers) {
  Write-Host ('Test de {0} ({1})...' -f $resolver.Name, $resolver.Address)
  $times = New-Object System.Collections.Generic.List[double]
  $failures = 0

  foreach ($pass in 1..$Passes) {
    foreach ($domain in $Domains) {
      $timer = [Diagnostics.Stopwatch]::StartNew()
      try {
        $answers = @(Resolve-DnsName -Name $domain -Type A -DnsOnly -Server $resolver.Address -ErrorAction Stop)
        if ($answers.Count -eq 0) { throw 'Reponse DNS vide' }
        $timer.Stop()
        $times.Add($timer.Elapsed.TotalMilliseconds)
      } catch {
        $timer.Stop()
        $failures++
      }
    }
  }

  $average = $null
  $median = Get-Median $times
  if ($times.Count -gt 0) {
    $average = [math]::Round((($times | Measure-Object -Average).Average), 1)
    $median = [math]::Round($median, 1)
  }

  $results.Add([pscustomobject]@{
    Name = $resolver.Name
    Address = $resolver.Address
    AverageMs = $average
    MedianMs = $median
    Success = $times.Count
    Failures = $failures
  })
}

$ordered = @($results | Where-Object { $null -ne $_.MedianMs } | Sort-Object MedianMs)
$lines = New-Object System.Collections.Generic.List[string]
$lines.Add('COMPARAISON DE SERVEURS DNS')
$lines.Add(('Date : {0}' -f (Get-Date -Format 'dd/MM/yyyy HH:mm:ss')))
$lines.Add(('Echantillon : {0} domaines x {1} passes par serveur' -f $Domains.Count, $Passes))
$lines.Add('Methode : requetes A directes, temps mesures localement avec Stopwatch.')
$lines.Add('')

foreach ($result in $results) {
  $avgText = if ($null -ne $result.AverageMs) { "$($result.AverageMs) ms" } else { 'N/D' }
  $medText = if ($null -ne $result.MedianMs) { "$($result.MedianMs) ms" } else { 'N/D' }
  $lines.Add(('{0} ({1}) : moyenne {2}, mediane {3}, reussites {4}, echecs {5}' -f $result.Name, $result.Address, $avgText, $medText, $result.Success, $result.Failures))
}

$lines.Add('')
if ($ordered.Count -gt 0) {
  $lines.Add(('Plus faible mediane mesuree : {0} ({1}) a {2} ms.' -f $ordered[0].Name, $ordered[0].Address, $ordered[0].MedianMs))
} else {
  $lines.Add('Aucun serveur DNS n''a repondu correctement. Verifie le reseau ou un eventuel blocage DNS.')
}
$lines.Add('')
$lines.Add('IMPORTANT : le resultat est indicatif et peut varier selon le reseau, le routage et la charge.')
$lines.Add('Le DNS le plus rapide n''est pas automatiquement le meilleur choix pour la confidentialite ou le filtrage familial/entreprise.')
$lines.Add('Ce test ne change aucun parametre DNS. Le choix final reste manuel.')

$path = Join-Path ([Environment]::GetFolderPath('Desktop')) ('Comparaison-DNS-{0}.txt' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$lines | Set-Content -Path $path -Encoding UTF8
Write-Host ''
$results | Format-Table Name, Address, AverageMs, MedianMs, Success, Failures -AutoSize
Write-Host ('Rapport enregistre : {0}' -f $path) -ForegroundColor Green
try { Start-Process notepad.exe -ArgumentList ('"{0}"' -f $path) } catch {}
