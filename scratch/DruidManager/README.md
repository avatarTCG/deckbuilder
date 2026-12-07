# DruidManager

Initial addon scaffold for WoW Forever, beginning with feature 3: form-specific pages for action bars 2–5.

## Current contents

- `DruidManager.toc` declares the addon and saved-variable database.
- `DruidManager.lua` adds an **Options → AddOns → DruidManager** settings panel with independent checkboxes for action bars 2, 3, 4, and 5. Settings persist in `DruidManagerDB`.

## Paging design

Bartender4's `StateBar.lua` is the reference for stance conditions and secure state-driver usage. It maps Druid Cat form to `bonusbar:1` and Bear form to `bonusbar:3` for the WoW Forever game type. Its secure state-header pattern lets the game react to form changes during combat without insecure addon code modifying protected buttons in combat.

DruidManager should use that general secure-state approach, not copy Bartender4's full bar framework. Before applying page mappings to Blizzard's action bars, verify the Forever client’s action-slot/page limits and the protected-button layout: Cat/Bear bonus pages may already be occupied by Blizzard’s own form paging. Settings are persisted now; form-page switching is not wired up yet, intentionally avoiding action-bar changes that could conflict with Blizzard’s secure paging or break in combat.

## Combat safety

Options may only reconfigure protected action-bar state outside combat. Once implemented, form changes should be handled by pre-registered secure state drivers so the switch itself continues to work in combat. This scaffold rejects option changes made during combat and leaves the existing action bars untouched.
