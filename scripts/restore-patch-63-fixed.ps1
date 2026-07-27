$ErrorActionPreference = "Stop"
Copy-Item -LiteralPath "app/page.tsx.patch63fixed.bak" -Destination "app/page.tsx" -Force
Copy-Item -LiteralPath "app/styles.css.patch63fixed.bak" -Destination "app/styles.css" -Force
Write-Host "Restored pre-Patch-63-fixed files."
