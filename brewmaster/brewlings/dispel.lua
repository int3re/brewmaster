return function(ctx)
    local ORDER_ID, AB, RANGE, DISPEL_RADIUS = ctx.ORDER_ID, ctx.AB, ctx.RANGE, ctx.DISPEL_RADIUS
    local MS, ENEMY, FRIEND, ui = ctx.MS, ctx.ENEMY, ctx.FRIEND, ctx.ui
    local state, cast_range, count_within, brewling_cast_done = ctx.state, ctx.cast_range, ctx.count_within, ctx.brewling_cast_done

    -- Семейства призванных юнитов: IsSummoned = 1 в npc_units.json (снимок данных 2026-12-08). Имя юнита сравнивается
    -- без цифр уровня в конце (npc_dota_lycan_wolf3 -> npc_dota_lycan_wolf). Не взяты событийные юниты и постройки
    -- (надгробие, врата, портал). Эйдолоны: флаг в данных стоит только у lesser, остальные — [допущение].
    ---@type table<string, boolean>
    local SUMMONS = {}
    for _, name in ipairs({ "npc_dota_beastmaster_boar", "npc_dota_beastmaster_hawk", "npc_dota_beastmaster_thunderhide",
        "npc_dota_broodmother_spiderite", "npc_dota_broodmother_spiderling", "npc_dota_dark_troll_warlord_skeleton_warrior",
        "npc_dota_falconers_glove_hawk", "npc_dota_furion_treant", "npc_dota_furion_treant_large",
        "npc_dota_invoker_forged_spirit", "npc_dota_lesser_eidolon", "npc_dota_eidolon", "npc_dota_greater_eidolon",
        "npc_dota_dire_eidolon", "npc_dota_lycan_wolf", "npc_dota_lycan_spirit_wolf", "npc_dota_necronomicon_archer",
        "npc_dota_necronomicon_warrior", "npc_dota_visage_familiar", "npc_dota_warlock_golem",
        "npc_dota_warlock_major_imp", "npc_dota_warlock_minor_imp", "npc_dota_wraith_king_skeleton_warrior" }) do
        SUMMONS[name] = true
    end
    ---@type table<string, boolean>
    local summon_by_name = {}       -- имя юнита -> призванный ли (чтобы не разбирать строку каждый раз)

    ---@param npc CNPC
    ---@return boolean
    local function is_summon(npc)
        local name = NPC.GetUnitName(npc)
        local known = summon_by_name[name]
        if known == nil then
            known = SUMMONS[(name:gsub("_?%d+$", ""))] == true
            summon_by_name[name] = known
        end
        return known
    end

    ---Dispel Magic в эту точку не заденет врага, поднятого своим Cyclone (версия 1.16): иначе тот упал бы раньше срока.
    ---@param hero CHero
    ---@param point Vector
    ---@return boolean
    local function dispel_safe(hero, point)
        if not ui.sp_dispel_keep:Get() then return true end
        for _, enemy in pairs(Heroes.InRadius(point, DISPEL_RADIUS + 50, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(enemy) then
                for _, modifier in pairs(NPC.GetModifiers(enemy)) do
                    local ability = Modifier.GetAbility(modifier)
                    if ability and Ability.GetName(ability) == AB.cyclone then return false end
                end
            end
        end
        return true
    end

    ---Storm: Dispel Magic по вражеским призванным существам (опрос раз в 0.3 с). true — приказ отдан.
    ---Точка каста — у того призванного, вокруг которого (в области Dispel Magic) их больше всего.
    ---@param brewling Brewling
    ---@param hero CHero
    ---@param dispel CAbility
    ---@param pos Vector
    ---@param t number
    ---@return boolean
    local function dispel_summons(brewling, hero, dispel, pos, t)
        if t < state.summons_next then return false end
        state.summons_next = t + 0.3
        local range = cast_range(dispel, RANGE.dispel)
        ---@type Vector[]
        local found = {}
        for _, unit in pairs(NPCs.InRadius(pos, range + DISPEL_RADIUS, Entity.GetTeamNum(hero), ENEMY, true, true)) do
            if Entity.IsAlive(unit) and is_summon(unit) and not NPC.HasState(unit, MS.MODIFIER_STATE_INVULNERABLE) then
                found[#found + 1] = Entity.GetAbsOrigin(unit)
            end
        end
        local need = ui.sp_summons_min:Get()
        if #found < need then return false end
        local best_point, best_count = nil, 0
        for _, center in ipairs(found) do
            local point = pos:Extend2D(center, math.min(pos:Distance2D(center), range))
            local count = count_within(found, point, DISPEL_RADIUS)
            if count > best_count then best_point, best_count = point, count end
        end
        if not best_point or best_count < need or not dispel_safe(hero, best_point) then return false end
        Ability.CastPosition(dispel, best_point, false, false, false, ORDER_ID, true)
        brewling_cast_done(brewling, dispel, t)
        return true
    end

    -- У ряда нейтралок с развеиваемым активным эффектом в items.json отсутствует
    -- SpellDispellableType. Учитываем только временные положительные эффекты.
    local neutral_buffs = {
        item_kobold_cup = true,
        item_mana_draught = true,
        item_polliwog_charm = true,
        item_metamorphic_mandible = true,
        item_idol_of_screeauk = true,
    }

    ---@param enemy CHero
    ---@return boolean
    local function has_physical_barrier(enemy)
        if not NPC.GetBarriers then return true end -- старый API, ориентируемся на временный бафф
        local barriers = NPC.GetBarriers(enemy)
        local physical = barriers and barriers.physical
        return physical ~= nil and (physical.current or 0) > 0
    end

    ---На враге есть положительный эффект, который снимает обычный диспел.
    ---@param enemy CHero
    ---@param t number
    ---@return boolean
    local function has_dispellable_buff(enemy, t)
        if ui.sp_dispel_ghost:Get() and NPC.HasState(enemy, MS.MODIFIER_STATE_ATTACK_IMMUNE) then
            return true
        end
        if not ui.sp_dispel_buffs:Get() then return false end

        for _, modifier in pairs(NPC.GetModifiers(enemy)) do
            if not Modifier.IsDebuff(modifier) and Modifier.GetDieTime(modifier) - t > 0.5 then
                local ability = Modifier.GetAbility(modifier)
                local name = ability and Ability.GetName(ability) or ""
                local caster = Modifier.GetCaster(modifier)
                if not caster or Entity.IsSameTeam(caster, enemy) then
                    -- Щит раздаётся по области. Предмет и владелец могут быть вне видимости,
                    -- а сам модификатор может оставаться после исчерпания барьера.
                    local mod = Modifier.GetName(modifier) or ""
                    if name == "" then
                        name = mod:match("^modifier_(item_.+)_buff$") or mod:match("^modifier_(item_.+)_active$")
                            or mod:match("^modifier_(item_.+)$") or ""
                    end
                    if name == "item_ash_legion_shield" or mod:find("ash_legion_shield", 1, true) then
                        if has_physical_barrier(enemy) then return true end
                    elseif neutral_buffs[name] then
                        return true
                    elseif ability and caster and Ability.GetDispellableType(ability, false)
                        == Enum.DispellableTypes.SPELL_DISPELLABLE_YES then
                        return true
                    end
                end
            end
        end
        return false
    end

    ---На союзнике висит вражеский дебафф, который снимает обычное развеивание (версия 1.4).
    ---mode 1 — только если союзник при этом в безмолвии, корнях или обезоружен; mode 2 — любой такой дебафф.
    ---@param ally CHero
    ---@param mode integer
    ---@param t number
    ---@return boolean
    local function needs_dispel(ally, mode, t)
        if mode == 1 and not (NPC.IsSilenced(ally) or NPC.HasState(ally, MS.MODIFIER_STATE_ROOTED)
                or NPC.HasState(ally, MS.MODIFIER_STATE_DISARMED)) then
            return false
        end
        for _, modifier in pairs(NPC.GetModifiers(ally)) do
            if Modifier.IsDebuff(modifier) and Modifier.GetDieTime(modifier) - t > 0.7 then
                local ability = Modifier.GetAbility(modifier)
                local caster = Modifier.GetCaster(modifier)
                if ability and caster and not Entity.IsSameTeam(caster, ally)
                    and Ability.GetDispellableType(ability, false) == Enum.DispellableTypes.SPELL_DISPELLABLE_YES then
                    return true
                end
            end
        end
        return false
    end

    ---Storm: Dispel Magic по союзному герою с вражеским дебаффом. true — приказ отдан.
    ---@param brewling Brewling
    ---@param hero CHero
    ---@param dispel CAbility
    ---@param t number
    ---@return boolean
    local function dispel_ally(brewling, hero, dispel, t)
        local mode = ui.sp_dispel_ally:Get()
        local pos = Entity.GetAbsOrigin(brewling.npc)
        local range = cast_range(dispel, RANGE.dispel)
        for _, ally in pairs(Heroes.InRadius(pos, range + DISPEL_RADIUS - 100, Entity.GetTeamNum(hero), FRIEND, true, true)) do
            if ally ~= hero and Entity.IsAlive(ally) and needs_dispel(ally, mode, t) then
                local ally_pos = Entity.GetAbsOrigin(ally)
                local point = pos:Extend2D(ally_pos, math.min(pos:Distance2D(ally_pos), range))
                if dispel_safe(hero, point) then          -- версия 1.16: не опускать врага, поднятого своим Cyclone
                    Ability.CastPosition(dispel, point, false, false, false, ORDER_ID, true)
                    brewling_cast_done(brewling, dispel, t)
                    return true
                end
            end
        end
        return false
    end

    ctx.dispel_safe = dispel_safe
    ctx.dispel_summons = dispel_summons
    ctx.has_dispellable_buff = has_dispellable_buff
    ctx.dispel_ally = dispel_ally
end
