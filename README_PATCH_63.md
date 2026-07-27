# Patch 63 - Compact personal mobile UI

## Changes

- Removes visible product/marketing copy from the main UI.
- Replaces the Settings label with a compact hamburger menu button.
- Renames the existing Settings modal heading to Menu; existing menu content remains available.
- Reorders the expense form visually:
  1. Date
  2. Description
  3. Amount
  4. Category
  5. Paid by
  6. Advanced options
  7. Save
- Advanced options contain, in order:
  1. Currency
  2. Exchange rate
  3. Split type
- Advanced options start collapsed for every newly opened expense modal.
- Reduces top-control height and standardizes tighter modal/drawer spacing.
- Adds mobile-specific compact spacing.

Automatic daily exchange-rate lookup is intentionally not part of this patch.

## Safety

The script creates:

```text
app/page.tsx.patch63.bak
app/styles.css.patch63.bak
```

Use `scripts/restore-patch-63.ps1` if the build fails.
