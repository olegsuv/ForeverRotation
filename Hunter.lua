local _, ns = ...

local _, class = UnitClass("player")
if class ~= "HUNTER" then return end

local SERPENT_STING, HUNTERS_MARK, ARCANE_SHOT, MULTI_SHOT = 1978, 1130, 3044, 2643
local AIMED_SHOT, RAPID_FIRE, RAPTOR_STRIKE, MONGOOSE_BITE = 19434, 3045, 2973, 1495
local WING_CLIP, CONCUSSIVE_SHOT, AUTO_SHOT = 2974, 5116, 75
local DISENGAGE, IMMOLATION_TRAP, EXPLOSIVE_TRAP = 781, 13795, 13813
local SUMMON_HAWK, SNIPER_SHOT = 1293241, 1310687
local VOLLEY, BESTIAL_WRATH, INTIMIDATION = 1510, 19574, 19577
local ASPECT_HAWK, ASPECT_MONKEY, ASPECT_CHEETAH, ASPECT_PACK, ASPECT_BEAST, ASPECT_WILD = 13165, 13163, 5118, 13159, 13161, 20043
local SCATTER_SHOT, FREEZING_TRAP, FROST_TRAP, VIPER_STING, DETERRENCE = 19503, 1499, 13809, 3034, 19263
local SCORPID_STING, CALL_PET, REVIVE_PET, MEND_PET, FEED_PET = 3043, 883, 982, 136, 6991
local TRACK_HUMANOIDS, SCARE_BEAST = 19883, 1513

-- Serpent Sting is nature poison. Immunity is set per npc in the game, but these types almost
-- always have it: mechanicals (no poison) and elementals (many are nature-immune). It can't be
-- learned per npc: in combat the game answers "no aura" for a sting that is up.
-- enUS / ruRU creature types.
local NO_STING = { ["Mechanical"] = true, ["Механизм"] = true, ["Elemental"] = true, ["Элементаль"] = true }

local function stingWorthIt()
    if ns.TargetIsPlayer() then return true end
    local ctype = ns.TargetType()
    if ctype and NO_STING[ctype] then return false end
    -- the game hides what the mob is (combat inside an instance, target picked in combat):
    -- a dungeon's elite is nearly always flesh (the mechanicals are caught by name), so it
    -- gets the sting; a hidden trash mob outside does not (no global cooldown on a poison
    -- that may not stick)
    if not ctype and ns.TargetHidden() and not ns.TargetIsTough() then return false end
    return ns.Lives(30, 8) -- dies before it ticks
end

local function name(id) return C_Spell.GetSpellName(id) end

local function dps(baseID, targets)
    local _, id = ns.Spell(baseID)
    return id and ns.DPS(id, targets) or 0
end

-- a pet is out and alive (the game says "usable" for pet spells even without one)
local function hasPet()
    if ns.flag(ns.safe(UnitExists, "pet")) ~= true then return false end
    return ns.flag(ns.safe(UnitIsDeadOrGhost, "pet")) ~= true
end

-- a mob is on you: your target, or the pet's target, is attacking you
local function mobOnMe()
    if ns.TargetOnMe() == true then return true end
    return ns.flag(ns.safe(UnitIsUnit, "pettargettarget", "player")) == true
end

local function petAlive()
    if not UnitExists("pet") then return false end
    return ns.flag(ns.safe(UnitIsDead, "pet")) ~= true
end

-- nothing to shoot: no ranged weapon, or a bow / gun with the ammo slot empty (thrown needs none)
local RANGED_SLOT, AMMO_SLOT = 18, 0
local function noAmmo()
    local ranged = ns.safe(GetInventoryItemID, "player", RANGED_SLOT)
    if not ranged then return true end
    local _, _, _, loc = ns.safe(C_Item.GetItemInfoInstant, ranged)
    if loc == "INVTYPE_THROWN" then return false end
    local ammo = ns.safe(GetInventoryItemID, "player", AMMO_SLOT)
    local count = ns.num(ns.safe(GetInventoryItemCount, "player", AMMO_SLOT))
    return not ammo or count == 0
end

-- Survival-style melee weaving: Strider Kick / Lacerate learned or Aspect of the Beast on
local function meleeSpec()
    if ns.known["Strider Kick"] or ns.known["Lacerate"] then return true end
    local beast = name(ASPECT_BEAST)
    return beast and ns.known[beast] and ns.PlayerBuff(beast) or false
end

local first = ns.first

-- how long the target has been close (melee or dead zone: a cat circling you flips between
-- the two every moment, so they count together) or away from you; an aspect swap costs a
-- global cooldown, so it waits for the range to settle
local closeSince, openSince
local function trackZone(zone)
    local now = GetTime()
    if zone == "melee" or zone == "dead" then
        closeSince, openSince = closeSince or now, nil
    else
        openSince, closeSince = openSince or now, nil
    end
end
local function closeFor(secs) return closeSince ~= nil and GetTime() - closeSince >= secs end
local function openFor(secs) return openSince ~= nil and GetTime() - openSince >= secs end

-- a spell by its classic id, else by its English name (Forever has its own ids for some)
local function sname(id, en)
    local n = name(id)
    if n and ns.known[n] then return n end
    return en
end

-- the first of these that is ready, long cooldown or not; in combat one that does no damage
-- (a trap, a fear, a stun) goes to the second square and the walk goes on
local function now(...)
    for i = 1, select("#", ...) do
        local ok, id = (select(i, ...))()
        if ok and ns.Place(id) then return id end
    end
end

-- the target is held by your Scatter Shot or Freezing Trap: any damage frees it.
-- In a battleground the game hides the trap's aura: a Freezing Trap dropped with the enemy next
-- to you is taken as sprung for the next few seconds (it arms in about a second, holds 10 s or
-- more; a resist shows soon enough).
local HOLDS = { "Freezing Trap Effect", "Freezing Trap", "Wyvern Sting" }
local TRAP_HOLD_FROM, TRAP_HOLD_TO = 1, 7
local trapAt -- when the last Freezing Trap went down next to an enemy player (nil after)
local function heldByMe()
    if ns.DebuffUp(sname(SCATTER_SHOT, "Scatter Shot")) then return true end
    if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        for _, n in ipairs(HOLDS) do
            local aura = ns.safe(C_UnitAuras.GetAuraDataBySpellName, "target", n, "HARMFUL|PLAYER")
            if aura ~= nil and not ns.isSecret(aura) then return true end
        end
    end
    if trapAt then
        local since = GetTime() - trapAt
        if since >= TRAP_HOLD_FROM and since <= TRAP_HOLD_TO then return true end
        if since > TRAP_HOLD_TO then trapAt = nil end
    end
    return false
end

-- a Freezing Trap was just cast: with an enemy player next to you it springs at once
local function noteTrap()
    local trap = sname(FREEZING_TRAP, "Freezing Trap")
    if ns.RecentCasts(trap, 1) == 0 then return end
    if trapAt and GetTime() - trapAt < 2 then return end
    if ns.TargetIsPlayer() == true and ns.flag(ns.safe(CheckInteractDistance, "target", 3)) == true then
        trapAt = GetTime()
    end
end

--[[ Enemy players (Forever and classic hunter PvP guides, 12/2026): all traps share one 30 s
  cooldown and go at your feet; a melee player on you is held in turn by Scatter Shot (4 s, then
  the trap under it), Freezing Trap (10-20 s), Intimidation (3 s, instant: Scare Beast is cast
  during it), Scare Beast (10-20 s fear, 10 yd, 1.5 s cast: cat and bear druids are beasts, and
  shapeshifting clears slows and roots but not a fear or a trap), Frost Trap with two of them;
  Wing Clip (50 % slow) when all of it is on cooldown, then the melee strikes. Aspect of the
  Monkey with one in your face (dodge, doubled on Forever), Hawk at range. Concussive Shot keeps
  a chaser slowed; Viper Sting drains a caster's or healer's mana (nothing on a shapeshifted
  druid), Scorpid Sting cuts a manaless fighter's hit chance (one sting of yours per target);
  Hunter's Mark at range and on a held target: a marked druid or rogue can't slip into stealth.
  Damage frees a target held by Scatter Shot or Freezing Trap (your pet's too). Disengage only
  drops threat on Forever: no use against players.
  Returns a spell, "hold" (don't hit the target) or nil (the normal rotation goes on). ]]
local function pvp(zone, onMe)
    if heldByMe() then return "hold" end
    local close = zone == "melee" or zone == "dead"
    local wing = sname(WING_CLIP, "Wing Clip")
    if close then
        return now(
            -- about to die with a player on you: dodge and parry for a few seconds
            function() if onMe ~= false and ns.Below(40) == true then return ns.Ready(sname(DETERRENCE, "Deterrence")) end end,
            -- Scatter Shot first: the trap goes under the disoriented target (see "hold")
            function() return ns.Ready(sname(SCATTER_SHOT, "Scatter Shot"), true) end,
            -- a trap at your feet: they stand in it. Frost Trap when more of them come along
            function() if ns.EnemyCount(MULTI_SHOT) >= 2 then return ns.Ready(sname(FROST_TRAP, "Frost Trap")) end end,
            function() return ns.Ready(sname(FREEZING_TRAP, "Freezing Trap")) end,
            -- the pet's stun, instant; Scare Beast is cast while it holds
            function() if hasPet() then return ns.Ready(INTIMIDATION) end end,
            -- a beast-shaped druid (or something without mana that may be one): fear it
            function() if ns.TargetMelee() ~= false then return ns.Ready(sname(SCARE_BEAST, "Scare Beast"), true) end end,
            function() return ns.Ready(sname(FROST_TRAP, "Frost Trap")) end,
            function() if not ns.DebuffUp(wing) then return ns.Ready(wing, true) end end
        )
    end
    local melee = ns.TargetMelee()
    local viper = sname(VIPER_STING, "Viper Sting")
    local theirMana = ns.Percent("target", Enum.PowerType.Mana)
    local feared = ns.DebuffUp(sname(SCARE_BEAST, "Scare Beast"))
    return now(
        -- a healer or caster mid-cast: Scatter Shot stops the cast
        function() if ns.TargetUsesMana() == true and ns.TargetCasting() == true then return ns.Ready(sname(SCATTER_SHOT, "Scatter Shot"), true) end end,
        -- it runs in fear: the Mark now, so it can't vanish into stealth when the fear ends
        function() if feared and not ns.DebuffUp(name(HUNTERS_MARK)) then return ns.Ready(HUNTERS_MARK, true) end end,
        -- someone coming for you: keep them slowed (not a feared one: it runs anyway)
        function()
            if not feared and (onMe == true or melee == true) and not ns.DebuffUp(sname(CONCUSSIVE_SHOT, "Concussive Shot")) then
                return ns.Ready(CONCUSSIVE_SHOT, true)
            end
        end,
        -- drain a caster's or healer's mana
        function()
            if ns.TargetUsesMana() == true and (theirMana == nil or theirMana >= 10) and not ns.DebuffUp(viper) then
                return ns.Ready(viper, true)
            end
        end,
        -- no mana to drain (warriors, rogues, cat / bear druids): Scorpid Sting, they hit less often
        function()
            local scorpid = sname(SCORPID_STING, "Scorpid Sting")
            if ns.TargetUsesMana() == false and not ns.DebuffUp(scorpid) then
                return ns.Ready(scorpid, true)
            end
        end
    )
end

---------------------------------------------------------------------------
-- The pet between fights. A dead pet leaves no unit behind, so its death is remembered: seen
-- dead, or gone with almost no health left. Revive Pet then, Call Pet otherwise.
---------------------------------------------------------------------------
local petHp, petWas, petName
local function watchPet()
    if not ns.cdb then return end
    local exists = ns.flag(ns.safe(UnitExists, "pet")) == true
    if exists then
        local dead = ns.flag(ns.safe(UnitIsDead, "pet"))
        if dead ~= nil then ns.cdb.petDead = dead end
        petHp = ns.Percent("pet") or petHp
        local n = ns.safe(UnitName, "pet")
        if type(n) == "string" and not ns.isSecret(n) then petName = n end
    elseif petWas then
        -- gone: dead when its health was nearly out, it was just being hit, or you were
        -- fighting (nobody dismisses a pet mid-fight). On Forever its health and "dead" are
        -- secret, so this is what there is
        if (petHp and petHp < 20) or ns.PetTicked(5) or ns.flag(UnitAffectingCombat("player")) then
            ns.cdb.petDead = true
        end
        petHp = nil
    end
    petWas = exists
end

-- the game's own words on the pet: "Your pet is dead" when Call Pet fails, "Fox dies." in the
-- combat chat, a Revive Pet or Call Pet that went through (the pet is back)
local petEvents = CreateFrame("Frame")
pcall(petEvents.RegisterEvent, petEvents, "UI_ERROR_MESSAGE")
pcall(petEvents.RegisterEvent, petEvents, "CHAT_MSG_COMBAT_FRIENDLY_DEATH") -- not on every client
pcall(petEvents.RegisterUnitEvent, petEvents, "UNIT_SPELLCAST_SUCCEEDED", "player")
petEvents:SetScript("OnEvent", function(_, event, a, b, c)
    if not ns.cdb then return end
    if event == "UI_ERROR_MESSAGE" then
        if type(b) ~= "string" or ns.isSecret(b) then return end
        local m = b:lower()
        if m:find("pet is dead", 1, true) or m:find("питомец мертв", 1, true) or m:find("питомец мёртв", 1, true) then
            ns.cdb.petDead = true
        end
    elseif event == "CHAT_MSG_COMBAT_FRIENDLY_DEATH" then
        if type(a) ~= "string" or ns.isSecret(a) or not petName then return end
        local dies = UNITDIESOTHER and UNITDIESOTHER:format(petName)
        if dies and a == dies then ns.cdb.petDead = true end
    else
        local n = ns.num(c) and C_Spell.GetSpellName(c)
        if n and (n == sname(REVIVE_PET, "Revive Pet") or n:find("^Call Pet")) then ns.cdb.petDead = false end
    end
end)

-- happiness 1..3 (unhappy / content / happy), nil when the game won't say: C_PetInfo on
-- Forever, the old global elsewhere, else the pet frame's smiley (an atlas secure code set)
local function petHappiness()
    local f = C_PetInfo and C_PetInfo.GetPetHappiness or GetPetHappiness
    if f then
        local h = ns.num(ns.safe(f))
        if h then return h end
    end
    local tex = PetFrameHappiness and PetFrameHappiness.Texture
    if tex and tex.GetAtlas then
        local atlas = ns.safe(tex.GetAtlas, tex)
        if atlas == "UI-PetMad" then return 1 end
        if atlas == "UI-PetNeutral" then return 2 end
        if atlas == "UI-PetHappiness" then return 3 end
    end
end

-- content counts as hungry: it is 100 % damage, but loyalty only grows from happy
local function petHappy()
    local h = petHappiness()
    return h == nil or h >= 3
end

-- is this tracking on? true / false / nil (the game doesn't say)
local function trackingOn(spell)
    local M = C_Minimap
    if M and M.GetNumTrackingTypes and M.GetTrackingInfo then
        for i = 1, ns.num(ns.safe(M.GetNumTrackingTypes)) or 0 do
            local info, _, active = ns.safe(M.GetTrackingInfo, i)
            if type(info) == "table" then
                if info.name == spell then return info.active and true or false end
            elseif info == spell then
                return active and true or false
            end
        end
    end
    if GetTrackingTexture then
        local tex = ns.safe(GetTrackingTexture)
        if tex then return tex == C_Spell.GetSpellTexture(spell) end
    end
    return nil
end

-- in a battleground or arena: Track Humanoids shows the enemy players on the minimap
local function pvpTracking()
    local _, instance = IsInInstance()
    if instance ~= "pvp" and instance ~= "arena" then return nil end
    local track = sname(TRACK_HUMANOIDS, "Track Humanoids")
    if not ns.known[track] or trackingOn(track) ~= false then return nil end
    local ok, id = ns.Ready(track); if ok then return id end
end

-- the pet back, healed and fed (out of combat)
local function petCare()
    watchPet()
    if (UnitLevel("player") or 1) >= 10 then
        if ns.flag(ns.safe(UnitExists, "pet")) ~= true or ns.flag(ns.safe(UnitIsDead, "pet")) == true or ns.cdb.petDead then
            local revive = sname(REVIVE_PET, "Revive Pet")
            local call = sname(CALL_PET, "Call Pet")
            if not ns.known[call] then
                for n in pairs(ns.known) do
                    if n:find("^Call Pet") then call = n; break end
                end
            end
            local okCall, callID = ns.Ready(call)
            if ns.cdb.petDead or not okCall then
                local ok, id = ns.Ready(revive); if ok then return id end
            end
            if okCall then return callID end
        else
            -- under 70 %, or (its health hidden, as on Forever) still ticking up 4 s after the fight
            local php = ns.Percent("pet")
            if (php and php < 70) or (php == nil and ns.PetHurtFor() >= 4) then
                local ok, id = ns.Ready(sname(MEND_PET, "Mend Pet")); if ok then return id end
            end
            if not petHappy() then
                local ok, id = ns.Ready(sname(FEED_PET, "Feed Pet")); if ok then return id end
            end
        end
    end
end

-- what to do between fights: the pet first, then food / drink, then the travel aspect;
-- Track Humanoids on the second square, it goes alongside
local function helper()
    ns.Extra(pvpTracking())
    local pet = petCare(); if pet then return pet end
    local rest = ns.RestHelp(); if rest then return rest end
    -- running somewhere: Aspect of the Cheetah (alone only: Pack would daze the party when hit;
    -- in a battleground not with an enemy on screen: the first hit dazes you)
    if ns.MovingFor(1) then
        local _, instance = IsInInstance()
        local enemies = (instance == "pvp" or instance == "arena") and ns.HostilePlates() or 0
        local cheetah = name(ASPECT_CHEETAH)
        if enemies == 0 and cheetah and ns.known[cheetah] and not ns.PlayerBuff(cheetah) then
            local ok, id = ns.Ready(ASPECT_CHEETAH); if ok then return id end
        end
    end
end

--[[ Priority, from the Forever leveling and spec guides (Maxroll, Mobalytics, Method, Icy Veins, 11/2026):
  Opener: Hunter's Mark (not on mobs that die fast), pet in, Serpent Sting (same), Aimed Shot (baseline
  at 20, hardest hit; shares its 6 s cooldown with Multi-Shot), Summon Hawk (keep 2 out; shares its
  cooldown with Arcane Shot), Arcane Shot when 2 hawks are out, mana is low or the mob dies fast.
  2+ enemies: Multi-Shot instead of Aimed Shot; big packs: Volley (40, no cooldown).
  Melee (Survival weave): Mongoose Bite when lit, Raptor Strike (no global cooldown), Strider Kick,
  Lacerate when not ticking, Immolation Trap on a mob that lives 15 s (traps work in combat, 30 s shared).
  Melee for ranged specs: hand the mob to the pet (Disengage), trap, Raptor, Wing Clip and step back.
  Out of ammo: Aspect of the Monkey (dodge) and the melee strikes, no shots, no stepping back. ]]
local function rotation()
    local mana = ns.Percent("player", Enum.PowerType.Mana)
    local fighting = ns.flag(UnitAffectingCombat("player"))
    ns.PotionCheck(true, { ARCANE_SHOT, SERPENT_STING })
    watchPet()
    -- Track Humanoids in a battleground goes on the second square, whatever the fight does
    ns.Extra(pvpTracking())
    -- an enemy targeted before the pull: the pet back first, eat / drink if low
    if not fighting and ns.db.helper and not ns.Eating() then
        ns.LeylineExtra()
        local s = petCare() or ns.RestHelp(); if s then return s end
    end

    local zone = ns.Zone()
    local tough = ns.TargetIsTough()
    local lives = ns.Lives(50, 10) -- worth a DoT / mark / hawk
    local melee = meleeSpec()
    local onMe = ns.TargetOnMe()
    local dry = noAmmo()
    local player = ns.TargetIsPlayer() == true

    -- aspect: Monkey with nothing to shoot, Beast for melee weaving, Hawk for shooting.
    -- Against players it waits for the peel (below): with one in your face the trap, the stun
    -- and the clip come first, and the aspect is Monkey (dodge) rather than Hawk
    local close = zone == "melee" or zone == "dead"
    trackZone(zone)
    local function aspect()
        if dry or (player and close and closeFor(1.5)) then
            local monkey = name(ASPECT_MONKEY)
            if monkey and ns.known[monkey] and not ns.PlayerBuff(monkey) then
                local ok, id = ns.Ready(ASPECT_MONKEY); if ok then return id end
            end
        elseif melee then
            local beast = name(ASPECT_BEAST)
            if beast and ns.known[beast] and not ns.PlayerBuff(beast) then
                local ok, id = ns.Ready(ASPECT_BEAST); if ok then return id end
            end
        elseif not player or openFor(2) then
            local hawk = name(ASPECT_HAWK)
            local falcon = "Aspect of the Falcon" -- Hawk's attack power for melee too, counts as fine
            if hawk and ns.known[hawk] and not ns.PlayerBuff(hawk) and not (ns.known[falcon] and ns.PlayerBuff(falcon)) then
                local ok, id = ns.Ready(ASPECT_HAWK); if ok then return id end
            end
        end
    end
    -- in combat the first square is for damage: an aspect, a heal, a bandage go to the second
    local function aside(id)
        if id and fighting then ns.Extra(id); return nil end
        return id
    end

    -- the pet is about to die: heal it (not with a player on you, you need the global cooldowns).
    -- Its health hidden (instance combat): a mob on the pet that has been hitting it for 8 s,
    -- once per 15 s. Before the aspect: the second square shows one thing
    if hasPet() and not (player and onMe == true) and ns.Lives(30, 6) then
        local php = ns.Percent("pet")
        local mend = sname(MEND_PET, "Mend Pet")
        local tanking = ns.flag(ns.safe(UnitIsUnit, "targettarget", "pet")) == true
            or ns.flag(ns.safe(UnitIsUnit, "pettargettarget", "pet")) == true
        if (php and php < 30)
            or (php == nil and tanking and ns.PetHurtFor() >= 8 and ns.RecentCasts(mend, 15) == 0) then
            local ok, id = ns.Ready(mend)
            local s = ok and aside(id); if s then return s end
        end
    end

    if not (player and close) then
        local a = aside(aspect()); if a then return a end
    end

    -- ===== enemy players: peel, slow, drain; nothing that frees a target you hold =====
    if player then
        noteTrap()
        local pick = pvp(zone, onMe)
        -- held by your trap / Scatter Shot: nothing that hits it. Hunter's Mark does no damage
        -- (and a marked druid or rogue can't slip away in stealth), then a bandage, the pet.
        -- None of it is damage: in combat it goes to the second square, the first stays empty
        if pick == "hold" then
            -- disoriented by Scatter Shot: the trap under it holds it on when the disorient ends
            if ns.DebuffUp(sname(SCATTER_SHOT, "Scatter Shot")) and not trapAt then
                local ok, id = ns.Ready(sname(FREEZING_TRAP, "Freezing Trap")); if ok then return aside(id) end
            end
            if not ns.DebuffUp(name(HUNTERS_MARK)) then
                local ok, id = ns.Ready(HUNTERS_MARK, true); if ok then return aside(id) end
            end
            local b = ns.Bandage(70); if b then return aside(b) end
            if hasPet() then
                local php = ns.Percent("pet")
                if (php and php < 50) or (php == nil and ns.PetHurtFor() >= 2) then
                    local ok, id = ns.Ready(sname(MEND_PET, "Mend Pet")); if ok then return aside(id) end
                end
            end
            return nil
        end
        if pick then return pick end
        if close then
            local a = aside(aspect()); if a then return a end
        end
    end

    -- ===== out of ammo: fight in melee (the arrow says "step closer" until you are there) =====
    -- no Hunter's Mark: it only adds ranged attack power
    if dry then
        local lacerate = "Lacerate"
        if zone ~= "melee" then return nil end
        return first(
            function() return ns.Ready(MONGOOSE_BITE) end,
            function() return ns.Ready(RAPTOR_STRIKE) end,
            function() return ns.ReadyName("Strider Kick", true) end,
            function() if ns.known[lacerate] and lives and not ns.DebuffUp(lacerate) then return ns.ReadyName(lacerate, true) end end,
            function() if lives then return ns.Ready(IMMOLATION_TRAP) end end,
            function() if lives then return ns.Ready(EXPLOSIVE_TRAP) end end,
            function() return ns.ReadyName("Counterattack", true) end,
            function() if ns.flag(ns.safe(UnitIsPlayer, "target")) and not ns.DebuffUp(name(WING_CLIP)) then return ns.Ready(WING_CLIP) end end
        )
    end

    -- ===== melee range =====
    if zone == "melee" then
        local lacerate = "Lacerate"
        return first(
            function() return ns.Ready(MONGOOSE_BITE) end,
            function() return ns.Ready(RAPTOR_STRIKE) end, -- replaces the next swing, no global cooldown
            function() return ns.ReadyName("Strider Kick", true) end,
            function() if ns.known[lacerate] and lives and not ns.DebuffUp(lacerate) then return ns.ReadyName(lacerate, true) end end,
            function() if not melee and hasPet() and mobOnMe() and ns.Lives(30, 4) then return ns.Ready(INTIMIDATION) end end,
            function() if not melee and not player and onMe == true and petAlive() then return ns.Ready(DISENGAGE) end end,
            function() if lives then return ns.Ready(EXPLOSIVE_TRAP) end end,
            function() if lives then return ns.Ready(IMMOLATION_TRAP) end end,
            function() if not melee and onMe ~= false then return ns.Ready(WING_CLIP) end end,
            function() return ns.ReadyName("Counterattack", true) end
        )
    end

    local manaOk = mana == nil or mana >= 30
    local enemies = ns.EnemyCount(MULTI_SHOT)

    -- ===== shooting range =====
    local okAimed, aimedID = ns.Ready(AIMED_SHOT, true)
    local okMulti, multiID = ns.Ready(MULTI_SHOT, true)
    local hawks = ns.RecentCasts(name(SUMMON_HAWK) or "Summon Hawk", 18)

    return first(
        -- the mob runs at you (not the pet): slow it before it reaches you
        -- a mob on you (yours or the pet's target, not on the tank): the pet's stun first, any
        -- mob that won't die on its own in a moment; it acts on the pet's target
        function() if hasPet() and mobOnMe() and ns.Lives(30, 4) then return ns.Ready(INTIMIDATION) end end,
        function() if onMe == true and zone == "shoot" then return ns.Ready(CONCUSSIVE_SHOT, true) end end,
        -- packs
        function() if enemies >= 3 then return ns.Ready(VOLLEY, true) end end,
        function() if enemies >= 2 then return okMulti, multiID end end,
        -- the Mark on mobs that will live (players: at range, with nobody on you). By default on
        -- the second square, the shots keep the first; it does no damage, nothing waits for it
        function()
            if player and (zone ~= "shoot" and zone ~= "far" or onMe == true) then return end
            if not lives or ns.DebuffUp(name(HUNTERS_MARK)) then return end
            local ok, id = ns.Ready(HUNTERS_MARK, true)
            if not ok then return end
            if ns.db.markExtra then ns.Extra(id) return end
            return ok, id
        end,
        -- one sting of yours per target: not over your Viper Sting
        function()
            if manaOk and stingWorthIt() and lives and not ns.DebuffUp(name(SERPENT_STING))
                and not ns.DebuffUp(sname(VIPER_STING, "Viper Sting"))
                and not ns.DebuffUp(sname(SCORPID_STING, "Scorpid Sting")) then
                return ns.Ready(SERPENT_STING, true)
            end
        end,
        -- cooldowns on elites and players
        -- long cooldowns: bosses and elites that take a while, not dungeon trash
        function() if (ns.BigFight() or player) and hasPet() then return ns.Ready(BESTIAL_WRATH) end end,
        function() if ns.BigFight() or player then return ns.Ready(RAPID_FIRE) end end,
        -- dying mob: an instant Arcane Shot, not a 2 s cast
        function() if not lives then return ns.Ready(ARCANE_SHOT, true) end end,
        -- Aimed Shot: hardest hit (Multi-Shot instead when it hits more)
        -- (not with a player on you: the cast gets pushed back and you can't move)
        function()
            if okAimed and not (player and onMe == true) and (not okMulti or dps(AIMED_SHOT, 1) >= dps(MULTI_SHOT, enemies)) then
                return okAimed, aimedID
            end
        end,
        -- Sniper Shot: a 4 s cast, so only on a fight that lasts, and only when it out-damages
        -- Arcane Shot per second of your time
        function()
            if ns.BigFight() and manaOk and dps(SNIPER_SHOT, 1) >= dps(ARCANE_SHOT, 1) then
                return ns.Ready(SNIPER_SHOT, true)
            end
        end,
        -- Summon Hawk (keep 2 out on mobs that live) or Arcane Shot (same cooldown)
        function() if hawks < 2 and lives and manaOk then return ns.Ready(SUMMON_HAWK, true) end end,
        function() if manaOk or not lives then return ns.Ready(ARCANE_SHOT, true) end end,
        -- Multi-Shot as a filler only on your own pack: it hits the next party's mob too
        function() if manaOk and enemies >= 2 then return okMulti, multiID end end
    )
end

-- hunter-only trace fields, after the generic state
function ns.TraceExtra()
    local out = {}
    out[#out + 1] = "near=" .. tostring(ns.flag(ns.safe(CheckInteractDistance, "target", 3)))
    local _, wc = ns.Spell(WING_CLIP)
    out[#out + 1] = "wing=" .. tostring(wc and ns.InRange(wc))
    out[#out + 1] = "stingUp=" .. tostring(ns.DebuffUp(name(SERPENT_STING)))
    out[#out + 1] = "hawkUp=" .. tostring(ns.PlayerBuff(name(ASPECT_HAWK)))
    out[#out + 1] = ("pvp=%s mana=%s melee=%s class=%s held=%s"):format(tostring(ns.TargetIsPlayer()),
        tostring(ns.TargetUsesMana()), tostring(ns.TargetMelee()), tostring(ns.TargetClassFile()), tostring(heldByMe()))
    out[#out + 1] = ns.TargetTypeTrace()
    return table.concat(out, " ")
end

-- Where the target is for a hunter: melee (~5 yd), dead zone (5-8 yd, no shots),
-- shoot (8-35 yd) or too far. nil when unknown or no hostile target.
local function firstAnswer(list)
    for _, b in ipairs(list) do
        local _, id = ns.Spell(b)
        if id then
            local r = ns.InRange(id)
            if r ~= nil then return r end
        end
    end
    return nil
end

local function rangeZone()
    if not ns.HostileTarget() then return nil end
    local melee = firstAnswer({ WING_CLIP, MONGOOSE_BITE })
    local near = ns.flag(ns.safe(CheckInteractDistance, "target", 3)) -- about 10 yd
    if melee == nil and near == false then melee = false end
    if melee == true then return "melee" end
    local shoot = firstAnswer({ ARCANE_SHOT, SERPENT_STING, CONCUSSIVE_SHOT })
    if shoot == nil then shoot = ns.InRange(AUTO_SHOT) end
    if shoot == true then return "shoot" end
    if near == true then
        -- inside 10 yd but no shot: dead zone, or melee when we had no melee probe
        if melee == nil then return "melee" end -- no melee probe learned yet: close enough to hit
        return "dead"
    end
    if shoot == false then return "far" end
    return nil
end

-- out of ammo the only place to fight is melee: anything farther is "too far"
function ns.RangeZone()
    local z = rangeZone()
    if z and z ~= "melee" and noAmmo() then return "far" end
    return z
end

function ns.InitClass()
    ns.durations["Lacerate"] = ns.durations["Lacerate"] or 21
    for _, id in ipairs({ ASPECT_HAWK, ASPECT_MONKEY, ASPECT_CHEETAH, ASPECT_PACK, ASPECT_BEAST, ASPECT_WILD }) do
        local n = name(id)
        if n then ns.exclusiveBuffs[n] = true end
    end
    ns.exclusiveBuffs["Aspect of the Falcon"] = true
    local mark = name(HUNTERS_MARK)
    if mark then ns.durations[mark] = 120 end
    local sting = name(SERPENT_STING)
    if sting then ns.durations[sting] = 15 end
    -- remembered from the cast when the game hides the target's auras (battlegrounds)
    ns.durations[sname(VIPER_STING, "Viper Sting")] = 8
    ns.durations[sname(WING_CLIP, "Wing Clip")] = 10
    ns.durations[sname(CONCUSSIVE_SHOT, "Concussive Shot")] = 4
    ns.durations[sname(SCATTER_SHOT, "Scatter Shot")] = 4
    ns.durations[sname(SCORPID_STING, "Scorpid Sting")] = 20
    ns.durations[sname(SCARE_BEAST, "Scare Beast")] = 10
    -- no damage: in combat on the second square (aspects and Mend Pet go there by aside();
    -- Hunter's Mark by its own option; Rapid Fire and Bestial Wrath by their long cooldown)
    for _, s in ipairs({ { INTIMIDATION, "Intimidation" }, { DISENGAGE, "Disengage" },
            { CONCUSSIVE_SHOT, "Concussive Shot" }, { FREEZING_TRAP, "Freezing Trap" }, { FROST_TRAP, "Frost Trap" },
            { SCARE_BEAST, "Scare Beast" }, { DETERRENCE, "Deterrence" }, { VIPER_STING, "Viper Sting" },
            { SCORPID_STING, "Scorpid Sting" }, { MEND_PET, "Mend Pet" } }) do
        ns.support[sname(s[1], s[2])] = true
    end
    ns.zoneUseful = true
    ns.aoeRange = MULTI_SHOT -- enemies counted within shooting range
    ns.traceSpells = { HUNTERS_MARK, SERPENT_STING, ARCANE_SHOT, MULTI_SHOT, AIMED_SHOT, RAPTOR_STRIKE, 1259705 } -- + Read Leyline
    ns.rotation = rotation
    ns.classHelper = helper
end
