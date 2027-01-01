-- Run from the repository root with lua tests/traits.lua (Lua 5.1+).
-- Synthetic tree changes exercise cache recovery, not Retail event timing.
local mock = dofile("tests/wow.lua")
local sim = mock({ keys = { burst1 = "1", burst2 = "Q" } })
local env = sim.env
local surge, rush = 361584, 418592
local config, override = 10, surge
local nodes = { [30] = 41 }
local scans, reads = 0, {}
env.C_Traits = {
    GetConfigIDBySystemID = function(system) assert(system == 1); return config end,
    GetConfigInfo = function(id) assert(id == config); return { treeIDs = { 20 } } end,
    GetTreeNodes = function(tree)
        assert(tree == 20)
        scans = scans + 1
        return { 30, 31, 32 }
    end,
    GetNodeInfo = function(id, node)
        assert(id == config and not sim.combat)
        reads[node] = (reads[node] or 0) + 1
        if nodes[node] then return { entryIDsWithCommittedRanks = { nodes[node] } } end
    end,
    GetEntryInfo = function(_, entry) return { definitionID = entry + 10 } end,
    GetDefinitionInfo = function(id)
        return { spellID = ({ [51] = 447981, [52] = 447982, [53] = 123 })[id] }
    end,
}
env.C_Spell = {
    GetOverrideSpell = function() return override end,
    GetSpellName = function(id) return id == rush and "Rush" or "Surge" end,
    GetSpellTexture = function(id)
        if id == surge or id == rush then return override, id end
        return 100, 100
    end,
}
env.C_SpellBook = { IsSpellKnown = function(id) return id == override end }
env.GetActionInfo = function(slot)
    if slot == 121 then return "spell", surge end
    if slot == 127 then return "spell", rush end
end
local checks, failed = 0, 0
local function expect(actual, expected, label)
    checks = checks + 1
    if actual ~= expected then
        failed = failed + 1
        print(label .. " expected " .. tostring(expected) .. ", got " .. tostring(actual))
    end
end
sim.initialState = "air"
sim.event("PLAYER_LOGIN")
sim.flush()
env.SlashCmdList.WINGBINDS()
local icon
for _, region in ipairs(sim.regions) do
    if region.texture == surge then icon = region end
end
assert(icon, "missing burst icon")
local function selected(spell, label)
    local command = spell == rush and "ACTIONBUTTON7" or "ACTIONBUTTON1"
    expect(sim.W.burst, spell, label .. " choice")
    expect(env.WingBindsCast_burst.attrs.spell, spell, label .. " fallback")
    expect(sim.overrides["1"], command, label .. " primary")
    expect(sim.overrides.Q, command, label .. " secondary")
    expect(icon.texture, spell, label .. " icon")
end
selected(surge, "initial")
expect(scans, 1, "warm cache")

-- The old node becomes unavailable while the override still says Surge.
reads = {}
nodes = { [31] = 43, [32] = 42 }
sim.event("TRAIT_CONFIG_UPDATED", config)
selected(rush, "missing node")
expect(reads[30], 1, "skip already inspected node")
expect(scans, 2, "one recovery scan")
local installs = sim.installs
sim.flush()
for i = 1, 20 do sim.event("SPELLS_CHANGED") end
expect(scans, 2, "reuse replacement node")
expect(reads[30], 1, "old node retired")
expect(sim.installs, installs, "no redundant installs")

-- A valid but unrelated definition must also stop pinning the cache.
override = rush
nodes = { [30] = 41, [32] = 43 }
sim.event("TRAIT_NODE_CHANGED", 30)
sim.flush()
selected(surge, "unrelated definition")

-- A missing choice must keep the spell fallback and bound repeated misses.
nodes = {}
local before = scans
for i = 1, 50 do sim.event("SPELLS_CHANGED") end
selected(rush, "fallback during gap")
expect(scans - before, 1, "coalesced misses")
expect(#sim.timers, 1, "single retry")
nodes[31] = 41
sim.flush()
selected(surge, "delayed recovery")
expect(#sim.timers, 0, "finished retry")

-- A persistent miss stops after the delayed check. A later event can
-- still recover the original node directly without another tree walk.
nodes = {}
before = scans
sim.event("SPELLS_CHANGED")
sim.flush()
expect(scans - before, 2, "one scan and one retry")
expect(#sim.timers, 0, "no polling")
nodes[31] = 41
sim.event("SPELLS_CHANGED")
selected(surge, "original node returns")
expect(scans - before, 2, "original node reused")

-- Combat can interrupt a pending retry. Resume from current data.
nodes = {}
sim.event("TRAIT_CONFIG_UPDATED", config)
sim.combat = true
sim.event("PLAYER_REGEN_DISABLED")
before = scans
nodes[32] = 41
sim.flush()
expect(scans, before, "no combat scan")
sim.combat = false
sim.event("PLAYER_REGEN_ENABLED")
selected(surge, "post combat")
config, nodes, override = 11, { [30] = 42 }, surge
sim.event("TRAIT_CONFIG_UPDATED", config)
selected(rush, "new config")
sim.flush()
sim.state("ground")
expect(next(sim.overrides), nil, "landing")
assert(failed == 0, failed .. " of " .. checks .. " checks failed")
print(checks .. " trait cache checks passed on " .. _VERSION)
