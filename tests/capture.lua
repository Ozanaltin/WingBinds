-- Run from the repository root with lua tests/capture.lua (Lua 5.1+).
-- Drive the editor scripts with synthetic events. The client routes real input.
local mock = dofile("tests/wow.lua")
local checks, failed = 0, 0
local function expect(actual, expected, label)
    checks = checks + 1
    if actual ~= expected then
        failed = failed + 1
        print(label .. " expected " .. tostring(expected) .. ", got " .. tostring(actual))
    end
end

local sim = mock({ keys = { burst1 = "1", burst2 = "Q", ascent1 = "SHIFT-BUTTON4" } })
local env, W = sim.env, sim.W
sim.initialState, sim.spell, sim.slot = "air", 418592, 121
env.C_Spell = {
    GetOverrideSpell = function() return sim.spell end,
    GetSpellName = function() end,
    GetSpellTexture = function() return 100 end,
}
env.GameTooltip = { Hide = function() end }
local now, mods = 0, {}
env.GetTime = function() return now end
env.IsAltKeyDown = function() return mods.ALT end
env.IsControlKeyDown = function() return mods.CTRL end
env.IsShiftKeyDown = function() return mods.SHIFT end
env.IsMetaKeyDown = function() return mods.META end

-- Model Retail BindingUtil conversion and modifier order for these inputs.
env.GetConvertedKeyOrButton = function(raw)
    return raw == "MiddleButton" and "BUTTON3" or raw:upper()
end
env.IsKeyPressIgnoredForBinding = function(key)
    return key == "LSHIFT" or key == "META" or key == "BUTTON1" or key == "BUTTON2"
end
env.CreateKeyChordStringUsingMetaKeyState = function(key)
    local prefix = ""
    for _, name in ipairs({ "ALT", "CTRL", "SHIFT", "META" }) do
        if mods[name] then prefix = prefix .. name .. "-" end
    end
    return prefix .. key
end

sim.event("PLAYER_LOGIN")
sim.flush()
env.SlashCmdList.WINGBINDS()
local cover, slot, undo
for _, f in ipairs(sim.frames) do
    if f.scripts.OnMouseWheel then cover = f end
    if f.slot == "burst2" then slot = f end
    if f.caption and f.caption.text == "Undo" then undo = f end
end
local function click(b) b.scripts.OnClick(b, "LeftButton") end
local function input(event, value)
    if cover:IsShown() and cover.scripts[event] then cover.scripts[event](cover, value) end
end
local function unchanged(label)
    expect(W.db.keys.burst2, "Q", label .. " saved key")
    expect(sim.overrides.Q, "ACTIONBUTTON1", label .. " override")
    expect(W.CanUndo(), false, label .. " undo history")
end

-- Releasing Ctrl first must not silently bind unmodified Mouse 5.
click(slot)
mods = { CTRL = true }
input("OnMouseDown", "Button5")
unchanged("before release")
mods = {}
input("OnMouseUp", "Button5")
expect(W.db.keys.burst2, "CTRL-BUTTON5", "modifier at press")
expect(slot.caption.text, "Ctrl+Mouse 5", "instant caption")
expect(sim.overrides["CTRL-BUTTON5"], "ACTIONBUTTON1", "active chord")
expect(sim.overrides.BUTTON5, nil, "plain mouse remains free")
expect(sim.overrides.Q, nil, "previous key released")
expect(sim.overrides["1"], "ACTIONBUTTON1", "primary preserved")
click(undo)
unchanged("undo")

-- Releasing Shift first must still offer the duplicate swap.
click(slot)
mods = { SHIFT = true }
input("OnKeyDown", "LSHIFT")
input("OnMouseDown", "Button4")
mods = {}
input("OnMouseUp", "Button4")
expect(cover.accept.caption.text, "Swap", "duplicate prompt")
unchanged("proposal")
input("OnKeyDown", "ESCAPE")
if W.CanUndo() then click(undo) end
unchanged("cancel")

click(slot)
mods = { SHIFT = true }
input("OnMouseDown", "Button4")
input("OnMouseUp", "Button4")
click(cover.accept)
expect(sim.overrides["SHIFT-BUTTON4"], "ACTIONBUTTON1", "confirmed swap")
expect(sim.overrides.Q, "CLICK WingBindsCast_ascent:LeftButton", "swapped Q")
click(undo)
unchanged("undo swap")

-- A modifier pressed after the mouse button is not part of the shortcut.
click(slot)
mods = {}
input("OnMouseDown", "MiddleButton")
input("OnMouseDown", "Button4")
input("OnMouseUp", "Button4")
expect(cover:IsShown(), true, "ignore overlapping button")
mods = { ALT = true }
input("OnMouseUp", "MiddleButton")
expect(W.db.keys.burst2, "BUTTON3", "middle at press")
click(undo)

-- Unsupported Meta must never turn into a different flight shortcut.
for _, event in ipairs({ "OnKeyDown", "OnMouseWheel", "OnMouseDown" }) do
    click(slot)
    mods = { CTRL = true, META = true }
    input(event, event == "OnKeyDown" and "Z" or event == "OnMouseWheel" and 1 or "Button5")
    mods = {}
    if event == "OnMouseDown" then input("OnMouseUp", "Button5") end
    expect(cover:IsShown(), true, event .. " retry")
    expect(cover.body.text:find("Unsupported", 1, true), 1, event .. " feedback")
    unchanged(event)
    input("OnKeyDown", "ESCAPE")
    if W.CanUndo() then click(undo) end
end

-- Interrupting a press invalidates its release even after opening a new prompt.
click(slot)
input("OnMouseDown", "Button5")
sim.combat = true
sim.event("PLAYER_REGEN_DISABLED")
expect(cover:IsShown(), false, "combat closes capture")
sim.combat = false
sim.event("PLAYER_REGEN_ENABLED")
click(slot)
input("OnMouseUp", "Button5")
unchanged("stale release")
now = 21
env.WingBindsEditor.scripts.OnUpdate(env.WingBindsEditor, 0.3)
expect(cover:IsShown(), false, "timeout")
if W.CanUndo() then click(undo) end

for _, delta in ipairs({ 1, -1 }) do
    click(slot)
    mods = { SHIFT = true, ALT = true, CTRL = true }
    input("OnMouseWheel", delta)
    local key = "ALT-CTRL-SHIFT-MOUSEWHEEL" .. (delta > 0 and "UP" or "DOWN")
    expect(W.db.keys.burst2, key, "wheel order")
    expect(sim.overrides[key], "ACTIONBUTTON1", "wheel applied")
    click(undo)
end
-- Without the conversion helpers, preserve the same modifier policy.
env.GetConvertedKeyOrButton, env.CreateKeyChordStringUsingMetaKeyState = nil, nil
env.IsKeyPressIgnoredForBinding = nil
click(slot)
mods = { META = true }
input("OnKeyDown", "Z")
unchanged("fallback Meta")
mods = { CTRL = true, SHIFT = true }
input("OnMouseDown", "MiddleButton")
mods = {}
input("OnMouseUp", "MiddleButton")
expect(sim.overrides["CTRL-SHIFT-BUTTON3"], "ACTIONBUTTON1", "fallback retry")
click(undo)
unchanged("final")
sim.state("ground")
expect(next(sim.overrides), nil, "landing")
assert(failed == 0, failed .. " of " .. checks .. " checks failed")
print(checks .. " capture checks passed on " .. _VERSION)
