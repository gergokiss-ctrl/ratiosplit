# Patch 64 fixed - Mobile UI polish follow-up

The first Patch 64 stopped before writing the main files because it tried to match the Review and Lock button source as exact strings. This version does not modify those JSX buttons; it balances them reliably with CSS.

Changes:

- hides the visible Month label and duplicate OPEN / NOT SETTLED badges;
- centers the month input value;
- gives Review and Lock month equal mobile widths;
- prevents iOS date-input overflow;
- makes the menu narrower and softer;
- removes icons and subtitles from secondary pages;
- changes `Back to RatioSplit` to `Back`.
