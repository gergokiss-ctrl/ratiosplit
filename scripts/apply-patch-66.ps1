$ErrorActionPreference = "Stop"

$pagePath = "app/page.tsx"
$cssPath = "app/styles.css"
if (!(Test-Path -LiteralPath $pagePath)) { throw "app/page.tsx not found." }
if (!(Test-Path -LiteralPath $cssPath)) { throw "app/styles.css not found." }

$page = Get-Content -LiteralPath $pagePath -Raw -Encoding UTF8
$css = Get-Content -LiteralPath $cssPath -Raw -Encoding UTF8

if ($page -notmatch 'summary-section' -or $page -notmatch 'recent-expenses-head') {
  throw "Patch 65 fixed must be applied before Patch 66."
}

$pageBackup = "$pagePath.patch66.bak"
$cssBackup = "$cssPath.patch66.bak"
if (!(Test-Path -LiteralPath $pageBackup)) { Copy-Item -LiteralPath $pagePath -Destination $pageBackup }
if (!(Test-Path -LiteralPath $cssBackup)) { Copy-Item -LiteralPath $cssPath -Destination $cssBackup }
Write-Host "Created Patch 66 backups."

# 1) Move Month summary from the left column to directly after Recent expenses.
$summaryStart = $page.IndexOf('<div className={`card section-card summary-section')
if ($summaryStart -lt 0) { throw "Could not find Month summary card." }
$ratioStart = $page.IndexOf('<div className="card section-card">', $summaryStart)
if ($ratioStart -lt 0) { throw "Could not find Ratio settings card after Month summary." }
$summaryBlock = $page.Substring($summaryStart, $ratioStart - $summaryStart)
$page = $page.Remove($summaryStart, $ratioStart - $summaryStart)

$recentHead = $page.IndexOf('recent-expenses-head')
if ($recentHead -lt 0) { throw "Could not find Recent expenses card." }
$rightColumnEnd = $page.IndexOf('</div></section>', $recentHead)
if ($rightColumnEnd -lt 0) { throw "Could not find the end of the main layout after Recent expenses." }
$page = $page.Insert($rightColumnEnd, $summaryBlock)

# 2) Remove the Add-expense icon from Recent expenses, leaving only collapse/expand.
$addButtonPattern = '<button type="button" className="icon-action" onClick={openNewExpense} disabled={isLocked} aria-label="Add expense" title="Add expense">+</button>'
if (!$page.Contains($addButtonPattern)) { throw "Could not find the Recent expenses Add button." }
$page = $page.Replace($addButtonPattern, '')

# 3) Add a dedicated floating Add expense button before the first drawer/modal block.
if ($page -notmatch 'floating-add-expense') {
  $drawerMarker = '{showAllExpenses&&'
  $drawerIndex = $page.IndexOf($drawerMarker)
  if ($drawerIndex -lt 0) { throw "Could not find the first drawer marker for FAB insertion." }
  $fab = '<button type="button" className="floating-add-expense" onClick={openNewExpense} disabled={isLocked} aria-label="Add expense" title="Add expense">+</button>'
  $page = $page.Insert($drawerIndex, $fab)
}

$cssMarker = "/* Patch 66 - Month summary order and floating add action */"
if ($css -notmatch [regex]::Escape($cssMarker)) {
$css += @'

/* Patch 66 - Month summary order and floating add action */
/* Match vertical and horizontal dashboard rhythm. */
.main-layout,.left-column,.right-column,.dashboard-stack{gap:10px!important}
.dashboard-stack{display:grid;margin-top:8px}

/* Floating primary action, aligned with the right-side menu axis. */
.floating-add-expense{position:fixed;right:max(18px,calc((100vw - 1440px)/2 + 18px));bottom:calc(18px + env(safe-area-inset-bottom,0px));z-index:45;width:52px;height:52px;border:0;border-radius:50%;background:var(--blue-700);color:#fff;font-size:30px;font-weight:700;line-height:1;box-shadow:0 12px 30px rgba(0,83,155,.34);cursor:pointer;display:flex;align-items:center;justify-content:center}
.floating-add-expense:hover{background:var(--blue-600)}
.floating-add-expense:disabled{opacity:.45;cursor:not-allowed}

/* Reliable equal mobile actions. */
@media(max-width:720px){
  .month-controls{grid-template-columns:38px minmax(0,1fr) 38px 40px!important;grid-template-rows:40px 40px!important;column-gap:6px!important;row-gap:6px!important}
  .month-controls .review-btn,.month-controls .lock-btn{box-sizing:border-box!important;min-width:0!important;max-width:none!important;width:auto!important;margin:0!important;padding:0 6px!important;font-size:14px!important;line-height:1!important;overflow:hidden!important;text-overflow:ellipsis!important;white-space:nowrap!important}
  .month-controls .review-btn{grid-column:1/3!important;grid-row:2!important}
  .month-controls .lock-btn{grid-column:3/5!important;grid-row:2!important}

  /* Center month/date values vertically in WebKit controls. */
  .month-controls input[type="month"]{height:40px!important;min-height:40px!important;padding:0 7px!important;line-height:40px!important}
  .month-controls input[type="month"]::-webkit-date-and-time-value{height:40px!important;min-height:40px!important;display:flex!important;align-items:center!important;justify-content:center!important;line-height:40px!important;margin:0!important;padding:0!important}
  .expense-form input[type="date"]{height:40px!important;min-height:40px!important;padding-top:0!important;padding-bottom:0!important;line-height:40px!important}
  .expense-form input[type="date"]::-webkit-date-and-time-value{height:40px!important;display:flex!important;align-items:center!important;line-height:40px!important}

  /* Equal gap between dashboard cards and page sides. */
  .main-layout,.left-column,.right-column,.dashboard-stack{gap:10px!important}
  .main-layout{margin-top:10px!important}
  .floating-add-expense{right:14px;bottom:calc(14px + env(safe-area-inset-bottom,0px));width:50px;height:50px;font-size:28px}
}

/* Compact secondary pages and remove the large gap before first content. */
.shell:has(> .header .h-title){padding-top:calc(8px + env(safe-area-inset-top,0px))!important}
.shell:has(> .header .h-title)>.header{min-height:0!important;height:auto!important;padding:4px 0 6px!important;margin:0!important;display:flex!important;align-items:center!important;justify-content:space-between!important;gap:10px!important}
.shell:has(> .header .h-title)>.header+.card,
.shell:has(> .header .h-title)>.header+section,
.shell:has(> .header .h-title)>.header+.dashboard-stack{margin-top:8px!important}
.shell:has(> .header .h-title) .btn{min-height:40px!important;height:40px!important;padding:6px 11px!important}

@media(max-width:720px){
  .shell:has(> .header .h-title)>.header{display:grid!important;grid-template-columns:minmax(0,1fr) auto!important;align-items:center!important;padding:2px 0 5px!important}
  .shell:has(> .header .h-title)>.header .h-title{font-size:25px!important;line-height:1.05!important}
  .shell:has(> .header .h-title)>.header .action-row{gap:6px!important}
  .shell:has(> .header .h-title)>.header .btn{height:38px!important;min-height:38px!important;padding:5px 9px!important;font-size:14px!important}
  .shell:has(> .header .h-title)>.header+.card,
  .shell:has(> .header .h-title)>.header+section,
  .shell:has(> .header .h-title)>.header+.dashboard-stack{margin-top:6px!important}
}
'@
}

$checks = @('floating-add-expense','summary-section','recent-expenses-head')
foreach ($check in $checks) { if ($page -notmatch [regex]::Escape($check)) { throw "Post-check failed: $check" } }
if ($page.Contains($addButtonPattern)) { throw "Post-check failed: old Recent expenses Add button still exists." }

Set-Content -LiteralPath $pagePath -Value $page -Encoding UTF8
Set-Content -LiteralPath $cssPath -Value $css -Encoding UTF8
Write-Host "Patch 66 applied successfully."
