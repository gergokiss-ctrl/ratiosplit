# Patch 62 - Virtual monthly income ID fix

Fixes `Income row not found.` when editing a recurring income row in a lazily opened month.

Patch 61 creates virtual IDs like:

```text
virtual:2026-08:<incomeSourceId>
```

The old parser incorrectly expected four colon-separated parts and rebuilt the month key with a colon. The corrected parser reads the month key up to the first separator after `virtual:` and treats the remainder as the income-source ID.

On the first edit:

1. the virtual ID is parsed;
2. the Month row is created if needed;
3. the MonthlyIncome row is created;
4. amount and inclusion state are saved;
5. later edits use the real MonthlyIncome ID.

No schema change is required. Existing data is not changed.
