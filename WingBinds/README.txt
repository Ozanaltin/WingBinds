WingBinds 0.1.1
WoW Retail | Midnight 12.1.7 | Interface 120107

GET STARTED

1. With World of Warcraft closed, extract the WingBinds folder into
   World of Warcraft\_retail_\Interface\AddOns\
   The file should be at AddOns\WingBinds\WingBinds.toc.
2. At character selection, enable WingBinds and disable Skyriding Keybinds
   on each character where you want WingBinds to manage flight keys.
   If both addons load, you can still edit your layout. WingBinds stays
   on standby until you disable the other addon and reload.
3. Enter the game and type /wingbinds or /skybind. You can also open the
   editor under Options > AddOns > WingBinds.

YOUR STARTING LAYOUT

    4    Skyward Ascent
    2    Surge Forward
    1    Whirling Surge or Lightning Rush
    R    Second Wind
    5    Aerial Halt

Both burst keys, the icon and the name follow your saved Skyriding choice.
After changing the talent, dismount and mount again if necessary.
WingBinds does not select talents or grant unlearned abilities.

EDIT KEYS

- Click any primary or secondary slot. Press a key, click the middle or
  a side mouse button, or scroll the wheel. Shift, Ctrl and Alt work too.
- Both slots work at the same time. You can keep your keyboard keys
  and add Mouse 4 and Mouse 5 as secondary shortcuts.
- Right-click a slot to clear it. During capture, Backspace clears it.
  Escape, left-click or right-click cancels. Capture times out after
  20 seconds and closes when combat starts.
- If another slot already uses a key, confirm the swap or move. Cancel
  leaves the layout unchanged. Undo reverses up to 20 edits this session.
- Pause releases all WingBinds keys. Resume restores your layout.
  Restore defaults also clears your secondary keys.
- Changes take effect immediately outside combat, even in midair. Done
  closes the editor. An ordinary logout or UI reload saves your layout
  for all characters on this account. No reload is needed for edits.

HOW FLIGHT KEYS WORK

While airborne on the Skyriding bonus bar, your flight keys take priority.
Landing, dismounting or entering a vehicle/override bar releases them.
Take off as usual before trying the bindings. Steady Flight is unaffected.
WingBinds never calls SetBinding or SaveBindings. No action bar slots or
EllesmereUI settings are edited. Hover over an assigned slot to check its
normal WoW binding. Other addons can also override keys.

Combat locks editing. WoW can still switch an existing flight layout on
or off through its secure state driver. A login or UI reload in combat
delays the initial setup until combat ends.

FIRST FLIGHT CHECK

1. Add Mouse 4 to the secondary slot for Skyward Ascent.
2. Take off in an open area. Check that 4 and Mouse 4 both make you climb.
3. While flying outside combat, change the secondary key to Shift+Mouse 4.
   Try it without landing or reloading. Mouse 4 alone should be released.
4. Land and check your regular keys. Use Undo to back out of test edits.
5. If a key is unresponsive, check the editor status, the selected talent,
   ability charges, and any mouse or action bar software using that key.

To switch back, disable WingBinds, re-enable Skyriding Keybinds and reload.

CREDITS

Inspired by Skyriding Keybinds by KyrosKrane Sylvanblade and its flight-only
control scheme. The starting keys follow Ozanarath's local configuration.
The original project's license is included in ThirdPartyNotices.txt.
WingBinds runs independently and requires no addon libraries.
