# Installs the coding models listed in models.txt (Windows PowerShell).
#   .\install-models.ps1            -> core models only
#   .\install-models.ps1 -Full      -> core + optional models (large downloads!)
param([switch]$Full)
if (-not (Get-Command ollama -ErrorAction SilentlyContinue)) {
  Write-Host "Ollama is not installed. Get it from https://ollama.com, start it, then re-run this script."; exit 1
}
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
foreach ($line in Get-Content (Join-Path $here "models.txt")) {
  if ($line -match '^\s*#' -or $line -notmatch '\S') { continue }
  $p = $line -split '\s+', 4
  if ($p[0] -eq 'core' -or $Full) { Write-Host "Pulling $($p[1]) ($($p[2]))..."; ollama pull $p[1] }
}
ollama list
