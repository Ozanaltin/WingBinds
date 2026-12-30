local _, W = ...

local panel, cover, pending, status, hint, pause, undo, reset
local cells, rows = {}, {}
local lastState, notice, noticeUntil

local C = {
    bg       = {0.036, 0.059, 0.094},
    head     = {0.066, 0.119, 0.177},
    row      = {0.063, 0.093, 0.135},
    line     = {0.16, 0.226, 0.295},
    text     = {0.94, 0.97, 1},
    soft     = {0.66, 0.74, 0.82},
    quiet    = {0.49, 0.59, 0.69},
    mint     = {0.41, 0.91, 0.83},
    dim      = {0.10, 0.16, 0.216},
    key      = {0.107, 0.21, 0.269},
    outline  = {0.19, 0.41, 0.46},
    hover    = {0.12, 0.31, 0.355},
    gold     = {1, 0.78, 0.40},
    positive = {0.055, 0.33, 0.32},
}

local function at(region, parent, x, y, width, height)
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    region:SetSize(width, height)
    return region
end

local function fill(tex, color, alpha)
    tex:SetColorTexture(color[1], color[2], color[3], alpha or 1)
end

local function rect(parent, x, y, w, h, color, layer)
    local t = at(parent:CreateTexture(nil, layer or "BACKGROUND"), parent, x, y, w, h)
    fill(t, color)
    return t
end

local function label(parent, x, y, w, h, text, size, color, align)
    local f = at(parent:CreateFontString(nil, "OVERLAY", "GameFontNormal"), parent, x, y, w, h)
    f:SetFont(STANDARD_TEXT_FONT, size)
    f:SetJustifyH(align or "LEFT")
    f:SetJustifyV("MIDDLE")
    f:SetWordWrap(false)
    f:SetTextColor(unpack(color))
    f:SetText(text)
    return f
end

local function paint(b)
    local active = b:IsEnabled()
    local highlighted = active and b.hot
    local style = b.style
    fill(b.edge, highlighted and C.mint or (style == "key" and C.outline or C.line))
    fill(b.face, highlighted and C.hover or C[style])
    local color = (style == "key" and C.mint) or (style == "row" and C.quiet) or C.text
    b.caption:SetTextColor(unpack(highlighted and C.text or color))
    b:SetAlpha(active and 1 or 0.45)
end

local function button(parent, x, y, w, h, text, callback, style)
    local b = at(CreateFrame("Button", nil, parent), parent, x, y, w, h)
    b.style = style or "dim"
    b.edge = rect(b, 0, 0, w, h, C.line)
    b.face = rect(b, 1, 1, w - 2, h - 2, C.dim, "BORDER")
    b.caption = label(b, 4, 0, w - 8, h, text, 13, C.text, "CENTER")
    b:SetScript("OnClick", callback)
    b:SetScript("OnEnter", function(self)
        self.hot = true
        paint(self)
        if self.tooltip then self:tooltip() end
    end)
    b:SetScript("OnLeave", function(self)
        self.hot = false
        paint(self)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    b:SetScript("OnDisable", paint)
    b:SetScript("OnEnable", paint)
    paint(b)
    return b
end

local function icon(parent, x, y, size)
    rect(parent, x - 1, y - 1, size + 2, size + 2, C.line, "BORDER")
    local t = at(parent:CreateTexture(nil, "ARTWORK"), parent, x, y, size, size)
    t:SetTexCoord(0.075, 0.925, 0.075, 0.925)
    return t
end

local function spellName(action)
    local id = W.Spell(action)
    return C_Spell.GetSpellName(id) or (id == 418592 and "Lightning Rush") or action.name
end

local function slotTitle(slot)
    return spellName(W.owner[slot]) .. (slot:sub(-1) == "1" and "  /  Primary" or "  /  Secondary")
end

local function display(key)
    if not key then return "+ Bind" end
    local s = key:gsub("ALT%-", "Alt+"):gsub("CTRL%-", "Ctrl+"):gsub("SHIFT%-", "Shift+")
    s = s:gsub("MOUSEWHEELUP", "Wheel Up"):gsub("MOUSEWHEELDOWN", "Wheel Down")
    s = s:gsub("BUTTON(%d+)", "Mouse %1"):gsub("NUMPAD", "Num ")
    return s
end

local function keyTooltip(self)
    if pending or InCombatLockdown() then return end
    local key = W.db.keys[self.slot]
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(slotTitle(self.slot))
    if key then
        GameTooltip:AddLine(display(key), unpack(C.mint))
        local action = GetBindingAction(key, false)
        if action and action ~= "" then
            local normal = _G["BINDING_NAME_" .. action] or action
            GameTooltip:AddLine("Normal binding: " .. normal, C.soft[1], C.soft[2], C.soft[3], true)
        end
        GameTooltip:AddLine("Click to change. Right-click to clear.", unpack(C.text))
    else
        GameTooltip:AddLine("Click to assign a key or mouse button.", unpack(C.text))
    end
    GameTooltip:Show()
end

local function updateStatus(force)
    local state = InCombatLockdown() and "Combat" or
        not W.db.enabled and "Paused" or not next(W.db.keys) and "No keys" or
        W.InFlight() and "In flight" or "Ready"
    if not force and lastState == state then return end
    lastState = state
    local ready = state == "Ready" or state == "In flight"
    status:SetTextColor(unpack(ready and C.mint or C.gold))
    status:SetText(state)
    local messages = {
        Combat = "Editing unlocks when combat ends.",
        Paused = "Your regular keys stay active during flight.",
        ["No keys"] = "Choose a slot below to add your first flight key.",
        ["In flight"] = "Flight keys are active. Land to restore your regular keys.",
        Ready = "Flight keys activate when you take off on a Skyriding mount.",
    }
    hint:SetText(ready and notice or messages[state])
end

local function refreshAbility(row)
    local action = row.action
    local texture, original = C_Spell.GetSpellTexture(W.Spell(action))
    -- The editor describes the selected skill. Its override can still be
    -- showing the previous skill while a Skyriding change settles.
    if action.alternate and original and original ~= 0 then texture = original end
    row.name:SetText(spellName(action))
    row.icon:SetTexture(texture or 134400)
end

function W.RefreshBurst()
    if panel and panel:IsShown() then refreshAbility(rows.burst) end
end

function W.Refresh()
    if not panel or not panel:IsShown() then return end
    local unlocked = not InCombatLockdown()
    pause:SetEnabled(unlocked)
    pause.caption:SetText(W.db.enabled and "Pause" or "Resume")
    reset:SetEnabled(unlocked)
    undo:SetEnabled(unlocked and W.CanUndo())
    for _, action in ipairs(W.actions) do
        refreshAbility(rows[action.id])
    end
    for slot, b in pairs(cells) do
        local key = W.db.keys[slot]
        b.style = key and "key" or "row"
        b.caption:SetText(display(key))
        b.caption:SetFont(STANDARD_TEXT_FONT, key and 15 or 13)
        if b.caption:IsTruncated() then b.caption:SetFont(STANDARD_TEXT_FONT, 12) end
        if b.caption:IsTruncated() and key then
            local short = display(key):gsub("Ctrl%+", "C+"):gsub("Shift%+", "S+"):gsub("Alt%+", "A+")
            b.caption:SetText((short:gsub("Mouse ", "M"):gsub("Wheel ", "W ")))
        end
        b:SetEnabled(unlocked)
        paint(b)
    end
    updateStatus(true)
end

local function feedback(text)
    notice, noticeUntil = text, GetTime() + 3.5
    W.Refresh()
end

function W.CancelCapture()
    pending = nil
    if cover then cover:Hide() end
end

local function showPrompt(data, title, message, accept)
    if InCombatLockdown() then return end
    GameTooltip:Hide()
    pending = data
    pending.expires = GetTime() + 20
    cover.title:SetText(title)
    cover.body:SetText(message)
    cover.keys:SetShown(not accept)
    cover.cancel:SetShown(not not accept)
    cover.accept:SetShown(not not accept)
    cover.accept.caption:SetText(accept or "")
    cover:Show()
end

local function change(slot, key)
    W.CancelCapture()
    if InCombatLockdown() then return end
    local keys, other = W.Propose(slot, key)
    if other then
        local old = W.db.keys[slot]
        local question = display(key) .. " is assigned to " .. slotTitle(other) .. ".\n" ..
            (old and ("Swap it with " .. display(old) .. " on " .. slotTitle(slot) .. "?") or
                ("Move this key to " .. slotTitle(slot) .. "?"))
        showPrompt({ keys = keys }, "Key already in use", question, old and "Swap" or "Move")
    elseif W.Commit(keys) then
        feedback(key and (spellName(W.owner[slot]) .. " bound to " .. display(key) .. ".") or
            ("Cleared " .. slotTitle(slot) .. "."))
    else
        W.Refresh()
    end
end

local function onSlot(self, mouse)
    if InCombatLockdown() then return end
    if mouse == "RightButton" then
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        change(self.slot, nil)
    else
        showPrompt({ slot = self.slot }, slotTitle(self.slot),
            "Press a key, use a middle or side button, or scroll.\nYou can hold Shift, Ctrl, or Alt.")
    end
end

local function capture(raw, mouseDown)
    if not pending or not pending.slot then return end
    if InCombatLockdown() then W.CancelCapture() return end
    if raw == "BACKSPACE" then change(pending.slot, nil) return end
    if pending.button then return end
    local key, unsupported = W.CaptureKey(raw)
    if unsupported then
        cover.body:SetText("Unsupported shortcut. Try again with only Shift, Ctrl or Alt.")
    elseif key and mouseDown then
        -- Remember modifiers at press time, but keep the cover up until release.
        pending.button, pending.key = raw, key
    elseif key then
        change(pending.slot, key)
    end
end

local function buildCover()
    -- Consume keyboard and mouse events only during the short capture/confirm step.
    -- No secure action button is ever used as a keyboard listener.
    cover = CreateFrame("Frame", nil, panel)
    cover:Hide()
    cover:SetFrameStrata("FULLSCREEN_DIALOG")
    cover:SetFrameLevel(300)
    cover:SetAllPoints(UIParent)
    cover:EnableKeyboard(true)
    cover:EnableMouse(true)
    cover:EnableMouseWheel(true)
    local dim = cover:CreateTexture(nil, "BACKGROUND")
    dim:SetAllPoints(panel)
    fill(dim, C.bg, 0.89)
    local box = CreateFrame("Frame", nil, cover)
    box:SetSize(494, 176)
    box:SetPoint("CENTER", panel, "CENTER")
    rect(box, 0, 0, 494, 176, C.outline)
    rect(box, 1, 1, 492, 174, C.head, "BORDER")
    rect(box, 0, 0, 494, 2, C.mint, "ARTWORK")
    cover.title = label(box, 12, 14, 470, 34, "", 19, C.mint, "CENTER")
    cover.body = label(box, 12, 52, 470, 56, "", 14, C.text, "CENTER")
    cover.body:SetWordWrap(true)
    cover.body:SetSpacing(5)
    cover.keys = label(box, 10, 121, 474, 32, "Esc or left-click to cancel     /     Backspace to clear", 13, C.soft, "CENTER")
    cover.cancel = button(box, 133, 122, 106, 34, "Cancel", W.CancelCapture)
    cover.accept = button(box, 255, 122, 106, 34, "", function()
        local proposal = pending
        W.CancelCapture()
        if proposal and W.Commit(proposal.keys) then
            feedback(proposal.reset and "Starting layout restored." or "Flight keys updated.")
        end
    end, "positive")
    cover:SetScript("OnKeyDown", function(_, key)
        if key == "ESCAPE" then W.CancelCapture() else capture(key) end
    end)
    cover:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" and button ~= "RightButton" then capture(button, true) end
    end)
    cover:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" or button == "RightButton" then
            W.CancelCapture()
        elseif pending and pending.button == button then
            change(pending.slot, pending.key)
        end
    end)
    cover:SetScript("OnMouseWheel", function(_, delta)
        if delta ~= 0 then capture(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end
    end)
end

local function buildPanel()
    panel = CreateFrame("Frame", "WingBindsEditor", UIParent)
    panel:Hide()
    panel:SetSize(618, 506)
    panel:SetPoint("CENTER")
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
    panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    table.insert(UISpecialFrames, "WingBindsEditor")

    rect(panel, 0, 0, 618, 506, C.line)
    rect(panel, 1, 1, 616, 504, C.bg, "BORDER")
    rect(panel, 1, 1, 616, 76, C.head, "ARTWORK")
    rect(panel, 1, 1, 616, 2, C.mint, "OVERLAY")
    local logo = icon(panel, 23, 19, 40)
    logo:SetDrawLayer("OVERLAY")
    logo:SetTexture(C_Spell.GetSpellTexture(372610) or 134400)
    label(panel, 77, 12, 300, 31, "WingBinds", 23, C.text)
    label(panel, 78, 42, 330, 19, "Skyriding   /   Account-wide", 13, C.soft)
    pause = button(panel, 454, 22, 92, 32, "Pause", function()
        W.Toggle()
        notice = nil
        W.Refresh()
    end)
    button(panel, 558, 22, 36, 32, "X", function() panel:Hide() end)

    status = label(panel, 24, 81, 88, 32, "", 14, C.mint)
    hint = label(panel, 112, 81, 488, 32, "", 13, C.soft)
    rect(panel, 24, 117, 570, 1, C.line, "ARTWORK")
    label(panel, 32, 122, 248, 29, "ABILITY", 11, C.soft)
    label(panel, 294, 122, 144, 29, "PRIMARY", 11, C.soft, "CENTER")
    label(panel, 448, 122, 144, 29, "SECONDARY", 11, C.soft, "CENTER")
    for i, action in ipairs(W.actions) do
        local y = 152 + (i - 1) * 51
        rect(panel, 22, y, 574, 47, C.row, "ARTWORK")
        local row = { action = action }
        rows[action.id] = row
        row.icon = icon(panel, 32, y + 7, 33)
        row.icon:SetDrawLayer("OVERLAY")
        row.name = label(panel, 77, y + (action.alternate and 3 or 11), 211, 24, "", 15, C.text)
        if action.alternate then
            label(panel, 77, y + 24, 211, 18, "Follows Skyriding skills", 12, C.soft)
        end
        for column = 1, 2 do
            local b = button(panel, 294 + (column - 1) * 154, y + 6, 144, 35, "", onSlot)
            b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            b.slot, b.tooltip = action.id .. column, keyTooltip
            cells[b.slot] = b
        end
    end
    label(panel, 24, 409, 570, 29, "Click a slot to bind a key or mouse button. Right-click to clear.", 13, C.soft)
    rect(panel, 24, 443, 570, 1, C.line, "ARTWORK")
    reset = button(panel, 24, 457, 142, 33, "Restore defaults", function()
        showPrompt({ keys = W.Defaults(), reset = true }, "Restore the starting layout?",
            "Use 4, 2, 1, R and 5 as your primary keys.\nThis also clears all secondary keys.", "Restore")
    end)
    undo = button(panel, 176, 457, 84, 33, "Undo", function()
        if W.Undo() then feedback("Last change undone.") end
    end)
    button(panel, 484, 457, 110, 33, "Done", function() panel:Hide() end, "positive")
    buildCover()
    panel:SetScript("OnHide", function(self)
        self:StopMovingOrSizing()
        W.CancelCapture()
        notice = nil
    end)
    panel:SetScript("OnShow", function() W.SyncSkill(); W.Refresh() end)
    -- Only the visible panel needs a status line. Flight overrides have no
    -- OnUpdate handler, timers, or combat-log listener.
    local elapsed = 0
    panel:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.2 then return end
        elapsed = 0
        local now = GetTime()
        if pending and now >= pending.expires then W.CancelCapture() end
        if notice and now >= noticeUntil then
            notice = nil
            updateStatus(true)
        else
            updateStatus(false)
        end
    end)
end

local function open()
    if not panel then buildPanel() end
    panel:Show()
    panel:Raise()
end

function W.RegisterEditor()
    SLASH_WINGBINDS1, SLASH_WINGBINDS2 = "/wingbinds", "/skybind"
    SlashCmdList.WINGBINDS = function()
        if panel and panel:IsShown() then panel:Hide() else open() end
    end

    local page = CreateFrame("Frame")
    page.name = "WingBinds"
    label(page, 20, 16, 420, 34, "WingBinds", 23, C.text)
    label(page, 20, 58, 520, 25, "Edit your Skyriding keys here or type /wingbinds.", 14, C.text)
    label(page, 20, 85, 540, 25, "Changes apply immediately outside combat and carry across characters.", 13, C.soft)
    local launch = at(CreateFrame("Button", nil, page, "UIPanelButtonTemplate"), page, 20, 159, 205, 32)
    launch:SetText("Open binding editor")
    launch:SetScript("OnClick", function()
        if InCombatLockdown() then
            print("|cff70e0ddWingBinds|r Editing is available after combat.")
            return
        end
        if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
        C_Timer.After(0, open)
    end)
    Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(page, page.name))
end
