-- Minimal Retail UI double. Each call loads a fresh addon and a private set
-- of globals. This exercises Lua callbacks, not the client's secure sandbox.
return function(db)
    local sim = { frames = {}, timers = {}, overrides = {}, writes = 0, installs = 0,
        drivers = 0, bindings = {} }
    local env = {
        WingBindsDB = db, UIParent = {}, UISpecialFrames = {}, SlashCmdList = {},
        Settings = { RegisterCanvasLayoutCategory = function() return {} end,
                     RegisterAddOnCategory = function() end },
        InCombatLockdown = function() return sim.combat end,
        C_Timer = { After = function(_, fn) table.insert(sim.timers, fn) end },
        GetActionInfo = function(slot)
            if slot == sim.slot then return "spell", sim.spell end
        end,
        unpack = unpack or table.unpack,
    }
    setmetatable(env, { __index = _G })
    env._G = env
    local frame = {}
    local function widget()
        return setmetatable({ attrs = {}, scripts = {}, events = {}, shown = true,
            enabled = true }, { __index = frame })
    end
    function env.CreateFrame(_, name, _, template)
        local f = widget()
        f.name, f.template = name, template
        if name then env[name] = f end
        table.insert(sim.frames, f)
        return f
    end
    for method in string.gmatch([[
        SetSize SetPoint SetColorTexture SetFont SetJustifyH SetJustifyV SetWordWrap
        SetTextColor SetAlpha SetTexCoord SetDrawLayer RegisterForClicks SetFrameStrata
        SetFrameLevel SetAllPoints EnableKeyboard EnableMouse EnableMouseWheel SetSpacing
        SetClampedToScreen SetMovable RegisterForDrag StopMovingOrSizing Raise
    ]], "%S+") do frame[method] = function() end end
    sim.regions = {}
    function frame:CreateTexture()
        local region = widget()
        table.insert(sim.regions, region)
        return region
    end
    frame.CreateFontString = frame.CreateTexture
    function frame:GetName() return self.name end
    function frame:SetText(value) self.text = value end
    function frame:SetTexture(value) self.texture = value end
    function frame:IsTruncated() return false end
    function frame:IsEnabled() return self.enabled end
    function frame:SetEnabled(value) self.enabled = value end
    function frame:IsShown() return self.shown end
    function frame:SetShown(value)
        if value then self:Show() else self:Hide() end
    end
    function frame:SetScript(key, fn) self.scripts[key] = fn end
    function frame:RegisterEvent(key) self.events[key] = true end
    function frame:UnregisterEvent(key) self.events[key] = nil end
    function frame:Show()
        if self.shown then return end
        self.shown = true
        if self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    function frame:Hide()
        if not self.shown then return end
        self.shown = false
        if self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    function frame:GetAttribute(key) return self.attrs[key] end
    function frame:SetAttribute(key, value)
        assert(not sim.combat, "attribute write in combat")
        sim.writes = sim.writes + 1
        self.attrs[key] = value
    end
    function frame:ClearBindings() sim.overrides = {} end
    function frame:SetBinding(priority, key, command)
        assert(priority)
        table.insert(sim.bindings, { key = key, command = command })
        sim.overrides[key] = command
    end
    function frame:SetBindingClick(priority, key, name, button)
        self:SetBinding(priority, key, "CLICK " .. name .. ":" .. button)
    end
    local function run(f, snippet)
        sim.installs = sim.installs + 1
        assert((loadstring or load)("local self = ...\n" .. snippet))(f)
    end
    function frame:Execute(snippet)
        assert(not sim.combat, "insecure Execute in combat")
        run(self, snippet)
    end
    function env.RegisterStateDriver(f, state, condition)
        assert(not sim.combat, "driver registration in combat")
        sim.drivers = sim.drivers + 1
        sim.condition = condition
        function sim.state(value)
            if f.attrs["state-" .. state] == value then return end
            f.attrs["state-" .. state] = value
            run(f, f.attrs["_onstate-" .. state])
        end
        -- Retail resolves the condition on registration, even in midair.
        sim.state(sim.initialState or "ground")
    end
    function sim.event(event, ...)
        for _, f in ipairs(sim.frames) do
            if f.events[event] then f.scripts.OnEvent(f, event, ...) end
        end
    end
    function sim.flush()
        local timers = sim.timers
        sim.timers = {}
        for _, fn in ipairs(timers) do fn() end
    end
    sim.env, sim.W = env, {}
    for file in io.lines("WingBinds/WingBinds.toc") do
        local path = file:match("^(%S+%.lua)%s*$")
        if path then
            local chunk = assert(loadfile("WingBinds/" .. path, "t", env))
            if setfenv then setfenv(chunk, env) end
            chunk("WingBinds", sim.W)
        end
    end
    return sim
end
