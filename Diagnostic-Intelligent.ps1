#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
$module = Join-Path $PSScriptRoot 'Network-Diagnostics.psm1'
Import-Module $module -Force
try {
    $result = Invoke-BoostIntelligentDiagnostic
    Write-Host ''
    Write-Host 'BOOST INTERNET - DIAGNOSTIC INTELLIGENT' -ForegroundColor Cyan
    Write-Host ('Interfaces actives : {0}' -f $result.ActiveAdapters.Count)
    foreach ($adapter in $result.ActiveAdapters) {
        Write-Host (' - {0} ({1}) | {2} | IPv4 {3}' -f $adapter.Name,$adapter.Type,$adapter.LinkSpeed,$adapter.IPv4)
    }
    if ($result.GatewayTest) { Write-Host ('Passerelle {0} : {1}/4 réponses, médiane {2} ms' -f $result.GatewayTest.Address,$result.GatewayTest.Received,$result.GatewayTest.MedianMs) }
    foreach ($dns in $result.DnsTests) { Write-Host ('DNS {0} : médiane {1} ms, {2}/{3} réussites' -f $dns.Server,$dns.MedianMs,$dns.Successes,$dns.Runs) }
    Write-Host ''
    Write-Host 'RECOMMANDATIONS' -ForegroundColor Yellow
    foreach ($recommendation in $result.Recommendations) { Write-Host (' • ' + $recommendation) }
    Write-Host ''
    Write-Host ('Rapport enregistré : {0}' -f $result.ReportPath) -ForegroundColor Green
    Start-Process notepad.exe -ArgumentList ('"' + $result.ReportPath + '"')
} catch {
    Write-Host ('Diagnostic impossible : ' + $_.Exception.Message) -ForegroundColor Red
}
Write-Host ''
Read-Host 'Appuie sur Entrée pour fermer'
