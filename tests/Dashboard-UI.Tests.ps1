BeforeAll {
  $script:DashboardPath = Join-Path $PSScriptRoot '..\Dashboard-Boost.ps1'
  $script:DashboardSource = Get-Content -LiteralPath $script:DashboardPath -Raw
  $match = [regex]::Match($script:DashboardSource, '(?s)\[xml\]\$xaml\s*=\s*@''\r?\n(.*?)\r?\n''@')
  if (-not $match.Success) { throw 'Dashboard XAML block was not found.' }
  [xml]$script:DashboardXaml = $match.Groups[1].Value
  $script:Ns = [System.Xml.XmlNamespaceManager]::new($script:DashboardXaml.NameTable)
  $script:Ns.AddNamespace('x','http://schemas.microsoft.com/winfx/2006/xaml')
}
Describe 'Dashboard top KPI cards' {
  It 'contains five cards including the latest download and upload benchmark' {
    foreach ($name in @('InternetPing','GatewayPing','LossValue','NetworkScoreValue','NetworkSpeedValue','NetworkSpeedSub')) {
      $script:DashboardXaml.SelectSingleNode("//*[@x:Name='$name']", $script:Ns) | Should -Not -BeNullOrEmpty
    }
    $script:DashboardXaml.SelectSingleNode("//p:Grid[@Grid.Row='1']", $script:Ns) | Should -Not -BeNullOrEmpty
  }
  It 'updates the speed card from the normalized benchmark result' {
    $script:DashboardSource | Should -Match '\$script:Controls\.NetworkSpeedValue\.Text'
    $script:DashboardSource | Should -Match '\$script:LatestDownloadMbps = \[double\]\$result\.DownloadMbps'
    $script:DashboardSource | Should -Match '\$script:LatestUploadMbps = \[double\]\$result\.UploadMbps'
  }
}
