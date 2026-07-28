# Patch 65 fixed - Dashboard hierarchy and secondary-page rhythm

- Uses the Recent expenses `+` control as the only Add expense entry point.
- Moves hamburger after Lock month on desktop.
- Makes Month summary a persisted collapsible card below Monthly incomes.
- Removes Add expense from Month summary.
- Tightens the gap below the main header.
- Centers the month input vertically.
- Standardizes secondary-page header/card spacing and button heights.
- Rebuilds Backup dashboard as three persisted collapsible cards.


## Fixed script note

The first Patch 65 script stopped before writing `app/page.tsx` because it matched the Month summary hero by its complete template-literal string. This version locates the hero and `main-layout` structurally, so quote/format differences do not break the boundary search.
