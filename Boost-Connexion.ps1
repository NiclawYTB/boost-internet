#Requires -Version 5.1
<#
  BOOST CONNEXION - mesure, optimise, re-mesure, genere un rapport.
  Utilisation normale : double-clic sur LANCER-Boost.bat
  Retour en arriere   : double-clic sur ANNULER-Boost.bat
  Test sans rien modifier : powershell -File Boost-Connexion.ps1 -MeasureOnly
#>
param([switch]$Revert, [switch]$MeasureOnly)
$ErrorActionPreference = 'Stop'
$Here         = Split-Path -Parent $MyInvocation.MyCommand.Path
$BackupDir    = Join-Path $env:ProgramData 'BoostConnexion'
$Backup       = Join-Path $BackupDir 'sauvegarde-reglages.json'
$LegacyBackup = Join-Path $Here 'sauvegarde-reglages.json'
$Desk         = [Environment]::GetFolderPath('Desktop')

function Test-Admin {
  ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
if (-not $MeasureOnly -and -not (Test-Admin)) {
  Write-Host "Il faut lancer en administrateur : utilise LANCER-Boost.bat (clic droit > Executer en tant qu'administrateur)." -ForegroundColor Red
  exit 1
}

$Domains = 'google.com','youtube.com','amazon.fr','leboncoin.fr','vinted.fr','facebook.com','instagram.com','netflix.com','lemonde.fr','wikipedia.org','twitch.tv','orange.fr'
$Pages   = 'https://www.wikipedia.org','https://www.lemonde.fr','https://www.cloudflare.com','https://www.google.com','https://www.vinted.fr','https://www.orange.fr'
$AdvBackup = Join-Path $BackupDir 'sauvegarde-carte.json'
# Reglages d'economie d'energie du pilote de la carte filaire (nom technique, independant de la langue).
# Seuls ceux qui existent ET sont actives (1) sont coupes ; la valeur d'origine est sauvegardee puis restauree par Annuler.
$AdvPowerKeywords = @('*EEE','EnableGreenEthernet','GreenEthernet','PowerSavingMode','GigaLite','ULPMode')
$DoKey   = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config'
$Candidates = @(
  @{ Label = 'Cloudflare'; Server = '1.1.1.1' },
  @{ Label = 'Google';     Server = '8.8.8.8' },
  @{ Label = 'Quad9';      Server = '9.9.9.9' }
)

function Get-RealAdapters {
  Get-NetAdapter | Where-Object {
    $_.Status -eq 'Up' -and
    $_.InterfaceDescription -notmatch 'Virtual|VPN|TAP|Bluetooth|Loopback|VMware|Hyper-V|Npcap|Tunnel|Miniport' -and
    $_.Name -notmatch 'vEthernet'
  }
}
function Get-Median($a) {
  $values = @($a | Sort-Object)
  if ($values.Count -eq 0) { return $null }
  $middle = [int][math]::Floor($values.Count / 2)
  if (($values.Count % 2) -eq 0) {
    return ([double]$values[$middle - 1] + [double]$values[$middle]) / 2
  }
  return [double]$values[$middle]
}
function Get-Pct($before, $after) { if ($before -le 0) { return 0 }; [math]::Round((($before - $after) / $before) * 100) }
function Get-PctIfAvailable($before, $after) {
  if ($null -eq $before -or $null -eq $after -or $before -le 0) { return $null }
  Get-Pct $before $after
}
function Format-Milliseconds($value) {
  if ($null -eq $value) { return 'N/D' }
  return "$value ms"
}
function ConvertTo-HtmlText($s) { [System.Net.WebUtility]::HtmlEncode([string]$s) }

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

# ---------- Choix du DNS : on teste avant de changer ----------

function Test-DnsServer([string]$Label, [string]$Server) {
  $ok = @(); $fail = 0
  foreach ($p in 1..2) {
    foreach ($d in $Domains) {
      Clear-DnsClientCache
      $t = [Diagnostics.Stopwatch]::StartNew()
      try {
        $ans = @(Resolve-DnsName $d -Server $Server -Type A -DnsOnly -NoHostsFile -ErrorAction Stop)
        if ($ans.Count -eq 0) { throw 'vide' }
        $t.Stop(); $ok += $t.Elapsed.TotalMilliseconds
      } catch { $t.Stop(); $fail++ }
      # serveur injoignable : on arrete vite au lieu d'attendre 24 delais
      if ($ok.Count -eq 0 -and $fail -ge 3) { break }
    }
    if ($ok.Count -eq 0 -and $fail -ge 3) { break }
  }
  $tot = $ok.Count + $fail
  [pscustomobject]@{
    Label    = $Label
    Server   = $Server
    Median   = if ($ok.Count) { [math]::Round((Get-Median $ok), 1) } else { $null }
    Success  = $ok.Count
    Failures = $fail
    Rate     = if ($tot) { $ok.Count / $tot } else { 0 }
    Chosen   = $false
  }
}

function Select-DnsPlan($orig) {
  $plan = [pscustomobject]@{ Apply = $false; Servers = @(); Reason = ''; Rows = @(); CurrentMedian = $null }
  $domainJoined = $false
  try { $domainJoined = [bool](Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).PartOfDomain } catch {}
  if ($domainJoined) {
    $plan.Reason = "ce PC fait partie d'un domaine (entreprise) : DNS non modifie pour ne pas casser l'acces aux serveurs internes"
    return $plan
  }
  Write-Host "  Test des DNS disponibles (environ 1 minute)..."
  $rows = @()
  $cur = $null
  $curServers = @($orig[0].dns | Where-Object { $_ })
  if ($curServers.Count) {
    $cur = Test-DnsServer 'DNS actuel' $curServers[0]
    $rows += $cur
    $plan.CurrentMedian = $cur.Median
  }
  foreach ($c in $Candidates) { $rows += (Test-DnsServer $c.Label $c.Server) }
  $plan.Rows = $rows
  $valid = @($rows | Where-Object { $_.Label -ne 'DNS actuel' -and $_.Success -gt 0 -and $_.Rate -ge 0.9 } | Sort-Object Median)
  if ($valid.Count -eq 0) { $plan.Reason = "aucun DNS public ne repond sur ce reseau : DNS laisse tel quel"; return $plan }
  $best = $valid[0]
  $curOk = ($null -ne $cur) -and $cur.Success -gt 0 -and $cur.Rate -ge 0.9
  if ($curOk -and -not ($best.Median -le ($cur.Median * 0.85) -and ($cur.Median - $best.Median) -ge 3)) {
    $plan.Reason = "le DNS actuel est deja aussi rapide que les alternatives ($($cur.Median) ms contre $($best.Median) ms pour $($best.Label)) : DNS laisse tel quel"
    return $plan
  }
  $servers = @($best.Server)
  $best.Chosen = $true
  if ($valid.Count -gt 1) { $servers += $valid[1].Server; $valid[1].Chosen = $true }
  $plan.Apply = $true
  $plan.Servers = $servers
  return $plan
}

function Test-SystemDns {
  $ok = @(); $fail = 0
  foreach ($d in $Domains) {
    Clear-DnsClientCache
    $t = [Diagnostics.Stopwatch]::StartNew()
    try {
      $ans = @(Resolve-DnsName $d -Type A -DnsOnly -ErrorAction Stop)
      if ($ans.Count -eq 0) { throw 'vide' }
      $t.Stop(); $ok += $t.Elapsed.TotalMilliseconds
    } catch { $t.Stop(); $fail++ }
    if ($ok.Count -eq 0 -and $fail -ge 4) { break }
  }
  [pscustomobject]@{
    Success  = $ok.Count
    Failures = $fail
    Median   = if ($ok.Count) { [math]::Round((Get-Median $ok), 1) } else { $null }
  }
}

# ---------- Etat d'origine, sauvegarde, restauration ----------

function Get-ExistingBackup {
  if (Test-Path $Backup) { return $Backup }
  if (Test-Path $LegacyBackup) { return $LegacyBackup }
  return $null
}

function Get-PowerSaveInstance([string]$AdapterName) {
  $a = Get-NetAdapter -Name $AdapterName -ErrorAction SilentlyContinue
  if (-not $a -or -not $a.PnPDeviceID) { return $null }
  $id = $a.PnPDeviceID.ToUpper()
  Get-CimInstance -Namespace 'root\wmi' -ClassName MSPower_DeviceEnable -ErrorAction SilentlyContinue |
    Where-Object { $_.InstanceName.ToUpper().StartsWith($id) } | Select-Object -First 1
}
# Case "Autoriser l'ordinateur a eteindre ce peripherique pour economiser l'energie"
function Get-PowerSaveState([string]$AdapterName) {
  $i = Get-PowerSaveInstance $AdapterName
  if (-not $i) { return $null }
  if ($i.Enable) { return 'Enabled' }
  return 'Disabled'
}
function Set-PowerSaveState([string]$AdapterName, [bool]$Enable) {
  $i = Get-PowerSaveInstance $AdapterName
  if (-not $i) { throw "reglage non disponible sur cette carte" }
  Set-CimInstance -InputObject $i -Property @{ Enable = $Enable } -ErrorAction Stop
}

function Get-AdapterState($a) {
  $reg = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($a.InterfaceGuid)"
  $ns  = (Get-ItemProperty $reg -Name NameServer -ErrorAction SilentlyContinue).NameServer
  [ordered]@{
    name     = $a.Name
    auto     = [string]::IsNullOrWhiteSpace($ns)
    dns      = @((Get-DnsClientServerAddress -InterfaceIndex $a.ifIndex -AddressFamily IPv4).ServerAddresses)
    powerOff = Get-PowerSaveState $a.Name
  }
}

function Restore-AdapterDns($state) {
  $a = Get-NetAdapter -Name $state.name -ErrorAction SilentlyContinue
  if (-not $a) { return $false }
  if ($state.auto -or @($state.dns).Count -eq 0) { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ResetServerAddresses }
  else { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses @($state.dns) }
  return $true
}

# ---------- Reglages d'economie d'energie du pilote (carte filaire) ----------

function Get-WiredAdapters($ads) {
  @($ads | Where-Object { $_.PhysicalMediaType -match '802\.3' -or $_.MediaType -match '802\.3' })
}
function Test-LinkAlive([string]$AdapterName) {
  $deadline = (Get-Date).AddSeconds(30)
  while ((Get-Date) -lt $deadline) {
    $a = Get-NetAdapter -Name $AdapterName -ErrorAction SilentlyContinue
    if ($a -and $a.Status -eq 'Up') { break }
    Start-Sleep -Seconds 1
  }
  $png = New-Object Net.NetworkInformation.Ping
  foreach ($i in 1..8) {
    foreach ($h in '1.1.1.1','8.8.8.8') {
      try { if ($png.Send($h, 1500).Status -eq 'Success') { return $true } } catch {}
    }
    Start-Sleep -Seconds 1
  }
  return $false
}
function Set-AdvancedValues($Items) {
  # $Items : objets avec adapter, keyword, value. Un seul redemarrage de carte par carte.
  $names = @()
  foreach ($it in $Items) {
    Set-NetAdapterAdvancedProperty -Name $it.adapter -RegistryKeyword $it.keyword -RegistryValue ([string]$it.value) -NoRestart -ErrorAction Stop
    if ($names -notcontains $it.adapter) { $names += $it.adapter }
  }
  foreach ($n in $names) { Restart-NetAdapter -Name $n -Confirm:$false -ErrorAction SilentlyContinue }
}
function Read-AdvBackup {
  if (-not (Test-Path $AdvBackup)) { return @() }
  try { return @((Get-Content $AdvBackup -Raw | ConvertFrom-Json -ErrorAction Stop).items) } catch { return $null }
}
function Save-AdvBackup($Items) {
  if (-not (Test-Path $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
  [ordered]@{ date = (Get-Date -Format s); items = @($Items) } | ConvertTo-Json -Depth 4 | Set-Content -Path $AdvBackup -Encoding UTF8
}
function Restore-AdvancedSettings {
  # Remet les valeurs d'origine. Retourne $true si tout est restaure (ou s'il n'y avait rien).
  $items = Read-AdvBackup
  if ($null -eq $items) { Write-Warning "Sauvegarde des reglages de carte illisible : $AdvBackup"; return $false }
  if ($items.Count -eq 0) { return $true }
  $ok = $true; $toSet = @()
  foreach ($it in $items) {
    $p = Get-NetAdapterAdvancedProperty -Name $it.adapter -RegistryKeyword $it.keyword -ErrorAction SilentlyContinue
    if (-not $p) { Write-Warning "Reglage de carte introuvable : $($it.adapter) / $($it.keyword)"; $ok = $false; continue }
    if (([string]($p.RegistryValue -join ',')) -ne [string]$it.value) { $toSet += $it }
  }
  try { if ($toSet.Count) { Set-AdvancedValues $toSet } } catch { Write-Warning "Impossible de restaurer les reglages de carte : $($_.Exception.Message)"; return $false }
  foreach ($it in $toSet) {
    $after = $null
    foreach ($try in 1..10) {
      $p = Get-NetAdapterAdvancedProperty -Name $it.adapter -RegistryKeyword $it.keyword -ErrorAction SilentlyContinue
      if ($p) { $after = [string]($p.RegistryValue -join ',') }
      if ($after -eq [string]$it.value) { break }
      Start-Sleep -Milliseconds 500
    }
    if ($after -ne [string]$it.value) { Write-Warning "Valeur non restauree : $($it.adapter) / $($it.keyword) (actuelle $after, attendue $($it.value))"; $ok = $false }
    else { Write-Host "  Reglage de carte restaure : $($it.adapter) / $($it.name)" }
  }
  if ($ok) { Move-Item $AdvBackup ($AdvBackup + '.restaure') -Force }
  return $ok
}

function Invoke-Boost {
  $ads = @(Get-RealAdapters)
  if ($ads.Count -eq 0) { throw "Aucune carte reseau active trouvee." }
  $info = [pscustomobject]@{ Applied = @(); Skipped = @(); Ranking = @(); RolledBack = $false }
  $orig = @(foreach ($a in $ads) { Get-AdapterState $a })

  if (-not (Get-ExistingBackup)) {
    $bk = [ordered]@{ date = (Get-Date -Format s); adapters = $orig; doMode = $null; doExisted = $false }
    $cur = (Get-ItemProperty $DoKey -Name DODownloadMode -ErrorAction SilentlyContinue).DODownloadMode
    if ($null -ne $cur) { $bk.doMode = [int]$cur; $bk.doExisted = $true }
    if (-not (Test-Path $BackupDir)) { New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null }
    $bk | ConvertTo-Json -Depth 5 | Set-Content -Path $Backup -Encoding UTF8
    Write-Host "  Reglages d'origine sauvegardes : $Backup"
  } else {
    Write-Host "  Une sauvegarde d'origine existe deja, elle est conservee."
  }

  # --- DNS : choisi par mesure, verifie, annule automatiquement si ca degrade ---
  $plan = Select-DnsPlan $orig
  $info.Ranking = $plan.Rows
  if ($plan.Apply) {
    $setFailed = $null
    try {
      foreach ($a in $ads) { Set-DnsClientServerAddress -InterfaceIndex $a.ifIndex -ServerAddresses $plan.Servers }
    } catch { $setFailed = $_.Exception.Message }
    Clear-DnsClientCache
    Start-Sleep -Seconds 2
    if ($setFailed) {
      $v = [pscustomobject]@{ Success = 0; Failures = $Domains.Count; Median = $null }
    } else {
      $v = Test-SystemDns
    }
    $bad = (($v.Success / $Domains.Count) -lt 0.8)
    if (-not $bad -and $null -ne $plan.CurrentMedian -and $null -ne $v.Median -and $v.Median -gt ($plan.CurrentMedian * 1.25)) { $bad = $true }
    if ($bad) {
      foreach ($s in $orig) { Restore-AdapterDns $s | Out-Null }
      Clear-DnsClientCache
      $info.RolledBack = $true
      if ($setFailed) { $info.Skipped += "DNS : changement impossible ($setFailed), anciens DNS conserves" }
      else { $info.Skipped += "DNS : le test de controle apres changement n'etait pas satisfaisant ($($v.Success) reponses sur $($Domains.Count)), les anciens DNS ont ete remis automatiquement" }
      Write-Host "  DNS annule automatiquement : le controle apres changement n'etait pas bon." -ForegroundColor Yellow
    } else {
      $info.Applied += "DNS : $($plan.Servers -join ' + ') sur $(($ads | ForEach-Object { $_.Name }) -join ', ')"
      Write-Host "  DNS rapide applique : $($plan.Servers -join ' + ')"
    }
  } else {
    $info.Skipped += "DNS : $($plan.Reason)"
    Write-Host "  DNS inchange : $($plan.Reason)"
  }

  # --- Economie d'energie de la carte ---
  foreach ($a in $ads) {
    try {
      $v = Get-PowerSaveState $a.Name
      if ($v -eq 'Enabled') {
        Set-PowerSaveState $a.Name $false
        if ((Get-PowerSaveState $a.Name) -eq 'Disabled') {
          $info.Applied += "Economie d'energie de la carte desactivee : $($a.Name)"
          Write-Host "  Economie d'energie de la carte desactivee : $($a.Name)"
        } else {
          $info.Skipped += "Economie d'energie de la carte : le pilote de $($a.Name) n'a pas pris le changement en compte"
        }
      } elseif ($v -eq 'Disabled') {
        $info.Skipped += "Economie d'energie de la carte : $($a.Name) etait deja desactivee"
      } else {
        $info.Skipped += "Economie d'energie de la carte : non disponible sur $($a.Name)"
      }
    } catch {
      $info.Skipped += "Economie d'energie de la carte : non applicable sur $($a.Name) ($($_.Exception.Message))"
    }
  }

  # --- Economie d'energie du pilote de la carte filaire (EEE, Ethernet vert, etc.) ---
  try {
    $kept = Read-AdvBackup
    if ($null -eq $kept) { throw "sauvegarde existante illisible, reglages de carte non modifies" }
    $kept = @($kept)
    $newItems = @()
    foreach ($a in (Get-WiredAdapters $ads)) {
      foreach ($p in @(Get-NetAdapterAdvancedProperty -Name $a.Name -ErrorAction SilentlyContinue)) {
        if ($AdvPowerKeywords -notcontains $p.RegistryKeyword) { continue }
        if ([string]($p.RegistryValue -join ',') -ne '1') { continue }
        if (@($p.ValidRegistryValues) -and (@($p.ValidRegistryValues) -notcontains '0')) { continue }
        $newItems += [pscustomobject]@{ adapter = $a.Name; keyword = $p.RegistryKeyword; name = $p.DisplayName; value = '1' }
      }
    }
    if ($newItems.Count -eq 0) {
      $info.Skipped += "Reglages d'economie d'energie du pilote de la carte : rien a changer (absents ou deja coupes)"
    } else {
      # Sauvegarde d'abord (on garde la toute premiere valeur d'origine si elle existe deja).
      $all = @($kept)
      foreach ($n in $newItems) { if (-not ($all | Where-Object { $_.adapter -eq $n.adapter -and $_.keyword -eq $n.keyword })) { $all += $n } }
      Save-AdvBackup $all
      $changed = $false
      try {
        Write-Host "  Reglages d'economie d'energie de la carte (coupure de liaison de quelques secondes)..."
        $zero = @($newItems | ForEach-Object { [pscustomobject]@{ adapter = $_.adapter; keyword = $_.keyword; name = $_.name; value = '0' } })
        Set-AdvancedValues $zero
        $changed = $true
        $alive = $true
        foreach ($n in @($newItems | Select-Object -ExpandProperty adapter -Unique)) { if (-not (Test-LinkAlive $n)) { $alive = $false } }
        if (-not $alive) { throw "la connexion ne revenait pas apres le changement" }
        $info.Applied += "Pilote de la carte : economie d'energie coupee (" + (($newItems | ForEach-Object { $_.name }) -join ', ') + ")"
        Write-Host "  Economie d'energie du pilote de la carte desactivee."
      } catch {
        $why = $_.Exception.Message
        if ($changed) {
          Write-Host "  Retour automatique des reglages de carte : $why" -ForegroundColor Yellow
          Restore-AdvancedSettings | Out-Null
        } else {
          Remove-Item $AdvBackup -Force -ErrorAction SilentlyContinue
          if (@($kept).Count) { Save-AdvBackup $kept }
        }
        $info.Skipped += "Reglages de la carte : annules automatiquement ($why)"
      }
    }
  } catch {
    $info.Skipped += "Reglages de la carte : non appliques ($($_.Exception.Message))"
  }

  # --- Partage P2P de Windows Update ---
  try {
    if (-not (Test-Path $DoKey)) { New-Item -Path $DoKey -Force | Out-Null }
    Set-ItemProperty -Path $DoKey -Name DODownloadMode -Value 0 -Type DWord
    $info.Applied += "Partage P2P de Windows Update coupe"
    Write-Host "  Windows Update n'utilise plus ta connexion pour partager des mises a jour (envoi P2P coupe)."
  } catch {
    $info.Skipped += "Partage P2P de Windows Update : non applicable (reglage gere par l'organisation ?)"
  }
  Clear-DnsClientCache
  Start-Sleep -Seconds 2
  return $info
}

function Invoke-Restore {
  $file = Get-ExistingBackup
  $advDone = $true
  if (Test-Path $AdvBackup) { $advDone = Restore-AdvancedSettings }
  if (-not $file) {
    if (-not (Test-Path $AdvBackup) -and $advDone -and -not (Test-Path ($AdvBackup + '.restaure'))) { Write-Host "Aucune sauvegarde trouvee : rien a annuler." -ForegroundColor Yellow }
    elseif ($advDone) { Write-Host "Tous les reglages sauvegardes ont ete restaures." -ForegroundColor Green }
    return $advDone
  }
  try {
    $bk = Get-Content $file -Raw | ConvertFrom-Json -ErrorAction Stop
    if ($null -eq $bk.adapters) { throw "la sauvegarde ne contient aucune liste de cartes reseau valide" }
  } catch {
    Write-Host "Sauvegarde illisible : $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "Le fichier est conserve : $file" -ForegroundColor Yellow
    return $false
  }
  $restoreFailed = (-not $advDone)
  foreach ($b in $bk.adapters) {
    try {
      if (Restore-AdapterDns $b) { Write-Host "  DNS restaure : $($b.name)" }
      else { Write-Warning "Carte absente, restauration en attente : $($b.name)"; $restoreFailed = $true }
    } catch {
      Write-Warning "Impossible de restaurer le DNS de $($b.name) : $($_.Exception.Message)"
      $restoreFailed = $true
    }
    if ($b.powerOff -eq 'Enabled') {
      try { Set-PowerSaveState $b.name $true }
      catch {
        Write-Warning "Impossible de restaurer l'economie d'energie de $($b.name) : $($_.Exception.Message)"
        $restoreFailed = $true
      }
    }
  }
  try {
    if ($bk.doExisted) { Set-ItemProperty -Path $DoKey -Name DODownloadMode -Value ([int]$bk.doMode) -Type DWord }
    else { Remove-ItemProperty -Path $DoKey -Name DODownloadMode -ErrorAction SilentlyContinue }
  } catch {
    Write-Warning "Impossible de restaurer le partage de Windows Update : $($_.Exception.Message)"
    $restoreFailed = $true
  }
  Clear-DnsClientCache
  if ($restoreFailed) {
    Write-Warning "Restauration incomplete. La sauvegarde est conservee pour permettre une nouvelle tentative : $file"
    return $false
  } else {
    Move-Item $file ($file + '.restaure') -Force
    Write-Host "Tous les reglages sauvegardes ont ete restaures." -ForegroundColor Green
    return $true
  }
}

# ---------- Rapport ----------

function Write-Report($b, $a, $info) {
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
  $apTxt = ''
  foreach ($x in @($info.Applied)) { $apTxt += "<li>$(ConvertTo-HtmlText $x)</li>" }
  if (-not $apTxt) { $apTxt = '<li>Rien n''a ete modifie.</li>' }
  $skTxt = ''
  foreach ($x in @($info.Skipped)) { $skTxt += "<li>$(ConvertTo-HtmlText $x)</li>" }
  $rk = ''
  foreach ($x in @($info.Ranking)) {
    $mark = ''; if ($x.Chosen) { $mark = 'choisi' }
    $rk += "<tr><td>$(ConvertTo-HtmlText $x.Label) ($(ConvertTo-HtmlText $x.Server))</td><td>$(Format-Milliseconds $x.Median)</td><td>$($x.Failures)</td><td class='g'>$mark</td></tr>"
  }
  $rkBlock = ''
  if ($rk) { $rkBlock = "<h2>DNS compares avant le choix</h2><table><tr><th>DNS</th><th>Reponse mediane</th><th>Echecs</th><th></th></tr>$rk</table>" }
  $skBlock = ''
  if ($skTxt) { $skBlock = "<h2>Non modifie</h2><ul>$skTxt</ul>" }
  $date = Get-Date -Format 'dd/MM/yyyy HH:mm'
  $html = @"
<!DOCTYPE html><html lang="fr"><head><meta charset="utf-8"><title>Rapport Boost Connexion</title>
<style>body{font:16px/1.5 system-ui,Segoe UI,sans-serif;background:#0f1419;color:#e8edf2;max-width:760px;margin:30px auto;padding:0 18px}
h1{margin-bottom:4px}h2{font-size:1.05rem;margin:26px 0 6px}.s{color:#93a1b0}table{width:100%;border-collapse:collapse;background:#18202a;border-radius:12px;overflow:hidden;margin:12px 0}
th,td{padding:11px 14px;text-align:left;border-bottom:1px solid #27323f}th{color:#93a1b0;font-size:.8rem;text-transform:uppercase}
.g{color:#3ddc97;font-weight:700}.w{color:#ffb454;font-weight:700}.n{color:#93a1b0}.box{background:#1d2530;border-left:3px solid #ffb454;padding:12px 16px;border-radius:8px;font-size:.92rem}</style></head><body>
<h1>Rapport Boost Connexion</h1><p class="s">$date &middot; mesures avant / apres sur cet ordinateur</p>
<table><tr><th>Indicateur</th><th>Avant</th><th>Apres</th><th>Evolution</th></tr>$tr</table>
<h2>Reglages appliques</h2><ul>$apTxt</ul>
$skBlock
$rkBlock
<p class="box"><b>A savoir :</b> ce boost reduit les temps d'attente (DNS, economie d'energie de la carte, partage Windows Update). Il n'augmente pas le debit de ton abonnement. Le DNS n'est change que s'il est mesure plus rapide que l'actuel, et il est remis automatiquement si le controle apres changement n'est pas bon. Les temps DNS et HTTP ne prennent en compte que les requetes reussies ; les echecs sont affiches separement et ne sont jamais comptes comme des reponses instantanees. Le temps HTTP mesure la reponse de la requete, pas le chargement complet d'une page dans un navigateur. Les resultats varient selon l'heure et la box. Un pourcentage negatif en vert = amelioration ; en orange = hausse.</p>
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
$info = @(Invoke-Boost)[-1]
Write-Host "3/3 Mesure APRES"
$after = Measure-Net 'apres'
$rep = Write-Report $before $after $info
Write-Host ""
Write-Host "Termine. Rapport : $rep" -ForegroundColor Green
Write-Host "Pour tout annuler : ANNULER-Boost.bat"
try { Start-Process $rep } catch {}
