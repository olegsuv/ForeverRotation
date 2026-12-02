-- Small UI kit shared by the Forever addons: a minimap button that sits on the
-- minimap edge (drag to move) and an options page in the game's Options > AddOns
-- (a plain window where the client has no such list).
local ADDON, ns = ...

local UI = {}
ns.UI = UI

local function tryFrame(kind, name, parent, template)
    local ok, f = pcall(CreateFrame, kind, name, parent, template)
    if ok and f then return f end
    return CreateFrame(kind, name, parent)
end

---------------------------------------------------------------------------
-- Minimap button
-- opts = { name, icon, db, angle, title, lines = function() return {...} end,
--          onLeft = fn, onRight = fn }
---------------------------------------------------------------------------
function UI.MinimapButton(opts)
    local db = opts.db
    db.minimapAngle = db.minimapAngle or opts.angle or 200

    local b = CreateFrame("Button", opts.name, Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("AnyUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetTexture(opts.icon)
    icon:SetPoint("TOPLEFT", 7, -6)
    b.icon = icon

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    local function place()
        local a = math.rad(db.minimapAngle)
        local r = (Minimap:GetWidth() / 2) + 5
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
    end

    b:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            db.minimapAngle = math.deg(math.atan2(py / s - my, px / s - mx))
            place()
        end)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        self:UnlockHighlight()
    end)
    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" and opts.onRight then opts.onRight() elseif opts.onLeft then opts.onLeft() end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddDoubleLine(opts.title, "v" .. UI.Version(), nil, nil, nil, 0.6, 0.6, 0.6)
        if opts.lines then
            for _, line in ipairs(opts.lines()) do GameTooltip:AddLine(line, 1, 1, 1) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    function b:UpdateShown()
        if db.minimapHide then self:Hide() else self:Show(); place() end
    end
    b:UpdateShown()
    return b
end

-- the loaded version from the TOC ("dev" for an unpackaged copy)
function UI.Version()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local v = get and get(ADDON, "Version")
    if not v or v == "" or v:find("@", 1, true) then return "dev" end
    return v
end

---------------------------------------------------------------------------
-- Options page: Options > AddOns > <title>, scrolling when it is long. The minimap button, the
-- addons menu and the slash command open the game's options at this page.
---------------------------------------------------------------------------
local Window = {}

local SETTINGS = Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory
    and Settings.OpenToCategory and true or false

-- the page inside the game's options: a canvas with a scroll frame, controls on its child
local function settingsPage(name, title, width)
    local canvas = CreateFrame("Frame")
    canvas.name = title
    canvas.OnCommit = function() end
    canvas.OnDefault = function() end

    local head = canvas:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    head:SetPoint("TOPLEFT", 16, -16)
    head:SetText(title)
    local ver = canvas:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ver:SetPoint("LEFT", head, "RIGHT", 8, -1)
    ver:SetText("v" .. UI.Version())

    local scroll = tryFrame("ScrollFrame", nil, canvas, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 0, -40)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(sf, delta)
        local range = sf:GetVerticalScrollRange() or 0
        sf:SetVerticalScroll(math.max(0, math.min(range, sf:GetVerticalScroll() - delta * 40)))
    end)

    local f = CreateFrame("Frame", name, scroll)
    f:SetSize(width, 100)
    scroll:SetScrollChild(f)
    f.y = -4
    f.width = width
    f.inSettings = true
    f.canvas = canvas

    canvas.OnRefresh = function() f:Refresh() end
    canvas:SetScript("OnShow", function() f:Refresh() end)
    local category = Settings.RegisterCanvasLayoutCategory(canvas, title)
    Settings.RegisterAddOnCategory(category)
    f.category = category
    return f
end

-- the old floating window (clients without the AddOns options list)
local function floatingWindow(name, title, width)
    local ok, f = pcall(CreateFrame, "Frame", name, UIParent, "BasicFrameTemplateWithInset")
    if not ok or not f then
        -- template missing in this client: plain dialog look
        f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
        f:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4)
    end
    f:SetSize(width, 100)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, name) -- Esc closes it

    local t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetPoint("TOP", 0, -6)
    t:SetText(title)

    local v = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    v:SetPoint("BOTTOMRIGHT", -14, 10)
    v:SetText("v" .. UI.Version())
    f.versionText = v

    f.y = -34
    f.width = width
    f:SetScript("OnShow", function(self) self:Refresh() end)
    return f
end

-- width: of the floating window; the options page is wider
function UI.Window(name, title, width)
    local f
    if SETTINGS then
        local ok, page = pcall(settingsPage, name, title, 560)
        if ok then f = page end
    end
    f = f or floatingWindow(name, title, width or 340)
    f.controls = {}
    for k, v in pairs(Window) do f[k] = v end
    return f
end

function Window:Refresh()
    for _, c in ipairs(self.controls) do c:Refresh() end
end

-- open the game's options at this page (close them when it is already showing)
function Window:Toggle()
    if not self.category then
        if self:IsShown() then self:Hide() else self:Show() end
        return
    end
    if SettingsPanel and SettingsPanel:IsShown() and self.canvas:IsVisible() then
        if HideUIPanel then HideUIPanel(SettingsPanel) else SettingsPanel:Hide() end
        return
    end
    local id = self.category.GetID and self.category:GetID() or self.category.ID
    local ok = pcall(Settings.OpenToCategory, id)
    if not ok then print("|cff66ccff" .. tostring(self.canvas.name) .. "|r: Options > AddOns > " .. tostring(self.canvas.name)) end
end

function Window:AddHeader(text)
    local h = self:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetPoint("TOPLEFT", 16, self.y - 4)
    h:SetText(text)
    self.y = self.y - 24
end

-- get() -> bool, set(bool); enabled() optional -> bool (greys out)
function Window:AddCheck(label, get, set, enabled)
    local cb = tryFrame("CheckButton", nil, self, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", 16, self.y)
    for _, k in ipairs({ "Text", "text" }) do
        local r = rawget(cb, k)
        if type(r) == "table" and r.SetText then r:SetText("") end
    end
    local txt = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    txt:SetPoint("TOPLEFT", cb, "TOPRIGHT", 4, -6)
    txt:SetWidth(self.width - 16 - 24 - 4 - 16) -- long labels wrap inside the window
    txt:SetJustifyH("LEFT")
    txt:SetText(label)
    cb:SetScript("OnClick", function(btn)
        set(btn:GetChecked() and true or false)
        self:Refresh()
    end)
    function cb.Refresh()
        cb:SetChecked(get() and true or false)
        local on = not enabled or enabled()
        cb:SetEnabled(on)
        txt:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5)
    end
    self.controls[#self.controls + 1] = cb
    self.y = self.y - math.max(26, math.ceil(txt:GetStringHeight()) + 14)
    return cb
end

-- numeric slider; fmt(value) -> string
function Window:AddSlider(label, min, max, step, get, set, fmt)
    fmt = fmt or function(v) return tostring(v) end
    local title = self:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    title:SetPoint("TOPLEFT", 22, self.y)
    title:SetText(label)
    local value = self:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    value:SetPoint("TOPRIGHT", -22, self.y)

    local s = tryFrame("Slider", nil, self, "BackdropTemplate")
    s:SetOrientation("HORIZONTAL")
    s:SetSize(self.width - 44, 16)
    s:SetPoint("TOPLEFT", 22, self.y - 16)
    if s.SetBackdrop then
        s:SetBackdrop({
            bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
            edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
            tile = true, tileSize = 8, edgeSize = 8,
            insets = { left = 3, right = 3, top = 6, bottom = 6 },
        })
    end
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    if not self.inSettings then
        s:EnableMouseWheel(true)
        s:SetScript("OnMouseWheel", function(sl, delta)
            sl:SetValue(math.max(min, math.min(max, sl:GetValue() + delta * step)))
        end)
    end
    s:SetScript("OnValueChanged", function(sl, v)
        v = math.floor(v / step + 0.5) * step
        value:SetText(fmt(v))
        if not sl.updating then set(v) end
    end)
    function s.Refresh()
        s.updating = true
        s:SetValue(get())
        value:SetText(fmt(get()))
        s.updating = false
    end
    self.controls[#self.controls + 1] = s
    self.y = self.y - 42
    return s
end

-- one or two buttons in a row: AddButtons({ {label, fn}, {label, fn} })
function Window:AddButtons(list)
    local w = (self.width - 32 - (#list - 1) * 8) / #list
    for i, item in ipairs(list) do
        local b = tryFrame("Button", nil, self, "UIPanelButtonTemplate")
        b:SetSize(w, 22)
        b:SetPoint("TOPLEFT", 16 + (i - 1) * (w + 8), self.y)
        b:SetText(item[1])
        b:SetScript("OnClick", item[2])
    end
    self.y = self.y - 30
end

---------------------------------------------------------------------------
-- The other Forever addons: a "Get it" link for the ones you don't have
---------------------------------------------------------------------------
local FAMILY = {
    { name = "ForeverRotation", title = "Forever Rotation", url = "https://www.curseforge.com/wow/addons/forever-rotation",
      notes = "next spell to press, damage numbers on your buttons" },
    { name = "ForeverGear", title = "Forever Gear", url = "https://www.curseforge.com/wow/addons/forever-gear",
      notes = "green arrows on better gear in your bags" },
    { name = "ForeverLootKey", title = "Forever Loot", url = "https://www.curseforge.com/wow/addons/forever-lootkey",
      notes = "one key loots the nearest corpse, instant auto loot" },
}

-- "loaded", "off" (installed, not enabled) or "missing"
local function addonState(name)
    local A = C_AddOns or {}
    local isLoaded = A.IsAddOnLoaded or IsAddOnLoaded
    if isLoaded and isLoaded(name) then return "loaded" end
    local info = A.GetAddOnInfo or GetAddOnInfo
    if not info then return "missing" end
    local ok, _, _, _, _, reason = pcall(info, name)
    if not ok or reason == "MISSING" then return "missing" end
    return "off"
end

-- the game can't open a browser: show the link ready to copy
function UI.ShowLink(title, url)
    if not (StaticPopupDialogs and StaticPopup_Show) then
        print(title .. ": " .. url)
        return
    end
    local function box(popup) return popup.editBox or popup.EditBox or (popup.GetEditBox and popup:GetEditBox()) end
    StaticPopupDialogs.FOREVER_ADDON_LINK = StaticPopupDialogs.FOREVER_ADDON_LINK or {
        text = "%s\nCopy the link (Ctrl+C) and open it in your browser:",
        button1 = OKAY or "OK",
        hasEditBox = true,
        editBoxWidth = 330,
        OnShow = function(popup, data)
            local eb = box(popup)
            if eb then eb:SetText(data or ""); eb:HighlightText(); eb:SetFocus() end
        end,
        EditBoxOnTextChanged = function(eb, data) -- keep the link intact, always selected
            if eb:GetText() ~= data then eb:SetText(data or "") end
            eb:HighlightText()
        end,
        EditBoxOnEnterPressed = function(eb) eb:GetParent():Hide() end,
        EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
    StaticPopup_Show("FOREVER_ADDON_LINK", title, nil, url)
end

function Window:AddFamily()
    local rows = {}
    for _, a in ipairs(FAMILY) do
        if a.name ~= ADDON then
            local state = addonState(a.name)
            if state ~= "loaded" then rows[#rows + 1] = { addon = a, state = state } end
        end
    end
    if #rows == 0 then return end -- you have them all: nothing to advertise
    self:AddHeader("More Forever addons")
    for _, r in ipairs(rows) do
        local a = r.addon
        local text = self:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetPoint("TOPLEFT", 22, self.y)
        text:SetWidth(self.width - 22 - 100)
        text:SetJustifyH("LEFT")
        if r.state == "missing" then
            text:SetText(("|cffffd100%s|r - %s"):format(a.title, a.notes))
            local b = tryFrame("Button", nil, self, "UIPanelButtonTemplate")
            b:SetSize(76, 22)
            b:SetPoint("TOPRIGHT", -16, self.y + 2)
            b:SetText("Get it")
            b:SetScript("OnClick", function() UI.ShowLink(a.title, a.url) end)
        else
            text:SetText(("|cffffd100%s|r - installed but off: enable it in the AddOns list"):format(a.title))
        end
        self.y = self.y - 32
    end
end

function Window:Finish()
    self:AddFamily()
    self:SetHeight(-self.y + (self.inSettings and 8 or 26)) -- the floating window: room for the version line
end
