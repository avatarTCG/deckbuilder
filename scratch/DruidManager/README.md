# DruidManager

Standalone WoW Forever addon prototype that can replace Blizzard action bars 2–5 with custom Cat/Bear pages.

## Implementation

DruidManager does not depend on Bartender4 or LibActionButton at runtime. Its secure action buttons and page-state handling are implemented in the addon, following the architecture used by Bartender4: a secure page driver updates a secure header, which propagates the active state to each secure button. Each button has a state-to-action-slot mapping and retains the standard action-button template handlers for clicks, drag/drop, cooldowns, tooltips, and usability.

The options page is under **Options → AddOns → DruidManager**. Enable bars individually and change settings out of combat. For each enabled bar, normal form uses that bar's original Blizzard action slots. Cat and Bear use separate action slots on per-bar states 13–20 (states 13/14 for bar 2, 15/16 for bar 3, 17/18 for bar 4, and 19/20 for bar 5). Place abilities on those slots with the action-bar edit mode or drag and drop while in the corresponding form.

## Keybindings

Each button mirrors its Blizzard bar binding command; override click bindings route those keys to the custom button while its bar is enabled. The Blizzard bindings are not rewritten. Hotkey labels are refreshed when bindings change.

## Current limitations

This is a minimal standalone implementation, not a full port of Bartender4. Test it in-game on the target WoW Forever client. In particular, action-slot availability for the selected custom states depends on the client build. Mana visibility and form-resource display are not implemented.
