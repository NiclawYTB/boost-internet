Describe 'Build-Exe.ps1' {
    It 'embarque uniquement des scripts qui existent' {
        $root = Split-Path -Parent $PSScriptRoot
        $text = Get-Content -LiteralPath (Join-Path $root 'Build-Exe.ps1') -Raw
        $m = [regex]::Match($text, '(?s)\$scripts\s*=\s*@\((.*?)\)')
        $m.Success | Should -BeTrue
        $names = [regex]::Matches($m.Groups[1].Value, "'([^']+)'") | ForEach-Object { $_.Groups[1].Value }
        $names.Count | Should -BeGreaterThan 3
        foreach ($n in $names) { Test-Path -LiteralPath (Join-Path $root $n) | Should -BeTrue -Because "$n doit exister" }
    }
    It 'le lanceur ouvre directement le tableau de bord' {
        $root = Split-Path -Parent $PSScriptRoot
        $cs = Get-Content -LiteralPath (Join-Path $root 'launcher\BoostInternet.cs') -Raw
        $cs | Should -Match ([regex]::Escape('Dashboard-Boost.ps1'))
    }
    It 'le tableau de bord integre tous les autres scripts embarques' {
        $root = Split-Path -Parent $PSScriptRoot
        $dash = Get-Content -LiteralPath (Join-Path $root 'Dashboard-Boost.ps1') -Raw
        foreach ($n in 'Boost-Connexion.ps1','Diagnostic-Reseau.ps1','Suivi-Connexion.ps1') { $dash | Should -Match ([regex]::Escape($n)) -Because "le panneau doit lancer $n" }
    }
}
