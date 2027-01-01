local _, W = ...

-- Only this frame owns overrides. Blizzard evaluates the flight condition
-- even in combat. The same snippet runs explicitly after an in-flight edit.
local flight, buttons = nil, {}
local condition = "[vehicleui][possessbar][overridebar] ground; [bonusbar:5,flying] air; ground"
local install = [[
    self:ClearBindings()
    if self:GetAttribute("armed") and self:GetAttribute("state-wingflight") == "air" then
        for i = 1, self:GetAttribute("slots") do
            local key = self:GetAttribute("key" .. i)
            if key then
                local target = self:GetAttribute("target" .. i)
                local native = self:GetAttribute("nativeBurst")
                if target == "WingBindsCast_burst" and native then
                    self:SetBinding(true, key, native)
                else
                    self:SetBindingClick(true, key, target, "LeftButton")
                end
            end
        end
    end
]]

-- Read only the Skyriding tree. Choice spells differ from castable spells.
local cast = { [447981]=361584, [447982]=418592, [361584]=361584, [418592]=418592 }
local cachedConfig, cachedNode, retryPending
local function readChoice()
    local t = C_Traits
    local config = t.GetConfigIDBySystemID(1)
    if not config then return end
    if cachedConfig ~= config then cachedConfig, cachedNode, retryPending = config, nil, nil end
    local function inspect(id)
        local node = t.GetNodeInfo(config, id)
        if not node then return end
        local committed = node.entryIDsWithCommittedRanks
        local selected = committed and committed[1]
        if not selected and node.activeEntry then selected = node.activeEntry.entryID end
        if not selected then return end
        local entry = t.GetEntryInfo(config, selected)
        local def = entry and entry.definitionID and t.GetDefinitionInfo(entry.definitionID)
        local spell = def and (cast[def.spellID] or cast[def.overriddenSpellID])
        if spell then cachedNode, retryPending = id, nil; return spell end
    end
    -- A node can stop resolving even when the config ID stays the same.
    -- Keep probing it during a gap, but share one delayed tree retry.
    if cachedNode then
        local spell = inspect(cachedNode)
        if spell or retryPending then return spell end
    end
    local info = t.GetConfigInfo(config)
    for _, tree in ipairs(info and info.treeIDs or {}) do
        for _, id in ipairs(t.GetTreeNodes(tree) or {}) do
            local spell = id ~= cachedNode and inspect(id)
            if spell then return spell end
        end
    end
    if cachedNode then retryPending = true end
end

local function resolveBurst()
    if C_Traits then
        local ok, selected = pcall(readChoice)
        if ok and selected then return selected end
    end
    local base, rush = 361584, 418592
    local override = C_Spell.GetOverrideSpell(base)
    if issecretvalue and issecretvalue(override) then return W.burst or base end
    if override == rush then return rush end
    local hasRush, hasBase = C_SpellBook.IsSpellKnown(rush), C_SpellBook.IsSpellKnown(base)
    if issecretvalue and (issecretvalue(hasRush) or issecretvalue(hasBase)) then return W.burst or base end
    if hasRush and not hasBase then return rush end
    return base
end

function W.Spell(action)
    if action.alternate then return W.burst or action.spell end
    return action.spell
end

-- The Skyriding bonus page starts at 121. Follow the actual burst slot.
local function updateNative()
    if not GetActionInfo then return end
    local slot
    for i = 1, 12 do
        local kind, id = GetActionInfo(120 + i)
        if not (issecretvalue and (issecretvalue(kind) or issecretvalue(id)))
            and kind == "spell" and (id == 418592 or id == 361584) then
            -- Prefer the selected skill if both IDs appear. Keep the first
            -- native candidate if the page only reports the other ID.
            if id == W.burst then
                slot = i
                break
            end
            slot = slot or i
        end
    end
    local command = slot and "ACTIONBUTTON" .. slot
    if flight:GetAttribute("nativeBurst") ~= command then
        flight:SetAttribute("nativeBurst", command)
        return true
    end
end

local function syncNative()
    if flight and not InCombatLockdown() and updateNative() then
        flight:Execute(install)
    end
end

local function setup()
    flight = CreateFrame("Frame", "WingBindsFlightOwner", UIParent, "SecureHandlerStateTemplate")
    for _, action in ipairs(W.actions) do
        -- The identity is the ability, never a user-entered key.
        local name = "WingBindsCast_" .. action.id
        local button = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
        button:RegisterForClicks("AnyDown", "AnyUp")
        button:SetAttribute("type", "spell")
        button:SetAttribute("spell", W.Spell(action))
        buttons[action.id] = button
    end
    flight:SetAttribute("slots", #W.slots)
    for i, slot in ipairs(W.slots) do
        flight:SetAttribute("target" .. i, buttons[W.owner[slot].id]:GetName())
    end
    flight:SetAttribute("_onstate-wingflight", install)
end

function W.InFlight()
    return flight and flight:GetAttribute("state-wingflight") == "air" or false
end

function W.Apply()
    if InCombatLockdown() then return end
    local initial = not flight
    if initial then setup() end
    flight:SetAttribute("armed", W.db.enabled)
    for i, slot in ipairs(W.slots) do
        flight:SetAttribute("key" .. i, W.db.keys[slot])
    end
    updateNative()
    -- Registration evaluates the state immediately, including on an airborne
    -- reload. Give the first pass the complete layout and native command.
    if initial then
        RegisterStateDriver(flight, "wingflight", condition)
    else
        flight:Execute(install)
    end
end

local afterCommit
local function refreshSpell(delayed)
    if InCombatLockdown() then return end
    local nextSpell = resolveBurst()
    if retryPending then
        if delayed then retryPending = nil else afterCommit() end
    end
    if nextSpell ~= W.burst then
        W.burst = nextSpell
        if buttons.burst then buttons.burst:SetAttribute("spell", nextSpell) end
    end
    syncNative()
    -- Spell data can catch up after the trait ID has already changed.
    if W.RefreshBurst then W.RefreshBurst() end
end

W.SyncSkill = refreshSpell
local queued = false
afterCommit = function()
    if queued then return end
    queued = true
    C_Timer.After(0.25, function()
        queued, retryPending = false, nil
        refreshSpell(true)
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        W.Load()
        refreshSpell()
        W.Apply()
        self:UnregisterEvent(event)
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("PLAYER_MOUNT_DISPLAY_CHANGED")
        self:RegisterEvent("SPELLS_CHANGED")
        self:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
        self:RegisterEvent("TRAIT_CONFIG_UPDATED")
        for _, name in ipairs({"TRAIT_NODE_CHANGED", "TRAIT_NODE_CHANGED_PARTIAL"}) do
            if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(name) then
                self:RegisterEvent(name)
            end
        end
        W.RegisterEditor()
        afterCommit()
    elseif event == "ACTIONBAR_SLOT_CHANGED" then
        local slot = ...
        if not slot or slot == 0 or (slot >= 121 and slot <= 132) then syncNative() end
    elseif event == "TRAIT_CONFIG_UPDATED" or event == "TRAIT_NODE_CHANGED" or event == "TRAIT_NODE_CHANGED_PARTIAL" then
        if not InCombatLockdown() then
            if event == "TRAIT_CONFIG_UPDATED" then refreshSpell() end
            afterCommit()
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        retryPending = nil
        W.CancelCapture()
        W.Refresh()
    else
        refreshSpell()
        -- Reloading while in combat defers secure frame creation until combat ends.
        if not flight then W.Apply() end
        if event == "PLAYER_REGEN_ENABLED" then W.Refresh() end
    end
end)
