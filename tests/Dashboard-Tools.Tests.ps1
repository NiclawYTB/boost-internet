BeforeAll {
  $script:ModulePath = Join-Path $PSScriptRoot '..\Dashboard-Tools.psm1'
  Import-Module $script:ModulePath -Force
}

Describe 'Dashboard helper module' {
  It 'exports the expected helper functions' {
    Get-Command Test-BoostInternetSpeed -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    Get-Command Get-BoostInternetJitter -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    Get-Command Get-BoostNetworkQuality -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    Get-Command Export-BoostInternetSamples -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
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

Describe 'Get-BoostSpeedSummary' {
  It 'ecarte le demarrage et calcule le debit soutenu en MB/s' {
    # 0-2 s : 1 MB/s (montee en puissance), puis 10 MB/s constant jusqu a 10 s
    $points = @(
      [pscustomobject]@{ T = 0.0;  Bytes = 0 },
      [pscustomobject]@{ T = 1.0;  Bytes = 1000000 },
      [pscustomobject]@{ T = 2.0;  Bytes = 2000000 },
      [pscustomobject]@{ T = 4.0;  Bytes = 22000000 },
      [pscustomobject]@{ T = 6.0;  Bytes = 42000000 },
      [pscustomobject]@{ T = 8.0;  Bytes = 62000000 },
      [pscustomobject]@{ T = 10.0; Bytes = 82000000 }
    )
    $r = Get-BoostSpeedSummary -Points $points -WarmupSeconds 2
    $r.AverageMBs | Should -Be 10
    $r.AverageMbits | Should -Be 80
    $r.PeakMBs | Should -BeGreaterOrEqual 10
    $r.TotalMB | Should -Be 82
    $r.Seconds | Should -Be 10
  }
  It 'renvoie null sans assez de points' {
    Get-BoostSpeedSummary -Points @() | Should -BeNullOrEmpty
    Get-BoostSpeedSummary -Points @([pscustomobject]@{ T = 0.0; Bytes = 0 }) | Should -BeNullOrEmpty
  }
  It 'utilise toute la duree si le test est plus court que le demarrage' {
    $points = @([pscustomobject]@{ T = 0.0; Bytes = 0 }, [pscustomobject]@{ T = 1.0; Bytes = 5000000 })
    (Get-BoostSpeedSummary -Points $points -WarmupSeconds 2).AverageMBs | Should -Be 5
  }
}


Describe 'Get-BoostNetworkQuality' {
  It 'waits for enough recent measurements before publishing a score' {
    $samples = @(
      [pscustomobject]@{InternetMs=20;InternetStatus='Success';GatewayMs=2;GatewayStatus='Success'}
      [pscustomobject]@{InternetMs=21;InternetStatus='Success';GatewayMs=2;GatewayStatus='Success'}
      [pscustomobject]@{InternetMs=19;InternetStatus='Success';GatewayMs=2;GatewayStatus='Success'}
      [pscustomobject]@{InternetMs=22;InternetStatus='Success';GatewayMs=2;GatewayStatus='Success'}
    )
    $result = Get-BoostNetworkQuality -Samples $samples
    $result.Ready | Should -BeFalse
    $result.Score | Should -BeNullOrEmpty
  }

  It 'gives a high score to a low-latency stable connection without packet loss' {
    $samples = @()
    foreach ($latency in @(20,21,19,22,20,21,20,19,22,21,20,20)) {
      $samples += [pscustomobject]@{InternetMs=$latency;InternetStatus='Success';GatewayMs=2;GatewayStatus='Success'}
    }
    $result = Get-BoostNetworkQuality -Samples $samples
    $result.Ready | Should -BeTrue
    $result.Score | Should -BeGreaterOrEqual 90
    $result.Label | Should -Be 'Excellent'
    $result.Confidence | Should -Be 'Moyenne'
    $result.Recommendations.Count | Should -BeGreaterThan 0
  }

  It 'reduces the score and recommends investigation when packet loss and latency are high' {
    $samples = @()
    foreach ($i in 0..9) {
      if ($i -in 2,6) {
        $samples += [pscustomobject]@{InternetMs=$null;InternetStatus='TimedOut';GatewayMs=3;GatewayStatus='Success'}
      } else {
        $samples += [pscustomobject]@{InternetMs=180;InternetStatus='Success';GatewayMs=3;GatewayStatus='Success'}
      }
    }
    $result = Get-BoostNetworkQuality -Samples $samples
    $result.Ready | Should -BeTrue
    $result.Score | Should -BeLessThan 55
    ($result.Recommendations -join ' ') | Should -Match 'Pertes de paquets'
  }

  It 'uses the local gateway to distinguish a local latency issue from an upstream one' {
    $samples = @()
    foreach ($i in 0..11) {
      $samples += [pscustomobject]@{InternetMs=110;InternetStatus='Success';GatewayMs=2;GatewayStatus='Success'}
    }
    $result = Get-BoostNetworkQuality -Samples $samples
    ($result.Recommendations -join ' ') | Should -Match 'au-delà du réseau local'
  }
}
