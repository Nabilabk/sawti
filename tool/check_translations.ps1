# Verifie les traductions : memes cles en FR et AR, cles du code presentes,
# et textes ecrits en dur. Lancer depuis la racine du projet.

function Get-Keys($obj, $prefix) {
  $keys = @()
  foreach ($p in $obj.PSObject.Properties) {
    $name = if ($prefix) { "$prefix.$($p.Name)" } else { $p.Name }
    if ($p.Value -is [System.Management.Automation.PSCustomObject]) {
      $keys += Get-Keys $p.Value $name
    } else {
      $keys += $name
    }
  }
  return $keys
}

$fr = @{}
$ar = @{}
foreach ($file in Get-ChildItem assets\translations\fr -Filter *.json) {
  $module = $file.BaseName
  $json = Get-Content $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
  foreach ($k in Get-Keys $json $module) { $fr[$k] = $true }
  $arFile = "assets\translations\ar\$($file.Name)"
  if (-not (Test-Path $arFile)) {
    Write-Host "Fichier arabe manquant : $arFile" -ForegroundColor Red
    continue
  }
  $jsonAr = Get-Content $arFile -Raw -Encoding UTF8 | ConvertFrom-Json
  foreach ($k in Get-Keys $jsonAr $module) { $ar[$k] = $true }
}

Write-Host "`n== 1. Cles en francais mais pas en arabe ==" -ForegroundColor Yellow
$fr.Keys | Where-Object { -not $ar.ContainsKey($_) } | Sort-Object

Write-Host "`n== 2. Cles en arabe mais pas en francais ==" -ForegroundColor Yellow
$ar.Keys | Where-Object { -not $fr.ContainsKey($_) } | Sort-Object

Write-Host "`n== 3. Cles du code absentes des traductions ==" -ForegroundColor Yellow
Get-ChildItem lib -Recurse -Filter *.dart |
  Select-String -Pattern "'([a-z_]+\.[A-Za-z0-9_.]+)'\.tr\(" -AllMatches |
  ForEach-Object {
    foreach ($m in $_.Matches) {
      $key = $m.Groups[1].Value
      if (-not $fr.ContainsKey($key)) { "$($_.Filename):$($_.LineNumber)  $key" }
    }
  }

Write-Host "`n== 4. Textes ecrits en dur (a verifier) ==" -ForegroundColor Yellow
Get-ChildItem lib -Recurse -Filter *.dart |
  Select-String -Pattern "Text\(\s*'[^'\$]*[A-Za-z]{3,}[^'\$]*'\s*[,)]" |
  ForEach-Object { "$($_.Filename):$($_.LineNumber)  $($_.Line.Trim())" }

Write-Host "`nTermine." -ForegroundColor Green