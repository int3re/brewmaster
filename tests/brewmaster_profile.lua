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
local key = hero .. "Combo key"
local main = "Main Settings/Updates/"
local saved, nodes, marker, metadata, messages
local function reset()
    saved, nodes, marker, metadata, messages = {}, {}, 0, "{}", {}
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
Config = {ReadInt = function() return marker end, WriteInt = function(_, _, value) marker = value end}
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
local function run(bootstrap)
    nodes = {}
    local incoming
    if bootstrap then
        local group=Menu.Create("General","Main","Brewmaster","Main Settings","Updates")
        incoming={group=group,enabled=group:Switch("Use int3re releases",true)}
    end
    local open = io.open
    io.open = function(path,mode)
        assert(path == "T:\\test\\gui.json" and mode == "rb", path)
        if not metadata then return nil end
        return {read=function() return metadata end, close=function() return true end}
    end
    local profile=import("menu/profile")(import,incoming)
    io.open = open
    local ctx = {version="test", script={}, profile=profile, updates=profile.updates, release={failed=function() return "" end}}
    for _,name in ipairs(import("core/catalog")) do
        import(name)(ctx)
        if name == "menu/dependencies" then break end
    end
    profile.finish()
    assert(nodes[new].id==78 and nodes[new].attr==3 and nodes[new].image:find("npc_dota_hero_brewmaster_png",1,true))
    assert(nodes[new..key] and nodes[new..main.."Auto-update"])
    if incoming then
        assert(incoming.group.visible == false and incoming.group.parent.visible == false)
        ctx.updates.enabled:Set(false)
        assert(incoming.enabled:Get() == false)
        ctx.updates.enabled:Set(true)
        assert(incoming.enabled:Get() == true)
    end
    return ctx
end
reset()
run(false)
assert(not nodes[old], "clean install must not create legacy menu")
local binds = {}
for path,w in pairs(nodes) do
    if w.kind=="bind" then binds[#binds+1]=path:sub(#new+1) end
end
assert(#binds==9)
local function compare()
    local count=0
    for path,w in pairs(nodes) do
        if path:sub(1,#new)==new and w.value~=nil then
            local prior=assert(nodes[old..path:sub(#new+1)],path)
            if w.kind=="multi" then
                assert(table.concat(prior:List(),"/")==table.concat(w:List(),"/"),path)
                for _,id in ipairs(w:List()) do assert(w:Get(id)==prior:Get(id),path.."/"..id) end
            elseif w.kind=="bind" then assert(table.concat(prior.value,"/")==table.concat(w.value,"/"), path)
            else assert(prior:Get()==w:Get(), path) end
            count=count+1
        end
    end
    assert(count>100 and marker==1, table.concat(messages,"\n"))
    print("Migrated "..count.." controls including "..#binds.." binds")
end
for _,upgrade in ipairs({true,false}) do
    reset()
    metadata = '{"'..old..key..'":[318,0]}'
    for i,p in ipairs(binds) do saved[old..p]={20+i,40+i} end
    saved[old..key]={318,0}
    saved[old..key.."##1"]={0,-1}
    saved[old..hero.."Enabled"]=false
    saved[old..hero.."Enabled/Script settings/Order delay, ms"]=255
    saved[old..main.."Auto-update"]=false
    saved[old..hero.."Combo order"]={Blink=false,["Thunder Clap"]=true,["Cinder Brew"]=true}
    saved[old..hero.."Combo order_internal_order"]={"Thunder Clap","Blink","Cinder Brew","Primal Split","Other items","Disables and buffs"}
    saved[old.."Drunken Brawler/Auto Drunken Brawler/Standing"]="Земля"
    local ctx=run(upgrade)
    assert(ctx.ui.key:Get()==318 or ctx.ui.key.value[1]==318)
    assert(ctx.ui.enabled:Get()==false and ctx.ui.key.disabled)
    assert(ctx.ui.order_delay:Get()==255 and ctx.updates.auto:Get()==false)
    assert(ctx.ui.combo_order:List()[1]=="Thunder Clap" and not ctx.ui.combo_order:Get("Blink"))
    assert(nodes[old.."Primal Split"].visible==false and nodes[old.."Drunken Brawler"].visible==false)
    for path,group in pairs(nodes) do
        if path:sub(1,#old)==old and group.kind=="group" then
            assert(group.visible==false and group.hidden,path)
        end
    end
    compare()
    saved[new..key]={44,0}
    run(upgrade)
    assert(nodes[new..key].value[1]==44 and not nodes[old..key], "repeated migration")
end
reset()
metadata=nil
saved[old..key]={318,0}
run(true)
assert(nodes[new..key].value[1]==318)
reset()
metadata = '{"'..old..key..'":[318,0],"'..new..key..'":[52,0]}'
saved[new..key]={52,0}
run(false)
assert(nodes[new..key].value[1]==52 and not nodes[old..key])
if os.getenv("BREW_TEST_PROFILE") then
    reset()
    saved=dofile(os.getenv("BREW_TEST_PROFILE"))
    metadata='{"'..old..key..'":[318,0]}'
    local ctx=run(false)
    compare()
    assert(nodes[new..key].value[1]==saved[old..key][1])
    assert(ctx.ui.enabled:Get()==saved[old..hero.."Enabled"])
    assert(ctx.ui.esc_key.value[1]==saved[old.."Primal Split/Escape Module/Toggle key"][1])
    for path,v in pairs(saved) do
        if path:sub(-15)=="_internal_order" then
            local w=assert(nodes[new..path:sub(#old+1,-16)],path)
            assert(table.concat(w:List(),"/")==table.concat(v,"/"),path)
        end
    end
    print("Local profile OK")
end
print("PROFILE OK")
