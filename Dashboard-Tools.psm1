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

Export-ModuleMember -Function Test-BoostInternetSpeed, Get-BoostInternetJitter, Export-BoostInternetSamples
