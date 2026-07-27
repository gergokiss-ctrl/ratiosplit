$ErrorActionPreference = "Stop"

$pagePath = "app/page.tsx"
$cssPath = "app/styles.css"
if (!(Test-Path -LiteralPath $pagePath)) { throw "app/page.tsx not found." }
if (!(Test-Path -LiteralPath $cssPath)) { throw "app/styles.css not found." }

$page = Get-Content -LiteralPath $pagePath -Raw -Encoding UTF8
$css = Get-Content -LiteralPath $cssPath -Raw -Encoding UTF8

if ($page -notmatch 'menu-trigger' -or $page -notmatch 'showExpenseAdvanced') {
  throw "Patch 63 fixed must be applied before Patch 64."
}

$pageBackup = "$pagePath.patch64.bak"
$cssBackup = "$cssPath.patch64.bak"
if (!(Test-Path -LiteralPath $pageBackup)) { Copy-Item -LiteralPath $pagePath -Destination $pageBackup }
if (!(Test-Path -LiteralPath $cssBackup)) { Copy-Item -LiteralPath $cssPath -Destination $cssBackup }

# Remove the visible Month label and status badges from the compact header.
$monthLabelPattern = '<label>Month <span className=\{`badge \$\{isLocked\?''locked'':''open''\}`\}>\{isLocked\?''Locked'':''Open''\}</span> <span className=\{`badge \$\{isSettled\?''settled'':''unsettled''\}`\}>\{isSettled\?''Settled'':''Not settled''\}</span></label>'
$page = [regex]::Replace($page, $monthLabelPattern, '<label className="sr-only">Month</label>', 1)

# Fallback for the exact double-quoted source shape.
$exactLabel = '<label>Month <span className={`badge ${isLocked?''locked'':''open''}`}>{isLocked?''Locked'':''Open''}</span> <span className={`badge ${isSettled?''settled'':''unsettled''}`}>{isSettled?''Settled'':''Not settled''}</span></label>'
$page = $page.Replace($exactLabel, '<label className="sr-only">Month</label>')

# Group Review and Lock month into a true equal-width mobile action row.
$reviewButton = '<button className="btn secondary review-btn" onClick={()=>setShowReview(true)}>Review</button>'
$lockButton = '<button className={`btn lock-btn ${isLocked?''secondary'':''}` } onClick={()=>setLockStatus(isLocked?''OPEN'':''LOCKED'')}>{isLocked?''Unlock month'':''Lock month''}</button>'
# Actual source has no whitespace before the closing brace in className.
$actualLockButton = '<button className={`btn lock-btn ${isLocked?''secondary'':''}`} onClick={()=>setLockStatus(isLocked?''OPEN'':''LOCKED'')}>{isLocked?''Unlock month'':''Lock month''}</button>'
$menuButtonPattern = '(<button className="btn secondary settings-btn menu-trigger"[\s\S]*?</button>)'

if ($page.Contains($reviewButton) -and $page.Contains($actualLockButton)) {
  $page = $page.Replace($reviewButton, '')
  $page = $page.Replace($actualLockButton, '<div className="month-action-row">' + $reviewButton + $actualLockButton + '</div>')
} elseif ($page -notmatch 'month-action-row') {
  throw "Could not find Review/Lock button source blocks."
}

# Sanity: menu button must remain outside the action row.
if ($page -notmatch $menuButtonPattern) { throw "Menu trigger disappeared during transformation." }

$cssMarker = "/* Patch 64 - mobile UI polish follow-up */"
if ($css -notmatch [regex]::Escape($cssMarker)) {
$css += @'

/* Patch 64 - mobile UI polish follow-up */
.sr-only{position:absolute!important;width:1px!important;height:1px!important;padding:0!important;margin:-1px!important;overflow:hidden!important;clip:rect(0,0,0,0)!important;white-space:nowrap!important;border:0!important}
.month-controls input[type="month"]{text-align:center!important;text-align-last:center!important;padding-left:8px!important;padding-right:8px!important}
.month-action-row{display:grid;grid-template-columns:1fr 1fr;gap:7px;grid-column:auto}
.month-action-row .btn{width:100%!important;white-space:nowrap!important}

/* Date fields must never use the iOS intrinsic width beyond the drawer. */
.expense-form,.expense-form .field,.expense-form input,.expense-form select{min-width:0!important;max-width:100%!important;width:100%!important}
.expense-form input[type="date"]{-webkit-appearance:none;appearance:none;display:block!important;box-sizing:border-box!important;overflow:hidden!important}

/* Softer and narrower navigation panel. */
.app-menu{width:min(320px,calc(100vw - 32px))!important;border-left-color:rgba(207,214,223,.65)!important;border-radius:14px!important;box-shadow:-14px 18px 55px rgba(0,0,0,.24)!important}

@media(max-width:720px){
 .month-controls{grid-template-columns:38px minmax(0,1fr) 38px 40px!important;grid-template-rows:40px 40px!important}
 .month-controls .month-nav-btn:first-child{grid-column:1!important;grid-row:1!important}
 .month-controls .field{grid-column:2!important;grid-row:1!important;align-self:stretch!important}
 .month-controls .month-nav-btn:nth-of-type(2){grid-column:3!important;grid-row:1!important}
 .month-controls .settings-btn{grid-column:4!important;grid-row:1!important}
 .month-action-row{grid-column:1/5!important;grid-row:2!important;grid-template-columns:1fr 1fr!important;gap:7px!important}
 .month-action-row .review-btn,.month-action-row .lock-btn{grid-column:auto!important;grid-row:auto!important;width:100%!important;white-space:nowrap!important;font-size:15px!important;padding-inline:8px!important}
 .app-menu{top:calc(8px + env(safe-area-inset-top,0px))!important;right:8px!important;bottom:8px!important;width:min(76vw,310px)!important;max-height:none!important;border-radius:16px!important;border:1px solid rgba(207,214,223,.7)!important;padding:12px calc(12px + env(safe-area-inset-right,0px)) calc(14px + env(safe-area-inset-bottom,0px)) 12px!important}
 .app-menu-list a,.app-menu-list button{min-height:38px!important;padding:8px 10px!important;font-size:15px!important}
 .app-menu-head h2{font-size:20px!important}
}
'@
}

# Clean visible branding/marketing on every secondary page while preserving page titles.
$secondaryPages = Get-ChildItem -LiteralPath "app" -Recurse -Filter "page.tsx" | Where-Object { $_.FullName -ne (Resolve-Path -LiteralPath $pagePath).Path }
foreach ($file in $secondaryPages) {
  $content = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
  $original = $content
  $content = $content.Replace('<div className="logo-mark" />', '')
  $content = $content.Replace('<div className="logo-mark"/>', '')
  $content = [regex]::Replace($content, '<p className="h-sub">[\s\S]*?</p>', '')
  $content = $content.Replace('Back to RatioSplit', 'Back')
  $content = $content.Replace('RatioSplit maintenance instructions for Unraid', '')
  if ($content -ne $original) {
    $backup = "$($file.FullName).patch64.bak"
    if (!(Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $file.FullName -Destination $backup }
    Set-Content -LiteralPath $file.FullName -Value $content -Encoding UTF8
  }
}

# Verify all requested transformations before writing main files.
if ($page -notmatch 'month-action-row') { throw "Post-check failed: equal-width month action row missing." }
if ($page -notmatch 'sr-only">Month') { throw "Post-check failed: visible Month label was not removed." }
if ($css -notmatch 'Patch 64 - mobile UI polish follow-up') { throw "Post-check failed: Patch 64 CSS missing." }

Set-Content -LiteralPath $pagePath -Value $page -Encoding UTF8
Set-Content -LiteralPath $cssPath -Value $css -Encoding UTF8
Write-Host "Patch 64 applied successfully."
Write-Host "Secondary page branding and Back labels were cleaned where found."
