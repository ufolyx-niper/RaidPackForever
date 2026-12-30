local _,P=...
local L=P.L
function P.Occupied(list,id,except)
    for _,r in ipairs(list.rows) do
        if r~=except then
            for _,member in ipairs(P.IDs(r)) do if member==id then return r end end
        end
    end
end
function P.ToggleFlask(list,row,id)
    local base=P.IDs(row)[1]
    if not P.flasks[base] or not P.flasks[id] or base==id or P.Occupied(list,id,row) then return end
    row.mix=row.mix or {}
    row.mix[id]=not row.mix[id] or nil
    row.disabled[id]=nil
    list.preset=nil
    P.CancelSearch()
    return true
end

local flasks={[13510]=17626,[13511]=17627,[13512]=17628,[13513]=17629,
    [274273]=1293740,[274274]=1293741,[274275]=1293742,[274276]=1293743}
local foods={[13928]=1249523}
for key,spell in pairs({agi=1248420,str=1248422,ap=1249519,sta=1248406,int=1248421,
    spell=1249520,heal=1249927,spirit=1249926}) do
    for _,id in ipairs(P.catalog[key].ids) do foods[id]=spell end
end
local lasting={[13452]=17538,[250341]=1250948,[250333]=1250926,[250329]=1250920,
    [13454]=17539,[12460]=16329,[12451]=16323,[8412]=10669,[250343]=1250972,
    [21546]=1310077,[9264]=11474,[6373]=7844}
local sharp={[0]=true,[1]=true,[6]=true,[7]=true,[8]=true,[15]=true}
local blunt={[4]=true,[5]=true,[10]=true,[13]=true}
local oils={20747,20750,3824,3829}
local function contains(t,id)
    for _,v in ipairs(t) do if id==v then return true end end
end
function P.Coating(list)
    list.coating=list.coating or {mode=P.Hunter() and "ranged" or "list"}
    return list.coating
end
function P.HandChoices(list,slot)
    local sub=P.WeaponType(slot)
    local stone=sharp[sub] and 12404 or blunt[sub] and 12643
    if not stone then return end
    local options={stone,18262,unpack(oils)}
    local c=P.Coating(list)
    local id
    if c.mode=="ranged" then
        if slot==16 then id=20747 end
    elseif c.mode=="weave" then
        id=c.elemental and 18262 or stone
    elseif c.mode=="custom" then
        if contains(options,c[slot]) then id=c[slot] end
    else
        for _,v in ipairs(options) do if P.Occupied(list,v) then id=v;break end end
    end
    return id,options
end
function P.BarEntries(list,auras)
    local entries,byKey={},{}
    for _,row in ipairs(list.rows) do
        for _,id in ipairs(P.IDs(row)) do
            if not row.disabled[id] then
                local key=flasks[id] and "flask" or foods[id] and "food" or lasting[id] and id
                if key then
                    local e=byKey[key]
                    if not e then
                        e={key=key,options={}}
                        byKey[key]=e;entries[#entries+1]=e
                    end
                    e.options[#e.options+1]=id
                end
            end
        end
    end
    for _,e in ipairs(entries) do
        local map=e.key=="flask" and flasks or e.key=="food" and foods or lasting
        local choice=list.preferred and list.preferred[e.key]
        e.id=contains(e.options,choice) and choice or e.options[1]
        if e.key=="food" and not choice then
            for _,id in ipairs(e.options) do if (P.bags[id] or 0)>0 then e.id=id;break end end
        end
        if not auras then e.unknown=true
        else
            local function match(id)
                local aura=auras[map[id]]
                if aura then e.id=id;e.active=true;e.expires=aura.expires;e.icon=aura.icon;return true end
            end
            if not match(e.id) and type(e.key)=="string" then
                for _,id in ipairs(e.options) do if match(id) then break end end
                if not e.active then for id in pairs(map) do if match(id) then break end end end
            end
            if e.key=="food" and not e.active and (auras.eating or (P.eatingUntil or 0)>GetTime()) then e.eating=true end
        end
    end
    for slot=16,17 do
        local id,options=P.HandChoices(list,slot)
        if id then
            local e={slot=slot,key="slot"..slot,id=id,options=options}
            P.ReadCoating(e)
            entries[#entries+1]=e
        end
    end
    local ammo=P.SceneEntry(list)
    if ammo then entries[#entries+1]=ammo end
    return entries
end

local modes={"ranged","weave","custom"}
local labels={ranged=L("纯远程","Ranged"),weave=L("近战穿插","Melee weaving"),custom=L("自定义","Custom"),list=L("跟随清单","From list")}
P.modes,P.modeLabels=modes,labels
function P.BarSettings()
    P.db.bar=P.db.bar or {}
    return P.db.bar
end
function P.HandName(slot) return slot==16 and L("主手","Main hand") or L("副手","Off hand") end
function P.BarOptions(list,line,draw)
    local s,c=P.BarSettings(),P.Coating(list)
    local function option(name,value,fn)
        line(name,value,function() fn();draw() end)
    end
    local function toggle(name,key)
        option(name,s[key] and L("开启","On") or L("关闭","Off"),function() s[key]=not s[key] end)
    end
    local function cycle(name,tab,key,values,names)
        local i=1
        for j,v in ipairs(values) do if v==tab[key] then i=j end end
        option(name,names and names[i] or tostring(values[i]),function() tab[key]=values[i%#values+1] end)
    end
    option(L("显示消耗品栏","Show bar"),s.hide and L("关闭","Off") or L("开启","On"),function() s.hide=not s.hide end)
    cycle(L("显示区域","Show in"),s,"zone",{"raid","instances","world","all"},
        {L("仅团队副本","Raids"),L("团队及小队副本","Raids and dungeons"),L("仅野外","Open world"),L("全部区域","Everywhere")})
    option(L("预览并拖动位置","Preview and drag"),P.previewBar and L("结束预览","End preview") or L("预览","Preview"),function() P.previewBar=not P.previewBar end)
    cycle(L("大小","Scale"),s,"scale",{1,1.25,1.5,.75},{"100%","125%","150%","75%"})
    toggle(L("纵向排列","Vertical"),"vertical")
    toggle(L("仅显示缺失","Missing only"),"missing")
    cycle(L("到期提醒（秒）","Warning (seconds)"),s,"warn",{300,120,60,30,0})
    option(L("恢复消耗品栏默认设置","Reset bar settings"),"",function()
        P.db.bar={};P.previewBar=nil;list.preferred=nil;list.coating=nil
    end)
    line(L("当前天赋武器增益","Weapon buffs for this spec"),"",nil,nil,nil,true)
    if P.Hunter() then
        cycle(L("猎人输出方式","Hunter play style"),c,"mode",modes,{labels.ranged,labels.weave,labels.custom})
    else
        cycle(L("武器增益","Weapon buffs"),c,"mode",{"list","custom"},{labels.list,labels.custom})
    end
    if c.mode=="weave" then
        option(L("武器石","Stone"),c.elemental and P.Name(18262) or L("按武器选用致密石","Dense by weapon type"),function() c.elemental=not c.elemental end)
    end
    for slot=16,17 do
        local id,choices=P.HandChoices(list,slot)
        if choices then
            if c.mode=="custom" then
                local values,names={0},{L("关闭","Off")}
                for _,v in ipairs(choices) do values[#values+1]=v;names[#names+1]=P.Name(v) end
                cycle(P.HandName(slot),c,slot,values,names)
            else line(P.HandName(slot),id and P.Name(id) or L("关闭","Off")) end
            if id and not P.Occupied(list,id) then
                option(P.Name(id),L("添加到团本","Add to raid"),function()
                    local key=({[20747]="manaoil",[20750]="wizardoil",[12404]="stone"})[id] or "item"..id
                    if P.Add(list,key) then
                        list.rows[#list.rows].quantity=contains(oils,id) and 2 or 8
                        if list.omit then list.omit[key]=nil end
                        list.preset=nil;P.Changed()
                    end
                end)
            end
        end
    end
end
