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
        [void]$response.EnsureSuccessStatusCode()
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
        [void]$uploadResponse.EnsureSuccessStatusCode()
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


function Get-BoostNetworkQuality {
    [CmdletBinding()]
    param([Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Samples)

    # Score de qualite reseau (0-100) base sur la fenetre recente.
    # Le debit n'est volontairement pas inclus : il mesure la capacite, pas la reactivite.
    $window = @($Samples | Select-Object -Last 60)
    $valid = @($window | Where-Object { $null -ne $_.InternetMs -and $_.InternetStatus -eq 'Success' })
    $total = $window.Count
    if ($total -lt 5 -or $valid.Count -lt 3) {
        return [pscustomobject]@{
            Ready = $false; Score = $null; Label = 'Collecte en cours'; Confidence = 'Insuffisante'
            LatencyMs = $null; JitterMs = $null; LossPercent = $null; SpreadMs = $null
            Components = $null; Recommendations = @('Collecte au moins 5 mesures valides avant de calculer le score.')
            SampleCount = $valid.Count; WindowCount = $total
        }
    }

    $latencies = @($valid | ForEach-Object { [double]$_.InternetMs } | Sort-Object)
    $median = $latencies[[int][Math]::Floor(($latencies.Count - 1) / 2)]
    if (($latencies.Count % 2) -eq 0) {
        $median = ($latencies[($latencies.Count / 2) - 1] + $latencies[$latencies.Count / 2]) / 2
    }
    $p10Index = [int][Math]::Floor(0.10 * ($latencies.Count - 1))
    $p90Index = [int][Math]::Ceiling(0.90 * ($latencies.Count - 1))
    $spread = $latencies[$p90Index] - $latencies[$p10Index]

    $deltas = New-Object System.Collections.Generic.List[double]
    for ($i = 1; $i -lt $window.Count; $i++) {
        $before = $window[$i - 1]; $after = $window[$i]
        if ($before.InternetStatus -eq 'Success' -and $after.InternetStatus -eq 'Success' -and $null -ne $before.InternetMs -and $null -ne $after.InternetMs) {
            $deltas.Add([Math]::Abs([double]$after.InternetMs - [double]$before.InternetMs))
        }
    }
    $jitter = $null
    if ($deltas.Count) {
        $orderedDeltas = @($deltas.ToArray() | Sort-Object)
        $middle = [int][Math]::Floor(($orderedDeltas.Count - 1) / 2)
        $jitter = if (($orderedDeltas.Count % 2) -eq 0) { ($orderedDeltas[$middle] + $orderedDeltas[$middle + 1]) / 2 } else { $orderedDeltas[$middle] }
    }
    $loss = (($total - $valid.Count) / [double]$total) * 100

    # Pondérations : pertes 35, latence 30, jitter 25, dispersion 10.
    $lossScore = if ($loss -le 0) { 35 } elseif ($loss -le 1) { 30 } elseif ($loss -le 2) { 24 } elseif ($loss -le 5) { 14 } elseif ($loss -le 10) { 5 } else { 0 }
    $latencyScore = if ($median -le 20) { 30 } elseif ($median -le 40) { 26 } elseif ($median -le 70) { 21 } elseif ($median -le 100) { 15 } elseif ($median -le 150) { 8 } elseif ($median -le 250) { 3 } else { 0 }
    $jitterScore = if ($null -eq $jitter) { 0 } elseif ($jitter -le 5) { 25 } elseif ($jitter -le 10) { 22 } elseif ($jitter -le 20) { 17 } elseif ($jitter -le 35) { 11 } elseif ($jitter -le 60) { 5 } else { 0 }
    $spreadScore = if ($spread -le 8) { 10 } elseif ($spread -le 20) { 8 } elseif ($spread -le 40) { 5 } elseif ($spread -le 80) { 2 } else { 0 }
    $score = [int][Math]::Max(0, [Math]::Min(100, [Math]::Round($lossScore + $latencyScore + $jitterScore + $spreadScore)))

    $label = if ($score -ge 90) { 'Excellent' } elseif ($score -ge 75) { 'Bon' } elseif ($score -ge 55) { 'Correct' } elseif ($score -ge 35) { 'Fragile' } else { 'Faible' }
    $confidence = if ($valid.Count -ge 20) { 'Élevée' } elseif ($valid.Count -ge 10) { 'Moyenne' } else { 'Faible' }
    $recommendations = New-Object System.Collections.Generic.List[string]

    if ($loss -gt 2) { $recommendations.Add('Pertes de paquets élevées : vérifie le Wi-Fi ou le câble, puis teste près de la box.') }
    elseif ($loss -gt 0) { $recommendations.Add('Quelques pertes détectées : relance le test et compare Wi-Fi et Ethernet.') }
    if ($null -ne $jitter -and $jitter -gt 20) { $recommendations.Add('Gigue élevée : limite les transferts en arrière-plan et vérifie la stabilité du Wi-Fi.') }
    if ($median -gt 70) { $recommendations.Add('Latence Internet élevée : compare avec la passerelle pour distinguer le réseau local du trajet Internet.') }
    if ($spread -gt 40) { $recommendations.Add('Latence très variable : répète les mesures à un autre moment, sans téléchargement en cours.') }

    $gatewayValues = @($window | Where-Object { $_.GatewayStatus -eq 'Success' -and $null -ne $_.GatewayMs } | ForEach-Object { [double]$_.GatewayMs } | Sort-Object)
    if ($gatewayValues.Count -ge 3) {
        $gatewayMedian = $gatewayValues[[int][Math]::Floor(($gatewayValues.Count - 1) / 2)]
        if (($gatewayValues.Count % 2) -eq 0) { $gatewayMedian = ($gatewayValues[($gatewayValues.Count / 2) - 1] + $gatewayValues[$gatewayValues.Count / 2]) / 2 }
        if ($gatewayMedian -gt 15) { $recommendations.Add('La box répond lentement : rapproche-toi du routeur ou essaie Ethernet.') }
        elseif ($gatewayMedian -le 5 -and $median -gt 70) { $recommendations.Add('La box répond bien mais Internet est lent : le problème semble au-delà du réseau local.') }
    }
    if ($recommendations.Count -eq 0) { $recommendations.Add('Rien d’anormal détecté. Garde une surveillance active pour confirmer cette tendance.') }

    [pscustomobject]@{
        Ready = $true; Score = $score; Label = $label; Confidence = $confidence
        LatencyMs = [Math]::Round($median, 1); JitterMs = if ($null -ne $jitter) { [Math]::Round($jitter, 1) } else { $null }
        LossPercent = [Math]::Round($loss, 1); SpreadMs = [Math]::Round($spread, 1)
        Components = [pscustomobject]@{ Loss = $lossScore; Latency = $latencyScore; Jitter = $jitterScore; Stability = $spreadScore }
        Recommendations = @($recommendations.ToArray() | Select-Object -First 3)
        SampleCount = $valid.Count; WindowCount = $total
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
        [long]$MaxBytes = 1500MB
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

Export-ModuleMember -Function Test-BoostInternetSpeed, Get-BoostInternetJitter, Get-BoostNetworkQuality, Export-BoostInternetSamples, Get-BoostSpeedSummary, Invoke-BoostLiveSpeedTest
