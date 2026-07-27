$ErrorActionPreference = "Stop"
Copy-Item -LiteralPath "app/page.tsx.patch64.bak" -Destination "app/page.tsx" -Force
Copy-Item -LiteralPath "app/styles.css.patch64.bak" -Destination "app/styles.css" -Force
Get-ChildItem -LiteralPath "app" -Recurse -Filter "*.patch64.bak" | ForEach-Object {
  $target = $_.FullName.Substring(0, $_.FullName.Length - ".patch64.bak".Length)
  Copy-Item -LiteralPath $_.FullName -Destination $target -Force
}
Write-Host "Patch 64 restored."
