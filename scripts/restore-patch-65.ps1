$ErrorActionPreference = "Stop"
Copy-Item -LiteralPath "app/page.tsx.patch65.bak" -Destination "app/page.tsx" -Force
Copy-Item -LiteralPath "app/styles.css.patch65.bak" -Destination "app/styles.css" -Force
Write-Host "Main Patch 65 files restored. The backup dashboard page must be restored from Git if needed."
