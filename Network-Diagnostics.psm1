#Requires -Version 5.1
<#
  Diagnostic réseau intelligent en lecture seule : Wi-Fi/Ethernet, passerelle et DNS.
  Aucun paramètre réseau n'est modifié.
#>
function Get-BoostLinkKind {
    param($Adapter)
    $description = [string]$Adapter.InterfaceDescription
    $name = [string]$Adapter.Name
    if ($description -match 'Wi-?Fi|Wireless|WLAN|802\.11' -or $name -match 'Wi-?Fi|Wireless|WLAN') { return 'Wi-Fi' }
    if ($description -match 'Ethernet|GbE|PCIe.*Network|LAN' -or $name -match 'Ethernet|LAN') { return 'Ethernet' }
    if ($Adapter.NdisPhysicalMedium -eq 9) { return 'Wi-Fi' }
    if ($Adapter.HardwareInterface) { return 'Filaire / autre interface physique' }
    return 'Virtuel / tunnel'
}

function Get-BoostWifiSignal {
    try {
        $output = & netsh.exe wlan show interfaces 2>$null
        foreach ($line in $output) {
            if ($line -match '^\s*Signal\s*:\s*(\d+)\s*%') { return [int]$Matches[1] }
        }
    } catch {}
    return $null
}

function Measure-BoostDnsServer {
    param([Parameter(Mandatory)][string]$Server, [string]$Name = 'example.com', [ValidateRange(1,5)][int]$Runs = 3)
    $times = New-Object 'System.Collections.Generic.List[double]'
    $errors = 0
    for ($i = 0; $i -lt $Runs; $i++) {
        $watch = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            Resolve-DnsName -Name $Name -Server $Server -DnsOnly -QuickTimeout -ErrorAction Stop | Out-Null
            $watch.Stop()
            $times.Add($watch.Elapsed.TotalMilliseconds)
        } catch { $watch.Stop(); $errors++ }
        if ($i -lt ($Runs - 1)) { Start-Sleep -Milliseconds 120 }
    }
    $sorted = @($times.ToArray() | Sort-Object)
    [pscustomobject]@{
        Server = $Server
        MedianMs = if ($sorted.Count) { [Math]::Round($sorted[[int][Math]::Floor(($sorted.Count - 1) / 2)], 1) } else { $null }
        MinMs = if ($sorted.Count) { [Math]::Round($sorted[0], 1) } else { $null }
        Successes = $sorted.Count
        Failures = $errors
        Runs = $Runs
    }
}

function Invoke-BoostIntelligentDiagnostic {
    [CmdletBinding()]
    param([ValidateRange(1,5)][int]$DnsRuns = 3, [string]$ReportDirectory = ([Environment]::GetFolderPath('Desktop')))
    $recommendations = New-Object 'System.Collections.Generic.List[string]'
    $findings = New-Object 'System.Collections.Generic.List[string]'
    $adapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' })
    $configs = @()
    foreach ($adapter in $adapters) {
        $config = Get-NetIPConfiguration -InterfaceIndex $adapter.ifIndex -ErrorAction SilentlyContinue
        $dns = @((Get-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue).ServerAddresses | Where-Object { $_ })
        $gateway = @($config.IPv4DefaultGateway | ForEach-Object { $_.NextHop } | Where-Object { $_ })
        $kind = Get-BoostLinkKind -Adapter $adapter
        $configs += [pscustomobject]@{
            Name = [string]$adapter.Name; Type = $kind; Description = [string]$adapter.InterfaceDescription
            LinkSpeed = [string]$adapter.LinkSpeed; IPv4 = (@($config.IPv4Address | ForEach-Object { $_.IPAddress }) -join ', ')
            Gateway = ($gateway -join ', '); DnsServers = $dns
        }
    }
    if ($configs.Count -eq 0) { $recommendations.Add('Aucune interface réseau active détectée. Vérifie le câble, le Wi-Fi et l''état de la box.') }
    $wifi = @($configs | Where-Object Type -eq 'Wi-Fi')
    $ethernet = @($configs | Where-Object Type -eq 'Ethernet')
    $signal = if ($wifi.Count) { Get-BoostWifiSignal } else { $null }
    if ($wifi.Count -and $null -ne $signal) {
        if ($signal -lt 50) { $recommendations.Add("Signal Wi-Fi faible ($signal %). Rapproche le PC du routeur, évite les obstacles et compare avec Ethernet.") }
        elseif ($signal -lt 70) { $recommendations.Add("Signal Wi-Fi moyen ($signal %). Un meilleur emplacement ou la bande 5/6 GHz peut aider si elle est disponible.") }
        else { $findings.Add("Signal Wi-Fi : $signal % (indication fournie par Windows).") }
    }
    if ($wifi.Count -and $ethernet.Count) { $findings.Add('Wi-Fi et Ethernet sont actifs : Windows peut avoir plusieurs routes. Le diagnostic examine la route par défaut prioritaire.') }
    elseif ($wifi.Count) { $findings.Add('Connexion active détectée en Wi-Fi.') }
    elseif ($ethernet.Count) { $findings.Add('Connexion active détectée en Ethernet.') }
    foreach ($cfg in $configs) {
        if (-not $cfg.Gateway) { $recommendations.Add("$($cfg.Name) : aucune passerelle IPv4 par défaut détectée. Vérifie l'attribution DHCP ou la configuration IP.") }
        if (-not $cfg.DnsServers -or $cfg.DnsServers.Count -eq 0) { $recommendations.Add("$($cfg.Name) : aucun DNS IPv4 déclaré. Vérifie la configuration DNS ou DHCP.") }
    }
    $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
        Where-Object { $_.NextHop -and $_.NextHop -ne '0.0.0.0' } |
        Sort-Object RouteMetric, InterfaceMetric | Select-Object -First 1
    $gatewayTest = $null
    if ($route) {
        $gatewayTest = [pscustomobject]@{ Address = [string]$route.NextHop; Sent = 4; Received = 0; MedianMs = $null }
        $pings = New-Object 'System.Collections.Generic.List[double]'
        for ($i = 0; $i -lt 4; $i++) {
            try {
                $reply = Test-Connection -ComputerName $route.NextHop -Count 1 -Quiet:$false -ErrorAction Stop
                if ($reply.StatusCode -eq 0) { $pings.Add([double]$reply.ResponseTime) }
            } catch {}
        }
        $gatewayTest.Received = $pings.Count
        if ($pings.Count) { $sorted = @($pings.ToArray() | Sort-Object); $gatewayTest.MedianMs = [Math]::Round($sorted[[int][Math]::Floor(($sorted.Count - 1) / 2)], 1) }
        if ($pings.Count -eq 0) { $recommendations.Add('La passerelle ne répond pas aux pings. ICMP peut être filtré : vérifie aussi l''accès aux sites avant de conclure à une panne.') }
        elseif ($gatewayTest.MedianMs -gt 15) { $recommendations.Add("Latence élevée vers la box ($($gatewayTest.MedianMs) ms). Compare Wi-Fi et Ethernet et vérifie les usages locaux.") }
    }
    $dnsServers = @($configs | ForEach-Object { $_.DnsServers } | Where-Object { $_ } | Select-Object -Unique)
    $dnsTests = @()
    foreach ($server in $dnsServers) { $dnsTests += Measure-BoostDnsServer -Server $server -Runs $DnsRuns }
    $failedDns = @($dnsTests | Where-Object { $_.Successes -eq 0 })
    if ($failedDns.Count) { $recommendations.Add('Au moins un DNS configuré ne répond pas au test. Vérifie qu''il est joignable et qu''il est bien celui attendu (box, entreprise ou contrôle parental).') }
    $slowDns = @($dnsTests | Where-Object { $_.MedianMs -gt 150 })
    if ($slowDns.Count) { $recommendations.Add('La résolution DNS est lente sur ce test. Compare à un autre moment avant d''envisager un changement de serveur DNS.') }
    if ($dnsTests.Count -eq 0) { $recommendations.Add('Aucun serveur DNS IPv4 à tester. Vérifie la configuration de l''interface.') }
    if ($recommendations.Count -eq 0) { $recommendations.Add('Aucun problème évident détecté. Refais le diagnostic à un autre moment et compare Wi-Fi/Ethernet si possible.') }
    $result = [pscustomobject]@{
        TestedAt = (Get-Date).ToString('o'); ActiveAdapters = @($configs); WifiSignalPercent = $signal
        DefaultRoute = if ($route) { [pscustomobject]@{ InterfaceIndex = $route.InterfaceIndex; Gateway = $route.NextHop; RouteMetric = $route.RouteMetric } } else { $null }
        GatewayTest = $gatewayTest; DnsTests = @($dnsTests); Findings = @($findings.ToArray()); Recommendations = @($recommendations.ToArray())
    }
    if (-not (Test-Path -LiteralPath $ReportDirectory)) { New-Item -ItemType Directory -Path $ReportDirectory -Force | Out-Null }
    $reportPath = Join-Path $ReportDirectory ('Diagnostic-Intelligent-{0}.txt' -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
    $report = New-Object 'System.Collections.Generic.List[string]'
    $report.Add('BOOST INTERNET — DIAGNOSTIC INTELLIGENT')
    $report.Add(('Date : {0}' -f $result.TestedAt))
    $report.Add('')
    $report.Add('INTERFACES ACTIVES')
    foreach ($cfg in $configs) { $report.Add(('{0} | {1} | {2} | IPv4: {3} | Passerelle: {4} | DNS: {5}' -f $cfg.Name,$cfg.Type,$cfg.LinkSpeed,$cfg.IPv4,$cfg.Gateway,($cfg.DnsServers -join ', '))) }
    if ($null -ne $signal) { $report.Add("Signal Wi-Fi : $signal %") }
    $report.Add('')
    $report.Add('PASSERELLE')
    if ($gatewayTest) { $report.Add(('{0} : {1}/4 réponses, médiane {2} ms' -f $gatewayTest.Address,$gatewayTest.Received,$gatewayTest.MedianMs)) } else { $report.Add('Aucune route IPv4 par défaut.') }
    $report.Add('')
    $report.Add('TESTS DNS (résolution de example.com, cache non garanti)')
    foreach ($dns in $dnsTests) { $report.Add(('{0} : médiane {1} ms, {2}/{3} réussites' -f $dns.Server,$dns.MedianMs,$dns.Successes,$dns.Runs)) }
    $report.Add('')
    $report.Add('RECOMMANDATIONS')
    foreach ($item in $recommendations) { $report.Add('• ' + $item) }
    [System.IO.File]::WriteAllLines($reportPath, $report.ToArray(), (New-Object System.Text.UTF8Encoding($true)))
    $result | Add-Member -NotePropertyName ReportPath -NotePropertyValue $reportPath
    return $result
}
Export-ModuleMember -Function Invoke-BoostIntelligentDiagnostic, Measure-BoostDnsServer, Get-BoostLinkKind
