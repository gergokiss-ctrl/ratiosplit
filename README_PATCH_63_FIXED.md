# Patch 63 fixed - Exact compact mobile UI

This corrected patch targets the actual compact `app/page.tsx` and existing CSS overrides.

It replaces complete source blocks instead of relying on field-label guesses or CSS ordering.

## Includes

- Removes the complete visible branding block.
- Uses an ASCII/CSS hamburger icon, avoiding encoding corruption.
- Adds a real compact navigation menu instead of reusing the full Settings drawer.
- Replaces the complete expense form in the required order.
- Adds a real Advanced options disclosure.
- Overrides the existing forced 52 px control heights with compact 40 px controls.
- Adds iOS safe-area handling for both menu and drawers.
- Tightens modal/form spacing.
- Fails before writing files if required source markers are missing.
- Creates restorable backups.
