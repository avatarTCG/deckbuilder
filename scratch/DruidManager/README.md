# DruidManager

Standalone WoW Forever addon prototype that can replace Blizzard action bars 2–5 with custom Cat/Bear pages.

DruidManager has no Bartender4 or LibActionButton runtime dependency. Its secure action buttons and page-state handling are implemented in the addon, following Bartender4's architecture: a secure page driver updates a secure header, which propagates state to each secure button. Cat and Bear use Bartender's Forever state IDs (7 and 9); each selected bar maps those states to its own custom action slots. Normal form uses the original Blizzard action slots for that bar.

The settings page is under **Options → AddOns → DruidManager**. Enable bars individually and change settings out of combat. Place abilities on the per-bar Cat/Bear action slots while in the corresponding form.

Each button mirrors its Blizzard bar binding command; override click bindings route the keys to the custom button while its bar is enabled. Blizzard bindings are not rewritten. Hotkey labels refresh when bindings change.

This is a minimal standalone implementation, not a complete Bartender4 port. Please test in-game on the target WoW Forever client. Mana visibility and form-resource display are not implemented.
