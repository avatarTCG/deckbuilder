# DruidManager

Standalone WoW Forever addon prototype that can replace Blizzard action bars 2–5 with custom Cat/Bear pages. DruidManager has no Bartender4 or LibActionButton runtime dependency.

## State mapping

The secure page flow and action-page mapping follow Bartender4. On WoW Forever, Bartender maps the Druid Cat form to state/page 7 (`[bonusbar:1]7`) and Bear form to state/page 9 (`[bonusbar:3]9`). Action page `k` maps button `i` to slot `(k - 1) * 12 + i`: Cat uses slots 73–84 and Bear uses 97–108. State 0 uses the selected Blizzard bar's regular slots. This is Bartender's shared page behavior; the Cat/Bear action pages are not independent per-bar slot ranges.

The settings page is under **Options → AddOns → DruidManager**. Enable bars individually and change settings out of combat. Use `/druidmanagerdebug` in-game to print the current form index, bonus bar index, secure page state, and selected actions for enabled bars. To help diagnose a failure, share that output after running it once in normal form and once in Bear form.

Each button mirrors its Blizzard bar binding command; override click bindings route those keys to the custom button while its bar is enabled. Blizzard bindings are not rewritten.

## Validation

The action/state mapping and secure handler were aligned by inspection against Bartender4's `StateBar.lua` and `ActionBar.lua`. This repository environment cannot run the WoW Forever client, so an actual in-game secure-state transition has not yet been validated. Confirm the `/druidmanagerdebug` state changes from 0 to 9 and the action from the bar's normal slot to 97 when entering Bear form; if not, send the printed output along with any Lua error messages.
