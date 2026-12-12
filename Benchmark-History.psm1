#Requires -Version 5.1
# Reliable repeated benchmark and local history for Boost Internet.
# Load Dashboard-Tools.psm1 before importing this module.

function Get-BoostPercentile {
    param([double[]]$Values, [ValidateRange(0,100)][double]$Percentile = 50)
    $sorted = @($Values | Sort-Object)
    if ($sorted.Count -eq 0) { return $null }
    $rank = ($Percentile / 100) * ($sorted.Count - 1)
    $lo = [int][Math]::Floor($rank)
    $hi = [int][Math]::Ceiling($rank)
    if ($lo -eq $hi) { return [Math]::Round($sorted[$lo], 2) }
    $weight = $rank - $lo
    [Math]::Round(($sorted[$lo] * (1 - $weight)) + ($sorted[$hi] * $weight), 2)
}

function Get-BoostLatencyStats {
    param([Parameter(Mandatory)][string]$Target, [ValidateRange(1,100)][int]$Samples = 12, [ValidateRange(100,5000)][int]$TimeoutMs = 1200)
    $ping = New-Object System.Net.NetworkInformation.Ping
    $values = New-Object 'System.Collections.Generic.List[double]'
    $sent = 0
    try {
        for ($i = 0; $i -lt $Samples; $i++) {
            $sent++
            try {
                $reply = $ping.Send($Target, $TimeoutMs)
                if ($reply.Status -eq [System.Net.NetworkInformation.IPStatus]::Success) { $values.Add([double]$reply.RoundtripTime) }
            } catch {}
            if ($i -lt ($Samples - 1)) { Start-Sleep -Milliseconds 180 }
        }
    } finally { $ping.Dispose() }
    $sorted = @($values.ToArray() | Sort-Object)
    $deltas = New-Object 'System.Collections.Generic.List[double]'
    for ($i = 1; $i -lt $sorted.Count; $i++) { $deltas.Add([Math]::Abs($sorted[$i] - $sorted[$i - 1])) }
    [pscustomobject]@{
        Target = $Target; Sent = $sent; Received = $sorted.Count
        LossPercent = [Math]::Round((($sent - $sorted.Count) / [double]$sent) * 100, 1)
        MedianMs = Get-BoostPercentile -Values $sorted -Percentile 50
        P95Ms = Get-BoostPercentile -Values $sorted -Percentile 95
        MinMs = if ($sorted.Count) { $sorted[0] } else { $null }
        MaxMs = if ($sorted.Count) { $sorted[-1] } else { $null }
        JitterMs = if ($deltas.Count) { Get-BoostPercentile -Values $deltas.ToArray() -Percentile 50 } else { $null }
        SampleCount = $sorted.Count
    }
}

function Get-BoostDefaultGatewayAddress {
    try {
        $route = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction Stop |
            Where-Object { $_.NextHop -and $_.NextHop -ne '0.0.0.0' } |
            Sort-Object RouteMetric, InterfaceMetric | Select-Object -First 1
        if ($route) { return [string]$route.NextHop }
    } catch {}
    return $null
}

function Get-BoostBenchmarkHistoryPath {
    $directory = Join-Path $env:LOCALAPPDATA 'BoostInternet'
    if (-not (Test-Path -LiteralPath $directory)) { New-Item -ItemType Directory -Path $directory -Force | Out-Null }
    Join-Path $directory 'benchmark-history.json'
}

function Get-BoostBenchmarkHistory {
    param([ValidateRange(1,5000)][int]$Last = 500)
    $path = Get-BoostBenchmarkHistoryPath
    if (-not (Test-Path -LiteralPath $path)) { return @() }
    try {
        $raw = Get-Content -LiteralPath $path -Raw -ErrorAction Stop
        if ([string]::IsNullOrWhiteSpace($raw)) { return @() }
        $data = ConvertFrom-Json -InputObject $raw -ErrorAction Stop
        if ($data.SchemaVersion -ne 1 -or $null -eq $data.Entries) { return @() }
        return @($data.Entries | Select-Object -Last $Last)
    } catch {
        Write-Warning "Historique illisible. Le fichier original est conserve : $($_.Exception.Message)"
        return @()
    }
}

function Add-BoostBenchmarkHistoryEntry {
    param([Parameter(Mandatory)]$Entry)
    $path = Get-BoostBenchmarkHistoryPath
    $entries = @(Get-BoostBenchmarkHistory -Last 5000) + @($Entry)
    if ($entries.Count -gt 1000) { $entries = @($entries | Select-Object -Last 1000) }
    $document = [ordered]@{ SchemaVersion = 1; UpdatedAt = (Get-Date).ToString('o'); Entries = @($entries) }
    $temporary = "$path.tmp"
    $json = ConvertTo-Json -InputObject $document -Depth 8
    [System.IO.File]::WriteAllText($temporary, $json, (New-Object System.Text.UTF8Encoding($false)))
    if (Test-Path -LiteralPath $path) {
        try { [System.IO.File]::Replace($temporary, $path, $null) }
        catch { Move-Item -LiteralPath $temporary -Destination $path -Force }
    } else { Move-Item -LiteralPath $temporary -Destination $path }
    return $path
}

function Export-BoostBenchmarkHistory {
    param([Parameter(Mandatory)][string]$Path)
    $entries = @(Get-BoostBenchmarkHistory -Last 5000)
    if ($entries.Count -eq 0) { throw 'Aucune mesure dans l''historique.' }
    $parent = Split-Path -Parent $Path
    if ($parent -and -not (Test-Path -LiteralPath $parent)) { New-Item -ItemType Directory -Path $parent -Force | Out-Null }
    $entries | Export-Csv -LiteralPath $Path -NoTypeInformation -Encoding UTF8
    Get-Item -LiteralPath $Path
}

function Invoke-BoostReliableBenchmark {
    [CmdletBinding()]
    param(
        [ValidateRange(2,7)][int]$Runs = 3,
        [ValidateRange(1,20)][int]$DownloadMegabytes = 10,
        [ValidateRange(1,10)][int]$UploadMegabytes = 3,
        [ValidateRange(4,30)][int]$LatencySamples = 12,
        [switch]$SkipLatency
    )
    if (-not (Get-Command Test-BoostInternetSpeed -ErrorAction SilentlyContinue)) {
        throw 'Charge Dashboard-Tools.psm1 avant Benchmark-History.psm1.'
    }
    $tests = New-Object 'System.Collections.Generic.List[object]'
    for ($i = 1; $i -le $Runs; $i++) {
        Write-Progress -Activity 'Benchmark Boost Internet' -Status "Test $i sur $Runs" -PercentComplete (($i / $Runs) * 100)
        $tests.Add((Test-BoostInternetSpeed -DownloadMegabytes $DownloadMegabytes -UploadMegabytes $UploadMegabytes))
        if ($i -lt $Runs) { Start-Sleep -Seconds 2 }
    }
    Write-Progress -Activity 'Benchmark Boost Internet' -Completed
    $downloads = @($tests | ForEach-Object { [double]$_.DownloadMbps })
    $uploads = @($tests | ForEach-Object { [double]$_.UploadMbps })
    $downloadMedian = Get-BoostPercentile -Values $downloads -Percentile 50
    $uploadMedian = Get-BoostPercentile -Values $uploads -Percentile 50
    $downloadMad = Get-BoostPercentile -Values @($downloads | ForEach-Object { [Math]::Abs($_ - $downloadMedian) }) -Percentile 50
    $uploadMad = Get-BoostPercentile -Values @($uploads | ForEach-Object { [Math]::Abs($_ - $uploadMedian) }) -Percentile 50
    $gateway = $null; $internet = $null
    if (-not $SkipLatency) {
        $gatewayAddress = Get-BoostDefaultGatewayAddress
        if ($gatewayAddress) { $gateway = Get-BoostLatencyStats -Target $gatewayAddress -Samples $LatencySamples }
        $internet = Get-BoostLatencyStats -Target '1.1.1.1' -Samples $LatencySamples
    }
    $entry = [pscustomobject]@{
        Id = [guid]::NewGuid().ToString(); TestedAt = (Get-Date).ToString('o')
        DownloadMbps = $downloadMedian; UploadMbps = $uploadMedian
        DownloadMinMbps = [Math]::Round(($downloads | Measure-Object -Minimum).Minimum, 2)
        DownloadMaxMbps = [Math]::Round(($downloads | Measure-Object -Maximum).Maximum, 2)
        UploadMinMbps = [Math]::Round(($uploads | Measure-Object -Minimum).Minimum, 2)
        UploadMaxMbps = [Math]::Round(($uploads | Measure-Object -Maximum).Maximum, 2)
        DownloadMedianAbsoluteDeviation = $downloadMad; UploadMedianAbsoluteDeviation = $uploadMad
        Runs = $Runs; DownloadMegabytesPerRun = $DownloadMegabytes; UploadMegabytesPerRun = $UploadMegabytes
        Server = 'Cloudflare speed.cloudflare.com'; GatewayLatency = $gateway; InternetLatency = $internet
        IndividualRuns = @($tests.ToArray() | ForEach-Object {
            [pscustomobject]@{ DownloadMbps = $_.DownloadMbps; UploadMbps = $_.UploadMbps; DownloadSeconds = $_.DownloadSeconds; UploadSeconds = $_.UploadSeconds; TestedAt = ([datetime]$_.TestedAt).ToString('o') }
        })
    }
    $historyPath = Add-BoostBenchmarkHistoryEntry -Entry $entry
    [pscustomobject]@{ Result = $entry; HistoryPath = $historyPath; HistoryCount = @(Get-BoostBenchmarkHistory).Count }
}

Export-ModuleMember -Function Invoke-BoostReliableBenchmark, Get-BoostBenchmarkHistory, Export-BoostBenchmarkHistory, Get-BoostLatencyStats, Get-BoostPercentile
