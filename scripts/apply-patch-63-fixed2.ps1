$ErrorActionPreference = "Stop"

$pagePath = "app/page.tsx"
$cssPath = "app/styles.css"
if (!(Test-Path -LiteralPath $pagePath)) { throw "app/page.tsx not found." }
if (!(Test-Path -LiteralPath $cssPath)) { throw "app/styles.css not found." }

$page = Get-Content -LiteralPath $pagePath -Raw -Encoding UTF8
$css = Get-Content -LiteralPath $cssPath -Raw -Encoding UTF8

# Refuse a half-compatible source instead of applying a partial patch.
$required = @(
  'const expenseForm=<form className="form" onSubmit={saveExpense}>',
  '<div className="logo"><div className="logo-mark"/><div><h1 className="h-title">RatioSplit</h1><p className="h-sub">Monthly income-based shared expense tracker</p></div></div>',
  '<button className="btn secondary settings-btn" onClick={openSettings}>Settings</button>',
  '{showSettings&&',
  '{showReview&&'
)
foreach ($needle in $required) {
  if (!$page.Contains($needle)) { throw "Required source marker not found: $needle" }
}

$pageBackup = "$pagePath.patch63fixed.bak"
$cssBackup = "$cssPath.patch63fixed.bak"
if (!(Test-Path -LiteralPath $pageBackup)) { Copy-Item -LiteralPath $pagePath -Destination $pageBackup }
if (!(Test-Path -LiteralPath $cssBackup)) { Copy-Item -LiteralPath $cssPath -Destination $cssBackup }
Write-Host "Created pre-patch backups."

# Add state for the real Advanced options disclosure.
if ($page -notmatch 'showExpenseAdvanced') {
  $page = $page.Replace(
    '[showSettings,setShowSettings]=useState(false)',
    '[showSettings,setShowSettings]=useState(false),[showExpenseAdvanced,setShowExpenseAdvanced]=useState(false)'
  )
}

# New/edit expense always starts with Advanced options collapsed.
$page = $page.Replace(
  'setEditingExpense(null);setForm({...emptyForm,date:dateForMonth(month),paidByPersonId:p1?.id||""});setShowExpenseForm(true)',
  'setEditingExpense(null);setForm({...emptyForm,date:dateForMonth(month),paidByPersonId:p1?.id||""});setShowExpenseAdvanced(false);setShowExpenseForm(true)'
)
$page = $page.Replace(
  'setShowAllExpenses(false);setShowExpenseForm(true)} function openEditIncome',
  'setShowAllExpenses(false);setShowExpenseAdvanced(false);setShowExpenseForm(true)} function openEditIncome'
)

# Replace the complete expense form, not individual fields or CSS order hacks.
$expenseStart = $page.IndexOf('const expenseForm=')
if ($expenseStart -lt 0) { throw "Could not find const expenseForm." }
$expenseClose = $page.IndexOf('</form>;', $expenseStart)
if ($expenseClose -lt 0) { throw "Could not find the closing </form>; of expenseForm." }
$expenseEnd = $expenseClose + '</form>;'.Length
$newExpenseForm = @'
const expenseForm=<form className="form expense-form" onSubmit={saveExpense}><div className="field"><label>Date</label><input disabled={isLocked} type="date" value={form.date} onChange={e=>setForm({...form,date:e.target.value})}/></div><div className="field"><label>Description</label><input disabled={isLocked} value={form.description} onChange={e=>setForm({...form,description:e.target.value})}/></div><div className="field"><label>Amount</label><input disabled={isLocked} value={form.amount} onChange={e=>setForm({...form,amount:e.target.value})} inputMode="decimal"/></div><div className="field"><label>Category</label><select disabled={isLocked} value={form.categoryId} onChange={e=>setForm({...form,categoryId:e.target.value})}><option value="">None</option>{categories.map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select></div><div className="field"><label>Paid by</label><select disabled={isLocked} value={form.paidByPersonId} onChange={e=>setForm({...form,paidByPersonId:e.target.value})}>{people.map(p=><option key={p.id} value={p.id}>{p.name}</option>)}</select></div><button type="button" className="btn secondary full advanced-toggle" aria-expanded={showExpenseAdvanced} onClick={()=>setShowExpenseAdvanced(!showExpenseAdvanced)}>{showExpenseAdvanced?"Hide advanced options":"Advanced options"}</button>{showExpenseAdvanced&&<div className="advanced-panel"><div className="field"><label>Currency</label><select disabled={isLocked} value={form.currency} onChange={e=>setForm({...form,currency:e.target.value,exchangeRate:e.target.value==="HUF"?"1":form.exchangeRate})}>{["HUF","EUR"].map(c=><option key={c} value={c}>{c}</option>)}</select></div><div className="field"><label>Exchange rate to HUF</label><input disabled={isLocked||form.currency==="HUF"} value={form.exchangeRate} onChange={e=>setForm({...form,exchangeRate:e.target.value})} inputMode="decimal"/></div><div className="field"><label>Split type</label><select disabled={isLocked} value={form.splitType} onChange={e=>setForm({...form,splitType:e.target.value})}>{Object.entries(splitLabels).map(([k,v])=><option key={k} value={k}>{v}</option>)}</select></div>{form.splitType==="CUSTOM_PERCENT"&&<div className="field"><label>{p1?.name??"Person 1"} custom percentage</label><input disabled={isLocked} value={form.customPerson1Percent} onChange={e=>setForm({...form,customPerson1Percent:e.target.value})} inputMode="decimal"/></div>}</div>}<div className="edit-actions"><button className="btn full" disabled={loading||isLocked}>{loading?"Saving...":editingExpense?"Save changes":"Save expense"}</button>{editingExpense&&<button type="button" className="btn danger full" disabled={isLocked} onClick={()=>deleteExpense(editingExpense.id)}>Delete expense</button>}</div></form>;
'@
$page = $page.Remove($expenseStart, $expenseEnd - $expenseStart).Insert($expenseStart, $newExpenseForm.Trim() + " ")

# Remove the complete visible branding block.
$page = $page.Replace(
  '<div className="logo"><div className="logo-mark"/><div><h1 className="h-title">RatioSplit</h1><p className="h-sub">Monthly income-based shared expense tracker</p></div></div>',
  ''
)

# Replace Settings text with an ASCII-only CSS-drawn hamburger icon.
$newMenuButton = '<button className="btn secondary settings-btn menu-trigger" onClick={openSettings} aria-label="Open menu" title="Menu"><span className="menu-icon" aria-hidden="true"><span/><span/><span/></span></button>'
$page = $page.Replace('<button className="btn secondary settings-btn" onClick={openSettings}>Settings</button>', $newMenuButton)

# Replace the full Settings drawer with a dedicated compact navigation menu.
$settingsStart = $page.IndexOf('{showSettings&&')
$settingsEnd = $page.IndexOf('{showReview&&', $settingsStart)
if ($settingsEnd -lt 0) { throw "Could not find Review block after Settings block." }
$newMenu = @'
{showSettings&&<div className="menu-backdrop" onClick={()=>setShowSettings(false)}><aside className="app-menu" onClick={e=>e.stopPropagation()}><div className="app-menu-head"><h2>Menu</h2><button className="btn secondary small" onClick={()=>setShowSettings(false)}>Close</button></div><nav className="app-menu-list"><a href="/months">Monthly overview</a><button type="button" onClick={()=>{setShowSettings(false);setShowAllExpenses(true)}}>All expenses</button><a href="/categories">Manage categories</a><div className="app-menu-separator"/><a href={`/api/export/${month}`}>Export current month CSV</a><a href="/api/backup/db">Download DB backup</a><a href="/api/backup/json">Download JSON export</a><a href="/backup">Backup dashboard</a><div className="app-menu-separator"/><a href="/restore">Restore instructions</a></nav><div className="app-menu-status"><span>Database</span><strong>{backupHealth?.database?.exists?"Available":"Unknown"}</strong></div></aside></div>}
'@
$page = $page.Remove($settingsStart, $settingsEnd - $settingsStart).Insert($settingsStart, $newMenu.Trim())

# Remove the personal-app marketing/security paragraph from any remaining main-page content.
$page = [regex]::Replace($page, '<div className="security-note">Only use RatioSplit[\s\S]*?</div>', '')

$cssMarker = "/* Patch 63 fixed - exact compact mobile UI */"
if ($css -notmatch [regex]::Escape($cssMarker)) {
$css += @'

/* Patch 63 fixed - exact compact mobile UI */
.header{display:block!important;min-height:0!important;padding:6px 0!important}
.month-controls{margin-left:auto!important;max-width:980px!important;grid-template-columns:38px minmax(170px,1fr) 38px auto 40px auto!important;gap:7px!important;align-items:end!important}
.month-controls .field input[type="month"],.month-controls .field input:not([type]){height:40px!important;min-height:40px!important;padding:6px 9px!important}
.month-controls .btn,.month-controls .month-nav-btn,.month-controls .review-btn,.month-controls .settings-btn,.month-controls .lock-btn{height:40px!important;min-height:40px!important;padding:6px 12px!important;line-height:1!important}
.month-controls .month-nav-btn{width:38px!important;min-width:38px!important;font-size:18px!important;padding:0!important}
.menu-trigger{width:40px!important;min-width:40px!important;padding:0!important}
.menu-icon{display:grid;gap:4px;width:18px}
.menu-icon>span{display:block;height:2px;border-radius:2px;background:currentColor}

.menu-backdrop{position:fixed;inset:0;z-index:90;background:rgba(3,14,27,.58);display:flex;justify-content:flex-end;align-items:flex-start;padding:calc(10px + env(safe-area-inset-top,0px)) calc(10px + env(safe-area-inset-right,0px)) calc(10px + env(safe-area-inset-bottom,0px));overscroll-behavior:none}
.app-menu{width:min(360px,calc(100vw - 20px));max-height:calc(100dvh - 20px - env(safe-area-inset-top,0px) - env(safe-area-inset-bottom,0px));overflow:auto;background:#fff;border:1px solid var(--line);border-radius:12px;padding:12px;box-shadow:0 24px 70px rgba(0,0,0,.32)}
.app-menu-head{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:8px}
.app-menu-head h2{margin:0;color:var(--navy-900);font-size:22px}
.app-menu-list{display:grid;gap:5px}
.app-menu-list a,.app-menu-list button{width:100%;min-height:40px;border:0;border-radius:7px;background:#f5f7fa;color:var(--navy-900);padding:9px 11px;text-align:left;text-decoration:none;font-weight:720;cursor:pointer}
.app-menu-list a:hover,.app-menu-list button:hover{background:#eef6ff;color:var(--blue-700)}
.app-menu-separator{height:1px;background:#e2e6eb;margin:4px 0}
.app-menu-status{display:flex;justify-content:space-between;gap:12px;border-top:1px solid #e2e6eb;margin-top:10px;padding-top:10px;color:var(--muted);font-size:13px}

.drawer{padding:14px 14px calc(20px + env(safe-area-inset-bottom,0px))!important}
.drawer-head{margin-bottom:10px!important;gap:10px!important;align-items:center!important}
.drawer-head h2{font-size:clamp(22px,5vw,30px)!important}
.panel-title:before{min-height:28px!important}
.form{gap:9px!important}
.field{gap:4px!important}
input,select,textarea{min-height:40px;padding:8px 10px}
.advanced-panel{display:grid;gap:9px;border:1px solid var(--line);background:#f8fbff;border-radius:9px;padding:10px}
.advanced-toggle{margin-top:2px}
.edit-actions{margin-top:1px}

@media(max-width:720px){
 body{background:linear-gradient(180deg,var(--navy-900) 0,var(--navy-900) 150px,var(--surface) 150px,var(--surface) 100%)!important}
 .shell{padding:calc(8px + env(safe-area-inset-top,0px)) 10px calc(22px + env(safe-area-inset-bottom,0px))!important}
 .header{min-height:132px!important;padding:0!important}
 .month-controls{max-width:none!important;width:100%!important;grid-template-columns:38px minmax(0,1fr) 38px 40px!important;gap:6px!important;align-items:end!important}
 .month-controls .month-nav-btn:first-child{grid-column:1!important;grid-row:1!important}
 .month-controls .field{grid-column:2!important;grid-row:1!important}
 .month-controls .month-nav-btn:nth-of-type(2){grid-column:3!important;grid-row:1!important}
 .month-controls .settings-btn{grid-column:4!important;grid-row:1!important;width:40px!important}
 .month-controls .review-btn{grid-column:1/3!important;grid-row:2!important;width:100%!important}
 .month-controls .lock-btn{grid-column:3/5!important;grid-row:2!important;width:100%!important}
 .month-controls .field label{font-size:10px!important}
 .month-controls .field input[type="month"]{font-size:15px!important}
 .menu-backdrop{padding:0!important;align-items:stretch!important}
 .app-menu{position:fixed;top:0;right:0;bottom:0;width:min(88vw,360px);max-height:none;border-radius:0;border:0;padding:calc(12px + env(safe-area-inset-top,0px)) calc(12px + env(safe-area-inset-right,0px)) calc(18px + env(safe-area-inset-bottom,0px)) 12px}
 .drawer-backdrop{padding:0!important}
 .drawer{padding:calc(12px + env(safe-area-inset-top,0px)) 12px calc(22px + env(safe-area-inset-bottom,0px))!important}
 .drawer-head{position:relative!important;padding-top:2px!important}
 .hero{margin-top:8px!important}
}
'@
}

# Commit only after all transformations and sanity checks succeeded.
$checks = @(
  '<span className="menu-icon"',
  'const expenseForm=<form className="form expense-form"',
  'Advanced options',
  '<aside className="app-menu"',
  'showExpenseAdvanced'
)
foreach ($check in $checks) {
  if (!$page.Contains($check)) { throw "Post-transform check failed: $check" }
}
if ($page.Contains('Monthly income-based shared expense tracker')) { throw "Branding subtitle was not removed." }
if ($page.Contains('<h1 className="h-title">RatioSplit</h1>')) { throw "Visible title was not removed." }

Set-Content -LiteralPath $pagePath -Value $page -Encoding UTF8
Set-Content -LiteralPath $cssPath -Value $css -Encoding UTF8
Write-Host "Patch 63 fixed applied successfully."
Write-Host "Keep the .bak files until GitHub Actions is green."
