# DruidManager

WoW Forever addon prototype, beginning with form-specific pages for action bars 2–5.

## Feature 3: form-specific pages

The Options → AddOns → DruidManager panel has independent checkboxes for Blizzard action bars 2, 3, 4, and 5. Settings persist in `DruidManagerDB`.

When enabled on a Druid, each selected bar switches its 12 secure action buttons to its own Cat and Bear action slots. The normal Blizzard action slots are restored when the option is disabled. Slot mapping follows the legacy Blizzard layout used in WoW Forever:

- Bar 2: bottom-left buttons, normal slots 61–72
- Bar 3: bottom-right buttons, normal slots 25–36
- Bar 4: right buttons, normal slots 37–48
- Bar 5: left buttons, normal slots 49–60

## Bartender4 basis and secure combat behavior

This uses Bartender4's `StateBar.lua` approach: form changes are detected with a registered secure state driver using Forever's Druid bonusbar indexes (`[bonusbar:1]` for Cat and `[bonusbar:3]` for Bear). Each selected Blizzard bar has its own `SecureHandlerStateTemplate` state header and frame references to its action buttons. Its secure `_onstate-form` handler changes the buttons' `action` attributes to the appropriate action slots, so form switching continues to work during combat without insecure addon code modifying protected buttons.

The custom action pages start at page 11 (action slots 121–216 across the four bars), above Blizzard's stock pages and Bartender4's commonly used Cat/Bear pages 7 and 9. Assign actions to these extra action slots using an action-bar addon or another supported action-slot editor before relying on them; this prototype does not add a drag/drop bar editor. Configure the checkboxes out of combat: protected action-button changes are locked during combat.

## Other planned features

Mana visibility and form-resource display are not implemented yet.
