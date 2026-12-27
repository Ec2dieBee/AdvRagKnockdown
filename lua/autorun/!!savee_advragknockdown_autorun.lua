-- Ciallo
-- 这是一个仿照(和修改)Z-City击倒/布娃娃系统的玩意(但是是TM自己想的, 太痛苦了, 太痛苦了)
-- 但是我不想让这玩意挂上各种License(保留所有权利.jpg)所以代码是自己写的, 痛苦程度参见实体的抓握部分 --2026/11/28 这句话应该是100%准确了因为我把SDK代码扣出去了(更好的兼容性, yay!)
-- 你知道有好的方法能用但是因为你看了答案所以你不再能使用它aughhhhhhhh
-- 大部分标日期的注释都是当时的想法(喜怒无常.jpg) 可能会过激/偏离本意 敬请谅解
-- 
-- ToDo: 一个正经的License
-- 这个License只针对代码的原创部分(即, "受约束部分")
-- 对于从其它插件/SDK拿来的代码(现在应该没有了(包括SDK))不受该License约束且应受他们原本的License约束(如果我违反了哪条请告诉我我马上改) -- ToDo: 确认真的没有SDK的代码了
-- 未明确授予的权利默认由我个人保留(Savee14702)
-- 如果该License在由其作者(Savee14702)发布在公开平台时与其相关条款冲突, 本License与之冲突的条目默认无效
-- 该License的某条失效**不代表**整个License失效
-- 在遵守以下条约时(下面简称"条约"), 你可以自由使用, 修改这个插件的任何原创部分(如果有的话), 并使用这个插件做你想做的事情: 修改, 再次分发, 诸如此类
-- 违反条约的任何部分即视为你失去了License授予你的所有权利
-- 条约:
-- · 在分发使用该插件**任何受约束部分**的项目时, 如果你的项目有"贡献"或类似的栏目, 你需要加入我的名字(位置随意-毕竟修改是你做的)
-- · 不声称这个东西是100%由你开发的(就连我都不敢打包票: 有些代码是几年前的我写的哈哈)
-- · 分发使用该插件**任何受约束部分**的项目时(哪怕其作为联网服务提供), 使用了受约束部分的模块必须**公开源代码**, 本条也适用于以任何形式公开分发的, 包含受约束部分的模块/插件
-- ·· 公开的源代码可以上不和本License冲突的其它License
-- ·· 简单判断: 人们使用你的项目的这一部分时(大概率是布娃娃击倒部分)是否**必须**支付费用? 如果是则违反了本条 ;)
-- 免责声明: 
-- · 我不对你用这个插件干的任何事情及其导致的后果负责(也不应该负责)
-- · 在你当地法律允许的最大限度内, 因为使用这个插件导致的一切问题后果自负

-- 2026/5/17 这一切全关于速度 你想要留下你的名字就必须快点, 是的这都关于名头, 你第一个弄出来这个名头就是你的
-- 希望这不会导致什么问题, 毕竟这是80%真的(当然也有那些生不逢时的(悲))
-- @RagKnockdown @MPNKnockdown(RagKnockdown的更全的老版本(现已遗憾离世(要不然为什么会有RKD())), 支持ClassicKnockdown(类似ZS的击倒因为我只能想到这个)(这是我的称呼))
-- Done?: SANITY CHECK, 如果有更多需要读CTRL的玩意
-- 
-- 2026/8/7: 观前提醒: 本插件完全抄袭了RagKnockdown, 就连名字也一样
-- 2026/11/28: 哦对了RKD是一坨史, 我们都应该嘲笑它(也许几年后的今天我会说ARKD是依托史.jpg)

-- 感谢RNil的指导(和泌阳的hook.lua让我知道了文件名优先级越先被加载hook越先被加载)
-- 
-- 2026/11/6: 我在迁移RKD神秘功能的时候发现这玩意成功入围VJBase不兼容(貌似是总体不兼容?)名单
-- 所以
-- ToDo: VJBase 兼容
-- Breaks melee attacks, causes NPCs to stand backup after dying, and many other issues, avoid completely.
-- 破坏近战攻击, 导致NPC在死后起身(?), 和一堆其他问题(对, 崩溃, 还有你, MoveParent, 你被解雇了), 必须避开
-- (BVVD RKD(和我其他插件)考虑这么周全感觉会导致选择困难症和太长不看)

AddCSLuaFile()
local _

local BITCOUNT_LIMBINFO = 3
local BITCOUNT_OPERATIONINFO = 2

local vector_origin, angle_zero = Vector(), Angle()
local util = util
local math = math
local GetConVar = GetConVar
local IsValid = IsValid
local Vector, Angle = Vector, Angle
local Lerp, LerpVector, LerpAngle = Lerp, LerpVector, LerpAngle
local WorldToLocal, LocalToWorld = WorldToLocal, LocalToWorld

local tickInterval = engine.TickInterval()
local handPosDelta = Vector(16, 0, -4)

local handlingKnockdownedCmd = false

SAVEE_ADVRAGKNOCKDOWN_LOWPRIOHOOKS = {}
local lowpriohook = {}
lowpriohook.Add = function(name, id, func)
    table.insert(SAVEE_ADVRAGKNOCKDOWN_LOWPRIOHOOKS, {name, id, func})
end

-- CVs
local cvPrefix = "savee_advragknockdown_"
local cvTags = {FCVAR_ARCHIVE, FCVAR_REPLICATED}

local function CreatePlyNPCConVar(name, defVar, tags, desc, ...)
    local cv1 = CreateConVar(istable(name) and name[1] .. "_ply_" .. name[2] or (name .. "_ply"), istable(defVar) and defVar[1] or defVar, tags, "[对玩家]" .. desc,  ...)
    local cv2 = CreateConVar(istable(name) and name[1] .. "_npc_" .. name[2] or (name .. "_npc"), istable(defVar) and defVar[2] or defVar, tags, "[对NPC]" .. desc,  ...)

    return cv1, cv2
end

local function getCV(cv, st)
    cv = isstring(cv) and GetConVar(cvPrefix .. cv) or cv
    if not cv then return end
    if st then
        cv = cv["Get" .. st](cv)
    end

    return cv
end
local function getCVPrefixed(cv, st, ply)
    return getCV(cv .. (ply and "_ply" or "_npc"), st)
end
local function getCVPrefixedAlt(cv1, cv2, st, ply)
    return getCV(cv1 .. (ply and "_ply_" or "_npc_") .. cv2, st)
end


local debugging = CreateConVar(cvPrefix .. "_debugging", 0, {}, "测试模式, 目前只会在单人模式下在你热重载!!savee_advragknockdown_autorun时顺带热重载另外一个lua", 0, 1)

-- 证明我抄袭了RagKnockdown的有力证据 7.25: 现在没有了 8.7: 你要不看看上面呢
local cv_kd_enabled = CreateConVar(cvPrefix .. "enabled", 1, cvTags, "激活整个插件 *警告! 哪怕这个插件被禁用 某些hook的运算会照常运行!*", 0, 1)
local cv_kd_enabled_ply = CreateConVar(cvPrefix .. "enableply", 1, cvTags, "对玩家启用击倒", 0, 1)
local cv_kd_enabled_npc = CreateConVar(cvPrefix .. "enablenpc", 1, cvTags, "对NPC启用击倒", 0, 1)
--local cv_kd_enabled_nextbot = CreateConVar(cvPrefix .. "enablenextbot", 1, cvTags, "对NextBot启用击倒", 0, 1)


local cv_kd_playdead_enabled = CreateConVar(cvPrefix .. "playdead_enabled", 1, cvTags, "激活假死", 0, 1)
local cv_kd_playdead_enabled_ply, cv_kd_playdead_enabled_npc = CreatePlyNPCConVar(cvPrefix .. "playdead_enabled", 1, cvTags, "启用假死", 0, 1)
local cv_kd_playdead_chance_constant = CreateConVar(cvPrefix .. "playdead_chance_constant", 0, cvTags, "假死几率无视血量限制(但几率大小仍受制于伤害)", 0, 1)
local cv_kd_playdead_chance_min = CreateConVar(cvPrefix .. "playdead_chance_min", 0.25, cvTags, "伤害最小时的假死几率", 0, 1)
local cv_kd_playdead_chance_max = CreateConVar(cvPrefix .. "playdead_chance_max", 0.95, cvTags, "伤害最大时的假死几率", 0, 1)
local cv_kd_playdead_chance_mindmg = CreateConVar(cvPrefix .. "playdead_chance_mindamage", 25, cvTags, "假死几率最小时的伤害", 0)
local cv_kd_playdead_chance_maxdmg = CreateConVar(cvPrefix .. "playdead_chance_maxdamage", 75, cvTags, "假死几率最大时的伤害", 0)
local cv_kd_playdead_chance_usepercent = CreateConVar(cvPrefix .. "playdead_chance_usepercent", 0, cvTags, "将伤害量改为伤害所占生命百分比", 0, 1)
local cv_kd_playdead_chance_mindmgpercent = CreateConVar(cvPrefix .. "playdead_chance_mindamagepercent", 0.45, cvTags, "假死几率最小时的伤害占生命值百分比", 0, 1)
local cv_kd_playdead_chance_maxdmgpercent = CreateConVar(cvPrefix .. "playdead_chance_maxdamagepercent", 0.8, cvTags, "假死几率最大时的伤害占生命值百分比", 0, 1)
local cv_kd_playdead_npc_soundemitchance = CreateConVar(cvPrefix .. "playdead_npc_soundemitchance", 0.1, cvTags, "假死NPC在通常情况下挨打发出受伤声音的几率", 0, 1)
local cv_kd_playdead_npc_reactiontime = CreateConVar(cvPrefix .. "playdead_npc_reactiontime", 5, cvTags, "NPC从进入假死到可以再次行动的时间", 0)
local cv_kd_playdead_ply_usehook_senddeathnotice = CreateConVar(cvPrefix .. "playdead_ply_usehook_senddeathnotice", 1, cvTags, "在玩家进入假死时调用SendDeathNotice", 0, 1)
local cv_kd_playdead_npc_usehook_senddeathnotice = CreateConVar(cvPrefix .. "playdead_npc_usehook_senddeathnotice", 1, cvTags, "在NPC假死时调用SendDeathNotice", 0, 1)

-- 去用chance, 加这个貌似过于臃肿了(????????)
--local cv_kd_playdead_ply_candropweapon = CreateConVar(cvPrefix .. "playdead_ply_candropweapon", 0, cvTags, "在玩家进入假死时进行常规掉落武器检测", 0, 1)
--local cv_kd_playdead_npc_candropweapon = CreateConVar(cvPrefix .. "playdead_npc_candropweapon", 1, cvTags, "在NPC假死时进行常规掉落武器检测", 0, 1)

-- 想不出来咋分 就这样吧
-- 掉落武器焊手上这点受ZCity启发 不得不承认
local cv_kd_dropweapon_enabled = CreateConVar(cvPrefix .. "dropweapon_enabled", 1, cvTags, "允许在被击倒时掉落武器", 0, 1)
CreatePlyNPCConVar(cvPrefix .. "dropweapon_enabled", 1, cvTags, "允许在被击倒时掉落武器", 0, 1)

local cv_kd_dropweapon_chance_ply, cv_kd_dropweapon_chance_npc = CreatePlyNPCConVar({cvPrefix .. "dropweapon", "chance"}, {0, 0.2}, cvTags, "在被击倒时掉落武器的几率", 0, 1)
local cv_kd_dropweapon_chance_playdead_ply, cv_kd_dropweapon_chance_playdead_npc = CreatePlyNPCConVar({cvPrefix .. "dropweapon", "chance_playdead"}, 0.5, cvTags, "在进入假死时掉落武器的几率", 0, 1)
CreatePlyNPCConVar({cvPrefix .. "dropweapon", "chance_coma"}, 1, cvTags, "在被击昏时掉落武器的几率", 0, 1)
CreatePlyNPCConVar({cvPrefix .. "dropweapon", "fulldropchance"}, {0.2, 0.4}, cvTags, "武器完全掉落的几率", 0, 1)
CreatePlyNPCConVar({cvPrefix .. "dropweapon", "holdstrength"}, {6500, 3500}, cvTags, "掉落武器在手上的约束强度, 请在游戏里使用焊接约束实验最佳数值", 0)
local cv_kd_dropweapon_npc_pickupdist = CreateConVar(cvPrefix .. "dropweapon_npc_pickupdist", 128, cvTags, "(出于对NPC智商的考量) NPC在苏醒时自动捡起武器的距离", 0)
local cv_kd_dropweapon_ply_disableweaponpicking = CreateConVar(cvPrefix .. "dropweapon_ply_disableweaponpicking", 1, cvTags, "(出于对玩家智商和观察力的考量) 如果玩家手上掉了武器则不允许玩家捡起任何其他武器", 0, 1)

-- SUDDEN DEATH
-- - Sonic.EXE The Disaster 2D Remake 
--local cv_kd_playdead_deathnotice_cooldown = CreateConVar(cvPrefix .. "playdead_deathnotice_cooldown", 5, cvTags, "死亡提示间隔, 适合防止骤死导致的双死亡提示", 0)

local cv_kd_knockdown_plyinveh = CreateConVar(cvPrefix .. "knockdown_playerinvehicle", 1, cvTags, "是否击倒在载具内的玩家(如果玩家在车里则试图让他们离开载具, 如果他们能)", 0, 1)

local cv_kd_rag_modifyleg = CreateConVar(cvPrefix .. "rag_modifyleg", 1, cvTags, "给滑铲准备的, 允许修改腿部约束以执行更加特殊的动作", 0, 1)
local cv_kd_rag_ropism = CreateConVar(cvPrefix .. "rag_ropism", 0, cvTags, "让绳子神教入侵你的游戏: 大幅增加崩溃几率, 但减小手部位移", 0, 1)

local cv_kd_knockdown_defaultbehaviour = CreateConVar(cvPrefix .. "knockdown_defaultbehaviour", 1, cvTags, "启用默认的击倒检测, 如果你有什么东西对击倒检测做了彻底改变可以关掉", 0, 1)
local cv_kd_knockdown_chance = CreateConVar(cvPrefix .. "knockdown_chance", 1, cvTags, "条件满足时击倒实体的几率, 此项无视hook结果", 0, 1)
local cv_kd_knockdown_percentdamage_enabled = CreateConVar(cvPrefix .. "knockdown_percentdamage_enabled", 1, cvTags, "允许在伤害大于实体最大生命百分比时击倒实体", 0, 1)
local cv_kd_knockdown_percentdamage = CreateConVar(cvPrefix .. "knockdown_percentdamage", 0.5, cvTags, "击倒实体所需的伤害百分比, 请注意 如果其它条件满足也是可以击倒的", 0, 1)
local cv_kd_knockdown_mindamage = CreateConVar(cvPrefix .. "knockdown_mindamage", 10, cvTags, "击倒实体最小所需的伤害, 请注意 如果力度足够也是可以击倒的", 0)
local cv_kd_knockdown_mindamageforce = CreateConVar(cvPrefix .. "knockdown_mindamageforce", 3500, cvTags, "击倒实体最小所需的伤害力度, 请注意 如果伤害足够也是可以击倒的", 0)
local cv_kd_knockdown_physgun = CreateConVar(cvPrefix .. "knockdown_physicsgun", 0, cvTags, "允许使用物理枪在拾起可击倒实体时将其击倒(像GoreBox?)", 0, 1)
local cv_kd_knockdown_gravgun = CreateConVar(cvPrefix .. "knockdown_gravitygun", 0, cvTags, "允许使用重力枪击倒某些实体(如果游戏允许)", 0, 1)

local cv_kd_knockdown_velocity = CreateConVar(cvPrefix .. "knockdown_velocity", 1, cvTags, "[总开关] 在实体速度过高时击倒实体", 0, 1)
local cv_kd_knockdown_velocity_ply, cv_kd_knockdown_velocity_npc = CreatePlyNPCConVar(cvPrefix .. "knockdown_velocity", 1, cvTags, "在速度过高时击倒实体", 0, 1)
local cv_kd_knockdown_velocity_vehicle = CreateConVar(cvPrefix .. "knockdown_velocity_exitvehicle", 0, cvTags, "在跳车时进行速度击倒检测, 出于引擎原因原版载具会在你完全下车时才检测", 0, 1)
local cv_kd_knockdown_velocity_ground = CreateConVar(cvPrefix .. "knockdown_velocity_onground", 1, cvTags, "在地面时进行速度击倒检测", 0, 1)
local cv_kd_knockdown_velocity_air = CreateConVar(cvPrefix .. "knockdown_velocity_inair", 1, cvTags, "在空中时进行速度击倒检测", 0, 1)
local cv_kd_knockdown_velocity_spd = CreateConVar(cvPrefix .. "knockdown_velocity_spd", 2000, cvTags, "在实体速度超过这个时击倒实体", 0)

local cv_kd_damagecalc_usetakedamage = CreateConVar(cvPrefix .. "knockdown_usetakedamage", 0, cvTags, "使用TakeDamageInfo并更进一步修改BulletTable, 可能会出现没受到伤害且力度不够时仍被击倒的情况", 0, 1)

local cv_kd_ctrl_useheadang = CreateConVar(cvPrefix .. "control_useheadangles", 0, cvTags, "在玩家转动视角时使用玩家目前的头部朝向计算, 可能会导致无法舒适翻滚", 0, 1)
local cv_kd_ctrl_luacode_uselocaleyeangles = CreateConVar(cvPrefix .. "control_luacode_uselocaleyeangles", 1, cvTags, "[手感][代码相关] 将要设置的EyeAngles\"局部化\"(经过Roll旋转), 可以解决部分武器包的武器后坐力垂直于地面的问题, 但可能有其它奇怪的现象", 0, 1)
local cv_kd_ctrl_luacode_dontclampeyeang = CreateConVar(cvPrefix .. "control_luacode_dontclampeyeang", 1, cvTags, "[手感] 瞄准时不钳制玩家的视角(roll仍然会被锁住), 对部分eye设置的很史的模型有奇效, 同时在手感上也和ZCity相似", 0, 1)
CreateConVar(cvPrefix .. "luacode_preplayerdraw_disabled", 0, cvTags, "[代码相关] 用以解决第一人称下部分武器包的显示问题", 0, 1)
CreateConVar(cvPrefix .. "luacode_postplayerdraw_disabled", 0, cvTags, "[代码相关] 用以解决第一人称下部分武器包的显示问题, 干预额外附件(JMod的护甲)显示", 0, 1)

local cv_kd_perf_luacode_nexttick = CreateConVar(cvPrefix .. "performance_luacode_nexttick", 0.01, cvTags, "[性能][代码相关] 下次统一运行控制器Tick()的时间, 这个值越大布娃娃效果越拉跨(但性能会好点我猜), 不建议大于0.03", 0)
local cv_kd_perf_luacode_ctrlamnt = CreateConVar(cvPrefix .. "performance_luacode_maxprocessedcontroller", 10, cvTags, "[性能][代码相关] 一tick间隔(或者是你设置的tick间隔)处理的控制器数量, 设置为0则无上限", 0)
local cv_kd_perf_luacode_tracelevel = CreateConVar(cvPrefix .. "performance_luacode_tracelevel", 4, cvTags, "[性能][代码相关] 查找Trace的层数, 越高越\"广泛\", 操作涉及到布娃娃的面越广, 但有潜在的性能消耗(低于4的话工具枪无法选择布娃娃)", 0)
local cv_kd_perf_luacode_deltamul = CreateConVar(cvPrefix .. "performance_luacode_deltamul", 1, cvTags, "[性能][代码相关][需刷新] ShadowControl运算中delta的乘数, 把它调低会增大肢体移动速度(但过低有问题) 不要让它为0, 如果你在用其它的物理引擎建议把这个设为0.5", 0)
--local cv_kd_perf_luacode_usecustomdraw = CreateConVar(cvPrefix .. "performance_luacode_usecustomdraw", 1, cvTags, "[性能][代码相关] TBA", 0, 1)
--local cv_kd_agressivecompability = CreateConVar(cvPrefix .. "agressivecompability", 0, cvTags, "通过覆盖其它钩子", 0)

CreateConVar(cvPrefix .. "rag_minmasslimit", 1, cvTags, "设置布娃娃特定部位的最小重量, 并降低布娃娃其它部位的重量. 对于物理部件特多的布娃娃可能会有Bug, 关掉这个会导致特定模型伸手可以飞天", 0, 1)
CreateConVar(cvPrefix .. "rag_forcedmass", 0, cvTags, "强制设置布娃娃特定部位的重量, 如果你在用部分二次元模型可以打开", 0, 1)
CreateConVar(cvPrefix .. "rag_forcemul", 1, cvTags, "对布娃娃施加力的乘数, 调低可能会更真实但更软", 0)

CreateConVar(cvPrefix .. "surfing", 1, cvTags, "允许滑行等\"机动性动作\", 实际上会在每physicssimulate给布娃娃施加力所以可能会有性能问题", 0, 1)
CreateConVar(cvPrefix .. "surfing_requireducking", 0, cvTags, "需要按住下蹲键才能进行\"滑行\"", 0, 1)
CreateConVar(cvPrefix .. "surfing_requireonground", 1, cvTags, "需要在地上才能滑行", 0, 1)
CreateConVar(cvPrefix .. "surfing_anydirection", 1, cvTags, "允许\"万向滑行\", 否则只会给你前后加速", 0, 1)
CreateConVar(cvPrefix .. "surfing_speedmult", 0.75, cvTags, "施加的速度百分比 不建议大于1", 0)
CreateConVar(cvPrefix .. "surfing_speedmult_maxspeed", 0.35, cvTags, "在达到最大速度时施加的速度百分比 不建议大于0.5", 0)
CreateConVar(cvPrefix .. "surfing_minspeed", 75, cvTags, "布娃娃总体速度需大于该值才能滑行", 0)
CreateConVar(cvPrefix .. "surfing_maxspeed", 400, cvTags, "达到最大速度时的速度乘数, 可以拿来做更好的滑行, 设置为低于minspeed的值可以停掉", 0)


CreateConVar(cvPrefix .. "ply_usehook_createentityragdoll", 0, cvTags, "在玩家被击倒时调用CreateEntityRagdoll", 0, 1)
CreateConVar(cvPrefix .. "playdead_ply_usehook_createentityragdoll", 1, cvTags, "在玩家假死时调用CreateEntityRagdoll", 0, 1)
CreateConVar(cvPrefix .. "npc_usehook_createentityragdoll", 0, cvTags, "在NPC被击倒时调用CreateEntityRagdoll", 0, 1)
CreateConVar(cvPrefix .. "playdead_npc_usehook_createentityragdoll", 1, cvTags, "在NPC假死时调用CreateEntityRagdoll", 0, 1)
CreateConVar(cvPrefix .. "playdead_npc_allydist", 500, cvTags, "假死NPC寻找\"友军\"的距离", 0)
CreateConVar(cvPrefix .. "playdead_npc_allyamnt", 3, cvTags, "假死NPC脱离假死需要\"友军\"的数量", 0)
CreateConVar(cvPrefix .. "playdead_npc_deployattack_timer", 15, cvTags, "假死NPC多长时间找不到敌人后才脱离假死", 0)
CreateConVar(cvPrefix .. "playdead_npc_notarget", 1, cvTags, "假死NPC是否会被其它NPC无视, 这是一个RKD的遗留指令", 0, 1)

CreateConVar(cvPrefix .. "statcalc_npc_staminadmgmul", 1, cvTags, "[对NPC] 体力伤害乘数", 0)
CreateConVar(cvPrefix .. "statcalc_npc_conscdmgmul", 1, cvTags, "[对NPC] 意识伤害乘数", 0)
CreateConVar(cvPrefix .. "statcalc_ply_staminadmgmul", 1, cvTags, "[对玩家] 体力伤害乘数", 0)
CreateConVar(cvPrefix .. "statcalc_ply_conscdmgmul", 1, cvTags, "[对玩家] 意识伤害乘数", 0)

local clcv_ctrl_nodefkeybind = CreateClientConVar(cvPrefix .. "cl_control_disabledefaultkeybind", "0", true, true, "禁用默认的瞄准方法(按住E瞄准), 可能对某些服务器的自定义按键设置有帮助", 0, 1)
local clcv_ctrl_reversedaiming = CreateClientConVar(cvPrefix .. "cl_control_reversedaiming", "0", true, true, "[仅按住E可用时] 按住E取消瞄准 而不是进行瞄准", 0, 1)
local clcv_ctrl_aim = CreateClientConVar(cvPrefix .. "cl_control_autoaim", "0", true, true, "[仅自定义按键可用时] 击倒时默认开启瞄准(0: 关闭, 1: 仅主动击倒, 2: 任何情况下被击倒(需要服务器打开相关设置!))", 0, 2) -- ToDo: 把2加上
CreateClientConVar(cvPrefix .. "cl_control_altaimkey", "0", true, true, "[仅按住E可用时] 按住[慢走键](默认是LAlt)进行瞄准", 0, 1)
CreateClientConVar(cvPrefix .. "cl_getup_smoothtransitioninterval", "0.15", true, true, "在起身后视角在和老视角和实际视角的过渡时间, 总而言之就是能让起身的视角转换看上去丝滑一点(我相信你不会把它改成1以上的值)", 0)
local clcv_luacode_nopredrawplayer = CreateClientConVar(cvPrefix .. "cl_luacode_disablepreplayerdrawwhilenotaiming", 0, true, true, "在非瞄准状态下关闭PrePlayerDraw(也就是插件通常控制玩家骨骼的部分), 这是无差别打击-会干预正常插件运行(并且效果不好)", 0, 1)
--CreateClientConVar(cvPrefix .. "cl_contrl_rollspdmul_sprint", "1.5", true, true, "在起身后视角在和老视角和实际视角的过渡时间, 总而言之就是能让起身的视角转换看上去丝滑一点(我相信你不会把它改成1以上的值)", 0)
--CreateClientConVar(cvPrefix .. "cl_contrl_rollspdmul_walk", "0.5", true, true, "在起身后视角在和老视角和实际视角的过渡时间, 总而言之就是能让起身的视角转换看上去丝滑一点(我相信你不会把它改成1以上的值)", 0)

--local clcv_perf_usecalcviewmodelview = CreateClientConVar(cvPrefix .. "cl_performance_luacode_usecalcviewmodelview", "1", true, true, "[绘制][代码相关] 是否使用武器的CalcViewModelView, 可能有神秘小Bug", 0, 1)

local cv_kd_agressivemode = CreateConVar(cvPrefix .. "luacode_agressivemode", 0, cvTags, "[需重进地图]使用激进手段处理一些hook以确保功能正常运行, 希望你永远也用不上这个", 0, 1)

-- 理论在这: 如果一个值是Userdata, 那么它的优先级就会很JB高(直接放到**当前表**的头部), 详见wiki里的hook.Add
-- 毕竟他们没限制对table的使用()
SAVEE_ADVRAGKNOCKDOWN_AGGRHOOKID = SAVEE_ADVRAGKNOCKDOWN_AGGRHOOKID or {
    "HelloHelloItsNiceToMeetYa",
    IsValid = function() return true end
}
--[[if not SAVEE_ADVRAGKNOCKDOWN_AGGRHOOKID then
    local tbl = {
        IsValid = function() return true end
    }
    local meta = {
        __index = tbl,
        __newindex = tbl,
    }
    local userData = newproxy()
    debug.setmetatable(userData, meta)

    SAVEE_ADVRAGKNOCKDOWN_AGGRHOOKID = userData
end]]

local hhook = {
    Add = function(name, id, func)
        -- 这是TM的双重保险
        if cv_kd_agressivemode:GetBool() then
            timer.Simple(tickInterval, function()
                --hook.Remove(name, id)
                hook.Add(name, SAVEE_ADVRAGKNOCKDOWN_AGGRHOOKID, function(_, ...)
                    return func(...)
                end)
            end)
        end
        hook.Add(name, id, func)
    end
}


local cvVars = {}
local function addCallback(name, type, prefix)
    local cv = GetConVar(cvPrefix .. name)
    local key = (prefix or "") .. name

    cvVars[key] = cv["Get" .. type](cv)
    cvars.AddChangeCallback(cvPrefix .. name, function()
        cvVars[key] = cv["Get" .. type](cv)
    end)
end
addCallback("cl_control_altaimkey", "Bool")
addCallback("control_luacode_uselocaleyeangles", "Bool")
addCallback("cl_getup_smoothtransitioninterval", "Float")
--addCallback("cl_contrl_rollspdmul_sprint", "Float")
--addCallback("cl_contrl_rollspdmul_walk", "Float")


--[[local var_cv_kd_ctrl_luacode_uselocaleyeangles = cv_kd_ctrl_luacode_uselocaleyeangles:GetBool()
cvars.AddChangeCallback(cvPrefix .. "control_luacode_uselocaleyeangles", function()
    var_cv_kd_ctrl_luacode_uselocaleyeangles = cv_kd_ctrl_luacode_uselocaleyeangles:GetBool()
end)]]

--local entMeta = FindMetaTable("Entity")
--local plyMeta = FindMetaTable("Player")
--local npcMeta = FindMetaTable("NPC")

local isSP = game.SinglePlayer()
local hookTable = hook.GetTable()

-- 允许你进行战术行为
local allowedKnockdownActions = {
    "sliding"
}
local allowedActions_Key = table.Flip(allowedKnockdownActions)

-- 防止你射的正爽的时候子弹从你的眼睛打到你的胳膊
local whitelistedBones = {
    ["ValveBiped.Bip01_Head1"] = true,
    ["ValveBiped.Bip01_R_Clavicle"] = true,
    ["ValveBiped.Bip01_R_UpperArm"] = true,
    ["ValveBiped.Bip01_R_Forearm"] = true,
    ["ValveBiped.Bip01_R_Hand"] = true,
    ["ValveBiped.Bip01_L_Clavicle"] = true,
    ["ValveBiped.Bip01_L_UpperArm"] = true,
    ["ValveBiped.Bip01_L_Forearm"] = true,
    ["ValveBiped.Bip01_L_Hand"] = true,
}

local blackListedHTs = {
    ["pistol"] = true,
    ["revolver"] = true,
    ["ar2"] = true,
    ["smg1"] = true,
    ["rpg"] = true,
    ["crossbow"] = true,
    ["shotgun"] = true,
    ["duel"] = true,
}
local meleeHTs = {
    ["melee"] = true,
    ["melee2"] = true,
    ["fists"] = true,
    ["knife"] = true,
}

-- Done: 是否需要将NW换成NW2? 换成NW2了

--[[SAVEE_ADVRAGKNOCKDOWN_LIMBS = {
    "ValveBiped.Bip01_L_Hand",
    "ValveBiped.Bip01_R_Hand",
}]]

--[[funchooks.Add("Entity.EyePos", "test1", function(self, ...)

    --print("Ciall1o~")

    return __undetoured(self, ...)

end)
funchooks.Add("Entity.EyePos", "test", function(self, ...)

    --print("Ciall3o~")

    return __undetoured(self, ...)

end)]]

---@param ent Entity
---@param pos Vector
---@return number
local function nearestBone(ent, pos, physRequired)

    local wls = {}

    if physRequired then
        for i = 0, ent:GetPhysicsObjectCount() - 1 do
            local bone = ent:TranslatePhysBoneToBone(i)
            wls[bone] = true
        end
    end

    local nearest, dist = -1
    for i = 0, ent:GetBoneCount() - 1 do
        if physRequired and not wls[i] then continue end
        local bPos = ent:GetBonePosition(i)
        
        if nearest == -1 or bPos:Distance(pos) < dist then 
            nearest = i 
            dist = bPos:Distance(pos) 
        end

    end

    return nearest

end

local function entTypeCheck(ent)
    if not cv_kd_enabled:GetBool() then return false end
    if not IsValid(ent) or ent:IsNextBot() or ent:IsMarkedForDeletion() or ent:Health() <= 0 then return false end
    return (ent:IsPlayer() and cv_kd_enabled_ply:GetBool()) or (ent:IsNPC() and cv_kd_enabled_npc:GetBool())
end
local function getController(ent)
    if not cv_kd_enabled:GetBool() or not IsValid(ent) then return end

    local ctrl = CLIENT and ent:GetNW2Entity("Savee_AdvRagKnockdown_Controller") or ent.Savee_AdvRagKnockdown_Controller
    if not IsValid(ctrl) or ctrl.Removing or not ctrl.GetRagdoll then return end

    local rag = ctrl:GetRagdoll()
    if not IsValid(rag) or rag:IsMarkedForDeletion() then return end

    return ctrl
end


-- 用以防止你无法在经典高中物理的向心力计算相关题因为各种傻逼事情无法起身
-- I mean, 你都能在那上面站稳了你还不能起身?(暴论)
---@param ent Entity 要检验的实体
---@return Vector 相对速度
local function getLocalizedVelocity(ent)
    local tr = util.QuickTrace(ent:GetPos(), Vector(0, 0, -32), ent)
    local myVel = ent:IsRagdoll() and ent:GetPhysicsObject():GetVelocity() or ent:GetVelocity()

    if not tr.Hit then return myVel end
    local ground, physBone, point = tr.Entity, tr.PhysicsBone or 0, tr.HitPos
    local pObj = ground:GetPhysicsObjectNum(physBone)
    local vel = IsValid(pObj) and pObj:GetVelocityAtPoint(point) or tr.Entity:GetVelocity()
    
    return myVel - vel
end


local mtx = Matrix()
local function getBoneMatrixPosAng(rag, name)
    name = rag:LookupBone(name)
    if not name then return vector_origin, angle_zero end

    rag:CopyBoneMatrix(name, mtx)
    if not mtx then return vector_origin, angle_zero end

    return mtx:GetTranslation(), mtx:GetAngles()
end

local function runThatHook(name, ...)
    local stuffs = {hook.Run(name, ...)}

    return #stuffs > 0, unpack(stuffs)
end

-- debug.lua
local traceLvl = cv_kd_perf_luacode_tracelevel:GetInt()
cvars.AddChangeCallback(cvPrefix .. "performance_luacode_tracelevel", function()
    traceLvl = cv_kd_perf_luacode_tracelevel:GetInt()
end)
local function debugTrace()

    local level = 1

    local str = ""

    while level <= traceLvl do

        local info = debug.getinfo( level, "Sln" )
        if ( !info ) then break end

        if ( info.what ) == "C" then

            str = str .. string.format( "\t%i: C function\t\"%s\"\n", level, info.name )

        else

            str = str .. string.format( "\t%i: Line %d\t\"%s\"\t\t%s\n", level, info.currentline, info.name, info.short_src )

        end

        level = level + 1

    end

    return str

end

local trs = {
    "TraceLine",
    "TraceHull",
    "TraceEntity",
    "TraceEntityHull",
}
local wlDebugTraces = {
    "DoToolTrace",
    "wire_",
    "wep_jack_gmod_hands",
    "mvp_perfecthands",
}

local function isWhiteListedTrace(traceStr)
    if not traceStr then return end
    for _, str in ipairs(wlDebugTraces) do
        if string.find(traceStr, str) then return true end
    end
    return false
end


for _, str in ipairs(trs) do
    
    local function trOverride(data, ...)

        --do return __undetoured(data, ...) end

        --print(1)
        --print(data.filter)
        --error("1 \n", 2)
        local trace = debugTrace()
        --if string.find(trace or "", "DoToolTrace") then print(111) end
        if data.getRaw or isWhiteListedTrace(trace) then
            --print(data.filter)
            data.getRaw = true
            return __undetoured(data, ...)
        end

        if data.modifiedByARKD then return __undetoured(data, ...) end
        --if SERVER then ErrorNoHalt(trace) end

        data.modifiedByARKD = true
        local filter = data.filter
        --print(filter)
        if istable(filter) then
            local found = {}

            for _, e in ipairs(filter) do

                if not isentity(e) or not IsValid(e) then continue end
                local ctrl = getController(e)
                if not IsValid(ctrl) or found[ctrl] then continue end
                found[ctrl] = true
                --print(e)
                filter[#filter + 1] = e:IsRagdoll() and ctrl:GetOwner() or ctrl:GetRagdoll()

            end

        elseif isentity(filter) then

            local ctrl = getController(filter)
            if not IsValid(ctrl) then return __undetoured(data, ...) end

            --print(111)
            data.filter = ctrl:GenerateTraceFilter()
            --if SERVER then debug.Trace() end

        elseif isfunction(filter) then

            local checked = {}

            local newfunc = function(ent)
                local ctrl = getController(ent)
                if not IsValid(ctrl) then return filter(ent) end
                if checked[ctrl] ~= nil then return checked[ctrl] end
                local own, rag = ctrl:GetOwner(), ctrl:GetRagdoll()
                local eyePos = own:EyePos()
                local rHD = ctrl:GetRArmDelta()

                local aimTr = util.TraceLine({
                    start = eyePos,
                    endpos = eyePos + ctrl:GetAimEyeAngles():Forward() * 65536,
                    filter = own,
                    mask = MASK_SHOT,
                    getRaw = true,
                })
                --print(ent, aimTr.Entity, aimTr.Entity ~= rag)
                local result
                if rHD <= 0.15 and (aimTr.Entity ~= rag or whitelistedBones[rag:GetBoneName(rag:TranslatePhysBoneToBone(aimTr.PhysicsBone) or -1)]) then
                    result = filter(own) and filter(rag)
                else
                    result = filter(own)
                end

                checked[ctrl] = result
                return result
            end

            data.filter = newfunc

        end

        --PrintTable(data)

        --if SERVER then debug.Trace() PrintTable(__raw(data, ...)) end

        return __undetoured(data, ...)

    end
    local function trOverride2(inp, _2, data, ...)

        --do return __undetoured(inp, _2, data, ...) end
        --print(1, data, ...)
        --PrintTable(inp)
        --PrintTable(_2)
        --PrintTable(data)

        local ent = data.Entity
        --if SERVER then print(data.getRaw) end
        if not IsValid(ent) or not ent:IsRagdoll() or inp.getRaw then return __undetoured(inp, _2, data, ...) end
        local ctrl = getController(ent)

        --print(1)
        if IsValid(ctrl) then
            --print(ctrl:GetOwner())
            data.Entity = ctrl:GetOwner()
            --print(data.HitBoxBone)
            --print(data.HitGroup)
            if SERVER then
                local rag = ctrl:GetRagdoll()
                local tr = util.TraceHull({
                    start = data.HitPos,
                    endpos = data.HitPos,
                    whitelist = true,
                    filter = rag,
                    getRaw = true,
                    mask = MASK_ALL,
                    mins = Vector(-2, -2, -2),
                    maxs = Vector(2, 2, 2),
                })
                local bone = rag:TranslatePhysBoneToBone(tr.PhysicsBone)
                local hitGroup = rag.Savee_AdvRagKnockdown_HitGroups[bone]
                data.HitGroup = hitGroup or 0
            elseif data.HitBox == 0 then
                data.HitGroup = ent:GetHitBoxHitGroup(data.HitBox, 0)
            end
            --print(12)
        end

        return __undetoured(inp, _2, data, ...)

    end

    funchooks.Add("util." .. str, "Savee_AdvRagKnockdown_HitScanMod", trOverride)
    funchooks.AddPost("util." .. str, "Savee_AdvRagKnockdown_HitScanMod", trOverride2)

end

local setItOnMe = {
    "Material",
    "Skin",
    "Color",
    "Model",
    "RenderMode",
    "RenderFX",
    "Bodygroup",
    "BodyGroups",
    "FlexScale",
    "FlexWeight",
}

for _, str in ipairs(setItOnMe) do

    -- 反Stack Overflow
    -- Clone Drone In the
    local dangerzone
    local function override(ent, ...)
        local ctrl = getController(ent)
        if dangerzone or not IsValid(ctrl) then return __undetoured(ent, ...) end
        
        dangerzone = true

        if ent:IsRagdoll() and ent.Initialized then
            local own = ctrl:GetOwner()
            own["Set" .. str](own, ...)
            dangerzone = false
            return
        end
        local rag = ctrl:GetRagdoll()
        
        rag["Set" .. str](rag, ...)

        dangerzone = false

        return __undetoured(ent, ...)
    end

    funchooks.Add("Entity.Set" .. str, "Savee_AdvRagKnockdown_Syncing", override)

end
local doItOnMyAnim = {
    "AddGesture",
    "AddGestureSequence",
}

for _, str in ipairs(doItOnMyAnim) do

    -- 反Stack Overflow
    -- Clone Drone In the
    local dangerzone
    local function override(ent, ...)
        local ctrl = getController(ent)
        if dangerzone or not IsValid(ctrl) then return __undetoured(ent, ...) end
        
        dangerzone = true

        local fakePly = ctrl.FakePlyModel
        
        fakePly[str](fakePly, ...)

        dangerzone = false

        return __undetoured(ent, ...)
    end

    funchooks.Add("Entity." .. str, "Savee_AdvRagKnockdown_Syncing", override)

end

local setItOnMyPhys = {
    "Velocity",
    "AbsVelocity",
    "LocalVelocity",
}

for _, str in ipairs(setItOnMyPhys) do

    local function override(ent, var, raw, ...)
        local ctrl = getController(ent)
        -- 你怎么敢忘记这么严重的事的
        -- HOW DARE YOU  - Marzia V.
        if raw or not IsValid(ctrl) or ent:IsRagdoll() then return __undetoured(ent, var, raw, ...) end

        local isPly = ent:IsPlayer()
        local rag = ctrl:GetRagdoll()
        
        for i = 0, rag:GetPhysicsObjectCount() - 1 do
            local pObj = rag:GetPhysicsObjectNum(i)
            if not IsValid(pObj) then continue end
            pObj[isPly and "ApplyForceCenter" or "SetVelocityInstantaneous"](pObj, var, raw, ...)
            --pObj:ApplyForceCenter(var, raw, ...)
        end

        return __undetoured(ent, var, raw, ...)
    end

    funchooks.Add("Entity.Set" .. str, "Savee_AdvRagKnockdown_Syncing", override)

end

local doOriginalHTs = {
    ["knife"] = true,
    ["melee"] = true,
    ["melee2"] = true,
    ["fists"] = true,
    ["magic"] = true,
    ["grenade"] = true,
    ["camera"] = true,
    ["slam"] = true,
    ["normal"] = true,
}

funchooks.Add("Player.GetShootPos", "Savee_AdvRagKnockdown_Sync", function(ply, raw, ...)

    --if SERVER then print(__undetoured(ply)) end
    --do return __undetoured(ply, ...) end

    local ctrl = getController(ply)
    if raw or not IsValid(ctrl) then return __undetoured(ply, raw, ...) end
    local rag = ctrl:GetRagdoll()

    local wep = ply:GetActiveWeapon()
    local nonFirearm = doOriginalHTs[IsValid(wep) and wep:GetHoldType() or ""]

    if nonFirearm then return ply:EyePos(raw, ...) end
    --print(nonFirearm)
    local mtx = rag:GetBoneMatrix(rag:LookupBone("ValveBiped.Bip01_R_Hand") or 0)

    -- 多门游戏支持
    if not mtx then return __undetoured(ply, raw, ...) end
    local pos, ang = mtx:GetTranslation(), mtx:GetAngles()

    local newpos, newang = LocalToWorld(handPosDelta, Angle(), pos, ang)
    local tr = util.TraceLine({
        start = pos,
        endpos = newpos,
        filter = {ply, rag},
        mask = MASK_SHOT,
    })
    --print(tr.Entity)


    return tr.HitPos
   

end)
funchooks.Add("NPC.GetShootPos", "Savee_AdvRagKnockdown_Sync", function(ply, ...)

    --if SERVER then print(__undetoured(ply)) end
    --do return __undetoured(ply, ...) end

    local ctrl = getController(ply)
    if not IsValid(ctrl) or ctrl.NotHuman then return __undetoured(ply, ...) end
    local rag = ctrl:GetRagdoll()
    local mtx = rag:GetBoneMatrix(rag:LookupBone("ValveBiped.Bip01_R_Hand") or rag:LookupBone("ValveBiped.Bip01_R_Forearm"))
    local pos, ang = mtx:GetTranslation(), mtx:GetAngles()

    local newpos, newang = LocalToWorld(handPosDelta, Angle(), pos, ang)
    local tr = util.TraceLine({
        start = pos,
        endpos = newpos,
        filter = {ply, rag},
        mask = MASK_SHOT,
    })
    --print(tr.Entity)


    return tr.HitPos
   

end)

funchooks.Add("Entity.SetOwner", "Savee_AdvRagKnockdown_AntiBadCollision", function(ent, own, raw, ...)

    if raw or not entTypeCheck(own) then return __undetoured(ent, own, raw, ...) end
    local ctrl = getController(own)

    if not IsValid(ctrl) then return __undetoured(ent, own, raw, ...) end
    local rag = ctrl:GetRagdoll()

    ctrl.OwnerModifiedEnts[ent] = true

    return __undetoured(ent, rag, raw, ...)
   
end)

funchooks.AddPost("Entity.GetOwner", "Savee_AdvRagKnockdown_AntiBadCollision", function(ent, inputs, own, ...)

    local raw = inputs[1]
    if raw or not entTypeCheck(own) then return __undetoured(ent, inputs, own, ...) end

    local ctrl = getController(own)
    if not IsValid(ctrl) or not ctrl.OwnerModifiedEnts[ent] then return __undetoured(ent, inputs, own, ...) end

    return __undetoured(ent, inputs, __raw(ctrl), ...)
   
end)

local INE = math.IsNearlyEqual

local lastSysTime_EyePos = -1
funchooks.Add("Entity.EyePos", "Savee_AdvRagKnockdown_Sync", function(ply, raw, ...)

    --do return __undetoured(ply, ...) end
    --error(1)
    --if SERVER then print(1) end
    if raw or not entTypeCheck(ply) then return __undetoured(ply, raw, ...) end

    local ctrl = getController(ply)
    if not IsValid(ctrl) or ctrl.NotHuman then return __undetoured(ply, raw, ...) end
    local sysTime = SysTime()
    
    local cache = ctrl.VarCaches["EyePos"] 
    if lastSysTime_EyePos >= sysTime and cache then 
        return Vector(cache.x, cache.y, cache.z)
    end
    lastSysTime_EyePos = sysTime + tickInterval

    local rag = ctrl:GetRagdoll()

    local bone = rag:LookupBone("ValveBiped.Bip01_R_Hand")
    if not bone then return __undetoured(ply, raw, ...) end

    local tr

    local delta = math.Clamp(CLIENT and ctrl.SmoothedRArmDelta or (ctrl:GetRArmDelta() - 0.03) * 10, 0, 1)

    if ctrl:GetAimingWeapon() and delta <= 0.15 then
        local eyeatt = rag:LookupAttachment("eyes")
        if eyeatt == 0 then return __undetoured(ply, raw, ...) end

        local eyepos = rag:GetAttachment(eyeatt).Pos
        local eyeang = rag:GetAttachment(eyeatt).Ang

        tr = util.TraceLine({
            start = eyepos,
            endpos = eyepos + eyeang:Forward() * 5 * (rag.Savee_AdvRagKnockdown_ModelScale or 1),
            filter = {ply, rag},
            mask = MASK_SHOT,
        })
    else
        local pos, ang = rag:GetBonePosition(bone)
        local newhandpos = LocalToWorld(handPosDelta, Angle(), pos, ang)
        tr = util.TraceLine({
            start = pos,
            endpos = newhandpos,
            filter = {ply, rag},
            mask = MASK_SHOT,
        })
    end

    --local wep = ply:GetActiveWeapon()

    -- 简单的解法, 极致的脑瘫
    local final = tr.HitPos - ctrl:GetAimEyeAngles():Forward()

    ctrl.VarCaches["EyePos"] = final
    --print(final)

    return final
   

end)

local lastSysTime_EyeAngles = -1

funchooks.Add("Entity.EyeAngles", "Savee_AdvRagKnockdown_Sync", function(ply, raw, ...)

    --do return __undetoured(ply, ...) end
    --error(1)
    --if SERVER then print(1) end
    if raw or not entTypeCheck(ply) then return __undetoured(ply, raw, ...) end

    local ctrl = getController(ply)
    local sysTime = SysTime()

    -- 神秘多人游戏bug
    if not IsValid(ctrl) or not ctrl.GetAimEyeAngles then return __undetoured(ply, raw, ...) end

    --print(sysTime - lastSysTime_EyeAngles)
    local cache = ctrl.VarCaches["EyeAng"]
    if lastSysTime_EyeAngles >= sysTime and isangle(cache) then 
        --print(cache, cache.r)
        return cache --Angle(cache.p, cache.y, cache.r)
    end


    lastSysTime_EyeAngles = sysTime + tickInterval * 0.01

    local ea = ctrl:GetAimEyeAngles()
    --ea.z = 0
    ea:Normalize()

    local final = ea --SERVER and ea or LerpAngle(FrameTime(), ctrl.LastEyeAng or ea, ea)
    --print("fin", final)
    ctrl.VarCaches["EyeAng"] = final * 1

    return final
   

end)

funchooks.Add("Entity.WorldSpaceCenter", "Savee_AdvRagKnockdown_Sync", function(ply, raw, ...)
    local ctrl = getController(ply)
    if raw or not IsValid(ctrl) then return __undetoured(ply, raw, ...) end

    return __undetoured(ctrl:GetRagdoll(), raw, ...)
end)

funchooks.Add("Entity.SetMoveType", "Savee_AdvRagKnockdown_Bypass", function(ply, var, raw, ...)
    local ctrl = getController(ply)
    if raw or not IsValid(ctrl) or not ctrl.Initialized then return __undetoured(ply, var, raw, ...) end

    ctrl.m_iOwnMoveType = var
    return
end)

-- AI给我提了个醒(是的有人很自恋)
-- 这玩意得留着, 因为大多数SetEyeAngles都是在强健你EyeAngles的Roll(到0)
funchooks.Add("Player.SetEyeAngles", "Savee_AdvRagKnockdown_Sync", function(ply, ang, raw, ...)

    --do return __undetoured(ply, ...) end
    --error(1)
    --if SERVER then print(1) end
    if raw or not entTypeCheck(ply) then return __undetoured(ply, ang, raw, ...) end

    local ctrl = getController(ply)
    if not IsValid(ctrl) then return __undetoured(ply, ang, raw, ...) end
    local oldAng = ctrl:GetAimEyeAngles()
    --local roll = oldAng.r

    --ang.r = 0
    --oldAng.r = 0
    local delta = ang - oldAng
    --print(delta)
    --delta:RotateAroundAxis(delta:Up(), roll)
    --print(delta)

    --ang = oldAng + delta

    -- 假定这个是后坐力
    if cvVars.control_luacode_uselocaleyeangles and oldAng.r == ang.r then
        _, ang = LocalToWorld(vector_origin, delta, vector_origin, oldAng)
    else
        ang.r = oldAng.r
    end
    --ang:RotateAroundAxis(ang:Forward(), -roll)

    ctrl.VarCaches["EyeAng"] = ang
    return __undetoured(ply, ang, raw, ...)
   
end)

funchooks.Add("Entity.GetVelocity", "Savee_AdvRagKnockdown_Sync", function(ply, ...)

    if not entTypeCheck(ply) then return __undetoured(ply, ...) end

    local ctrl = getController(ply)
    if not IsValid(ctrl) then return __undetoured(ply, ...) end
    
    local rag = ctrl:GetRagdoll()

    local vel = SERVER and rag:GetPhysicsObjectNum(0):GetVelocity() or rag:GetVelocity()

    if vel:LengthSqr() <= 64 then 
        vel = Vector()
    end
    return vel
   
end)

funchooks.Add("Entity.GetPos", "Savee_AdvRagKnockdown_Sync", function(ent, raw, ...)

    if raw or not entTypeCheck(ent) or ent:IsRagdoll() then return __undetoured(ent, raw, ...) end
    local ctrl = getController(ent)
    if not IsValid(ctrl) then return __undetoured(ent, raw, ...) end
    local rag = ctrl:GetRagdoll()
    local bone = rag:GetPos()

    return bone
   
end)
funchooks.Add("Entity.GetAngles", "Savee_AdvRagKnockdown_Sync", function(ent, raw, ...)

    if raw or not entTypeCheck(ent) then return __undetoured(ent, raw, ...) end
    local ctrl = getController(ent)

    if not IsValid(ctrl) then return __undetoured(ent, raw, ...) end
    local rag = ctrl:GetRagdoll()
    local _, ang = rag:GetBonePosition(0)

    return (ang:Up()):Angle()
   
end)

funchooks.AddPost("Entity.SetPos", "Savee_AdvRagKnockdown_Sync", function(ply, inputs, ...)

    local raw = inputs[2]
    if raw or not entTypeCheck(ply) then return __undetoured(ply, inputs, ...) end

    local ctrl = getController(ply)

    -- 神秘多人游戏bug
    if not IsValid(ctrl) then return __undetoured(ply, inputs, ...) end
    ctrl:CancelGetUp()
    local pos = inputs[1]

    local oldPos = ply:GetPos(true)
    for _, data in pairs(ctrl.RagPObjs) do
        local pObj = data.pObj
        if not data.physBone or not IsValid(pObj) then continue end
        local wtl = pObj:GetPos() - oldPos

        local oldState = pObj:IsMotionEnabled()

        pObj:EnableMotion(false)
        pObj:SetPos(pos + wtl)
        pObj:EnableMotion(oldState)
        --print("??")
    end

    return __undetoured(ply, inputs, ...)

end)

funchooks.Add("Entity.ManipulateBoneAngles", "Savee_AdvRagKnockdown_Sync", function(ply, ...)

    --do return __undetoured(ply, ...) end
    --error(1)
    --if SERVER then print(1) end
    if not ply:IsPlayer() then return __undetoured(ply, ...) end

    local ctrl = getController(ply)
    if not IsValid(ctrl) then return __undetoured(ply, ...) end
    local rag = SERVER and ctrl.FakePlyModel or ctrl:GetRagdoll()

    rag:ManipulateBoneAngles(...)

    return __undetoured(ply, ...)
   

end)
funchooks.Add("Entity.ManipulateBonePosition", "Savee_AdvRagKnockdown_Sync", function(ply, ...)

    --do return __undetoured(ply, ...) end
    --error(1)
    --if SERVER then print(1) end
    if not ply:IsPlayer() then return __undetoured(ply, ...) end

    local ctrl = getController(ply)
    if not IsValid(ctrl) then return __undetoured(ply, ...) end
    local rag = SERVER and ctrl.FakePlyModel or ctrl:GetRagdoll()

    rag:ManipulateBonePosition(...)

    return __undetoured(ply, ...)
   

end)

funchooks.Add("Entity.IsOnGround", "Savee_AdvRagKnockdown_Sync", function(ent, ...)
    if ent:IsRagdoll() then return __undetoured(ent, ...) end

    local ctrl = getController(ent)
    if not IsValid(ctrl) then return __undetoured(ent, ...) end

    return ctrl:GetRagdoll():IsOnGround(...)
end)
funchooks.Add("Entity.OnGround", "Savee_AdvRagKnockdown_Sync", function(ent, ...)
    if ent:IsRagdoll() then return __undetoured(ent, ...) end

    local ctrl = getController(ent)
    if not IsValid(ctrl) then return __undetoured(ent, ...) end

    return ctrl:GetRagdoll():OnGround(...)
end)

funchooks.Add("Player.GetAimVector", "Savee_AdvRagKnockdown_Sync", function(ply, raw, ...)

    --do return __undetoured(ply, ...) end

    local ctrl = getController(ply)
    if not IsValid(ctrl) then return __undetoured(ply, raw, ...) end
    local rag = ctrl:GetRagdoll()
    local bone = rag:LookupBone("ValveBiped.Bip01_R_Hand")

    --local eyeatt = rag:LookupAttachment("eyes")
    --if not bone or eyeatt == 0 then return __undetoured(ply, raw, ...) end

    --local eyepos = rag:GetAttachment(eyeatt).Pos

    local handpos, handang = rag:GetBonePosition(bone)
    handpos, handang = LocalToWorld(handPosDelta, Angle(), handpos, handang)

    --[[local tr = util.TraceLine({
        start = eyepos,
        endpos = eyepos + ctrl:GetAimEyeAngles():Forward() * 65536,
        filter = {ply, rag},
        mask = MASK_SHOT,
    })]]

    --local finalAV = CLIENT and ctrl.LastEyeAng or ctrl:GetAimEyeAngles()
    --finalAV.r = 0
    --finalAV:Normalize()
    --finalAV = finalAV:Forward()


    local av = raw and __raw(ply, ...) or __undetoured(ply, ...) --(tr.HitPos - eyepos):GetNormalized()
    --print(rDelta)


    return LerpVector(CLIENT and ctrl.SmoothedRArmDelta or math.Clamp((ctrl:GetRArmDelta() - 0.03) * 10, 0, 1), av, handang:Forward())
   

end)


--[[funchooks.Add("Player.IsPlayingTaunt", "Savee_AdvRagKnockdown_TauntOverride", function(ply, ...)

    --do return __undetoured(ply, ...) end

    local ctrl = getController(ply)
    if not IsValid(ctrl) or true then return __undetoured(ply, ...) end
    
    -- TODO: 把IN_USE检测换了
    return false
   

end)]]

-- ARC9的后坐力解决不了, 所以享受你的90°手动压枪 Slurp Slurp你
funchooks.Add("CUserCmd.SetViewAngles", "Savee_AdvRagKnockdown_RecoilCorrection", function(cmd, ang, raw, ...)
    if not raw and handlingKnockdownedCmd then
        local oldAng = cmd:GetViewAngles(true)
        if ang.r == 0 then
            ang.r = oldAng.r
        end
        --local roll = oldAng.r
        --print(roll)
        --print("wdym")

        local delta = ang - oldAng
        --print(delta)
        oldAng:RotateAroundAxis(oldAng:Forward(), delta.r)
        oldAng:RotateAroundAxis(oldAng:Right(), -delta.p)
        oldAng:RotateAroundAxis(oldAng:Up(), delta.y)

        ang = oldAng
    end
    return __undetoured(cmd, ang, raw, ...)
end)
--[[funchooks.AddPost("CUserCmd.GetViewAngles", "Savee_AdvRagKnockdown_RecoilCorrection", function(cmd, inputs, ang, ...)
    local raw = inputs[1]
    if not raw and handlingKnockdownedCmd then
        local newAng = Angle(ang.p, ang.y, ang.r)
        newAng:RotateAroundAxis(ang:Forward(), -ang.r)
        --print("wdym")
        ang = newAng
    end
    return __undetoured(cmd, inputs, ang, ...)
end)]]

local handling
-- 武器支持
hook.Add("EntityFireBullets", "Savee_AdvRagKnockdown_HitScanMod", function(ent, bullet, fucked)
    --local wep = ent
    if handling then return end
    if ent:IsWeapon() then ent = ent:GetOwner() end
    
    if SERVER then
        handling = true
        local result = hook.Run("EntityFireBullets", ent, bullet)
        handling = false
        if not result and isbool(result) then return false end

        local cb = bullet.Callback
        bullet.Callback = function(attacker, btr, di)
            --BTR!???????

            --btr = table.Copy(btr)

            --print(tr.HitGroup)
            --print(di)
            --tr.HitGroup = 1
            local rag = btr.Entity

            --bullet.Fucked = true
            --print(btr.HitPos)

            local ctrl = getController(rag)
            --print(rag)
            if IsValid(ctrl) and IsValid(rag) and rag:IsRagdoll() then
                local own = ctrl:GetOwner()

                local tr = util.TraceHull({
                    start = btr.HitPos,
                    endpos = btr.HitPos,
                    whitelist = true,
                    filter = rag,
                    getRaw = true,
                    mask = MASK_ALL,
                    mins = Vector(-2, -2, -2),
                    maxs = Vector(2, 2, 2),
                })
                local bone = rag:TranslatePhysBoneToBone(tr.PhysicsBone)
                local hitGroup = rag.Savee_AdvRagKnockdown_HitGroups[bone]
  
                -- 神秘Bug, 我忘记重名的事了
                btr.HitBoxBone = bone
                btr.HitBox = rag.Savee_AdvRagKnockdown_HitBoxes[bone] or btr.HitBox
                btr.HitGroup = hitGroup or btr.HitGroup --own:GetHitBoxHitGroup(rag.Savee_AdvRagKnockdown_HitBoxes[bone], 0)
                btr.Entity = own
                --print("WTF")
            end
            --di:SetDamage(114514)
            --cb(attacker, tr, di)

            local result

            --print(btr.Entity)
            --print(di)
            if cb then
                --print(btr.HitGroup)
                result = cb(attacker, btr, di)
                --print(1, di, btr.Entity)
            end
            --local ent = btr.Entity
            --[[if ent == btr.Entity then
                print("?2")
            end]]
            if SERVER and cv_kd_damagecalc_usetakedamage:GetBool() and IsValid(rag) then
                if rag:IsRagdoll() then
                    Savee_AdvRagKnockdown_DoRagDamage(rag, di, di:GetDamage() > 0)
                else
                    Savee_AdvRagKnockdown_DMGKnockdown(rag, di, di:GetDamage() > 0)
                end
            end

            return result

        end
    end

    ---@type Entity
    local ctrl = getController(ent)
    --print(ent)
    if not IsValid(ctrl) then return true end
    --print("ccc")

    local rag = ctrl:GetRagdoll()
    --[[local eyeatt = rag:LookupAttachment("eyes")

    local eyepos = rag:GetAttachment(eyeatt).Pos]]

    --print(bullet.Src, ent:EyePos(), ent:GetShootPos())

    local shootPos = ent:GetShootPos()
    local eyePos = ent:EyePos()

    local rHD = ctrl:GetRArmDelta()
    --print(rHD)

    local wep = bullet.Inflictor or bullet.Attacker

    --print(rHD, bullet.Src, eyePos, shootPos)
    if (IsValid(wep) and not wep:IsScripted() or bullet.Src == shootPos) and rHD <= 0.15 then
        bullet.Src = eyePos + bullet.Dir
        --print(1)
    elseif rHD > 0.15 and bullet.Src == eyePos then
        bullet.Src = shootPos
    end

    --bullet.Src = eyePos

    local handpos, handang = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_R_Hand")
    handpos, handang = LocalToWorld(handPosDelta, Angle(), handpos, handang)

    --[[local tr = util.TraceLine({
        start = eyepos,
        endpos = eyepos + ctrl:GetAimEyeAngles():Forward() * 65536,
        filter = {ent, rag},
        mask = MASK_SHOT,
    })]]
    --local actualav = (tr.HitPos - shootPos):GetNormalized()
    local av = CLIENT and bullet.Dir or ent:GetAimVector()
    -- 神秘Bug修复
    local bDir = (isSP or SERVER) and bullet.Dir or av
    if IsValid(wep) and wep.IsVJBaseWeapon then -- VJ兼容, 现在让那些子弹从枪管射出
        bDir = av
    end

    --print(bDir:Angle(), av:Angle(), ent:GetAimVector(true):Angle(), ent:EyeAngles(true))
    local _, dDir = WorldToLocal(vector_origin, bDir:Angle(), vector_origin, av:Angle())

    --print(dDir)
    --bDir = ctrl:GetAimEyeAngles():Forward()
    --bDir:Rotate(dDir)

    local hAngFwd = handang:Forward()
    --hAngFwd:Rotate(Angle(0, 0, 0))
    hAngFwd:Rotate(dDir)
    --bDir = LocalToWorld(dDir, angle_zero, ctrl:GetAimEyeAngles():Forward(), angle_zero)
    --dDir = LocalToWorld(dDir, angle_zero, handang:Forward(), handang)
    --dDir:Normalize()


    --print(rDelta)

    --print(bullet.IgnoreEntity)
    --print(bullet.Src, ent:EyePos(), ent:GetShootPos())
    --print(math.Clamp((rHD - 0.03), 0, 1))
    --print(rHD)
    bullet.Dir = LerpVector(math.Clamp((rHD - 0.03) * 10, 0, 1), bDir, hAngFwd)

    --[[local tr = util.TraceLine({
        start = bullet.Src,
        endpos = bullet.Src + bullet.Dir * 65536,
        filter = {ent, rag},
        mask = MASK_SHOT,
    })]]
    --[[local headPos = rag:GetBoneMatrix(rag:LookupBone("ValveBiped.Bip01_Head1") or 1)
    local headPos, headAng = headPos:GetTranslation(), headPos:GetAngles()
    headPos = LocalToWorld(Vector(5, -5, 0), angle_zero, headPos, headAng)]]
    --print(headPos)

    local vel = rag:GetVelocity() * tickInterval * 2
    --print(vel)
    --print(tickInterval, fra)
    local aimDir = ctrl:GetAimEyeAngles():Forward()
    local aimTr = util.TraceLine({
        start = eyePos + aimDir * 12 + vel * (ctrl.LowPose and 2 or 1),
        endpos = eyePos + aimDir * 65536 + vel,
        filter = ent,
        mask = MASK_SHOT,
        getRaw = true,
    })
    --util.QuickTrace(eyePos, ctrl:GetAimEyeAngles():Forward() * 1000)
    --print(aimTr.Entity)
    -- 确认你不是机器人
    -- 有效防止MTM Neutrino Cannon 把你囊死的问题
    if not IsValid(bullet.IgnoreEntity) and rHD <= 0.2 and (aimTr.Entity ~= rag or whitelistedBones[rag:GetBoneName(rag:TranslatePhysBoneToBone(aimTr.PhysicsBone) or -1)]) then
        bullet.IgnoreEntity = ctrl:GetRagdoll()
    --[[else
        print(bullet.IgnoreEntity, rHD, rag:GetBoneName(rag:TranslatePhysBoneToBone(aimTr.PhysicsBone)), aimTr.Entity ~= rag)]]
    end

    return true --__undetoured(ent, bullet)

end)

-- 所以你不必要在空中蹲下然后发现自己起不来
-- 就当是在穿墙吧
-- 2026/11/我忘了: 把SDK代码扣出去以应用自己的License 
hook.Add("SetupMove", "Savee_AdvRagKnockdown_RagMoveOverride", function(ply, mv)
    
    local ctrl = ply.Savee_AdvRagKnockdown_Controller
    if CLIENT or not IsValid(ctrl) then return end

    mv:SetVelocity(vector_origin)

end)

hook.Add("PlayerSwitchWeapon", "Savee_AdvRagKnockdown_Unconsciousness", function(ply, old, new)
    local ctrl = getController(ply)
    if not IsValid(ctrl) then return end

    if new:GetClass() == "arkd_nullweapon" then 
        return false 
    elseif ctrl:IsUnConsciousness(true) then
        return true
    end
end)

hook.Add("EntityEmitSound", "Savee_AdvRagKnockdown_Unconsciousness", function(data)
    -- 给AnimModel用, 用以消除布娃娃Sequence内置的B动静
    local ent = data.Entity
    if IsValid(ent) and ent:GetNW2Bool("Savee_AdvRagKnockdown_SuppressMySound") then return false end
end)

-- 直接从RKD偷的
local blackListedMV = {
    [MOVETYPE_NOCLIP] = true,
    [MOVETYPE_LADDER] = true,
}

local doKnockdown
local tickCos = {
    -- Controller Tick
    coroutine.create(function()
        while true do
            local time = math.max(tickInterval, cv_kd_perf_luacode_nexttick:GetFloat())
            local isFucked = cv_kd_perf_luacode_ctrlamnt:GetInt() ~= 0
            local amnt = 0

            local ctrls = ents.FindByClass("ent_savee_advragknockdown_ctrl")
            table.sort(ctrls, function(a)
                local own = a:GetOwner()
                if not IsValid(own) then return end

                return a:IsPlayer()
            end)

            for _, ent in ipairs(ctrls) do
                if not IsValid(ent) or ent:IsMarkedForDeletion() then continue end

                local own = ent:GetOwner()
                if not IsValid(ent:GetRagdoll()) or not IsValid(own) or own:IsMarkedForDeletion() or own:Health() <= 0 then ent:RemoveSelf() continue end

                -- 操你妈我受不了了
                -- 说真的要不是AI天天在那说这个玩意我都快把它忘了
                -- (SpecialAction: 啊对对对)
                ProtectedCall(function()
                   ent:Tick() 
                end)
                if own:IsPlayer() then continue end

                amnt = amnt + 1
                if isFucked and amnt >= cv_kd_perf_luacode_ctrlamnt:GetInt() then
                    amnt = 0
                    coroutine.wait(time)
                end
            end
            coroutine.wait(time)
        end
    end),
    -- Velocity Knockdown
    coroutine.create(function()
        while SERVER do
            local enabled = cv_kd_knockdown_velocity:GetBool() 
            if not enabled then coroutine.wait(1) continue end

            local velLen = cv_kd_knockdown_velocity_spd:GetFloat()
            local air = cv_kd_knockdown_velocity_air:GetBool() --AimJimbar EHVV Plsus
            local ground = cv_kd_knockdown_velocity_ground:GetBool()

            for _, ent in ipairs(ents.GetAll()) do
                if not IsValid(ent) or not entTypeCheck(ent) then continue end
                ---@cast ent Entity
                if blackListedMV[ent:GetMoveType()] then continue end
                if not getCVPrefixed("knockdown_velocity", "Bool", ent:IsPlayer()) then continue end
                local pos = ent:GetPos()
                local min, max = ent:OBBMins(), ent:OBBMaxs()
                local groundTr = util.TraceHull({
                    start = pos, 
                    endpos = pos - Vector(0, 0, 8), 
                    mins = min,
                    maxs = max,
                    filter = ent,
                })

                local onGround = groundTr.Hit
                if onGround and not ground or (not onGround and not air) then continue end

                local vel = getLocalizedVelocity(ent)
                local len = vel:Length()
                if len < velLen then continue end
                doKnockdown(ent) -- 傻逼代码

                coroutine.wait(tickInterval)
            end
            coroutine.wait(0.1)
        end
    end),
}

hook.Add("Tick", "Savee_AdvRagKnockdown_CtrlTick", function()
    for _, co in ipairs(tickCos) do
        if coroutine.status(co) ~= "suspended" then continue end
        coroutine.resume(co)
    end    
end)

hook.Add("CalcMainActivity", "Savee_AdvRagKnockdown_Correction", function(ply)
    local ctrl = getController(ply)
    if not IsValid(ctrl) then return end

    return ctrl:HasKeyInput(IN_DUCK) and ACT_MP_CROUCH_IDLE or ACT_MP_STAND_IDLE, -1
end)
    
if SERVER then
    --util.AddNetworkString("Savee_AdvRagKnockdown_UpdateRagLimbs")
    util.AddNetworkString("Savee_AdvRagKnockdown_OperationMsg")

    -- https://wiki.facepunch.com/gmod/ENTITY:TriggerOutput
    local function setupMapLua()
        local lua = ents.Create("lua_run")
        lua:SetName("arkd_teletrigger")
        lua:Spawn()
        lua:SetKeyValue("Code", [[
            local ent, tele = ACTIVATOR, CALLER
            local ctrl = Savee_AdvRagKnockdown_GetController(ent)
            --print(not IsValid(ctrl), CurTime() - ctrl.LastTeleport < 0.01, ctrl.LastTriggeredTeleporter == tele)
            if not IsValid(ctrl) or (CurTime() - ctrl.LastTeleport < 0.01 and ctrl.LastTriggeredTeleporter == tele) then return end

            /*local tbl = {
                64,
                8,
                1024,
            }
            for i = 1, 3 do
                if tele:HasSpawnFlags(tbl[i]) then 
                    --print(ent)
                    if ent:IsRagdoll() then 
                        --print("YES")
                        ctrl:CorrectRagdollLimbPosition()
                    end
                    return 
                end
            end*/

            local rag = ctrl:GetRagdoll()
            local truePos = ent:GetInternalVariable("m_vecOrigin")
            if ent:IsNPC() then truePos = truePos + Vector(0, 0, 60) + rag:GetVelocity() * engine.TickInterval() end
            ctrl:RePositionRagdoll(truePos)
            ctrl.LastTriggeredTeleporter = tele
            ctrl.LastTeleport = CurTime()
            ent:SetPos(truePos, true)
            ent:SetSaveValue("m_vecOrigin", vector_origin)
            --ent:SetLocalPos(vector_origin)
            --print("STILLHERE")
        ]])

        local bestFilterEver = ents.Create("filter_savee_arkd")
        bestFilterEver:SetName("Savee_ARKD_Filter")
        bestFilterEver:Spawn()

        local namesWeFucked = {}
        for _, v in ipairs(ents.FindByClass("trigger_teleport")) do
            v:Fire("AddOutput", "OnStartTouch arkd_teletrigger:RunCode:0:-1")

            local filterName = v:GetInternalVariable("filtername")
            if namesWeFucked[filterName] then continue end
            if #filterName == 0 then
                v:SetSaveValue("m_hFilter", bestFilterEver)
                continue 
            end

            local newFilterName = "Savee_ARKD_ModifiedFilter_" .. filterName
            namesWeFucked[filterName] = true

            local filter = ents.FindByName(filterName)[1]
            filter:SetName(newFilterName)
        
            -- 原因是我们已经草过布娃娃的肢体了, 这会导致引擎不认你的布娃娃(并导致除了序号0以外的PhysObj全部瞬移到九霄云外顺带草一边恁的物理引擎)
            -- btw 这么做也可以辅助玩家识别避免玩家被当成布娃娃丢走(?)
            local multism = ents.Create("filter_multi")
            multism:SetName(filterName)
            multism:SetKeyValue("FilterType", 0)
            multism:SetKeyValue("Filter01", newFilterName)
            multism:SetKeyValue("Filter02", "Savee_ARKD_Filter")
            multism:Spawn()

            v:SetSaveValue("m_hFilter", multism)
            --print("OVO")
        end
    end

    hook.Add("InitPostEntity", "Savee_AdvRagKnockdown_FuckWithTeleporters", setupMapLua)
    hook.Add("PostCleanupMap", "Savee_AdvRagKnockdown_FuckWithTeleporters", setupMapLua)

    --[[---@param ctrl Entity
    ---@param rag Entity
    ---@param di CTakeDamageInfo
    local function doBrainDamages(ctrl, rag, di)

        local ct = CurTime()
        local dmg = di:GetDamage()

        local tr = util.TraceHull({
            start = di:GetDamagePosition(),
            endpos = di:GetDamagePosition(),
            whitelist = true,
            filter = {rag},
            getRaw = true,
            mask = MASK_ALL,
            mins = Vector(-2, -2, -2),
            maxs = Vector(2, 2, 2),
        })
        local bone = rag:TranslatePhysBoneToBone(tr.PhysicsBone)
        local hitGroup = rag.Savee_AdvRagKnockdown_HitGroups[bone]

        --print(hitGroup)

        local forceMul = math.max(0.5, di:GetDamageForce():Length() / 3500)
        local hgMul = hitGroupMuls[hitGroup or 0]
        local dtMul = dmgTypeMuls[di:GetDamageType()]
        local stDmg = (dmg * 0.8) * (hgMul and hgMul[1] or 1) * (dtMul and dtMul[1] or 1) * forceMul
        local csDmg = (dmg * 0.5) * (hgMul and hgMul[2] or 1) * (dtMul and dtMul[2] or 1) * forceMul

        --print(rag:GetBoneName(bone), rag.Savee_AdvRagKnockdown_HitGroups[bone])

        local stamina = ctrl:GetStamina()
        stamina = stamina - stDmg

        local consc = ctrl:GetConsciousness()
        consc = consc - csDmg

        ctrl:SetStamina(math.max(0, stamina))
        ctrl:SetConsciousness(math.max(0, consc))

        ctrl.NextRegenStamina = math.max(ct, ctrl.NextRegenStamina) + math.Clamp(dmg / 20, 0.1, 1.5) * forceMul / 2
        ctrl.NextRegenConsciousness = math.max(ct, ctrl.NextRegenConsciousness) + math.Clamp(dmg / 10, 0.1, 2) * forceMul / 2

    end]]

    local function canPlayDead(ply, di)
        if not IsValid(ply) or not cv_kd_playdead_enabled:GetBool() then return false end

        if di and (not ply:IsPlayer() and cv_kd_playdead_enabled_npc:GetBool() 
        or ply:IsPlayer() and cv_kd_playdead_enabled_ply:GetBool()) then
            local dmg = di:GetDamage()
            
            local mindmg, maxdmg = cv_kd_playdead_chance_mindmg:GetFloat(), cv_kd_playdead_chance_maxdmg:GetFloat()
            
            if cv_kd_playdead_chance_usepercent:GetBool() then
                mindmg, maxdmg = cv_kd_playdead_chance_mindmgpercent:GetFloat(), cv_kd_playdead_chance_maxdmgpercent:GetFloat()
                dmg = dmg / ply:GetMaxHealth()
            end

            if not cv_kd_playdead_chance_constant:GetBool() and dmg < mindmg then return false end

            local percent = math.Clamp(math.Clamp(dmg, mindmg, maxdmg) / (maxdmg - mindmg), cv_kd_playdead_chance_min:GetFloat(), cv_kd_playdead_chance_max:GetFloat())
            return math.Rand(0.01, 1) <= percent
        end

        return false
    end

    ---是的, 因为这是**不兼容**, 所以下面的代码做了**兼容**
    --[[local incompatibleOnNPCKilledHooks = {
        "ARC9_OnNPCKilled", -- 会草飞Killicon绘制
    }]]

    ---@param ent NPC
    local function doPlayDead(ent, ctrl, di)
        if not ctrl.LastStand and (ent:IsPlayer() and cv_kd_playdead_ply_usehook_senddeathnotice:GetBool()) or (ent:IsNPC() and cv_kd_playdead_npc_usehook_senddeathnotice:GetBool()) then
            local atk, inf
            if di and not isvector(di) then
                atk = di:GetAttacker()
                inf = di:GetInflictor()

                -- ARC9兼容
                if inf == atk and isfunction(atk.GetActiveWeapon) then
                    local wep = atk:GetActiveWeapon()
                    inf = (IsValid(wep) and wep.ARC9) and wep or inf
                end
                --if not IsValid(inf) then inf = di:GetInflictor() end
            end

            local fl = 0
            if ent:IsNPC() and ent:Disposition(atk) == D_LI then
                fl = 1
            elseif atk:IsNPC() and atk:Disposition(ent) == D_LI then
                fl = 2
            end

            --local hooks = hookTable.OnNPCKilled
            --[[for _, id in ipairs(incompatibleOnNPCKilledHooks) do
                if not hooks[id] then continue end
                hooks[id](ent, atk, inf)
            end]]
            hook.Run("SendDeathNotice", 
                atk:IsPlayer() and atk or hook.Run("GetDeathNoticeEntityName", atk), IsValid(inf) and inf:GetClass(), 
                ent:IsPlayer() and ent or hook.Run("GetDeathNoticeEntityName", ent), fl)
        end

        if ent:IsNPC() then
            ent:ClearSchedule()
            ent:ClearGoal()
            ent:TaskComplete()
            ent:SetIdealActivity(ACT_IDLE)
            ent:SetActivity(ACT_IDLE)

            ctrl.EmittingSound = true
            --ent:SetSchedule(SCHED_DIE_RAGDOLL)
            ent:StartEngineTask(ai.GetTaskID("TASK_EMIT_DEATH"), 0)
            ctrl.EmittingSound = false
            ctrl.ReactionTime = CurTime() + cv_kd_playdead_npc_reactiontime:GetFloat()
        end

        ctrl.PlayingDead = true
    end

    local blMdlCache = {
        ["models/player.mdl"] = true
    }

    local wlMoveTypes = {
        [MOVETYPE_CUSTOM] = true,
        [MOVETYPE_STEP] = true,
        [MOVETYPE_LADDER] = true,
        [MOVETYPE_ISOMETRIC] = true,
        [MOVETYPE_WALK] = true,
    }

    function doKnockdown(ply, vec, bone, playdead, manual)
        if not cv_kd_enabled:GetBool() then return end
        if not entTypeCheck(ply) then return end

        local mdl = ply:GetModel()
        if blMdlCache[mdl] then 
            return
        elseif not file.Exists(string.sub(mdl, 1, -4) .. "phy", "GAME") then -- 没有物理文件击倒个瘠薄
            blMdlCache[mdl] = true
            return
        end

        --print("正在击倒: ", ply, vec, bone)

        local oldCtrl = getController(ply)
        if IsValid(oldCtrl) then
            if playdead and not oldCtrl.LastStand then
                doPlayDead(ply, oldCtrl, vec)
                oldCtrl.LastStand = true
            end
            oldCtrl:CancelGetUp()

            if ply:IsNPC() then
                oldCtrl:SetCachedVar("NPC_CanGetUpVar", false, math.Rand(3, 7))
            end
        end

        if ply:IsPlayer() and ply:InVehicle() then
            if not cv_kd_knockdown_plyinveh:GetBool() then return end
            local can = hook.Run("CanExitVehicle", ply:GetVehicle(), ply)
            if not can then return end
            ply:ExitVehicle()
        end
        local ctrl = IsValid(oldCtrl) and oldCtrl or ents.Create("ent_savee_advragknockdown_ctrl")
        if not IsValid(oldCtrl) then
            ctrl:SetOwner(ply)
            ctrl:SetPos(ply:GetPos())
            if playdead then
                doPlayDead(ply, ctrl, vec)
                ctrl.LastStand = true
            end
            ctrl.ManualKnockdown = manual
            ctrl:Spawn()
            -- 防误触
            ctrl.NextGetUp = CurTime() + 0.5
        end
        --do return end
        --ply:SetNW2Entity("Savee_AdvRagKnockdown_Controller", ent)
        local rag = ctrl:GetRagdoll()
        if vec and IsValid(rag) then
            if not isvector(vec) then
                ctrl.DI_MarkedAsTaken[vec] = true 
                --print()
                rag:TakePhysicsDamage(vec) 
                ctrl:DoBrainDamages(vec, true)
                return ctrl
            end
            
            if not bone then
                for i = 0, rag:GetPhysicsObjectCount() - 1 do
                    local pObj = rag:GetPhysicsObjectNum(i)
                    pObj:ApplyForceCenter(vec)
                end
            else
                local bone = rag:TranslateBoneToPhysBone(bone)
                local pObj = rag:GetPhysicsObjectNum(bone)
                if not pObj then return ctrl end
                pObj:ApplyForceCenter(vec)
            end
        end

        return ctrl
    end

    local mvBlacklist = {
        [MOVETYPE_VPHYSICS] = true,
        [MOVETYPE_FLY] = true,
        [MOVETYPE_FLYGRAVITY] = true,
    }

    local function calcRagDamage(rag, di, take)

        --if not cv_kd_enabled:GetBool() then return end

        --do return end

        ---@type Entity
        local ctrl = getController(rag)
        if not IsValid(ctrl) then return end
        --print(di, rag, ctrl.DI_MarkedAsTaken[di])

        
        if not take or not IsValid(ctrl) or ctrl:IsMarkedForDeletion() or ctrl.DI_MarkedAsTaken[di] then
            return
        end
        --if ctrl.DI_MarkedAsTaken[di] then return end
        
        if not rag:IsRagdoll() then
            rag = IsValid(ctrl) and ctrl:GetRagdoll()
            --if IsValid(rag) then rag:TakePhysicsDamage(di) end
            ctrl:DoBrainDamages(di)
            return
        end

        --error("RAT!")
        --print(di)
        --local count = table.Count(ctrl.DI_MarkedAsTaken)
        --if count >= 100 then error("FUCK") end

        local own = ctrl:GetOwner()
        if not IsValid(own) or rag == own then return end
        --if own:IsFlagSet(FL_KILLME) or own:IsFlagSet(FL_TRANSRAGDOLL) then return end

        local ct = CurTime()

        local dmg = di:GetDamage()
        local atk = di:GetAttacker()

        local wep = di:GetInflictor() or atk:GetActiveWeapon()

        if (atk == own or atk == rag) and own:IsNPC() and IsValid(wep) and wep:GetClass() == "weapon_stunstick" then
            --di:SetDamage(0)
            --print("HYW")
            return
        end
        --print("HYW2")

        local dmgPos = di:GetDamagePosition()

        local tr = util.TraceHull({
            start = dmgPos,
            endpos = dmgPos,
            whitelist = true,
            filter = {rag},
            getRaw = true,
            mask = MASK_ALL,
            mins = Vector(-2, -2, -2),
            maxs = Vector(2, 2, 2),
        })
        local bone = rag:TranslatePhysBoneToBone(tr.PhysicsBone)
        local hitGroup = rag.Savee_AdvRagKnockdown_HitGroups[bone]

        -- Done: 伤害计算优化
        --print(atk:IsWorld())
        --print(atk, (atk:IsWorld() or (atk:CreatedByMap() and atk:GetMoveType() ~= MOVETYPE_VPHYSICS) or atk:IsRagdoll()) and (di:IsDamageType(DMG_CRUSH) or di:IsDamageType(DMG_FALL)))
        if atk:IsWorld() or (IsValid(atk) and (atk:GetSolid() == SOLID_VPHYSICS and (atk:IsRagdoll() or atk:CreatedByMap()))) then
            return
        else
            hook.Run(own:IsPlayer() and "ScalePlayerDamage" or "ScaleNPCDamage", own, hitGroup, di)
        end
        --print(di:GetDamage())
        --if not IsValid(own) then return end
        --[[local tbl = {}
        for _, func in ipairs(infos) do
            --print(func, di["Get" .. func](di))
            tbl[func] = di["Get" .. func](di)
        end

        -- 参见funchooks(修改Trace的那些)
        -- 这个是子弹适配, Trace的是给像Apex Hands SWEP这样的玩意准备的
        -- 撬棍会同时触发两个条件, 所以要修复
        print("对Rag的Own造成伤害: ", rag, own, di)
        ctrl.DI_GoingToTake[#ctrl.DI_GoingToTake + 1] = tbl
        ctrl.DI_MarkedAsTaken[di] = true]]
        local inf = di:GetInflictor()

        if IsValid(inf) and (atk:IsRagdoll() or (inf ~= atk and ((inf:IsNPC() and not mvBlacklist[inf:GetMoveType()]) or inf:IsPlayer() or inf:IsNextBot() or inf:GetClass() == "func_breakable_surf"))) then
            di:SetDamage(math.floor(dmg / 50))
        end

        ctrl:DoBrainDamages(di)
        ctrl.DI_MarkedAsTaken[di] = true
        own:TakeDamageInfo(di, true)

        --print(rag, own, di)

        --[[if di:GetDamage() >= own:Health() then
            --ctrl:Remove()
            own:SetParent(NULL)
        end]]

    end

    local function doKnockdownDetection(ent, di, take, nowepdrop)

        if not cv_kd_enabled:GetBool() or not cv_kd_knockdown_defaultbehaviour:GetBool() then return end

        --print(take)
        --print(take)
        if not take then return end

        --if ent:IsPlayer() and ent:Health() > 35 then return end
        --if ent:IsPlayer() then return end

        if not entTypeCheck(ent) then return end
        if ent:GetMoveType() == MOVETYPE_VPHYSICS then return end
        
        local hp = ent:Health()
        --print(dmg, hp)
        
        if hp <= 0 then return end
        
        if di then
            local dmg = di:GetDamage()
            local result, should = runThatHook("Savee_AdvRagKnockdown_ShouldKnockdown", ent, di, take)
            if result and not should then return end


            if not (cv_kd_knockdown_percentdamage_enabled:GetBool() and dmg / ent:GetMaxHealth() > cv_kd_knockdown_percentdamage:GetFloat()) 
            and (dmg <= cv_kd_knockdown_mindamage:GetFloat() and di:GetDamageForce():Length() < cv_kd_knockdown_mindamageforce:GetFloat()) then return end

            if cv_kd_knockdown_chance:GetFloat() < math.Rand(0.01, 1) then return end
        end
            --print(ent:Health())
        --if dmg >= ent:Health() or ent:Health() <= 0 then return end
        --print("我要被踹翻了Help: ", ent, di)
    
        --if not ent:LookupBone("ValveBiped.Bip01_L_Hand") or not ent:LookupBone("ValveBiped.Bip01_R_Hand") then return end 
        --if not then return end

        --print("我真的要被踹翻了Help: ", ent, di)

        

        --ent:SetVelocity(di:GetDamageForce())
        --doKnockdown(ent, di)

        --do return end
        local isPly = ent:IsPlayer()
        local playdead = canPlayDead(ent, di)
        local ctrl = doKnockdown(ent, di, nil, playdead, nowepdrop)
        if not nowepdrop and IsValid(ctrl) then
            local rng = math.Rand(0.01, 1)
            if (playdead and 
            (isPly and cv_kd_dropweapon_chance_playdead_ply or cv_kd_dropweapon_chance_playdead_npc) or (isPly and cv_kd_dropweapon_chance_ply or cv_kd_dropweapon_chance_npc)):GetFloat() > rng then 
                timer.Simple(tickInterval, function()
                    if not IsValid(ctrl) then return end
                    ctrl:CreateDroppedWeapon()
                end)
            end
        end

        return true
    end
    
    Savee_AdvRagKnockdown_DMGKnockdown = doKnockdownDetection
    Savee_AdvRagKnockdown_DoRagDamage = calcRagDamage
    Savee_AdvRagKnockdown_DoKnockdown = doKnockdown

    -- 甲级战犯, 崩溃主要导致者(对NPC 我猜)
    -- 导致我浪费好几个小时的罪魁祸首
    -- 经验证, 可能是布娃娃移除的时机不对/未能消除所有约束导致

    local function doConstStuffs(ctrl, const, rag)
        if not IsValid(const) then return end
        const.CreatedByARKD = true
        ctrl.ReplacedConsts[#ctrl.ReplacedConsts + 1] = const
        table.remove(rag.Constraints)
    end

    function Savee_AdvRagKnockdown_ReplaceRagConstraint(ctrl, rag, pObjs, bchild, bparent, minAng, maxAng, fric, ent)
        if not IsValid(rag) or not bchild or not bparent then return end
        if not rag:LookupBone(bparent) or not rag:LookupBone(bchild) then return end

        if pObjs and (not pObjs[bparent].physBone or not pObjs[bchild].physBone) then return end
        --print(bparent)

        --local _
        minAng = minAng or Angle()
        maxAng = maxAng or Angle()
        fric = fric or 0

        -- 我甚至记得下来完整的前缀
        -- 每个正常模型都有的玩意, 没有就让它滚
        local lArm = pObjs and pObjs[bparent].id or rag:TranslateBoneToPhysBone(rag:LookupBone(bparent))
        local lHand = pObjs and pObjs[bchild].id or rag:TranslateBoneToPhysBone(rag:LookupBone(bchild))
        local lArmP = pObjs and pObjs[bparent].pObj or rag:GetPhysicsObjectNum(lArm)
        local lHandP = pObjs and pObjs[bchild].pObj or rag:GetPhysicsObjectNum(lHand)
        --print(rag:GetBoneName(rag:LookupBone(bparent)), rag:GetBoneName(rag:LookupBone(bchild)), rag:GetBoneName(rag:TranslatePhysBoneToBone(lArm)))
        local oldHandPos, oldHandAng, oldArmPos, oldArmAng = lHandP:GetPos(), lHandP:GetAngles(), lArmP:GetPos(), lArmP:GetAngles()
        --local oldHandAng = lHandP:GetAngles()

        --lHandP:ClearGameFlag(FVPHYSICS_PART_OF_RAGDOLL)
        --lHandP:ClearGameFlag(FVPHYSICS_MULTIOBJECT_ENTITY)
        local gotAnEnt = IsValid(ent)
        if not gotAnEnt then
            ent = ents.Create("base_anim")
            ent:SetModel(rag:GetModel())
            ent:SetPos(rag:GetPos())
            ent:SetNoDraw(true)
            ent:DrawShadow(false)
            ent:Spawn()
        end

        -- 我希望布娃娃的相对骨骼修改始终如一
        -- constraint.AdvBallsocket局部过头(即相对当前角度), 需要复原才行
        local parentMtx, childMtx = ent:GetBoneMatrix(ent:LookupBone(bparent)), ent:GetBoneMatrix(ent:LookupBone(bchild))
        if not parentMtx or not childMtx then SafeRemoveEntityDelayed(ent, tickInterval) return end
        local armPos, armAng = parentMtx:GetTranslation(), parentMtx:GetAngles()
        local handPos, handAng = childMtx:GetTranslation(), childMtx:GetAngles()

        --SafeRemoveEntityDelayed(ent, tickInterval)
        if not gotAnEnt then ent:Remove() end
    
        lArmP:SetPos(armPos)
        lArmP:SetAngles(armAng)

        lHandP:SetPos(handPos)
        lHandP:SetAngles(handAng)

        local wtlLH = WorldToLocal(handPos, handAng, armPos, armAng)

        --lHandP:SetAngles(oldArmAng)
        -- 瞧瞧我发现了什么, phys_ragdollconstraint!
        -- Verified By Savee14702 100%(Except one axis)
        --lHandP:SetAngles(oldHandAng)
        --lHandP:Wake()
        --local const = constraint.AdvBallsocket(rag, rag, lArm, lHand, wtlLH, nil, 0, 0, minAng.p, minAng.y, minAng.r, maxAng.p, maxAng.y, maxAng.r, fric, fric, fric, 0, 1)
        --local _, correctedAng = LocalToWorld(vector_origin, Angle(0, 0, -90), vector_origin, lArmP:GetAngles())
        --lHandP:SetAngles(correctedAng)
        --[[ctrl.Constraint_ProperLocalPos[#ctrl.Constraint_ProperLocalPos + 1] = {
            lHandP,
            lArmP,
            wtlLH,
            bchild
        }]]
        local const = constraint.AdvBallsocket(rag, rag, lArm, lHand, wtlLH, nil, 0, 0, minAng.p, minAng.y, minAng.r, maxAng.p, maxAng.y, maxAng.r, fric, fric, fric, 0, 1)
        --const:SetPos(lHandP:GetPos())
        --const:FollowBone(rag, lArm)
        doConstStuffs(ctrl, const, rag)
        const = constraint.NoCollide(rag, rag, lHand, lArm, true)
        doConstStuffs(ctrl, const, rag)

        -- 绳子神教!!!!!!!!!!! --叛徒, btw绳子救不了VPhysics
        if cv_kd_rag_ropism:GetBool() then
            local const2 = constraint.Rope(rag, rag, lArm, lHand, wtlLH, vector_origin, 0.1, 1, 0, 0, "")
            doConstStuffs(ctrl, const2, rag)
        end

        lArmP:SetPos(oldArmPos)
        lArmP:SetAngles(oldArmAng)
    
        lHandP:SetPos(oldHandPos)
        lHandP:SetAngles(oldHandAng)

        rag:RemoveInternalConstraint(lHand)

        -- ?
        --doConstStuffs(ctrl, const, rag)



        --lHandP:SetAngles(oldArmAng)
        --lHandP:Wake()

        --constraint.AddConstraintTable(rag, const)
        --[[if IsValid(constEst) then 
            table.insert(rag.Savee_AdvRagKnockdown_ShitConsts, constEst)
        end
        if IsValid(constRop) then 
            table.insert(rag.Savee_AdvRagKnockdown_ShitConsts, constRop)
        end]]


        --print("Approved By Queen JIAFEI 100%")

    end
    local replaceConst = Savee_AdvRagKnockdown_ReplaceRagConstraint

    -- ToDo: 修复和propotions(拼写.jpg)的冲突, 主要体现在RagConstraint上 Slvrp Slvrp你
    --[[local function restorePos(tbl)
        for _, data in ipairs(tbl) do
            local pObj = data[1]
            pObj:SetPos(data[2])
            pObj:SetAngles(data[3])
            pObj:Wake()
        end
    end]]
    function Savee_AdvRagKnockdown_ReplaceRagConstraints(rag, pObjs)
        local ctrl = getController(rag)

        --[[local posData = {}
        for _, data in pairs(pObjs) do
            if not data.physBone then continue end
            local pObj = data.pObj
            posData[#posData + 1] = {pObj, pObj:GetPos(), pObj:GetAngles()}
        end]]

        local ent = ents.Create("base_anim")
        ent:SetModel(rag:GetModel())
        ent:SetPos(rag:GetPos())
        ent:SetNoDraw(true)
        ent:DrawShadow(false)
        ent:Spawn()

        replaceConst(ctrl, rag, pObjs, "ValveBiped.Bip01_Head1", "ValveBiped.Bip01_Spine2", -Angle(15, 60, 50), Angle(15, 40, 50), 0, ent)
        
        local angMax = Angle(75, 80, 80)
        replaceConst(ctrl, rag, pObjs, "ValveBiped.Bip01_L_Hand", "ValveBiped.Bip01_L_Forearm", -angMax, angMax, 0, ent)
        replaceConst(ctrl, rag, pObjs, "ValveBiped.Bip01_R_Hand", "ValveBiped.Bip01_R_Forearm", -angMax, angMax, 0, ent)
    

        --angMax = Angle(80, 80, 80)
        --Savee_AdvRagKnockdown_ReplaceRagConstraint(ctrl, rag, pObjs, "ValveBiped.Bip01_L_UpperArm", "ValveBiped.Bip01_Spine2", -angMax, angMax, 0)
        --Savee_AdvRagKnockdown_ReplaceRagConstraint(ctrl, rag, pObjs, "ValveBiped.Bip01_R_UpperArm", "ValveBiped.Bip01_Spine2", -angMax, angMax, 0)

        if not cv_kd_rag_modifyleg:GetBool() then 
            ent:Remove()
            --restorePos(posData)
            return 
        end

        angMax = Angle(75, 30, 30)
        local angMin = Angle(-20, -90, -30)
        replaceConst(ctrl, rag, pObjs, "ValveBiped.Bip01_L_Thigh", "ValveBiped.Bip01_Pelvis", angMin, angMax, 0, ent)
        replaceConst(ctrl, rag, pObjs, "ValveBiped.Bip01_R_Thigh", "ValveBiped.Bip01_Pelvis", angMin, angMax, 0, ent)
            
        ent:Remove()
        --restorePos(posData)

    end

    -- 换图支持, 再加上复制器似乎总是识别布娃娃和NPC
    -- 我本来打算直接抄的 但是看起来不行
    --[[function Savee_AdvRagKnockdown_RecreateKnockdownState(ent)
        for i, rag in ipairs(ents.FindInSphere(ent:GetPos(), 32)) do
            if not IsValid(rag) or rag:GetModel() ~= ent:GetModel() then continue end

        end
    end]]

    ---@diagnostic disable-next-line: gmod-net-read-write-order-mismatch
    net.Receive("Savee_AdvRagKnockdown_OperationMsg", function(len, p)

        local type = net.ReadUInt(BITCOUNT_OPERATIONINFO)

        ---@type Entity
        local ctrl = p.Savee_AdvRagKnockdown_Controller
        -- 击倒我
        if type == 0 then
            if IsValid(ctrl) then ctrl:CancelGetUp() return end
            local ctrl = doKnockdown(p)
            if not IsValid(ctrl) then return end
            local actionStr = net.ReadString()

            if actionStr and allowedActions_Key[actionStr] then
                ctrl:AddStatus(actionStr, true)
            end
        elseif IsValid(ctrl) then
            if type == 1 then
                local n = net.ReadUInt(2)
                --print(n == 2 and not ctrl:GetAimingWeapon())
                ctrl:SetAimingWeapon(n == 2 and not ctrl:GetAimingWeapon() or n ~= 2 and tobool(n))
            else
                local n = net.ReadUInt(2)
                ctrl.LowPose = (n ~= 2 and tobool(n) or not ctrl.LowPose)
            end
        end
        --if not IsValid(ctrl) then return end
    
    end)

    local replaceACTs = {
        --[ACT_HL2MP_GESTURE_RANGE_ATTACK_MELEE] = ACT_HL2MP_GESTURE_RANGE_ATTACK_KNIFE
    }

    funchooks.Add("Player.AnimRestartGesture", "Savee_AdvRagKnockdown_Sync", function(ply, _, act, autokill, ...)
    
        local ctrl = getController(ply)
        if not IsValid(ctrl) then return __undetoured(ply, _, act, autokill, ...) end
        act = ply:TranslateWeaponActivity(act)
        act = replaceACTs[act] or act
        ctrl.FakePlyModel:RestartGesture(act, true, autokill)

        return __undetoured(ply, _, act, autokill, ...)
    
    end)
    --[[funchooks.Add("Entity.DispatchTraceAttack", "Savee_AdvRagKnockdown_BulletStuffs", function(ply, _, traceResult, ...)
    
        local ctrl = getController(ply)
        if true or not IsValid(ctrl) then return __undetoured(ply, _, traceResult, ...) end
        print("IShoot")

        return __undetoured(ply, _, traceResult, ...)
    
    end)]]
    --[[funchooks.Add("Entity.SetModel", "Savee_AdvRagKnockdown_Sync", function(ent, ...)
    
        local ctrl = getController(ent)
        if IsValid(ctrl) and not ent:IsRagdoll() then ctrl:Remove() end

        return __undetoured(ent, ...)
    
    end)]]

    --[[local dis = 0


    -- 优化(真的吗?)

    --[[funchooks.AddPost("Player.CreateRagdoll", "Savee_AdvRagKnockdown_InheritRagVel", function(ply, ...)
    
        local ctrl = getController(ply)
        if not IsValid(ctrl) then return __undetoured(ply, ...) end
        local rag = ctrl:GetRagdoll()
        if not IsValid(rag) then return __undetoured(ply, ...) end

        local deadRag = ply:GetRagdollEntity()
        for i = 0, deadRag:GetPhysicsObjectCount() - 1 do
            local pObj1, pObj2 = deadRag:GetPhysicsObjectNum(i), rag:GetPhysicsObjectNum(i)
            if not IsValid(pObj1) or not IsValid(pObj2) then continue end
            pObj1:SetPos(pObj2:GetPos())
            pObj1:SetAngles(pObj2:GetAngles())
            pObj1:SetVelocity(pObj2:GetVelocity())
            --print(1)
        end
        return __undetoured(ply, ...)
    
    end)]]

    -- @EzBodyDamage
    funchooks.Add("Entity.TakeDamageInfo", "Savee_AdvRagKnockdown_DmgModSupport", function(ent, di, raw, ...)
    
        --local ctrl = getController(ent)
        local dmg = di:GetDamage()
        if raw or not cv_kd_damagecalc_usetakedamage:GetBool() then return __undetoured(ent, di, raw, ...) end
        --print(di)
        if ent:IsRagdoll() then
            calcRagDamage(ent, di, dmg > 0)
        end
        doKnockdownDetection(ent, di, dmg > 0)
        --print(ent, dmg)

        return __undetoured(ent, di, raw, ...)
    
    end)
    funchooks.Add("Entity.DispatchTraceAttack", "Savee_AdvRagKnockdown_DmgModSupport", function(atk, di, res, raw, ...)
    
        --local ctrl = getController(ent)
        local ent = res.Entity
        local dmg = di:GetDamage()
        if raw or not IsValid(ent) or not cv_kd_damagecalc_usetakedamage:GetBool() then return __undetoured(atk, di, res, raw, ...) end
        --print(di)
        if ent:IsRagdoll() then
            calcRagDamage(ent, di, dmg > 0)
        end
        doKnockdownDetection(ent, di, dmg > 0)

        return __undetoured(atk, di, res, raw, ...)
    
    end)
    funchooks.Add("Entity.TakeDamage", "Savee_AdvRagKnockdown_DmgModSupport", function(ent, dmg, atk, inf, raw, ...)
        --local ctrl = getController(ent)
        if raw or not cv_kd_damagecalc_usetakedamage:GetBool() then return __undetoured(ent, dmg, atk, inf, raw, ...) end

        local di = DamageInfo()
        di:SetDamage(dmg)
        di:SetDamageType(DMG_GENERIC)
        if IsValid(atk) then di:SetAttacker(atk) end
        if isentity(inf) and IsValid(inf) then di:SetInflictor(inf) end
        if ent:IsRagdoll() then
            calcRagDamage(ent, di, dmg > 0)
        end
        doKnockdownDetection(ent, di, dmg > 0)

        return __undetoured(ent, dmg, atk, inf, raw, ...)
    
    end)
    
    funchooks.Add("NPC.GetAimVector", "Savee_AdvRagKnockdown_Sync", function(ply, raw, ...)

        local ctrl = getController(ply)
        if not IsValid(ctrl) or ctrl.NotHuman then return __undetoured(ply, raw, ...) end
        local rag = ctrl:GetRagdoll()
        local bone = rag:LookupBone("ValveBiped.Bip01_R_Hand")

        local handpos, handang = rag:GetBonePosition(bone)
        handpos, handang = LocalToWorld(handPosDelta, Angle(), handpos, handang)

        --[[local tr = util.TraceLine({
            start = eyepos,
            endpos = eyepos + ctrl:GetAimEyeAngles():Forward() * 65536,
            filter = {ply, rag},
            mask = MASK_SHOT,
        })]]

        local av = raw and __raw(ply, ...) or ctrl:GetAimEyeAngles():Forward() --(tr.HitPos - eyepos):GetNormalized()
        --print(rDelta)


        return LerpVector(math.Clamp((ctrl:GetRArmDelta() - 0.03) * 10, 0, 1), av, handang:Forward())
    
    end)

    funchooks.Add("Entity.BodyTarget", "Savee_AdvRagKnockdown_Sync", function(ply, vec, raw, ...)

        local ctrl = getController(ply)
        if not IsValid(ctrl) or ctrl.NotHuman then return __undetoured(ply, vec, raw, ...) end
        local rag = ctrl:GetRagdoll()
        local bone = rag:LookupBone("ValveBiped.Bip01_Spine2")

        local pos = rag:GetBonePosition(bone)

        return pos
    
    end)
    funchooks.Add("Entity.HeadTarget", "Savee_AdvRagKnockdown_Sync", function(ply, vec, raw, ...)

        local ctrl = getController(ply)
        if not IsValid(ctrl) or ctrl.NotHuman then return __undetoured(ply, vec, raw, ...) end
        local rag = ctrl:GetRagdoll()
        local bone = rag:LookupBone("ValveBiped.Bip01_Head1")

        local pos = rag:GetBonePosition(bone)

        return pos
    
    end)

    funchooks.Add("NPC.Disposition", "Savee_AdvRagKnockdown_Sync", function(ply, ent, raw, ...)

        local ctrl = getController(ent)
        if raw or not IsValid(ctrl) or not ent:IsRagdoll() or ply == ent then return __undetoured(ply, ent, raw, ...) end
        local own = ctrl:GetOwner(true)

        return ply:Disposition(own)
    
    end)
    --local ent = ents.Create("npc_combine_s")
    --ent:Spawn()
    --doKnockdown(ent)

    --[[hook.Add("OnEntityCreated", "Savee_AdvRagKnockdown_DONTFUCKMYGAME", function(ent)
        timer.Simple(tickInterval * 5, function()
            if not IsValid(ent) then return end
            ent.Savee_AdvRagKnockdown_CanBeKnockdowned = true
        end)
    end)]]

    hook.Add("PlayerUse", "Savee_AdvRagKnockdown_HelpFriendly", function(ply, ent)
        -- 无法在被击倒时扶起队友.jpg
        if IsValid(getController(ply)) or not ply:KeyDown(IN_WALK) then return end

        local ctrl = getController(ent)
        if not IsValid(ctrl) then return end 
        ent = ctrl:GetOwner()

        if not ent:IsNPC() or (ent:Disposition(ply) < D_LI and not GetConVar("ai_ignoreplayers"):GetBool()) then return end
        
        ctrl:TryGetUp()
        
        return false
    end)

    hook.Add("EntityEmitSound", "Savee_AdvRagKnockdown_Unconsciousness", function(data)
        local ent = data.Entity
        local ctrl = getController(ent)

        if not IsValid(ctrl) or ctrl.EmittingSound then return end
        if ctrl.NPCState_Unconsciousness 
        or ctrl.PlayDead and math.Rand(0.01, 1) > cv_kd_playdead_npc_soundemitchance:GetFloat() 
        then return false end
    end)
    
    hook.Add("PostCleanupMap", "Savee_AdvRagKnockdown_ResetRagdoll", function()
    
        for _, ent in ipairs(ents.FindByClass("ent_savee_advragknockdown_ctrl")) do
            if not IsValid(ent) or ent:IsMarkedForDeletion() then continue end
            
            local own = ent:GetOwner()
            local rag = ent:GetRagdoll()
            if not IsValid(rag) or not IsValid(own) or not own:IsPlayer() or not own:Alive() 
            or own.inKillMove
            then ent:RemoveSelf() continue end

            Savee_AdvRagKnockdown_ReplaceRagConstraints(rag, ent.RagPObjs)
        end
    
    end)

    hook.Add("OnNPCKilled", "Savee_AdvRagKnockdown_SetNPCPos", function(npc)
        local ctrl = getController(npc)
        if not IsValid(ctrl) or not ctrl.Initialized then return end

        npc:SetPos(ctrl:GetRagdoll():GetPos(true), true)

    end)

    local keys = {
        "PrimaryAttack",
        "SecondaryAttack",
        "Reload",
    }
    hook.Add("CanTool", "Savee_AdvRagKnockdown_Tooling", function(ply, tr, toolname, tool, button, fucked)
        if button == 4 or string.find(string.lower(toolname), "npc") then return end
    
        local ent = tr.Entity
        if fucked or ply == ent or not entTypeCheck(ent) then return end
        
        --if not hook.Run("CanTool", ply, tr, toolname, tool, button, true) then return false end
        local ctrl = getController(ent)
        if IsValid(ctrl) then
            ctrl.CollisionGroupChangedByPickup = true
            ent:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)

            local toolGun = ply:GetActiveWeapon()
            if toolGun:GetClass() ~= "gmod_tool" then return end

            toolGun[keys[button]](toolGun)
            return false
        end
    end)

    hook.Add("PhysgunPickup", "Savee_AdvRagKnockdown_TransStuffIntoRag", function(ply, ent, fucked)
        if fucked or ply == ent or not entTypeCheck(ent) then return end

        local ctrl = IsValid(getController(ent))
        if not cv_kd_knockdown_physgun:GetBool() and not ctrl then return end

        if not hook.Run("PhysgunPickup", ply, ent, true) then return false end
        local result = ctrl or doKnockdownDetection(ent, nil, true, true)
        if result then
            getController(ent).CollisionGroupChangedByPickup = true
            ent:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
        end
        return not result
    end)
    hook.Add("OnPhysgunPickup", "Savee_AdvRagKnockdown_TransGetUpIntoSleep", function(ply, ent)
        local ctrl = getController(ent)
        if not ent:IsRagdoll() or not IsValid(ctrl) then return end
        
        ctrl:CancelGetUp()
    end)

    hook.Add("GravGunPunt", "Savee_AdvRagKnockdown_TransStuffIntoRag", function(ply, ent, fucked)
        if fucked or not cv_kd_knockdown_gravgun:GetBool() or ply == ent or not entTypeCheck(ent) then return end
        if hook.Run("GravGunPunt", ply, ent, true) == false or not doKnockdownDetection(ent, nil, true) then return false end
        
        return true
    end)

    hook.Add("CreateEntityRagdoll", "Savee_AdvRagKnockdown_InheritRagVel", function(ent, dRag, fucked)
        --print(dRag)
        ---@type Entity
        local ctrl = getController(ent)
        if fucked or not IsValid(ctrl) or dRag:IsMarkedForDeletion() then return end

        --do dRag:Remove() return end

        --ent:SetParent(nil)

        --print("ent有点死了: ", ent, dRag)

        --print(ent)
    
        ---@type Entity
        local rag = ctrl:GetRagdoll()

        local dataList = {}

        --print(1)
        for i = 0, rag:GetPhysicsObjectCount() - 1 do
            local pObj = dRag:GetPhysicsObjectNum(i)
            local pObjRag = rag:GetPhysicsObjectNum(i)
            if not IsValid(pObj) or not IsValid(pObjRag) then continue end
            dataList[i] = {pObjRag:GetPos(), pObjRag:GetAngles()}
            pObj:Wake()
            pObj:SetVelocityInstantaneous(pObjRag:GetVelocity())
        end

        -- 是的没错, 这玩意可以用, 因为它是全局的
        -- 几乎完全参考了duplicator.lua
        local constTypes = duplicator.ConstraintType
        local consts = rag.Constraints or {}
        for _, const in ipairs(consts) do
            local type = const.Type
            local typeData = constTypes[type]
            if not typeData or const.CreatedByARKD then continue end -- 坏了吃到自家菜了

            local args = {}
            for _, arg in ipairs(typeData.Args) do
                arg = const[arg]
                if arg == rag then arg = dRag end
                args[#args + 1] = arg ~= nil and arg or false
            end

            -- 开始复现目标Constraint
            local newConst = constraint[type](unpack(args))
            if not newConst then continue end

            undo.ReplaceEntity(const, newConst)
            cleanup.ReplaceEntity(const, newConst)
        end

        timer.Simple(tickInterval, function()
            if not IsValid(dRag) then return end

            for i, data in pairs(dataList) do
                local pObj = dRag:GetPhysicsObjectNum(i)
                if not IsValid(pObj) then continue end
                pObj:SetPos(data[1])
                pObj:SetAngles(data[2])
            end
        end)

        ctrl:RemoveSelf()

    end)

    hook.Add("PlayerCanPickupWeapon", "Savee_AdvRagKnockdown_NoRepeatedPickup", function(ply, wep)
        --print(wep)
        if wep:GetClass() == "arkd_nullweapon" then return true end
        
        local ctrl = getController(ply)
        if not IsValid(ctrl) then return end
        local dropped = ply:HasWeapon("arkd_nullweapon")
        --print(dropped)

        if dropped and (cv_kd_dropweapon_ply_disableweaponpicking:GetBool() or (ctrl.DroppedWeapon and wep == ctrl.DroppedWeapon[1])) then 
            return false 
        end
        
    end)

    hook.Add("CanPlayerEnterVehicle", "Savee_AdvRagKnockdown_NoVehicle", function(ply)
        --print(dRag)
        ---@type Entity
        local ctrl = getController(ply)
        if IsValid(ctrl) then return false end
    end)

    hook.Add("PlayerLeaveVehicle", "Savee_AdvRagKnockdown_VelocityKnockdown", function(ply, veh)
        if not cv_kd_knockdown_velocity_ply:GetBool() or not cv_kd_knockdown_velocity_vehicle:GetBool() then return end
        local vel = getLocalizedVelocity(veh)
        if vel:Length() < cv_kd_knockdown_velocity_spd:GetFloat() then return end

        doKnockdown(ply)
    end)

    hook.Add("SetupPlayerVisibility", "Savee_AdvRagKnockdown_PVS", function(ply, ve)
        if IsValid(ve) and ve ~= ply then return end
        local ctrl = getController(ply)
        if not IsValid(ctrl) then return end
        local rag = ctrl:GetRagdoll()

        AddOriginToPVS(ply:EyePos())
    end)

    -- 我们有单独的布娃娃伤害计算, 所以把这个玩意剔除掉
    hhook.Add("EntityTakeDamage", "Savee_AdvRagKnockdown_OwnerCorrection", function(rag, di)

        local atk = di:GetAttacker()

        --local ctrl = getController(atk)
        if IsValid(getController(rag)) and rag:IsRagdoll() and atk == di:GetInflictor() and di:IsDamageType(DMG_CRUSH) then
            return true
        end
    
    end)
    hook.Add("PostEntityTakeDamage", "Savee_AdvRagKnockdown_RagDamage", function(rag, di, take)

        if not cv_kd_enabled:GetBool() or cv_kd_damagecalc_usetakedamage:GetBool() or rag:IsMarkedForDeletion() then return end
        --print("IC2")
        calcRagDamage(rag, di, take)
    
    end)

    hook.Add("PostEntityTakeDamage", "Savee_AdvRagKnockdown_Knockdown", function(ent, di, take)

        if not cv_kd_enabled:GetBool() or ent:IsMarkedForDeletion() then return end
        if cv_kd_damagecalc_usetakedamage:GetBool() then return end

        doKnockdownDetection(ent, di, take)

    end)

    hook.Add("DoAnimationEvent", "Savee_AdvRagKnockdown_Shooting", function(ply, ev, data)
        local ctrl = getController(ply)
        if not IsValid(ctrl) then return end
    
        ctrl.FakePlyModel:AddGesture(data)
    end)

    local blackListedInputs_NonAiming = {
        IN_ATTACK2,
        IN_RELOAD,
    }
    local blackListedInputs = {
        IN_SPEED,
        IN_DUCK,
    }

    
    -- 加个优先级
    lowpriohook.Add("StartCommand", "Savee_AdvRagKnockdown_RagView", function(ply, cmd)
        ---@type Entity
        local ctrl = ply.Savee_AdvRagKnockdown_Controller
        handlingKnockdownedCmd = IsValid(ctrl)
        if not IsValid(ctrl) then return end


        local stamina = ctrl:GetStamina()
        local consc = ctrl:GetConsciousness()

        if consc < 15 then cmd:ClearButtons() end

        --cmd:RemoveKey()
        --print(cmd:GetViewAngles())

        for key, stat in pairs(ctrl.KeyInputs) do
            if not stat or cmd:KeyDown(key) then continue end
            ctrl.KeyInputs[key] = nil
        end

        --print(ctrl.AimEyeAngles)
        --print(angDelta)

        local wep = ply:GetActiveWeapon()
        local aiming = ctrl:GetAimingWeapon()

        for _, key in ipairs(blackListedInputs) do
            if not cmd:KeyDown(key) then continue end
            ctrl:AddKeyInput(key)
            cmd:RemoveKey(key)
        end

        if (not aiming or consc < 55) and IsValid(wep) then
            for _, key in ipairs(blackListedInputs_NonAiming) do
                if not cmd:KeyDown(key) then continue end
                ctrl:AddKeyInput(key)
                cmd:RemoveKey(key)
            end
            
            local ht = wep:GetHoldType()
            if cmd:KeyDown(IN_ATTACK) and (meleeHTs[ht] or (wep:Clip1() == 0 and blackListedHTs[ht])) then
                ctrl:AddKeyInput(IN_ATTACK)
                cmd:RemoveKey(IN_ATTACK)
            end
        elseif ctrl:GetLArmDelta() > 0.3 and cmd:KeyDown(IN_RELOAD) then
            cmd:RemoveKey(IN_RELOAD)
        end
    
    end)
    --[[hook.Add("OnNPCKilled", "Savee_AdvRagKnockdown_SBBugs", function(npc)
        do return end
        ---@type Entity
        local ctrl = npc.Savee_AdvRagKnockdown_Controller
        if not IsValid(ctrl) then return end
        local rag = ctrl:GetRagdoll()
        if not IsValid(rag) then return end

        npc:SetParent(nil)
        npc:SetPos(rag:GetPos())
        npc:RemoveEffects(EF_BONEMERGE)
    
    end)]]

    --[[funchooks.Add("_G.SetPhysConstraintSystem", "Savee_AdvRagKnockdown_Test", function(sys, ...)
        --print(sys)
        return __undetoured(sys, ...)
    end)]]
    local dupe_lastRun = -1
    local pendingEnts, pendingRags = {}, {}

    duplicator.Disallow("ent_savee_advragknockdown_ctrl")
    duplicator.RegisterEntityModifier("Savee_Advragknockdown_DupeMod", function(_, dupeEnt, data)
        local init = data[1]
        if not init then return end
        local ct = CurTime()
        if dupe_lastRun ~= ct then
            --print(ct - dupe_lastRun, ct, dupe_lastRun)
            pendingEnts, pendingRags = {}, {}
            dupe_lastRun = ct
        end

        if dupeEnt:IsRagdoll() then
            pendingRags[init] = dupeEnt
        else
            pendingEnts[init] = dupeEnt
        end

        
        local ent, rag = pendingEnts[init], pendingRags[init]
        --print(init, ent, rag, dupeEnt)
        if not IsValid(ent) or not IsValid(rag) then return end

        ent.Savee_AdvRagKnockdown_Controller = nil
        rag.Savee_AdvRagKnockdown_Controller = nil

        -- ToDo: 去sa_01测试一下崩溃是否由复制器导致
        -- 出于傻逼因素 constraintTable会保存原实体的东西, 这他妈到底怎么回事???
        for i, data in ipairs(constraint.FindConstraints(ent, "NoCollide")) do
            local npc = data.Ent1
            local ctrl = getController(npc)
            if IsValid(ctrl) and ctrl:GetRagdoll() == data.Ent2 then
                table.RemoveByValue(ent.Constraints, data.Constraint)
            end
        end
        
        --print("?")

        --PrintTable(ent.Constraints)

        ---@cast ent Entity
        ---@cast rag Entity
        local ctrl = ents.Create("ent_savee_advragknockdown_ctrl")
        ctrl:SetOwner(ent, true)
        ctrl:SetPos(ent:GetPos())
        ctrl:SetRagdoll(rag)
        ctrl:Spawn()

        --timer.Simple(tickInterval * 5, function() print(ctrl) end)

        pendingEnts[init], pendingRags[init] = nil, nil
    end)

    -- 兼容

    -- 你将见证我那 超市神明的代码
    hook.Add("Savee_AdvRagKnockdown_ShouldKnockdown", "Savee_AdvRagKnockdown_Compability", function(ent)
        if ent:GetNW2Bool("EvilDown") then return false end
    end)

    hook.Add("EvilDown", "Savee_AdvRagKnockdown_DoRagdoll", function(ent, rag)
        local ctrl = getController(ent)
        if not IsValid(ctrl) then return end
        local ourRag = ctrl:GetRagdoll()
        if not IsValid(ourRag) then return end

        for i = 0, rag:GetPhysicsObjectCount() - 1 do
            local pObj, ourpObj = rag:GetPhysicsObjectNum(i), ourRag:GetPhysicsObjectNum(i)
            pObj:SetPos(ourpObj:GetPos())
            pObj:SetAngles(ourpObj:GetAngles())
            pObj:SetVelocityInstantaneous(ourpObj:GetVelocity())
        end

        ctrl:Remove()
    end)

    -- 你兼容了个几把
    -- ToDo: 确认这真的兼容了
    hook.Add("BSMod_KillMoveStarted", "Savee_AdvRagKnockdown_PosCorrection", function(ply, tar)
        local plyCtrl = getController(ply)
        local tarCtrl = getController(tar)
        if IsValid(plyCtrl) then plyCtrl:RemoveSelf() end
        if IsValid(tarCtrl) then tarCtrl:RemoveSelf() end
    end)

else

    --local cv_userenderview = CreateClientConVar(cvPrefix .. "cl_userenderview", 1, true, true, "使用RenderView, 可能会导致性能问题, 但应该可以解决不正确的Clipping", 0, 1)

    local function sendAimingMsg(state)
        if not cv_kd_enabled:GetBool() then return end
        net.Start("Savee_AdvRagKnockdown_OperationMsg", true)
        net.WriteUInt(1, BITCOUNT_OPERATIONINFO)
        net.WriteUInt(state ~= nil and tonumber(state) or 2, 2)
        net.SendToServer()
    end
    local function sendLowPoseMsg(state)
        if not cv_kd_enabled:GetBool() then return end
        net.Start("Savee_AdvRagKnockdown_OperationMsg", true)
        net.WriteUInt(2, BITCOUNT_OPERATIONINFO)
        net.WriteUInt(state ~= nil and tonumber(state) or 2, 2)
        net.SendToServer()
    end

    local oldAimingState

    local kdCMD = cvPrefix .. "doknockdown"
    local allowedKnockdownActions_AutoComplete = {}

    for i = 1, #allowedKnockdownActions do
        allowedKnockdownActions_AutoComplete[i] = kdCMD .. " " .. allowedKnockdownActions[i]
    end

    concommand.Add(kdCMD, function(_, _, _, req)
        if not cv_kd_enabled:GetBool() then return end
        local lp = LocalPlayer()
        local ctrl = getController(lp)

        net.Start("Savee_AdvRagKnockdown_OperationMsg", true)
        net.WriteUInt(0, BITCOUNT_OPERATIONINFO)
        if not IsValid(ctrl) then net.WriteString(req) end -- 带宽?
        net.SendToServer()

        --print(ctrl, clcv_ctrl_aim:GetInt() < 1)
        if ctrl or clcv_ctrl_aim:GetInt() < 1 then return end

        timer.Simple(isSP and 0 or lp:Ping() / 800, function() sendAimingMsg(1) oldAimingState = true end)
    
    end, function()
        return allowedKnockdownActions_AutoComplete
    end)

    concommand.Add(cvPrefix .. "toggleaimweapon", function()
        sendAimingMsg()
    end)
    concommand.Add("+advragknockdown_aimweapon", function()
        sendAimingMsg(true)
    end)
    concommand.Add("-advragknockdown_aimweapon", function()
        sendAimingMsg(false)
    end)
    concommand.Add(cvPrefix .. "toggleaimlowpose", function()
        sendLowPoseMsg()
    end)
    concommand.Add("+advragknockdown_aimlowpose", function()
        sendLowPoseMsg(true)
    end)
    concommand.Add("-advragknockdown_aimlowpose", function()
        sendLowPoseMsg(false)
    end)

    hook.Add("CreateClientsideRagdoll", "Savee_AdvRagKnockdown_RagSync", function(ply, deadRag)
        --print(deadRag)
        --ply:SetParent(nil)
        --ply:SetPos(ply:GetPos())
        --print(ply:GetParent())
        local ctrl = getController(ply)
        if not IsValid(ctrl) then return end
        --print(ply)
        --deadRag:SetPos(ply:GetPos())
        
        local rag = ctrl:GetRagdoll()
        deadRag:SetPos(rag:GetPos())

        for i = 0, deadRag:GetPhysicsObjectCount() - 1 do
            local pObj= deadRag:GetPhysicsObjectNum(i)
            local pos, ang = rag:GetBonePosition(deadRag:TranslatePhysBoneToBone(i))
            --print(deadRag:TranslatePhysBoneToBone(i), pos, rag)
            if not IsValid(pObj) or not pos then continue end
            pObj:SetPos(pos)
            pObj:SetAngles(ang)
            pObj:SetVelocityInstantaneous(rag:GetVelocity())
        end
        --print(deadRag:GetPhysicsObjectNum(1))
    end)

    hook.Add("CreateMove", "Savee_AdvRagKnockdown_StateNotify", function()
        local ply = LocalPlayer()
        local ctrl = getController(ply)
        handlingKnockdownedCmd = IsValid(ctrl)
    end)

    local handling
    hhook.Add("InputMouseApply", "Savee_AdvRagKnockdown_ViewControl", function(cmd, x, y, oldAng, ...)
        if handling then return end
        --print(cmd:GetMouseY(), y)
        local ctrl = getController(LocalPlayer())
        if not IsValid(ctrl) or (x == 0 and y == 0) then return end
        
        local rag = ctrl:GetRagdoll()
        local consc = ctrl:GetConsciousness()

        local deltaAng = Angle(y, x) * (isSP and 1 / 66 or tickInterval)

        local conscLerp = math.ease.OutQuint(consc / 100)

        --local oldAng = cmd:GetViewAngles(true)
        local oldRoll = oldAng.r

        handling = true
        hook.Run("InputMouseApply", cmd, x, y, oldAng * 1, ...)
        handling = false

        local newAng = cmd:GetViewAngles(true)
        if newAng ~= oldAng then 
            -- 看起来有人帮我们修改了这些东西, 挺好
            cmd:SetViewAngles(oldAng + (newAng - oldAng) * conscLerp, true)
            --print("?")
            return true 
        end

        if newAng.r == 0 then newAng.r = oldRoll end

        local refAng = oldAng * 1

        local eyeatt = rag:LookupAttachment("eyes")
        if cv_kd_ctrl_useheadang:GetBool() and eyeatt ~= 0 then
            refAng = rag:GetAttachment(eyeatt).Ang
        end

        -- 在Z-City里吸氰化物吸的
        oldAng:RotateAroundAxis(refAng:Right(), -deltaAng.p * conscLerp)
        oldAng:RotateAroundAxis(refAng:Up(), -deltaAng.y * conscLerp)

        --newAng:Normalize()
        cmd:SetViewAngles(oldAng, true)
        return true
    end)

    --[[lowpriohook.Add("InputMouseApply", "Savee_AdvRagKnockdown_ViewControl_Override", function(cmd, x, y)
        local ctrl = getController(LocalPlayer())
        if IsValid(ctrl)then return true end
    end)]]

    local last_stored_roll = 0
    lowpriohook.Add("StartCommand", "Savee_AdvRagKnockdown_RagOperation", function(ply, cmd)
        ---@type Entity
        local ctrl = getController(ply)
        if not IsValid(ctrl) then oldAimingState = false return end

        local consc = ctrl:GetConsciousness()

        local oldAng = cmd:GetViewAngles(true)
        local wep = ply:GetActiveWeapon()

        -- 原版武器兼容, 虽然你无论怎么压枪弹道都是往上飘的就是了
        if IsValid(wep) and not wep:IsScripted() and last_stored_roll ~= 0 and oldAng.r == 0 then
            oldAng.r = last_stored_roll
        end

        local conscLerp = math.ease.OutQuint(consc / 100)
        --local manualMul = not cmd:KeyDown(IN_FORWARD) and (cmd:KeyDown(IN_SPEED) and cvVars.cl_contrl_rollspdmul_sprint or cmd:KeyDown(IN_WALK) and cvVars.cl_contrl_rollspdmul_walk) or 1

        if ctrl:GetParent() ~= ctrl:GetRagdoll() then
            oldAng.r = math.Approach(oldAng.r, 0, 15)
        elseif cmd:KeyDown(IN_MOVELEFT) then
            oldAng = (oldAng - Angle(0, 0, 90) * conscLerp * FrameTime())
        elseif cmd:KeyDown(IN_MOVERIGHT) then
            oldAng = (oldAng + Angle(0, 0, 90) * conscLerp * FrameTime())
        end
        last_stored_roll = oldAng.r
        cmd:SetViewAngles(oldAng, true)
        --print(last_stored_roll)

        local aimingBind = clcv_ctrl_nodefkeybind:GetBool() and input.LookupBinding("+advragknockdown_aimweapon") or input.LookupBinding(cvPrefix .. "toggleaimweapon")

        local newAimingState = cmd:KeyDown(cvVars.cl_control_altaimkey and IN_WALK or IN_USE)
        
        -- 世界上最聪明的解决方案
        if clcv_ctrl_reversedaiming:GetBool() then newAimingState = not newAimingState end

        if not aimingBind and newAimingState ~= oldAimingState then
            --print(1)
            --print(cmd:KeyDown(IN_USE))
            sendAimingMsg(newAimingState and 1 or 0)
            oldAimingState = newAimingState
        end

        --print(cmd:GetMouseX())

        local wep = ply:GetActiveWeapon()
        if not ctrl.GetAimingWeapon then return end
        local aiming = ctrl:GetAimingWeapon()

        if not aiming and IsValid(wep) then
            if cmd:KeyDown(IN_RELOAD) then
                ctrl:AddKeyInput(IN_RELOAD)
                cmd:RemoveKey(IN_RELOAD)
            end
            
            local ht = wep:GetHoldType()
            if cmd:KeyDown(IN_ATTACK) then
                ctrl:AddKeyInput(IN_ATTACK)
                if (wep:Clip1() == 0 and blackListedHTs[ht]) then
                    cmd:RemoveKey(IN_ATTACK)
                end
            end
        elseif ctrl:GetLArmDelta() > 0.3 and cmd:KeyDown(IN_RELOAD) then
            cmd:RemoveKey(IN_RELOAD)
        end

    end)

    local function returnCheck(self)
        return not IsValid(self) or (not self.GetRagdoll or not IsValid(self:GetRagdoll()))
    end

    -- 类似Z-City那样的"平滑转换"

    local handling
    local calcview_last_stored = -1
    local calcview_last_pos = vector_origin
    local calcview_last_ang = angle_zero
    hhook.Add("CalcView", "Savee_AdvRagKnockdown_CTRLHook", function(ply, pos, ang, fov, znear, zfar, fucked)
        if fucked or handling then return end
        --print("???")
        local self = getController(ply)
        local ct = CurTime()

        if returnCheck(self) then 
            local calcview_transtime = cvVars.cl_getup_smoothtransitioninterval
            local lerp = (ct - calcview_last_stored) / calcview_transtime

            return calcview_last_stored + calcview_transtime >= ct and hook.Run("CalcView", ply, LerpVector(lerp, calcview_last_pos, pos), LerpAngle(lerp, calcview_last_ang, ang), fov, znear, zfar, true) or nil
        end
        local result = self:CalcView(ply, pos, ang, fov)
        if not result then return end
        
        handling = true
        local newresult = hook.Run("CalcView", ply, result.origin, result.angles, fov, znear, zfar, true)
        handling = false

        -- 应该能优化一下
        if newresult then
            local newAng = newresult.angles
            if newAng and not newresult.drawviewer then
                local resAng = result.angles
                local roll = resAng.r
                newAng.r = roll
                --print(newAng.r)
                local delta = newAng - resAng

                resAng:RotateAroundAxis(resAng:Forward(), delta.r)
                resAng:RotateAroundAxis(resAng:Right(), -delta.p)
                resAng:RotateAroundAxis(resAng:Up(), delta.y)

                newresult.angles = resAng
            end
            newresult.drawviewer = newresult.drawviewer or result.drawviewer
            result = table.Merge(result, newresult, true)
            --result.origin = newresult.origin
            --result.fov = newresult.fov
        end

        if not result then return end

        calcview_last_stored = ct
        calcview_last_pos = result.origin --pos
        calcview_last_ang = result.angles
        --pos, ang = result.origin, result.angles

        --[[calcview_last_stored = ct
        calcview_last_pos = result.origin --pos
        calcview_last_ang = result.angles --ang
        if istable(newResult) then
            newResult.drawviewer = result.drawviewer
            -- 原理未知的VManip粗支持
            newResult.origin = calcview_last_pos
            newResult.angles = calcview_last_ang
            result = newResult
        end]]

        --result.znear = math.min(result.znear, 1)
        --result.angles = angle_zero
        return result

    end)

    local function doWeaponCalcView(wep, vm, pos, ang)
        if wep.CalcViewModelView then 
            pos, ang = wep:CalcViewModelView(vm, pos, ang, pos, ang)
        elseif wep.GetViewModelPosition then 
            pos, ang = wep:GetViewModelPosition(pos, ang) 
        end
        return pos, ang
    end


    hhook.Add("CalcViewModelView", "Savee_AdvRagKnockdown_CTRLHook", function(wep, vm, oldPos, oldAng, pos, ang, ...)
        local self = getController(LocalPlayer():GetViewEntity())
        if returnCheck(self) then
            local ct = CurTime()
            
            local calcview_transtime = cvVars.cl_getup_smoothtransitioninterval
            local lerp = (ct - calcview_last_stored) / calcview_transtime

            if calcview_last_stored + calcview_transtime < ct then return end
            pos = LerpVector(lerp, calcview_last_pos, pos)

            if IsValid(wep) then
                pos, ang = doWeaponCalcView(wep, vm, pos, ang)
            end
            
            return pos, ang
        end
        return self:CalcViewModelView(wep, vm, oldPos, oldAng, pos, ang, ...)
    
    end)

    hhook.Add("PrePlayerDraw", "Savee_AdvRagKnockdown_AntiTPIK", function(ply)
        if not clcv_luacode_nopredrawplayer:GetBool() then return end
        local ctrl = getController(ply)
        if IsValid(ctrl) and not ctrl:GetAimingWeapon() then
            ply:SetupBones()
            return false 
        end
    end)

    hook.Add("PreDrawPlayerHands", "Savee_AdvRagKnockdown_CTRLHook", function(...)
        local self = getController(LocalPlayer():GetViewEntity())
        if returnCheck(self) then return end
        return self:PreDrawPlayerHands(...)
    end)

    -- EF_BONEMERGE特有的双绘制
    -- 添加了对Calyx的支持, 这样你就能看到躺在地上的Calyx(画皮(确信))身上的烂肉了
    SAVEE_ADVRAGKNOCKDOWN_DRAWINGOPAQUE = false
    hook.Add("PreDrawOpaqueRenderables", "Savee_AdvRagKnockdown_FuckEF_BONEMERGE", function()
        SAVEE_ADVRAGKNOCKDOWN_DRAWINGOPAQUE = true
    end)
    hook.Add("PreDrawTranslucentRenderables", "Savee_AdvRagKnockdown_FuckEF_BONEMERGE", function()
        SAVEE_ADVRAGKNOCKDOWN_DRAWINGOPAQUE = false
    end)
    hook.Add("PostDrawTranslucentRenderables", "Savee_AdvRagKnockdown_FuckEF_BONEMERGE", function()
        SAVEE_ADVRAGKNOCKDOWN_DRAWINGOPAQUE = true
    end)

    -- 给"健康系统"的显示, 毕竟这玩意不是ZCity所以东西都往简单了来(其实和原版没太大关系, 除了体力这个东西)
    local stamina, consc = 100, 100

    hook.Add("RenderScreenspaceEffects", "Savee_AdvRagKnockdown_CTRLHook", function(...)
        local self = getController(LocalPlayer():GetViewEntity())
        local isvalid = not returnCheck(self)
        --print(isvalid, getController(LocalPlayer():GetViewEntity()))
        stamina = Lerp(0.1, stamina, isvalid and self:GetStamina() or 100)
        consc = Lerp(0.1, consc, isvalid and self:GetConsciousness() or 100)

        local staminaLerp = math.ease.InOutQuad(stamina / 100)
        local conscLerp = math.ease.OutQuint(consc / 100)

        local sharpen = 0
        local toyTown = 0

        local tab = {
            ["$pp_colour_addr"] = 0,
            ["$pp_colour_addg"] = 0,
            ["$pp_colour_addb"] = 0,
            ["$pp_colour_brightness"] = 0,
            ["$pp_colour_contrast"] = 1,
            ["$pp_colour_colour"] = 1,
            ["$pp_colour_mulr"] = 0,
            ["$pp_colour_mulg"] = 0,
            ["$pp_colour_mulb"] = 0
        }

        --print(staminaLerp)


        tab["$pp_colour_brightness"] = tab["$pp_colour_brightness"] + Lerp(staminaLerp, -0.2, 0)
        tab["$pp_colour_contrast"] = tab["$pp_colour_contrast"] + Lerp(staminaLerp, -0.3, 0)
        tab["$pp_colour_colour"] = tab["$pp_colour_colour"] + Lerp(staminaLerp, -0.2, 0)

        tab["$pp_colour_brightness"] = tab["$pp_colour_brightness"] + Lerp(conscLerp, -0.8, 0)
        tab["$pp_colour_contrast"] = tab["$pp_colour_contrast"] + Lerp(conscLerp, -0.5, 0)
        tab["$pp_colour_colour"] = tab["$pp_colour_colour"] + Lerp(conscLerp, -0.5, 0)

        sharpen = sharpen + Lerp((staminaLerp - 0.2) / 0.8, 1, 0)
        toyTown = toyTown + Lerp((staminaLerp - 0.2) / 0.8, 2, 0)

        DrawColorModify(tab)

        if sharpen > 0.05 then
            DrawSharpen(sharpen, sharpen * 2.5)
        end
        if toyTown > 0.05 then
            DrawToyTown(toyTown, ScrH() / 8 * toyTown)
        end
    
    end)

    -- 滚木枪有什么看的必要吗(恼)
    hook.Add("HUDWeaponPickedUp", "Savee_AdvRagKnockdown_SuppressNotice", function(wep)
        if wep:GetClass() == "arkd_nullweapon" then return true end
    end)

    --[[funchooks.Add("Entity.SetBoneMatrix", "Savee_AdvRagKnockdown_TPIKSupport", function(ply, i, mtx, ...)
        if ply:IsRagdoll() then return __undetoured(ply, i, mtx, ...) end
        local ctrl = getController(ply)
        --print(ply)
        if IsValid(ctrl) then
            local rag = ctrl:GetRagdoll()
            rag:SetBoneMatrix(i, mtx)
        end

        return __undetoured(ply, i, mtx, ...)
    end)
    funchooks.Add("Entity.SetBonePosition", "Savee_AdvRagKnockdown_TPIKSupport", function(ply, i, pos, ang, ...)
        if ply:IsRagdoll() then return __undetoured(ply, i, pos, ang, ...) end
        local ctrl = getController(ply)
        if IsValid(ctrl) then
            ctrl:GetRagdoll():SetBonePosition(i, pos, ang)
        end

        return __undetoured(ply, i, pos, ang, ...)
    end)]]

    funchooks.Add("Entity.SetModel", "Savee_AdvRagKnockdown_Sync", function(ent, mdl, raw, ...)
    
        local ctrl = getController(ent)
        if not raw and IsValid(ctrl) and ent:IsRagdoll() then return end

        return __undetoured(ent, mdl, raw, ...)
    
    end)

    local opaques = {
        [RENDERGROUP_OPAQUE] = true,
        [RENDERGROUP_OPAQUE_BRUSH] = true,
        [RENDERGROUP_OPAQUE_HUGE] = true,
        [RENDERGROUP_BOTH] = true,
    }

    funchooks.Add("Entity.DrawModel", "Savee_AdvRagKnockdown_SuspendInsufficientDraw", function(ent, fl, ...)
        if ent:IsRagdoll() then return __undetoured(ent, fl, ...) end
    
        --do return __undetoured(ent, fl, ...) end
    
        local own = ent
        
        if ent:IsWeapon() then
            own = ent:GetOwner()
        end
        
        local ctrl = getController(own)
        if not IsValid(own) or not IsValid(ctrl) then return __undetoured(ent, fl, ...) end
        if ent:GetNoDraw() then return __undetoured(ent, fl, ...) end
        
        local rag = ctrl:GetRagdoll()

        local renderGroup = ent:GetRenderGroup()
        if opaques[renderGroup] and not SAVEE_ADVRAGKNOCKDOWN_DRAWINGOPAQUE then return end
        if not opaques[renderGroup] and renderGroup ~= RENDERGROUP_BOTH and SAVEE_ADVRAGKNOCKDOWN_DRAWINGOPAQUE then return end
        
        -- 我猜需要有人验证一下
        if own:IsPlayer() then return __undetoured(ent, fl, ...) end

        --render.SetLightingOrigin(Entity(1):GetEyeTrace().HitPos)
        --rag:SetPos(rag:GetBonePosition(0))

        -- 一种模拟布娃娃光照的方法, 应该可以修复一些Bug, 代价嘛...
        -- 我猜这个也花不了多少性能:/
        local oldPos = rag:GetPos()
        local pos = oldPos + rag:OBBCenter() - Vector(0, 0, 16) -- 目前来看这么做可以模拟布娃娃的光照
    
        rag:SetPos(pos)
        --own:SetPos(pos, true)

        render.SetLightingOrigin(pos)

        --own:SetupBones()
        --rag:SetRenderMode(RENDERMODE_TRANSTEXTURE)
        --own:SetRenderMode(RENDERMODE_TRANSTEXTURE)
        local result = {__undetoured(ent, fl, ...)}
        rag:SetPos(oldPos)
        --render.SetBlend(1)

        return unpack(result)
    end)

    -- 兼容

    --[[hook.Add("ARC9_Hook_BlockTPIK", "Savee_AdvRagKnockdown_BlockTPIK", function(wep)
        local own = wep:GetOwner()
        local ent = own:GetNW2Entity("Savee_AdvRagKnockdown_Controller")
        --print(ent)
        if not IsValid(ent) then return end
        if not ent:GetAimingWeapon() or ent:GetLArmDelta() > 0.15 then return true end
    end)]]

    local function blockFunc(wep)
        local own = wep:IsWeapon() and wep:GetOwner() or wep
        local ent = own:GetNW2Entity("Savee_AdvRagKnockdown_Controller")
        --print(ent)
        if not IsValid(ent) then return end
        if not ent:GetAimingWeapon() or ent:GetLArmDelta() > 0.15 then return true end
    end

    timer.Simple(tickInterval, function()
        local hooks = hook.GetTable()
        for name, _ in pairs(hooks) do
            if not string.find(string.lower(name), "ik") then continue end
            hook.Add(name, "Savee_AdvRagKnockdown_BlockTPIK", blockFunc)
        end
    end)

    hook.Add("PreDrawBody", "Savee_AdvRagKnockdown_BlockBody", function()
        if IsValid(getController(LocalPlayer())) then return false end
    end)

end

Savee_AdvRagKnockdown_GetController = getController
Savee_AdvRagKnockdown_IsEntSupported = entTypeCheck
Savee_AdvRagKnockdown_GetLocalizedVelocity = getLocalizedVelocity

-- 傻逼
if debugging:GetBool() and isSP then
    Entity(1):ConCommand("lua_refresh_file autorun/zsavee_advragknockdown_lowpriorityhooks.lua")
end

--[[hook.Add("base_player_teleported", "SAveeTest", function()
    print(111)
end)]]

--[[local f = file.Open("models/savee/ocs/savee39672/nellie.phy", "r", "GAME")
f:Write("FUCKYOU")
f:Close()]]

--[[ 

hook列表
    Annotation似乎没用(其实是不会用)
    所以我把东西在这里列出来 希望能起到一定帮助

    **Savee_AdvRagKnockdown_ShouldKnockdown**
    介绍:
        判断是否要击倒一个实体
        建议在这里获取控制台指令再做计算(或者你在这里修改damageInfo欺骗默认算法)
    传入: 
        ent, 实体, 要被击倒的实体
        damageInfo, CTakeDamageInfo, 伤害信息
        damageTaken, bool, 是否承受伤害
    传出:
        bool, 是否击倒实体, 返还nil**会交给下个钩子处理, 或是让默认算法处理**

    **Savee_AdvRagKnockdown_ShouldGetUp**
    介绍:
        判断一个实体是否应该进入起身状态, 如果意识和体力低于45**仍然不可起身**
    传入: 
        ent, 实体, 要被击倒的实体
        ctrl, 实体, 控制器实体
        groundTr, TraceResult, 地面射线检测(是否着地)
    传出:
        bool, 是否应该起身, 返还nil**会交给下个钩子处理, 或是让默认算法处理**

    **Savee_AdvRagKnockdown_OnGetUp**
    介绍:
        在实体起身时调用
    传入: 
        ent, 实体, 起来的实体
        ctrl, 实体, 控制器实体
        animTbl, table, 选定的动画
    传出:
        bool, 是否应该起身, 返还nil**会交给下个钩子处理, 或是让默认算法处理**

    **Savee_AdvRagKnockdown_OnBrainDamage**
    介绍:
        修改实体受到的体力/意识伤害
        需要注意的是此时的伤害已经**经由控制台乘数修改**
    传入: 
        ent, 实体, 受伤实体
        ctrl, 实体, 控制器实体
        stDmg, float, 当前体力伤害
        csDmg, float, 当前意识伤害
        damageInfo, CTakeDamageInfo, 伤害信息
        force, float?, 伤害力度(可能为空!)
    传出:
        float?, 新的体力伤害, 如果为空则使用默认值
        float?, 新的意识伤害, 如果为空则使用默认值
    **Savee_AdvRagKnockdown_GetUpAnimationInit**
    介绍:
        在这里添加你的自定义动画
        你可以在这里添加非数字key
    传入: 
        animtbl, table, 动画表
    示例:
    
        animtbl.test = {
            Model = "models/Combine_Super_Soldier.mdl",
            Sequence = "cover_crouch", -- 可以是数字

            AngDelta = Angle(0, 0, 0), -- 相对角度偏移

            -- PhysControl Parameter
            -- {startCycle, EndCycle}
            Recover = {0.1, 0.9},
            Recover_Duck = {0.4, 0.5},
            -- pitchmin, pitchmax, 翻转
            Pitch = {-90, 90, true},
            -- 在站着的位置(盆骨距离地面45hu)的Cycle
            GetUp_Stand = 0.7,
            -- 在蹲着的位置(盆骨距离地面25hu)的Cycle
            GetUp_Duck = 0.3,
        },

]]




