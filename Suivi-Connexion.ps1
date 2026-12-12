#Requires -Version 5.1
<#
  SUIVI CONNEXION - surveille la latence et les pertes sans modifier Windows.
  Usage : powershell -ExecutionPolicy Bypass -File Suivi-Connexion.ps1
  Options : -Samples 30 -IntervalSeconds 2
#>
[CmdletBinding()]
param(
  [ValidateRange(1, 300)][int]$Samples = 30,
  [ValidateRange(1, 10)][int]$IntervalSeconds = 2
)

$ErrorActionPreference = 'Stop'

function Get-DefaultGateway {
  $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
    Where-Object { $_.NextHop -and $_.NextHop -ne '0.0.0.0' } |
    Sort-Object RouteMetric, InterfaceMetric |
    Select-Object -First 1
  if ($route) { return [string]$route.NextHop }
  return $null
}

function Invoke-PingSample {
  param([System.Net.NetworkInformation.Ping]$Client, [string]$Target)
  if ([string]::IsNullOrWhiteSpace($Target)) {
    return [pscustomobject]@{ Target = $Target; Status = 'Unavailable'; LatencyMs = $null }
  }
  try {
    $reply = $Client.Send($Target, 1200)
    if ($reply.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) {
      return [pscustomobject]@{ Target = $Target; Status = 'Success'; LatencyMs = [double]$reply.RoundtripTime }
    }
    return [pscustomobject]@{ Target = $Target; Status = [string]$reply.Status; LatencyMs = $null }
  } catch {
    return [pscustomobject]@{ Target = $Target; Status = 'Error'; LatencyMs = $null }
  }
}

$gateway = Get-DefaultGateway
$targets = @(
  [pscustomobject]@{ Label = 'Passerelle'; Address = $gateway },
  [pscustomobject]@{ Label = 'Internet (1.1.1.1)'; Address = '1.1.1.1' }
)

Write-Host ''
Write-Host '=== SUIVI DE CONNEXION ===' -ForegroundColor Cyan
Write-Host 'Mode lecture seule : aucun parametre reseau ne sera modifie.'
if ($gateway) { Write-Host "Passerelle detectee : $gateway" }
else { Write-Host 'Aucune passerelle IPv4 detectee.' -ForegroundColor Yellow }
Write-Host "Echantillons : $Samples | Intervalle : $IntervalSeconds seconde(s)"
Write-Host 'Appuie sur Ctrl+C pour arreter.'
Write-Host ''

$results = New-Object System.Collections.Generic.List[object]
$ping = New-Object System.Net.NetworkInformation.Ping
try {
  for ($i = 1; $i -le $Samples; $i++) {
    $timestamp = Get-Date
    $row = [ordered]@{
      Date = $timestamp.ToString('yyyy-MM-dd HH:mm:ss')
      Sample = $i
    }
    foreach ($target in $targets) {
      $sample = Invoke-PingSample -Client $ping -Target $target.Address
      $prefix = if ($target.Label -eq 'Passerelle') { 'Gateway' } else { 'Internet' }
      $row["${prefix}Status"] = $sample.Status
      $row["${prefix}Ms"] = $sample.LatencyMs
      $display = if ($null -ne $sample.LatencyMs) { "$($sample.LatencyMs) ms" } else { $sample.Status }
      Write-Host ("[{0}/{1}] {2} : {3}" -f $i, $Samples, $target.Label, $display)
    }
    $results.Add([pscustomobject]$row)
    if ($i -lt $Samples) { Start-Sleep -Seconds $IntervalSeconds }
  }
} finally {
  $ping.Dispose()
}

function Get-MonitorStats {
  param([object[]]$Rows, [string]$StatusProperty, [string]$LatencyProperty)
  $attempted = @($Rows | Where-Object { $_.$StatusProperty -ne 'Unavailable' })
  $valid = @($attempted | Where-Object { $_.$StatusProperty -eq 'Success' -and $null -ne $_.$LatencyProperty })
  $lost = $attempted.Count - $valid.Count
  $values = @($valid | ForEach-Object { [double]$_.$LatencyProperty } | Sort-Object)
  $average = if ($values.Count) { [math]::Round(($values | Measure-Object -Average).Average, 1) } else { $null }
  $median = if ($values.Count) {
    $middle = [int][math]::Floor($values.Count / 2)
    if (($values.Count % 2) -eq 0) { [math]::Round(($values[$middle - 1] + $values[$middle]) / 2, 1) }
    else { [math]::Round($values[$middle], 1) }
  } else { $null }
  [pscustomobject]@{
    Sent = $attempted.Count
    Received = $valid.Count
    Lost = $lost
    LossPercent = if ($attempted.Count) { [math]::Round(($lost / $attempted.Count) * 100, 1) } else { $null }
    AverageMs = $average
    MedianMs = $median
    MinimumMs = if ($values.Count) { $values[0] } else { $null }
    MaximumMs = if ($values.Count) { $values[-1] } else { $null }
  }
}

$allRows = @($results.ToArray())
$gatewayStats = Get-MonitorStats -Rows $allRows -StatusProperty 'GatewayStatus' -LatencyProperty 'GatewayMs'
$internetStats = Get-MonitorStats -Rows $allRows -StatusProperty 'InternetStatus' -LatencyProperty 'InternetMs'

Write-Host ''
Write-Host '--- BILAN ---' -ForegroundColor Cyan
foreach ($entry in @(
  [pscustomobject]@{ Name = 'Passerelle'; Stats = $gatewayStats },
  [pscustomobject]@{ Name = 'Internet'; Stats = $internetStats }
)) {
  $s = $entry.Stats
  $avg = if ($null -ne $s.AverageMs) { "$($s.AverageMs) ms" } else { 'N/D' }
  $med = if ($null -ne $s.MedianMs) { "$($s.MedianMs) ms" } else { 'N/D' }
  Write-Host ("{0} : {1}/{2} reponses, {3}% pertes, moyenne {4}, mediane {5}" -f $entry.Name, $s.Received, $s.Sent, $s.LossPercent, $avg, $med)
}

$desktop = [Environment]::GetFolderPath('Desktop')
$file = Join-Path $desktop ("Suivi-Connexion-{0}.csv" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$allRows | Export-Csv -Path $file -NoTypeInformation -Encoding UTF8
Write-Host ''
Write-Host "Donnees detaillees exportees : $file" -ForegroundColor Green
Write-Host 'Note : une perte vers 1.1.1.1 peut venir du filtrage ICMP distant ; compare avec la passerelle et plusieurs mesures.'
