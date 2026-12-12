#Requires -Version 5.1

function Test-BoostInternetSpeed {
    [CmdletBinding()]
    param(
        [ValidateRange(1,20)][int]$DownloadMegabytes = 5,
        [ValidateRange(1,10)][int]$UploadMegabytes = 2
    )
    Add-Type -AssemblyName System.Net.Http
    $handler = New-Object System.Net.Http.HttpClientHandler
    $client = [System.Net.Http.HttpClient]::new($handler)
    $client.Timeout = [TimeSpan]::FromSeconds(45)
    $response = $null
    $stream = $null
    $uploadResponse = $null
    $content = $null
    try {
        $downloadBytes = [long]$DownloadMegabytes * 1MB
        $downloadUri = "https://speed.cloudflare.com/__down?bytes=$downloadBytes"
        $downloadTimer = [Diagnostics.Stopwatch]::StartNew()
        $response = $client.GetAsync($downloadUri, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
        $response.EnsureSuccessStatusCode()
        $stream = $response.Content.ReadAsStreamAsync().GetAwaiter().GetResult()
        $buffer = New-Object byte[] 65536
        [long]$received = 0
        while (($read = $stream.Read($buffer, 0, $buffer.Length)) -gt 0) { $received += $read }
        $downloadTimer.Stop()
        if ($downloadTimer.Elapsed.TotalSeconds -le 0 -or $received -le 0) { throw 'Téléchargement de test vide ou trop rapide pour être mesuré.' }
        $downloadMbps = ($received * 8 / 1000000) / $downloadTimer.Elapsed.TotalSeconds

        $uploadBytes = [long]$UploadMegabytes * 1MB
        $payload = New-Object byte[] ([int]$uploadBytes)
        $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
        try { $rng.GetBytes($payload) } finally { $rng.Dispose() }
        $content = [System.Net.Http.ByteArrayContent]::new([byte[]]$payload)
        $content.Headers.ContentType = [System.Net.Http.Headers.MediaTypeHeaderValue]::Parse('application/octet-stream')
        $uploadTimer = [Diagnostics.Stopwatch]::StartNew()
        $uploadResponse = $client.PostAsync('https://speed.cloudflare.com/__up', $content).GetAwaiter().GetResult()
        $uploadResponse.EnsureSuccessStatusCode()
        $null = $uploadResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        $uploadTimer.Stop()
        if ($uploadTimer.Elapsed.TotalSeconds -le 0) { throw 'Temps de transfert montant invalide.' }
        $uploadMbps = ($uploadBytes * 8 / 1000000) / $uploadTimer.Elapsed.TotalSeconds

        [pscustomobject]@{
            DownloadMbps = [Math]::Round($downloadMbps, 2)
            UploadMbps = [Math]::Round($uploadMbps, 2)
            DownloadBytes = $received
            UploadBytes = $uploadBytes
            DownloadSeconds = [Math]::Round($downloadTimer.Elapsed.TotalSeconds, 2)
            UploadSeconds = [Math]::Round($uploadTimer.Elapsed.TotalSeconds, 2)
            Server = 'Cloudflare speed.cloudflare.com'
            TestedAt = Get-Date
        }
    }
    finally {
        if ($stream) { $stream.Dispose() }
        if ($response) { $response.Dispose() }
        if ($uploadResponse) { $uploadResponse.Dispose() }
        if ($content) { $content.Dispose() }
        $client.Dispose()
        $handler.Dispose()
    }
}

function Get-BoostInternetJitter {
    [CmdletBinding()]
    param([Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Samples)
    $differences = New-Object System.Collections.Generic.List[double]
    for ($i = 1; $i -lt $Samples.Count; $i++) {
        $previous = $Samples[$i - 1].InternetMs
        $current = $Samples[$i].InternetMs
        if ($null -ne $previous -and $null -ne $current) {
            $differences.Add([Math]::Abs([double]$current - [double]$previous))
        }
    }
    if ($differences.Count -eq 0) { return $null }
    [Math]::Round((($differences | Measure-Object -Average).Average), 2)
}

function Get-BoostSpeedSummary {
    # Calcule le debit soutenu a partir de points (T = secondes, Bytes = octets cumules).
    # Comme les sites de speedtest, le demarrage (montee en puissance TCP) est ecarte de la moyenne.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Points,
        [double]$WarmupSeconds = 2
    )
    if ($Points.Count -lt 2) { return $null }
    $last = $Points[$Points.Count - 1]
    $warm = $null
    foreach ($p in $Points) { if ($p.T -ge $WarmupSeconds) { $warm = $p; break } }
    if ($null -eq $warm -or $warm.T -ge $last.T) { $warm = $Points[0] }
    $seconds = $last.T - $warm.T
    if ($seconds -le 0) { return $null }
    $average = ($last.Bytes - $warm.Bytes) / $seconds / 1e6
    # Pic : meilleure fenetre glissante d'environ 1 s apres le demarrage.
    $peak = 0.0
    foreach ($p in $Points) {
        if ($p.T -lt $warm.T) { continue }
        $ref = $null
        foreach ($q in $Points) { if ($q.T -le ($p.T - 1)) { $ref = $q } else { break } }
        if ($null -eq $ref) { continue }
        $v = ($p.Bytes - $ref.Bytes) / ($p.T - $ref.T) / 1e6
        if ($v -gt $peak) { $peak = $v }
    }
    [pscustomobject]@{
        AverageMBs   = [Math]::Round($average, 2)
        AverageMbits = [Math]::Round($average * 8, 1)
        PeakMBs      = [Math]::Round($peak, 2)
        PeakMbits    = [Math]::Round($peak * 8, 1)
        TotalMB     = [Math]::Round($last.Bytes / 1e6, 1)
        Seconds     = [Math]::Round($last.T, 1)
    }
}

function Invoke-BoostLiveSpeedTest {
    # Test de debit descendant chronometre (10 s par defaut), plusieurs connexions en parallele.
    # $State est une table synchronisee partagee avec l'interface : Elapsed, Bytes, NowMBps, Series, Cancel, Result, Error.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$State,
        [ValidateRange(3,30)][int]$DurationSeconds = 10,
        [ValidateRange(1,8)][int]$Connections = 4,
        [ValidateRange(0,10)][double]$WarmupSeconds = 2,
        [long]$MaxBytes = 250MB
    )
    Add-Type -AssemblyName System.Net.Http
    # Windows PowerShell 5.1 (.NET Framework) limite a 2 connexions simultanees par serveur : sans cela,
    # la 3e connexion attend la fin d'une autre et le test reste bloque a 0.
    [System.Net.ServicePointManager]::DefaultConnectionLimit = [Math]::Max(16, $Connections * 4)
    [System.Net.ServicePointManager]::FindServicePoint([Uri]'https://speed.cloudflare.com').ConnectionLimit = [Math]::Max(16, $Connections * 4)
    $handler = New-Object System.Net.Http.HttpClientHandler
    $client = [System.Net.Http.HttpClient]::new($handler)
    $client.Timeout = [TimeSpan]::FromSeconds(20)
    $slots =New-Object System.Collections.Generic.List[object]
    try {
        function Open-BoostStream {
            # Blocs de 50 Mo (le serveur refuse 100 Mo) : peu de requetes, donc moins de risque de limitation (429).
            $uri = 'https://speed.cloudflare.com/__down?bytes=50000000&r=' + [guid]::NewGuid().ToString('N')
            $resp = $null
            for ($try = 0; $try -lt 4; $try++) {
                $resp = $client.GetAsync($uri, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
                if ($resp.IsSuccessStatusCode) { break }
                $code = [int]$resp.StatusCode
                $resp.Dispose()
                if ($try -eq 3) { throw "Le serveur de test a refuse la connexion (HTTP $code)." }
                Start-Sleep -Milliseconds (400 * ($try + 1))
            }
            $slot = [pscustomobject]@{ Response = $resp; Stream = $resp.Content.ReadAsStreamAsync().GetAwaiter().GetResult(); Buffer = (New-Object byte[] 1048576); Task = $null }
            $slot.Task = $slot.Stream.ReadAsync($slot.Buffer, 0, $slot.Buffer.Length)
            $slot
        }
        function Close-BoostSlot($s) { try { $s.Stream.Dispose() } catch {}; try { $s.Response.Dispose() } catch {} }

        for ($i = 0; $i -lt $Connections; $i++) { $slots.Add((Open-BoostStream)) }

        $points = New-Object System.Collections.Generic.List[object]
        $points.Add([pscustomobject]@{ T = 0.0; Bytes = 0L })
        [long]$total = 0
        $failures = 0
        $lastSample = 0.0
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while ($sw.Elapsed.TotalSeconds -lt $DurationSeconds -and -not $State.Cancel -and $total -lt $MaxBytes) {
            $tasks = New-Object 'System.Threading.Tasks.Task[]' $slots.Count
            for ($k = 0; $k -lt $slots.Count; $k++) { $tasks[$k] = $slots[$k].Task }
            [void][System.Threading.Tasks.Task]::WaitAny($tasks, 100)
            for ($i = 0; $i -lt $slots.Count; $i++) {
                $s = $slots[$i]
                if (-not $s.Task.IsCompleted) { continue }
                $n = 0
                if ($s.Task.IsFaulted -or $s.Task.IsCanceled) { $failures++ } else { $n = $s.Task.Result }
                if ($n -gt 0) {
                    $total += $n
                    $s.Task = $s.Stream.ReadAsync($s.Buffer, 0, $s.Buffer.Length)
                } else {
                    # fin du bloc de 50 Mo (ou erreur) : on rouvre une connexion.
                    # Si le serveur refuse (limitation), on abandonne cette connexion et on continue avec les autres.
                    Close-BoostSlot $s
                    try { $slots[$i] = Open-BoostStream }
                    catch {
                        $slots.RemoveAt($i); $i--
                        if ($slots.Count -eq 0) { throw 'Le serveur de test a coupe toutes les connexions (limitation). Reessaie dans une minute.' }
                    }
                }
            }
            $t = $sw.Elapsed.TotalSeconds
            if ($t - $lastSample -ge 0.2) {
                $lastSample = $t
                $points.Add([pscustomobject]@{ T = $t; Bytes = $total })
                $ref = $points[0]
                foreach ($p in $points) { if ($p.T -le ($t - 1)) { $ref = $p } else { break } }
                $now = if ($t -gt $ref.T) { ($total - $ref.Bytes) / ($t - $ref.T) / 1e6 } else { 0 }
                $State.Elapsed = $t
                $State.Bytes = $total
                $State.NowMBps = $now
                [void]$State.Series.Add([Math]::Round($now, 2))
            }
        }
        $points.Add([pscustomobject]@{ T = $sw.Elapsed.TotalSeconds; Bytes = $total })
        $summary = Get-BoostSpeedSummary -Points $points.ToArray() -WarmupSeconds ([Math]::Min($WarmupSeconds, $sw.Elapsed.TotalSeconds / 2))
        if ($null -eq $summary) { throw 'Aucune donnee recue pendant le test.' }
        $State.Result = $summary
    }
    catch { $State.Error = $_.Exception.Message }
    finally {
        foreach ($s in $slots) { Close-BoostSlot $s }
        $client.Dispose(); $handler.Dispose()
    }
}

function Get-BoostInternetQualityScore {
    [CmdletBinding()]
    param([Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Samples)
    if ($Samples.Count -lt 5) {
        return [pscustomobject]@{Score=$null;LatencyPoints=$null;JitterPoints=$null;LossPoints=$null;AverageMs=$null;JitterMs=$null;LossPercent=$null;Rating='N/D';Advice='Au moins cinq mesures sont nécessaires.'}
    }
    $recent = @($Samples | Select-Object -Last 30)
    $successful = @($recent | Where-Object {$null -ne $_.InternetMs})
    if ($successful.Count -lt 3) {
        return [pscustomobject]@{Score=$null;LatencyPoints=$null;JitterPoints=$null;LossPoints=$null;AverageMs=$null;JitterMs=$null;LossPercent=$null;Rating='N/D';Advice='Pas assez de réponses ICMP ; le réseau ou la cible peut filtrer les pings.'}
    }
    $average = [double](($successful | Measure-Object -Property InternetMs -Average).Average)
    $jitter = Get-BoostInternetJitter -Samples $recent
    if ($null -eq $jitter) { $jitter = 100 }
    $loss = 100 * (@($recent | Where-Object {$null -eq $_.InternetMs}).Count / [Math]::Max(1,$recent.Count))
    $latencyPoints = 40 * [Math]::Max(0,[Math]::Min(1,(150 - $average)/140))
    $jitterPoints = 30 * [Math]::Max(0,[Math]::Min(1,(50 - $jitter)/48))
    $lossPoints = 30 * [Math]::Max(0,1-($loss/10))
    $rawScore = [Math]::Max(0,[Math]::Min(100,$latencyPoints+$jitterPoints+$lossPoints))
    $scoreCap = if($loss -ge 20){25}elseif($loss -ge 10){40}elseif($loss -ge 5){60}elseif($loss -ge 2){80}else{100}
    $score = [int][Math]::Round([Math]::Min($scoreCap,$rawScore))
    $rating = if($score -ge 85){'Excellent'}elseif($score -ge 70){'Bon'}elseif($score -ge 50){'Moyen'}else{'À améliorer'}
    $advice = if($loss -ge 2){'Vérifie le Wi-Fi, rapproche-toi du routeur ou teste en Ethernet si possible.'}
        elseif($average -ge 80){'Compare la latence sur Ethernet et Wi-Fi, puis vérifie la charge réseau locale.'}
        elseif($jitter -ge 20){'Recherche une saturation du réseau local ou des interférences Wi-Fi.'}
        else{'Les mesures récentes sont plutôt stables. Refais un test à un autre moment pour comparer.'}
    [pscustomobject]@{
        Score=$score
        ScoreCap=$scoreCap
        LatencyPoints=[Math]::Round($latencyPoints,1)
        JitterPoints=[Math]::Round($jitterPoints,1)
        LossPoints=[Math]::Round($lossPoints,1)
        AverageMs=[Math]::Round($average,1)
        JitterMs=[Math]::Round($jitter,1)
        LossPercent=[Math]::Round($loss,1)
        Rating=$rating
        Advice=$advice
    }
}

function Export-BoostInternetSamples {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Samples,
        [Parameter(Mandatory)][string]$Path
    )
    if ($Samples.Count -eq 0) { throw 'Aucune mesure à exporter.' }
    $Samples | Select-Object Time, Target, GamingMode, InternetMs, InternetStatus, GatewayMs, GatewayStatus |
        Export-Csv -LiteralPath $Path -NoTypeInformation -Encoding UTF8
    Get-Item -LiteralPath $Path
}


function Test-BoostInternetDiagnostics {
    [CmdletBinding()]
    param([string]$HostName = 'www.cloudflare.com')
    Add-Type -AssemblyName System.Net.Http
    $dnsWatch = [Diagnostics.Stopwatch]::StartNew()
    $dnsStatus = 'Success'
    $addresses = @()
    $dnsError = $null
    try {
        $addresses = @([System.Net.Dns]::GetHostAddresses($HostName) | ForEach-Object { $_.IPAddressToString })
        if ($addresses.Count -eq 0) { throw 'Aucune adresse IP retournée.' }
    } catch {
        $dnsStatus = 'Failed'
        $dnsError = $_.Exception.Message
    }
    $dnsWatch.Stop()

    $httpWatch = [Diagnostics.Stopwatch]::StartNew()
    $httpStatus = 'Failed'
    $httpCode = $null
    $httpError = $null
    $handler = New-Object System.Net.Http.HttpClientHandler
    $client = [System.Net.Http.HttpClient]::new($handler)
    $client.Timeout = [TimeSpan]::FromSeconds(12)
    try {
        $response = $client.GetAsync('https://www.cloudflare.com/cdn-cgi/trace').GetAwaiter().GetResult()
        $httpCode = [int]$response.StatusCode
        if ($response.IsSuccessStatusCode) { $httpStatus = 'Success' }
        else { $httpError = "Code HTTP $httpCode" }
        $response.Dispose()
    } catch {
        $httpError = $_.Exception.Message
    } finally {
        $httpWatch.Stop()
        $client.Dispose()
        $handler.Dispose()
    }

    [pscustomobject]@{
        HostName = $HostName
        DnsStatus = $dnsStatus
        DnsMilliseconds = [Math]::Round($dnsWatch.Elapsed.TotalMilliseconds, 1)
        Addresses = $addresses
        DnsError = $dnsError
        HttpStatus = $httpStatus
        HttpMilliseconds = [Math]::Round($httpWatch.Elapsed.TotalMilliseconds, 1)
        HttpStatusCode = $httpCode
        HttpError = $httpError
        TestedAt = Get-Date
    }
}

function Export-BoostInternetHtmlReport {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Samples,
        [Parameter(Mandatory)][string]$Path,
        [Nullable[int]]$Score = $null
    )
    if ($Samples.Count -eq 0) { throw 'Aucune mesure disponible pour créer le rapport.' }
    $valid = @($Samples | Where-Object { $null -ne $_.InternetMs })
    $average = if ($valid.Count) { [Math]::Round((($valid | Measure-Object -Property InternetMs -Average).Average),1) } else { $null }
    $loss = [Math]::Round(100 * (@($Samples | Where-Object { $null -eq $_.InternetMs }).Count / [Math]::Max(1,$Samples.Count)),1)
    $jitter = Get-BoostInternetJitter -Samples $Samples
    $scoreText = if ($null -ne $Score) { "$Score / 100" } else { 'Non disponible' }
    $summary = @(
        [pscustomobject]@{Indicateur='Score réseau';Valeur=$scoreText}
        [pscustomobject]@{Indicateur='Ping moyen';Valeur=$(if($null -ne $average){"$average ms"}else{'N/D'})}
        [pscustomobject]@{Indicateur='Jitter';Valeur=$(if($null -ne $jitter){"$jitter ms"}else{'N/D'})}
        [pscustomobject]@{Indicateur='Pertes estimées';Valeur="$loss %"}
        [pscustomobject]@{Indicateur='Nombre de mesures';Valeur=$Samples.Count}
    )
    $summaryHtml = ($summary | ConvertTo-Html -Fragment -PreContent '<h2>Synthèse</h2>') -join [Environment]::NewLine
    $sampleHtml = ($Samples | Select-Object Time,Target,InternetMs,InternetStatus,GatewayMs,GatewayStatus |
        ConvertTo-Html -Fragment -PreContent '<h2>Mesures détaillées</h2>') -join [Environment]::NewLine
    $html = @"
<!doctype html>
<html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Rapport Boost Internet</title>
<style>
body{font-family:Segoe UI,Arial,sans-serif;background:#09111c;color:#eaf1fa;margin:0;padding:32px}
main{max-width:1000px;margin:auto}h1{color:#65e0b0}p{color:#9aabc0}
table{border-collapse:collapse;width:100%;margin:16px 0 30px;background:#121d2b}
th,td{padding:10px 12px;border:1px solid #2a3b4e;text-align:left}th{color:#65e0b0}
small{color:#8294a8}
</style></head><body><main><h1>Boost Internet</h1>
<p>Rapport local généré le $(Get-Date -Format 'dd/MM/yyyy à HH:mm:ss'). Les résultats dépendent du réseau, du serveur et des éventuels filtres ICMP.</p>
$summaryHtml
$sampleHtml
<small>Ce rapport est un diagnostic indicatif et ne garantit pas les performances en jeu.</small>
</main></body></html>
"@
    Set-Content -LiteralPath $Path -Value $html -Encoding UTF8
    Get-Item -LiteralPath $Path
}

Export-ModuleMember -Function Test-BoostInternetSpeed, Get-BoostInternetJitter, Export-BoostInternetSamples, Test-BoostInternetDiagnostics, Export-BoostInternetHtmlReport, Get-BoostInternetQualityScore, Get-BoostSpeedSummary, Invoke-BoostLiveSpeedTest
