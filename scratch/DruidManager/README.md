# DruidManager

Standalone WoW Forever addon prototype that can replace Blizzard action bars 2–5 with custom Cat/Bear pages. DruidManager does not depend on Bartender4 or LibActionButton at runtime.

## Dedicated form pages

Each selected bar has separate Bear and Cat action pages:

| Bar | Bear page | Cat page |
| --- | ---: | ---: |
| 2 | 11 | 15 |
| 3 | 12 | 16 |
| 4 | 13 | 17 |
| 5 | 14 | 18 |

A page `p` uses action slots `(p - 1) * 12 + 1` through `(p - 1) * 12 + 12`. For example, Bar 2 Bear is slots 121–132, Bar 3 Bear 133–144, Bar 2 Cat 169–180, and Bar 5 Cat 205–216. Normal form uses the enabled Blizzard bar's original slots.

The secure form driver follows WoW Forever's Druid stance conditionals: Cat is state 7 (`bonusbar:1`), Bear is state 9 (`bonusbar:3`). DruidManager translates those form states to each bar's dedicated action-page slot mapping. Settings are under **Options → AddOns → DruidManager**; change them out of combat.

Use `/druidmanagerdebug` in-game in normal, Bear, and Cat forms. It reports the active secure state/action and the dedicated page/slot mapping for each enabled bar. The expected bar 2 first-button actions are normal 61, Bear 121, Cat 169; bar 3 are 49, 133, 181; bar 4 are 25, 145, 193; bar 5 are 37, 157, 205.

## In-game validation

This repository environment cannot run the WoW Forever client. After reloading the addon, test each form with populated abilities on these different pages. Confirm a drag/drop into one bar/form does not alter another page. If a form page fails to switch or drops still duplicate, paste `/druidmanagerdebug` output for normal/Bear/Cat along with any Lua errors.
