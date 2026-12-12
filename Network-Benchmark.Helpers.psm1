function Get-Median {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory = $true)]
    [AllowEmptyCollection()]
    [double[]]$Values
  )

  $sorted = @($Values | Sort-Object)
  if ($sorted.Count -eq 0) { return $null }

  $middle = [int][math]::Floor($sorted.Count / 2)
  if (($sorted.Count % 2) -eq 0) {
    return ([double]$sorted[$middle - 1] + [double]$sorted[$middle]) / 2
  }

  return [double]$sorted[$middle]
}

function Get-Pct {
  [CmdletBinding()]
  param([double]$Before, [double]$After)

  if ($Before -le 0) { return $null }
  return [math]::Round((($Before - $After) / $Before) * 100)
}

function Get-PctIfAvailable {
  [CmdletBinding()]
  param($Before, $After)

  if ($null -eq $Before -or $null -eq $After -or $Before -le 0) {
    return $null
  }

  return Get-Pct -Before ([double]$Before) -After ([double]$After)
}

function Format-Milliseconds {
  [CmdletBinding()]
  param($Value)

  if ($null -eq $Value) { return 'N/D' }
  return "$Value ms"
}

Export-ModuleMember -Function Get-Median, Get-Pct, Get-PctIfAvailable, Format-Milliseconds
