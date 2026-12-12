BeforeAll {
  $script:DashboardPath = Join-Path $PSScriptRoot '..\Dashboard-Boost.ps1'
  $script:DashboardSource = Get-Content -LiteralPath $script:DashboardPath -Raw
  $match = [regex]::Match($script:DashboardSource, '(?s)\[xml\]\$xaml\s*=\s*@''\r?\n(.*?)\r?\n''@')
  $match.Success | Should -BeTrue
  [xml]$script:DashboardXaml = $match.Groups[1].Value
  $script:Ns = New-Object System.Xml.XmlNamespaceManager($script:DashboardXaml.NameTable)
  $script:Ns.AddNamespace('x','http://schemas.microsoft.com/winfx/2006/xaml')
}

Describe 'Dashboard XAML structure' {
  It 'contains the independent page host and navigation controls' {
    foreach ($name in @('PageHost','NavHome','NavOverview','NavNetwork','NavTools')) {
      $script:DashboardXaml.SelectSingleNode("//*[@x:Name='$name']", $script:Ns) | Should -Not -BeNullOrEmpty
    }
  }

  It 'contains all controls required by the diagnostic and export handlers' {
    foreach ($name in @('OverviewPanel','NetworkPanel','ToolsPanel','RefreshNetworkButton','StartButton','StopButton','IntervalSelector','GamingButton','SpeedTestButton','DiagnosticsButton','ReportButton','CopySummaryButton','ClearHistoryButton','ExportButton')) {
      $script:DashboardXaml.SelectSingleNode("//*[@x:Name='$name']", $script:Ns) | Should -Not -BeNullOrEmpty
    }
    $script:DashboardXaml.SelectSingleNode("//*[@x:Name='IntervalSelector']", $script:Ns).SelectNodes('./ComboBoxItem').Count | Should -Be 3
  }

  It 'keeps the original source panels hidden so they can be moved into their own pages' {
    $sourceHost = $script:DashboardXaml.SelectSingleNode("//ScrollViewer[@Visibility='Collapsed']")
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
