BeforeAll {
  $script:ModulePath = Join-Path $PSScriptRoot '..\Dashboard-Tools.psm1'
  Import-Module $script:ModulePath -Force
}

Describe 'Dashboard helper module' {
  It 'exports the expected helper functions' {
    Get-Command Test-BoostInternetSpeed -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    Get-Command Get-BoostInternetJitter -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    Get-Command Export-BoostInternetSamples -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    Get-Command Test-BoostInternetDiagnostics -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    Get-Command Export-BoostInternetHtmlReport -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    Get-Command Get-BoostInternetQualityScore -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
  }
}

Describe 'Get-BoostInternetJitter' {
  It 'returns null when there are fewer than two valid measurements' {
    Get-BoostInternetJitter -Samples @() | Should -BeNullOrEmpty
    Get-BoostInternetJitter -Samples @([pscustomobject]@{InternetMs=18}) | Should -BeNullOrEmpty
  }

  It 'calculates the average absolute change between adjacent successful pings' {
    $samples = @(
      [pscustomobject]@{InternetMs=10}
      [pscustomobject]@{InternetMs=20}
      [pscustomobject]@{InternetMs=15}
    )
    Get-BoostInternetJitter -Samples $samples | Should -Be 7.5
  }

  It 'ignores failed samples rather than treating them as zero milliseconds' {
    $samples = @(
      [pscustomobject]@{InternetMs=10}
      [pscustomobject]@{InternetMs=$null}
      [pscustomobject]@{InternetMs=16}
      [pscustomobject]@{InternetMs=20}
    )
    Get-BoostInternetJitter -Samples $samples | Should -Be 4
  }
}

Describe 'Export-BoostInternetSamples' {
  It 'writes only the documented measurement columns to CSV' {
    $path = Join-Path $TestDrive 'connection-history.csv'
    $samples = @(
      [pscustomobject]@{Time=[datetime]'2026-12-12T12:00:00';Target='1.1.1.1';GamingMode=$false;InternetMs=12;InternetStatus='Success';GatewayMs=2;GatewayStatus='Success';PrivateExtra='must not export'}
      [pscustomobject]@{Time=[datetime]'2026-12-12T12:00:02';Target='example.com';GamingMode=$true;InternetMs=$null;InternetStatus='TimedOut';GatewayMs=3;GatewayStatus='Success';PrivateExtra='must not export'}
    )

    $file = Export-BoostInternetSamples -Samples $samples -Path $path
    $file.Exists | Should -BeTrue
    $rows = @(Import-Csv -LiteralPath $path)
    $rows.Count | Should -Be 2
    ($rows[0].PSObject.Properties.Name -join ',') | Should -Be 'Time,Target,GamingMode,InternetMs,InternetStatus,GatewayMs,GatewayStatus'
    $rows[0].InternetMs | Should -Be '12'
    $rows[0].Target | Should -Be '1.1.1.1'
    $rows[0].GamingMode | Should -Be 'False'
    $rows[1].Target | Should -Be 'example.com'
    $rows[1].GamingMode | Should -Be 'True'
    $rows[1].InternetStatus | Should -Be 'TimedOut'
    $rows[0].PSObject.Properties.Name | Should -Not -Contain 'PrivateExtra'
  }

  It 'rejects an empty history' {
    { Export-BoostInternetSamples -Samples @() -Path (Join-Path $TestDrive 'empty.csv') } | Should -Throw '*Aucune mesure*'
  }
}

Describe 'Test-BoostInternetSpeed input limits' {
  It 'rejects downloads outside the safe configured range without starting a network test' {
    { Test-BoostInternetSpeed -DownloadMegabytes 0 } | Should -Throw
    { Test-BoostInternetSpeed -DownloadMegabytes 21 } | Should -Throw
  }

  It 'rejects uploads outside the safe configured range without starting a network test' {
    { Test-BoostInternetSpeed -UploadMegabytes 0 } | Should -Throw
    { Test-BoostInternetSpeed -UploadMegabytes 11 } | Should -Throw
  }
}


Describe 'Export-BoostInternetHtmlReport' {
  It 'creates a local HTML report with a summary and session measurements' {
    $path = Join-Path $TestDrive 'network-report.html'
    $samples = @(
      [pscustomobject]@{Time=[datetime]'2026-12-12T12:00:00';Target='1.1.1.1';GamingMode=$false;InternetMs=12;InternetStatus='Success';GatewayMs=2;GatewayStatus='Success'}
      [pscustomobject]@{Time=[datetime]'2026-12-12T12:00:02';Target='1.1.1.1';GamingMode=$false;InternetMs=16;InternetStatus='Success';GatewayMs=3;GatewayStatus='Success'}
    )
    $file = Export-BoostInternetHtmlReport -Samples $samples -Path $path -Score 91
    $file.Exists | Should -BeTrue
    $html = Get-Content -LiteralPath $path -Raw
    $html | Should -Match 'Rapport Boost Internet'
    $html | Should -Match '91 / 100'
    $html | Should -Match 'Mesures'
    $html | Should -Match '1.1.1.1'
  }

  It 'rejects an empty session' {
    { Export-BoostInternetHtmlReport -Samples @() -Path (Join-Path $TestDrive 'empty.html') } | Should -Throw '*Aucune mesure*'
  }
}


Describe 'Get-BoostInternetQualityScore' {
  It 'waits for at least five samples' {
    $samples = @(
      [pscustomobject]@{InternetMs=12}
      [pscustomobject]@{InternetMs=13}
      [pscustomobject]@{InternetMs=14}
      [pscustomobject]@{InternetMs=15}
    )
    (Get-BoostInternetQualityScore -Samples $samples).Score | Should -BeNullOrEmpty
  }

  It 'returns a bounded score and a transparent component breakdown' {
    $samples = @(
      [pscustomobject]@{InternetMs=12}
      [pscustomobject]@{InternetMs=13}
      [pscustomobject]@{InternetMs=14}
      [pscustomobject]@{InternetMs=15}
      [pscustomobject]@{InternetMs=14}
    )
    $result = Get-BoostInternetQualityScore -Samples $samples
    $result.Score | Should -BeGreaterOrEqual 0
    $result.Score | Should -BeLessOrEqual 100
    ($result.LatencyPoints + $result.JitterPoints + $result.LossPoints) | Should -BeGreaterThan 0
    $result.Advice | Should -Not -BeNullOrEmpty
  }

  It 'caps the score when packet loss is severe even if successful pings are fast' {
    $samples = @(
      [pscustomobject]@{InternetMs=12}
      [pscustomobject]@{InternetMs=13}
      [pscustomobject]@{InternetMs=14}
      [pscustomobject]@{InternetMs=$null}
      [pscustomobject]@{InternetMs=$null}
    )
    $result = Get-BoostInternetQualityScore -Samples $samples
    $result.LossPercent | Should -Be 40
    $result.ScoreCap | Should -Be 25
    $result.Score | Should -BeLessOrEqual 25
  }

  It 'does not invent a score when most recent pings fail' {
    $samples = @(
      [pscustomobject]@{InternetMs=$null}
      [pscustomobject]@{InternetMs=$null}
      [pscustomobject]@{InternetMs=12}
      [pscustomobject]@{InternetMs=$null}
      [pscustomobject]@{InternetMs=$null}
    )
    (Get-BoostInternetQualityScore -Samples $samples).Score | Should -BeNullOrEmpty
  }
}


Describe 'Get-BoostSpeedSummary' {
  It 'calculates sustained throughput after the warm-up interval' {
    $points = @(
      [pscustomobject]@{T=0.0;Bytes=0L}
      [pscustomobject]@{T=1.0;Bytes=1000000L}
      [pscustomobject]@{T=2.0;Bytes=3000000L}
    )
    $result = Get-BoostSpeedSummary -Points $points -WarmupSeconds 0.5
    $result.AverageMBs | Should -Be 2
    $result.AverageMbits | Should -Be 16
    $result.TotalMB | Should -Be 3
  }

  It 'returns no result when there are not enough measurement points' {
    Get-BoostSpeedSummary -Points @([pscustomobject]@{T=0.0;Bytes=0L}) | Should -BeNullOrEmpty
  }
}
