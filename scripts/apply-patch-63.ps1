$ErrorActionPreference = "Stop"

$pagePath = "app/page.tsx"
$cssPath = "app/styles.css"
if (!(Test-Path -LiteralPath $pagePath)) { throw "app/page.tsx not found." }
if (!(Test-Path -LiteralPath $cssPath)) { throw "app/styles.css not found." }

$page = Get-Content -LiteralPath $pagePath -Raw -Encoding UTF8
$css = Get-Content -LiteralPath $cssPath -Raw -Encoding UTF8

$pageBackup = "$pagePath.patch63.bak"
$cssBackup = "$cssPath.patch63.bak"
if (!(Test-Path -LiteralPath $pageBackup)) { Copy-Item -LiteralPath $pagePath -Destination $pageBackup }
if (!(Test-Path -LiteralPath $cssBackup)) { Copy-Item -LiteralPath $cssPath -Destination $cssBackup }
Write-Host "Created Patch 63 backups."

# Remove visible product/marketing copy while preserving technical metadata and export names.
$removeTexts = @(
  'RatioSplit monthly income-based expense sharing',
  'Monthly income-based expense sharing',
  'Manage RatioSplit expense categories',
  'RatioSplit maintenance instructions for Unraid',
  'Back to RatioSplit'
)
foreach ($text in $removeTexts) {
  $page = $page.Replace($text, '')
}

# Remove the visible main title only. Do not touch metadata, PWA manifest, filenames, exports or container names.
$page = $page.Replace('<h1 className="h-title">RatioSplit</h1>', '')

# Replace the visible Settings button label with a compact accessible hamburger.
$page = $page.Replace('>Settings</button>', ' aria-label="Open menu" title="Menu">☰</button>')
$page = $page.Replace('>Settings</a>', ' aria-label="Open menu" title="Menu">☰</a>')

# Rename the modal heading to Menu where the existing Settings drawer/modal is used.
$page = $page.Replace('>Settings</h2>', '>Menu</h2>')
$page = $page.Replace('>Settings</h3>', '>Menu</h3>')

# Add semantic classes to expense fields. Existing JSX stays in place; CSS controls mobile-first visual order.
$fieldLabels = @{
  'Date' = 'expense-field-date'
  'Description' = 'expense-field-description'
  'Amount' = 'expense-field-amount'
  'Category' = 'expense-field-category'
  'Paid by' = 'expense-field-paidby'
  'Currency' = 'expense-field-currency expense-advanced-field'
  'Exchange rate' = 'expense-field-rate expense-advanced-field'
  'Split type' = 'expense-field-split expense-advanced-field'
}
foreach ($label in $fieldLabels.Keys) {
  $escaped = [regex]::Escape($label)
  $className = $fieldLabels[$label]
  $pattern = '<div className="field"><label>' + $escaped + '</label>'
  $replacement = '<div className="field ' + $className + '"><label>' + $label + '</label>'
  $page = [regex]::Replace($page, $pattern, $replacement)
}

# Insert an Advanced options toggle state next to showExpenseForm if the compact state declaration is present.
if ($page -notmatch 'showExpenseAdvanced') {
  $page = $page.Replace(
    '[showExpenseForm,setShowExpenseForm]=useState(false)',
    '[showExpenseForm,setShowExpenseForm]=useState(false),[showExpenseAdvanced,setShowExpenseAdvanced]=useState(false)'
  )
}

# Reset Advanced options every time a new expense modal is opened.
$page = $page.Replace('setShowExpenseForm(true)', 'setShowExpenseAdvanced(false);setShowExpenseForm(true)')
# Avoid accidental double replacement on re-run.
$page = $page.Replace('setShowExpenseAdvanced(false);setShowExpenseAdvanced(false);setShowExpenseForm(true)', 'setShowExpenseAdvanced(false);setShowExpenseForm(true)')

# Add the Advanced options button before the save button in the expense form.
# Handles the commonly used submit label variants and applies only once.
if ($page -notmatch 'expense-advanced-toggle') {
  $advancedButton = '<button type="button" className="btn secondary full expense-advanced-toggle" onClick={()=>setShowExpenseAdvanced(!showExpenseAdvanced)}>{showExpenseAdvanced?"Hide advanced options":"Advanced options"}</button>'
  $savePatterns = @(
    '<button className="btn full" disabled={isLocked}>Save expense</button>',
    '<button className="btn full" disabled={isLocked}>Save</button>',
    '<button className="btn full">Save expense</button>',
    '<button className="btn full">Save</button>'
  )
  $inserted = $false
  foreach ($save in $savePatterns) {
    if ($page.Contains($save)) {
      $page = $page.Replace($save, $advancedButton + $save)
      $inserted = $true
      break
    }
  }
  if (!$inserted) { Write-Host "Warning: expense Save button pattern not found; Advanced button was not inserted." }
}

# Advanced fields are hidden unless the toggle is open. This adds a state class to the expense form.
# The first form inside the showExpenseForm block is targeted.
if ($page -notmatch 'expense-form.*showExpenseAdvanced') {
  $expenseStart = $page.IndexOf('{showExpenseForm&&')
  if ($expenseStart -ge 0) {
    $formIndex = $page.IndexOf('<form className="form"', $expenseStart)
    if ($formIndex -ge 0) {
      $old = '<form className="form"'
      $new = '<form className={`form expense-form ${showExpenseAdvanced?"show-advanced":""}`}'
      $page = $page.Remove($formIndex, $old.Length).Insert($formIndex, $new)
    }
  }
}

$cssMarker = "/* Patch 63 - Compact personal mobile UI */"
if ($css -notmatch [regex]::Escape($cssMarker)) {
$css += @'

/* Patch 63 - Compact personal mobile UI */
:root {
  --compact-control-height: 38px;
  --compact-gap: 10px;
  --compact-modal-pad: 14px;
}

/* Remove empty header text wrappers left after visible branding cleanup. */
.logo > div:empty,
.logo .h-sub:empty,
.logo .h-title:empty { display: none; }
.header { padding-block: 8px; min-height: 0; }
.logo { min-height: 0; }

/* Compact top-level controls without reducing readability. */
.header .btn,
.month-controls .btn,
.toolbar .btn,
.action-row .btn {
  min-height: var(--compact-control-height);
  padding-top: 7px;
  padding-bottom: 7px;
}
.month-controls input,
.month-controls select,
input[type="date"] {
  min-height: var(--compact-control-height);
}

/* Consistent, tighter modal/drawer spacing. */
.drawer,
.modal,
.modal-card {
  padding: var(--compact-modal-pad);
}
.drawer-head,
.modal-head {
  margin-bottom: 10px;
  padding-bottom: 8px;
}
.drawer .form,
.modal .form,
.modal-card .form,
.expense-form {
  gap: var(--compact-gap);
}
.drawer .field,
.modal .field,
.modal-card .field {
  margin-bottom: 0;
}

/* Expense field order: Date, Description, Amount, Category, Paid by, Advanced, Save. */
.expense-form { display: flex; flex-direction: column; }
.expense-field-date { order: 10; }
.expense-field-description { order: 20; }
.expense-field-amount { order: 30; }
.expense-field-category { order: 40; }
.expense-field-paidby { order: 50; }
.expense-advanced-toggle { order: 60; }
.expense-field-currency { order: 70; }
.expense-field-rate { order: 80; }
.expense-field-split { order: 90; }
.expense-form > .btn:not(.secondary) { order: 100; }
.expense-form > .edit-actions { order: 110; }

.expense-form .expense-advanced-field { display: none; }
.expense-form.show-advanced .expense-advanced-field { display: block; }

/* Compact icon menu button. */
.header .btn[aria-label="Open menu"] {
  width: 40px;
  min-width: 40px;
  padding-inline: 0;
  font-size: 21px;
  line-height: 1;
}

@media (max-width: 720px) {
  :root {
    --compact-control-height: 36px;
    --compact-modal-pad: 12px;
    --compact-gap: 8px;
  }
  .header { gap: 8px; }
  .action-row { gap: 6px; }
  .drawer,
  .modal,
  .modal-card { border-radius: 14px 14px 0 0; }
  .review-grid { gap: 8px; }
  .summary-card { padding: 10px; }
}
'@
}

Set-Content -LiteralPath $pagePath -Value $page -Encoding UTF8
Set-Content -LiteralPath $cssPath -Value $css -Encoding UTF8

# Safety checks: imports/business logic are untouched; ensure the new state and CSS exist.
$pageCheck = Get-Content -LiteralPath $pagePath -Raw -Encoding UTF8
$cssCheck = Get-Content -LiteralPath $cssPath -Raw -Encoding UTF8
if ($pageCheck -notmatch 'showExpenseAdvanced') { throw "Consistency check failed: Advanced state is missing." }
if ($cssCheck -notmatch 'Patch 63 - Compact personal mobile UI') { throw "Consistency check failed: compact CSS is missing." }

Write-Host "Patch 63 applied."
Write-Host "Important: run a build or wait for GitHub Actions before deleting the .bak files."
