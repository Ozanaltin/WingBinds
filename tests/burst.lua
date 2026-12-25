-- Run from the repository root with lua tests/burst.lua (Lua 5.1+).
local mock = dofile("tests/wow.lua")
local surge, rush = 361584, 418592
local sim = mock({ enabled = true, keys = {
    burst1 = "1", burst2 = "Q", ascent1 = "SHIFT-BUTTON4",
} })
local env, W = sim.env, sim.W
local checks, failed = 0, 0
local function expect(actual, expected, label)
    checks = checks + 1
    if actual ~= expected then
        failed = failed + 1
        print(label .. " expected " .. tostring(expected) .. ", got " .. tostring(actual))
    end
end

-- Simulate committed traits becoming available before the spell display settles.
sim.spell, sim.slot = surge, 121
env.C_Traits = {
    GetConfigIDBySystemID = function() return 10 end,
    GetConfigInfo = function() return { treeIDs = { 20 } } end,
    GetTreeNodes = function() return { 30 } end,
    GetNodeInfo = function()
        return { entryIDsWithCommittedRanks = { sim.spell == rush and 41 or 42 } }
    end,
    GetEntryInfo = function(_, id) return { definitionID = id + 10 } end,
    GetDefinitionInfo = function(id) return { spellID = id == 51 and 447982 or 447981 } end,
}
local current, original, name = 101, 101, "Surge"
local otherReads, burstReads = 0, 0
env.C_Spell = {
    GetSpellName = function(id)
        if id == sim.spell then return name end
    end,
    GetSpellTexture = function(id)
        if id == surge or id == rush then
            burstReads = burstReads + 1
            if id ~= sim.spell then return 999, 999 end
            return current, original
        end
        otherReads = otherReads + 1
        return 301, 302
    end,
}

sim.event("PLAYER_LOGIN")
sim.flush()
env.SlashCmdList.WINGBINDS()
local icon, label, ordinary
for _, region in ipairs(sim.regions) do
    if region.texture == 101 then icon = region end
    if region.text == "Surge" then label = region end
    if region.texture == 301 then ordinary = region end
end
assert(icon and label and ordinary, "missing editor rows")
expect(next(sim.overrides), nil, "ground")
sim.state("air")
local function bindings(command)
    expect(sim.overrides["1"], command, "primary")
    expect(sim.overrides.Q, command, "secondary")
    expect(sim.overrides["SHIFT-BUTTON4"], "CLICK WingBindsCast_ascent:LeftButton", "mouse")
end
bindings("ACTIONBUTTON1")

sim.spell, original, name = rush, 202, "Rush"
sim.event("TRAIT_CONFIG_UPDATED", 10)
expect(W.burst, rush, "choice")
expect(env.WingBindsCast_burst.attrs.spell, rush, "fallback spell")
expect(label.text, "Rush", "immediate name")
expect(icon.texture, 202, "committed icon despite lagging override")
bindings("ACTIONBUTTON1")
sim.flush()

-- One-return texture provider, then a delayed correction with no ID change.
sim.spell, current, original, name = surge, 202, nil, "Pending"
sim.event("TRAIT_CONFIG_UPDATED", 10)
expect(icon.texture, 202, "current texture fallback")
local writes, installs, reads = sim.writes, sim.installs, otherReads
current, name = 101, "Surge"
sim.flush()
expect(icon.texture, 101, "late texture")
expect(label.text, "Surge", "late localized name")
expect(otherReads, reads, "no unrelated row refresh")
expect(sim.writes, writes, "no repeated secure writes")
expect(sim.installs, installs, "no repeated installs")

sim.spell, current, name = rush, nil, nil
sim.event("TRAIT_CONFIG_UPDATED", 10)
sim.flush()
expect(icon.texture, 134400, "uncached")
expect(label.text, "Lightning Rush", "fallback name")
current, name = 202, "Rush"
sim.event("SPELLS_CHANGED")
expect(icon.texture, 202, "spell data recovered")
expect(label.text, "Rush", "localized name recovered")

-- Two switches inside one timer window. No queued snapshot should win.
sim.spell, current, original, name = surge, 202, 101, "Surge"
sim.event("TRAIT_CONFIG_UPDATED", 10)
sim.spell, current, original, name = rush, 101, 202, "Rush"
sim.event("TRAIT_CONFIG_UPDATED", 10)
expect(#sim.timers, 1, "coalesced checks")
sim.flush()
expect(icon.texture, 202, "latest icon")
expect(label.text, "Rush", "latest name")
expect(env.WingBindsCast_burst.attrs.spell, rush, "latest fallback spell")

-- A delayed pass must read the latest selection, including after combat.
sim.spell, current, original, name = surge, 202, 101, "Surge"
sim.event("TRAIT_CONFIG_UPDATED", 10)
expect(icon.texture, 101, "reverse switch")
sim.combat = true
sim.event("PLAYER_REGEN_DISABLED")
sim.spell, current, original, name = rush, 101, 202, "Rush"
sim.event("TRAIT_CONFIG_UPDATED", 10)
sim.flush()
expect(W.burst, surge, "selection deferred")
sim.combat = false
sim.event("PLAYER_REGEN_ENABLED")
expect(icon.texture, 202, "after combat")
expect(label.text, "Rush", "name after combat")
bindings("ACTIONBUTTON1")

env.SlashCmdList.WINGBINDS()
local hiddenReads = burstReads
sim.spell, current, original, name = surge, 202, 101, "Surge"
sim.event("TRAIT_CONFIG_UPDATED", 10)
sim.flush()
expect(burstReads, hiddenReads, "hidden editor")
env.SlashCmdList.WINGBINDS()
expect(icon.texture, 101, "reopen")
expect(label.text, "Surge", "reopen name")
expect(ordinary.texture, 301, "ordinary icon")
sim.state("ground")
expect(next(sim.overrides), nil, "landing")
expect(W.db.keys.burst1, "1", "saved primary")
expect(W.db.keys.burst2, "Q", "saved secondary")
expect(W.db.keys.ascent1, "SHIFT-BUTTON4", "saved mouse chord")
assert(failed == 0, failed .. " of " .. checks .. " checks failed")
print(checks .. " burst checks passed on " .. _VERSION)
