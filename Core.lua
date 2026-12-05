local ADDON, ns = ...

ns.DEFAULTS = {
    labels = true,     -- damage-per-second numbers on action buttons
    glow = true,       -- highlight the suggested spell on your bars
    icon = true,       -- separate "next spell" square
    iconMode = "center", -- "center" = between player and target frames, "free" = drag it
    iconScale = 1,
    locked = true,
    potions = true,
    markExtra = true,  -- hunter: Hunter's Mark on the second square, the shots keep the first
    potionMana = 15,   -- suggest a mana potion below this % mana (in combat)
    potionHealth = 30, -- suggest a healing potion below this % health (in combat)
    zone = false,      -- range zone (melee / dead zone / shoot / too far) under the square (not for pure melee)
    zonePlate = true,  -- the same zone as an icon next to the target's nameplate (not for pure melee)
    moveArrow = true,  -- big arrow on the square instead of the spell: step back / step closer
    selfHeal = 35,     -- healers / hybrids: suggest a self-heal below this % health
    trace = true,      -- keep a short log of rotation decisions in SavedVariables (debug)
    aggroLog = true,   -- log at what distance / level mobs aggro on you (data for an aggro indicator)
    brag = true,       -- party chat line when you top the damage in a dungeon (once per run, after a boss)
    helper = true,     -- between fights (no enemy targeted, out of combat): pet, food and drink, travel aspect
    restHealth = 60,   -- between fights: eat below this % health
    restMana = 50,     -- between fights: drink below this % mana
}

local GetTime, pcall, ipairs, pairs, type = GetTime, pcall, ipairs, pairs, type

---------------------------------------------------------------------------
-- Secret-value helpers (the Forever client hides some values in combat)
---------------------------------------------------------------------------
local function isSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) or false
end
ns.isSecret = isSecret

function ns.safe(f, ...)
    if not f then return nil end
    local ok, a, b, c, d, e, g, h, i, j = pcall(f, ...)
    if ok then return a, b, c, d, e, g, h, i, j end
end

-- true / false / nil (unknown or hidden)
function ns.flag(v)
    if v == nil or isSecret(v) then return nil end
    if type(v) == "number" then return v ~= 0 end -- old-style 1/0 answers (0 is truthy in Lua)
    return v and true or false
end

function ns.num(v)
    if type(v) ~= "number" or isSecret(v) then return nil end
    return v
end

function ns.Print(msg)
    print("|cff66ccffForever Rotation|r: " .. tostring(msg))
end

-- The raw numbers are secret on Forever (even out of combat); UnitHealthPercent /
-- UnitPowerPercent with the ScaleTo100 curve give a plain 0-100 (the way EasyFrames reads them).
-- Without the curve the answer may be a fraction (0-1): any answer above 1 settles that.
local pctScale = 1

local function percentApi(unit, powerType)
    local curve = CurveConstants and CurveConstants.ScaleTo100
    local v
    if powerType then
        if not UnitPowerPercent then return nil end
        v = ns.num(ns.safe(UnitPowerPercent, unit, powerType, false, curve))
    else
        if not UnitHealthPercent then return nil end
        v = ns.num(ns.safe(UnitHealthPercent, unit, true, curve))
    end
    if not v then return nil end
    if curve then return v end
    if v > 1.0001 then pctScale = 100 end
    return pctScale == 100 and v or v * 100
end
ns.PercentApi = percentApi

-- health (or a power) in percent; nil when the game hides it
function ns.Percent(unit, powerType)
    local cur, max
    if powerType then
        cur, max = ns.safe(UnitPower, unit, powerType), ns.safe(UnitPowerMax, unit, powerType)
    else
        cur, max = ns.safe(UnitHealth, unit), ns.safe(UnitHealthMax, unit)
    end
    cur, max = ns.num(cur), ns.num(max)
    if cur and max then
        if max == 0 then return nil end -- no such power (a warrior's mana)
        return cur / max * 100
    end
    -- secret in combat: the percent call may still answer
    return percentApi(unit, powerType)
end

---------------------------------------------------------------------------
-- When the game hides your own numbers (battlegrounds: health and mana are secret even out of
-- combat, and so is every percent call) coarse signals stand in:
--  * regen ticks: UNIT_HEALTH / UNIT_POWER_UPDATE keep coming every 2 s while something is
--    missing and stop when you are full ("hurt", "mana missing"), in combat every hit is one;
--  * the game's own red low-health vignette (LowHealthFrame, secure code, under 35 %);
--  * the game's Audio Assist health pulse (Options > Accessibility > Audio Assist > Pulse Your
--    Health): secure code starts and stops the sound at the threshold the player picked;
--  * "no mana" from the basic spells (manaShort below).
---------------------------------------------------------------------------
local lastHealthTick, lastManaTick, hurtSince, manaSince = 0, 0, nil, nil
local lastPetTick, petSince = 0, nil
local healthGap, manaGap = 0, 0 -- seconds between the last two ticks
local signals = CreateFrame("Frame")
pcall(signals.RegisterUnitEvent, signals, "UNIT_HEALTH", "player", "pet")
pcall(signals.RegisterUnitEvent, signals, "UNIT_POWER_UPDATE", "player")
signals:SetScript("OnEvent", function(_, event, unit, power)
    local now = GetTime()
    if event == "UNIT_HEALTH" and unit == "pet" then
        if now - lastPetTick > 3.5 then petSince = now end
        lastPetTick = now
    elseif event == "UNIT_HEALTH" then
        if now - lastHealthTick > 3.5 then hurtSince = now end
        healthGap = now - lastHealthTick
        lastHealthTick = now
    elseif power == nil or power == "MANA" then
        if now - lastManaTick > 3.5 then manaSince = now end
        manaGap = now - lastManaTick
        lastManaTick = now
    end
end)

-- health changed within secs (3.5: a regen tick every 2 s while not full)
function ns.HurtRecently(secs) return GetTime() - lastHealthTick < (secs or 3.5) end
function ns.ManaMoved(secs) return GetTime() - lastManaTick < (secs or 3.5) end
-- how long the health / mana ticks have been going on without a gap (0 when they stopped)
function ns.HurtFor() return ns.HurtRecently() and hurtSince and GetTime() - hurtSince or 0 end
function ns.ManaMovedFor() return ns.ManaMoved() and manaSince and GetTime() - manaSince or 0 end
-- for the probe and the trace: the ticks, their spacing, and why Read Leyline was asked for
function ns.TickTrace()
    return ("hurt=%s(%.0fs/%.1f) mana=%s(%.0fs/%.1f) pet=%.0fs lack=%s"):format(tostring(ns.HurtRecently()), ns.HurtFor(), healthGap,
        tostring(ns.ManaMoved()), ns.ManaMovedFor(), manaGap, ns.PetHurtFor(), tostring(ns.lackReason))
end
-- the pet's health changed within secs (a hit, a heal, a regen tick, its death)
function ns.PetTicked(secs) return GetTime() - lastPetTick < (secs or 5) end
-- the pet's health (secret as well) has been ticking for this long
function ns.PetHurtFor()
    if GetTime() - lastPetTick >= 3.5 then return 0 end
    return petSince and GetTime() - petSince or 0
end

-- the game's red vignette: on under 35 % health. nil when the client has no such frame, the
-- warning is turned off (doNotFlashLowHealthWarning), a full-screen panel is open (it pulses
-- then whatever the health) or you are dead
function ns.Vignette()
    local f = LowHealthFrame
    if type(f) ~= "table" or not f.IsShown then return nil end
    if GetCVarBool and ns.flag(ns.safe(GetCVarBool, "doNotFlashLowHealthWarning")) then return nil end
    if GetUIPanel and ns.safe(GetUIPanel, "fullscreen") then return nil end
    if UnitIsDeadOrGhost("player") then return nil end
    local shown = ns.flag(ns.safe(f.IsShown, f))
    if shown == nil then return nil end
    return shown
end
local VIGNETTE_PCT = 35

-- the Audio Assist pulse: secure code starts the sound under the picked threshold and stops it
-- above; the hooks see which (the sound kit id is a plain value)
local pulseLow, pulseHooked = false, false
-- (the manager is a Blizzard addon that may load after this one: hooked when first seen)
local function hookPulse()
    if pulseHooked then return true end
    local m = CombatAudioAlertManager
    if type(m) ~= "table" or not hooksecurefunc or not m.SetHealthPulseSoundKit then return false end
    pcall(hooksecurefunc, m, "StopHealthPulse", function() pulseLow = false end)
    pcall(hooksecurefunc, m, "SetHealthPulseSoundKit", function(_, kit) pulseLow = kit ~= nil end)
    pulseLow = m.healthPulseSoundKitID ~= nil
    pulseHooked = true
    return true
end
hookPulse()
-- the pulse threshold in percent, nil when the pulse is off
local function pulseThreshold()
    if not hookPulse() then return nil end
    local m = CombatAudioAlertManager
    if not m.GetPulsePlayerHealthPercent then return nil end
    if C_CombatAudioAlert and C_CombatAudioAlert.IsEnabled and ns.flag(ns.safe(C_CombatAudioAlert.IsEnabled)) == false then return nil end
    local thr = ns.num(ns.safe(m.GetPulsePlayerHealthPercent, m))
    if not thr or thr <= 0 then return nil end
    if thr <= 1 then thr = thr * 100 end
    return thr
end
ns.PulseThreshold = pulseThreshold
function ns.PulseLow() return pulseLow end

-- one coarse signal: low under its threshold -> what it says about pct
local function coarse(low, thr, pct)
    if low then
        if pct >= thr - 10 then return true end -- near enough for a 30 % rule on a 35 % signal
        return nil
    end
    if pct <= thr then return false end
    return nil
end

-- are you under pct health? By the number when the game gives it; else by the pulse, then the
-- vignette, each of which only answers around its own threshold. true / false / nil (can't tell)
function ns.Below(pct)
    local hp = ns.Percent("player")
    if hp ~= nil then return hp < pct end
    local thr = pulseThreshold()
    if thr then
        local r = coarse(pulseLow, thr, pct)
        if r ~= nil then return r end
    end
    local v = ns.Vignette()
    if v == nil then return nil end
    return coarse(v, VIGNETTE_PCT, pct)
end

---------------------------------------------------------------------------
-- Spellbook: highest known rank by name
---------------------------------------------------------------------------
ns.known = {} -- [name] = highest spellID in the spellbook

function ns.ScanSpellbook()
    wipe(ns.known)
    if not (C_SpellBook and C_SpellBook.GetSpellBookSkillLineInfo) then return end
    local line = 1
    while true do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        if not info then break end
        for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
            local item = C_SpellBook.GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank.Player)
            if item and item.spellID and not item.isPassive then
                local name = C_Spell.GetSpellName(item.spellID)
                if name then ns.known[name] = item.spellID end -- later entries are higher ranks
            end
        end
        line = line + 1
    end
end

-- base spellID -> { name, id } of the rank you actually have (nil if unknown)
function ns.Spell(baseID)
    local name = C_Spell.GetSpellName(baseID)
    if not name then return nil end
    local id = ns.known[name]
    if not id then return nil end
    return name, id
end

---------------------------------------------------------------------------
-- Cooldowns / usability
---------------------------------------------------------------------------
local GCD = 1.5
ns.GCD = GCD

local scratch
local function durationShown(durObj)
    if not durObj then return false end
    if not scratch then
        local holder = CreateFrame("Frame", nil, UIParent)
        holder:Hide()
        scratch = CreateFrame("Cooldown", nil, holder, "CooldownFrameTemplate")
    end
    if not scratch.SetCooldownFromDurationObject then return false end
    scratch:SetCooldownFromDurationObject(durObj)
    local shown = scratch:IsShown()
    scratch:SetCooldown(0, 0)
    return shown and true or false
end

-- on a real cooldown (the global cooldown does not count)
function ns.OnCooldown(id)
    local info = ns.safe(C_Spell.GetSpellCooldown, id)
    if type(info) == "table" and ns.num(info.startTime) and ns.num(info.duration) then
        if info.duration <= GCD + 0.01 then return false end
        return info.startTime + info.duration - GetTime() > 0.1
    end
    if C_Spell.GetSpellCooldownDuration then
        return durationShown(ns.safe(C_Spell.GetSpellCooldownDuration, id, true))
    end
    return false
end

function ns.Usable(id)
    local usable, noMana = ns.safe(C_Spell.IsSpellUsable, id)
    if ns.flag(usable) == false then return false, ns.flag(noMana) end
    return true
end

-- the spell as you know it (highest rank), by base id or by name; nil when not known
function ns.ID(spell)
    local n = type(spell) == "string" and spell or C_Spell.GetSpellName(spell)
    return n and ns.known[n] or nil
end

-- known + usable + off cooldown (+ target not out of range when checkRange)
function ns.Ready(spell, checkRange)
    local id = ns.ID(spell)
    if not id then return false end
    if not ns.Usable(id) then return false end
    if ns.OnCooldown(id) then return false end
    if checkRange and ns.InRange(id) == false then return false end
    return true, id
end
ns.ReadyName = ns.Ready
ns.R = ns.Ready

-- Trace: why the rotation picked what it picked (saved, for remote debugging)
function ns.Trace(line)
    if not ns.db or not ns.db.trace then return end
    local t = ns.db.traceLog or {}
    ns.db.traceLog = t
    t[#t + 1] = ("%.1f %s"):format(GetTime(), line)
    while #t > 300 do table.remove(t, 1) end
end

function ns.InRange(id, unit)
    return ns.flag(ns.safe(C_Spell.IsSpellInRange, id, unit or "target"))
end

---------------------------------------------------------------------------
-- Own debuffs on the target: read them if the game allows, otherwise remember
-- when we cast them.
---------------------------------------------------------------------------
ns.durations = {} -- [spell name] = seconds (filled by Damage.lua / modules)
local applied = {} -- [targetKey][name] = expire time

local function targetKey()
    local guid = ns.safe(UnitGUID, "target")
    if guid and not isSecret(guid) then return guid end
    return "target"
end

function ns.DebuffUp(name)
    if not name then return false end
    if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        local aura = ns.safe(C_UnitAuras.GetAuraDataBySpellName, "target", name, "HARMFUL|PLAYER")
        if aura ~= nil and not isSecret(aura) then return true end
    end
    local t = applied[targetKey()]
    return t and t[name] and t[name] > GetTime() or false
end

-- Exclusive self-buffs (hunter aspects): remember the last one cast as a fallback
-- when the game hides the player's auras.
ns.exclusiveBuffs = {} -- [name] = true
local lastExclusive

-- Is this self-buff on? The game hides player auras from addons in combat, so we
-- remember the last readable answer for exclusive buffs (aspects) and update it
-- when you cast one. The memory survives /reload.
function ns.PlayerBuff(name)
    if not name then return false end
    local exclusive = ns.exclusiveBuffs[name]
    local id = ns.known[name]
    if id and C_Spell.IsCurrentSpell and ns.flag(ns.safe(C_Spell.IsCurrentSpell, id)) then return true end
    if ns.ButtonActive and ns.ButtonActive(name) then return true end
    if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
        if ok and not isSecret(aura) then
            if exclusive then
                if aura ~= nil then
                    lastExclusive = name
                    if ns.cdb then ns.cdb.lastAspect = name end
                end
            end
            if aura ~= nil then return true end
            if not exclusive then return false end
        end
    end
    if exclusive then return lastExclusive == name end
    return false
end

---------------------------------------------------------------------------
-- Shared helpers for the class modules
---------------------------------------------------------------------------

-- first function that answers ok, id wins
-- base cooldown in seconds (0 when none / unknown), cached
local baseCD = {}
function ns.BaseCooldown(id)
    if ns.ItemOf(id) then return 0 end
    local v = baseCD[id]
    if v == nil then
        local ms = GetSpellBaseCooldown and ns.num(ns.safe(GetSpellBaseCooldown, id))
        v = ms and ms / 1000 or 0
        baseCD[id] = v
    end
    return v
end

ns.LONG_CD = 90 -- seconds: from here on a spell goes to the second square, not the first

-- first entry that says yes. A spell with a long cooldown (Rapid Fire, Bestial Wrath, Death
-- Wish...) is held for the second square and the walk goes on: the next spell is still due.
function ns.first(...)
    for i = 1, select("#", ...) do
        local f = select(i, ...)
        local ok, id = f()
        if ok then
            if id and ns.BaseCooldown(id) >= ns.LONG_CD then
                if not ns.cdPick then ns.cdPick = id end
            else
                return id
            end
        end
    end
end


-- name of a base spell id (Forever renames some: Curse of Agony -> Bane of Agony)
function ns.N(spell)
    if type(spell) == "string" then return spell end
    return ns.safe(C_Spell.GetSpellName, spell)
end

-- do we know this spell (id or name)?
function ns.Known(spell)
    return ns.ID(spell) ~= nil
end

-- raw power value, nil when hidden
function ns.Power(powerType)
    local v = ns.num(ns.safe(UnitPower, "player", powerType))
    return v
end

-- the spell's own resource is short (rage, energy, mana): true / false
function ns.NoResource(spell)
    local id = ns.ID(spell)
    if not id then return false end
    local _, noMana = ns.Usable(id)
    return noMana == true
end

-- known and off cooldown, only short of its resource: the spell to wait for (rage, energy)
function ns.Pool(spell, checkRange)
    local id = ns.ID(spell)
    if not id or ns.OnCooldown(id) then return false end
    if checkRange and ns.InRange(id) == false then return false end
    local usable, noMana = ns.Usable(id)
    if not usable and noMana == true then return true, id end
    return false
end

-- the spell glows on your bars (procs: Overpower, Hot Streak, Shadow Trance, Maelstrom...)
function ns.Proc(spell)
    local n = ns.N(spell)
    local id = n and ns.known[n]
    if not id then return false end
    local api = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed
    if api and ns.flag(ns.safe(api, id)) then return true end
    return ns.ButtonGlow and ns.ButtonGlow(n) or false
end

-- target is casting something we can interrupt: true / false / nil (hidden)
function ns.TargetCasting()
    if not UnitCastingInfo then return nil end
    local spell, _, _, _, _, _, _, notInterruptible = ns.safe(UnitCastingInfo, "target")
    if spell == nil and UnitChannelInfo then
        local s2, _, _, _, _, _, ni2 = ns.safe(UnitChannelInfo, "target")
        spell, notInterruptible = s2, ni2
    end
    if spell == nil then return false end
    if isSecret(spell) then return nil end
    if notInterruptible ~= nil and not isSecret(notInterruptible) and notInterruptible then return false end
    return true
end

-- a shield in the off hand
function ns.ShieldOn()
    local id = GetInventoryItemID and ns.safe(GetInventoryItemID, "player", 17)
    if not id then return false end
    local _, _, _, loc = ns.safe(C_Item.GetItemInfoInstant, id)
    return loc == "INVTYPE_SHIELD"
end

-- the target is hitting you: true / false / nil (hidden)
function ns.TargetOnMe()
    local onMe = ns.flag(ns.safe(UnitIsUnit, "targettarget", "player"))
    if onMe ~= nil then return onMe end
    local threat = ns.num(ns.safe(UnitThreatSituation, "player", "target"))
    if threat then return threat >= 2 end
    return nil
end

-- npc id out of a creature guid, nil for players and pets
-- guid of a unit, nil when the game hides it (in combat inside instances it is secret)
function ns.GUID(unit)
    local g = ns.safe(UnitGUID, unit)
    if g and not isSecret(g) then return g end
end

function ns.NpcID(guid)
    if type(guid) ~= "string" or isSecret(guid) then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

-- creature type of the target. The game hides it in combat, so it is remembered per npc
-- kind (target, mouseover, nameplate, and what the aggro log saw), for the whole account.
function ns.NoteCreatureType(unit)
    local t = ns.safe(UnitCreatureType, unit)
    if not t or isSecret(t) then return end
    if not ns.db then return end
    ns.db.ctype = ns.db.ctype or {}
    local npc = ns.NpcID(ns.GUID(unit))
    if npc then ns.db.ctype[npc] = t end
    -- by name too: in combat inside instances the guid is hidden, the name may not be
    local n = ns.safe(UnitName, unit)
    if type(n) == "string" and not isSecret(n) then ns.db.ctype[n] = t end
end

-- what the aggro log already knows (it has seen hundreds of mobs with their type)
local function seedCreatureTypes()
    local log = ns.db.aggroData
    if type(log) ~= "table" then return end
    ns.db.ctype = ns.db.ctype or {}
    for _, m in ipairs(log) do
        if type(m) == "table" and m.npc and type(m.type) == "string" and not ns.db.ctype[m.npc] then
            ns.db.ctype[m.npc] = m.type
        end
    end
end

-- mechanicals by name, for mobs only ever met in combat (a dungeon's trash): the game hides
-- the type there, and they were never seen out of combat to remember it
local MECH_NAMES = { "^Mechano", "^Mechanized ", "Shredder", "Clockwork", "Techbot", "^Harvest ",
    "Robot", "Arcane Nullifier", "Security Suit", "Electrocutioner", "Crowd Pummeler", "Mech[%s%-]",
    "^Механ", "Крошшер", "Робот", "Голем%-жнец" }
local function mechByName(n)
    for _, p in ipairs(MECH_NAMES) do
        if n:find(p) then return true end
    end
    return false
end

-- every nameplate on screen, out of combat: the pack you are about to pull
function ns.NoteNameplates()
    if not C_NamePlate or not C_NamePlate.GetNamePlates then return end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return end
    for _, p in ipairs(plates) do
        local unit = p.namePlateUnitToken or (p.UnitFrame and p.UnitFrame.unit)
        if unit then ns.NoteCreatureType(unit) end
    end
end

-- what the target was when you picked it: in combat inside instances the game hides its
-- type, name, guid and classification, but a target picked out of combat stays the same
-- mob until the target changes. A target picked in such a combat is unknown.
local picked = {}
local function readable(v) return v ~= nil and not isSecret(v) end

local function lookupType()
    local t = ns.safe(UnitCreatureType, "target")
    if readable(t) then return t end
    local cache = ns.db and ns.db.ctype or {}
    local npc = ns.NpcID(ns.GUID("target"))
    if npc and cache[npc] then return cache[npc] end
    local n = ns.safe(UnitName, "target")
    if type(n) == "string" and not isSecret(n) then
        if cache[n] then return cache[n] end
        if mechByName(n) then return "Mechanical" end
    end
end

function ns.NoteTargetPicked()
    picked = {}
    if ns.flag(ns.safe(UnitExists, "target")) ~= true then return end
    picked.type = lookupType()
    local cls = ns.safe(UnitClassification, "target")
    if readable(cls) then picked.cls = cls end
    local lvl = ns.safe(UnitLevel, "target")
    if readable(lvl) then picked.level = lvl end
    local pl = ns.flag(ns.safe(UnitIsPlayer, "target"))
    if pl ~= nil then picked.player = pl end
    local pt = ns.num(ns.safe(UnitPowerType, "target"))
    if pt then picked.power = pt end
    local _, file = ns.safe(UnitClass, "target")
    if readable(file) then picked.class = file end
end

-- the game hides who the target is right now (combat inside an instance)
function ns.TargetHidden()
    return not readable(ns.safe(UnitGUID, "target"))
end

-- creature type, nil when not known
function ns.TargetType()
    return lookupType() or picked.type
end

-- classification, live or as picked; nil when not known
function ns.TargetClass()
    local cls = ns.safe(UnitClassification, "target")
    if readable(cls) then return cls end
    return picked.cls
end

function ns.TargetLevel()
    local lvl = ns.safe(UnitLevel, "target")
    if readable(lvl) then return lvl end
    return picked.level
end

-- an enemy player: as the game says or as picked; in a battleground or arena a target the game
-- hides is taken for a player (nearly every enemy there is one)
function ns.TargetIsPlayer()
    local p = ns.flag(ns.safe(UnitIsPlayer, "target"))
    if p ~= nil then return p end
    if picked.player ~= nil then return picked.player end
    local _, instance = IsInInstance()
    return instance == "pvp" or instance == "arena"
end

-- the target's class ("MAGE") and power type (0 mana, 1 rage, 3 energy), live or as picked
function ns.TargetClassFile()
    local _, file = ns.safe(UnitClass, "target")
    if readable(file) then return file end
    return picked.class
end

local function targetPower()
    local pt = ns.num(ns.safe(UnitPowerType, "target"))
    if pt then return pt end
    return picked.power
end

-- fights with mana (casters, healers, hybrids in caster form): true / false / nil (unknown)
local MANA_CLASS = { MAGE = true, PRIEST = true, WARLOCK = true, PALADIN = true, SHAMAN = true, DRUID = true, HUNTER = true }
function ns.TargetUsesMana()
    local pt = targetPower()
    if pt then return pt == 0 end
    local file = ns.TargetClassFile()
    if file then return MANA_CLASS[file] or false end
    return nil
end

-- fights in melee (warriors, rogues, paladins, shamans, druids in cat / bear): true / false / nil
local MELEE_CLASS = { WARRIOR = true, ROGUE = true, PALADIN = true, SHAMAN = true }
function ns.TargetMelee()
    local pt = targetPower()
    if pt == 1 or pt == 3 then return true end
    local file = ns.TargetClassFile()
    if file then return MELEE_CLASS[file] or false end
    return nil
end

-- for the trace: what the game lets us read about the target right now
function ns.TargetTypeTrace()
    local t = ns.safe(UnitCreatureType, "target")
    local n = ns.safe(UnitName, "target")
    local g = ns.safe(UnitGUID, "target")
    local function st(v) if v == nil then return "nil" elseif isSecret(v) then return "S" else return "ok" end end
    local cls = ns.safe(UnitClassification, "target")
    return ("type=%s(%s) name=%s guid=%s cls=%s(%s)"):format(tostring(ns.TargetType() or "?"), st(t), st(n), st(g),
        tostring(ns.TargetClass() or "?"), st(cls))
end

local BLEED_IMMUNE = { Mechanical = true, Elemental = true, ["Механизм"] = true, ["Элементаль"] = true }
function ns.CanBleed()
    local t = ns.TargetType()
    return not (t and BLEED_IMMUNE[t])
end

---------------------------------------------------------------------------
-- Time to die. The game hides the target's health from addons in combat, so two sources:
-- the health trend while it can be read, else how long your recent kills of this kind took
-- (normal / elite, solo / group, scaled by the level gap) minus how long this fight has run.
-- Kill times are learned as you play and kept in SavedVariables.
---------------------------------------------------------------------------
-- kinds: normal / elite x solo / group / dungeon, and bosses
local KILL_PRIOR = { ns = 15, ng = 9, es = 45, eg = 25, nd = 8, ed = 20, b = 90 } -- seconds, before anything is learned
local fights = {} -- [guid] = { start, samples = { {t, hp} }, seen, done }

local function targetGuid()
    local g = ns.safe(UnitGUID, "target")
    if g and not isSecret(g) then return g end
end

local function isPlayerTarget()
    return ns.TargetIsPlayer() == true
end

local function killKind()
    local cls = ns.TargetClass()   -- as picked when the game hides it
    local lvl = ns.num(ns.TargetLevel())
    local boss = cls == "worldboss" or ns.flag(ns.safe(UnitIsBossMob, "target")) == true
    local _, instance = IsInInstance()
    local dungeon = instance == "party" or instance == "raid"
    if boss or (dungeon and lvl == -1) then return "b" end
    local elite = cls == "elite" or cls == "rareelite"
    local where = dungeon and "d" or ((IsInGroup and IsInGroup()) and "g" or "s")
    return (elite and "e" or "n") .. where
end

-- mobs above you take longer, below you go faster (?? skulls: much longer)
local function levelScale()
    local me = UnitLevel("player") or 1
    local it = ns.num(ns.safe(UnitLevel, "target"))
    if not it or it <= 0 then return 1.6 end
    return math.max(0.5, math.min(1.6, 1 + (it - me) * 0.1))
end

local function learnedKill()
    local kind = killKind()
    local k = ns.cdb and ns.cdb.killTimes and ns.cdb.killTimes[kind]
    return (k and k.avg or KILL_PRIOR[kind]) * levelScale()
end

local function recordKill(f, now)
    local secs = now - f.start
    if secs < 2 or secs > 400 then return end
    local kind = killKind()
    ns.cdb.killTimes = ns.cdb.killTimes or {}
    local k = ns.cdb.killTimes[kind] or { avg = KILL_PRIOR[kind], n = 0 }
    local norm = secs / levelScale()
    k.avg = k.n == 0 and (k.avg + norm) / 2 or k.avg * 0.8 + norm * 0.2
    k.n = k.n + 1
    ns.cdb.killTimes[kind] = k
end

-- every 0.25 s: start the fight clock, sample readable health, learn from the kill
local function sampleTarget()
    local now = GetTime()
    for guid, f in pairs(fights) do
        if now - f.seen > 60 then fights[guid] = nil end
    end
    local guid = targetGuid()
    if not guid or isPlayerTarget() then return end
    if ns.flag(ns.safe(UnitCanAttack, "player", "target")) == false then return end
    local f = fights[guid]
    if ns.flag(ns.safe(UnitIsDead, "target")) == true then
        if f and not f.done then
            f.done = true
            local ours = ns.flag(ns.safe(UnitIsTapDenied, "target")) ~= true
            if ours and ns.cdb then recordKill(f, now) end
        end
        return
    end
    if not f then
        if ns.flag(ns.safe(UnitAffectingCombat, "target")) ~= true then return end
        f = { start = now, samples = {} }
        fights[guid] = f
    end
    f.seen = now
    local hp = ns.Percent("target")
    if hp then
        local s = f.samples
        s[#s + 1] = { now, hp }
        while #s > 0 and now - s[1][1] > 10 do table.remove(s, 1) end
    end
end

-- seconds the target has left (nil for players: they heal, run and trinket)
function ns.TimeToDie()
    if not UnitExists("target") or isPlayerTarget() then return nil end
    local guid = targetGuid()
    local f = guid and fights[guid]
    local now = GetTime()
    local hp = ns.Percent("target")
    if hp then
        local s = f and f.samples
        if s and #s >= 3 and s[#s][1] - s[1][1] >= 2 then
            -- least squares slope of health over the last few seconds
            local n, st, sh, stt, sth = #s, 0, 0, 0, 0
            for _, p in ipairs(s) do
                local t = p[1] - s[1][1]
                st, sh, stt, sth = st + t, sh + p[2], stt + t * t, sth + t * p[2]
            end
            local den = n * stt - st * st
            if den > 0 then
                local slope = (n * sth - st * sh) / den
                if slope >= -0.05 then return 600 end -- not going down
                return hp / -slope
            end
        end
        return learnedKill() * hp / 100
    end
    local elapsed = f and (now - f.start) or 0
    return math.max(0, learnedKill() - elapsed)
end

-- the mob lives long enough for a DoT / buildup: `need` seconds left (default 8). Players
-- always count; without a time estimate it falls back to the health threshold.
function ns.Lives(threshold, need)
    if isPlayerTarget() then return true end
    local ttd = ns.TimeToDie()
    if ttd then return ttd >= (need or 8) end
    local hp = ns.Percent("target")
    return not hp or hp >= (threshold or 40) or ns.TargetIsTough()
end

-- the mob is about to die: under `pct` health when that can be read (not elites), or under
-- `secs` seconds left by the time estimate
function ns.Dying(pct, secs)
    local hp = ns.Percent("target")
    if isPlayerTarget() then return hp ~= nil and hp < (pct or 20) end
    if hp and hp < (pct or 20) and not ns.TargetIsTough() then return true end
    local ttd = ns.TimeToDie()
    return ttd ~= nil and ttd < (secs or 4)
end

local ttdTicker = CreateFrame("Frame")
local ttdElapsed = 0
ttdTicker:SetScript("OnUpdate", function(_, e)
    ttdElapsed = ttdElapsed + e
    if ttdElapsed < 0.25 then return end
    ttdElapsed = 0
    sampleTarget()
end)

-- in melee: first probe spell that answers, else interact distance (~10 yd)
function ns.InMelee(probes)
    for _, p in ipairs(probes or {}) do
        local n = ns.N(p)
        local id = n and ns.known[n]
        if id then
            local r = ns.InRange(id)
            if r ~= nil then return r end
        end
    end
    return ns.flag(ns.safe(CheckInteractDistance, "target", 3))
end

-- current shapeshift / stance / paladin aura: its spell name, "" = none, nil = hidden
function ns.Form()
    local idx = ns.num(ns.safe(GetShapeshiftForm))
    if idx == nil then return nil end
    if idx == 0 then return "" end
    local _, active, _, spellID = ns.safe(GetShapeshiftFormInfo, idx)
    if spellID and not isSecret(spellID) then return ns.safe(C_Spell.GetSpellName, spellID) or "" end
    return nil
end

-- main hand imbue (shaman weapons, rogue poisons): true / false / nil
function ns.WeaponEnchanted()
    if not GetWeaponEnchantInfo then return nil end
    local has = ns.safe(GetWeaponEnchantInfo)
    if has == nil or isSecret(has) then return nil end
    return has and true or false
end

---------------------------------------------------------------------------
-- Timed self-buffs (Battle Shout, Slice and Dice, seals, shields, armors).
-- The game hides player auras in combat: remember what we last read and when
-- we cast them. Answer true / false / nil (we really don't know).
---------------------------------------------------------------------------
ns.selfBuffs = {} -- [name] = duration in seconds
ns.buffGroups = {} -- [name] = group (casting one drops the others: seals, armors)
local buffExp -- [name] = expire time (GetTime based), saved in db
local castExp = {} -- [name] = expire time counted from your own cast

-- the aura by name, else by the spell id (on Forever the aura name can differ from the spell's)
local function playerAura(name, id)
    local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
    if not ok or isSecret(aura) then return false, nil end
    if aura == nil and id and C_UnitAuras.GetPlayerAuraBySpellID then
        local ok2, a2 = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
        if ok2 and not isSecret(a2) then aura = a2 end
    end
    return true, aura
end

function ns.SelfBuff(spell)
    local name = ns.N(spell)
    if not name then return nil end
    buffExp = buffExp or (ns.cdb and ns.cdb.buffExp) or {}
    local id = ns.known[name]
    if id and C_Spell.IsCurrentSpell and ns.flag(ns.safe(C_Spell.IsCurrentSpell, id)) then return true end
    if ns.ButtonActive and ns.ButtonActive(name) then return true end
    if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        local ok, aura = playerAura(name, id)
        if ok then
            if aura == nil then
                -- you cast it a moment ago and the game finds no such aura: believe the cast
                if (castExp[name] or 0) > GetTime() then return true end
                buffExp[name] = 0
                return false
            end
            local exp = aura.expirationTime
            if exp ~= nil and not isSecret(exp) and exp > 0 then buffExp[name] = exp
            else buffExp[name] = GetTime() + 3600 end
            return true
        end
    end
    local e = buffExp[name]
    if e == nil then return nil end
    return e > GetTime()
end

-- missing for sure (or never seen while it's a buff you keep up)
function ns.BuffMissing(spell)
    if not ns.Known(spell) then return false end
    return ns.SelfBuff(spell) == false
end

---------------------------------------------------------------------------
-- Combo points: the real number when readable, else counted from your casts
---------------------------------------------------------------------------
ns.cpBuilders = {} -- [name] = points it gives
ns.cpFinishers = {} -- [name] = true
local cpEst = 0

function ns.ComboPoints()
    local v = ns.num(ns.safe(UnitPower, "player", (Enum.PowerType and Enum.PowerType.ComboPoints) or 4))
    if v == nil and GetComboPoints then v = ns.num(ns.safe(GetComboPoints, "player", "target")) end
    if v ~= nil then cpEst = v; return v end
    return cpEst
end

local function trackCast(name)
    local now = GetTime()
    buffExp = buffExp or (ns.cdb and ns.cdb.buffExp) or {}
    local dur = ns.selfBuffs[name]
    if dur then
        local g = ns.buffGroups[name]
        if g then
            for other, og in pairs(ns.buffGroups) do
                if og == g and other ~= name then buffExp[other] = 0; castExp[other] = nil end
            end
        end
        if type(dur) == "function" then dur = dur() end
        buffExp[name] = now + dur
        castExp[name] = now + dur
    end
    if ns.cpFinishers[name] then cpEst = 0
    elseif ns.cpBuilders[name] then cpEst = math.min(5, cpEst + ns.cpBuilders[name]) end
end
ns.ResetComboEstimate = function() cpEst = 0 end

---------------------------------------------------------------------------
-- Potions and self-heals shared by the class modules
---------------------------------------------------------------------------
ns.MANA_POTIONS = { 13444, 13443, 6149, 3827, 3385, 2455 }
ns.HEAL_POTIONS = { 13446, 3928, 1710, 929, 858, 118 }
-- healthstones, major to minor (with the Improved Healthstone ranks): before a healing potion
ns.HEALTHSTONES = { 9421, 19012, 19013, 5510, 19010, 19011, 5509, 19008, 19009, 5511, 19006, 19007, 5512, 19004, 19005 }

-- the second square: something to press alongside the main one (potions, Read Leyline, off the
-- global cooldown or free). Wins over a long cooldown there.
function ns.Extra(id)
    if id and not ns.extraPick then ns.extraPick = id end
end

-- usesMana: the class runs on mana
-- usesMana: the class drinks mana potions; probes: basic spells whose "no mana" answer stands
-- in for the mana number when the game hides it
-- Read Leyline (Skyborne racial): +50 % health and mana regeneration for 15 s, 2 s cast, 2 min
-- cooldown. It costs nothing, so it goes before any potion.
local READ_LEYLINE = 1259705

-- mana under the threshold, or (hidden in combat) the probe spells say "no mana"
local function manaShort()
    if not ns.usesMana then return false end
    local mana = ns.Percent("player", Enum.PowerType.Mana)
    if mana then return mana < ns.db.potionMana end
    for _, p in ipairs(ns.manaProbes or {}) do
        if ns.NoResource(p) then return true end
    end
    return false
end

-- health or mana not full (Read Leyline is free: on cooldown whenever something is missing)
-- With the numbers hidden: in a fight, hit in the last 5 s; between fights, health or mana
-- still ticking up 20 s after the fight (a tenth or more was missing), the pulse / vignette,
-- or a spell short of mana. Not a scratch that heals itself in a moment.
local function lacking()
    if ns.usesMana == nil then ns.usesMana = ns.num(ns.safe(UnitPowerType, "player")) == 0 end
    ns.lackReason = nil -- which rule asked for Read Leyline (the trace says)
    local hp = ns.Percent("player")
    if hp then
        if hp < 90 then ns.lackReason = "hp" return true end
    else
        local fighting = ns.flag(UnitAffectingCombat("player"))
        if fighting and ns.HurtRecently(5) then ns.lackReason = "hit" return true end
        if not fighting and ns.HurtFor() >= 20 then ns.lackReason = "hpTicks" return true end
        if ns.Below(90) == true then ns.lackReason = "pulse" return true end
    end
    if ns.usesMana then
        local mana = ns.Percent("player", Enum.PowerType.Mana)
        if mana then ns.lackReason = mana < 90 and "mana" or nil return mana < 90 end
        if manaShort() then ns.lackReason = "noMana" return true end
        if ns.ManaMovedFor() >= 20 then ns.lackReason = "manaTicks" return true end
    end
    return false
end

-- On the second square, next to the rotation: low health, a healthstone or a healing potion;
-- anything missing, Read Leyline; short on mana in a fight that lasts, a mana potion.
function ns.PotionCheck(usesMana, probes)
    ns.usesMana, ns.manaProbes = usesMana, probes
    if not ns.db.potions then return nil end
    local fighting = ns.flag(UnitAffectingCombat("player"))
    if fighting and ns.Below(ns.db.potionHealth) == true then
        ns.Extra(ns.ReadyItem(ns.HEALTHSTONES) or ns.ReadyItem(ns.HEAL_POTIONS))
    end
    if lacking() then
        local ok, id = ns.Ready(READ_LEYLINE); if ok then ns.Extra(id) end
    end
    if fighting and usesMana and manaShort() and ns.Lives(30, 10) then
        ns.Extra(ns.ReadyItem(ns.MANA_POTIONS))
    end
end

-- Read Leyline on the second square whenever health or mana isn't full
function ns.LeylineExtra()
    if not ns.db.potions or not lacking() then return end
    local ok, id = ns.Ready(READ_LEYLINE); if ok then ns.Extra(id) end
end

---------------------------------------------------------------------------
-- Bandages (First Aid): out of combat, or while the enemy is held (a hunter's trap, a sap).
-- "Recently Bandaged" lasts 60 s; in combat the game hides it, so the last bandage is
-- remembered. Heavy Runecloth to Linen.
---------------------------------------------------------------------------
ns.BANDAGES = { 14530, 14529, 8545, 8544, 6451, 6450, 3531, 3530, 2581, 1251 }

function ns.Bandage(belowPct)
    local low = ns.Below(belowPct or 70)
    if low == false then return nil end
    if low == nil and not ns.HurtRecently(10) then return nil end
    if ns.RecentCasts("First Aid", 60) > 0 then return nil end
    if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        local a = ns.safe(C_UnitAuras.GetAuraDataBySpellName, "player", "Recently Bandaged", "HARMFUL")
        if a ~= nil and not isSecret(a) then return nil end
    end
    for _, itemID in ipairs(ns.BANDAGES) do
        local count = ns.num(ns.safe(C_Item.GetItemCount, itemID))
        if count and count > 0 and ns.flag(ns.safe(C_Item.IsUsableItem, itemID)) ~= false then
            local s = ns.ReadyItem({ itemID })
            if s then return s end
        end
    end
end

---------------------------------------------------------------------------
-- Against players, for every class: racial cooldowns off the global cooldown go on the second
-- square (Blood Fury, Berserking on cooldown; Rapid Regeneration, Stoneform, Will to Survive when
-- low). War Stomp with two enemies close.
---------------------------------------------------------------------------
function ns.PvP()
    return ns.TargetIsPlayer() == true and ns.HostileTarget()
end

-- stunned, rooted or dazed right now (the game's loss-of-control list; nil when it can't say)
local BREAKABLE = { STUN = true, STUN_MECHANIC = true, ROOT = true, DAZE = true, SNARE = true }
function ns.ControlLost()
    local L = C_LossOfControl
    if not (L and L.GetActiveLossOfControlDataCount and L.GetActiveLossOfControlData) then return nil end
    local n = ns.num(ns.safe(L.GetActiveLossOfControlDataCount))
    if not n then return nil end
    for i = 1, n do
        local data = ns.safe(L.GetActiveLossOfControlData, i)
        if type(data) == "table" and type(data.locType) == "string" and not isSecret(data.locType) and BREAKABLE[data.locType] then
            return true
        end
    end
    return false
end

-- an equipped trinket whose name matches (Insignia of the Alliance / Horde: breaks stuns and
-- roots), off cooldown -> its key (-itemID), itemID
local TRINKET_SLOTS = { 13, 14 }
function ns.ReadyTrinket(...)
    for _, slot in ipairs(TRINKET_SLOTS) do
        local itemID = ns.num(ns.safe(GetInventoryItemID, "player", slot))
        local n = itemID and ns.safe(C_Item.GetItemInfo, itemID)
        if type(n) == "string" and not isSecret(n) then
            for i = 1, select("#", ...) do
                if n:find((select(i, ...)), 1, true) then
                    local start, duration = ns.safe(GetInventoryItemCooldown, "player", slot)
                    start, duration = ns.num(start), ns.num(duration)
                    if start and (start == 0 or start + (duration or 0) <= GetTime()) then
                        ns.itemSpells[-itemID] = itemID
                        return -itemID, itemID
                    end
                end
            end
        end
    end
end

-- Free Action Potion: 30 s immune to stuns and slows, drunk before the stun (not a cure)
ns.ESCAPE_POTIONS = { 5634 }

function ns.PvPExtras()
    if not ns.PvP() or not ns.flag(UnitAffectingCombat("player")) then return end
    local function try(name) local ok, id = ns.Ready(name); if ok then ns.Extra(id) end end
    -- stunned or rooted: the PvP trinket
    if ns.ControlLost() == true then ns.Extra(ns.ReadyTrinket("Insignia", "Знак")) end
    -- a melee player next to you: Free Action Potion before the stun lands
    if ns.TargetMelee() == true and ns.flag(ns.safe(CheckInteractDistance, "target", 3)) == true then
        ns.Extra(ns.ReadyItem(ns.ESCAPE_POTIONS))
    end
    if ns.Below(40) == true then try("Rapid Regeneration"); try("Will to Survive") end
    if ns.Below(60) == true and ns.TargetMelee() == true then try("Stoneform") end
    try("Blood Fury"); try("Berserking"); try("Elune's Light")
    if ns.EnemyCount() >= 2 and ns.flag(ns.safe(CheckInteractDistance, "target", 3)) then try("War Stomp") end
end

---------------------------------------------------------------------------
-- Between fights (ns.db.helper): out of combat, no enemy targeted. The class module adds its
-- own (ns.classHelper: pet, travel aspect); food and drink are for everyone. Nothing while you
-- eat or drink, are dead, mounted, on a flight path or in a vehicle.
---------------------------------------------------------------------------
local FOOD_CLASS, FOOD_SUBCLASS = 0, 5
local EATING = { "Food", "Drink", "Refreshment", "Food & Drink", "Еда", "Питье", "Питьё" }
local food, foodDirty = {}, true -- { food = itemID, drink = itemID }
local wellFedCache = {}

local function wellFedItem(itemID)
    if wellFedCache[itemID] ~= nil then return wellFedCache[itemID] end
    local fed = false
    local data = C_TooltipInfo and C_TooltipInfo.GetItemByID and ns.safe(C_TooltipInfo.GetItemByID, itemID)
    if type(data) == "table" and data.lines then
        for _, line in ipairs(data.lines) do
            local t = type(line.leftText) == "string" and not isSecret(line.leftText) and line.leftText:lower()
            if t and (t:find("well fed", 1, true) or t:find("сыт", 1, true)) then fed = true end
        end
        wellFedCache[itemID] = fed
    end
    return fed
end

-- the best food and drink in the bags you can use (highest required level); buff food stays
local function scanFood()
    foodDirty = false
    food = {}
    local best = {}
    local level = UnitLevel("player") or 1
    for bag = 0, 4 do
        for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            if id then
                local _, _, _, ilvl, minLevel, _, _, _, _, _, _, classID, subID = C_Item.GetItemInfo(id)
                if classID == FOOD_CLASS and subID == FOOD_SUBCLASS and (minLevel or 0) <= level then
                    local spell = C_Item.GetItemSpell(id)
                    spell = type(spell) == "string" and spell or ""
                    local rank = (minLevel or 0) * 1000 + (ilvl or 0)
                    local kinds = {}
                    if spell:find("Drink", 1, true) or spell:find("Пить", 1, true) then kinds.drink = true end
                    if spell:find("Food", 1, true) or spell:find("Еда", 1, true) then kinds.food = true end
                    if spell:find("Refreshment", 1, true) then kinds.food, kinds.drink = true, true end
                    if next(kinds) and not wellFedItem(id) then
                        for k in pairs(kinds) do
                            if not best[k] or rank > best[k] then best[k], food[k] = rank, id end
                        end
                    end
                end
            end
        end
    end
end

local function eating()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return false end
    for _, n in ipairs(EATING) do
        local a = ns.safe(C_UnitAuras.GetAuraDataBySpellName, "player", n, "HELPFUL")
        if a ~= nil and not isSecret(a) then return true end
    end
    return false
end
ns.Eating = eating

-- moving for a while (not just a step): travel buffs only then
local function moving()
    local speed = ns.num(ns.safe(GetUnitSpeed, "player"))
    if speed then return speed > 0 end
    return IsPlayerMoving and ns.flag(ns.safe(IsPlayerMoving)) == true or false
end
ns.Moving = moving

local movingSince
function ns.MovingFor(secs)
    if not moving() then movingSince = nil; return false end
    movingSince = movingSince or GetTime()
    return GetTime() - movingSince >= (secs or 2)
end

-- low between fights: Read Leyline on the second square (free), the best food / drink you carry
function ns.RestHelp()
    if moving() then return nil end -- you eat standing still
    local hp = ns.Percent("player")
    local mana = ns.usesMana ~= false and ns.Percent("player", Enum.PowerType.Mana) or nil
    ns.LeylineExtra() -- on the second square, whenever something is missing
    local lowHp = hp and hp < (ns.db.restHealth or 60)
    local lowMana = mana and mana < (ns.db.restMana or 50)
    if hp == nil then
        -- hidden: only the pulse or the vignette say "low"; the ticks only say "not full",
        -- which is no reason for a bandage or a meal
        lowHp = ns.Below(ns.db.restHealth or 60) == true
    end
    if mana == nil and ns.usesMana then
        lowMana = manaShort()
    end
    if not (lowHp or lowMana) then return nil end
    if lowHp then
        local b = ns.Bandage(ns.db.restHealth or 60); if b then return b end
    end
    if foodDirty then scanFood() end
    local pick
    if lowMana and food.drink then pick = food.drink elseif lowHp and food.food then pick = food.food end
    if pick then return (ns.ReadyItem({ pick })) end
end

function ns.Helper()
    if not ns.db.helper then return nil end
    if ns.flag(UnitAffectingCombat("player")) then return nil end
    if UnitIsDeadOrGhost("player") or IsMounted() or UnitOnTaxi("player") then return nil end
    if UnitInVehicle and ns.flag(ns.safe(UnitInVehicle, "player")) then return nil end
    if UnitCastingInfo("player") or UnitChannelInfo("player") then return nil end
    if eating() then return nil end
    ns.LeylineExtra()
    if ns.classHelper then
        local s = ns.classHelper()
        if s then return s end
    end
    return ns.RestHelp()
end

local bagWatch = CreateFrame("Frame")
bagWatch:RegisterEvent("BAG_UPDATE_DELAYED")
bagWatch:RegisterEvent("PLAYER_LEVEL_UP")
bagWatch:SetScript("OnEvent", function() foodDirty = true end)

-- you are low: true when health readable and under the heal threshold
function ns.LowHealth(pct)
    return ns.Below(pct or ns.db.selfHeal or 40) == true
end

-- mana (percent) or nil; manaShort: below pct, or the main spell says "no mana"
function ns.ManaShort(pct, mainSpell)
    local mana = ns.Percent("player", Enum.PowerType.Mana)
    if mana then return mana < pct end
    return mainSpell and ns.NoResource(mainSpell) or false
end

-- a hits harder per second than b (instants counted as a global cooldown)
function ns.Better(a, b, targets)
    local na, nb = ns.N(a), ns.N(b)
    local ia, ib = na and ns.known[na], nb and ns.known[nb]
    if not ia then return false end
    if not ib then return true end
    return (ns.DPS(ia, targets) or 0) >= (ns.DPS(ib, targets) or 0)
end

-- wand: Shoot when a wand is equipped
function ns.Wand()
    if HasWandEquipped and not ns.flag(ns.safe(HasWandEquipped)) then return false end
    return ns.R(5019, true)
end

---------------------------------------------------------------------------
-- Defaults that class modules can replace
---------------------------------------------------------------------------
ns.meleeProbes = nil -- spells to test melee range with
ns.rangeProbes = nil -- spells to test casting range with
ns.traceSpells = {}  -- spells to show in the trace log

function ns.RangeZone()
    if not ns.HostileTarget() then return nil end
    if ns.meleeProbes then
        if ns.InMelee(ns.meleeProbes) == true then return "melee" end
    end
    if ns.rangeProbes then
        for _, p in ipairs(ns.rangeProbes) do
            local n = ns.N(p)
            local id = n and ns.known[n]
            if id then
                local r = ns.InRange(id)
                if r == true then return "shoot" end
                if r == false then return "far" end
            end
        end
    end
    if ns.meleeProbes and ns.InMelee(ns.meleeProbes) == false then return "far" end
    return nil
end

-- the range zone once per frame (five readers), and an error in a class override can't
-- spam from an OnUpdate
local zoneAt, zoneVal
function ns.Zone()
    local now = GetTime()
    if zoneAt ~= now then
        zoneAt = now
        local ok, z = pcall(ns.RangeZone)
        zoneVal = ok and z or nil
        if not ok and ns.db and ns.db.debug then ns.Print("zone error: " .. tostring(z)) end
    end
    return zoneVal
end

-- which way to step: "back" (too close to shoot), "closer" (out of reach) or nil
function ns.MoveHint()
    local z = ns.Zone()
    if z == "dead" then return "back" end
    if z == "far" then return "closer" end
    return nil
end

function ns.TraceState()
    local out = {}
    local pt = UnitPowerType and ns.num(ns.safe(UnitPowerType, "player"))
    local p = pt and ns.Percent("player", pt)
    out[#out + 1] = ("pow=%s"):format(p and ("%d"):format(p) or "?")
    if next(ns.cpBuilders) then out[#out + 1] = "cp=" .. tostring(ns.ComboPoints()) end
    out[#out + 1] = "form=" .. tostring(ns.Form())
    out[#out + 1] = ("en=%d"):format(ns.EnemyCount(ns.aoeRange))
    local ttd, thp = ns.TimeToDie(), ns.Percent("target")
    out[#out + 1] = ("ttd=%s hp=%s"):format(ttd and ("%d"):format(ttd) or "?", thp and ("%d"):format(thp) or "?")
    local myHp, myMana = ns.Percent("player"), ns.Percent("player", Enum.PowerType.Mana)
    out[#out + 1] = ("me=%s/%s"):format(myHp and ("%d"):format(myHp) or "?", myMana and ("%d"):format(myMana) or "?")
    for _, s in ipairs(ns.traceSpells) do
        local n = ns.N(s)
        local id = n and ns.known[n]
        if id then
            local u = ns.Usable(id)
            local r = ns.InRange(id)
            local info = ns.safe(C_Spell.GetSpellCooldown, id)
            local cdText = "?"
            if type(info) == "table" then
                if isSecret(info.duration) or isSecret(info.startTime) then cdText = "S"
                elseif ns.num(info.duration) then cdText = ("%.1f"):format(info.duration) end
            end
            out[#out + 1] = ("%s:u%s/cd%s(%s)/r%s"):format(n:sub(1, 6), u and 1 or 0, ns.OnCooldown(id) and 1 or 0,
                cdText, r == nil and "?" or (r and 1 or 0))
        end
    end
    out[#out + 1] = "zone=" .. tostring(ns.Zone())
    if ns.TraceExtra then out[#out + 1] = ns.TraceExtra() end
    return table.concat(out, " ")
end

-- recent casts by name (to count summons such as Summon Hawk)
local castLog = {}
function ns.RecentCasts(name, window)
    local list = castLog[name]
    if not list then return 0 end
    local now, n = GetTime(), 0
    for i = #list, 1, -1 do
        if now - list[i] <= window then n = n + 1 else break end
    end
    return n
end

local function onCast(spellID)
    local name = ns.safe(C_Spell.GetSpellName, spellID)
    if not name or isSecret(name) then return end
    local list = castLog[name] or {}
    castLog[name] = list
    list[#list + 1] = GetTime()
    if #list > 10 then table.remove(list, 1) end
    trackCast(name)
    if ns.exclusiveBuffs[name] then
        lastExclusive = name
        if ns.cdb then ns.cdb.lastAspect = name end
    end
    local dur = ns.durations[name]
    if not dur then return end
    local key = targetKey()
    applied[key] = applied[key] or {}
    applied[key][name] = GetTime() + dur
    -- drop stale targets
    local now = GetTime()
    for k, spells in pairs(applied) do
        local any = false
        for n, exp in pairs(spells) do
            if exp < now then spells[n] = nil else any = true end
        end
        if not any then applied[k] = nil end
    end
end

---------------------------------------------------------------------------
-- Enemies around: hostile, alive, in-combat nameplates (hidden values count)
---------------------------------------------------------------------------
local plates = {}

-- is this mob in our fight? false when another group tagged it, or it fights someone outside
-- your group while you're not on its threat list (the next party's pull); nil = can't tell
local function ourFight(unit)
    if ns.flag(ns.safe(UnitIsTapDenied, unit)) == true then return false end
    local threat = ns.safe(UnitThreatSituation, "player", unit)
    if isSecret(threat) then threat = "?" end
    if threat ~= nil and threat ~= "?" then return true end
    local tgt = unit .. "target"
    if ns.flag(ns.safe(UnitExists, tgt)) == true then
        if ns.flag(ns.safe(UnitIsUnit, tgt, "player")) or ns.flag(ns.safe(UnitIsUnit, tgt, "pet")) then return true end
        if ns.flag(ns.safe(UnitInParty, tgt)) or ns.flag(ns.safe(UnitInRaid, tgt)) then return true end
        local member = ns.flag(ns.safe(UnitPlayerOrPetInParty, tgt)) or ns.flag(ns.safe(UnitPlayerOrPetInRaid, tgt))
        if member then return true end
        if threat == nil then return false end -- someone else's fight, and the threat list says not ours
    end
    if threat == nil and ns.flag(ns.safe(UnitAffectingCombat, "player")) == true then return false end
    return nil
end
-- cached for a tick: the rotation, the square, the labels and the tooltip all ask
local enemyCache = {} -- [rangeSpellID or 0] = { t, n }
function ns.EnemyCount(rangeSpellID)
    local key = rangeSpellID or 0
    local c = enemyCache[key]
    local now = GetTime()
    if c and now - c[1] < 0.15 then return c[2] end
    local n = 0
    for unit in pairs(plates) do
        local hostile = ns.flag(ns.safe(UnitCanAttack, "player", unit))
        local dead = ns.flag(ns.safe(UnitIsDead, unit))
        local fighting = ns.flag(ns.safe(UnitAffectingCombat, unit))
        local inRange = rangeSpellID and ns.InRange(rangeSpellID, unit)
        if hostile ~= false and dead ~= true and fighting ~= false and inRange ~= false and ourFight(unit) ~= false then
            n = n + 1
        end
    end
    enemyCache[key] = { now, n }
    return n
end

-- hostile nameplates on screen, fighting or not (what the game hides counts as hostile)
function ns.HostilePlates()
    local n = 0
    for unit in pairs(plates) do
        if ns.flag(ns.safe(UnitCanAttack, "player", unit)) ~= false and ns.flag(ns.safe(UnitIsDead, unit)) ~= true then
            n = n + 1
        end
    end
    return n
end

function ns.TargetIsTough()
    local cls = ns.TargetClass()
    if cls == "elite" or cls == "rareelite" or cls == "worldboss" then
        return true
    end
    return ns.flag(ns.safe(UnitIsPlayer, "target")) == true
end

-- a boss: the classification says so, or a ?? mob inside an instance
function ns.TargetIsBoss()
    if ns.TargetClass() == "worldboss" then return true end
    if ns.flag(ns.safe(UnitIsBossMob, "target")) == true then return true end
    local _, instance = IsInInstance()
    if instance == "party" or instance == "raid" then
        return ns.TargetLevel() == -1
    end
    return false
end

-- worth a long cooldown: a boss, or an elite / player that will take a while (dungeon trash is
-- elite too, so being elite alone is not enough)
function ns.BigFight(secs)
    if ns.TargetIsBoss() then return true end
    return ns.TargetIsTough() and ns.Lives(60, secs or 25)
end

function ns.HostileTarget()
    if not UnitExists("target") then return false end
    if ns.flag(ns.safe(UnitIsDead, "target")) == true then return false end
    return ns.flag(ns.safe(UnitCanAttack, "player", "target")) ~= false
end

---------------------------------------------------------------------------
-- Potions
---------------------------------------------------------------------------
local function itemReady(itemID)
    local getCD = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if not getCD then return true end
    local start, duration = ns.safe(getCD, itemID)
    start, duration = ns.num(start), ns.num(duration)
    if not start or not duration then return false end
    return start == 0 or start + duration <= GetTime()
end

-- Is the auto-repeat spell (Auto Shot) running? The game says so with START/STOP_AUTOREPEAT_SPELL
-- (it keeps shooting at a new target). Without those: it reports the spell as "current" only part
-- of the time between two shots (and not at all in dungeons, where the answer is secret), so a
-- sighting counts for one full shot after it; a new target starts over.
local autoRepeat, autoRepeatKnown = false, false
local repeatWatch = CreateFrame("Frame")
pcall(repeatWatch.RegisterEvent, repeatWatch, "START_AUTOREPEAT_SPELL")
pcall(repeatWatch.RegisterEvent, repeatWatch, "STOP_AUTOREPEAT_SPELL")
pcall(repeatWatch.RegisterEvent, repeatWatch, "PLAYER_DEAD")
repeatWatch:SetScript("OnEvent", function(_, event)
    autoRepeatKnown = true
    autoRepeat = event == "START_AUTOREPEAT_SPELL"
end)
local shotSeen, shotTarget = 0, nil
local function flagText(f, ...)
    local ok, r = pcall(f, ...)
    if not ok then return "err" end
    if isSecret(r) then return "S" end
    return tostring(r)
end
-- for /frot probe and the trace: every signal Auto Shot's state is read from
function ns.AutoShotState()
    local id = ns.idleSpell and ns.ID(ns.idleSpell)
    if not id then return "no idle spell" end
    local name = C_Spell.GetSpellName(id)
    return ("ev=%s/%s cur=%s rep=%s seen=%.0fs btn: %s"):format(tostring(autoRepeatKnown), tostring(autoRepeat),
        flagText(C_Spell.IsCurrentSpell, id), flagText(C_Spell.IsAutoRepeatSpell or function() end, id),
        GetTime() - shotSeen, ns.ButtonState and ns.ButtonState(name) or "?")
end
function ns.AutoShooting(id)
    if autoRepeat then return true end
    local now = GetTime()
    local guid = ns.GUID("target") or "hidden"
    if guid ~= shotTarget then shotTarget, shotSeen = guid, 0 end
    local on = false
    if C_Spell.IsCurrentSpell and ns.flag(ns.safe(C_Spell.IsCurrentSpell, id)) then on = true end
    if not on and C_Spell.IsAutoRepeatSpell and ns.flag(ns.safe(C_Spell.IsAutoRepeatSpell, id)) then on = true end
    if not on and ns.ButtonActive and ns.ButtonActive(C_Spell.GetSpellName(id)) then on = true end
    if on then shotSeen = now; return true end
    if autoRepeatKnown then return false end
    local speed = ns.num(ns.safe(UnitRangedDamage, "player")) or 0
    return now - shotSeen < math.max(speed, 1) + 0.5
end

-- "blocked from an action only available to the Blizzard UI": what and from where. The
-- event and the popup both lead here; the stack at that moment names the caller.
local blockedEarly = {} -- refusals before the saved variables are loaded
function ns.NoteBlocked(how, a, b, c)
    local line = ("%s %s: %s %s %s"):format(date("%H:%M:%S"), tostring(how), tostring(a), tostring(b), tostring(c))
    local where = debugstack(3, 8, 0) or "?"
    if a == ADDON or b == ADDON then ns.Print(line) end
    local t = ns.cdb and ns.cdb.blocked or blockedEarly
    if ns.cdb then ns.cdb.blocked = t end
    t[#t + 1] = line .. "\n" .. where
    while #t > 20 do table.remove(t, 1) end
end

if hooksecurefunc and StaticPopup_Show then
    hooksecurefunc("StaticPopup_Show", function(which, a, b)
        if which == "ADDON_ACTION_FORBIDDEN" or which == "ADDON_ACTION_BLOCKED" then ns.NoteBlocked("popup " .. which, a, b) end
    end)
end

-- An item on the square is suggested as -itemID: on Forever many items share one "use"
-- spell, so the spell can't tell a bandage from a potion (the glow lit the wrong button and the
-- square showed the wrong icon). itemSpells maps that key to the item for the icon and the
-- "Use" caption.
ns.itemSpells = {} -- -itemID -> itemID of the items the rotation suggested

function ns.ItemOf(id)
    return type(id) == "number" and id < 0 and -id or nil
end

-- the name of a suggestion, spell or item (for the trace)
function ns.SuggestionName(id)
    if not id then return nil end
    local itemID = ns.ItemOf(id)
    if itemID then return ns.safe(C_Item.GetItemNameByID, itemID) or ("item " .. itemID) end
    return C_Spell.GetSpellName(id)
end

-- first item from the list you carry that is off cooldown -> its key (-itemID), itemID
function ns.ReadyItem(list)
    for _, itemID in ipairs(list) do
        local count = ns.num(ns.safe(C_Item.GetItemCount, itemID))
        if count and count > 0 and itemReady(itemID) then
            ns.itemSpells[-itemID] = itemID -- the square says "Use" and shows the item's icon
            return -itemID, itemID
        end
    end
end

---------------------------------------------------------------------------
-- Rotation registry
---------------------------------------------------------------------------
ns.rotation = nil -- function() -> spellID or nil; set by a class module
ns.suggestion = nil
ns.cdSuggestion = nil -- long cooldown for the second square (ns.cdPick while the rotation runs)

---------------------------------------------------------------------------
-- Events / update loop
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
ns.frame = frame

local elapsedSuggest, elapsedLabels = 0, 0
ns.labelsDirty = true

local elapsedPlates = 0
local function update(_, elapsed)
    elapsedSuggest = elapsedSuggest + elapsed
    elapsedLabels = elapsedLabels + elapsed
    elapsedPlates = elapsedPlates + elapsed
    if elapsedPlates >= 2 then -- out of combat: learn the types of what is on screen
        elapsedPlates = 0
        if not ns.flag(UnitAffectingCombat("player")) then pcall(ns.NoteNameplates) end
    end
    if elapsedSuggest >= 0.15 then
        elapsedSuggest = 0
        local s, cd
        local helping = false
        if ns.rotation and ns.HostileTarget() then
            ns.cdPick, ns.extraPick = nil, nil
            local ok, res = pcall(ns.rotation)
            if ok then s = res elseif ns.db.debug then ns.Print("rotation error: " .. tostring(res)) end
            if ok then pcall(ns.PvPExtras) end
            cd = ns.extraPick or ns.cdPick
            ns.cdExtra = ns.extraPick ~= nil
        else
            -- between fights: pet, food, travel aspect on the first square; tracking and Read
            -- Leyline on the second
            ns.cdPick, ns.extraPick = nil, nil
            local ok, res = pcall(ns.Helper)
            if ok then s = res elseif ns.db.debug then ns.Print("helper error: " .. tostring(res)) end
            cd = ns.extraPick
            ns.cdExtra = cd ~= nil
            helping = s ~= nil or cd ~= nil
        end
        if ns.db.trace and helping and (s ~= ns.suggestion or cd ~= ns.cdSuggestion) then
            local myHp, myMana = ns.Percent("player"), ns.Percent("player", Enum.PowerType.Mana)
            ns.Trace(("helper: %s%s | me=%s/%s moving=%s %s"):format(s and ns.SuggestionName(s) or "-",
                cd and (" +" .. (ns.SuggestionName(cd) or cd)) or "",
                myHp and ("%d"):format(myHp) or "?", myMana and ("%d"):format(myMana) or "?", tostring(ns.Moving()), ns.TickTrace()))
        end
        if ns.db.trace and ns.TraceState and ns.HostileTarget() then
            local now = GetTime()
            local fighting = ns.flag(UnitAffectingCombat("player"))
            if s ~= ns.suggestion or cd ~= ns.cdSuggestion or (fighting and now - (ns.lastTrace or 0) > 1) then
                ns.lastTrace = now
                local ok, state = pcall(ns.TraceState)
                ns.Trace(("%s%s | %s"):format(s and ns.SuggestionName(s) or "-",
                    cd and (" +" .. (ns.SuggestionName(cd) or cd)) or "", ok and state or ("err " .. tostring(state))))
            end
        end
        if cd ~= nil and cd == s then cd = nil; ns.cdExtra = false end -- never the same spell twice
        if s ~= ns.suggestion or cd ~= ns.cdSuggestion or helping ~= ns.helping then
            ns.suggestion, ns.cdSuggestion, ns.helping = s, cd, helping
            ns.ShowSuggestion(s)
        end
    end
    if elapsedLabels >= (ns.labelsDirty and 0.3 or 1.0) then
        if ns.labelsDirty and ns.Census then pcall(ns.Census) end
        elapsedLabels = 0
        ns.labelsDirty = false
        ns.RefreshLabels()
    end
end

frame:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        ForeverRotationDB = ForeverRotationDB or {}
        for k, v in pairs(ns.DEFAULTS) do
            if ForeverRotationDB[k] == nil then ForeverRotationDB[k] = v end
        end
        ns.db = ForeverRotationDB
        -- what this character cast, learned kill times: per character (0.7.0; the old
        -- account-wide copies are dropped)
        ForeverRotationCharDB = ForeverRotationCharDB or {}
        ns.cdb = ForeverRotationCharDB
        ns.cdb.buffExp = ns.cdb.buffExp or {}
        ns.cdb.immune, ns.cdb.immuneNames = nil, nil -- 0.9.6: no combat log on Forever
        -- 0.10.1: the aura check read "no aura" in combat and taught false immunities
        ns.db.noDot, ns.db.noDotNames = nil, nil
        for _, line in ipairs(blockedEarly) do
            ns.cdb.blocked = ns.cdb.blocked or {}
            table.insert(ns.cdb.blocked, line)
        end
        lastExclusive = ns.cdb.lastAspect
        ns.db.buffExp, ns.db.lastAspect, ns.db.killTimes = nil, nil, nil
        if not ns.db.migratedZoneText then -- 0.2.6: zone text under the square off, icon by the nameplate instead
            ns.db.zone = false
            ns.db.migratedZoneText = true
        end
    elseif event == "PLAYER_LOGIN" then
        ns.cdb.ctype = nil -- 0.9.3: creature types are kept for the account
        seedCreatureTypes()
        ns.ScanSpellbook()
        if ns.InitClass then ns.InitClass() end
        -- the range zone means something only when you also fight from range (not pure melee)
        if ns.zoneUseful == nil then ns.zoneUseful = ns.rangeProbes ~= nil end
        ns.InitButtons()
        ns.InitIcon()
        ns.InitTooltip()
        if ns.InitOptions then ns.InitOptions() end
        frame:SetScript("OnUpdate", update)
    elseif event == "SPELLS_CHANGED" or event == "LEARNED_SPELL_IN_SKILL_LINE" then
        ns.ScanSpellbook()
        ns.labelsDirty = true
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        onCast(arg3)
    elseif event == "PLAYER_TARGET_CHANGED" then
        applied["target"] = nil
        ns.ResetComboEstimate()
        ns.labelsDirty = true
        ns.NoteCreatureType("target")
        ns.NoteTargetPicked()
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        ns.NoteCreatureType("mouseover")
    elseif event == "PLAYER_REGEN_ENABLED" then
        ns.NoteNameplates()
    elseif event == "ADDON_ACTION_FORBIDDEN" or event == "ADDON_ACTION_BLOCKED" then
        -- which call the game refused, and from where: printed, and kept for /frot blocked
        ns.NoteBlocked(event, arg1, arg2, arg3)
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        plates[arg1] = true
        ns.NoteCreatureType(arg1)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        plates[arg1] = nil
    elseif event == "PLAYER_DEAD" then
        wipe(applied)
        lastExclusive = nil
        ns.cdb.lastAspect = nil
        wipe(ns.cdb.buffExp)
    else
        ns.labelsDirty = true
    end
end)

for _, e in ipairs({
    "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED", "ADDON_LOADED", "PLAYER_LOGIN", "SPELLS_CHANGED", "LEARNED_SPELL_IN_SKILL_LINE",
    "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_DEAD",
    "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
    "PLAYER_EQUIPMENT_CHANGED", "UNIT_INVENTORY_CHANGED", "PLAYER_LEVEL_UP", "UPDATE_MOUSEOVER_UNIT", "PLAYER_REGEN_ENABLED",
}) do
    pcall(frame.RegisterEvent, frame, e)
end
frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
for _, e in ipairs({ "UNIT_ATTACK_POWER", "UNIT_RANGED_ATTACK_POWER", "UNIT_RANGEDDAMAGE", "UNIT_DAMAGE", "UNIT_STATS" }) do
    pcall(frame.RegisterUnitEvent, frame, e, "player")
end

-- what the client answers for your own health, mana and movement: readable, secret or missing
-- (printed, and kept in the saved variables for bug reports)
local function probeValue(f, ...)
    if not f then return "missing" end
    local ok, v = pcall(f, ...)
    if not ok then return "error" end
    if v == nil then return "nil" end
    if isSecret(v) then return "secret" end
    return tostring(v)
end

function ns.Probe()
    local curve = CurveConstants and CurveConstants.ScaleTo100
    local mana = Enum.PowerType.Mana
    local lines = {
        "combat=" .. probeValue(UnitAffectingCombat, "player"),
        "health=" .. probeValue(UnitHealth, "player") .. "/" .. probeValue(UnitHealthMax, "player"),
        "healthPct=" .. probeValue(UnitHealthPercent, "player", true) .. " curve=" .. probeValue(UnitHealthPercent, "player", true, curve),
        "mana=" .. probeValue(UnitPower, "player", mana) .. "/" .. probeValue(UnitPowerMax, "player", mana),
        "manaPct=" .. probeValue(UnitPowerPercent, "player", mana, false) .. " curve=" .. probeValue(UnitPowerPercent, "player", mana, false, curve),
        "pet=" .. probeValue(UnitHealth, "pet") .. " petPct=" .. probeValue(UnitHealthPercent, "pet", true, curve),
        "speed=" .. probeValue(GetUnitSpeed, "player") .. " moving=" .. probeValue(IsPlayerMoving),
        "addon: hp=" .. tostring(ns.Percent("player")) .. " mana=" .. tostring(ns.Percent("player", mana)) .. " moving=" .. tostring(ns.Moving()),
    }
    local _, instance = IsInInstance()
    lines[#lines + 1] = ("instance=%s plates=%d"):format(tostring(instance), ns.HostilePlates())
    lines[#lines + 1] = "ticks: " .. ns.TickTrace()
    local f = LowHealthFrame
    lines[#lines + 1] = "vignette=" .. tostring(ns.Vignette()) .. " frame=" .. tostring(f ~= nil)
        .. (f and (" shown=" .. probeValue(f.IsShown, f) .. " alpha=" .. probeValue(f.GetAlpha, f)) or "")
    lines[#lines + 1] = ("pulse: threshold=%s low=%s manager=%s"):format(tostring(ns.PulseThreshold()), tostring(ns.PulseLow()),
        tostring(type(CombatAudioAlertManager) == "table"))
    lines[#lines + 1] = "addon: below40=" .. tostring(ns.Below(40)) .. " below70=" .. tostring(ns.Below(70))
    local bar = PlayerFrame and (PlayerFrame.healthbar or (PlayerFrame.PlayerFrameContent
        and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer
        and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer.HealthBar))
    if bar then
        lines[#lines + 1] = "playerBar value=" .. probeValue(bar.GetValue, bar) .. " max=" .. probeValue(function() local _, m = bar:GetMinMaxValues(); return m end)
            .. " texW=" .. probeValue(function() return bar:GetStatusBarTexture():GetWidth() end) .. " barW=" .. probeValue(bar.GetWidth, bar)
    end
    -- a bar of our own fed the secret percent: does its fill width leak the number?
    local ok, r = pcall(function()
        local b = ns.probeBar
        if not b then
            b = CreateFrame("StatusBar", nil, UIParent)
            b:SetSize(100, 10); b:SetPoint("TOP", UIParent, "TOP", 0, 200); b:SetAlpha(0)
            b:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
            ns.probeBar = b
        end
        b:SetMinMaxValues(0, 100)
        b:SetValue(UnitHealthPercent("player", true, curve))
        local tex = b:GetStatusBarTexture()
        local w = tex:GetWidth()
        local _, _, _, _, right = tex:GetTexCoord()
        return ("fill w=%s texcoord=%s value=%s"):format(isSecret(w) and "secret" or tostring(w),
            isSecret(right) and "secret" or tostring(right), probeValue(b.GetValue, b))
    end)
    lines[#lines + 1] = "ownBar: " .. (ok and r or ("error " .. tostring(r)))
    if ns.idleSpell then lines[#lines + 1] = "autoShot: " .. ns.AutoShotState() end
    lines[#lines + 1] = "stamina=" .. probeValue(UnitStat, "player", 3) .. " spirit=" .. probeValue(UnitStat, "player", 5)
        .. " level=" .. probeValue(UnitLevel, "player")
    for _, l in ipairs(lines) do ns.Print(l) end
    if ns.cdb then ns.cdb.probe = { date("%H:%M:%S"), unpack(lines) } end
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local HELP = {
    "/frot - settings window (also the minimap button)",
    "/frot labels - numbers on buttons on/off",
    "/frot glow - highlight suggested spell on/off",
    "/frot icon - separate next-spell icon on/off",
    "/frot unlock | lock - move the square (free position mode)",
    "/frot scale 1.2 - icon size",
    "/frot potions - potion suggestions on/off",
    "/frot debug - print what the addon reads from your buttons",
    "/frot trace - keep a log of rotation decisions (for bug reports) on/off",
    "/frot aggro - what the aggro log has collected so far",
    "/frot spells - save your spellbook (name and id) for bug reports",
    "/frot probe - what the game lets the addon read about your health, mana and movement",
    "/frot blocked - what the game refused the addon, and from where",
}

local function toggle(key)
    ns.db[key] = not ns.db[key]
    ns.Print(key .. ": " .. (ns.db[key] and "|cff00ff00on|r" or "|cffff0000off|r"))
    ns.labelsDirty = true
    ns.ShowSuggestion(ns.suggestion)
end

SLASH_FOREVERROTATION1 = "/frot"
SLASH_FOREVERROTATION2 = "/foreverrotation"
SlashCmdList.FOREVERROTATION = function(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "labels" or cmd == "glow" or cmd == "icon" or cmd == "potions" or cmd == "trace" then
        toggle(cmd)
    elseif cmd == "unlock" or cmd == "lock" then
        ns.db.locked = (cmd == "lock")
        ns.UpdateIconLock()
        ns.Print(cmd == "lock" and "icon locked" or "icon unlocked - drag it")
    elseif cmd == "scale" and tonumber(arg) then
        ns.db.iconScale = math.max(0.5, math.min(3, tonumber(arg)))
        ns.UpdateIconLock()
    elseif cmd == "debug" then
        ns.Debug()
    elseif cmd == "aggro" then
        if ns.AggroStats then ns.AggroStats() end
    elseif cmd == "blocked" then
        local t = ns.cdb and ns.cdb.blocked
        if not t or #t == 0 then ns.Print("nothing blocked so far") end
        for _, line in ipairs(t or {}) do ns.Print(line) end
    elseif cmd == "probe" then
        ns.Probe()
    elseif cmd == "spells" then
        ns.ScanSpellbook()
        local out = {}
        for n, id in pairs(ns.known) do out[#out + 1] = ("%s=%d"):format(n, id) end
        table.sort(out)
        ns.db.spellDump = out
        ns.Print(("%d spells saved (SavedVariables after /reload)"):format(#out))
    elseif cmd == "" or cmd == "config" or cmd == "options" then
        if ns.ToggleOptions then ns.ToggleOptions() end
    else
        for _, line in ipairs(HELP) do ns.Print(line) end
    end
end
