#Requires -Version 5.1
<#
  Score de qualité réseau explicable.
  Les métriques absentes sont exclues puis les poids restants sont renormalisés.
  Le score est indicatif et ne remplace pas un test applicatif.
#>

function Get-BoostMetricScore {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateSet('Latency','Jitter','Loss','Download','Upload')][string]$Metric,
        [Parameter(Mandatory)][double]$Value
    )
    switch ($Metric) {
        'Latency' {
            if ($Value -le 20) { return 100.0 }
            if ($Value -le 50) { return [Math]::Round(100 - (($Value - 20) * 0.8), 1) }
            if ($Value -le 100) { return [Math]::Round(76 - (($Value - 50) * 0.72), 1) }
            if ($Value -le 200) { return [Math]::Round(40 - (($Value - 100) * 0.3), 1) }
            return 10.0
        }
        'Jitter' {
            if ($Value -le 5) { return 100.0 }
            if ($Value -le 15) { return [Math]::Round(100 - (($Value - 5) * 1.5), 1) }
            if ($Value -le 30) { return [Math]::Round(85 - (($Value - 15) * 2), 1) }
            if ($Value -le 50) { return [Math]::Round(55 - (($Value - 30) * 1.5), 1) }
            return 15.0
        }
        'Loss' {
            if ($Value -le 0) { return 100.0 }
            if ($Value -le 1) { return 85.0 }
            if ($Value -le 2) { return 70.0 }
            if ($Value -le 5) { return 40.0 }
            return 10.0
        }
        'Download' {
            if ($Value -ge 100) { return 100.0 }
            if ($Value -ge 50) { return [Math]::Round(85 + (($Value - 50) * 0.3), 1) }
            if ($Value -ge 25) { return [Math]::Round(70 + (($Value - 25) * 0.6), 1) }
            if ($Value -ge 10) { return [Math]::Round(50 + (($Value - 10) * 1.333), 1) }
            if ($Value -ge 5) { return [Math]::Round(30 + (($Value - 5) * 4), 1) }
            return [Math]::Max(0, [Math]::Round($Value * 6, 1))
        }
        'Upload' {
            if ($Value -ge 20) { return 100.0 }
            if ($Value -ge 10) { return [Math]::Round(80 + (($Value - 10) * 2), 1) }
            if ($Value -ge 5) { return [Math]::Round(55 + (($Value - 5) * 5), 1) }
            if ($Value -ge 1) { return [Math]::Round(20 + (($Value - 1) * 8.75), 1) }
            return [Math]::Max(0, [Math]::Round($Value * 20, 1))
        }
    }
}

function Get-BoostNetworkQuality {
    [CmdletBinding()]
    param(
        [double]$LatencyMs,
        [double]$JitterMs,
        [double]$PacketLossPercent,
        [double]$DownloadMbps,
        [double]$UploadMbps,
        [double]$GatewayLatencyMs,
        [ValidateSet('Gaming','Video','General','Browsing')][string]$Profile = 'General'
    )
    $metrics = @()
    $weights = switch ($Profile) {
        'Gaming' { @{ Latency = 35; Jitter = 30; Loss = 30; Download = 3; Upload = 2 } }
        'Video' { @{ Latency = 25; Jitter = 20; Loss = 20; Download = 25; Upload = 10 } }
        'Browsing' { @{ Latency = 20; Jitter = 15; Loss = 20; Download = 30; Upload = 15 } }
        default { @{ Latency = 30; Jitter = 20; Loss = 25; Download = 15; Upload = 10 } }
    }
    foreach ($name in @('Latency','Jitter','Loss','Download','Upload')) {
        $value = switch ($name) {
            'Latency' { $LatencyMs }
            'Jitter' { $JitterMs }
            'Loss' { $PacketLossPercent }
            'Download' { $DownloadMbps }
            'Upload' { $UploadMbps }
        }
        $provided = switch ($name) {
            'Latency' { $PSBoundParameters.ContainsKey('LatencyMs') }
            'Jitter' { $PSBoundParameters.ContainsKey('JitterMs') }
            'Loss' { $PSBoundParameters.ContainsKey('PacketLossPercent') }
            'Download' { $PSBoundParameters.ContainsKey('DownloadMbps') }
            'Upload' { $PSBoundParameters.ContainsKey('UploadMbps') }
        }
        if ($provided -and $null -ne $value -and $value -ge 0) {
            $metrics += [pscustomobject]@{
                Name = $name
                Value = [Math]::Round($value, 2)
                Score = Get-BoostMetricScore -Metric $name -Value $value
                Weight = $weights[$name]
            }
        }
    }
    if ($metrics.Count -eq 0) {
        return [pscustomobject]@{ Score = $null; Grade = 'N/D'; Confidence = 'Aucune mesure'; CoveragePercent = 0; Metrics = @(); Recommendations = @('Démarre la surveillance et effectue un test de débit pour calculer le score.') }
    }
    $weightTotal = ($metrics | Measure-Object -Property Weight -Sum).Sum
    $score = 0.0
    foreach ($metric in $metrics) { $score += $metric.Score * $metric.Weight }
    $score = [int][Math]::Round($score / $weightTotal, 0)
    $coverage = [int][Math]::Round(($metrics.Count / 5) * 100, 0)
    $grade = if ($score -ge 90) { 'Excellent' } elseif ($score -ge 75) { 'Très bon' } elseif ($score -ge 60) { 'Correct' } elseif ($score -ge 40) { 'Faible' } else { 'Mauvais' }

    $recommendations = New-Object 'System.Collections.Generic.List[string]'
    $latencyMetric = $metrics | Where-Object Name -eq 'Latency' | Select-Object -First 1
    $jitterMetric = $metrics | Where-Object Name -eq 'Jitter' | Select-Object -First 1
    $lossMetric = $metrics | Where-Object Name -eq 'Loss' | Select-Object -First 1
    $downloadMetric = $metrics | Where-Object Name -eq 'Download' | Select-Object -First 1
    $uploadMetric = $metrics | Where-Object Name -eq 'Upload' | Select-Object -First 1

    if ($lossMetric -and $lossMetric.Value -gt 1) { $recommendations.Add('Pertes de paquets : vérifie d''abord le Wi-Fi, les câbles et la stabilité de la box. Recommence le test pour confirmer.') }
    if ($jitterMetric -and $jitterMetric.Value -gt 15) { $recommendations.Add('Jitter élevé : une connexion instable peut gêner les jeux et les appels. Teste près de la box ou en Ethernet pour comparer.') }
    if ($latencyMetric -and $latencyMetric.Value -gt 50) {
        if ($PSBoundParameters.ContainsKey('GatewayLatencyMs') -and $GatewayLatencyMs -ge 0 -and ($LatencyMs - $GatewayLatencyMs) -gt 20) {
            $recommendations.Add('La latence augmente surtout au-delà de la box : compare à un autre moment et contacte ton fournisseur si cela persiste.')
        } elseif ($PSBoundParameters.ContainsKey('GatewayLatencyMs') -and $GatewayLatencyMs -gt 10) {
            $recommendations.Add('La latence vers la box est déjà élevée : rapproche-toi du routeur ou essaie une connexion Ethernet.')
        } else {
            $recommendations.Add('Latence Internet élevée : compare Ethernet et Wi-Fi, puis refais une mesure à un autre moment.')
        }
    }
    if ($downloadMetric -and $downloadMetric.Value -lt 25) { $recommendations.Add('Débit descendant limité : vérifie les téléchargements simultanés et compare le résultat en Ethernet.') }
    if ($uploadMetric -and $uploadMetric.Value -lt 5) { $recommendations.Add('Débit montant limité : les envois de fichiers et visioconférences peuvent être affectés. Vérifie les usages simultanés.') }
    if ($recommendations.Count -eq 0) { $recommendations.Add('Aucun défaut majeur détecté sur les mesures disponibles. Refais un test à plusieurs moments pour confirmer la stabilité.') }
    if ($coverage -lt 100) { $recommendations.Add('Score partiel : lance aussi le test de débit pour intégrer le descendant et le montant.') }

    [pscustomobject]@{
        Score = $score
        Grade = $grade
        Confidence = if ($coverage -eq 100) { 'Mesures complètes' } elseif ($coverage -ge 60) { 'Mesures partielles' } else { 'Confiance limitée' }
        CoveragePercent = $coverage
        Metrics = @($metrics)
        Recommendations = @($recommendations.ToArray())
    }
}

Export-ModuleMember -Function Get-BoostNetworkQuality, Get-BoostMetricScore
