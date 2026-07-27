# Patch 63 fixed2 - Exact expense-form boundary fix

The previous corrected script stopped safely before writing `app/page.tsx` because it searched for a nonexistent `const expenseCard=` marker after `expenseForm`.

This version uses the actual source structure shown in the repository:

```tsx
const expenseForm=<form ...>...</form>;
```

It finds the complete form by locating its closing `</form>;`, then replaces that exact block.

All other intended Patch 63 fixes remain:

- complete visible branding removal;
- CSS-drawn hamburger icon;
- real compact menu;
- exact expense-field order;
- Advanced options disclosure;
- compact top controls;
- tighter modal spacing;
- iOS safe-area handling.

The failed previous run created backups but did not write the transformed page or CSS. This script can be applied directly to the current stable source.
