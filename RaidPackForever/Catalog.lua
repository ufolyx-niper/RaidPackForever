local _,P=...
local L=P.L
-- A search index only. Never change the saved identity of existing rows.
local index,order,keys={},{},{}
for _,key in ipairs(P.catalogOrder) do
    for _,id in ipairs(P.catalog[key].ids) do keys[id]=key end
end
local function item(id,zh,en,group,qty,tags)
    index[id]={name=L(zh,en),words=(zh.." "..en.." "..(tags or "")):lower(),group=group,qty=qty}
    order[#order+1]=id
end
item(12460,"魂能之击","Juju Might","quest",20,"攻强 攻击强度 ap")
item(12451,"魂能之力","Juju Power","quest",20,"力量 strength")
item(12450,"魂能之速","Juju Flurry","quest",1,"攻速")
item(12458,"魂能之诈","Juju Guile","quest",1,"智力")
item(12459,"魂能之遁","Juju Escape","quest",1,"躲闪")
item(12455,"魂能之灰","Juju Ember","quest",1,"火抗")
item(12457,"魂能之寒","Juju Chill","quest",1,"冰抗")
item(11562,"恢复水晶","Crystal Restore","quest",6)
item(11563,"精神水晶","Crystal Force","quest",6,"精神 spirit")
item(11564,"防御水晶","Crystal Ward","quest",6,"护甲 armor")
item(11565,"破甲水晶","Crystal Yield","quest",6,"减甲")
item(11566,"爆炸水晶","Crystal Charge","quest",6)
item(11567,"尖刺水晶","Crystal Spire","quest",6)
item(8410,"土狼兴奋剂","R.O.I.D.S.","quest",1,"力量")
item(8411,"肺片鸡尾酒","Lung Juice Cocktail","quest",1,"耐力")
item(8412,"厚甲蝎药粉","Ground Scorpok Assay","quest",1,"敏捷")
item(8423,"脑皮层混合饮料","Cerebral Cortex Compound","quest",1,"智力")
item(8424,"砂囊口香糖","Gizzard Gum","quest",1,"精神")
item(12820,"冬泉火酒","Winterfall Firewater","buff",8,"近战 攻强 ap")
item(246948,"提纯火酒","Distilled Firewater","buff",8,"近战 攻强 ap")
item(13452,"猫鼬药剂","Elixir of the Mongoose","buff",20,"敏捷 爆击 暴击 agi crit")
item(250341,"强效魔血药剂","Greater Mageblood Elixir","buff",20,"回蓝 mp5")
item(250333,"强效牧师药剂","Greater Cleric's Elixir","buff",20,"治疗 healing")
item(250329,"密集阵药剂","Elixir of the Phalanx","buff",20,"生命 护甲 armor")
item(250351,"灰熊药剂","Elixir of the Grizzly","buff",20,"力量 爆击")
item(250350,"凶猛药剂","Elixir of Ferocity","buff",20,"力量 敏捷")
item(250348,"巨鲸药剂","Elixir of the Whale","buff",20,"精神 爆击")
item(250337,"夜枭药剂","Elixir of the Owl","buff",20,"智力 爆击")
item(9206,"强效力量药剂","Elixir of Greater Strength","buff",20)
item(13445,"强效防御药剂","Elixir of Greater Defense","buff",20,"护甲")
item(13454,"强效奥法药剂","Greater Arcane Elixir","buff",20,"法伤")
item(250343,"自然能量药剂","Elixir of Nature Power","buff",20,"自然法伤")
item(21546,"神圣能量药剂","Elixir of Holy Power","buff",20,"神圣法伤")
item(9264,"暗影之力药剂","Elixir of Shadow Power","buff",20,"暗影法伤")
item(6373,"火力药剂","Elixir of Fire Power","buff",20,"火焰法伤")
item(17708,"冰霜之力药剂","Elixir of Frost Power","buff",20,"冰霜法伤")
item(13510,"泰坦合剂","Flask of the Titans","flask",2)
item(13511,"精炼智慧合剂","Flask of Distilled Wisdom","flask",2)
item(13512,"超级能量合剂","Flask of Supreme Power","flask",2)
item(13513,"多重抗性合剂","Flask of Chromatic Resistance","flask",2)
item(274273,"自然精准合剂","Flask of Natural Accuracy","flask",2,"命中")
item(274274,"自然侵攻合剂","Flask of Natural Aggression","flask",2,"爆击 暴击")
item(274275,"自然精确合剂","Flask of Natural Precision","flask",2,"精准")
item(274276,"自然迅捷合剂","Flask of Natural Swiftness","flask",2,"急速")
item(13444,"特效法力药水","Major Mana Potion","combat",10,"大蓝 回蓝")
item(13446,"特效治疗药水","Major Healing Potion","combat",5,"大红")
item(250943,"特效狂乱药水","Major Frenzy Potion","combat",20,"攻强")
item(250937,"特效法术爆破药水","Major Spellblasting Potion","combat",20,"法伤")
item(13455,"强效石盾药水","Greater Stoneshield Potion","combat",5)
item(12662,"恶魔符文","Demonic Rune","combat",20,"回蓝")
item(20520,"黑暗符文","Dark Rune","combat",20,"回蓝")
item(20747,"次级法力之油","Lesser Mana Oil","weapon",2,"回蓝 治疗")
item(20750,"巫师之油","Wizard Oil","weapon",2,"法伤 治疗")
item(3824,"暗影之油","Shadow Oil","weapon",2)
item(3829,"冰霜之油","Frost Oil","weapon",2)
item(12404,"致密磨刀石","Dense Sharpening Stone","weapon",8)
item(12643,"致密平衡石","Dense Weightstone","weapon",8)
item(10305,"保护卷轴 IV","Scroll of Protection IV","buff",5,"护甲")
item(10306,"精神卷轴 IV","Scroll of Spirit IV","buff",5)
item(10307,"耐力卷轴 IV","Scroll of Stamina IV","buff",5)
item(10308,"智力卷轴 IV","Scroll of Intellect IV","buff",5)
item(10309,"敏捷卷轴 IV","Scroll of Agility IV","buff",5)
item(10310,"力量卷轴 IV","Scroll of Strength IV","buff",5)
item(13457,"强效火焰防护药水","Greater Fire Protection Potion","situ",5,"火抗")
item(13456,"强效冰霜防护药水","Greater Frost Protection Potion","situ",5,"冰抗")
item(13458,"强效自然防护药水","Greater Nature Protection Potion","situ",5,"自然抗")
item(13459,"强效暗影防护药水","Greater Shadow Protection Potion","situ",5,"暗抗")
item(13461,"强效奥术防护药水","Greater Arcane Protection Potion","situ",5,"奥抗")
item(9172,"隐形药水","Invisibility Potion","situ",3)
item(3823,"次级隐形药水","Lesser Invisibility Potion","situ",3)
item(5634,"自由行动药剂","Free Action Potion","situ",5)
item(250955,"屠兽药水","Potion of Beast Slaying","situ",5)
item(10646,"地精工兵炸药","Goblin Sapper Charge","eng",10)
item(18641,"致密炸弹","Dense Dynamite","eng",10)
item(16040,"奥术炸弹","Arcane Bomb","eng",5)
item(12217,"龙息红椒","Dragonbreath Chili","food",10)
item(250072,"迅击肉排","Swiftstrike Steak","food")
item(250069,"黑椒侧腹肉","Flank au Poivre","food",nil,"敏捷 agility")
item(250070,"熊肉普切塔","Bear Bruscitti","food")
item(250071,"冒热气的雄鹿排","Steaming Stag Steak","food")
item(20452,"沙漠肉丸子","Smoked Desert Dumplings","food")
item(13932,"水煮阳鳞鲑鱼","Poached Sunscale Salmon","food")
item(13934,"大鱼片","Mightfish Steak","food")
item(250068,"美味海龟肉汤","Savory Turtle Stew","food")
item(250081,"蛤蜊扁面条","Clam Linguine","food")
item(250075,"史前手撕迅猛龙肉","Prehistoric Pulled Raptor","food")
item(250066,"翱翔的潘普洛纳","Soaring Pamplona","food")
item(250067,"蝙蝠肉碎","Bat Hachee","food")
item(13933,"炖龙虾","Lobster Stew","food")
item(13935,"烤鲑鱼","Baked Salmon","food")
item(249870,"先知茶","Sage's Tea","food")
item(249876,"邪恶冰沙","Wicked Smoothie","food",nil,"精神")

-- Searchable alternatives and situational supplies are not mandatory shopping.
item(7676,"蓟叶茶","Thistle Tea","combat",10,"菊花茶 能量 energy")
item(13442,"强效怒气药水","Mighty Rage Potion","combat",10,"怒气 rage")
item(250949,"特效修补药水","Major Mender's Potion","combat",5,"治疗 healing")
item(18262,"元素磨刀石","Elemental Sharpening Stone","weapon",8,"近战 爆击 暴击")
item(13928,"烤鱿鱼","Grilled Squid","food",20,"爆击 暴击 crit")
item(277500,"强效烈焰注入卷轴","Scroll of Imbue Greater Flame","weapon",5,"法杖 火焰 staff fire")
item(277501,"强效冰霜注入卷轴","Scroll of Imbue Greater Frost","weapon",5,"法杖 staff")
item(277502,"精确注入卷轴","Scroll of Imbue Precision","weapon",5,"法杖 爆击 暴击 staff crit")
item(250335,"强效坚韧药剂","Elixir of Greater Fortitude","buff",20,"生命 health")
item(9187,"强效敏捷药剂","Elixir of Greater Agility","buff",20)
item(250328,"狡诈药剂","Elixir of Cunning","buff",20,"敏捷 智力 agility intellect")
item(250338,"先知药剂","Elixir of Sages","buff",20,"精神 爆击 暴击 spirit crit")
item(250340,"次级魔血药剂","Lesser Mageblood Elixir","buff",20,"回蓝 mp5")
item(247755,"初级威力药剂","Elixir of Minor Force","buff",5,"物理伤害")
item(9088,"阿尔萨斯的礼物","Gift of Arthas","buff",5,"暗抗")
item(21151,"黑标美味朗姆酒","Rumsey Rum Black Label","food",5,"耐力 stamina")
item(18284,"克雷格的烈酒","Kreeg's Stout Beatdown","food",5,"精神 spirit")
item(9224,"屠魔药水","Potion of Demon Slaying","situ",5,"恶魔 屠魔药剂")
item(250954,"元素清除药水","Potion of Elemental Purging","situ",5)
item(250953,"龙火药水","Dragonfire Potion","combat",5)
item(250951,"腐蚀烟雾药水","Caustic Smog Potion","combat",5)
item(260814,"安全型号灵巧炸药","SAF-T Clever Dynamite","eng",10)
item(9421,"特效治疗石","Major Healthstone","class",1,"糖")
item(274387,"迅捷羽毛箭","Swiftfeather Arrow","class",200,"弹药 ammo")
item(274388,"迅捷打击弹","Swiftstrike Shot","class",200,"弹药 子弹 ammo")

local classItems={
    {17030,"十字章","Ankh"},{21177,"王者印记","Symbol of Kings"},{17033,"神圣符印","Symbol of Divinity"},
    {17028,"圣洁蜡烛","Holy Candle"},{17029,"神圣蜡烛","Sacred Candle"},
    {17034,"枫树种子","Maple Seed"},{17035,"荆棘种子","Stranglethorn Seed"},
    {17036,"灰木种子","Ashwood Seed"},{17037,"角树种子","Hornbeam Seed"},
    {17038,"铁木种子","Ironwood Seed"},{17021,"野生浆果","Wild Berries"},{17026,"野生棘根草","Wild Thornroot"},
    {17020,"魔粉","Arcane Powder"},{17031,"传送符文","Rune of Teleportation"},
    {17032,"传送门符文","Rune of Portals"},{5140,"闪光粉","Flash Powder"},{6265,"灵魂碎片","Soul Shard"},
    {8952,"烤鹌鹑","Roasted Quail"},{8928,"速效毒药 VI","Instant Poison VI"},
    {20844,"致命毒药 V","Deadly Poison V"},{8927,"速效毒药 V","Instant Poison V"},{8985,"致命毒药 IV","Deadly Poison IV"},
    {11285,"锯齿箭","Jagged Arrow"},{11284,"精准弹丸","Accurate Slugs"},
    {18042,"瑟银之箭","Thorium Headed Arrow"},{15997,"瑟银弹","Thorium Shells"},{12654,"末日之击","Doomshot"},
}
for _,v in ipairs(classItems) do item(v[1],v[2],v[3],"class") end
P.exchange={
    [12460]={12436},[12451]={12431},[12450]={12430},[12458]={12433},
    [12459]={12435},[12455]={12432},[12457]={12434},
    [11562]={11185,11188},[11563]={11184,11185},[11564]={11185,11186},
    [11565]={11184,11186},[11566]={11186,11188},[11567]={11184,11188},
    [8410]={8391,8392,8393},[8411]={8392,8393,8394},[8412]={8393,8396,8392},
    [8423]={8394,8396},[8424]={8396,8391},
}
local ap=L("魂能之击和火酒的攻强不叠加","Juju Might and Firewater do not stack")
local str=L("同类力量增益取较高值","Only the highest Strength bonus applies")
local crit=L("药剂爆击加成只计一次","Elixir crit bonuses do not stack")
function P.CatalogNote(id)
    if id==12460 or id==12820 or id==246948 then return ap end
    if id==12451 or id==9206 then return str end
    if id==13452 or id==250338 or id==250351 or id==250337 or id==250348 then return crit end
    if id>=8410 and id<=8424 and P.exchange[id] then return L("诅咒之地增益同时只能选一种","One Blasted Lands buff at a time") end
    if id>=274273 and id<=274276 then return L("额外效果限海加尔山、海加尔峰和深穴","Extra effect only in Hyjal, Hyjal Summit and Barrow Deeps") end
end
local function names()
    local db=P.db
    db.itemNames=db.itemNames or {}
    local locale=GetLocale()
    db.itemNames[locale]=db.itemNames[locale] or {}
    return db.itemNames[locale]
end
function P.RememberName(id,name)
    if index[id] or not name or name=="" or not P.db then return end
    local cache=names()
    if cache[id]==name then return end
    local count=0
    for _ in pairs(cache) do count=count+1 end
    if not cache[id] and count>=100 then cache[next(cache)]=nil end
    cache[id]=name
end
function P.StaticName(id)
    if index[id] then return index[id].name end
    if P.db then return names()[id] end
end
P.sections={
    {"basic",L("常规推荐","Recommended")},{"extra",L("额外增益","Optional extras")},
    {"buff",L("药剂与卷轴","Elixirs and scrolls")},{"flask",L("合剂","Flasks")},
    {"food",L("食物","Food")},{"weapon",L("武器增益","Weapon buffs")},
    {"combat",L("战斗药水与符文","Potions and runes")},{"quest",L("任务增益","Quest rewards")},
    {"situ",L("特殊场景","Situational")},{"eng",L("工程物品","Engineering")},
    {"class",L("职业物资","Class supplies")},{"other",L("自定义物品","Custom items")},
}
-- Do not infer the off-hand type from the main hand. Unknown data and shields
-- do not generate a weapon-specific suggestion. Full search is unrestricted.
local function weaponType(slot)
    local info=C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not info or not GetInventoryItemID then return end
    local ok,id=pcall(GetInventoryItemID,"player",slot)
    if not ok or (issecretvalue and issecretvalue(id)) or not id then return end
    local valid,_,_,_,_,_,class,sub=pcall(info,id)
    if valid and not (issecretvalue and (issecretvalue(class) or issecretvalue(sub))) and class==2 then return sub end
end
P.WeaponType=weaponType
local function suggestions(list,profile)
    local basic,extra,amounts={},{},{}
    local _,class=UnitClass("player")
    local spec=P.Tree()
    local function add(...)
        for i=1,select("#",...) do extra[select(i,...)]=true end
    end
    local main,off
    if profile=="raid" then main=weaponType(16);off=weaponType(17) end
    local function stones(sub)
        if sub==0 or sub==1 or sub==6 or sub==7 or sub==8 or sub==15 then add(12404,18262)
        elseif sub==4 or sub==5 or sub==10 or sub==13 then add(12643,18262) end
    end
    local roles=list.role and {list.role} or P.Roles()
    for _,role in ipairs(roles) do
        for _,row in ipairs(P.Recommend(role,profile,spec or false)) do
            basic[row.key]=true
            if list.role or profile=="daily" then amounts[row.key]=row.quantity end
        end
        if profile=="raid" then
            if role=="hunter" then
                add(250943,274274,12662,20520,13928)
                if spec~=2 then add(3824) end
                if spec~=3 then add(20747) end
                if spec==3 then add(9206,274275) end
                if spec==3 or (list.coating and list.coating.mode=="weave") then stones(main);stones(off) end
            elseif role=="heal" then
                add(20520,12662,250949)
                if class=="PRIEST" then add(250348,274276)
                elseif class=="DRUID" then add(249876,274274)
                else add(250337,274274) end
            elseif role=="caster" then
                add(250341,250937,250337)
                if class=="MAGE" then
                    if not spec or spec==2 then add(6373) end
                    if not spec or spec==3 then add(17708) end
                    if main==10 then
                        add(277502)
                        if spec==2 then add(277500) elseif spec==3 then add(277501) end
                    end
                elseif class=="PRIEST" then add(20520,12662)
                elseif class=="WARLOCK" then
                    add(9421)
                    if not spec or spec~=1 then add(6373) end
                elseif class=="SHAMAN" then add(20520,12662)
                else add(250343,20520,12662) end
            elseif role=="tank" or role=="bear" or role=="shamanTank" then
                add(12459,11564,13445)
                if class=="PALADIN" then add(21546,13454,13512,3824)
                elseif class=="WARRIOR" or role=="bear" then
                    add(13442,9088,13452);stones(main);stones(off)
                end
            else
                add(12460,12451,250943)
                if role=="enhance" then add(250343,3824,6373,12217)
                elseif class=="PALADIN" then add(20750,250341,12217)
                else
                    stones(main);stones(off)
                    if class=="WARRIOR" then
                        add(274275,12217)
                        if spec==2 then add(247755) end
                    elseif class=="ROGUE" then
                        add(274275,12217)
                        if spec==3 then add(247755) end
                    elseif role=="cat" then add(13442,250341,274274) end
                end
            end
        end
    end
    return basic,extra,amounts
end
function P.CatalogResults(list,profile,query)
    local basic,extra,amounts=suggestions(list,profile)
    local sections,seen={},{}
    local direct=tonumber(query:match("item:(%d+)") or query:match("^%s*(%d+)%s*$"))
    local function offer(id,group)
        local key=keys[id] or "item"..id
        if seen[key] then return end
        local row=P.NewRow(key)
        if not row then return end
        local entry=index[id]
        if not direct and query~="" then
            local name=entry and entry.words or names()[id] or ""
            local def=P.catalog[key]
            local localized=P.loadedNames and P.loadedNames[id]
            local words=name.." "..(def and def.label or "").." "..(localized or "")
            if not words:lower():find(query:lower(),1,true) then return end
        end
        seen[key]=true
        row.quantity=amounts[key] or (entry and tonumber(entry.qty)) or row.quantity
        local section=query~="" and "results" or basic[key] and "basic" or extra[id] and "extra"
            or (entry and entry.group) or group or "other"
        sections[section]=sections[section] or {}
        table.insert(sections[section],{row=row,id=id})
    end
    if direct then
        if direct>0 and direct<2147483648 then
            local exists=C_Item and C_Item.DoesItemExistByID
            if index[direct] or not exists or exists(direct)~=false then offer(direct) end
        end
    else
        for _,id in ipairs(order) do
            if query~="" or index[id].group~="class" then offer(id) end
        end
        for _,key in ipairs(P.ClassCatalog()) do
            local id=P.IDs(P.NewRow(key))[1]

            offer(id,"class")
        end
        local ids={}
        for id in pairs(names()) do ids[#ids+1]=id end
        table.sort(ids)
        for _,id in ipairs(ids) do offer(id) end
    end
    return sections
end
