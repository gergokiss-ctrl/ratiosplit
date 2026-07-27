$ErrorActionPreference = "Stop"

$pagePath = "app/page.tsx"
$cssPath = "app/styles.css"
if (!(Test-Path -LiteralPath $pagePath)) { throw "app/page.tsx not found." }
if (!(Test-Path -LiteralPath $cssPath)) { throw "app/styles.css not found." }

$page = Get-Content -LiteralPath $pagePath -Raw -Encoding UTF8
$css = Get-Content -LiteralPath $cssPath -Raw -Encoding UTF8

if ($page -notmatch 'menu-trigger' -or $page -notmatch 'showExpenseAdvanced') {
  throw "Patch 63 fixed must be applied before Patch 64 fixed."
}

$pageBackup = "$pagePath.patch64fixed.bak"
$cssBackup = "$cssPath.patch64fixed.bak"
if (!(Test-Path -LiteralPath $pageBackup)) { Copy-Item -LiteralPath $pagePath -Destination $pageBackup }
if (!(Test-Path -LiteralPath $cssBackup)) { Copy-Item -LiteralPath $cssPath -Destination $cssBackup }
Write-Host "Created Patch 64 fixed backups."

# Remove the visible Month label and duplicate status badges by replacing everything
# between the month field's label tags. This is robust against quote/style differences.
$monthControlsStart = $page.IndexOf('<div className="month-controls">')
if ($monthControlsStart -lt 0) { throw "Could not find month-controls." }
$monthInputIndex = $page.IndexOf('<input type="month"', $monthControlsStart)
if ($monthInputIndex -lt 0) { throw "Could not find month input." }
$labelStart = $page.LastIndexOf('<label>', $monthInputIndex)
$labelEnd = $page.IndexOf('</label>', $labelStart)
if ($labelStart -lt $monthControlsStart -or $labelEnd -lt 0) { throw "Could not find month label block." }
$page = $page.Remove($labelStart, ($labelEnd + '</label>'.Length) - $labelStart).Insert($labelStart, '<label className="sr-only">Month</label>')

$cssMarker = "/* Patch 64 fixed - mobile UI polish follow-up */"
if ($css -notmatch [regex]::Escape($cssMarker)) {
$css += @'

/* Patch 64 fixed - mobile UI polish follow-up */
.sr-only{position:absolute!important;width:1px!important;height:1px!important;padding:0!important;margin:-1px!important;overflow:hidden!important;clip:rect(0,0,0,0)!important;white-space:nowrap!important;border:0!important}

/* Center the browser-rendered month value. */
.month-controls input[type="month"]{text-align:center!important;text-align-last:center!important;padding-left:8px!important;padding-right:8px!important}
.month-controls input[type="month"]::-webkit-date-and-time-value{text-align:center!important}

/* iOS date controls must stay inside the expense drawer. */
.expense-form,.expense-form .field,.expense-form input,.expense-form select{min-width:0!important;max-width:100%!important;width:100%!important}
.expense-form input[type="date"]{-webkit-appearance:none;appearance:none;display:block!important;box-sizing:border-box!important;overflow:hidden!important}

/* Softer and narrower menu. */
.app-menu{width:min(310px,calc(100vw - 36px))!important;border:1px solid rgba(207,214,223,.68)!important;border-radius:16px!important;box-shadow:-12px 16px 48px rgba(0,0,0,.22)!important}

@media(max-width:720px){
  /* Equal, balanced Review / Lock row. No JSX wrapping required. */
  .month-controls{grid-template-columns:38px minmax(0,1fr) 38px 40px!important;grid-template-rows:40px 40px!important}
  .month-controls .review-btn{grid-column:1/3!important;grid-row:2!important;width:100%!important;min-width:0!important;white-space:nowrap!important;font-size:15px!important;padding-inline:8px!important}
  .month-controls .lock-btn{grid-column:3/5!important;grid-row:2!important;width:100%!important;min-width:0!important;white-space:nowrap!important;font-size:15px!important;padding-inline:8px!important}
  .month-controls .field label.sr-only{display:block!important}
  .app-menu{top:calc(8px + env(safe-area-inset-top,0px))!important;right:8px!important;bottom:8px!important;width:min(74vw,300px)!important;max-height:none!important;padding:12px calc(12px + env(safe-area-inset-right,0px)) calc(14px + env(safe-area-inset-bottom,0px)) 12px!important}
  .app-menu-list a,.app-menu-list button{min-height:38px!important;padding:8px 10px!important;font-size:15px!important}
  .app-menu-head h2{font-size:20px!important}
}
'@
}

# Clean visible icon, marketing subtitle, and branded Back label on all secondary pages.
$mainResolved = (Resolve-Path -LiteralPath $pagePath).Path
$secondaryPages = Get-ChildItem -LiteralPath "app" -Recurse -Filter "page.tsx" | Where-Object { $_.FullName -ne $mainResolved }
$secondaryChanged = 0
foreach ($file in $secondaryPages) {
  $content = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
  $original = $content
  $content = $content.Replace('<div className="logo-mark" />', '')
  $content = $content.Replace('<div className="logo-mark"/>', '')
  $content = [regex]::Replace($content, '<p className="h-sub">[\s\S]*?</p>', '')
  $content = $content.Replace('Back to RatioSplit', 'Back')
  if ($content -ne $original) {
    $backup = "$($file.FullName).patch64fixed.bak"
    if (!(Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $file.FullName -Destination $backup }
    Set-Content -LiteralPath $file.FullName -Value $content -Encoding UTF8
    $secondaryChanged++
  }
}

if ($page -notmatch 'sr-only">Month') { throw "Post-check failed: month label cleanup missing." }
if ($css -notmatch 'Patch 64 fixed - mobile UI polish follow-up') { throw "Post-check failed: CSS missing." }

Set-Content -LiteralPath $pagePath -Value $page -Encoding UTF8
Set-Content -LiteralPath $cssPath -Value $css -Encoding UTF8
Write-Host "Patch 64 fixed applied successfully."
Write-Host "Secondary pages cleaned: $secondaryChanged"
