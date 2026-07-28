$ErrorActionPreference = "Stop"

$pagePath = "app/page.tsx"
$cssPath = "app/styles.css"
if (!(Test-Path -LiteralPath $pagePath)) { throw "app/page.tsx not found." }
if (!(Test-Path -LiteralPath $cssPath)) { throw "app/styles.css not found." }
if (!(Test-Path -LiteralPath "app/backup/page.tsx")) { throw "app/backup/page.tsx from Patch 65 was not copied." }

$page = Get-Content -LiteralPath $pagePath -Raw -Encoding UTF8
$css = Get-Content -LiteralPath $cssPath -Raw -Encoding UTF8

if ($page -notmatch 'menu-trigger' -or $page -notmatch 'showExpenseAdvanced') {
  throw "Patch 63 fixed must be present before Patch 65."
}

$pageBackup = "$pagePath.patch65.bak"
$cssBackup = "$cssPath.patch65.bak"
if (!(Test-Path -LiteralPath $pageBackup)) { Copy-Item -LiteralPath $pagePath -Destination $pageBackup }
if (!(Test-Path -LiteralPath $cssBackup)) { Copy-Item -LiteralPath $cssPath -Destination $cssBackup }
Write-Host "Created Patch 65 backups."

# 1) Add persisted Month summary state to the existing compact state declaration.
if ($page -notmatch 'summaryOpen') {
  $page = $page.Replace(
    '[ratioOpen,setRatioOpen]=useState(false)',
    '[ratioOpen,setRatioOpen]=useState(false),[summaryOpen,setSummaryOpen]=useState(true)'
  )
  $page = $page.Replace(
    'setRatioOpen(Boolean(s.ratioOpen));',
    'setRatioOpen(Boolean(s.ratioOpen));setSummaryOpen(s.summaryOpen!==false);'
  )
  $page = $page.Replace(
    'JSON.stringify({incomesOpen,expensesOpen,ratioOpen})',
    'JSON.stringify({incomesOpen,expensesOpen,ratioOpen,summaryOpen})'
  )
  $page = $page.Replace(
    '[incomesOpen,expensesOpen,ratioOpen])',
    '[incomesOpen,expensesOpen,ratioOpen,summaryOpen])'
  )
}

# 2) Desktop order: Review, Lock month, hamburger menu.
$menuStart = $page.IndexOf('<button className="btn secondary settings-btn menu-trigger"')
if ($menuStart -lt 0) { throw "Could not find menu trigger." }
$menuEnd = $page.IndexOf('</button>', $menuStart)
if ($menuEnd -lt 0) { throw "Could not find menu trigger end." }
$menuEnd += '</button>'.Length
$menuBlock = $page.Substring($menuStart, $menuEnd - $menuStart)
$page = $page.Remove($menuStart, $menuEnd - $menuStart)
$lockStart = $page.IndexOf('<button className={`btn lock-btn')
if ($lockStart -lt 0) { throw "Could not find Lock month button." }
$lockEnd = $page.IndexOf('</button>', $lockStart)
if ($lockEnd -lt 0) { throw "Could not find Lock month button end." }
$lockEnd += '</button>'.Length
$page = $page.Insert($lockEnd, $menuBlock)

# 3) Remove the old standalone hero Month summary block.
# Locate it structurally instead of matching the full template-literal expression.
$heroToken = $page.IndexOf('card hero')
if ($heroToken -lt 0) { throw "Could not find the Month summary hero token." }
$heroStart = $page.LastIndexOf('<section', $heroToken)
if ($heroStart -lt 0) { throw "Could not find the opening section of Month summary." }
$layoutToken = $page.IndexOf('main-layout', $heroToken)
if ($layoutToken -lt 0) { throw "Could not find main-layout after Month summary." }
$layoutStart = $page.LastIndexOf('<section', $layoutToken)
if ($layoutStart -lt $heroStart) { throw "Could not determine Month summary / main-layout boundaries." }
$page = $page.Remove($heroStart, $layoutStart - $heroStart)

# 4) Insert a collapsible Month summary directly after Monthly incomes.
$incomeMarker = '{incomeSections}</div>}</div><div className="card section-card">'
if (!$page.Contains($incomeMarker)) { throw "Could not find Monthly incomes / Ratio settings boundary." }
$summaryCard = @'
{incomeSections}</div>}</div><div className={`card section-card summary-section ${isSettled?"settled":""}`}><button className="section-head" onClick={()=>setSummaryOpen(!summaryOpen)}><div><div className="section-title">Month summary</div><div className="section-summary">{isSettled?"Settled":"Not settled"} - {resultText}</div></div><span className="chevron">{summaryOpen?"-":"+"}</span></button>{summaryOpen&&<div className="section-body"><div className="hero-subgrid"><div className="hero-stat"><div className="hero-stat-label">Expenses</div><div className="hero-stat-value">{huf(totals.total)}</div></div><div className="hero-stat"><div className="hero-stat-label">Income</div><div className="hero-stat-value">{huf(incomeData?.summary.total??0)}</div></div><div className="hero-stat"><div className="hero-stat-label">Ratio</div><div className="hero-stat-value">{pctFromBps(effectiveRatio?.person1RatioBps)} / {pctFromBps(effectiveRatio?.person2RatioBps)}</div></div></div><div className="muted summary-settled-note">{isSettled?`Settled: ${formatDateTime(monthInfo.settledAt)}`:"Settlement details are in Review."}</div></div>}</div><div className="card section-card">
'@
$page = $page.Replace($incomeMarker, $summaryCard.Trim())

# 5) Turn the Recent expenses header into a non-nested header with a dedicated Add button.
$recentTitle = '<div className="section-title">Recent expenses</div>'
$titleIndex = $page.IndexOf($recentTitle)
if ($titleIndex -lt 0) { throw "Could not find Recent expenses title." }
$headStart = $page.LastIndexOf('<button className="section-head"', $titleIndex)
$headEnd = $page.IndexOf('</button>', $titleIndex)
if ($headStart -lt 0 -or $headEnd -lt 0) { throw "Could not find Recent expenses header boundaries." }
$headEnd += '</button>'.Length
$newRecentHead = @'
<div className="section-head recent-expenses-head"><button type="button" className="section-head-main" onClick={()=>setExpensesOpen(!expensesOpen)}><div><div className="section-title">Recent expenses</div><div className="section-summary">{expenses.length} items - {huf(totals.total)}</div></div></button><div className="section-head-actions"><button type="button" className="icon-action" onClick={openNewExpense} disabled={isLocked} aria-label="Add expense" title="Add expense">+</button><button type="button" className="icon-action" onClick={()=>setExpensesOpen(!expensesOpen)} aria-label={expensesOpen?"Collapse recent expenses":"Expand recent expenses"}>{expensesOpen?"-":"+"}</button></div></div>
'@
$page = $page.Remove($headStart, $headEnd - $headStart).Insert($headStart, $newRecentHead.Trim())

$cssMarker = "/* Patch 65 - dashboard hierarchy and secondary page rhythm */"
if ($css -notmatch [regex]::Escape($cssMarker)) {
$css += @'

/* Patch 65 - dashboard hierarchy and secondary page rhythm */
.month-controls{width:100%!important;max-width:none!important;margin:0!important;grid-template-columns:38px minmax(220px,1fr) 38px auto auto 40px!important}
.month-controls input[type="month"]{display:flex!important;align-items:center!important;justify-content:center!important;line-height:40px!important;padding-top:0!important;padding-bottom:0!important}
.month-controls input[type="month"]::-webkit-date-and-time-value{display:flex!important;align-items:center!important;justify-content:center!important;height:38px!important;line-height:38px!important}

.main-layout{margin-top:10px!important}
.summary-section{border-top:5px solid var(--orange)!important}
.summary-section.settled{border-top-color:var(--green)!important}
.summary-settled-note{margin-top:9px}

.section-head-main{display:block;flex:1;min-width:0;border:0;background:transparent;padding:0;text-align:left;color:inherit;cursor:pointer}
.section-head-actions{display:flex;align-items:center;gap:6px;flex:0 0 auto}
.icon-action{width:34px;height:34px;min-width:34px;border:0;border-radius:7px;background:transparent;color:var(--blue-700);font-size:22px;font-weight:900;cursor:pointer;display:inline-flex;align-items:center;justify-content:center}
.icon-action:hover{background:#eef6ff}
.icon-action:disabled{opacity:.45;cursor:not-allowed}

/* Secondary pages: compact headers, gaps and button rhythm. */
.header:has(.h-title){min-height:58px!important;padding:4px 0 7px!important;display:flex!important;align-items:center!important;justify-content:space-between!important;gap:10px!important}
.header:has(.h-title) .h-title{font-size:clamp(25px,4vw,31px)!important}
.header:has(.h-title) .action-row .btn{height:40px!important;min-height:40px!important;padding:7px 11px!important}
.header + .card,.header + section.card{margin-top:8px!important}

@media(max-width:720px){
 body{background:linear-gradient(180deg,var(--navy-900) 0,var(--navy-900) 126px,var(--surface) 126px,var(--surface) 100%)!important}
 .header{min-height:116px!important}
 .month-controls{grid-template-columns:38px minmax(0,1fr) 38px 40px!important;grid-template-rows:40px 40px!important}
 .month-controls .settings-btn{grid-column:4!important;grid-row:1!important}
 .month-controls .review-btn{grid-column:1/3!important;grid-row:2!important;width:100%!important}
 .month-controls .lock-btn{grid-column:3/5!important;grid-row:2!important;width:100%!important}
 .main-layout{margin-top:8px!important}
 .right-column{order:-1!important}
 .left-column{order:0!important}
 .section-card{margin:0!important}
 .section-head{padding:13px!important}
 .section-body{padding:11px 13px 13px!important}
 .header:has(.h-title){min-height:0!important;padding:4px 0 6px!important;align-items:center!important}
 .header:has(.h-title) .action-row{gap:6px!important}
 .header:has(.h-title) .action-row .btn{height:38px!important;min-height:38px!important;padding:6px 10px!important;font-size:14px!important}
 .header + .card,.header + section.card{margin-top:6px!important}
 .card{padding:13px!important}
 .card .card{padding:11px!important}
}
'@
}

$checks = @('summaryOpen','summary-section','recent-expenses-head','icon-action','menu-trigger')
foreach ($check in $checks) { if ($page -notmatch [regex]::Escape($check)) { throw "Post-check failed: $check" } }
Set-Content -LiteralPath $pagePath -Value $page -Encoding UTF8
Set-Content -LiteralPath $cssPath -Value $css -Encoding UTF8
Write-Host "Patch 65 fixed applied successfully."
