$ErrorActionPreference = "Stop"
if (!(Test-Path -LiteralPath "app/page.tsx.patch63.bak")) { throw "app/page.tsx.patch63.bak not found." }
if (!(Test-Path -LiteralPath "app/styles.css.patch63.bak")) { throw "app/styles.css.patch63.bak not found." }
Copy-Item -LiteralPath "app/page.tsx.patch63.bak" -Destination "app/page.tsx" -Force
Copy-Item -LiteralPath "app/styles.css.patch63.bak" -Destination "app/styles.css" -Force
Write-Host "Patch 63 restored."
