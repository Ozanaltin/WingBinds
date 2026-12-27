-- Run from the repository root with lua tests/native.lua (Lua 5.1+).
local mock = dofile("tests/wow.lua")
local surge, rush = 361584, 418592
local sim = mock({ enabled = true, keys = {
    burst1 = "1", burst2 = "Q", ascent1 = "SHIFT-BUTTON4",
} })
local env = sim.env
local selected = rush
env.C_Spell = { GetOverrideSpell = function() return selected end }
env.C_SpellBook = { IsSpellKnown = function(id) return id == selected end }

-- Spell selection and the bonus page can update independently.
local page = { [121] = surge, [132] = rush }
local reads = 0
env.GetActionInfo = function(slot)
    assert(slot >= 121 and slot <= 132 and not sim.combat)
    reads = reads + 1
    if slot == 122 then return "macro", rush end
    if page[slot] then return "spell", page[slot] end
end
local checks, failed = 0, 0
local function expect(actual, expected, label)
    checks = checks + 1
    if actual ~= expected then
        failed = failed + 1
        print(label .. " expected " .. tostring(expected) .. ", got " .. tostring(actual))
    end
end
local function bindings(command, label)
    expect(sim.overrides["1"], command, label .. " primary")
    expect(sim.overrides.Q, command, label .. " secondary")
    expect(sim.overrides["SHIFT-BUTTON4"], "CLICK WingBindsCast_ascent:LeftButton", label .. " ascent")
end

sim.event("PLAYER_LOGIN")
sim.flush()
expect(next(sim.overrides), nil, "ground")
sim.state("air")
bindings("ACTIONBUTTON12", "selected Rush after Surge")

-- Both slots stay put. The immediate refresh must use the new selection.
selected = surge
sim.event("TRAIT_CONFIG_UPDATED", 10)
bindings("ACTIONBUTTON1", "switch to Surge")
selected = rush
sim.event("TRAIT_CONFIG_UPDATED", 10)
bindings("ACTIONBUTTON12", "switch back before timer")
local installs, writes = sim.installs, sim.writes
sim.flush()
sim.event("ACTIONBAR_SLOT_CHANGED", 0)
expect(sim.installs, installs, "stable page installs")
expect(sim.writes, writes, "stable page writes")
local before = reads
sim.event("ACTIONBAR_SLOT_CHANGED", 120)
sim.event("ACTIONBAR_SLOT_CHANGED", 133)
expect(reads, before, "unrelated slots")

-- Keep the native path when the only burst slot reports the other ID.
page[132] = nil
sim.event("ACTIONBAR_SLOT_CHANGED", 132)
bindings("ACTIONBUTTON1", "base ID only")
page[121] = nil
sim.event("ACTIONBAR_SLOT_CHANGED", 121)
bindings("CLICK WingBindsCast_burst:LeftButton", "no native slot")
expect(env.WingBindsCast_burst.attrs.spell, rush, "fallback spell")
page[123], page[128] = rush, surge
sim.event("ACTIONBAR_SLOT_CHANGED", 0)
bindings("ACTIONBUTTON3", "repopulated page")

sim.combat = true
sim.event("PLAYER_REGEN_DISABLED")
selected = surge
page[128], page[129] = nil, surge
sim.event("ACTIONBAR_SLOT_CHANGED", 129)
sim.event("SPELLS_CHANGED")
bindings("ACTIONBUTTON3", "deferred in combat")
sim.combat = false
sim.event("PLAYER_REGEN_ENABLED")
bindings("ACTIONBUTTON9", "moved Surge after combat")
sim.state("ground")
expect(next(sim.overrides), nil, "landing")
expect(sim.W.db.keys.burst1, "1", "saved primary")
expect(sim.W.db.keys.burst2, "Q", "saved secondary")
assert(failed == 0, failed .. " of " .. checks .. " checks failed")
print(checks .. " native slot checks passed on " .. _VERSION)
