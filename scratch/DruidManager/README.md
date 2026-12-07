# DruidManager

WoW Forever addon prototype for separate Cat/Bear paging on Blizzard action bars 2–5.

## Custom secure action bars

The checkboxes in **Options → AddOns → DruidManager** independently replace Blizzard action bars 2, 3, 4, and 5 with custom secure action buttons. The custom buttons are separate frames; DruidManager does not modify the Blizzard buttons' action attributes. Each custom button uses its own state-specific action-slot mapping and a Bartender4-style secure state driver (`[bonusbar:1]cat;[bonusbar:3]bear;normal`). Form switches are therefore processed by the secure handler during combat.

For each selected bar, the normal form points at that Blizzard bar's original action slots. Cat and Bear use separate pages in slots 121–216 (Cat pages 11, 13, 15, 17; Bear pages 12, 14, 16, 18). Place actions on the custom Cat/Bear buttons out of combat. These extra action slots are what make the custom form pages independent; assigning content to those slots is required.

## Keybindings

DruidManager reads each button's Blizzard binding command and installs an override click binding on the matching custom button. For example, a key bound to `MULTIACTIONBAR1BUTTON1` (including Shift+1) is transferred to custom Action Bar 2 button 1. Bindings are refreshed on `UPDATE_BINDINGS` and after combat lockdown. When a checkbox is disabled, its override bindings are cleared and the original Blizzard bar is shown again.

## Combat safety

The action buttons and state drivers are configured out of combat. Secure state handlers select the active action slot in combat. Change bar options out of combat. Mana visibility and form-resource display are not implemented yet.
