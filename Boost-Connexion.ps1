#Requires -Version 5.1
<#
  BOOST CONNEXION - mesure, optimise, re-mesure, genere un rapport.
  Utilisation normale : double-clic sur LANCER-Boost.bat
  Retour en arriere   : double-clic sur ANNULER-Boost.bat
  Test sans rien modifier : powershell -File Boost-Connexion.ps1 -MeasureOnly
#>
param([switch]$Revert, [switch]$MeasureOnly)
$ErrorActionPreference = 'Stop'
$Here   = Split-Path -Parent $MyInvocation.MyCommand.Path
$Backup = Join-Path $Here 'sauvegarde-reglages.json'
$Desk   = [Environment]::GetFolderPath('Desktop')

function Test-Admin {
  ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
if (-not $MeasureOnly -and -not (Test-Admin)) {
  Write-Host "Il faut lancer en administrateur : utilise LANCER-Boost.bat (clic droit > Executer en tant qu'administrateur)." -ForegroundColor Red
  exit 1
}

$Domains = 'google.com','youtube.com','amazon.fr','leboncoin.fr','vinted.fr','facebook.com','instagram.com','netflix.com','lemonde.fr','wikipedia.org','twitch.tv','orange.fr'
$Pages   = 'https://www.wikipedia.org','https://www.lemonde.fr','https://www.cloudflare.com','https://www.google.com','https://www.vinted.fr','https://www.orange.fr'
$DoKey   = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config'

function Get-RealAdapters {
  Get-NetAdapter | Where-Object {
    $_.Status -eq 'Up' -and
    $_.InterfaceDescription -notmatch 'Virtual|VPN|TAP|Bluetooth|Loopback|VMware|Hyper-V|Npcap|Tunnel|Miniport' -and
    $_.Name -notmatch 'vEthernet'
  }
}
function Get-Median($a) { $s = @($a | Sort-Object); if ($s.Count -eq 0) { return 0 }; $s[[int][math]::Floor(($s.Count - 1) / 2)] }
function Get-Pct($before, $after) { if ($before -le 0) { return 0 }; [math]::Round((($before - $after) / $before) * 100) }
function Get-PctIfAvailable($before, $after) {
  if ($null -eq $before -or $null -eq $after -or $before -le 0) { return $null }
  Get-Pct $before $after
}
function Format-Milliseconds($value) {
  if ($null -eq $value) { return 'N/D' }
  return "$value ms"
}

function Measure-Net {
  param([string]$Label)
  Write-Host "  Mesure $Label : DNS..." -NoNewline
  $dns = @()
  $dnsFailures = 0
  foreach ($p in 1..3) {
    foreach ($d in $Domains) {
      Clear-DnsClientCache
      $timer = [Diagnostics.Stopwatch]::StartNew()
      try {
        $answer = @(Resolve-DnsName $d -Type A -DnsOnly -ErrorAction Stop)
        if ($answer.Count -eq 0) { throw "Aucune reponse DNS pour $d" }
        $timer.Stop()
        $dns += $timer.Elapsed.TotalMilliseconds
      } catch {
        $timer.Stop()
        $dnsFailures++
      }
    }
  }
  Write-Host " ping..." -NoNewline
  $png = New-Object Net.NetworkInformation.Ping
  $rt = @(); $lost = 0
  foreach ($i in 1..20) {
    try { $r = $png.Send('1.1.1.1', 1000); if ($r.Status -eq 'Success') { $rt += $r.RoundtripTime } else { $lost++ } } catch { $lost++ }
    Start-Sleep -Milliseconds 100
  }
  $jit = 0
  if ($rt.Count -gt 1) { $d2 = @(); for ($i = 1; $i -lt $rt.Count; $i++) { $d2 += [math]::Abs($rt[$i] - $rt[$i-1]) }; $jit = ($d2 | Measure-Object -Average).Average }
  Write-Host " pages..." -NoNewline
  $pg = @()
  $pageFailures = 0
  foreach ($pass in 1..2) {
    foreach ($u in $Pages) {
      Clear-DnsClientCache
      $timer = [Diagnostics.Stopwatch]::StartNew()
      try {
        Invoke-WebRequest $u -UseBasicParsing -TimeoutSec 15 -ErrorAction Stop | Out-Null
        $timer.Stop()
        $pg += $timer.Elapsed.TotalMilliseconds
      } catch {
        $timer.Stop()
        $pageFailures++
      }
    }
  }
  Write-Host " ok"
  [pscustomobject]@{
    DnsAvg       = if ($dns.Count) { [math]::Round(($dns | Measure-Object -Average).Average, 1) } else { $null }
    DnsMedian    = if ($dns.Count) { [math]::Round((Get-Median $dns), 1) } else { $null }
    DnsSuccess   = $dns.Count
    DnsFailures  = $dnsFailures
    PingAvg      = if ($rt.Count) { [math]::Round(($rt | Measure-Object -Average).Average, 1) } else { $null }
    Jitter       = if ($rt.Count -gt 1) { [math]::Round($jit, 1) } else { $null }
    Loss         = $lost * 5
    Pages        = if ($pg.Count) { [math]::Round(($pg | Measure-Object -Average).Average, 0) } else { $null }
    PageSuccess  = $pg.Count
    PageFailures = $pageFailures
  }
}

function Invoke-Boost {
  $ads = @(Get-RealAdapters)
  if ($ads.Count -eq 0) { throw "Aucune carte reseau active trouvee." }
  if (-not (Test-Path $Backup)) {
    $bk = [ordered]@{ date = (Get-Date -Format s); adapters = @(); doMode = $null; doExisted = $false }
    foreach ($a in $ads) {
      $reg = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($a.InterfaceGuid)"
      $ns  = (Get-ItemProperty $reg -Name NameServer -ErrorAction SilentlyContinue).NameServer
      $pm  = Get-NetAdapterPowerManagement -Name $a.Name -ErrorAction SilentlyContinue
      $bk.adapters += [ordered]@{
        name     = $a.Name
        auto     = [string]::IsNullOrWhiteSpace($ns)
        dns      = @((Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4).ServerAddresses)
        powerOff = if ($pm) { [string]$pm.AllowComputerToTurnOffDevice } else { $null }
      }
    }
    $cur = (Get-ItemProperty $DoKey -Name DODownloadMode -ErrorAction SilentlyContinue).DODownloadMode
    if ($null -ne $cur) { $bk.doMode = [int]$cur; $bk.doExisted = $true }
    $bk | ConvertTo-Json -Depth 5 | Set-Content -Path $Backup -Encoding UTF8
    Write-Host "  Reglages d'origine sauvegardes : $Backup"
  } else {
    Write-Host "  Une sauvegarde d'origine existe deja, elle est conservee."
  }
  foreach ($a in $ads) {
    Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses '1.1.1.1','9.9.9.9'
    Write-Host "  DNS rapide applique sur : $($a.Name)"
    try {
      $pm = Get-NetAdapterPowerManagement -Name $a.Name -ErrorAction Stop
      if ([string]$pm.AllowComputerToTurnOffDevice -eq 'Enabled') {
        Set-NetAdapterPowerManagement -Name $a.Name -AllowComputerToTurnOffDevice Disabled -ErrorAction Stop
        Write-Host "  Economie d'energie de la carte desactivee : $($a.Name)"
      }
    } catch {}
  }
  try {
    if (-not (Test-Path $DoKey)) { New-Item -Path $DoKey -Force | Out-Null }
    Set-ItemProperty -Path $DoKey -Name DODownloadMode -Value 0 -Type DWord
    Write-Host "  Windows Update n'utilise plus ta connexion pour partager des mises a jour (envoi P2P coupe)."
  } catch {}
  Clear-DnsClientCache
  Start-Sleep -Seconds 3
}

function Invoke-Restore {
  if (-not (Test-Path $Backup)) {
    Write-Host "Aucune sauvegarde trouvee : rien a annuler." -ForegroundColor Yellow
    return $true
  }

  try {
    $bk = Get-Content $Backup -Raw | ConvertFrom-Json -ErrorAction Stop
    if ($null -eq $bk.adapters) { throw "La sauvegarde ne contient aucune liste de cartes reseau valide." }
  } catch {
    Write-Host "Sauvegarde illisible : $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Le fichier original est conserve : $Backup" -ForegroundColor Yellow
    return $false
  }

  $restoreErrors = @()
  foreach ($b in $bk.adapters) {
    try {
      $a = Get-NetAdapter -Name $b.name -ErrorAction Stop
      if ($b.auto -or @($b.dns).Count -eq 0) {
        Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses -ErrorAction Stop
      } else {
        Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses @($b.dns) -ErrorAction Stop
      }
      if ($b.powerOff -eq 'Enabled') {
        Set-NetAdapterPowerManagement -Name $b.name -AllowComputerToTurnOffDevice Enabled -ErrorAction Stop
      }
      Write-Host "  Restaure : $($b.name)"
    } catch {
      $restoreErrors += "Carte '$($b.name)' : $($_.Exception.Message)"
      Write-Host "  Echec de restauration : $($b.name)" -ForegroundColor Red
    }
  }

  try {
    if ($bk.doExisted) {
      Set-ItemProperty -Path $DoKey -Name DODownloadMode -Value ([int]$bk.doMode) -Type DWord -ErrorAction Stop
    } else {
      Remove-ItemProperty -Path $DoKey -Name DODownloadMode -ErrorAction SilentlyContinue
    }
  } catch {
    $restoreErrors += "Delivery Optimization : $($_.Exception.Message)"
  }

  try { Clear-DnsClientCache -ErrorAction Stop } catch {
    $restoreErrors += "Cache DNS : $($_.Exception.Message)"
  }

  if ($restoreErrors.Count -gt 0) {
    Write-Host ""
    Write-Host "Restauration incomplete. La sauvegarde originale est conservee pour permettre une nouvelle tentative :" -ForegroundColor Red
    Write-Host $Backup -ForegroundColor Yellow
    foreach ($restoreError in $restoreErrors) {
      Write-Host " - $restoreError" -ForegroundColor Red
    }
    return $false
  }

  try {
    Move-Item $Backup ($Backup + '.restaure') -Force -ErrorAction Stop
  } catch {
    Write-Host "Les reglages ont ete restaures, mais le fichier de sauvegarde n'a pas pu etre archive : $($_.Exception.Message)" -ForegroundColor Yellow
    return $false
  }

  Write-Host "Reglages d'origine restaures." -ForegroundColor Green
  return $true
}

function Write-Report($b, $a) {
  $rows = @(
    @('Resolution DNS moyenne', (Format-Milliseconds $b.DnsAvg), (Format-Milliseconds $a.DnsAvg), (Get-PctIfAvailable $b.DnsAvg $a.DnsAvg)),
    @('Resolution DNS mediane', (Format-Milliseconds $b.DnsMedian), (Format-Milliseconds $a.DnsMedian), (Get-PctIfAvailable $b.DnsMedian $a.DnsMedian)),
    @('Requetes DNS reussies / echouees', "$($b.DnsSuccess) / $($b.DnsFailures)", "$($a.DnsSuccess) / $($a.DnsFailures)", $null),
    @('Temps moyen de reponse HTTP (6 sites)', (Format-Milliseconds $b.Pages), (Format-Milliseconds $a.Pages), (Get-PctIfAvailable $b.Pages $a.Pages)),
    @('Reponses HTTP reussies / echouees', "$($b.PageSuccess) / $($b.PageFailures)", "$($a.PageSuccess) / $($a.PageFailures)", $null),
    @('Latence (ping)', (Format-Milliseconds $b.PingAvg), (Format-Milliseconds $a.PingAvg), (Get-PctIfAvailable $b.PingAvg $a.PingAvg)),
    @('Gigue (stabilite)', (Format-Milliseconds $b.Jitter), (Format-Milliseconds $a.Jitter), (Get-PctIfAvailable $b.Jitter $a.Jitter)),
    @('Paquets perdus', "$($b.Loss) %", "$($a.Loss) %", $null)
  )
  $tr = ''
  foreach ($r in $rows) {
    $g = ''; $cls = 'n'
    if ($null -ne $r[3]) {
      if ($r[3] -gt 0) { $g = "-$($r[3]) %"; $cls = 'g' } elseif ($r[3] -lt 0) { $g = "+$([math]::Abs($r[3])) %"; $cls = 'w' } else { $g = '0 %' }
    }
    $tr += "<tr><td>$($r[0])</td><td>$($r[1])</td><td>$($r[2])</td><td class='$cls'>$g</td></tr>"
  }
  $date = Get-Date -Format 'dd/MM/yyyy HH:mm'
  $html = @"
<!DOCTYPE html><html lang="fr"><head><meta charset="utf-8"><title>Rapport Boost Connexion</title>
<style>body{font:16px/1.5 system-ui,Segoe UI,sans-serif;background:#0f1419;color:#e8edf2;max-width:760px;margin:30px auto;padding:0 18px}
h1{margin-bottom:4px}.s{color:#93a1b0}table{width:100%;border-collapse:collapse;background:#18202a;border-radius:12px;overflow:hidden;margin:18px 0}
th,td{padding:11px 14px;text-align:left;border-bottom:1px solid #27323f}th{color:#93a1b0;font-size:.8rem;text-transform:uppercase}
.g{color:#3ddc97;font-weight:700}.w{color:#ffb454;font-weight:700}.n{color:#93a1b0}.box{background:#1d2530;border-left:3px solid #ffb454;padding:12px 16px;border-radius:8px;font-size:.92rem}</style></head><body>
<h1>Rapport Boost Connexion</h1><p class="s">$date &middot; mesures avant / apres sur cet ordinateur</p>
<table><tr><th>Indicateur</th><th>Avant</th><th>Apres</th><th>Evolution</th></tr>$tr</table>
<p class="box"><b>A savoir :</b> ce boost reduit les temps d'attente (DNS, economie d'energie de la carte, partage Windows Update). Il n'augmente pas le debit de ton abonnement. Les temps DNS et HTTP ne prennent en compte que les requetes reussies ; les echecs sont affiches separement et ne sont jamais comptes comme des reponses instantanees. Le temps HTTP mesure la reponse de la requete, pas le chargement complet d'une page dans un navigateur. Les resultats varient selon l'heure et la box. Un pourcentage negatif en vert = amelioration ; en orange = hausse.</p>
</body></html>
"@
  $path = Join-Path $Desk ("Rapport-Boost-Connexion-{0}.html" -f (Get-Date -Format 'yyyyMMdd-HHmm'))
  Set-Content -Path $path -Value $html -Encoding UTF8
  return $path
}

Write-Host ""
Write-Host "=== BOOST CONNEXION ===" -ForegroundColor Cyan
if ($Revert) { if (-not (Invoke-Restore)) { exit 1 }; exit 0 }

Write-Host "1/3 Mesure AVANT (environ 1 minute, ne lance rien d'autre)"
$before = Measure-Net 'avant'
if ($MeasureOnly) {
  $before | Format-List
  exit 0
}
Write-Host "2/3 Optimisation"
Invoke-Boost
Write-Host "3/3 Mesure APRES"
$after = Measure-Net 'apres'
$rep = Write-Report $before $after
Write-Host ""
Write-Host "Termine. Rapport : $rep" -ForegroundColor Green
Write-Host "Pour tout annuler : ANNULER-Boost.bat"
try { Start-Process $rep } catch {}
