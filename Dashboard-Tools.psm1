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

function Get-BoostNetworkQualityScore {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Samples,
        [ValidateRange(1,60)][int]$MinimumSuccessfulSamples = 5
    )
    $successful = @($Samples | Where-Object { $null -ne $_.InternetMs })
    if ($successful.Count -lt $MinimumSuccessfulSamples) {
        return [pscustomobject]@{
            Score = $null
            Label = 'Collecte en cours'
            AverageMs = $null
            JitterMs = $null
            LossPercent = $null
            SampleCount = $Samples.Count
            SuccessfulCount = $successful.Count
        }
    }

    $average = ($successful | ForEach-Object { [double]$_.InternetMs } | Measure-Object -Average).Average
    $jitter = Get-BoostInternetJitter -Samples $successful
    $lossPercent = (($Samples.Count - $successful.Count) / [double]$Samples.Count) * 100
    $latencyScore = if ($average -le 20) { 100 } elseif ($average -le 50) { 85 } elseif ($average -le 100) { 65 } elseif ($average -le 180) { 45 } else { 25 }
    $jitterScore = if ($null -eq $jitter) { 50 } elseif ($jitter -le 5) { 100 } elseif ($jitter -le 15) { 80 } elseif ($jitter -le 30) { 60 } else { 35 }
    $lossScore = if ($lossPercent -eq 0) { 100 } elseif ($lossPercent -le 2) { 85 } elseif ($lossPercent -le 5) { 60 } elseif ($lossPercent -le 10) { 35 } else { 10 }
    $score = [int][Math]::Round(($latencyScore * 0.5) + ($jitterScore * 0.3) + ($lossScore * 0.2))
    $label = if ($score -ge 90) { 'Excellente stabilité' } elseif ($score -ge 75) { 'Bonne stabilité' } elseif ($score -ge 55) { 'Stabilité moyenne' } elseif ($score -ge 35) { 'Stabilité fragile' } else { 'Connexion instable' }

    [pscustomobject]@{
        Score = $score
        Label = $label
        AverageMs = [Math]::Round($average, 2)
        JitterMs = $jitter
        LossPercent = [Math]::Round($lossPercent, 2)
        SampleCount = $Samples.Count
        SuccessfulCount = $successful.Count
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

Export-ModuleMember -Function Test-BoostInternetSpeed, Get-BoostInternetJitter, Get-BoostNetworkQualityScore, Export-BoostInternetSamples, Get-BoostSpeedSummary, Invoke-BoostLiveSpeedTest
