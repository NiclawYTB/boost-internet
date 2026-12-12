#Requires -Version 5.1
<#
  DIAGNOSTIC RESEAU - collecte des informations locales sans modifier Windows.
  Utilisation : double-clic sur DIAGNOSTIC-Reseau.bat
#>
$ErrorActionPreference = 'Stop'

function Get-JoinedValues($items) {
  $values = @($items | ForEach-Object { [string]$_ } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
  if ($values.Count -eq 0) { return 'Non disponible' }
  return ($values -join ', ')
}

Write-Host ''
Write-Host '=== DIAGNOSTIC RESEAU (LECTURE SEULE) ===' -ForegroundColor Cyan
Write-Host 'Aucun parametre reseau ne sera modifie.' -ForegroundColor Green

$report = New-Object System.Collections.Generic.List[string]
$report.Add('DIAGNOSTIC RESEAU WINDOWS')
$report.Add(('Date : {0}' -f (Get-Date -Format 'dd/MM/yyyy HH:mm:ss')))
$report.Add('Mode : lecture seule - aucun reglage modifie')
$report.Add('')

try {
  $adapters = @(Get-NetAdapter -ErrorAction Stop | Where-Object { $_.Status -eq 'Up' })
  if ($adapters.Count -eq 0) {
    $report.Add('Aucune carte reseau active detectee.')
  }

  foreach ($adapter in $adapters) {
    $report.Add(('--- {0} ---' -f $adapter.Name))
    $report.Add(('Etat : {0}' -f $adapter.Status))
    $report.Add(('Type : {0}' -f $adapter.InterfaceDescription))
    $report.Add(('Vitesse du lien : {0}' -f $adapter.LinkSpeed))

    try {
      $ip = Get-NetIPConfiguration -InterfaceIndex $adapter.ifIndex -ErrorAction Stop
      $ipv4 = @($ip.IPv4Address | ForEach-Object { $_.IPAddress })
      $gateways = @($ip.IPv4DefaultGateway | ForEach-Object { $_.NextHop })
      $dns = @((Get-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses)
      $report.Add(('Adresse IPv4 : {0}' -f (Get-JoinedValues $ipv4)))
      $report.Add(('Passerelle : {0}' -f (Get-JoinedValues $gateways)))
      $report.Add(('DNS IPv4 : {0}' -f (Get-JoinedValues $dns)))
    } catch {
      $report.Add(('Configuration IP indisponible : {0}' -f $_.Exception.Message))
    }

    try {
      $mtu = Get-NetIPInterface -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction Stop |
        Select-Object -First 1 -ExpandProperty NlMtu
      $report.Add(('MTU IPv4 : {0}' -f $mtu))
    } catch {
      $report.Add('MTU IPv4 : Non disponible')
    }

    try {
      $stats = Get-NetAdapterStatistics -Name $adapter.Name -ErrorAction Stop
      $report.Add(('Erreurs paquets recus / envoyes : {0} / {1}' -f $stats.ReceivedPacketErrors, $stats.OutboundPacketErrors))
      $report.Add(('Paquets rejetes recus / envoyes : {0} / {1}' -f $stats.ReceivedDiscardedPackets, $stats.OutboundDiscardedPackets))
    } catch {
      $report.Add('Statistiques carte reseau : Non disponibles')
    }
    $report.Add('')
  }
} catch {
  $report.Add(('Erreur de lecture des cartes reseau : {0}' -f $_.Exception.Message))
}

try {
  $profiles = @(Get-NetConnectionProfile -ErrorAction Stop)
  $report.Add('--- PROFILS RESEAU ---')
  foreach ($profile in $profiles) {
    $report.Add(('{0} : {1} ({2})' -f $profile.Name, $profile.NetworkCategory, $profile.IPv4Connectivity))
  }
} catch {
  $report.Add('Profils reseau : Non disponibles')
}

$path = Join-Path ([Environment]::GetFolderPath('Desktop')) ('Diagnostic-Reseau-{0}.txt' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
$report | Set-Content -Path $path -Encoding UTF8
Write-Host ''
Write-Host ('Diagnostic termine : {0}' -f $path) -ForegroundColor Green
Write-Host 'Tu peux partager ce fichier pour obtenir des conseils adaptes a ta connexion.'
try { Start-Process notepad.exe -ArgumentList ('"{0}"' -f $path) } catch {}
