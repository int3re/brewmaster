-- Lua 5.4. Проверка переноса меню без запуска игры или записи в действующий профиль.
local root = debug.getinfo(1, "S").source:match("^@(.*[/\\])tests[/\\]") or "./"
local source = os.getenv("BREW_TEST_SOURCE")
if not source then
    local f = io.open(root .. "scripts/brew_loader.lua", "rb")
    if f then f:close() end
    source = root .. (f and "scripts/" or "")
end
local function import(name) return dofile(source .. "brewmaster/" .. name .. ".lua") end
local old = "General/Main/Brewmaster/"
local new = "Heroes/Hero List/Brewmaster [Lua]/"
local hero = "Main Settings/Hero Settings/"
local key = "Combo/Hero Settings/Combo key"
local main = "Main Settings/Updates/"
local saved, nodes, marker, metadata, messages
local function reset()
    saved, nodes, marker, metadata, messages = {}, {}, {}, "{}", {}
end
local function log(line)
    messages[#messages + 1] = line
    assert(not line:find("errors") and not line:find("Cannot restore"), line)
end
Log = {Write = log}
Enum = {Attributes = {DOTA_ATTRIBUTE_ALL=3}, ButtonCode = {KEY_NONE=0}, GroupSide={Left=0,Right=1},
    TeamType={}, DrunkenBrawlerState={}, ModifierState={}, DamageTypes={}}
Localizer = {Get = function() return "Включено" end}
Steam = {GetGameLanguage = function() return "russian" end}
Engine = {GetCheatDirectory = function() return "T:\\test" end,
    GetHeroIDByName = function(name) assert(name == "npc_dota_hero_brewmaster") return 78 end}
Config = {ReadInt = function(_,key) return marker[key] or 0 end, WriteInt = function(_, key, value) marker[key] = value end}
Vec2 = function() return {} end

local mt = {}
mt.__index = mt
local function make(path, kind, value, parent)
    local result = setmetatable({path=path,kind=kind,value=value,parent=parent},mt)
    if saved[path] ~= nil then result.value = saved[path] end
    nodes[path] = result
    return result
end
local function child(parent, name, kind, value)
    return make(parent.path:gsub("/$", "") .. "/" .. name, kind, value, parent)
end
function mt:Parent() return self.parent end
function mt:Find(name) return nodes[self.path .. "/" .. name] end
function mt:Create(name) return child(self,name,"section") end
function mt:ForceLocalization(text) self.text = text end
function mt:Visible(on) self.visible = on end
function mt:SearchHidden(on) self.hidden = on end
function mt:Disabled(on) self.disabled = on end
function mt:LinkHero(id,attr) self.id, self.attr = id,attr end
function mt:Image(path) self.image = path end
function mt:Icon() end
function mt:Button(name) return child(self,name,"button") end
function mt:Label(name) return child(self,name,"label") end
function mt:Gear(name) return child(self,name,"gear") end
function mt:Switch(name,def) return child(self,name,"switch",def) end
function mt:Slider(name,_,_,def) return child(self,name,"slider",def) end
function mt:Combo(name,items,def)
    local w = child(self,name,"combo",def)
    if type(w.value) == "string" then
        local value = w.value
        w.value = def
        for i,v in ipairs(items) do if v == value then w.value = i-1 end end
    end
    return w
end
function mt:Bind(name)
    local w = child(self,name,"bind",{0,-1})
    w.Buttons = function(b) return b.value[1],b.value[2] end
    -- Список клавиш живёт отдельно от Visible родительской вкладки.
    w.island = true
    w.ShowInBindIsland = function(b,on)
        if on ~= nil then b.island = on end
        return b.island
    end
    return w
end
function mt:MultiSelect(name,entries)
    local w = child(self,name,"multi",{})
    w:Update(entries)
    if saved[w.path] then w.value = saved[w.path] end
    if saved[w.path.."_internal_order"] then w.items = saved[w.path.."_internal_order"] end
    return w
end
function mt:Update(entries)
    if self.kind ~= "multi" then return end
    self.items,self.value = {},{}
    for i,entry in ipairs(entries) do self.items[i],self.value[entry[1]]=entry[1], entry[3] end
end
function mt:List() return self.items end
function mt:DragAllowed() end
function mt:Get(id)
    if self.kind == "multi" then return self.value[id] == true end
    return self.value
end
function mt:Set(first,second)
    if self.kind == "bind" then self.value = {first,second}
    elseif self.kind == "multi" then
        self.value = {}
        for _,id in ipairs(first) do self.value[id]=true end
    else self.value = first end
    if self.cb then self.cb() end
end
function mt:SetCallback(cb) self.cb = cb end
Menu = {}
function Menu.Create(first,section,second,third,name)
    local prefix = table.concat({first,section,second,""},"/")
    assert(prefix == old or prefix == new, "unexpected menu " .. prefix)
    local p2 = nodes[prefix] or make(prefix,"tab2")
    local p3 = nodes[prefix..third] or make(prefix..third,"tab3",nil,p2)
    return p3:Find(name) or child(p3,name,"group")
end
local tab_names = {"Combo", "Items", "Split", "Панды", "Stance", "HUD", "Обновления"}
local function run(bootstrap)
    nodes = {}
    local incoming
    if bootstrap then
        local group
        if bootstrap == "tabs" then
            group = Menu.Create("Heroes","Hero List","Brewmaster [Lua]","Combo","Updates")
            incoming = {layout = "tabs", auto = group:Switch("Auto-update",true)}
        elseif bootstrap == new then
            group = Menu.Create("Heroes","Hero List","Brewmaster [Lua]","Main Settings","Updates")
            incoming = {layout = "Brewmaster [Lua]", auto = group:Switch("Auto-update",true)}
        else
            group = Menu.Create("General","Main","Brewmaster","Main Settings","Updates")
            incoming = {}
        end
        incoming.group = group
        incoming.enabled = group:Switch("Use int3re releases",true)
    end
    local open = io.open
    io.open = function(path,mode)
        assert(path == "T:\\test\\gui.json" and mode == "rb", path)
        if not metadata then return nil end
        return {read=function() return metadata end, close=function() return true end}
    end
    local profile=import("menu/profile")(import,incoming)
    io.open = open
    local prior = profile.old
    local ctx = {version="test", script={}, profile=profile, updates=profile.updates, release={failed=function() return "" end}}
    for _,name in ipairs(import("core/catalog")) do
        import(name)(ctx)
        if name == "menu/dependencies" then break end
    end
    profile.finish()
    local enabled = ctx.ui.enabled:Get()
    assert(not ctx.ui.key:ShowInBindIsland(), "bind visible before the hero is selected")
    ctx.ui.enabled:Set(true)
    ctx.bind_scope(true, false)
    local available, combo, pressed = 0,0,0
    for path,w in pairs(nodes) do
        if w.kind=="bind" and w:ShowInBindIsland() then
            available=available+1
            if path:match("/Combo key$") then
                combo=combo+1
                if w:Buttons()==318 then pressed=pressed+1 end
            end
        end
    end
    assert(combo==1 and available==9, ("Binds Island: %d combo entries, %d binds, %d on M5"):format(combo,available,pressed))
    assert(ctx.ui.key:ShowInBindIsland() and (ctx.ui.key:Buttons()~=318 or pressed==1))
    assert(nodes[new].id==nil and nodes[new].image:find("npc_dota_hero_brewmaster_png",1,true))
    ctx.ui.enabled:Set(enabled)
    assert(nodes[new..key] == ctx.ui.key and nodes[new.."Обновления/Updates/Auto-update"] == ctx.updates.auto)
    assert(nodes[new.."Обновления/Version/Check for updates"])
    local old_updates = nodes[new.."Combo/Updates"]
    assert(not old_updates or (old_updates.visible==false and old_updates.hidden))
    for _,name in ipairs(tab_names) do assert(nodes[new..name].visible ~= false,name) end
    for _,name in ipairs({"Main Settings","Primal Split","Drunken Brawler","Earth","Storm","Fire"}) do
        local previous = nodes[new..name]
        assert(not previous or previous.visible==false, "visible legacy tab " .. name)
    end
    if incoming then
        assert(incoming.group.visible == false)
        assert((incoming.group.parent.visible==false)==(bootstrap~="tabs"))
        ctx.updates.enabled:Set(false)
        assert(incoming.enabled:Get() == false)
        ctx.updates.enabled:Set(true)
        assert(incoming.enabled:Get() == true)
    end
    for _,lang in ipairs({"en","ru"}) do
        ctx.locale.lang=lang
        ctx.apply_language(false)
        local labels = {}
        for path,w in pairs(nodes) do
            if path:sub(1,#new)==new and w.value~=nil and w.text then
                local label=w.text
                assert(not label:match("^Earth:") and not label:match("^Storm:") and not label:match("^Fire.*:"),path)
                local name = w.parent.path .. "/" .. label
                assert(not labels[name], "duplicate display name: " .. name)
                labels[name] = true
            end
        end
    end
    return ctx, prior
end

local function each_field(ctx, fn)
    for k,w in pairs(ctx.ui) do
        if k=="team" then
            for i,slider in ipairs(w) do fn("team"..i,slider) end
        else fn(k,w) end
    end
end

local function compare(ctx,prior,prefix)
    assert(prior and marker.tabs_migrated==1, table.concat(messages,"\n"))
    local inputs, count, binds={},0,0
    each_field(prior,function(k,w) inputs[k]=w end)
    each_field(ctx,function(k,w)
        -- Новые настройки не имеют аналога в старом меню.
        local added={mc_retreat_enabled=false,esc_priority=true,st_timed=true,st_margin=20,
            lc_self_hp=75,lc_range=600,lc_mana=true,lc_skip=true,lc_allies=false,lc_ally_hp=35}
        if added[k]~=nil then
            assert(inputs[k]==nil and w:Get()==added[k],k)
            return
        end
        local src=assert(inputs[k],k)
        assert(src.path:sub(1,#prefix)==prefix,src.path)
        assert(w.path:sub(1,#new)==new,w.path)
        assert(src~=w and w.kind==src.kind,k)
        if w.kind=="multi" then
            local suffix = k=="combo_order" and "/Liquid Courage" or ""
            assert(table.concat(src:List(),"/")..suffix==table.concat(w:List(),"/"),w.path)
            for _,id in ipairs(w:List()) do assert(w:Get(id)==src:Get(id),w.path.."/"..id) end
        elseif w.kind=="bind" then
            assert(table.concat(src.value,"/")==table.concat(w.value,"/"),w.path)
            assert(src.disabled and not src:ShowInBindIsland() and src.visible==false,src.path)
            assert(w:ShowInBindIsland()==ctx.ui.enabled:Get(),w.path)
            binds=binds+1
        else assert(src:Get()==w:Get(), w.path) end
        count=count+1
        inputs[k]=nil
    end)
    assert(not next(inputs) and count==149 and binds==9, count)
    for _,name in ipairs({"Use int3re releases","Auto-update"}) do
        assert(nodes[new.."Обновления/Updates/"..name]:Get()==nodes[prefix..main..name]:Get(),name)
    end
    print("Migrated "..(count+2).." controls including "..binds.." binds")
end

reset()
local fresh=run(false)
assert(not nodes[old] and not nodes[new.."Main Settings"], "clean install created legacy menu")
assert(fresh.ui.sp_boulder_tp.parent.parent.path == new.."Панды")
assert(fresh.ui.sp_cyclone.parent.parent.path == new.."Панды")
assert(fresh.ui.sp_save.parent.parent.path == new.."Панды")
assert(fresh.ui.combo_order:List()[7]=="Liquid Courage" and not fresh.ui.combo_order:Get("Liquid Courage"))
-- Сохранённая 1.28 возвращает только старые шесть элементов, со своим порядком и галочками.
reset()
marker.panels_migrated=1
local order_key=new.."Combo/Hero Settings/Combo order"
local custom={"Thunder Clap","Blink","Cinder Brew","Primal Split","Other items","Disables and buffs"}
saved[order_key]={Blink=false,["Thunder Clap"]=true,["Primal Split"]=true}
saved[order_key.."_internal_order"]=custom
local migrated=run(false).ui.combo_order
assert(table.concat(migrated:List(),"/")==table.concat(custom,"/").."/Liquid Courage")
assert(migrated:Get("Thunder Clap") and migrated:Get("Primal Split") and not migrated:Get("Blink") and not migrated:Get("Liquid Courage"))
table.insert(custom,1,"Liquid Courage")
saved[order_key]["Liquid Courage"]=true
local reloaded=run(false).ui.combo_order
assert(reloaded:List()[1]=="Liquid Courage" and #reloaded:List()==7 and reloaded:Get("Liquid Courage"))
local binds = {
    "Main Settings/Hero Settings/Combo key", "Main Settings/Hero Settings/Clap-only key",
    "Primal Split/Abilities Binds/Hurl Boulder", "Primal Split/Abilities Binds/Dispel Magic",
    "Primal Split/Abilities Binds/Cyclone", "Primal Split/Abilities Binds/Wind Walk",
    "Primal Split/Abilities Binds/Fire Pull", "Primal Split/Escape Module/Toggle key",
    "Drunken Brawler/Auto Drunken Brawler/Auto stance: toggle key"
}
for _,prefix in ipairs({old,new}) do
    for _,upgrade in ipairs({true,false}) do
        reset()
        local bootstrap = upgrade and prefix
        metadata = '{"'..prefix..hero..'Combo key":[318,0]}'
        for i,p in ipairs(binds) do saved[prefix..p]={20+i,40+i} end
        saved[prefix..hero.."Combo key"]={318,0}
        saved[prefix..hero.."Combo key##1"]={0,-1}
        saved[prefix..hero.."Enabled"]=false
        saved[prefix..hero.."Enabled/Script settings/Order delay, ms"]=255
        saved[prefix..main.."Auto-update"]=false
        saved[prefix..hero.."Combo order"]={Blink=false,["Thunder Clap"]=true,["Cinder Brew"]=true}
        saved[prefix..hero.."Combo order_internal_order"]={"Thunder Clap","Blink","Cinder Brew","Primal Split","Other items","Disables and buffs"}
        saved[prefix.."Drunken Brawler/Auto Drunken Brawler/Standing"]="Земля"
        saved[prefix.."Primal Split/Primals Abilities/Earth/Earth: Hurl Boulder/Earth: interrupt TP"]=false
        saved[prefix.."Primal Split/Primals Abilities/Storm/Storm: abilities/Storm: walk to cast Cyclone, up to"]=555
        saved[prefix.."Primal Split/Primals Abilities/Fire: Pull target/Fire: Pull settings/Fire save: enemy hero within"]=770
        local ctx,prior=run(bootstrap)
        assert(ctx.ui.key.value[1]==318 and ctx.ui.enabled:Get()==false and ctx.ui.key.disabled)
        assert(ctx.ui.order_delay:Get()==255 and ctx.updates.auto:Get()==false)
        assert(ctx.ui.combo_order:List()[1]=="Thunder Clap" and not ctx.ui.combo_order:Get("Blink"))
        assert(not ctx.ui.sp_boulder_tp:Get() and ctx.ui.sp_cyclone_walk:Get()==555 and ctx.ui.sp_save_radius:Get()==770)
        assert(nodes[prefix.."Primal Split"].visible==false and nodes[prefix.."Drunken Brawler"].visible==false)
        compare(ctx,prior,prefix)
        saved[new..key]={44,0}
        local again,duplicate=run(bootstrap)
        assert(again.ui.key.value[1]==44 and not duplicate, "repeated migration")
    end
end
reset()
metadata=nil
saved[old..hero.."Combo key"]={318,0}
run(old)
assert(nodes[new..key].value[1]==318)
reset()
marker.hero_menu_migrated=1
metadata=nil
saved[new..hero.."Combo key"]={51,0}
run(false)
assert(nodes[new..key].value[1]==51)
reset()
metadata = '{"'..new..hero..'Combo key":[318,0],"'..new..key..'":[52,0]}'
saved[new..key]={52,0}
run(false)
assert(nodes[new..key].value[1]==52 and not nodes[new.."Main Settings"])
-- Даже без назначения комбо нужно перенести настройки отдельных панд.
reset()
local storm_path=new.."Storm/Cyclone settings/Storm: walk to cast Cyclone, up to"
metadata='{"'..storm_path..'":585}'
saved[storm_path]=585
assert(run(false).ui.sp_cyclone_walk:Get()==585)

-- Профиль 1.27, локальный запуск и передача управления старым загрузчиком.
for _,from_loader in ipairs({true,false}) do
    reset()
    saved[new..key]={318,5}
    local test_paths = {
        ["Storm/Cyclone settings/Storm: walk to cast Cyclone, up to"] = 630,
        ["Earth/Hurl Boulder settings/Earth: interrupt TP"] = false,
        ["Fire/Ally save/Fire save: enemy hero within"] = 720,
        ["Combo/Updates/Auto-update"] = false,
        ["Combo/Updates/Use int3re releases"] = false,
    }
    metadata='{"'..new..key..'":[318,5]'
    for k,v in pairs(test_paths) do
        saved[new..k]=v
        metadata=metadata..',"'..new..k..'":'..tostring(v)
    end
    metadata=metadata..'}'
    local ctx,prior=run(from_loader and "tabs")
    assert(prior==nil and ctx.ui.key.value[1]==318 and ctx.ui.key.value[2]==5)
    assert(not ctx.ui.sp_boulder_tp:Get() and ctx.ui.sp_cyclone_walk:Get()==630 and ctx.ui.sp_save_radius:Get()==720)
    assert(not ctx.updates.auto:Get() and marker.panels_migrated==1)
    if not from_loader then assert(not ctx.updates.enabled:Get()) end
    saved[new.."Панды/Cyclone settings/Storm: walk to cast Cyclone, up to"]=315
    saved[new.."Обновления/Updates/Auto-update"]=true
    local second=run(false)
    assert(second.ui.sp_cyclone_walk:Get()==315 and second.updates.auto:Get(), "old values restored twice")
end
if os.getenv("BREW_CURRENT_PROFILE") then
    reset()
    saved,metadata=dofile(os.getenv("BREW_CURRENT_PROFILE"))
    marker.tabs_migrated=1
    local ctx,prior=run(false)
    assert(not prior)
    local moved,keys=0,0
    for path,value in pairs(saved) do
        for _,kind in ipairs({"Earth","Storm","Fire"}) do
            local prefix=new..kind.."/"
            if path:sub(1,#prefix)==prefix then
                local dest=assert(nodes[new.."Панды/"..path:sub(#prefix+1)],path)
                if type(value)=="number" or type(value)=="boolean" then
                    assert(dest:Get()==value, path)
                    moved=moved+1
                end
            end
        end
    end
    each_field(ctx, function(_,w)
        if w.kind=="bind" and saved[w.path] then
            assert(table.concat(w.value, ",")==table.concat(saved[w.path],","), w.path)
            keys=keys+1
        end
    end)
    assert(keys>0 and moved>0)
    print("Current profile OK: "..moved.." moved values and "..keys.." saved bindings")
end
if os.getenv("BREW_TEST_PROFILE") then
    reset()
    saved=dofile(os.getenv("BREW_TEST_PROFILE"))
    metadata='{"'..old..hero..'Combo key":[0,0],"'..new..hero..'Combo key":[318,0]}'
    local ctx,prior=run(false)
    compare(ctx,prior,new)
    assert(ctx.ui.key.value[1]==saved[new..hero.."Combo key"][1])
    assert(ctx.ui.enabled:Get()==saved[new..hero.."Enabled"])
    assert(ctx.ui.esc_key.value[1]==saved[new.."Primal Split/Escape Module/Toggle key"][1])
    for _,path in ipairs(binds) do assert(nodes[new..path],path) end
    local previous=os.getenv("BREW_BEFORE_SOURCE")
    if previous then
        local original={profile={group=function(name)
            return Menu.Create("Heroes","Hero List","Brewmaster [Lua]","Main Settings",name)
        end, lists={}}}
        nodes={}
        for _,name in ipairs({"core/data","menu/language","menu/widgets","menu/main","menu/auto","menu/items","menu/drawing","menu/split","menu/stances"}) do
            dofile(previous.."brewmaster/"..name..".lua")(original)
        end
        local paths={}
        each_field(original,function(k,w) paths[k]=w.path end)
        each_field(prior,function(k,w) assert(paths[k]==w.path,k.." "..w.path) end)
        print("Original profile paths OK")
    end
    print("Local profile OK")
end
print("PROFILE OK")
