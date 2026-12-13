BeforeAll {
  $script:Main = Join-Path $PSScriptRoot '..\Boost-Connexion.ps1'
  $tokens = $null
  $errors = $null
  $script:Ast = [System.Management.Automation.Language.Parser]::ParseFile($script:Main, [ref]$tokens, [ref]$errors)
  $script:ParseErrors = @($errors)

  # Charge uniquement les fonctions pures du script (sans lancer le script, qui modifie Windows).
  $wanted = 'Get-Median', 'Get-Pct', 'Get-PctIfAvailable', 'Format-Milliseconds'
  $functions = $script:Ast.FindAll({
      param($node)
      $node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $node.Name -in $wanted
    }, $true)
  foreach ($fn in $functions) { . ([scriptblock]::Create($fn.Extent.Text)) }
}

Describe 'main script' {
  It 'has no syntax error' {
    $script:ParseErrors.Count | Should -Be 0
  }

  It 'defines every function covered by these tests' {
    foreach ($name in 'Get-Median', 'Get-Pct', 'Get-PctIfAvailable', 'Format-Milliseconds') {
      Get-Command $name -CommandType Function -ErrorAction SilentlyContinue | Should -Not -BeNullOrEmpty
    }
  }

  It 'does not use a parameter that Set-NetAdapterPowerManagement does not have' {
    # Regression : ce parametre n'existe pas, le reglage n'etait jamais applique.
    (Get-Content $script:Main -Raw) | Should -Not -Match 'AllowComputerToTurnOffDevice'
  }
}

Describe 'Get-Median' {
  It 'returns null for an empty sample' {
    Get-Median @() | Should -BeNullOrEmpty
  }

  It 'returns the middle value for an odd sample count' {
    Get-Median @(9, 1, 5) | Should -Be 5
  }

  It 'averages the two middle values for an even sample count' {
    Get-Median @(8, 2, 6, 4) | Should -Be 5
  }

  It 'supports decimal measurements' {
    Get-Median @(1.5, 2.5, 9.5, 4.5) | Should -Be 3.5
  }
}

Describe 'percentage comparisons' {
  It 'returns a positive percentage when latency decreases' {
    Get-Pct -Before 100 -After 75 | Should -Be 25
  }

  It 'returns a negative percentage when latency increases' {
    Get-Pct -Before 100 -After 125 | Should -Be -25
  }

  It 'returns 0 when the baseline is zero' {
    Get-Pct -Before 0 -After 10 | Should -Be 0
  }

  It 'returns null when either measurement is unavailable' {
    Get-PctIfAvailable -Before $null -After 10 | Should -BeNullOrEmpty
    Get-PctIfAvailable -Before 10 -After $null | Should -BeNullOrEmpty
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

  It 'ships every launcher with the script it calls' {
    foreach ($pair in @(
        @('SUIVRE-Connexion.bat', 'Suivi-Connexion.ps1'),
        @('DIAGNOSTIC-Reseau.bat', 'Diagnostic-Reseau.ps1'))) {
      Test-Path (Join-Path $PSScriptRoot "..\$($pair[1])") | Should -BeTrue
      (Get-Content (Join-Path $PSScriptRoot "..\$($pair[0])") -Raw) | Should -Match ([regex]::Escape($pair[1]))
    }
  }
}

Describe 'Boost-Connexion adapter driver power settings' {
  BeforeAll { $script:Src = Get-Content -LiteralPath (Join-Path $PSScriptRoot '..\Boost-Connexion.ps1') -Raw }

  It 'only touches a short whitelist of power-saving keywords' {
    $script:Src | Should -Match "\`$AdvPowerKeywords = @\('\*EEE','EnableGreenEthernet','GreenEthernet','PowerSavingMode','GigaLite','ULPMode'\)"
  }
  It 'saves the original values before changing them and can restore them' {
    $script:Src.IndexOf('Save-AdvBackup $all') | Should -BeLessThan $script:Src.IndexOf('Set-AdvancedValues $zero')
    $script:Src | Should -Match 'function Restore-AdvancedSettings'
  }
  It 'rolls back automatically when the link does not come back' {
    $script:Src | Should -Match 'Test-LinkAlive'
    $script:Src | Should -Match 'Retour automatique des reglages de carte'
  }
  It 'Revert restores the adapter settings' {
    $script:Src | Should -Match '(?s)function Invoke-Restore.*Restore-AdvancedSettings'
  }
}
