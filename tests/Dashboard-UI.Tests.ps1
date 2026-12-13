BeforeAll {
  $script:DashboardPath = Join-Path $PSScriptRoot '..\Dashboard-Boost.ps1'
  $script:DashboardSource = Get-Content -LiteralPath $script:DashboardPath -Raw
  $match = [regex]::Match($script:DashboardSource, '(?s)\[xml\]\$xaml\s*=\s*@''\r?\n(.*?)\r?\n''@')
  if (-not $match.Success) { throw 'Dashboard XAML block was not found.' }
  [xml]$script:DashboardXaml = $match.Groups[1].Value
  $script:Ns = [System.Xml.XmlNamespaceManager]::new($script:DashboardXaml.NameTable)
  $script:Ns.AddNamespace('x','http://schemas.microsoft.com/winfx/2006/xaml')
  $script:Ns.AddNamespace('p','http://schemas.microsoft.com/winfx/2006/xaml/presentation')
}

Describe 'Dashboard XAML structure' {
  It 'contains the independent page host and navigation controls' {
    foreach ($name in @('PageHost','NavHome','NavOverview','NavNetwork','NavTools')) {
      $script:DashboardXaml.SelectSingleNode("//*[@x:Name='$name']", $script:Ns) | Should -Not -BeNullOrEmpty
    }
  }

  It 'contains all controls required by the diagnostic and export handlers' {
    foreach ($name in @('OverviewPanel','NetworkPanel','ToolsPanel','RefreshNetworkButton','NetworkRefreshStatus','BoostButton','RevertButton','DiagButton','FollowButton','HtmlReportButton','ReportButton','StartButton','StopButton','IntervalSelector','GamingButton','SpeedTestButton','LiveSpeedValue','LiveSpeedSub','LiveSpeedProgress','SpeedChart','LiveSpeedButton','DiagnosticsButton','ReportButton','CopySummaryButton','ClearHistoryButton','ExportButton')) {
      $script:DashboardXaml.SelectSingleNode("//*[@x:Name='$name']", $script:Ns) | Should -Not -BeNullOrEmpty
    }
    $script:DashboardXaml.SelectSingleNode("//*[@x:Name='IntervalSelector']", $script:Ns).SelectNodes('./p:ComboBoxItem', $script:Ns).Count | Should -Be 3
  }

  It 'keeps the original source panels hidden so they can be moved into their own pages' {
    $sourceHost = $script:DashboardXaml.SelectSingleNode("//p:ScrollViewer[@Visibility='Collapsed']", $script:Ns)
    $sourceHost | Should -Not -BeNullOrEmpty
    $sourceHost.SelectSingleNode(".//*[@x:Name='OverviewPanel']", $script:Ns) | Should -Not -BeNullOrEmpty
    $sourceHost.SelectSingleNode(".//*[@x:Name='NetworkPanel']", $script:Ns) | Should -Not -BeNullOrEmpty
    $sourceHost.SelectSingleNode(".//*[@x:Name='ToolsPanel']", $script:Ns) | Should -Not -BeNullOrEmpty
  }

  It 'routes each navigation action to a distinct page' {
    $script:DashboardSource | Should -Match "Show-DashboardPage 'Home'"
    $script:DashboardSource | Should -Match "Show-DashboardPage 'Overview'"
    $script:DashboardSource | Should -Match "Show-DashboardPage 'Network'"
    $script:DashboardSource | Should -Match "Show-DashboardPage 'Tools'"
  }
}


Describe 'Home dashboard quick metrics' {
  It 'creates four live summary cards and refreshes them from recent samples' {
    $script:DashboardSource | Should -Match 'New-HomeMetricCard'
    $script:DashboardSource | Should -Match 'function Update-HomeMetrics'
    $script:DashboardSource | Should -Match 'Select-Object -Last 30'
    $script:DashboardSource | Should -Match 'Update-HomeMetrics'
    foreach ($name in @('HomeMetricPing','HomeMetricLoss','HomeMetricGateway','HomeMetricSamples')) {
      $script:DashboardSource | Should -Match ([regex]::Escape('$script:' + $name))
    }
  }

  It 'changes the home action state while monitoring is active' {
    $script:DashboardSource | Should -Match 'Diagnostic en cours'
    $script:DashboardSource | Should -Match 'Relancer le diagnostic'
  }
}
