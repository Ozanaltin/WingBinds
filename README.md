# WingBinds

Give Skyriding its own keyboard and mouse shortcuts. Your flight keys activate on takeoff and release on landing, leaving your normal action bars intact.

## Install

[Download WingBinds-0.1.3.zip](https://github.com/Ozanaltin/WingBinds/raw/refs/heads/main/downloads/WingBinds-0.1.3.zip). Extract the WingBinds folder into `_retail_/Interface/AddOns`. Launch WoW Retail and type `/wingbinds` or `/skybind`.

## What's new in v0.1.3

Fixed a bug where the assigned Lightning Rush key did nothing even though the action bar button worked. WingBinds now follows the Skyriding bar slot for Lightning Rush or Whirling Surge. Your saved keys stay the same.

## Compatibility

WingBinds runs independently and uses only the WoW API. It no longer checks which addons are loaded. If two addons assign the same shortcut, their bindings may compete.

Switch between Whirling Surge and Lightning Rush in Skyriding Skills without rebinding either shortcut. WingBinds also checks your selection when you open the editor.

**Editor icon** — The v0.1.3 download can show the previous skill’s icon after a switch. This development branch uses the selected skill’s original icon and rechecks the visible row when spell data updates. Live verification is pending. [Full changelog](CHANGELOG.md)

When both burst spells appear on the Skyriding bar, the development branch prefers the slot matching the selected skill. If only one burst slot appears, both shortcuts still use it.

Run these offline checks from the repository root with mocked WoW APIs.

- `lua tests/burst.lua` checks the editor during spell data delays, rapid switches and combat.
- `lua tests/traits.lua` checks recovery when a cached Skyriding choice disappears, including delayed data and combat interruptions.
- `lua tests/native.lua` checks both shortcuts when burst slots coexist, move or disappear.
- `lua tests/reload.lua` checks deferred setup after combat, paused and empty layouts, and edits during a slot change. It injects flight states. Check vehicle entry, landing and takeoff in Retail to verify the actual state changes.
- `lua tests/capture.lua` checks modifier timing, mouse and wheel shortcuts, duplicate prompts and interrupted captures. On this branch, try pressing Ctrl+Mouse 5 and releasing Ctrl first. The editor should still show Ctrl+Mouse 5. Unsupported combinations such as Meta+Q should leave the editor waiting for another shortcut.

In Retail, keep the editor open while switching skills both ways. Check the icon and name before and after remounting, try both keys in flight, then land and check the regular bindings.

## Set your keys

Click a slot and press a key, a middle or side mouse button, or scroll the wheel. Shift, Ctrl and Alt work too. Each ability has two slots, so you can keep **4** for Skyward Ascent and add **Mouse 4** alongside it.

| Ability | Default |
| --- | --- |
| Skyward Ascent | 4 |
| Surge Forward | 2 |
| Whirling Surge or Lightning Rush | 1 |
| Second Wind | R |
| Aerial Halt | 5 |

Changes apply immediately outside combat, even in midair. Right-click to clear a slot. Swap duplicate keys, undo edits or pause the account-wide layout.

Built by **Ozanarath** for Midnight 12.1.7. See [third-party notices](WingBinds/ThirdPartyNotices.txt).

## Support this project

If WingBinds helped you, you can support my work with an optional tip.

[☕ Buy me a coffee](https://buymeacoffee.com/ozanaltin)
