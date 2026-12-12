BeforeAll {
  Import-Module (Join-Path $PSScriptRoot '..\Network-Benchmark.Helpers.psm1') -Force
}

Describe 'Get-Median' {
  It 'returns null for an empty sample' {
    $result = Get-Median -Values ([double[]]@())
    $result | Should -BeNullOrEmpty
  }

  It 'returns the middle value for an odd sample count' {
    Get-Median -Values @(9, 1, 5) | Should -Be 5
  }

  It 'averages the two middle values for an even sample count' {
    Get-Median -Values @(8, 2, 6, 4) | Should -Be 5
  }

  It 'supports decimal measurements' {
    Get-Median -Values @(1.5, 2.5, 9.5, 4.5) | Should -Be 3.5
  }
}

Describe 'percentage comparisons' {
  It 'returns a positive percentage when latency decreases' {
    Get-Pct -Before 100 -After 75 | Should -Be 25
  }

  It 'returns a negative percentage when latency increases' {
    Get-Pct -Before 100 -After 125 | Should -Be -25
  }

  It 'returns null when the baseline is zero' {
    (Get-Pct -Before 0 -After 10) | Should -BeNullOrEmpty
  }

  It 'returns null when either measurement is unavailable' {
    (Get-PctIfAvailable -Before $null -After 10) | Should -BeNullOrEmpty
    (Get-PctIfAvailable -Before 10 -After $null) | Should -BeNullOrEmpty
  }
}

Describe 'measurement formatting' {
  It 'shows N/D instead of a misleading zero for missing data' {
    Format-Milliseconds -Value $null | Should -Be 'N/D'
  }

  It 'adds the millisecond unit to available values' {
    Format-Milliseconds -Value 12.5 | Should -Be '12.5 ms'
  }
}

Describe 'launch scripts' {
  It 'launches the main PowerShell script' {
    $launcher = Get-Content (Join-Path $PSScriptRoot '..\LANCER-Boost.bat') -Raw
    $launcher | Should -Match 'Boost-Connexion\.ps1'
  }

  It 'passes the restore switch from the undo launcher' {
    $undo = Get-Content (Join-Path $PSScriptRoot '..\ANNULER-Boost.bat') -Raw
    $undo | Should -Match 'Boost-Connexion\.ps1.*-Revert'
  }
}
