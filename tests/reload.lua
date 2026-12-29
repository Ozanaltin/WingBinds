-- Run from the repository root with lua tests/reload.lua (Lua 5.1+).
local mock = dofile("tests/wow.lua")
local rush = 418592
local keys = { burst1 = "1", burst2 = "Q", ascent1 = "SHIFT-BUTTON4" }
local checks, failed = 0, 0
local function expect(actual, expected, label)
    checks = checks + 1
    if actual ~= expected then
        failed = failed + 1
        print(label .. " expected " .. tostring(expected) .. ", got " .. tostring(actual))
    end
end

local function reload(label, db, active)
    local sim = mock(db)
    sim.combat, sim.initialState = true, "air"
    sim.spell, sim.slot = rush, 121
    sim.env.C_Spell = { GetOverrideSpell = function() return rush end }
    sim.event("PLAYER_LOGIN")
    sim.event("PLAYER_ENTERING_WORLD", false, true)
    sim.event("ACTIONBAR_SLOT_CHANGED", 0)
    sim.flush()
    expect(sim.env.WingBindsFlightOwner, nil, label .. " setup deferred")
    expect(sim.writes, 0, label .. " no combat writes")
    expect(sim.installs, 0, label .. " no combat install")

    sim.combat = false
    sim.event("PLAYER_REGEN_ENABLED")
    sim.event("PLAYER_ENTERING_WORLD", false, false)
    sim.event("SPELLS_CHANGED")
    sim.flush()
    expect(sim.drivers, 1, label .. " single driver")
    expect(sim.installs, 1, label .. " single initial pass")
    expect(sim.W.InFlight(), true, label .. " airborne")
    if active then
        expect(sim.overrides["1"], "ACTIONBUTTON1", label .. " primary")
        expect(sim.overrides.Q, "ACTIONBUTTON1", label .. " secondary")
        expect(sim.overrides["SHIFT-BUTTON4"], "CLICK WingBindsCast_ascent:LeftButton", label .. " mouse")
        expect(#sim.bindings, 3, label .. " bind each key once")
        local first = {}
        for _, call in ipairs(sim.bindings) do
            first[call.key] = first[call.key] or call.command
        end
        expect(first["1"], "ACTIONBUTTON1", label .. " first command for 1")
        expect(first.Q, "ACTIONBUTTON1", label .. " first command for Q")
    else
        expect(#sim.bindings, 0, label .. " no temporary overrides")
        expect(next(sim.overrides), nil, label .. " ordinary keys")
    end
    return sim
end

local paused = reload("paused", { enabled = false, keys = keys }, false)
expect(paused.W.db.enabled, false, "pause retained")
paused.W.Toggle()
expect(paused.overrides.Q, "ACTIONBUTTON1", "resume saved shortcut")
local empty = reload("empty", { keys = {} }, false)
expect(next(empty.W.db.keys), nil, "empty stays empty")

local sim = reload("saved", { keys = keys }, true)
-- Inject driver results, not a macro parser. Vehicle and override bars
-- should select ground even while airborne. Verify that in the client.
local writes = sim.writes
sim.combat = true
sim.event("PLAYER_REGEN_DISABLED")
sim.state("ground")
expect(next(sim.overrides), nil, "vehicle release")
sim.state("air")
expect(sim.overrides.Q, "ACTIONBUTTON1", "airborne again")
sim.state("ground")
expect(next(sim.overrides), nil, "landing")
expect(sim.writes, writes, "no insecure writes during transitions")
sim.combat = false
sim.event("PLAYER_REGEN_ENABLED")
expect(sim.drivers, 1, "driver reused")
expect(next(sim.overrides), nil, "remain grounded")
sim.state("air")
expect(sim.overrides["1"], "ACTIONBUTTON1", "takeoff")

-- A page move can precede its notification. Apply an edit in that gap.
sim.slot = 124
local before = sim.installs
sim.W.Commit(sim.W.Propose("burst2", "CTRL-BUTTON5"))
expect(sim.installs - before, 1, "single edit pass")
expect(sim.overrides.Q, nil, "old secondary released")
expect(sim.overrides["1"], "ACTIONBUTTON4", "primary follows move")
expect(sim.overrides["CTRL-BUTTON5"], "ACTIONBUTTON4", "new secondary follows move")
sim.event("ACTIONBAR_SLOT_CHANGED", 124)
expect(sim.installs - before, 1, "late slot event needs no reinstall")
assert(failed == 0, failed .. " of " .. checks .. " checks failed")
print(checks .. " reload checks passed on " .. _VERSION)
