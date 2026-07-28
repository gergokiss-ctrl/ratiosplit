$ErrorActionPreference = "Stop"
Copy-Item -LiteralPath "app/page.tsx.patch66.bak" -Destination "app/page.tsx" -Force
Copy-Item -LiteralPath "app/styles.css.patch66.bak" -Destination "app/styles.css" -Force
Write-Host "Patch 66 restored."
