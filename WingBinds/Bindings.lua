local _, W = ...

-- Stable slot IDs keep saved layouts independent of presentation order.
W.actions = {
    { id = "ascent",  spell = 372610, name = "Skyward Ascent", primary = "4" },
    { id = "forward", spell = 372608, name = "Surge Forward",  primary = "2" },
    { id = "burst",   spell = 361584, name = "Whirling Surge", primary = "1", alternate = 418592 },
    { id = "wind",    spell = 425782, name = "Second Wind",    primary = "R" },
    { id = "halt",    spell = 403092, name = "Aerial Halt",    primary = "5" },
}
W.slots, W.owner = {}, {}
for _, action in ipairs(W.actions) do
    for column = 1, 2 do
        local slot = action.id .. column
        W.slots[#W.slots + 1] = slot
        W.owner[slot] = action
    end
end

local ignored = {
    LALT = true, RALT = true, ALT = true, LCTRL = true, RCTRL = true, CTRL = true,
    LSHIFT = true, RSHIFT = true, SHIFT = true, LMETA = true, RMETA = true,
    UNKNOWN = true, ESCAPE = true, BUTTON1 = true, BUTTON2 = true,
    LEFTBUTTON = true, RIGHTBUTTON = true, BACKSPACE = true,
}
local function validBase(key)
    if type(key) ~= "string" or key == "" or ignored[key] then return false end
    if key:find("[%s%c|]") or #key > 32 or (key ~= "-" and key:find("-", 1, true)) then return false end
    return true
end

-- Use a single modifier order so that pressing modifiers in a different order
-- cannot create two slots for the same physical shortcut.
local function chord(base, alt, ctrl, shift)
    return (alt and "ALT-" or "") .. (ctrl and "CTRL-" or "") ..
        (shift and "SHIFT-" or "") .. base
end

local function normalize(key)
    if type(key) ~= "string" then return nil end
    key = key:upper()
    local mods = {}
    while true do
        local mod, rest = key:match("^(%u+)%-(.*)$")
        if not mod then break end
        if (mod ~= "CTRL" and mod ~= "SHIFT" and mod ~= "ALT") or mods[mod] then return nil end
        mods[mod], key = true, rest
    end
    if validBase(key) then return chord(key, mods.ALT, mods.CTRL, mods.SHIFT) end
end

function W.CaptureKey(raw)
    local base = GetConvertedKeyOrButton and GetConvertedKeyOrButton(raw) or raw
    if base == "MiddleButton" then base = "BUTTON3" end
    base = base:upper()
    if base == "META" or not validBase(base) then return nil end
    if IsKeyPressIgnoredForBinding and IsKeyPressIgnoredForBinding(base) then
        return nil
    end
    -- Never retry an unsupported chord (e.g. Meta+Q) with fewer modifiers.
    if CreateKeyChordStringUsingMetaKeyState then
        local native = normalize(CreateKeyChordStringUsingMetaKeyState(base))
        return native, not native
    end
    if IsMetaKeyDown and IsMetaKeyDown() then return nil, true end
    return chord(base, IsAltKeyDown(), IsControlKeyDown(), IsShiftKeyDown())
end

function W.Defaults()
    local keys = {}
    for _, action in ipairs(W.actions) do keys[action.id .. 1] = action.primary end
    return keys
end

local function copyKeys(src)
    local keys, seen = {}, {}
    for _, slot in ipairs(W.slots) do
        local key = normalize(src[slot])
        if key and not seen[key] then
            keys[slot], seen[key] = key, true
        end
    end
    return keys
end

local history = {}
function W.Load()
    local db = type(WingBindsDB) == "table" and WingBindsDB or {}
    -- An empty table is an intentional all-unbound layout.
    W.db = {
        enabled = db.enabled ~= false,
        keys = type(db.keys) == "table" and copyKeys(db.keys) or W.Defaults(),
    }
    WingBindsDB = W.db
end

-- A duplicate is only a proposal. Nothing changes until the user accepts it.
function W.Propose(slot, key)
    if not W.owner[slot] then return nil end
    local keys = copyKeys(W.db.keys)
    if keys[slot] == key then return nil end
    local other
    if key then
        for _, candidate in ipairs(W.slots) do
            if keys[candidate] == key then
                other = candidate
                keys[other] = keys[slot]
                break
            end
        end
    end
    keys[slot] = key
    return keys, other
end

function W.Commit(keys)
    if InCombatLockdown() or not keys then return false end
    history[#history + 1] = W.db.keys
    if #history > 20 then table.remove(history, 1) end
    W.db.keys = copyKeys(keys)
    W.Apply()
    return true
end

function W.CanUndo() return #history > 0 end

function W.Undo()
    if InCombatLockdown() or not W.CanUndo() then return false end
    W.db.keys = table.remove(history)
    W.Apply()
    return true
end

function W.Toggle()
    if InCombatLockdown() then return end
    W.db.enabled = not W.db.enabled
    W.Apply()
end
