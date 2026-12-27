-- Done:  这个东西本身成为了综控 --写一个布娃娃综控Addon 然后把它塞进去
-- 也许这个就是综控了?
-- 很显然这会和Ragknockdown冲突, 但是目前先做进阶起身(是的 你不能在Ragknockdown里创飞一个正在起来的人, 这不好)
-- Done: NPC兼容

-- 显然的 Z-City的系统很Newbility
-- 但是我们仍然需要自己做一个, 除了复用键位以外应该不会有问题
-- 大概吧
-- 所以我看了他们的代码 然后没看懂(根本就没好好看所以约等于没看(看了第二次然后发现看的东西早就做完了, 没做的东西也不需要加进来))
-- 好了看了第三次终于看懂了(抓握物品), 这意味着我走反作用力的路线被彻底锁死了(这也意味着骷髅头不会把你砸死)
-- 大多数功能都是我进游戏实验出来的
-- 
-- lua_run print(Entity(1):GetViewModel():GetModel())
-- lua_run local ent = Entity(1):GetEyeTrace().Entity ent:RemoveInternalConstraint(1)
-- 
-- ToDo: 清清不用的值
-- 
-- Done: 加个装死检测, 用你从其它代码学到的"Cache"
---警告! 这并不意味着你可以躲在电视后面听The Great Punishment然后拿霰弹枪射击**某个很大的猫科生物**
-- Done: 引入类似Z-City的健康系统, (意识(能否控制武器/控制力), 体力(最大控制力), 我猜这两个够用了(坐等其他人搬运Z-City健康系统.jpg))
-- Done: 让Miku可以舒适的射击(G🐀神秘更新让JiggleBones强制替代了PhysBone 26/8/2 不知道怎么又改回去了 26/8/19 疑似插件导致🐹🐹🐹)
-- ToDo?: 加个切换伸手的可选项(CL/SV) --Bro这对吗
-- ToDo: CLASSIC KNOCKDOWN
-- ToDo: 通用性关键部位(Hand, Spine)Setup + 检测
AddCSLuaFile()
local getController = Savee_AdvRagKnockdown_GetController
local entTypeCheck = Savee_AdvRagKnockdown_IsEntSupported

-- btw 我试过VBox了, 大概是因为用了PhysicsSimulate导致几乎完全兼容VBox
local VBoxInstalled = ConVarExists("vbox_contact_damping") or file.Size("bin/win64/vphysics.dll", "BASE_PATH") > 1800000

local cvPrefix = "savee_advragknockdown_"
local isSP = game.SinglePlayer()
local hookTable = hook.GetTable()

local vector_origin, vector_up = Vector(), vector_up
local angle_zero = Angle()

local _
local tickInterval = engine.TickInterval()

-- 可修复HitGroup难题(猎头蟹摘除爱好者: 点击输入文本)并在很大程度上(80%情况下)恢复命中血迹
-- Edit: 仍然不能让你摘除猎头蟹, 但是你可以伤害猎头蟹了
-- Editx2:可能会有潜在的性能消耗 因为要不停强奸NPC的CollisionBound以匹配真实Bounds(出于某些检测, 是的)
-- Same as debris, but hits triggers. Useful for an item that can be shot, but doesn't collide.
-- - Gmod Wiki
local CUSTOM_OWNER_COLLISIONGROUP = COLLISION_GROUP_DEBRIS_TRIGGER --COLLISION_GROUP_IN_VEHICLE

local noArmVal = 55

--[[local blacklistedVM = {
    ["models/weapons/c_irifle.mdl"] = true,
    ["models/weapons/c_smg1.mdl"] = true,
    ["models/weapons/c_crowbar.mdl"] = true,
    ["models/weapons/c_357.mdl"] = true,
    ["models/weapons/c_pistol.mdl"] = true,
    ["models/weapons/c_scifiv.mdl"] = true,
    ["models/weapons/cstrike/c_mach_m249para.mdl"] = true,
}]]

-- 你知道吗: 引用local值可以加快你的运行速度
local util = util
local math = math
local GetConVar = GetConVar
local IsValid = IsValid
local rawget = rawget
local rawset = rawset
local Vector, Angle = Vector, Angle
local Lerp, LerpVector, LerpAngle = Lerp, LerpVector, LerpAngle
local WorldToLocal, LocalToWorld = WorldToLocal, LocalToWorld

local blackListedSCHED
if SERVER then -- 傻逼代码
    blackListedSCHED = {
        [SCHED_HIDE_AND_RELOAD] = true,
        [SCHED_RELOAD] = true,
    }
end

-- 奈莉特供
local boneWhiteList = {
    ["ValveBiped.Bip01_Pelvis"] = true,
    ["ValveBiped.Bip01_L_Thigh"] = true,
    ["ValveBiped.Bip01_L_Calf"] = true,
    ["ValveBiped.Bip01_L_Foot"] = true,
    ["ValveBiped.Bip01_Spine1"] = true,
    ["ValveBiped.Bip01_Spine2"] = true,
    ["ValveBiped.Bip01_R_Clavicle"] = true,
    ["ValveBiped.Bip01_R_UpperArm"] = true,
    ["ValveBiped.Bip01_R_Forearm"] = true,
    ["ValveBiped.Bip01_R_Thigh"] = true,
    ["ValveBiped.Bip01_R_Calf"] = true,
    ["ValveBiped.Bip01_R_Foot"] = true,
    ["ValveBiped.Bip01_Head1"] = true,
    ["ValveBiped.Bip01_L_Clavicle"] = true,
    ["ValveBiped.Bip01_L_UpperArm"] = true,
    ["ValveBiped.Bip01_L_Forearm"] = true,
    ["ValveBiped.Bip01_L_Hand"] = true,
    ["ValveBiped.Bip01_R_Hand"] = true,

}
-- 在经历了如此之长的痛苦之后, 我决定: 强制设置每个模型的MASS, 我可去你妈的吧
-- 不在这个表里的pObj质量统统减少, I DONT CARE
-- Breen.mdl
local boneMassList = {
    ["ValveBiped.Bip01_Pelvis"] = 13,
    ["ValveBiped.Bip01_L_Thigh"] = 10,
    ["ValveBiped.Bip01_L_Calf"] = 5,
    ["ValveBiped.Bip01_L_Foot"] = 2.4,
    ["ValveBiped.Bip01_Spine1"] = 24,
    ["ValveBiped.Bip01_Spine2"] = 32,
    --["ValveBiped.Bip01_R_UpperArm"] = 3.5,
    --["ValveBiped.Bip01_R_Forearm"] = 1.75,
    --["ValveBiped.Bip01_R_UpperArm"] = 17.5,
    --["ValveBiped.Bip01_R_Forearm"] = 13.5,
    ["ValveBiped.Bip01_R_UpperArm"] = 9,
    ["ValveBiped.Bip01_R_Forearm"] = 5,
    ["ValveBiped.Bip01_R_Thigh"] = 10,
    ["ValveBiped.Bip01_R_Calf"] = 5,
    ["ValveBiped.Bip01_R_Foot"] = 2.4,
    ["ValveBiped.Bip01_Head1"] = 5,
    ["ValveBiped.Bip01_L_UpperArm"] = 9,
    ["ValveBiped.Bip01_L_Forearm"] = 5,
    --["ValveBiped.Bip01_L_Hand"] = 1.5,
    --["ValveBiped.Bip01_R_Hand"] = 1.5,
    ["ValveBiped.Bip01_L_Hand"] = 2,
    ["ValveBiped.Bip01_R_Hand"] = 2,

}

local armBones = {
    ["ValveBiped.Bip01_L_UpperArm"] = {
        forceMul = 1,
        deltaAng = Angle()
    },
    ["ValveBiped.Bip01_L_Forearm"] = {
        forceMul = 1.5,
        deltaAng = Angle()
    },
    ["ValveBiped.Bip01_R_UpperArm"] = {
        forceMul = 1,
        deltaAng = Angle()
    },
    ["ValveBiped.Bip01_R_Forearm"] = {
        forceMul = 1,
        deltaAng = Angle(0, 0, 0)
    },
}
-- 我承认我的英语是一坨屎
local originalAnimBones = {
    ["ValveBiped.Bip01_Spine2"] = {
        forceMul = 1,
        deltaAng = Angle(0, 0, 0)
    },
    --["ValveBiped.Bip01_Head1"] = 1,
    --["ValveBiped.Bip01_L_Clavicle"] = 1,
    --["ValveBiped.Bip01_R_Clavicle"] = 1,
    ["ValveBiped.Bip01_L_UpperArm"] = {
        forceMul = 7,
        deltaAng = Angle(),
        Arm = true
    },
    ["ValveBiped.Bip01_L_Forearm"] = {
        forceMul = 7,
        deltaAng = Angle(),
        Arm = true
    },
    ["ValveBiped.Bip01_R_UpperArm"] = {
        forceMul = 7,
        deltaAng = Angle(),
        Arm = true
    },
    ["ValveBiped.Bip01_R_Forearm"] = {
        forceMul = 7,
        deltaAng = Angle(0, 0, 0),
        Arm = true
    },
    ["ValveBiped.Bip01_L_Hand"] = {
        forceMul = 7,
        dampForceMul = 5,
        deltaAng = Angle(),
        Arm = true
    },
    ["ValveBiped.Bip01_R_Hand"] = {
        forceMul = 7,
        dampForceMul = 5,
        deltaAng = Angle(0, 0, 0),
        Arm = true
    },
}

local lArmDeltaBones = {
    ["ValveBiped.Bip01_L_UpperArm"] = true,
    ["ValveBiped.Bip01_L_Forearm"] = true,
    ["ValveBiped.Bip01_L_Hand"] = true,
}
local rArmDeltaBones = {
    ["ValveBiped.Bip01_R_UpperArm"] = true,
    ["ValveBiped.Bip01_R_Forearm"] = true,
    ["ValveBiped.Bip01_R_Hand"] = true,
}

--[[local twoHandsDelta = {
    --["ValveBiped.Bip01_R_Hand"] = Angle(0, -15),
    ["ValveBiped.Bip01_R_Forearm"] = Angle(0, 35, 0),
    --["ValveBiped.Bip01_L_UpperArm"] = Angle(10, 0, 10),
    --["ValveBiped.Bip01_L_Forearm"] = Angle(0, 0, 0),
}


local upperBodyBones = {
    ["ValveBiped.Bip01_Spine2"] = 0.8,
}]]

local holdTypeActs = {
    ["pistol"] = ACT_HL2MP_IDLE_CROUCH_PISTOL,
    ["revolver"] = ACT_HL2MP_IDLE_REVOLVER,
    ["duel"] = ACT_HL2MP_IDLE_DUEL,
    ["smg"] = ACT_HL2MP_IDLE_CROUCH_SMG1,
    ["ar2"] = ACT_HL2MP_IDLE_CROUCH_SHOTGUN,
    ["shotgun"] = ACT_HL2MP_IDLE_CROUCH_SHOTGUN,
    ["rpg"] = ACT_HL2MP_IDLE_RPG,
    ["physgun"] = ACT_HL2MP_IDLE_CROUCH_PHYSGUN,
    ["crossbow"] = ACT_HL2MP_IDLE_CROUCH_SHOTGUN,
    ["camera"] = ACT_HL2MP_IDLE_CAMERA,
    ["slam"] = ACT_HL2MP_IDLE_CROUCH_SLAM,
    ["normal"] = ACT_HL2MP_IDLE,
    ["grenade"] = ACT_HL2MP_IDLE_GRENADE,
    ["melee"] = ACT_HL2MP_IDLE_MELEE,
    ["melee2"] = ACT_HL2MP_IDLE_MELEE2,
    ["knife"] = ACT_HL2MP_IDLE_KNIFE,
    ["fist"] = ACT_HL2MP_IDLE_FIST,
    ["passive"] = ACT_HL2MP_IDLE_PASSIVE,
    ["magic"] = ACT_HL2MP_IDLE_MAGIC,
}

local twoArmAimDelta = Vector(3, 5, -10)
local oneArmAimDelta = Vector(10, 5, -7)

local aimPosDelta = {
    ["pistol"] = oneArmAimDelta,
    ["revolver"] = oneArmAimDelta,
    ["duel"] = Vector(15, 10, -10),
    ["smg"] = twoArmAimDelta,
    ["ar2"] = twoArmAimDelta,
    ["shotgun"] = twoArmAimDelta,
    ["rpg"] = twoArmAimDelta,
    ["physgun"] = twoArmAimDelta,
    ["crossbow"] = twoArmAimDelta,
    ["camera"] = twoArmAimDelta,
    ["slam"] = oneArmAimDelta,
    ["normal"] = Vector(),
    ["grenade"] = oneArmAimDelta,
    ["melee"] = oneArmAimDelta,
    ["melee2"] = oneArmAimDelta,
    ["knife"] = oneArmAimDelta,
    ["fist"] = oneArmAimDelta,
    ["passive"] = twoArmAimDelta,
    ["magic"] = oneArmAimDelta,
}

-- 如果 这个武器的 ~= 热兵器(手雷一边凉快去) 那么
--     武器.不用自定义位置 = 真
-- 结束
local doOriginalHTs = {
    ["knife"] = true,
    ["melee"] = true,
    ["melee2"] = true,
    ["fist"] = true,
    ["magic"] = true,
    ["grenade"] = true,
    ["camera"] = true,
    ["slam"] = true,
    ["normal"] = true,
}
local twoHandsHTs = {
    ["smg"] = true,
    ["ar2"] = true,
    ["shotgun"] = true,
    ["rpg"] = true,
    ["physgun"] = true,
    ["crossbow"] = true,
}
local noAimHTs = {
    --[""] = true,
    ["normal"] = true,
    ["fist"] = true,
}
local meleeHTs = {
    ["melee"] = true,
    ["melee2"] = true,
    ["fist"] = true,
    ["knife"] = true,
}

local deltaedHT = {
    ["ar2"] = true,
    ["smg1"] = true,
    ["rpg"] = true,
    ["crossbow"] = true,
    ["shotgun"] = true,
}

local actIndex = {
	["pistol"]		= ACT_HL2MP_IDLE_PISTOL,
	["smg"]			= ACT_HL2MP_IDLE_SMG1,
	["grenade"]		= ACT_HL2MP_IDLE_GRENADE,
	["ar2"]			= ACT_HL2MP_IDLE_AR2,
	["shotgun"]		= ACT_HL2MP_IDLE_SHOTGUN,
	["rpg"]			= ACT_HL2MP_IDLE_RPG,
	["physgun"]		= ACT_HL2MP_IDLE_PHYSGUN,
	["crossbow"]	= ACT_HL2MP_IDLE_CROSSBOW,
	["melee"]		= ACT_HL2MP_IDLE_MELEE,
	["slam"]		= ACT_HL2MP_IDLE_SLAM,
	["normal"]		= ACT_HL2MP_IDLE,
	["fist"]		= ACT_HL2MP_IDLE_FIST,
	["melee2"]		= ACT_HL2MP_IDLE_MELEE2,
	["passive"]		= ACT_HL2MP_IDLE_PASSIVE,
	["knife"]		= ACT_HL2MP_IDLE_KNIFE,
	["duel"]		= ACT_HL2MP_IDLE_DUEL,
	["camera"]		= ACT_HL2MP_IDLE_CAMERA,
	["magic"]		= ACT_HL2MP_IDLE_MAGIC,
	["revolver"]	= ACT_HL2MP_IDLE_REVOLVER
}

local hitgroup_limbs = {0.2, 0.1}
local hitgroupDmg_limbs = 0.5

local hitGroupPhysicsDmgMuls = {
    [HITGROUP_GENERIC] = 1,
    [HITGROUP_HEAD] = 1.25,
    [HITGROUP_CHEST] = 1,
    [HITGROUP_STOMACH] = 0.8,
    [HITGROUP_GEAR] = 0,
    [HITGROUP_LEFTARM] = hitgroupDmg_limbs,
    [HITGROUP_RIGHTARM] = hitgroupDmg_limbs,
    [HITGROUP_LEFTLEG] = hitgroupDmg_limbs,
    [HITGROUP_RIGHTLEG] = hitgroupDmg_limbs,
}

local hitGroupMuls = {
    [HITGROUP_GENERIC] = {0.5, 1},
    [HITGROUP_HEAD] = {0.5, 2},
    [HITGROUP_CHEST] = {0.6, 0.5},
    [HITGROUP_STOMACH] = {0.8, 0.3},
    [HITGROUP_GEAR] = {0, 0},
    [HITGROUP_LEFTARM] = hitgroup_limbs,
    [HITGROUP_RIGHTARM] = hitgroup_limbs,
    [HITGROUP_LEFTLEG] = hitgroup_limbs,
    [HITGROUP_RIGHTLEG] = hitgroup_limbs,
}

local dmgTypeMuls = {
    [DMG_CRUSH] = {2, 5},
    [DMG_CLUB] = {1.5, 2.5},
    [DMG_SLASH] = {1.5, 0.8},
    [DMG_BLAST] = {0.3, 2},
}

-- 注释参见C手转换器
local function calcBaseScale(ent)

    local bone1, bone2, bone3 = ent:LookupBone("ValveBiped.Bip01_R_UpperArm"), ent:LookupBone("ValveBiped.Bip01_R_Forearm"), ent:LookupBone("ValveBiped.Bip01_R_Hand")
    if not bone1 or not bone2 or not bone3 then return 1 end
    local bp2 = ent:GetBonePosition(bone2)
    
    local dist1 = ent:GetBonePosition(bone1):Distance(bp2)
    local dist2 = bp2:Distance(ent:GetBonePosition(bone3))

    local baseScale = Lerp(0.5, 11.69 / dist1, 11.48 / dist2)

    return baseScale

end

-- 我去 失落科技!!!
---@param a Entity
---@param b Entity
local function cloneAtoB(b, a, fucked)
    if not fucked then
	    a:SetPos(b:GetPos())
	    a:SetAngles(b:GetAngles())
	    a:SetModel(b:GetModel())
    end
    a:SetModelScale(b:GetModelScale())
	a:SetMaterial(b:GetMaterial())
	a:SetSkin(b:GetSkin())
    a:SetColor(b:GetColor())

    a:SetRenderMode(b:GetRenderMode())
    a:SetRenderFX(b:GetRenderFX())
	--a:SetSubMaterial(number index=nil, string material=nil)
	for i = 0, #b:GetBodyGroups() - 1 do --测试得出的是能设置的比总数少1
		a:SetBodygroup(i, b:GetBodygroup(i))
	end
	for i = 0, #b:GetMaterials() - 1 do
		a:SetSubMaterial(i, b:GetSubMaterial(i))
	end
    if b:HasBoneManipulations() then
	    for i = 0, b:GetBoneCount() - 1 do
	    	a:ManipulateBonePosition(i, b:GetManipulateBonePosition(i))
	    	a:ManipulateBoneAngles(i, b:GetManipulateBoneAngles(i))
	    	a:ManipulateBoneScale(i, b:GetManipulateBoneScale(i))
	    	a:ManipulateBoneJiggle(i, b:GetManipulateBoneJiggle(i))
	    end
    end
	
end

local function applyKnockdownState(ent, ctrl)
    if not IsValid(ent) then return end
    ent.Savee_AdvRagKnockdown_Knockdowned = true
    duplicator.StoreEntityModifier(ent, "Savee_Advragknockdown_DupeMod", {
        ctrl:EntIndex()
    })
end
local function removeKnockdownState(ent)
    if not IsValid(ent) then return end
    ent.Savee_AdvRagKnockdown_Knockdowned = nil
    duplicator.StoreEntityModifier(ent, "Savee_Advragknockdown_DupeMod", {})
end

-- 傻逼代码
-- 你知道吗: 我的数学只有90多分
-- 理论上有一个公式可以解决它, 但我猜这么做会有更好的性能... 大概
-- 当然 - 我希望偏差最小(但这貌似加大了开销wtf)
local stuckSequence = {
    -10,
    10,
    -9,
    9,
    -8,
    8,
    -7,
    7,
    -6,
    6,
    -5,
    5,
    -4,
    4,
    -3,
    3,
    -2,
    2,
    -1,
    1,
}

local function handleStuck(ent, pos, mins, maxs)
    for z = 1, 21 do
        z = stuckSequence[z] or 0
        for y = 1, 20 do
            y = stuckSequence[y]
            for x = 1, 20 do
                x = stuckSequence[x]
                local newPos = pos + Vector(x, y, z)

                local tr = util.TraceHull({
                    start = newPos,
                    endpos = newPos,
                    mins = mins,
                    maxs = maxs,
                    filter = ent
                })

                if not tr.Hit then 
                    debugoverlay.Box(newPos, mins, maxs, 3, Color(0, 255, 0, 155))
                    return newPos 
                end
            end
        end
    end

    return false
end

local function runThatHook(name, ...)
    local stuffs = {hook.Run(name, ...)}

    return #stuffs > 0, unpack(stuffs)
end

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
local function boneHasParent(rag, i, pI)
    if i == pI then return true end
    local tries = 0
    while i ~= -1 and tries <= 256 do
        tries = tries + 1
        i = rag:GetBoneParent(i or 0)
        if i == pI then return true end
    end
    return false
end

-- 在学校想出来的神秘IK系统
-- 基于三角函数/余弦定理(极向还没想好但是2骨足够了)
-- 这个故事告诉我们高中知识还是有用的
local bound = Vector(2, 2, 2)
local function calcBasicArmIK(armPos, handPos, pole, rotateAng, wtl, filter)
    -- 理论上是个位置
    pole = pole or 0
    rotateAng = rotateAng or Angle(0, 0, 0)

    if filter then
        handPos = util.TraceHull({
            start = armPos,
            endpos = handPos,
            filter = filter,
            mins = -bound,
            maxs = bound,
        }).HitPos
    end
    -- 事实上我的数学是一坨史, 但是这些玩意书上都有.jpg
    local c = handPos:DistToSqr(armPos)
    local a, b = 11.69, 11.48 
    --print(a, b, c)
    --print((c ^ 2 + a ^ 2 - b ^ 2) / (2 * c * a))
    local cos1, cos2 = (c + a ^ 2 - b ^ 2) / (2 * (c ^ 0.5) * a), (a ^ 2 + b ^ 2 - c) / (2 * a * b)
    --print(cos1, cos2)
    -- 手动钳制(有笨比把范围搞成0-1了)
    cos1 = math.Clamp(cos1, -1, 1)
    cos2 = math.Clamp(cos2, -1, 1)
    local degUpperArm = math.deg(math.acos(cos1))
    local degForeArm = math.deg(math.acos(cos2))
    --print(degUpperArm, degForeArm)
    local baseAng = (handPos - armPos):Angle()
    baseAng:RotateAroundAxis(baseAng:Forward(), pole)
    baseAng:Normalize()

    --print(baseAng)
    
    --baseAng:RotateAroundAxis(baseAng:Right(), 0)
    local _, angUpperArm = LocalToWorld(vector_origin, rotateAng, vector_origin, baseAng)
    angUpperArm:RotateAroundAxis(baseAng:Right(), -degUpperArm)
    --angUpperArm:RotateAroundAxis(angUpperArm:Up(), rotateAng.y)
    --angUpperArm:RotateAroundAxis(angUpperArm:Forward(), rotateAng.r)
    
    -- 这里不能画图, 总而言之Forearm的角度可以是相对于(出于你作为人的"优越性", 应该是"只能是相对于")前臂(上一骨骼)的, 毕竟这是二维的
    local _, angForeArm = LocalToWorld(vector_origin, Angle(0, -180 + degForeArm), vector_origin, angUpperArm)
    --angForeArm:RotateAroundAxis(baseAng:Right(), degForeArm)
    --angForeArm:RotateAroundAxis(angForeArm:Right(), rotateAng.p)
    --angForeArm:RotateAroundAxis(angForeArm:Up(), rotateAng.y)
    --angForeArm:RotateAroundAxis(angForeArm:Forward(), rotateAng.r)

    --ctrl.DebugMdl:SetPos(handPos)
    --ctrl.DebugMdl:SetAngles(angUpperArm)
    if wtl then
        --_, wtl = LocalToWorld(vector_origin, Angle(90, 90, 0), vector_origin, wtl)
        _, angUpperArm = WorldToLocal(vector_origin, angUpperArm, vector_origin, wtl)
        _, angForeArm = WorldToLocal(vector_origin, angForeArm, vector_origin, wtl)
        --print(angUpperArm)
    end

    return angUpperArm, angForeArm
end

local function getPhysBonePosAng(tbl, name)
    local pObj = (tbl[name] or {}).pObj
    if not pObj then return vector_origin, angle_zero end
    
    return pObj:GetPos(), pObj:GetAngles()
end
local mtx = Matrix()
local function getBoneMatrixPosAng(rag, name)
    name = isnumber(name) and name or rag:LookupBone(name)
    if not name then return vector_origin, angle_zero end

    rag:CopyBoneMatrix(name, mtx)
    if not mtx then return vector_origin, angle_zero end

    return mtx:GetTranslation(), mtx:GetAngles()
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

-- 哇哦, 头一次啊(并非)
if SERVER then
    Savee_AdvRagKnockdown_StatusTables = {}
    local path = "entities/ent_savee_advragknockdown_ctrl/status/"

    -- 逐级引用, 因为我们拥有美丽的baseclass
    local function getVar(self, k)
        local stuff = rawget(self, k)
        if stuff then return stuff end

        local baseClass = rawget(self, "BaseClass")
        if istable(baseClass) then return getVar(baseClass, k) end
    end

    local meta = {
        __index = function(self, k)
            local ctrl = rawget(self, "Controller")
            return IsValid(ctrl) and ctrl.ActiveStatus[rawget(self, "__id")][k] or getVar(self, k)
        end,
        __newindex = function(self, k, v)
            local ctrl = rawget(self, "Controller")
            if not IsValid(ctrl) then
                rawset(self, k, v)
                return
            end
            ctrl.ActiveStatus[rawget(self, "__id")][k] = v
        end
    }

    -- 苍蝇
    local flies = file.Find(path .. "*.lua", "LUA")
    local tbl = Savee_AdvRagKnockdown_StatusTables

    for _, status in ipairs(flies) do
        local name = string.sub(status, 0, -5)
        local content = file.Read(path .. status, "LUA")
        local code = "local meta = ... local STATUS = {} setmetatable(STATUS, meta) STATUS.__id = \"" .. name .. "\" " .. content .. " return STATUS"
        local result = CompileString(code, "Savee_ARKD_IncStatus_" .. name, false)

        if isfunction(result) then
            tbl[name] = result(meta)
            print("[ARKD] 加载了状态 " .. name)
        else
            ErrorNoHaltWithStack("[ARKD] 加载" .. name .. "时遇到问题\n" .. result)
        end
    end

    -- 父子级关系
    for name, status in pairs(tbl) do
        local base = status.Base
        base = tbl[base] and base or "status_base"
        if name == status.Base then continue end

        tbl[name] = table.Inherit(status, tbl[base])
    end
    --file.Read("fileName", gamePath)
end



ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "很像ZCity的击倒"

ENT.AutomaticFrameAdvance = true

ENT.Category = "Savee Stuffs - CONCEPTS"
ENT.Spawnable = true

-- VARS

ENT.OnGroundState = 0.1
ENT.NextBroadcastNWEntity = -1

ENT.UnConsciousness = false

ENT.LastTeleport = -1

ENT.PreventPhysAttackTill = -1
ENT.NextCalcAnim = -1
ENT.NextRegenStamina = -1
ENT.NextRegenConsciousness = -1
ENT.NextSetLArmDelta = -1
ENT.NextSetRArmDelta = -1
ENT.RArmDelta_DontUseDotsTill = -1
ENT.CanSetLArmDelta = true
ENT.CanSetRArmDelta = true

ENT.NextGetUp = -1
ENT.NextTeleport = -1

--ENT.CustomOwnerRenderOverride = nil

ENT.Removing = false

ENT.ReplacedConsts = {}
ENT.ShadowCtrlData = {}
ENT.DI_MarkedAsTaken = {}

ENT.MotionController_LastRun = -1

ENT.CacheTimers = {}
ENT.Caches = {
    NPC_MoveGoal = Vector(),
    NPC_HasMoveGoal = false,
    NPC_LastGoalUpdate = -1,
    NPC_LastCrawl = -1,
    NPC_ShouldRHand = false,
    NearWalling = 0,
}

ENT.OwnerModifiedEnts = {}

-- CorrectRagdollLimbPosition用
ENT.RagTeleHinge = nil

ENT.RagPObjs = {}
ENT.RagLastModel = ""

ENT.CanResetPosition = false -- 布娃娃位置重设, 这是对原版传送的兼容

ENT.GettingUp = false
ENT.GettingUp_Crouch = false
ENT.GettingUp_SyncingToOwner = false
--ENT.GettingUp_FaceAng = Angle()

ENT.UsePlayerAimAnimation = false

-- 享受你的Prone Mod但是是布娃娃版
-- 更加战术的操作, 我猜(这样你的狙击点就没那么容易被发现了)
ENT.LowPose = false

-- Physics Gun 支持
ENT.CollisionGroupChangedByPickup = false

--ENT.LArm_Dist = 11
--ENT.RArm_Dist = 11

--ENT.LArm_LTW = vector_origin
--ENT.RArm_LTW = vector_origin

ENT.LHand_Grabbing = false
ENT.LHand_Grabbing_Broken = false
ENT.LHand_NextGrab = -1
ENT.LHand_GrabbingData = {}
ENT.RHand_Grabbing_Broken = false
ENT.RHand_Grabbing = false
ENT.RHand_NextGrab = -1
ENT.RHand_GrabbingData = {}

ENT.KeyInputs = {}
-- 用以解决30个插件不间断强奸EyePos造成的卡顿
ENT.VarCaches = {}

ENT.ReactionTime = -1

local anims = {
    Getup = {
        -- 面朝地
        {
            Model = "models/Zombie/Classic.mdl",
            Sequence = "slumprise_b",
            AngDelta = Angle(0, 0, 0),

            -- PhysControl Parameter
            -- {startCycle, EndCycle}
            Recover = {0.7, 0.8},
            Recover_Duck = {0.35, 0.4},
            --pitchmin, pitchmax, 翻转
            Pitch = {-90, 90, true},
            GetUp_Stand = 0.7,
            GetUp_Duck = 0.6,
        },
        -- 面朝天
        {
            Model = "models/Zombie/Classic.mdl",
            Sequence = "slumprise_a",
            AngDelta = Angle(0, 0, 0),

            StartCycle = 0.2,
            -- PhysControl Parameter
            -- {startCycle, EndCycle}
            Recover = {0.7, 0.8},
            Recover_Duck = {0.4, 0.5},
            Pitch = {-90, 90},
            GetUp_Stand = 0.7,
            GetUp_Duck = 0.6,
        },
    },
}

local function hasAnim(anim, seq)
    return anim:LookupSequence(seq) ~= -1
end

if SERVER then
    timer.Simple(tickInterval, function()


        local anim = ents.Create("base_anim")
        anim:Spawn()

        anim:SetModel("models/player/breen.mdl")
        if hasAnim(anim, "proneup_stand") then
            anims.Getup[#anims.Getup + 1] = {
                Model = "models/player/breen.mdl",
                Sequence = "proneup_stand",
                AngDelta = Angle(0, 0, 0),

                StartCycle = 0.1,
                Recover = {0.9, 1},
                Recover_Duck = {0.8, 0.9},
                Pitch = {-90, 90, true},
                GetUp_Stand = 0.8,
                GetUp_Duck = 0.5,
            }
        end
        if hasAnim(anim, "wos_l4d_getup_from_pounced") then
            anims.Getup[#anims.Getup + 1] = {
                Model = "models/player/breen.mdl",
                Sequence = "wos_l4d_getup_from_pounced",
                AngDelta = Angle(0, 0, 0),

                StartCycle = 0.1,
                Recover = {0.9, 1},
                Recover_Duck = {0.8, 0.9},
                Pitch = {-90, 45},
                GetUp_Stand = 0.8,
                GetUp_Duck = 0.5,
            }
        end

        anim:Remove()

        hook.Run("Savee_AdvRagKnockdown_GetUpAnimationInit", anims.Getup)
    end)
end

ENT.AnimationTable = anims

function ENT:SpawnFunction(ply, tr, ClassName)

    --if ( !tr.Hit ) then return end
    --print("?")
    if IsValid(getController(ply)) then return end
    
    local ent = ents.Create(ClassName)
    ent:SetOwner(ply)
    ent:SetPos(ply:GetPos())
    ent:Spawn()
    ent:Activate()

    return ent

end


-- SVOnly
---@param rag Entity
local function modifyRagdoll(rag, pObjs, ownVel, notHuman)
    
    --print("ICALL")
    
    if CLIENT or not IsValid(rag) then return end
    local ctrl = rag.Savee_AdvRagKnockdown_Controller
    -- 原本为了更好的"继承"布娃娃速度而设计, 下面是废掉它的理由
    -- · 这东西还在初始化(也就是我们现在在做的), 理论上它不应该有速度
    -- · 与二次元模型冲突
    -- · 暂时还没发现去了这个会导致什么大型问题
    --local oldVels = {}

    -- dumbass_define_animandphys.qci
    -- btw 为啥这里以前没有physBone检测? 这玩意稀烂了部分二次元模型的速度设置
    for i, data in pairs(pObjs) do
        local pObj = data.pObj
        if not IsValid(pObj) or not data.physBone then continue end
        --oldVels[i] = pObj:GetVelocity()
        --print(oldVels[i])
        pObj:EnableMotion(false)
        pObj:AddGameFlag(FVPHYSICS_NO_IMPACT_DMG)
    end

    if not notHuman then Savee_AdvRagKnockdown_ReplaceRagConstraints(rag, pObjs) end
    
    for i, data in pairs(pObjs) do
        local pObj = data.pObj
        if not pObj or not data.physBone then continue end
        pObj:EnableMotion(true)
        pObj:Wake()
        --pObj:SetVelocityInstantaneous(oldVels[i] + ownVel)
        pObj:SetVelocityInstantaneous(ownVel)
    end

    local objCount = rag:GetPhysicsObjectCount()
    if IsValid(ctrl) then 
        ctrl.PreventPhysAttackTill = CurTime() + (objCount - 14) / 2
    end

    if not getCV("rag_minmasslimit", "Bool") or notHuman then return end


    --for bone, data in pairs(pObjs) do
    for i = 0, objCount - 1 do
        --local pObj = data.pObj
        local pObj = rag:GetPhysicsObjectNum(i)
        local bone = rag:GetBoneName((rag:TranslatePhysBoneToBone(i)))
        
        --print(bone)
        
        if boneMassList[bone] then
            --print(bone)
            pObj:SetMass(getCV("rag_forcedmass", "Bool") and boneMassList[bone] or math.max(pObj:GetMass(), boneMassList[bone]))
            --print(bone)
        --[[else--if data.physBone then
            local mass = pObj:GetMass()
            pObj:SetMass(math.max(1, mass * 0.2))]]
        end
        
    end
    
end

--if SERVER then modifyRagdoll(Entity(1):GetEyeTrace().Entity) end

local aimBlackListedNPCClass = {
    ["npc_citizen"] = true,
}

-- 你的语法是一坨
function ENT:ShouldUseCachedVar(key)
    local ct, last = CurTime(), self.CacheTimers[key] or -1
    return last > ct
end
function ENT:GetCachedVar(key, var)
    local ct, last = CurTime(), self.CacheTimers[key] or -1
    if last > ct then return self.Caches[key] end
    return var == nil and self.Caches[key] or var
end
function ENT:SetCachedVar(key, var, time, forced)
    local ct, last = CurTime(), self.CacheTimers[key] or -1

    if not forced and last > ct then return end

    self.Caches[key] = var
    self.CacheTimers[key] = ct + time
end

-- 这里采用一种很傻逼的逻辑进行运算
-- 大概就是 一个表反复用
-- 这是我能想到的唯一能让你看到(semi-)热加载(还不用刷一堆实体+换图后这状态还在)的办法了
local function setupAndRun(self, name, id, ...)
    local own = self:GetOwner()
    local rag = self:GetRagdoll()

    local tbl = Savee_AdvRagKnockdown_StatusTables
    local status = tbl[name]
    if not status then return end
    ---@cast status table

    rawset(status, "Controller", self)
    rawset(status, "Controller_Owner", own)
    rawset(status, "Controller_Ragdoll", rag)

    local result, b, c, d, e, f = status[id](status, ...)

    rawset(status, "Controller", nil)
    rawset(status, "Controller_Owner", nil)
    rawset(status, "Controller_Ragdoll", nil)

    return result, b, c, d, e, f
end

ENT.ActiveStatus = {}

function ENT:AddStatus(name, byPlyAction)
    local tbl = Savee_AdvRagKnockdown_StatusTables
    if not tbl[name] or self.ActiveStatus[name] ~= nil or (byPlyAction and not setupAndRun(self, name, "CanBeUsed")) then return end
    
    self.ActiveStatus[name] = {}
    setupAndRun(self, name, "OnApply")
end
function ENT:RunStatus(id, ...)
    -- 完全就是钩子
    local result, b, c, d, e, f

    for name, run in pairs(self.ActiveStatus) do
        if not run then continue end

        result, b, c, d, e, f = setupAndRun(self, name, id, ...)

        if result ~= nil then break end
    end

    return result, b, c, d, e, f
end

function ENT:RemoveSelf(killOwner)
    if CLIENT then return end

    local own = self:GetOwner()
    local rag = self:GetRagdoll()
    if IsValid(own) then
        if killOwner then
            if own:IsPlayer() then    
                own:Kill()
            else
                own:TakeDamage(own:GetMaxHealth() * 2)
            end
        elseif own:Health() > 0 then
            self:ClearDroppedWeapon(true)
        end
    end

    -- 甲级战犯#2 has BEEn found
    -- cause: 这B玩意会在下一tick移除, 很显然某些状态会继续(包括BONEMERGE/父子级的状态, 这意味着设置位置的玩意完全无效)
    self:Remove()
    --error("JB")
    --self:OnRemove()
    --SafeRemoveEntityDelayed(self, tickInterval)
end

-- lua_run PrintTable(hook.GetTable()["CreateEntityRagdoll"])
local wlCERHooks = {
    "DMS_Init",
    "Euph_NpcDeath",
    "RD_NPC_Death",
}

function ENT:Initialize()
    local own = self:GetOwner(true)
    if self.Initialized and not IsValid(own) then
        for _, ent in ipairs(ents.FindInSphere(self:GetPos(), 0.2)) do
            if not entTypeCheck(ent) or ent:IsRagdoll() then continue end
            self:SetOwner(ent)
            own = ent

            self.Initialized = true
            break
        end
    end

    ---@type Entity?
    local oldCtrl = own.Savee_AdvRagKnockdown_Controller
    if not IsValid(own) or (IsValid(oldCtrl) and oldCtrl:GetOwner() == own) then -- 解决原实体存在时基于它的Dupe不击倒的问题
        --print(self, oldCtrl, own, oldCtrl:GetOwner())
        if SERVER then
            --print(own.Savee_AdvRagKnockdown_Controller, "1111", self)
            self:RemoveSelf()
        end
        return
    end

    --self:SetTransmitWithParent(true)

    if CLIENT then 
        local rag = self:GetRagdoll()
        -- 绘制问题, 现在NPC应该不会在击倒的时候闪烁一下了
        if IsValid(rag) then
            own:SetMoveParent(rag)
            own:AddEffects(EF_BONEMERGE)
            self:SetRenderBounds(-Vector(128, 128, 128), Vector(128, 128, 128))
        end

        function rag:GetPlayerColor()
            return own:GetPlayerColor()
        end

        timer.Simple(tickInterval, function()
            self.Initialized = true
        end)
        
        return 
    end

    applyKnockdownState(own, self)

    if self.Initialized then
        local rag = self:CreateAndAttachToRagdoll(own)
        local anim, fakePly = self:CreateUtilModels(own, rag)
        self:PostInitialize(own, rag, anim, fakePly)

        return
    end
    
    local ct = CurTime()
    
    self:SetStamina(100)
    self:SetConsciousness(100)
    
    --local animTbl = self.AnimationTable.Getup[1]
    
    self:SetModel(own:GetModel())
    self:SetSequence(own:GetSequence())
    self:DrawShadow(false)
    self:AddEffects(EF_NOSHADOW)
    self:AddEffects(EF_NORECEIVESHADOW)
    
    self:PhysicsInitBox(vector_origin, vector_origin)
    self:SetSolid(SOLID_NONE)
    
    self:SetPlaybackRate(1)
    self:SetCycle(own:GetCycle())
    
    self:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
    
    self:SetRArmDelta(0)
    self:SetLArmDelta(0)
    
    if own:IsNPC() then
        self:SetCachedVar("NPC_MoveGoal", own:GetCurWaypointPos(), 3)
    end
    
    self.NotHuman = not own:LookupBone("ValveBiped.Bip01_Pelvis") or not own:LookupBone("ValveBiped.Bip01_Spine2")
    local rag = self:CreateAndAttachToRagdoll(own)
    --own:SetNoDraw()

    self.NextSetLArmDelta = ct + 0.2

    self.RArmDelta_DontUseDotsTill = ct + 0.2
    self.NextSetRArmDelta = ct + 0.1

    --local aimBlock = false --own:IsNPC() and aimBlackListedNPCClass[own:GetClass()]
    self.OwnerIsACitizen = aimBlackListedNPCClass[own:GetClass()]

    local anim, fakePly = self:CreateUtilModels(own, rag)
    self:PostInitialize(own, rag, anim, fakePly)
    --do print("KO!") self:Remove() rag:Remove() return end

    --own:TakeDamage(10000)
    --[[local debugMdl = ents.Create("base_anim")
    self.DebugMdl = debugMdl
    self:DeleteOnRemove(debugMdl)
    debugMdl:SetModel("models/Gibs/wood_gib01d.mdl")
    debugMdl:Spawn()]]

    
    --local own = self:GetOwner()
    --own:SetViewEntity(rag)
    --self:SetPos(self:GetPos() + Vector(0, 0, 15))

end

function ENT:SetupDataTables()
    self:NetworkVar("Bool", 0, "AimingWeapon")
    --self:NetworkVar("Bool", 1, "OnGround")
    self:NetworkVar("Entity", 0, "Ragdoll")
    self:NetworkVar("Float", 0, "LArmDelta")
    self:NetworkVar("Float", 1, "RArmDelta")
    self:NetworkVar("Float", 2, "Stamina")
    self:NetworkVar("Float", 3, "Consciousness")
    -- 这里有mRNA, 所以每个从这里拿的角度都得Normalize一遍
    --self:NetworkVar("Angle", 0, "AimEyeAngles")
end

-- 把玩家吸附到布娃娃上
function ENT:CreateAndAttachToRagdoll(own)
    own.Savee_AdvRagKnockdown_Controller = self
    --print("??")

    -- 部分布娃娃那写死的约束将我强奸300万次(遍历我的每个左脑细胞)
    local rag = self:GetRagdoll()
    local ownVel = vector_origin
    if self.Initialized and not IsValid(rag) then
        for _, ent in ipairs(ents.FindInSphere(self:GetPos(), 0.01)) do
            if not IsValid(ent) or not ent:IsRagdoll() or ent:GetModel() ~= own:GetModel() then continue end
            --[[local consts = constraint.FindConstraints(ent, "AdvBallsocket")
            print(ent, 1, #consts)
            if #consts < 0 then continue end
            local purged

            for _, const in ipairs(consts) do
                if const.Ent1 ~= const.Ent2 then continue end
                const.Constraint:Remove()
                purged = true
            end

            if not purged then continue end]]

            --print(ent)
            rag = ent
            break
        end
    end

    -- 假定为正常情况
    if not IsValid(rag) then

        ownVel = own:GetVelocity()
        if own:IsNPC() then
            ownVel = ownVel + own:GetMoveVelocity()
        end

        rag = ents.Create("prop_ragdoll")
        --rag:SetModel(own:GetModel())
        --rag:SetPos(self:GetPos())
        --rag:SetAngles(own:GetAngles())

        cloneAtoB(own, rag)
        --rag:RemoveFlags(FL_OBJECT)

        rag:SetParent(own)
        rag:AddEffects(EF_BONEMERGE)

        rag:Spawn()

        --if not IsValid(rag:GetPhysicsObject()) then rag:Remove() self:Remove() return end

        if not self.ManualKnockdown and ((own:IsNPC() and 
        (getCV("npc_usehook_createentityragdoll", "Bool") 
        or self.PlayingDead and getCV("npc_usehook_createentityragdoll", "Bool"))) or 
        (own:IsPlayer() and 
        (getCV("ply_usehook_createentityragdoll", "Bool") 
        or self.PlayingDead and getCV("ply_usehook_createentityragdoll", "Bool"))))
        then
            local hooks = hookTable.CreateEntityRagdoll
            for _, id in ipairs(wlCERHooks) do
                if not hooks[id] then continue end
                hooks[id](own, rag, true)
            end
        end

        rag:SetParent(nil)
        rag:RemoveEffects(EF_BONEMERGE)

    end
    
    -- 不要去掉这个, 可以治疗染(布)色(娃)体(娃)易位现象
    if own:IsNPC() then 
        local const = constraint.NoCollide(own, rag, 0, 0, false)
        if const then const.CreatedByARKD = true end
    end

    rag.Savee_AdvRagKnockdown_Controller = self
    rag:AddEFlags(EFL_DONTBLOCKLOS)
    rag:SetCollisionGroup(own:IsPlayer() and own:GetCollisionGroup() or COLLISION_GROUP_NPC_ACTOR)
    
    applyKnockdownState(rag, self)
    --modifyRagdoll(rag)
    
    rag:SetNW2Entity("Savee_AdvRagKnockdown_Controller", self)
    
    -- noob gore mod 2支持
    rag.destructible_Corpse = false

    -- Miku很可爱, 但她只有158cm
    -- 这就是为什么这个值在这
    local mdlScale = calcBaseScale(rag)
    rag.Savee_AdvRagKnockdown_ModelScale = mdlScale

    local pObjs = {}
    local mtx = Matrix()

    for pID = 0, rag:GetPhysicsObjectCount() - 1 do
        local pObj = rag:GetPhysicsObjectNum(pID)
        local i = rag:TranslatePhysBoneToBone(pID)

        --own:CopyBoneMatrix(i, mtx)
        --local pos, ang = mtx:GetTranslation(), mtx:GetAngles()

        --pObj:SetPos(pos)
        --pObj:SetAngles(ang)

        local name = rag:GetBoneName(i)
        if self.NotHuman and not self.NotHuman_SpineBone and string.find(string.lower(name), "spine") then
            self.NotHuman_SpineBone = i
        end
        --pIDToName[pID] = name
        --print(i, name, pID, pObj)

        pObjs[name] = {
            id = pID,
            boneID = i,
            pObj = pObj,
            physBone = true,
        }
        
        --self:AddToMotionController(pObj)
        --print(rag:GetBoneName(rag:TranslatePhysBoneToBone(i)), pObj:GetMass())
    end
    
    
    -- Miku兼容
    for i = 0, rag:GetBoneCount() - 1 do
        
        local name = rag:GetBoneName(i)

        if pObjs[name] then continue end

        local pID = rag:TranslateBoneToPhysBone(i)
        local pObj = rag:GetPhysicsObjectNum(pID)
        --pIDToName[pID] = name
        --pObj:SetMaterial("Player")

        --print(i, name, pID, pObj)

        ---@type PhysObj
        pObjs[name] = {
            id = pID,
            boneID = i,
            pObj = pObj,
            physBone = false,
        }

    end

    --local hitGroups = {}
    rag.Savee_AdvRagKnockdown_HitGroups = {}
    rag.Savee_AdvRagKnockdown_HitBoxes = {}

    for i = 0, own:GetHitBoxCount(0) - 1 do
        
        local bone = own:GetHitBoxBone(i, 0)
        local hitGroup = own:GetHitBoxHitGroup(i, 0)
        rag.Savee_AdvRagKnockdown_HitGroups[bone] = hitGroup
        rag.Savee_AdvRagKnockdown_HitBoxes[bone] = i

    end

    rag:AddCallback("PhysicsCollide", function(rag, data)
    
        if not IsValid(self) or not IsValid(own) or not self.Initialized then return end

        local ct = CurTime()
        if self.GettingUp and ct + data.DeltaTime <= self.PreventPhysAttackTill then return end

        -- 我不认为你高速创到一个灰尘会导致你昏厥, 我觉得该昏的是灰尘
        local pObj = data.PhysObject
        
        local spd = data.HitSpeed --(data.OurOldVelocity - data.OurNewVelocity)
        local dot = spd:GetNormalized():Dot(data.HitNormal)
        local mul = math.ease.InQuart((1 - dot) / 2 + 0.1)
        spd = spd:Length()

        local official = self.NotHuman or boneMassList[rag:GetBoneName(pObj:GetIndex())]

        --print(spd * mul, mul)

        spd = math.max(spd * mul - (official and (self.GettingUp and 800 or 600) or 1200) / math.max(1, mdlScale), 0)
        --print(spd)
        if spd == 0 or data.HitEntity == rag then return end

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
        local hgMul = hitGroupPhysicsDmgMuls[hitGroup or 0]

        local ent = data.HitEntity

        local rawDmg = (spd / 10 - pObj:GetMass()) * math.min(data.DeltaTime, 1) / 1.5
        local dmg = rawDmg
        if ent:IsNPC() or ent:IsRagdoll() or string.StartsWith(ent:GetClass(), "func_") then 
            dmg = dmg / 10
        end

        --print(hitGroup)

        local di = DamageInfo()
        self.DI_MarkedAsTaken[di] = true
        di:SetDamage(dmg * (official and 1 or 0.1) * hgMul)
        di:SetDamageType(DMG_CRUSH)

        local pAtk = ent:GetPhysicsAttacker()
        di:SetAttacker(IsValid(pAtk) and pAtk or ent)
        di:SetInflictor(ent)

        --print(data.HitEntity)
        own:TakeDamageInfo(di, true)

        di:SetAttacker(own)
        di:SetInflictor(rag)
        di:SetDamage(rawDmg)

        ent:TakeDamageInfo(di, true)
        self.PreventPhysAttackTill = ct + tickInterval * 2
    
    end)

    local ct = CurTime()

    self.RagLastModel = rag:GetModel()
    self.RagPObjs = pObjs

    self:SetRagdoll(rag)
    self:SetParent(rag)

    self:SetLocalPos(Vector(0, 0, 2))
    self:SetTransmitWithParent(true)

    local ownPos = own:GetPos(true)
    local bound = Vector(2, 2, 2)
    local groundTr = util.TraceHull({
        start = ownPos + Vector(0, 0, 5),
        endpos = ownPos - Vector(0, 0, 38 * mdlScale),
        filter = {rag, own},
        maxs = bound * mdlScale,
        mins = -bound * mdlScale,
    })
    --print(ownPos.z - groundTr.HitPos.z)
    self.OnGroundState = math.max(0, 1 - (ownPos.z - groundTr.HitPos.z) / 32)

    --own:FollowBone(rag, rag:LookupBone("ValveBiped.Bip01_R_Hand"))
    own:SetNW2Entity("Savee_AdvRagKnockdown_Controller", self)
    
    -- 这里是崩溃问题的元凶, 甲级战犯已经不足以形容它的逆天程度
    -- 看起来是SetMoveParent太早导致的VPhysics.dll抽风(access violation exception)
    -- 在sa_03测试了, 击杀3-4个盾兵并未发生崩溃情况(老方法会崩溃, 参见autorun.lua)
    -- 我就一会点GmosLua的苦逼高中生, C艹这些玩意交给高人解决吧(奈莉看完也4了.jpg)
    -- 2026/10/12
    -- 崩溃问题目前被限制在sa_03 处于某些傻逼原因在让NPC进布娃娃状态时必须解绑它子级的Parent, 不然在极端条件下会崩溃
    -- 测试员(小白鼠)详见我的Steam截图, 就在今天, 感谢那个哥们陪我测了n个SMG弹夹
    -- 2026/11/2
    -- 为了响应的快一点(1tick也是tick.jpg), 我把SetMoveParent立刻执行了
    -- 我个人推测是NPC本身没问题(本身不用VPhysics, 用的是什么OBB), 但是它的那些子级(那些使用VPhysics的)就惨了z

    -- 我就知道你他妈是个叛徒!
    -- -Merely (Sally.EXE Eye of Three)(希望没打错)
    local targets = {}
    --print(#stuffs)
    -- 解释一下为什么, ent:GetChildren()在sa_03屁用没有, 再加上这玩意有小概率返还nil, 以上
    local children = ents.FindByClassAndParent("*", own)
    if children then
        for _, ent in ipairs(children) do
            if not IsValid(ent) or not ent:CreatedByMap() or ent:IsWeapon() then continue end
            targets[#targets + 1] = {ent, ent:GetLocalPos(), ent:GetLocalAngles()}
            ent:SetParent(NULL)
        end
    end
    
    -- BEHOLD, THE POWER OF AN ANGEL!
    own:SetMoveParent(rag)
    own:SetLocalPos(vector_origin)
    timer.Simple(tickInterval, function() 
        if not IsValid(self) or not IsValid(rag) then return end
        --do print("KO2!") self:Remove() rag:Remove() return end
        -- [ARC9] Modern Warfare 2019 飞刀支持
        -- 最大化减小propotion(拼写.jpg)导致的胳膊飞天问题
        modifyRagdoll(rag, pObjs, ownVel, self.NotHuman)

        --local oldIdealYaw = own:GetAngles().y  

        --[[if own:IsNPC() then
            own:SetIdealYawAndUpdate(oldIdealYaw)
        end]]

        for _, data in ipairs(targets) do
            local ent, pos, ang = data[1], data[2], data[3]
            if not IsValid(ent) then continue end
            ent:SetParent(own)
            ent:SetLocalPos(pos)
            ent:SetLocalAngles(ang)
        end

        self.MotionController_LastRun = ct
        self:StartMotionController()
        self:AddToMotionController(rag:GetPhysicsObject())
        
        self.Initialized = true
        self:RunStatus("RagdollInitialized", rag, pObjs, ownVel)

    end)
    
    self.m_bOwnNoTarget = own:IsFlagSet(FL_NOTARGET)
    
    self.m_iOwnMoveType = own:GetMoveType()
    self.m_iOwnCollisionGroup = own:GetCollisionGroup()
    --self.m_iOwnSolid = own:GetSolid()
    self.m_entOwnLightOrigin = own:GetLightingOriginEntity()
    self.m_vOwnViewOffset = own:GetViewOffset() or vector_origin
    self.m_vOwnCollisioBoundMin, self.m_vOwnCollisioBoundMax = own:GetCollisionBounds()
    
    -- 无法解决的BUG: 市民有这个MOVETYPE的时候会卡列车动画
    -- https://github.com/ValveSoftware/source-sdk-2013/blob/b8cfb12c0e083a2ef5b2f9f9b50f3902fa034474/src/game/server/hl2/npc_citizen17.cpp#L1168
    own:SetMoveType(MOVETYPE_NONE, true)
    own:SetCollisionGroup(CUSTOM_OWNER_COLLISIONGROUP)
    --own:SetSolid(SOLID_NONE)
    own:SetLightingOriginEntity(rag)
    
    own:AddEffects(EF_BONEMERGE)
    own:AddEffects(EF_BONEMERGE_FASTCULL)

    return rag
end

function ENT:CreateUtilModels(own, rag)

    self.OwnerIsACitizen = aimBlackListedNPCClass[own:GetClass()]

    local anim, fakePly
    if self.Initialized then
        for _, oldAnim in ipairs(ents.FindInSphere(self:GetPos(), 0.01)) do
            if not IsValid(oldAnim) or oldAnim:GetClass() ~= "ent_savee_advragknockdown_notanim" then continue end
            local getup = oldAnim.IsGetupAnim
            if getup then 
                anim = oldAnim
            else
                fakePly = oldAnim
            end
            self[getup and "GetupAnimModel" or "FakePlyModel"] = oldAnim
        end
    end
    if IsValid(anim) and IsValid(fakePly) then
        return anim, fakePly
    else -- 通常来讲不会发生这种情况...
        SafeRemoveEntityDelayed(anim, tickInterval)
        SafeRemoveEntityDelayed(fakePly, tickInterval)
    end

    fakePly = ents.Create("ent_savee_advragknockdown_notanim")
    fakePly:SetModel(own:GetModel())
    fakePly:Spawn()
    fakePly:SetNW2Bool("Savee_AdvRagKnockdown_SuppressMySound", true)
    self.FakePlyModel = fakePly
    fakePly:DeleteOnRemove(self)
    self:DeleteOnRemove(fakePly)

    fakePly:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
    fakePly:SetNoDraw(true)
    fakePly:SetAutomaticFrameAdvance(true)

    --print(self, "钩子", own, rag)

    anim = ents.Create("ent_savee_advragknockdown_notanim")
    anim.IsGetupAnim = true
    anim:SetModel(own:GetModel())
    anim:Spawn()
    self.GetupAnimModel = anim
    self:DeleteOnRemove(anim)
    anim:DeleteOnRemove(self)
    anim:SetPos(rag:GetPos())
    anim:SetParent(rag)
    anim:SetCollisionGroup(COLLISION_GROUP_IN_VEHICLE)
    anim:SetNoDraw(true)
    anim:SetAutomaticFrameAdvance(true)
    
    anim:SetOwner(self)
    fakePly:SetOwner(self)

    return anim, fakePly
end

function ENT:PostInitialize(own, rag, anim, fakePly)
    self.OwnerIsACitizen = aimBlackListedNPCClass[own:GetClass()]
    if not own:IsPlayer() then 
        ---@cast own NPC
        --self.UsePlayerAimAnimation = aimBlock
        self:SetCachedVar("NPC_CanGetUpVar", false, math.Rand(2, 5))
        --return
    else
        self:AddEFlags(EFL_KEEP_ON_RECREATE_ENTITIES)
        rag:AddEFlags(EFL_KEEP_ON_RECREATE_ENTITIES)
        anim:AddEFlags(EFL_KEEP_ON_RECREATE_ENTITIES)
        fakePly:AddEFlags(EFL_KEEP_ON_RECREATE_ENTITIES)
    end
end

-- 我猜这是ZCity用的操作方式
-- 这个方法可以不强奸服务器的Net, 在大型RP服务器里可能会有更好的效果(是的是的是的)
function ENT:GetAimEyeAngles()
    local own = self:GetOwner()
    if not IsValid(own) then return angle_zero end
    local ea = own:EyeAngles(true)

    if SERVER and own:IsNPC() then ea.y = own:GetIdealYaw() end
    return ea
end
function ENT:SetAimEyeAngles(ang)
    local own = self:GetOwner()
    if not IsValid(own) then return end

    if isfunction(own.SetEyeAngles) then
        own:SetEyeAngles(ang, true)
    elseif isfunction(own.SetIdealYaw)  then
        own:SetIdealYaw(ang.y)
    else
        own:SetAngles(ang)
    end
end

function ENT:AddKeyInput(key)
    self.KeyInputs[key] = true
end
function ENT:HasKeyInput(key)
    local own = self:GetOwner()
    
    local statusOverride = self:RunStatus("KeyOverride", key)
    if isbool(statusOverride) then return statusOverride end

    return self.KeyInputs[key] or (own:IsPlayer() and own:KeyDown(key))
end

function ENT:TryGetUp(animTbl, forced)
    --do return false end
    if not forced and not self:ShouldGetUp() then return end
    local own = self:GetOwner()
    local rag = self:GetRagdoll()

    local var, canGetUp = runThatHook("Savee_AdvRagKnockdown_OnGetUp", own, self, animTbl)
    if var and not canGetUp then return end
    
    local statusOverride = self:RunStatus("CanGetUp")
    if isbool(statusOverride) and not statusOverride then return end

    local spine2 = rag:LookupBone("ValveBiped.Bip01_Spine2") or 1

    if not animTbl then

        local rag = self:GetRagdoll()
        local besties = {}
        local _, pitch = rag:GetBonePosition(0)
        local _, pitch2 = rag:GetBonePosition(spine2)
        pitch = Lerp(0.7, pitch.p, pitch2.p)
        for _, data in ipairs(self.AnimationTable.Getup) do
            local angData = data.Pitch or {0, 0}
            local min, max, rev = angData[1], angData[2], angData[3]

            if rev and (pitch > min and pitch < max) or not rev and (pitch < min or pitch > max) then 
                continue
            end

            besties[#besties + 1] = data
        end
        animTbl = next(besties) and besties[math.random(#besties)] or table.Random(self.AnimationTable.Getup)

    end

    local mdlScale = rag.Savee_AdvRagKnockdown_ModelScale

    local pos = rag:GetBonePosition(0)
    if self.NotHuman then
        
    end

    local pos2 = rag:GetBonePosition(spine2)

    local pos3, pos4 = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_L_Calf"), getBoneMatrixPosAng(rag, "ValveBiped.Bip01_R_Calf") --rag:GetBonePosition(rag:LookupBone("ValveBiped.Bip01_L_Calf") or 0)
    if rag:LookupBone("ValveBiped.Bip01_L_Calf") then
        pos = LerpVector(0.7, pos, (pos3 + pos4) / 2)
    end

    local ang = (pos - pos2):GetNormalized()
    local dot = ang:Dot(own:GetAimVector(true))
    if dot < 0 then -- 高中数学
        ang = -ang 
    end
    ang = ang:Angle()
    ang:Normalize()

    
    -- Done: 无具体上下文, 考虑到下面有TR了视为已完成 --射线检测
    ang.p = 0
    ang.r = 0
    debugoverlay.BoxAngles(pos2, Vector(0, 0, 0), Vector(64, 0, 0), ang, 3, Color(0, 0, 255))

    local anim = self.GetupAnimModel

    self.PlayingDead = false

    self.GettingUp = true
    self.GettingUp_SyncingToOwner = false
    --self.GettingUp_FaceAng = ang
    self.PreventPhysAttackTill = CurTime() + 0.2
    anim:SetParent(nil)

    local hull = (own:OBBMaxs() - own:OBBMins()) / 2
    hull.z = 1

    local heightTr = util.TraceLine({start = pos - Vector(0, 0, 5), endpos = pos - Vector(0, 0, 64 * mdlScale), filter = {self, own, rag}, mask = MASK_ALL})
    local heightLerp = ((pos2.z + pos.z) / 2 - heightTr.HitPos.z) / (24 * mdlScale) - 0.1
    --print(heightLerp)
    
    local tr = rag:WaterLevel() >= 1 and {HitPos = rag:GetPos()} or util.TraceHull({
        start = rag:GetPos() + Vector(0, 0, 5), 
        endpos = rag:GetPos() - Vector(0, 0, 64),
        filter = {rag, own},
        mins = -hull,
        maxs = hull,
    })

    _, ang = LocalToWorld(vector_origin, (animTbl.AngDelta or Angle()), vector_origin, ang)

    anim:SetPos(tr.HitPos)
    anim:SetAngles(ang)
    anim:SetModel(animTbl.Model) 
    anim:SetSequence(animTbl.Sequence)
    anim:SetPlaybackRate(1)

    local cycle = animTbl.StartCycle or 0

    local crouch, stand = animTbl.GetUp_Duck or 0.3, animTbl.GetUp_Stand or 0.7
    if heightLerp > 0.5 then
        cycle = Lerp((heightLerp - 0.5) / 0.5, crouch, stand)
    else
        cycle = Lerp(heightLerp / 0.5, cycle, crouch)
    end

    anim:SetCycle(cycle)
    --if IsValid(tr.Entity) then anim:SetParent(tr.Entity) end
    self.CurGetUpAnimData = animTbl

end

function ENT:ShouldGetUp()

    if self.NextGetUp > CurTime() then return false end

    local own = self:GetOwner()
    local rag = self:GetRagdoll()

    local stamina = self:GetStamina()
    local consc = self:GetConsciousness()

    if self:IsUnConsciousness() or stamina < 45 then return false end

    if self.GettingUp then
        local statusOverride = self:RunStatus("ShouldGetUp")
        if isbool(statusOverride) and not statusOverride then return false end

        local bp1 = (self.GettingUp_SyncingToOwner and self or self.GetupAnimModel):GetBonePosition(0)
        local bp2 = rag:GetBonePosition(0)
        local dist = bp1:Distance(bp2)

        if dist > 32 * math.max(1, rag.Savee_AdvRagKnockdown_ModelScale) and rag:WaterLevel() < 1 then return false end
    else
        local pos = rag:GetBonePosition(0)
        local tr = util.TraceLine({start = pos + Vector(0, 0, 5), endpos = pos - Vector(0, 0, 64 * rag.Savee_AdvRagKnockdown_ModelScale), filter = {self, own}, mask = MASK_ALL})
        
        local hasResult, cResult = runThatHook("Savee_AdvRagKnockdown_ShouldGetUp", own, self, tr)
        
        return not hasResult and (tr.Hit or rag:WaterLevel() >= 1) or cResult
    end

    return true
end

function ENT:CancelGetUp()
    local own = self:GetOwner()
    local rag = self:GetRagdoll()

    self.GettingUp = false
    self.GetupAnimModel:SetParent(rag)
    
    if own:IsNPC() then self:SetCachedVar("NPC_CanGetUpVar", false, math.Rand(1, 3), true) end
end

function ENT:RestorePlayerData()

    local own = self:GetOwner()
    if not IsValid(own) then return end

    --own:RemoveFlags(FL_DUCKING)
    local offset = self.m_vOwnViewOffset
    own:SetViewOffset(offset)
    if own:IsPlayer() then 
        ---@cast own Player
        own:SetCurrentViewOffset(self:HasKeyInput(IN_DUCK) and own:GetViewOffsetDucked() or offset)
    end
    
    own:SetCollisionBounds(self.m_vOwnCollisioBoundMin, self.m_vOwnCollisioBoundMax)
    own:SetMoveType(self.m_iOwnMoveType or MOVETYPE_STEP, true)
    own:SetCollisionGroup(self.m_iOwnCollisionGroup or COLLISION_GROUP_PLAYER)
    --own:SetSolid(self.m_iOwnSolid or SOLID_OBB)
    own:SetLightingOriginEntity(self.m_entOwnLightOrigin or NULL)

end

function ENT:OnRemove()
    if self.Removing then return end

    self.Removing = true
    if CLIENT then return end
    local rag = self:GetRagdoll()
    local own = self:GetOwner()

    self:StopMotionController()

    --print(rag)
    if IsValid(own) and not own:IsRagdoll() then

        removeKnockdownState(own)

        for ent, _ in pairs(self.OwnerModifiedEnts) do
            if not IsValid(ent) then continue end
            ent:SetOwner(own, true)
        end

        if own:IsPlayer() then
            local ea = own:EyeAngles(true)
            ea.r = 0
            own:SetEyeAngles(ea, true)
            own:ResetHull()
            timer.Simple(tickInterval, function()
                own:SetEyeAngles(ea, true) -- FAILSAFE
            end)

            local wep = own:GetWeapon("arkd_nullweapon")
            if IsValid(wep) then wep:Remove() end
        else
            own:ClearSchedule()
        end
        --print(own)

        if own:GetMoveParent(true) == rag then
            own:SetParent(nil)
            own:RemoveEffects(EF_BONEMERGE)
            own:RemoveEffects(EF_BONEMERGE_FASTCULL)
        end

        self:RestorePlayerData()

        local newPos = self.GettingUp_OwnerPos
        
        if newPos then
            own:SetPos(newPos, true)
            own:SetLocalVelocity(vector_origin, true)
            timer.Simple(tickInterval, function()
                if not IsValid(own) then return end
                own:SetPos(newPos, true)
                own:SetLocalVelocity(vector_origin, true)
            end)
        end

    end

    if IsValid(rag) then
        -- 看起来两个都有用
        --constraint.RemoveAll(rag)
        for _, const in ipairs(self.ReplacedConsts) do
            if not IsValid(const) then continue end
            const:Remove()
        end
        SafeRemoveEntityDelayed(rag, tickInterval)
    end

end

function ENT:GenerateTraceFilter()
    local own, rag = self:GetOwner(), self:GetRagdoll()
    local filter = {own, rag}

    if self.DroppedWeapon then
        filter[#filter + 1] = self.DroppedWeapon[1]
    end

    return filter
end

-- Gmos实例
local function ListConditions(npc)
	
	if(!IsValid(npc)) then return end
	
	print(npc:GetClass().." ("..npc:EntIndex()..") has conditions:")
	
	for c = 0, 100 do
	
		if(npc:HasCondition(c)) then
		
			print(npc:ConditionName(c))
			
		end
		
	end
	
end

local function checkCanPull(ent)
    return ent:IsWorld() or IsValid(ent) and (ent:CreatedByMap() and ent:GetMoveType() ~= MOVETYPE_VPHYSICS or (IsValid(ent:GetPhysicsObject()) and not ent:GetPhysicsObject():IsMotionEnabled()) or ent:IsVehicle())
end

function ENT:DoBrainDamages(di, force)

    local ct = CurTime()
    if not force and self.PreventPhysAttackTill > ct then return end

    local dmg = di:GetDamage()
    local rag = self:GetRagdoll()

    local numpObjs = rag:GetPhysicsObjectCount()
    local pObjReduce = math.max(0, numpObjs - 15)
    dmg = dmg / math.max(1, pObjReduce / 2)

    local own = self:GetOwner()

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

    local forceMul = math.Clamp(di:GetDamageForce():Length() / 3500, 0.5, 3)
    local hgMul = hitGroupMuls[hitGroup or 0]
    local dtMul = dmgTypeMuls[di:GetDamageType()]
    local stDmg = (dmg * 0.8) * (hgMul and hgMul[1] or 1) * (dtMul and dtMul[1] or 1) * forceMul * getCV("statcalc_" .. (own:IsPlayer() and "ply" or "npc") .. "_staminadmgmul", "Float")
    local csDmg = (dmg * 0.5) * (hgMul and hgMul[2] or 1) * (dtMul and dtMul[2] or 1) * forceMul * getCV("statcalc_" .. (own:IsPlayer() and "ply" or "npc") .. "_conscdmgmul", "Float")

    --print(rag:GetBoneName(bone), rag.Savee_AdvRagKnockdown_HitGroups[bone])
    local newStaminaDmg, newConscDmg = hook.Run("Savee_AdvRagKnockdown_OnBrainDamage", own, self, stDmg, csDmg, di, force)
    stDmg = newStaminaDmg or stDmg
    csDmg = newConscDmg or csDmg


    local stamina = self:GetStamina()
    stamina = stamina - stDmg

    local consc = self:GetConsciousness()
    consc = consc - csDmg


    self:SetStamina(math.max(0, stamina))
    self:SetConsciousness(math.max(0, consc))

    self.NextRegenStamina = math.max(ct, self.NextRegenStamina) + math.Clamp(dmg / 20, 0.1, 3) * forceMul
    self.NextRegenConsciousness = math.max(ct, self.NextRegenConsciousness) + math.Clamp(dmg / 10, 0.1, 5) * forceMul / 2

end

-- 给检测一个拷贝值 这样NPC就不至于报废
local function copyVec(vec)
    return vec * 1 --Vector(vec.x, vec.y, vec.z)
end

function ENT:GetOwnOBBs()
    local own = self:GetOwner()
    return copyVec(self.m_vOwnCollisioBoundMin) or own:OBBMins(), copyVec(self.m_vOwnCollisioBoundMax) or own:OBBMaxs()
end


local bound = Vector(3, 3, 3)
function ENT:Think()
    --do return end
    local ct = CurTime()

    local own = self:GetOwner()
    local rag = self:GetRagdoll()

    if CLIENT then 
        if not IsValid(rag) or not IsValid(own) then return true end

        local flOnGround = self:IsFlagSet(FL_ONGROUND)
        local nwOnGround = self:GetNW2Bool("Savee_AdvRagKnockdown_OnGround")

        if nwOnGround and not flOnGround then
            rag:AddFlags(FL_ONGROUND)
        elseif flOnGround then
            rag:RemoveFlags(FL_ONGROUND)
        end

        if own:IsPlayer() and not rag.GetPlayerColor then
            function rag:GetPlayerColor()
                return own:GetPlayerColor()
            end
            --print("?")
        end

        if rag.RenderOverride ~= self.CustomRagRenderOverride then
            rag.RenderOverride = self.CustomRagRenderOverride
        end

        return true 
    elseif not self.Initialized then
        return
    end
    if not IsValid(own) or own:Health() <= 0 or (own:IsPlayer() and not own:Alive()) then 
        self:RemoveSelf() 
        return
    end

    self:RunStatus("Think")

    local generatedFilter = self:GenerateTraceFilter()
    local pObjs = self.RagPObjs
    
    local isPly = own:IsPlayer()
    local wep = own:GetActiveWeapon()
    
    if IsValid(wep) then
        local wepHT
        wepHT = wep:GetHoldType()

        if noAimHTs[wepHT] then
            wep:SetNextPrimaryFire(ct + 0.2)
            wep:SetNextSecondaryFire(ct + 0.2)
        end
    end
    self.DI_MarkedAsTaken = {}
    
    local rag = self:GetRagdoll()
    if not IsValid(rag) then self:RemoveSelf(true) end

    local eyeatt = rag:LookupAttachment("eyes")
    if eyeatt == 0 then return end

    --local eyepos = rag:GetAttachment(eyeatt).Pos
    --local eyeang = rag:GetAttachment(eyeatt).Ang

    local aea = self:GetAimEyeAngles()
    local stamina, consc = self:GetStamina(), self:GetConsciousness()
    local unconsc = self:IsUnConsciousness(true)
    
    local mdlScale = rag.Savee_AdvRagKnockdown_ModelScale

    -- NPCNPCNPC
    if not isPly then
        ---@cast own NPC

        if not self.m_bOwnNoTarget then
            if self.PlayingDead and getCV("playdead_npc_notarget", "Bool") then
                own:AddFlags(FL_NOTARGET)
            else
                own:RemoveFlags(FL_NOTARGET)
            end
        end

        if self.PlayingDead and self.ReactionTime <= ct then
            self:PlayDeadThink(own, ct)
        elseif not self.PlayingDead then
            --print(self:GetRArmDelta())
            local curWP = own:GetCurWaypointPos()
            local goal = curWP
            if goal == vector_origin then goal = self:GetCachedVar("NPC_MoveGoal") end

            local hasGoal = self:GetCachedVar("NPC_HasMoveGoal", goal ~= vector_origin)
        
            local chance = 65
            if hasGoal and own:GetPos():Distance(goal) > 64 then
                self.Caches.NPC_LastGoalUpdate = ct --hasGoal and goal
                if curWP ~= vector_origin then
                    self:SetCachedVar("NPC_MoveGoal", curWP, 1)
                end
                self:SetCachedVar("NPC_HasMoveGoal", true, math.random(2, 4))

                local noArm = noAimHTs[IsValid(wep) and wep:GetHoldType() or ""]
                self:SetCachedVar("NPC_ShouldRHand", self:GetCachedVar("NPC_ShouldRHand", not self:GetCachedVar("NPC_ShouldRHand")), (noArm and 0.8 or 0.4) * math.Rand(0.9, 1.5))
                chance = 85
            else
                self:SetCachedVar("NPC_HasMoveGoal", false, 0.1)
            end
            -- 恢复老算法 + Scripted NPC支持
            self:SetCachedVar("NPC_CanGetUpVar", math.random(100) >= chance, math.Rand(3, 5))

            self.LowPose = hasGoal

            local target = own:GetNPCState() == NPC_STATE_SCRIPT and own:GetTarget() or own:GetEnemy()
            if IsValid(target) then
                --print(target)
                local sPos = own:GetShootPos()
                local aim = target:BodyTarget(own:GetShootPos(true)) --(target:GetPos() + target:OBBCenter() - sPos):Angle()
                aim = (aim - sPos):Angle()
                aim:Normalize()

                --aim.r = aea.r
                --aim.y = own:GetIdealYaw()
                --print(aim)
                self:SetAimEyeAngles(aim) --LerpAngle(0.5, aea, aim))
            else
                local stuff = own:EyeAngles(true)
                stuff.y = own:GetIdealYaw()
                self:SetAimEyeAngles(LerpAngle(0.5, aea, stuff))
            end

            --ListConditions(own)

            local ang = Angle(0, aea.y, 0)
            own:SetAngles(ang)

            -- 这是对npc_citizen的特别修复
            -- 250/267应该是SCHED_CITIZEN_SIT_ON_TRAIN(npc_citizen的自定义SCHED之一)
            -- 看起来V社没做针对性的检测(我不明白Assert怎么工作的, 但貌似没有终止的作用)
            if self.OwnerIsACitizen and own:GetCurrentSchedule() > LAST_SHARED_SCHEDULE then
                local wepHT = IsValid(wep) and wep:GetHoldType()
                
                own:SetSchedule(IsValid(own:GetEnemy()) and ((not wepHT or noAimHTs[wepHT]) and SCHED_RUN_FROM_ENEMY -- 滚木
                or meleeHTs[wepHT] and (own:HasCondition(COND.CAN_MELEE_ATTACK1) and SCHED_MELEE_ATTACK1 or SCHED_MOVE_TO_WEAPON_RANGE) --近战
                or (wep:Clip1() > 0 and SCHED_RANGE_ATTACK1 or SCHED_RELOAD))
                or (own:GetNPCState() <= 1 and SCHED_IDLE_STAND or SCHED_ALERT_REACT_TO_COMBAT_SOUND)) -- 远程
            end
            --own:SetSchedule(SCHED_RANGE_ATTACK1)
            --own

            --own:SetLocalAngles(ang)
            --own:SetPos(rag:GetPos() - own:OBBCenter(), true)

        end

        -- 这里是不是可以优化一下?
        if self:IsUnConsciousness() or self.PlayingDead then
            own:NextThink(ct + 0.15)

            if not self.NPCState_Unconsciousness and not own:HasCondition(COND.NPC_FREEZE) then
                self.NPCState_IsGaged = own:HasSpawnFlags(SF_NPC_GAG)
                self.NPCState_Unconsciousness = true
                self:Faint(true)

                own:SetCondition(COND.NPC_FREEZE)
            end
        elseif self.NPCState_Unconsciousness then
            if self.NPCState_IsGaged then
                self.NPCState_IsGaged = nil
            end
            self:WakeUp(true)
            own:SetCondition(COND.NPC_UNFREEZE)
            self.NPCState_Unconsciousness = nil
        end
    else
        if unconsc and not self.UnConsciousness then
            self:Faint(true)
            self.UnConsciousness = true
        elseif not unconsc and self.UnConsciousness then
            self:WakeUp(true)
            self.UnConsciousness = false
        end
    end

    -- 操作

    if (not isPly and self:GetCachedVar("NPC_CanGetUpVar") or self:HasKeyInput(IN_JUMP)) and not self.GettingUp then
        local spine2 = rag:LookupBone("ValveBiped.Bip01_Spine2") or 1
        
        local besties = {}
        local _, pitch = rag:GetBonePosition(0)
        local _, pitch2 = rag:GetBonePosition(spine2)
        pitch = Lerp(0.7, pitch.p, pitch2.p)
        for _, data in ipairs(self.AnimationTable.Getup) do
            local angData = data.Pitch or {0, 0}
            local min, max, rev = angData[1], angData[2], angData[3]
            if rev and (pitch > min and pitch < max) or not rev and (pitch < min or pitch > max) then 
                continue
            end
            besties[#besties + 1] = data
        end

        self:TryGetUp(next(besties) and besties[math.random(#besties)] or self.AnimationTable.Getup[math.random(#self.AnimationTable.Getup)])

    end

    --self:DoGrabDetection()

    -- 小东西

    local fakePly = self.FakePlyModel

    if not IsValid(fakePly) then return end
    local wep = own:GetActiveWeapon()
    local wepHT = IsValid(wep) and wep:GetHoldType() or "normal"
    --own:SetActivity((IsValid(wep) and wepHT == "shotgun") and ACT_MP_CROUCH_IDLE or ACT_MP_STAND_IDLE)
    --fakePly:SetPos(self:GetPos() + Vector(0, 0, 30))
    --local _, ang = LocalToWorld(vector_origin, own:EyeAngles(), pelvis:GetPos(), pelvis:GetAngles())
    
    --ang:RotateAroundAxis(ang:Forward(), 90)
    fakePly:SetAngles(aea)

    --fakePly:SetNoDraw(false)
    --fakePly:SetModel(own:GetModel())

    if isPly or self.UsePlayerAimAnimation then
        fakePly:SetSequence(fakePly:SelectWeightedSequence(IsValid(wep) and holdTypeActs[wepHT] or ACT_HL2MP_IDLE))
    else
        fakePly:SetSequence(own:GetSequence())
    end
    --print(own:GetActivity())
    fakePly:SetCycle(own:GetCycle())
    --fakePly:FrameAdvance()
    fakePly:SetPos(self:GetPos())

    if not isPly then
        fakePly:SetPoseParameter("aim_pitch", own:GetPoseParameter("aim_pitch") or 0)
        fakePly:SetPoseParameter("aim_yaw", own:GetPoseParameter("aim_yaw") or 0)
    end

    -- 检测

    local pelvisPos = rag:GetBonePosition(0)
    local groundTr = util.TraceHull({
        start = pelvisPos,
        endpos = pelvisPos - Vector(0, 0, 64 * mdlScale),
        filter = {rag, own},
        maxs = bound * mdlScale,
        mins = -bound * mdlScale,
    })
    local hit = groundTr.Hit
    --print(groundTr.Hit)
    local newOGS = 0
    if hit or rag:WaterLevel() >= 1 then
        newOGS = 1
    else
        if IsValid(self.LHand_Grabbing) then
            newOGS = newOGS + 0.3
        end
        if IsValid(self.RHand_Grabbing) then
            newOGS = newOGS + 0.3
        end
    end
    self.OnGroundState = math.Approach(self.OnGroundState, newOGS, hit and 0.25 or 0.1)

    local flOnGround = self:IsFlagSet(FL_ONGROUND)

    if self.OnGroundState >= 0.6 and not flOnGround then
        rag:AddFlags(FL_ONGROUND)
        self:SetNW2Bool("Savee_AdvRagKnockdown_OnGround", true)
    elseif flOnGround then
        rag:RemoveFlags(FL_ONGROUND)
        self:SetNW2Bool("Savee_AdvRagKnockdown_OnGround", false)
    end
    --print(self.OnGroundState)

    --print(hit)

    if not hit and (self.LHand_Grabbing or self.RHand_Grabbing) then
        self:SetStamina(stamina - 0.1)
        if self.NextRegenStamina - ct < 3 then
            self.NextRegenStamina = math.max(self.NextRegenStamina, ct) + 0.15
        end
    end

    if self:HasDroppedWeapon() and IsValid(self.DroppedWeapon[1]:GetOwner()) then
        self:ClearDroppedWeapon()
    end

    if self.NextRegenStamina <= ct then
        self:SetStamina(math.min(consc + 5, stamina + 2))
    elseif consc < stamina then
        self:SetStamina(consc)
    end
    if self.NextRegenConsciousness <= ct then
        self:SetConsciousness(math.min(100, consc + 2))
    end

    if not self:ShouldUseCachedVar("NearWalling") then
        local hullsize = Vector(5, 5, 5) / mdlScale
        local pos, ang = getPhysBonePosAng(pObjs, "ValveBiped.Bip01_Spine2")
        local dist = 16 * mdlScale

        local st, ed = pos, pos - ang:Right() * dist
        local tr = util.TraceHull({
            start = st,
            endpos = ed,
            mins = -hullsize,
            maxs = hullsize,
            filter = generatedFilter,
        })

        --[[debugoverlay.Box(st, -hullsize, hullsize, 0.3, Color(155, 155, 155, 155))
        debugoverlay.Box(ed, -hullsize, hullsize, 0.3, Color(155, 155, 155, 155))]]
        --print((64 - tr.HitPos:Distance(eyepos)) / 64)
        self:SetCachedVar("NearWalling", math.Clamp((dist - tr.HitPos:Distance(pos)) / dist * 2, 0, 1), 0.2)
    end

    if consc < 25 then
        self:SetAimingWeapon(false)
    end

    --print(rag:OnGround())

    -- 起身
    if self.GettingUp and not self:ShouldGetUp() then
        self:CancelGetUp()
    elseif self.GettingUp then

        local in_duck = self.GettingUp_Crouch

        local anim = self.GetupAnimModel
        
        local animData = self.CurGetUpAnimData

        --local myMdl, animMdl = self:GetModel(), animData.Model
        local cyc = anim:GetCycle()
        local recover = in_duck and animData.Recover_Duck or animData.Recover

        local inWater = rag:WaterLevel() >= 1 
        local fakeHitPos = {
            HitPos = rag:GetPos() - Vector(0, 0, 16)
        }
        --print(cyc, animData.Recover[2])

        if cyc >= recover[2] then
            local mins, maxs = self:GetOwnOBBs()
            mins.z = 0
            maxs.z = 0

            local tr = inWater and fakeHitPos or util.TraceHull({
                start = pelvisPos + Vector(0, 0, 5),
                endpos = pelvisPos - Vector(0, 0, 100),
                filter = {self, rag, own},
                mask = MASK_ALL,
                mins = mins,
                maxs = maxs,
            })

            --print(tr.Entity)

            --own:SetVelocity(Vector())
            --print(self, "我彻底起来了", own, rag)

            rag:SetVelocity(Vector())
            self:SetVelocity(Vector())
            local pos = tr.HitPos + Vector(0, 0, 0.01)
            
            if isPly then
                own:ResetHull()
                mins, maxs = own:GetHull()
                --print(maxs)
    
                if self.GettingUp_Crouch then
                    --local duckMins, duckMaxs = own:GetHullDuck()

                    --print((maxs.z - duckMaxs.z))
                    --pos.z = pos.z - (maxs.z - duckMaxs.z)
                    mins, maxs = own:GetHullDuck() --duckMins, duckMaxs
                end
            else
                mins, maxs = self:GetOwnOBBs()
            end
            local stuckTest = util.TraceHull({
                start = pos,
                endpos = pos,
                filter = {self, rag, own},
                mins = mins,
                maxs = maxs,
            })

            debugoverlay.Box(pos, mins, maxs, 3, Color(255, 0, 0, 155))

            if stuckTest.Hit then 
                pos = handleStuck(own, pos, mins, maxs)
                if not pos then self:CancelGetUp() return end
            end

            self.GettingUp_OwnerPos = pos
            self:RemoveSelf()

            return
        elseif cyc >= recover[1] and self:GetParent() == rag then

            local tr = inWater and fakeHitPos or util.TraceLine({
                start = pelvisPos + Vector(0, 0, 2),
                endpos = pelvisPos - Vector(0, 0, 100),
                filter = {rag, own}
            }, own)

            --print(self, "我快起来了", own, rag)

            local trans = wep.TranslateActivity
            local selectedACT = IsValid(wep) and actIndex[wep:GetHoldType()] or ACT_HL2MP_IDLE
            local rawACT = in_duck and ACT_MP_CROUCH_IDLE or ACT_MP_STAND_IDLE
            -- weapon_base/sh_anims.lua
            if in_duck then selectedACT = selectedACT + 3 end

            local dist = rag:GetPos():Distance(anim:GetBonePosition(0))
            if dist > 48 * math.max(1, mdlScale) then self:CancelGetUp() return end

            self:SetParent(nil)
            self:SetPos(tr.HitPos + Vector(0, 0, 0.2))
            self:SetAngles(Angle(0, aea.y, 0))
            --self:SetModel(own:GetModel())
            self:SetSequence(isPly and own:SelectWeightedSequence(isfunction(trans) and trans(wep, rawACT) or selectedACT) or own:GetSequence())
            self:SetPlaybackRate(own:GetPlaybackRate())
            self:SetCycle(own:GetCycle())
            self:SetPoseParameter("aim_pitch", own:GetPoseParameter("aim_pitch"))
            self:SetPoseParameter("aim_yaw", own:GetPoseParameter("aim_yaw"))
            self.GettingUp_SyncingToOwner = true            --self:SetNoDraw(false)
        elseif cyc >= recover[1] then
            self:SetPoseParameter("aim_pitch", own:GetPoseParameter("aim_pitch"))
            self:SetPoseParameter("aim_yaw", own:GetPoseParameter("aim_yaw"))
        end

        return

    elseif self:GetParent() ~= rag then
        --print(self, "NO DADDY STOPPPPPPPPPPP", own, rag)
        self:SetParent(rag)
    end

    -- 数据
    
    if own:GetMoveType() ~= MOVETYPE_NONE then
        self.m_iOwnMoveType = own:GetMoveType()
        own:SetMoveType(MOVETYPE_NONE, true)
    end
    if own:GetCollisionGroup() ~= CUSTOM_OWNER_COLLISIONGROUP then
        if not self.CollisionGroupChangedByPickup then
            self.m_iOwnCollisionGroup = own:GetCollisionGroup()
        else
            self.CollisionGroupChangedByPickup = false
        end
        own:SetCollisionGroup(CUSTOM_OWNER_COLLISIONGROUP)
    end
    --[[if own:GetSolid() ~= SOLID_NONE then
        self.m_iOwnSolid = own:GetSolid()
        own:SetSolid(SOLID_NONE)
    end]]
    if own:GetLightingOriginEntity() ~= rag then
        self.m_entOwnLightOrigin = own:GetLightingOriginEntity()
        own:SetLightingOriginEntity(rag)
    end

    if self.NextBroadcastNWEntity <= ct then
        self.NextBroadcastNWEntity = ct + 2
        own:SetNW2Entity("Savee_AdvRagKnockdown_Controller", self)
        rag:SetNW2Entity("Savee_AdvRagKnockdown_Controller", self)
    end

    -- 杂

    if isPly then
        own:SetCurrentViewOffset(vector_origin)
        own:SetViewOffset(vector_origin)
        --own:SetViewOffsetCro(vector_origin)
    --else
    end

    --own:SetLocalPos(vector_origin)
    --own:SetPos(vector_origin)
    --own:SetLocalPos(Vector(18, 0, -3))
    --local hitpos = own:GetEyeTrace().HitPos
    self:NextThink(ct + 0.1)
    return true

end

-- sent_ragknockdown_knockdown.lua 但优化更好
---@param own NPC
function ENT:PlayDeadThink(own, ct)
    local enemyInSight, timeLimit = false, getCV("playdead_npc_deployattack_timer", "Float")
    local allies = 0
    for _, enemy in ipairs(own:GetKnownEnemies()) do
        if own:IsLineOfSightClear(enemy) or (ct - own:GetEnemyLastTimeSeen(enemy) <= timeLimit) then enemyInSight = true break end
	end

    for _, ent in ipairs(ents.FindInSphere(self:GetPos(), getCV("playdead_npc_allydist", "Int"))) do
        --if ent:IsNPC() then print(own:Disposition(ent), D_LI) end
        if not IsValid(ent) or ent == own or (ent:IsPlayer() and GetConVar("ai_ignoreplayers"):GetBool()) or own:Disposition(ent) ~= D_LI then continue end
        
        local ctrl = getController(ent)
        if IsValid(ctrl) and ctrl.PlayingDead then continue end

        allies = allies + 1
    end
    --print(allies, getCV("playdead_npc_allyamnt", "Int"))
    self.PlayingDead = allies < getCV("playdead_npc_allyamnt", "Int") and enemyInSight

    local wep = own:GetActiveWeapon()
    if IsValid(wep) then wep:SetNextPrimaryFire(ct + 1) end

end

function ENT:IsUnConsciousness(real)
    local consc = self:GetConsciousness()
    return consc < (real and 25 or 45)
end

-- 傻逼代码
function ENT:Faint(codeOnly)
    local own = self:GetOwner()
    if not IsValid(own) then return end
    local ct = CurTime()
    local isPly = own:IsPlayer()

    local unconsc = self:IsUnConsciousness(true)
    if not codeOnly and not unconsc then
        self:SetConsciousness(0)
        self.NextRegenConsciousness = ct + 5
    elseif not unconsc then
        return
    end
    if getCVPrefixedAlt("dropweapon", "chance_coma", "Float", isPly) > math.Rand(0, 1) then
        self:CreateDroppedWeapon()
    end
end
function ENT:WakeUp(codeOnly)
    local ct = CurTime()
    local unconsc = self:IsUnConsciousness(true)
    if not codeOnly and unconsc then
        self:SetConsciousness(25)
        self.NextRegenConsciousness = ct + 5
    elseif unconsc then
        return
    end

    self:ClearDroppedWeapon(true)
end

-- lua_run Savee_AdvRagKnockdown_GetController(Entity(1)):CreateDroppedWeapon()

-- 创建掉落的武器
function ENT:CreateDroppedWeapon()
    if not getCV("dropweapon_enabled", "Bool") then return end

    local own = self:GetOwner()
    if not IsValid(own) then return end
    local isPly = own:IsPlayer()

    if not getCVPrefixed("dropweapon_enabled", "Bool", isPly) then return end

    local wep = own:GetActiveWeapon()
    if not IsValid(wep) or (wep:IsScripted() and not wep:Holster()) then return end
    if noAimHTs[wep:GetHoldType()] then return end -- 小伙决心抛弃自己双臂
    local rag = self:GetRagdoll()
    local pObjs = self.RagPObjs
    local pObjData = pObjs["ValveBiped.Bip01_R_Hand"]

    local pObj = wep:GetPhysicsObject()
    pObj = (IsValid(pObj) and pObj or wep)

    own:DropWeapon(wep, nil, pObj:GetVelocity())

    local ragPObj = pObjData.pObj
    if not IsValid(ragPObj) then ragPObj = rag:GetPhysicsObjectNum(5) end

    local pos, ang
    if not IsValid(ragPObj) then
        pos, ang = getBoneMatrixPosAng(rag, rag:LookupBone("ValveBiped.Bip01_R_Hand") or 11)
    else
        pos, ang = ragPObj:GetPos(), ragPObj:GetAngles()
    end

    local pos2, ang2, handpos, handang = pObj:GetPos(), pObj:GetAngles(), getBoneMatrixPosAng(wep, wep:LookupBone("ValveBiped.Bip01_R_Hand") or 1)
    --print(pos, pos2, handpos, ang, ang2)
    pos2, ang2 = WorldToLocal(pos2, ang2, handpos, handang)
    pos, ang = LocalToWorld(pos2, ang2, pos, ang)

    pObj:SetPos(pos)
    pObj:SetAngles(ang)

    local weld = constraint.Weld(wep, rag, 0, pObjData.id or 5, getCVPrefixedAlt("dropweapon", "holdstrength", "Float", isPly), true)
    if IsValid(weld) then
        self.DroppedWeapon = {wep, weld}
        if getCVPrefixedAlt("dropweapon", "fulldropchance", "Float", isPly) > math.Rand(0, 1) then weld:Remove() end
    end

    if not own:IsPlayer() then return end
    own:Give("arkd_nullweapon")
    own:SelectWeapon("arkd_nullweapon")
end
function ENT:HasDroppedWeapon()
    local data = self.DroppedWeapon
    if not data then return false end
    if not IsValid(data[1]) then self:ClearDroppedWeapon() return false end
    return true 
end

-- 清除掉落的武器
---@param pickup bool? 是否捡起武器
function ENT:ClearDroppedWeapon(pickup)
    local own = self:GetOwner()
    local data = self.DroppedWeapon
    if not IsValid(own) or not data then return end
    local rag = self:GetRagdoll()

    local wep, weld = data[1], data[2]
    local welded = IsValid(weld)
    if welded then
        weld:Remove()
    end

    if pickup and not IsValid(wep:GetOwner()) and (welded or (own:IsNPC() and wep:GetPos():Distance(rag:GetPos()) <= getCV("dropweapon_npc_pickupdist", "Float"))) then
        own:PickupWeapon(wep)
        own:SelectWeapon(wep:GetClass())
    end

    self.DroppedWeapon = nil
end

-- 使用更数学(和更昂贵)的手段生成NPC抓握地点
-- 依旧老朋友余弦定理, 再加个正弦定理
---@param armPos Vector 需要使用的Upperarm根骨Pos
function ENT:GenerateNPCGrabbingPos(armPos)
    if not armPos then ErrorNoHalt("牢大, 我胳膊呢? \n") print(debug.Trace()) return end

    ---@type NPC
    local own = self:GetOwner()
    local rag = self:GetRagdoll()
    --if not IsValid(own) or not own:IsNPC() then return end -- 你是傻逼吗?

    local mdlScale = rag.Savee_AdvRagKnockdown_ModelScale
    local armlen = 22 * mdlScale
    
    local nextPos = self:GetCachedVar("NPC_MoveGoal")
    local dist = armPos:Distance(nextPos)
    debugoverlay.Box(nextPos + Vector(0, 0, 5) , -bound, bound, 0.2, Color(57, 197, 192))
    if dist <= armlen then
        return nextPos + Vector(0, 0, 5) 
    end

    local groundPos = util.QuickTrace(armPos, Vector(0, 0, -armlen), rag).HitPos
    
    local height, distGround = math.abs((armPos - groundPos).z), groundPos:Distance(nextPos)
    --print(height)
    
    local assistRad = math.acos(
        math.Clamp((height ^ 2 + distGround ^ 2 - dist ^ 2) / (2 * height * distGround), -1, 1)
    )
    local fuckingCircle = armlen / math.sin(assistRad)
    local anotherRad = math.asin(math.Clamp(height / fuckingCircle, -1, 1))

    -- 这是最后要求的角
    -- 应该会有什么其它东西帮忙
    local final = 180 - math.deg(anotherRad) - math.deg(assistRad)
    local y = (nextPos - own:EyePos()):Angle()
    y = (y - (nextPos - armPos):Angle()).y

    local aea = self:GetAimEyeAngles()

    --print(final, math.deg(anotherRad), math.deg(assistRad))
    local _, ang = LocalToWorld(vector_origin, Angle(180 - final, -y, 0), armPos, aea)
    debugoverlay.BoxAngles(armPos, vector_origin, Vector(0, 0, armlen), ang, 0.2, Color(57, 197, 192))

    local tr = util.QuickTrace(armPos, ang:Up() * armlen, rag)
    local finalPos = tr.HitPos - Vector(0, 0, 1)
    debugoverlay.Box(finalPos , -bound, bound, 0.2, Color(57, 197, 192))
    --print(tr.Entity)

    return finalPos
end

-- 计算LArmDelta和RArmDelta
function ENT:CalcArmDeltas(isPly, wepHT, isMeleeHT, eyepos)
    local ct = CurTime()
    local own = self:GetOwner()
    local rag = self:GetRagdoll()

    local lArmDeltaMax = 1
    local rArmDeltaMax = 1
    local oldLArm = self:GetLArmDelta()
    local oldRArm = self:GetRArmDelta()

    if self:GetAimingWeapon() then
        local aea = self:GetAimEyeAngles()

        local fakePly = self.FakePlyModel

        local ragHeadPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_Head1")
        --local ragLUArmPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_L_UpperArm")
        --local ragRUArmPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_R_UpperArm")
        --local ragLFArmPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_L_Forearm")
        --local ragRFArmPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_R_Forearm")
        local animHeadPos = fakePly:GetBonePosition(fakePly:LookupBone("ValveBiped.Bip01_Head1") or 0)
        local animLHandPos, animLHandAng = fakePly:GetBonePosition(fakePly:LookupBone("ValveBiped.Bip01_L_Hand") or fakePly:LookupBone("ValveBiped.Bip01_L_Forearm") or 0)
        local animRHandPos, animRHandAng = fakePly:GetBonePosition(fakePly:LookupBone("ValveBiped.Bip01_R_Hand") or fakePly:LookupBone("ValveBiped.Bip01_R_Forearm") or 0)

        local _, faceAng = LocalToWorld(vector_origin, Angle(-90, 0, 90), vector_origin, aea)
        local lhToLocalPos, lhToLocalAng = WorldToLocal(animLHandPos, animLHandAng, animRHandPos, animRHandAng)
        local rhToLocalPos, rhToLocalAng = WorldToLocal(animRHandPos, animRHandAng, animHeadPos, faceAng)
        _, faceAng = LocalToWorld(vector_origin, Angle(-90, 0, 90), vector_origin, aea)

        rhToLocalPos, rhToLocalAng = LocalToWorld(rhToLocalPos, rhToLocalAng, ragHeadPos, faceAng)

        -- RArm
        local dot = 1
        local pobjPos, pobjDir = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_R_Hand")
        pobjDir = pobjDir:Forward()

        if not isMeleeHT and not doOriginalHTs[wepHT] then
            -- 歪打正着
            local wepDelta = (aimPosDelta[wepHT] or twoArmAimDelta)
            local delta = aea:Forward() * wepDelta.x * (isPly and 1 or deltaedHT[wepHT] and 1.2 or 1.5) + aea:Right() * wepDelta.y * (isPly and 1 or wepDelta == twoArmAimDelta and 2 or 1) + aea:Up() * wepDelta.z
            rhToLocalPos = eyepos + delta

            if self.RArmDelta_DontUseDotsTill <= ct then
                local _, rHandFaceAng = LocalToWorld(vector_origin, Angle(5, 0, 180), vector_origin, aea)
                
                rHandFaceAng = LerpAngle(0.6, rhToLocalAng, rHandFaceAng)
                lhToLocalPos, lhToLocalAng = LocalToWorld(lhToLocalPos, lhToLocalAng, rhToLocalPos, rHandFaceAng)
                local _, rHandFaceAng = LocalToWorld(vector_origin, Angle(5, 0, 180), vector_origin, aea)

                dot = math.abs(math.min(1, pobjDir:Dot(rHandFaceAng:Forward()) * (isPly and 1 or 1.1)))

            end

            rArmDeltaMax = math.min(dot, 1 - math.max(0, pobjPos:Distance(rhToLocalPos) - 10) / 5)
        else
            local ragLUArmPos, ragLUArmAng = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_L_UpperArm")
            local animLUArmPos, animLUArmAng = fakePly:GetBonePosition(fakePly:LookupBone("ValveBiped.Bip01_L_Upperarm") or 0)
            local wtlPos = WorldToLocal(animLHandPos, angle_zero, animLUArmPos, animLUArmAng)
            lhToLocalPos = LocalToWorld(wtlPos, angle_zero, ragLUArmPos, ragLUArmAng)
        end


        --print(rArmDeltaMax, dot, 1 - math.max(0, pobjPos:Distance(rhToLocalPos) - 10) / 5, self.RArmDelta_DontUseDotsTill < ct )

        -- LArm
        pobjPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_L_Hand")
        --print(math.max(0, pobjPos:Distance(lhToLocalPos) - 10) / 10)
        lArmDeltaMax = IsValid(self.LHand_Grabbing) and 0 or 1 - math.max(0, pobjPos:Distance(lhToLocalPos) - 10) / 10
        --print(1 - math.max(0, pobjPos:Distance(lhToLocalPos) - 15) / 10)
        rArmDeltaMax = Lerp(rArmDeltaMax + 0.15, 1, 0) -- 有人忘了基本数学, -9^2=81
        lArmDeltaMax = Lerp(lArmDeltaMax + 0.25, 1, 0)

    end

    --print(rArmDeltaMax)
    --print(lArmDeltaMax)
    if self.NextSetRArmDelta <= ct then

        local finalVar = math.Approach(oldRArm, rArmDeltaMax, 0.35)

        --print(finalVar, oldRArm, rArmDeltaMax, finalVar ~= 0)
        self.CanSetRArmDelta = finalVar <= 0
        if oldRArm == 0 and self.CanSetRArmDelta then
            self.NextSetRArmDelta = ct + 0.15
        else
            --print(finalVar)
            self:SetRArmDelta(finalVar)
        end

    end

    local caches = self.Caches
    local npc_shouldMove = caches.NPC_HasMoveGoal and not blackListedSCHED[own:GetCurrentSchedule()]
    local in_forward = not isPly and npc_shouldMove or self:HasKeyInput(IN_FORWARD)
    if not in_forward and self.NextSetLArmDelta <= ct then

        local finalVar = math.Approach(oldLArm, lArmDeltaMax, 0.2)

        --print(finalVar, oldLArm, lArmDeltaMax)
        self.CanSetLArmDelta = finalVar <= 0
        if oldLArm == 0 and self.CanSetLArmDelta then
            self.NextSetLArmDelta = ct + 0.25
            --print(1)
        else
            --print(finalVar)
            self:SetLArmDelta(finalVar)
        end

    end

end

local shadowDatas = {
    --"maxspeed",
    "maxangular",
}
local shadowDampDatas = {
    "maxspeeddamp",
    "maxangulardamp",
}

local legDelta = 25

-- 这样你就不必来来回回

local deltamul = getCV("performance_luacode_deltamul", "Float")

-- ANTI "more than 60 upvalues"
local shadowCtrl_torso = {
    ang = 225,
    angdamp = 165,
    spd = 0,
    spddamp = 0,
    dampfactor = 1,
    delta = isSP and 0.07 or 0.1,
}
local shadowCtrl_head = {
    ang = 30,
    angdamp = 30,
    spd = 0,
    spddamp = 0,
    dampfactor = 1,
    delta = 0.1,
}
local shadowCtrl_hand = {
    ang = 350,
    angdamp = 250,
    spd = 20,
    spddamp = 0,
    dampfactor = 0.8,
    delta = 0.08,
}
local shadowCtrl_handaim = {
    ang = 225,
    angdamp = 250,
    spd = 20,
    spddamp = 0,
    dampfactor = 1, --我下次要是再发现你忘了这个东西 我就把你草死(恼)
    delta = "DT",
}
local shadowCtrl_armaim = {
    ang = 525,
    angdamp = 880,
    spd = 20,
    spddamp = 0,
    dampfactor = 0.8,
    delta = 0.4,
}
local shadowCtrl_pelvis = {
    ang = 50,
    angdamp = 10,
    spd = 0,
    spddamp = 0,
    dampfactor = 0.8,
    delta = 0.15,
}
local shadowCtrl_leg = {
    ang = 10,
    angdamp = 25,
    spd = 0,
    spddamp = 0,
    dampfactor = 0.5,
    delta = 0.2,
}

--local torsomovespd, torsomovespddamp, torsomovespddelta = 450, 450, 0.2

shadowCtrl_torso.delta = shadowCtrl_torso.delta * deltamul
shadowCtrl_head.delta = shadowCtrl_head.delta * deltamul
shadowCtrl_hand.delta = shadowCtrl_hand.delta * deltamul
--shadowCtrl_handaim.delta = shadowCtrl_handaim.delta * deltamul
shadowCtrl_armaim.delta = shadowCtrl_armaim.delta * deltamul
shadowCtrl_pelvis.delta = shadowCtrl_pelvis.delta * deltamul
shadowCtrl_leg.delta = shadowCtrl_leg.delta * deltamul

-- 为了避免强奸你的性能 我们制作了一个Tick 用以执行那些*不得不*每Tick执行的操作
-- 快感谢Tick吧
-- ZCity没解决布娃娃抽风乱动的bug, 所以这里就那样 -- 2026/10/18: 疑似(99%)没用PhysicsSimulate导致
-- 我力竭了
-- 2026/7/5: 甚至分离了更多东西, 希望能优化性能
function ENT:DealWithAnims(isPly, aimingWeapon, noArm, wepHT, isMeleeHT)

    if CLIENT or not self.Initialized then return end

    --print("1")
    --print(self:GetAimingWeapon())

    --local npcForceMul = 1

    local ct = CurTime()

    --self:SetAimEyeAngles(Angle())

    ---@type Entity
    local own = self:GetOwner()
    ---@type Entity
    local rag = self:GetRagdoll()

    local wep = own:GetActiveWeapon()

    --cloneAtoB(own, rag, true)
    --rag:SetFriction(10)

    --print(rag:GetVelocity())
    local mdlScale = rag.Savee_AdvRagKnockdown_ModelScale

    local caches = self.Caches
    local npc_shouldMove = caches.NPC_HasMoveGoal

    --local av = own:GetAimVector()
    local aea = self:GetAimEyeAngles()
    --print(own:GetGoalPos())

    local in_forward = not isPly and npc_shouldMove or self:HasKeyInput(IN_FORWARD)
    --local in_back = self:HasKeyInput(IN_BACK)
    local in_duck = self:HasKeyInput(IN_DUCK)

    if self.GettingUp then
        local oldState = self.GettingUp_Crouch
        if oldState ~= in_duck then
            local anim = self.GetupAnimModel
            local animData = self.CurGetUpAnimData

            local cyc = anim:GetCycle()
            local recover = in_duck and animData.Recover_Duck or animData.Recover

            anim:SetCycle(math.min(cyc, recover[1]))

            local sync = cyc >= recover[1]
            self.GettingUp_SyncingToOwner = sync

            if sync then
                local trans = wep.TranslateActivity
                local selectedACT = IsValid(wep) and actIndex[wep:GetHoldType()] or ACT_HL2MP_IDLE
                local rawACT = in_duck and ACT_MP_CROUCH_IDLE or ACT_MP_STAND_IDLE
    
                if in_duck then selectedACT = selectedACT + 3 end

                self:SetSequence(own:SelectWeightedSequence(isfunction(trans) and trans(wep, rawACT) or selectedACT))
            end
        end
        self.GettingUp_Crouch = in_duck
        
        in_duck = false
    end

    local pObjs = self.RagPObjs
    local shadowCtrls = {}

    if not next(pObjs) then return end
    if not pObjs["ValveBiped.Bip01_Spine2"] then pObjs["ValveBiped.Bip01_Spine2"] = pObjs["ValveBiped.Bip01_Spine1"] end

    if not pObjs["ValveBiped.Bip01_Spine2"] then 
        self:RemoveSelf() 
        error("Model not supported: " .. own:GetModel() .. "\nMake sure the model have a physobj on ValveBiped.Bip01_Spine2/ValveBiped.Bip01_Spine1!")
    end

    -- PhysicsObject在ISleep状态下会草飞你的PhysicsSimulate
    rag:GetPhysicsObject():Wake()
    if self:RunStatus("DoAnimationSystem", pObjs, shadowCtrls) then return end

    
    ---@type PhysObj
    local torso = pObjs["ValveBiped.Bip01_Spine2"].pObj

    local eyeatt = rag:LookupAttachment("eyes")
    local eyepos = own:EyePos()
    local eyeang = own:EyeAngles()
    if eyeatt ~= 0 then
        eyepos = rag:GetAttachment(eyeatt).Pos
        eyeang = rag:GetAttachment(eyeatt).Ang        
    end

    local torsoUseMass = true
    local headUseMass = true
    local handUseMass = true
    local handAimUseMass = true
    local pelvisUseMass = false
    local legUseMass = true
    -- "战术姿态" ..?
    if in_duck then

        
        --local shadowCtrl_pelvis.ang = aea --Angle(pelvis:GetAngles().p, aea.y, aea.r)

        --local mass = pelvis:GetMass()
        --pelvis:EnableMotion(false)
        
        local angFace = Angle(0, 90, 0)
    
        shadowCtrls["ValveBiped.Bip01_Pelvis"] = {
            angle = angFace,
            maxspeed = shadowCtrl_pelvis.spd,
            maxspeeddamp = shadowCtrl_pelvis.spddamp,
            maxangular = shadowCtrl_pelvis.ang,
            maxangulardamp = shadowCtrl_pelvis.angdamp,
            dampfactor = shadowCtrl_pelvis.dampfactor,
            delta = shadowCtrl_pelvis.delta,
            addMass = pelvisUseMass,
        }
        local _, lLeg = LocalToWorld(vector_origin, Angle(-45, -90 + legDelta, -90), vector_origin, angFace)
        local _, rLeg = LocalToWorld(vector_origin, Angle(-45, -90 - legDelta, -90), vector_origin, angFace)
        shadowCtrls["ValveBiped.Bip01_L_Thigh"] = {
            angle = lLeg,
            maxspeed = shadowCtrl_leg.spd,
            maxspeeddamp = shadowCtrl_leg.spddamp,
            maxangular = shadowCtrl_leg.ang,
            maxangulardamp = shadowCtrl_leg.angdamp,
            dampfactor = shadowCtrl_leg.dampfactor,
            delta = shadowCtrl_leg.delta,
            addMass = legUseMass,
        }
        shadowCtrls["ValveBiped.Bip01_R_Thigh"] = {
            angle = rLeg,
            maxspeed = shadowCtrl_leg.spd,
            maxspeeddamp = shadowCtrl_leg.spddamp,
            maxangular = shadowCtrl_leg.ang,
            maxangulardamp = shadowCtrl_leg.angdamp,
            dampfactor = shadowCtrl_leg.dampfactor,
            delta = shadowCtrl_leg.delta,
            addMass = legUseMass,
        }
        _, lLeg = LocalToWorld(vector_origin, Angle(0, 120, 0), vector_origin, lLeg)
        _, rLeg = LocalToWorld(vector_origin, Angle(0, 120, 0), vector_origin, rLeg)
        shadowCtrls["ValveBiped.Bip01_L_Calf"] = {
            angle = lLeg,
            maxspeed = shadowCtrl_leg.spd,
            maxspeeddamp = shadowCtrl_leg.spddamp,
            maxangular = shadowCtrl_leg.ang,
            maxangulardamp = shadowCtrl_leg.angdamp,
            dampfactor = shadowCtrl_leg.dampfactor,
            delta = shadowCtrl_leg.delta,
            addMass = legUseMass,
        }
        shadowCtrls["ValveBiped.Bip01_R_Calf"] = {
            angle = rLeg,
            maxspeed = shadowCtrl_leg.spd,
            maxspeeddamp = shadowCtrl_leg.spddamp,
            maxangular = shadowCtrl_leg.ang,
            maxangulardamp = shadowCtrl_leg.angdamp,
            dampfactor = shadowCtrl_leg.dampfactor,
            delta = shadowCtrl_leg.delta,
            addMass = legUseMass,
        }
        
    end

    -- Ragdoll CTRLs
    --print(wep:StillWaiting())

    local fakePly = self.FakePlyModel

    if not IsValid(fakePly) then return end

    local ragHeadPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_Head1")
    local ragLUArmPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_L_UpperArm")
    local ragRUArmPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_R_UpperArm")
    local ragLFArmPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_L_Forearm")
    local ragRFArmPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_R_Forearm")
    local ragLHandPos, ragRHandPos = getBoneMatrixPosAng(rag, "ValveBiped.Bip01_L_Hand"), getBoneMatrixPosAng(rag, "ValveBiped.Bip01_R_Hand")
    local animHeadPos = fakePly:GetBonePosition(fakePly:LookupBone("ValveBiped.Bip01_Head1") or 0)
    local animLHandPos, animLHandAng = fakePly:GetBonePosition(fakePly:LookupBone("ValveBiped.Bip01_L_Hand") or fakePly:LookupBone("ValveBiped.Bip01_L_Forearm") or 0)
    local animRHandPos, animRHandAng = fakePly:GetBonePosition(fakePly:LookupBone("ValveBiped.Bip01_R_Hand") or fakePly:LookupBone("ValveBiped.Bip01_R_Forearm") or 0)

    local nearwalling = self:GetCachedVar("NearWalling")
    local nearwallMul = (1 - nearwalling)

    local torsoAng = torso:GetAngles()
    _, torsoAng = LocalToWorld(vector_origin, Angle(0, 90, 90), vector_origin, torsoAng)
    local exRotate = torsoAng.r
    
    local var = 50 + 25 * nearwalling

    if aimingWeapon and not noArm then

        if self:HasDroppedWeapon() then self:ClearDroppedWeapon(true) end
        own:SetAbsVelocity(rag:GetVelocity(), true)

        local pos, ang = getPhysBonePosAng(pObjs, "ValveBiped.Bip01_R_Hand")

        pos, ang = LocalToWorld(Vector(8, 0, -3), Angle(), pos, ang)
        
        local target = fakePly --blacklistedVM[own:GetViewModel():GetModel()] and self or fakePly
        --local angDelta = Angle(-10, 0, 50)

        --print(own:EyeAngles())

        local angFace = Angle(-90, -90, 180)
        local angFaceTorso = Angle(-90, -90, 0)

        --print
        --print(torso)
        shadowCtrls["ValveBiped.Bip01_Spine2"] = {
            --secondstoarrive = 0.01,
            
            angle = angFaceTorso,
            maxspeed = shadowCtrl_torso.spd,
            maxspeeddamp = shadowCtrl_torso.spddamp,
            maxangular = shadowCtrl_torso.ang,
            maxangulardamp = shadowCtrl_torso.angdamp,
            dampfactor = shadowCtrl_torso.dampfactor,
            delta = shadowCtrl_torso.delta,
            addMass = torsoUseMass,
        }
        shadowCtrls["ValveBiped.Bip01_Head1"] = {
            --secondstoarrive = 0.15,
            
            angle = angFace,
            maxspeed = shadowCtrl_head.spd,
            maxspeeddamp = shadowCtrl_head.spddamp,
            maxangular = shadowCtrl_head.ang,
            maxangulardamp = shadowCtrl_head.angdamp,
            dampfactor = shadowCtrl_head.dampfactor,
            delta = shadowCtrl_head.delta,
            addMass = headUseMass,
        }

        --[[local torsoPos, shadowCtrl_torso.ang = torso:GetPos(), torso:GetAngles()
        --[[local torsoWalling = util.TraceHull({
            start = torsoPos,
            endpos = torsoPos + shadowCtrl_torso.ang:Right() * 8 + shadowCtrl_torso.ang:Forward() * 2,
            filter = own,
            mins = -bound,
            maxs = bound,
        }).Hit]]
        --print(torsoWalling)
        --debugoverlay.Box(torsoPos + shadowCtrl_torso.ang:Right() * 5 + shadowCtrl_torso.ang:Forward() * 3, -bound, bound, 0.1, Color(155, 155, 155, 155))
        local larmWalling = util.TraceHull({
            start = ragLFArmPos,
            endpos = ragLFArmPos,
            filter = own,
            mins = -bound,
            maxs = bound,
        }).Hit
        local rarmWalling = util.TraceHull({
            start = ragRFArmPos,
            endpos = ragRFArmPos,
            filter = own,
            mins = -bound,
            maxs = bound,
        }).Hit
        
        -- armBones
        -- 手臂

        local nonFirearm = doOriginalHTs[wepHT]

        --print(nonFirearm)

        local lArmDeltaMax = 1
        if nonFirearm then
            for bName, data in pairs(originalAnimBones) do
            
                --local i = rag:TranslateBoneToPhysBone(rag:LookupBone(bName))
            
                ---@type PhysObj
                local pObj = pObjs[bName].pObj
                if not IsValid(pObj) then continue end
            
                --print(1)
            
                --local forceMul = data.forceMul
                --local dampForceMul = data.dampForceMul or 1
                --local deltaAng = data.deltaAng
            
                --local fm = math.min(0.1, tickInterval * pObj:GetMass())
            
                --pObj:ApplyTorqueCenter(-pObj:GetAngleVelocity() * fm)
                --pObj:ApplyForceCenter(-pObj:GetVelocity() * fm)
                --pObj:SetAngleVelocity(vector_origin)
            
                --forceMul = forceMul * 10
            
                local bI = target:LookupBone(bName)
                if bName == "ValveBiped.Bip01_L_UpperArm" and larmWalling then 
                    continue
                elseif bName == "ValveBiped.Bip01_R_UpperArm" and rarmWalling then
                    continue
                end
--      
                if not bI then continue end
                --print(i, bI, bName)
            
                --local mtx = target:GetBoneMatrix(bI)
                --if not mtx then continue end
            
                local pos, ang = target:GetBonePosition(bI) --mtx:GetTranslation(), mtx:GetAngles()
            
                --pos, ang = LocalToWorld(vector_origin, deltaAng, pos, ang)
                --pos, ang = LocalToWorld(pos, ang, own:EyePos(), own:EyeAngles())
            
                --local mass = pObj:GetMass()
                --pObj:Wake()
                --pObj:EnableMotion(true)
                --pObj:EnableCollisions(false)
                --local equal = ang:IsEqualTol(pObj:GetAngles(), 125)

                --[[local htAng = aimPosDelta[wepHT][bName]
                --print(bName, htAng)
                if htAng then
                    _, htAng = LocalToWorld(vector_origin, htAng, vector_origin, aea)
                end]]
                shadowCtrls[bName] = {
                    --secondstoarrive = 0.05,
                    pos = pos,
                    angle = ang,
                    maxspeed = 0,
                    maxspeeddamp = 0,
                    maxangular = (data.Arm and shadowCtrl_armaim.ang or shadowCtrl_torso.ang),
                    maxangulardamp = (data.Arm and shadowCtrl_armaim.ang or shadowCtrl_torso.angdamp),
                    dampfactor = 0.8,
                    delta = shadowCtrl_armaim.delta,
                    noCorrection = true,
                }
                --print(pos)
                --pObj:SetDamping(10000000, 1000000)
                --if not nonFirearm or (not lArmDeltaBones[bName] and not rArmDeltaBones[bName]) then continue end
            
                --local pobjDir = pObj:GetAngles():Forward()
                --local dot = pobjDir:Dot(ang:Forward())
                --print(bName, dot)
                --[[if lArmDeltaBones[bName] then
                    lArmDeltaMax = math.min(lArmDeltaMax, dot)
                else
                    rArmDeltaMax = math.min(rArmDeltaMax, dot)
                end]]
                --print(d)
            
            
            end
        end
        -- Sonic.EXE The Distaster 2D Remake.jpg
        -- I mean, 这不灾难吗?
        -- UNABLE: 懒得整 --整理这里
        if not nonFirearm then

            local _, faceAng = LocalToWorld(vector_origin, Angle(-90, 0, 90), vector_origin, aea)
            local lhToLocalPos, lhToLocalAng = WorldToLocal(animLHandPos, animLHandAng, animRHandPos, animRHandAng)
            local rhToLocalPos, rhToLocalAng = WorldToLocal(animRHandPos, animRHandAng, animHeadPos, faceAng)
            _, faceAng = LocalToWorld(vector_origin, Angle(-90, 0, 90), vector_origin, aea)
            --lhToLocalPos, lhToLocalAng = LocalToWorld(lhToLocalPos, lhToLocalAng, rhandpos, rhandang)
            -- 需要检测区分下文
            rhToLocalPos, rhToLocalAng = LocalToWorld(rhToLocalPos, rhToLocalAng, ragHeadPos, faceAng)

            if not isMeleeHT then
                -- 歪打正着
                local wepDelta = (aimPosDelta[wepHT] or twoArmAimDelta)
                local delta = aea:Forward() * wepDelta.x * (isPly and 1 or deltaedHT[wepHT] and 1.2 or 1.5) + aea:Right() * wepDelta.y * (isPly and 1 or wepDelta == twoArmAimDelta and 2 or 1) + aea:Up() * wepDelta.z
                --delta = delta * mdlScale
                rhToLocalPos = eyepos + delta
                --rhToLocalPos = eyepos + aea:Forward() * wepDelta.x + aea:Right() * wepDelta.y + aea:Up() * wepDelta.z
            end
            --rhToLocalPos = rhToLocalPos + aea:Up() * 5
            local _, rHandFaceAng = LocalToWorld(vector_origin, Angle(5, 0, 180), vector_origin, aea)
            
            rHandFaceAng = LerpAngle(0.6, rhToLocalAng, rHandFaceAng)
            lhToLocalPos, lhToLocalAng = LocalToWorld(lhToLocalPos, lhToLocalAng, rhToLocalPos, rHandFaceAng)


            -- speeddamp是他妈一坨屎, 这就是为什么我们要做100%橙汁(?????)啊不对角度运算
            local angLUpperArm, angLForeArm = calcBasicArmIK(ragLUArmPos, lhToLocalPos, var + exRotate, Angle(0, 0, -90), aea, own)
            local angRUpperArm, angRForeArm = calcBasicArmIK(ragRUArmPos, rhToLocalPos, -var + exRotate, Angle(0, 0, -90), aea, own)

            shadowCtrls["ValveBiped.Bip01_L_UpperArm"] = {
                --secondstoarrive = tickInterval / 10,
                angle = angLUpperArm,
                maxspeed = 0,
                maxspeeddamp = 0,
                maxangular = shadowCtrl_armaim.ang * (larmWalling and 0 or 1),
                maxangulardamp = shadowCtrl_armaim.angdamp,
                dampfactor = shadowCtrl_armaim.dampfactor,
                delta = shadowCtrl_armaim.delta,
                addMass = handAimUseMass,
            }
            shadowCtrls["ValveBiped.Bip01_L_Forearm"] = {
                --secondstoarrive = tickInterval / 10,
                angle = angLForeArm,
                maxspeed = 0,
                maxspeeddamp = 0,
                maxangular = shadowCtrl_armaim.ang,
                maxangulardamp = shadowCtrl_armaim.angdamp,
                dampfactor = shadowCtrl_armaim.dampfactor,
                delta = shadowCtrl_armaim.delta,
                addMass = handAimUseMass,
            }
            shadowCtrls["ValveBiped.Bip01_R_UpperArm"] = {
                --secondstoarrive = tickInterval / 10,
                angle = angRUpperArm,
                maxspeed = 0,
                maxspeeddamp = 0,
                maxangular = shadowCtrl_armaim.ang * (rarmWalling and 0 or 1),
                maxangulardamp = shadowCtrl_armaim.angdamp,
                dampfactor = shadowCtrl_armaim.dampfactor,
                delta = shadowCtrl_armaim.delta,
                addMass = handAimUseMass,
            }
            shadowCtrls["ValveBiped.Bip01_R_Forearm"] = {
                --secondstoarrive = tickInterval / 10,
                angle = angRForeArm,
                maxspeed = 0,
                maxspeeddamp = 0,
                maxangular = shadowCtrl_armaim.ang,
                maxangulardamp = shadowCtrl_armaim.angdamp,
                dampfactor = shadowCtrl_armaim.dampfactor,
                delta = shadowCtrl_armaim.delta,
                addMass = handAimUseMass,
            }

            --pObjs["ValveBiped.Bip01_R_UpperArm"].pObj:EnableMotion(!false)

            --print(dist)


            -- 力竭了, 希望你可以从这里理解为什么现实中右手持步枪向右转向瞄准有速度减益了(我记得这是真的)
            _, lhToLocalAng = WorldToLocal(vector_origin, lhToLocalAng, vector_origin, aea)
            shadowCtrls["ValveBiped.Bip01_L_Hand"] = {
                --secondstoarrive = tickInterval / 10,
                pos = lhToLocalPos,
                angle = lhToLocalAng,
                maxspeed = isPly and shadowCtrl_handaim.spd or 10,
                maxspeeddamp = shadowCtrl_handaim.spddamp,
                maxangular = shadowCtrl_handaim.ang,
                maxangulardamp = shadowCtrl_handaim.angdamp,
                dampfactor = shadowCtrl_handaim.dampfactor,
                delta = shadowCtrl_handaim.delta,
                addMass = handAimUseMass,
            }
            shadowCtrls["ValveBiped.Bip01_R_Hand"] = {
                --secondstoarrive = tickInterval / 10,
                pos = rhToLocalPos,
                angle = Angle(0, 0, 180),
                maxspeed = isPly and shadowCtrl_handaim.spd or 10,
                maxspeeddamp = shadowCtrl_handaim.spddamp,
                maxangular = shadowCtrl_handaim.ang,
                maxangulardamp = shadowCtrl_handaim.angdamp,
                dampfactor = shadowCtrl_handaim.dampfactor,
                delta = shadowCtrl_handaim.delta,
                addMass = handAimUseMass,
            }

        end

        --local const = self.LHand_Grabbing
        if in_forward then
            self:SetLArmDelta(math.Approach(self:GetLArmDelta(), 1, 0.25))

            --print(grabtr.Entity, grabtr.HitWorld)
            --self.DebugMdl:SetPos(handpos + shadowCtrl_hand.ang:Forward() * 7 + shadowCtrl_hand.ang:Right() * 7)

            local dir = not isPly and (caches.NPC_MoveGoal - eyepos):GetNormalized() or aea:Forward()
            local ang = Angle(-5, 0, 90)
            local targetPos = isPly and 
                LerpVector(0.5, ragLHandPos, eyepos + (dir * 30 - eyeang:Up() * 2) * mdlScale)
                or self:GenerateNPCGrabbingPos(ragLUArmPos)

            if not IsValid(self.LHand_Grabbing) then
                local angLUpperArm, angLForeArm = calcBasicArmIK(ragLUArmPos, targetPos, var + exRotate, Angle(0, 0, -90), aea)

                shadowCtrls["ValveBiped.Bip01_L_UpperArm"] = {
                    --secondstoarrive = tickInterval / 10,
                    angle = angLUpperArm,
                    maxspeed = 0,
                    maxspeeddamp = 0,
                    maxangular = shadowCtrl_armaim.ang,
                    maxangulardamp = shadowCtrl_armaim.angdamp,
                    dampfactor = shadowCtrl_armaim.dampfactor,
                    delta = shadowCtrl_armaim.delta * (isPly and 1 or 0.2),
                    addMass = handAimUseMass,
                }
                shadowCtrls["ValveBiped.Bip01_L_Forearm"] = {
                    --secondstoarrive = tickInterval / 10,
                    angle = angLForeArm,
                    maxspeed = 0,
                    maxspeeddamp = 0,
                    maxangular = shadowCtrl_armaim.ang,
                    maxangulardamp = shadowCtrl_armaim.angdamp,
                    dampfactor = shadowCtrl_armaim.dampfactor,
                    delta = shadowCtrl_armaim.delta * (isPly and 1 or 0.2),
                    addMass = handAimUseMass,
                }

            end

            shadowCtrls["ValveBiped.Bip01_L_Hand"] = {
                --secondstoarrive = 0.01,
                pos = targetPos,
                angle = ang,
                maxspeed = shadowCtrl_hand.spd * (isPly and 1 or 0.5),
                maxspeeddamp = shadowCtrl_hand.spddamp,
                maxangular = shadowCtrl_hand.ang,
                maxangulardamp = shadowCtrl_hand.angdamp,
                dampfactor = shadowCtrl_hand.dampfactor,
                delta = shadowCtrl_hand.delta,
                addMass = handUseMass,
            }
        end

    else
        -- 也许这里让CalcArmDeltas烹饪会更好点
        -- noArm有时候是true
        --self:SetLArmDelta(1)
        --self:SetRArmDelta(1)
        --print(self:GetRArmDelta())
        --print(aimingWeapon, noArm)

        local lhand = (isPly and noArm) and self:HasKeyInput(IN_ATTACK) or (not isPly or not noArm) and in_forward
        local rhand = self:HasKeyInput(IN_ATTACK2) or (not isPly and in_forward)

        local forward, right = aea:Forward() * 30 * mdlScale, aea:Right() * 5 * mdlScale
        local pos = eyepos + forward

        if lhand then

            self:SetLArmDelta(math.Approach(self:GetLArmDelta(), 1, 0.2))
            local ang = Angle(-25, 0, 90)

            if not IsValid(self.LHand_Grabbing) then
                local angLUpperArm, angLForeArm = calcBasicArmIK(ragLUArmPos, 
                isPly and LerpVector(0.5, ragLHandPos, pos - right) 
                or self:GenerateNPCGrabbingPos(ragLUArmPos), var + exRotate, Angle(0, 0, -90), aea)

                shadowCtrls["ValveBiped.Bip01_L_UpperArm"] = {
                    --secondstoarrive = tickInterval / 10,
                    angle = angLUpperArm,
                    maxspeed = 0,
                    maxspeeddamp = 0,
                    maxangular = shadowCtrl_armaim.ang,
                    maxangulardamp = shadowCtrl_armaim.angdamp,
                    dampfactor = shadowCtrl_armaim.dampfactor,
                    delta = shadowCtrl_armaim.delta * (isPly and 1 or 0.2),
                    addMass = handAimUseMass,
                }
                shadowCtrls["ValveBiped.Bip01_L_Forearm"] = {
                    --secondstoarrive = tickInterval / 10,
                    angle = angLForeArm,
                    maxspeed = 0,
                    maxspeeddamp = 0,
                    maxangular = shadowCtrl_armaim.ang,
                    maxangulardamp = shadowCtrl_armaim.angdamp,
                    dampfactor = shadowCtrl_armaim.dampfactor,
                    delta = shadowCtrl_armaim.delta * (isPly and 1 or 0.2),
                    addMass = handAimUseMass,
                }

            end

            shadowCtrls["ValveBiped.Bip01_L_Hand"] = {
                --secondstoarrive = 0.01,
                pos = pos - right,
                angle = ang,
                maxspeed = shadowCtrl_hand.spd * (isPly and 1 or 0.5),
                maxspeeddamp = shadowCtrl_hand.spddamp,
                maxangular = shadowCtrl_hand.ang,
                maxangulardamp = shadowCtrl_hand.angdamp,
                dampfactor = shadowCtrl_hand.dampfactor,
                delta = shadowCtrl_hand.delta,
                addMass = handUseMass,
            }
        end
        if rhand then
            local ang = Angle(-25, 0, (noArm or isMeleeHT) and 90 or 180)
            
            if not IsValid(self.RHand_Grabbing) then
                local angRUpperArm, angRForeArm = calcBasicArmIK(ragRUArmPos, isPly 
                and LerpVector(0.5, ragRHandPos, pos + right)
                or self:GenerateNPCGrabbingPos(ragRUArmPos), -var + exRotate, Angle(0, 0, -90), aea)

                shadowCtrls["ValveBiped.Bip01_R_UpperArm"] = {
                    --secondstoarrive = tickInterval / 10,
                    angle = angRUpperArm,
                    maxspeed = 0,
                    maxspeeddamp = 0,
                    maxangular = shadowCtrl_armaim.ang,
                    maxangulardamp = shadowCtrl_armaim.angdamp,
                    dampfactor = shadowCtrl_armaim.dampfactor,
                    delta = shadowCtrl_armaim.delta * (isPly and 1 or 0.2),
                    addMass = handAimUseMass,
                }
                shadowCtrls["ValveBiped.Bip01_R_Forearm"] = {
                    --secondstoarrive = tickInterval / 10,
                    angle = angRForeArm,
                    maxspeed = 0,
                    maxspeeddamp = 0,
                    maxangular = shadowCtrl_armaim.ang,
                    maxangulardamp = shadowCtrl_armaim.angdamp,
                    dampfactor = shadowCtrl_armaim.dampfactor,
                    delta = shadowCtrl_armaim.delta * (isPly and 1 or 0.2),
                    addMass = handAimUseMass,
                }

            end

            shadowCtrls["ValveBiped.Bip01_R_Hand"] = {
                --secondstoarrive = 0.01,
                pos = pos + right,
                angle = ang,
                maxspeed = shadowCtrl_hand.spd * (isPly and 1 or 0.5),
                maxspeeddamp = shadowCtrl_hand.spddamp,
                maxangular = shadowCtrl_hand.ang,
                maxangulardamp = shadowCtrl_hand.angdamp,
                dampfactor = shadowCtrl_hand.dampfactor,
                delta = shadowCtrl_hand.delta,
                addMass = handUseMass,
            }

            if self:HasDroppedWeapon() then
                self:ClearDroppedWeapon(true)
            end
        end

        if aimingWeapon or rhand or lhand then
            
            local angFace = Angle(-90, -90, 180)
            local angFaceTorso = Angle(-90, -90, 0)
            
            --pObjs["ValveBiped.Bip01_R_Hand"].pObj:EnableMotion(false)
            --pObjs["ValveBiped.Bip01_Head1"].pObj:EnableMotion(false)
            shadowCtrls["ValveBiped.Bip01_Head1"] = {
                --secondstoarrive = 0.15,
                
                angle = angFace,
                maxspeed = shadowCtrl_head.spd,
                maxspeeddamp = shadowCtrl_head.spddamp,
                maxangular = shadowCtrl_head.ang,
                maxangulardamp = shadowCtrl_head.angdamp,
                dampfactor = shadowCtrl_head.dampfactor,
                delta = shadowCtrl_head.delta,
                addMass = headUseMass,
            }
            local mul = aimingWeapon and 1 or 0.01
            shadowCtrls["ValveBiped.Bip01_Spine2"] = {
                --secondstoarrive = 0.15,
                
                angle = angFaceTorso,
                maxspeed = shadowCtrl_torso.spd * mul,
                maxspeeddamp = shadowCtrl_torso.spddamp * mul,
                maxangular = shadowCtrl_torso.ang * mul,
                maxangulardamp = shadowCtrl_torso.angdamp * mul,
                dampfactor = shadowCtrl_torso.dampfactor,
                delta = shadowCtrl_torso.delta,
                addMass = torsoUseMass,
            }
        end
        
    end


    if not self.GettingUp and shadowCtrls["ValveBiped.Bip01_Spine2"] and shadowCtrls["ValveBiped.Bip01_Spine2"].angle then
        
        local ang = shadowCtrls["ValveBiped.Bip01_Spine2"].angle
        if in_duck then
            ang:RotateAroundAxis(Vector(0, -1, 0), 25)
        elseif self.LowPose then --IsValid(wep) and wep.ARC9 and wep:GetBipod() then
            ang:RotateAroundAxis(ang:Up(), 55)
        end
        
        if wepHT and twoHandsHTs[wepHT] then
            ang:RotateAroundAxis(ang:Forward(), -45)
        end

    end

    self:RunStatus("OnAnimationCaculated", pObjs, shadowCtrls)

    self.ShadowCtrlData = shadowCtrls

end

-- 傻逼兼容
function ENT:DealWithAnims_NonHuman(isPly, aimingWeapon, noArm, wepHT, isMeleeHT)
    if CLIENT or not self.Initialized then return end
    local ct = CurTime()

    --self:SetAimEyeAngles(Angle())
    local fakePly = self.FakePlyModel
    if not IsValid(fakePly) then return end

    ---@type Entity
    local own = self:GetOwner()
    ---@type Entity
    local rag = self:GetRagdoll()

    local aea = self:GetAimEyeAngles()

    local wep = own:GetActiveWeapon()
    local in_duck = self:HasKeyInput(IN_DUCK)

    local pObjs = self.RagPObjs
    local shadowCtrls = {}

    rag:GetPhysicsObject():Wake()
    if self:RunStatus("DoAnimationSystem", pObjs, shadowCtrls) then return end

    --local smallGuy = rag:GetBoneCount() < 20
    for name, data in pairs(pObjs) do
        --print(name)
        local spine = self.NotHuman_SpineBone
        local boneID = data.boneID
        if spine and not boneHasParent(rag, boneID, self.NotHuman_SpineBone) then continue end

        local _, ang = getBoneMatrixPosAng(fakePly, name)
        _, ang = WorldToLocal(vector_origin, ang, vector_origin, aea)
        if boneID == spine then
            ang = Angle(-90, -90, 0)
        end
        shadowCtrls[name] = {
            pos = vector_origin,
            angle = ang,
            maxspeed = 0,
            maxspeeddamp = 0,
            maxangular = 120,
            maxangulardamp = 120,
            dampfactor = 0.8,
            delta = 0.1,
            --noCorrection = true,
        }
        --print(name)
    end

    self:RunStatus("OnAnimationCaculated", pObjs, shadowCtrls)

    self.ShadowCtrlData = shadowCtrls
end

function ENT:CorrectRagdollLimbPosition()
    local hinge = self.RagTeleHinge
    if not hinge then return end
    local rag = self:GetRagdoll()
    local child, base, wtl = hinge[1], hinge[2], hinge[3]

    local oldPos = child:GetPos()
    local pos = LocalToWorld(wtl, angle_zero, base:GetPos(), base:GetAngles())

    child:SetPos(pos)
    for i = 1, rag:GetPhysicsObjectCount() - 1 do
        local pObj = rag:GetPhysicsObjectNum(i)
        if pObj == child then continue end

        local delta = pObj:GetPos() - oldPos
        pObj:SetPos(pos + delta)
    end

    rag:SetSaveValue("m_vecOrigin", pos)
    --[[for _, data in ipairs(self.Constraint_ProperLocalPos) do
        local child, parent, wtl = data[1], data[2], data[3]
        local pos = LocalToWorld(wtl, angle_zero, parent:GetPos(), parent:GetAngles())
        child:SetPos(pos)
        print(data[4])
        print(parent:GetPos():Distance(rag:GetPos()))
    end]]
end
function ENT:RePositionRagdoll(pos)
    local own = self:GetOwner()
    local rag = self:GetRagdoll()
    if not IsValid(own) or not IsValid(rag) then return end

    self:CancelGetUp()

    local oldPos = rag:GetPhysicsObject():GetPos()
    --print("TRIGGERED!")
    --print(oldPos, self.LastTeleportDestination, pos)
    --local ownWtl = ownOldPos - oldPos
    for _, data in pairs(self.RagPObjs) do
        local pObj = data.pObj
        if not data.physBone or not IsValid(pObj) then continue end
        local wtl = pObj:GetPos() - oldPos
        --print(wtl)

        local oldState = pObj:IsMotionEnabled()

        local vel = pObj:GetVelocity()

        pObj:EnableMotion(false)
        pObj:SetPos(pos + wtl)
        pObj:EnableMotion(oldState)

        pObj:SetVelocityInstantaneous(vel)
    end

    --own:SetPos(pos + ownWtl, true)
    --print(ownWtl)

end

-- 2026/7/5 这里被改为只处理真正和Tick有关的东西以试图优化
function ENT:Tick()
    --do return end
    if CLIENT or self.Removing then return end
    
    self.VarCaches = {}

    local ct = CurTime()

    local fakePly = self.FakePlyModel
    if not IsValid(fakePly) then return end

    local generatedFilter = self:GenerateTraceFilter()

    ---@type Entity
    local own = self:GetOwner()
    local isPly = own:IsPlayer()
    ---@type Entity
    local rag = self:GetRagdoll()
    local mdlScale = rag.Savee_AdvRagKnockdown_ModelScale

    if self.Initialized and (not self.GettingUp_SyncingToOwner and own:GetMoveParent(true) ~= rag) then
        self:RemoveSelf()
        return
    elseif not own:IsEffectActive(EF_BONEMERGE) then
        own:AddEffects(EF_BONEMERGE)
    end

    self:RunStatus("Tick")

    local aea = self:GetAimEyeAngles()

    local eyeatt = rag:LookupAttachment("eyes")
    local eyepos = own:EyePos()
    local eyeang = own:EyeAngles()
    if not self.NotHuman then
        if eyeatt ~= 0 then
            eyepos = rag:GetAttachment(eyeatt).Pos
            eyeang = rag:GetAttachment(eyeatt).Ang        
        end

        if not isPly then
            eyepos = eyepos - (own:GetInternalVariable("m_HackedGunPos") or vector_origin)
        end
    else
        eyepos = rag:GetPos()
    end
    local targetPos = eyepos + (aea:Forward() * (isPly and 8 or 10)) * math.max(1, mdlScale)

    own:SetPos(targetPos, true)
    --own:SetSaveValue("m_vecOrigin", vector_origin)
    
    local ragPos = rag:GetPos()
    local min, max = rag:GetCollisionBounds()
    own:SetCollisionBoundsWS(ragPos + min, ragPos + max)
    --own:SetSurroundingBounds(min, max)
    if isPly then
        own:SetHull(-vector_up, vector_up)
    end

    --own:SetIdealActivity(ACT_RANGE_ATTACK1)

    local pObjs = self.RagPObjs

    local stamina, consc = self:GetStamina(), self:GetConsciousness()
    local staminaLerp, conscLerp = math.ease.InOutQuad(stamina / 100), math.ease.OutQuint(consc / 100)


    local wep = own:GetActiveWeapon()
    local noArm = true --noAimHTs[wepHT]
    local isMeleeHT
    local wepHT
    

    local aimingWeapon = consc >= 35 and (not isPly and (own:GetActivity() ~= ACT_IDLE or IsValid(own:GetEnemy())) or self:GetAimingWeapon())
    local caches = self.Caches
    local npc_shouldMove = caches.NPC_HasMoveGoal and not blackListedSCHED[own:GetCurrentSchedule()]

    if IsValid(wep) then
        wepHT = wep:GetHoldType()
        noArm, isMeleeHT = noAimHTs[wepHT] or (meleeHTs[wepHT] and not aimingWeapon), meleeHTs[wepHT]
        --print(noArm, wepHT)
    elseif not isPly and not own:CapabilitiesHas(CAP_USE_WEAPONS) then
        --print(1) 
        wepHT = "fist"
        local en = own:GetEnemy()
        noArm = not IsValid(en)
    end

    if consc < noArmVal then noArm = true end

    local in_forward = not isPly and npc_shouldMove or self:HasKeyInput(IN_FORWARD)
    local in_back = self:HasKeyInput(IN_BACK)

    if isPly and (aimingWeapon or in_forward or self:HasKeyInput(IN_ATTACK) or self:HasKeyInput(IN_ATTACK2)) then
        self.PlayingDead = false
    end
    if self.PlayingDead then return end

    -- 主体控制
    -- 因为太几把占性能了所以挪走了
    -- 貌似能在踹翻30个联合军的情况下省下~30fps
    if self.NextCalcAnim <= ct then
        self[self.NotHuman and "DealWithAnims_NonHuman" or "DealWithAnims"](self, isPly, aimingWeapon, noArm, wepHT, isMeleeHT)

        self.NextCalcAnim = ct + (isPly and 0.1 or 0.3)
    end

    if self.NotHuman then return end

    self:CalcArmDeltas(isPly, wepHT, isMeleeHT, eyepos)

    --aea.r = pelvis:GetAngles().z
    --self:SetAimEyeAngles(aea)

    --self:DoGrabDetection(shadowCtrls)

    -- 抓握
    local torso = pObjs["ValveBiped.Bip01_Spine2"].pObj

    local lHandName = self:LookupBone("ValveBiped.Bip01_L_Hand") and "ValveBiped.Bip01_L_Hand" or "ValveBiped.Bip01_L_Forearm"
    local rHandName = self:LookupBone("ValveBiped.Bip01_R_Hand") and "ValveBiped.Bip01_R_Hand" or "ValveBiped.Bip01_R_Forearm"

    local lhandpos, lhandang = getPhysBonePosAng(pObjs, lHandName)
    local rhandpos, rhandang = getPhysBonePosAng(pObjs, rHandName)

    local grabtr = util.TraceLine({
        start = lhandpos,
        endpos = lhandpos + lhandang:Forward() * 3 + lhandang:Right() * 5,
        filter = generatedFilter,
        mins = Vector(-5, -5, -5),
        maxs = Vector(5, 5, 5),
        getRaw = true,
    })


    local ent = grabtr.HitWorld and Entity(0) or grabtr.Entity
    local const = self.LHand_Grabbing
    local constR = self.RHand_Grabbing

    local crawlCond = not isPly and (ct - caches.NPC_LastGoalUpdate) <= 1
    local grabCond = not self.GettingUp and math.random(1, 45) <= stamina
    if not grabCond then
        if IsValid(const) then self.LHand_NextGrab = ct + 1 end
        if IsValid(constR) then self.RHand_NextGrab = ct + 1 end
    end

    if not IsValid(const) and self.LHand_Grabbing_Broken then
        self.LHand_NextGrab = ct + 1
        self.LHand_Grabbing_Broken = false
    end
    if not IsValid(constR) and self.RHand_Grabbing_Broken then
        self.RHand_NextGrab = ct + 1
        self.RHand_Grabbing_Broken = false
    end
    local doLHand = grabCond and ((isPly and self:HasKeyInput(IN_SPEED) or (crawlCond and not self:GetCachedVar("NPC_ShouldRHand")))) and self.LHand_NextGrab <= ct
    --print(math.IsNearlyEqual(caches.NPC_LastGoalUpdate, ct + 0.6, 0.5), caches.NPC_LastGoalUpdate, ct + 0.6)
    --print(doLHand)

    --print(ent, IsValid(ent), grabtr.HitWorld)
    if (IsValid(ent) or ent:IsWorld()) and doLHand and not IsValid(const) then

        if not ent:IsRagdoll() and IsValid(getController(ent)) then
            ent = getController(ent):GetRagdoll()
        end
        --pObjs["ValveBiped.Bip01_L_Hand"].pObj:SetPos(grabtr.HitPos + grabtr.HitNormal * 5)
        --print("Create", ent)
        local pObjID = grabtr.HitBoxBone and ent:TranslateBoneToPhysBone(grabtr.HitBoxBone) or 0
        local pObj = ent:GetPhysicsObjectNum(pObjID)

        if not pObj then 
            pObj = ent:GetPhysicsObject()
            pObjID = 0
        end

        self.LHand_Grabbing = constraint.Weld(rag, ent, pObjs[lHandName].id, pObjID, 10000, false, false)
        self.LHand_Grabbing_Broken = true
        --if not self.LHand_Grabbing then print("SMJB") end
        --self.LHand_Grabbing:SetKeyValue("forcelimit", 1)
        -- 我没有物理思维, 所以让引擎做这玩意, which 协助定位这个傻逼Prop
        -- 绳子可以拿去搞捆绑.jpg

        local wtl = WorldToLocal(grabtr.HitPos, angle_zero, IsValid(pObj) and pObj:GetPos() or ent:GetPos(), IsValid(pObj) and pObj:GetAngles() or ent:GetAngles())

        -- 弹性绳索, 很适合模拟一个人是怎么抓东西的, 比绳子好114倍, 比绞盘好514倍
        --self.LHand_Grabbing_Winch = constraint.Elastic(rag, ent, pObjs["ValveBiped.Bip01_Spine2"].id, pObjID, Vector(4, 2, 2) * mdlScale, wtl, 20000, 50, 0.2, "", 3, false, Color(255, 255, 255))
        self.LHand_GrabbingWorld = checkCanPull(ent)

        self.LHand_GrabbingData = {
            ent = ent, 
            wtlPos = wtl,
            pObjID = pObjID,
        }

        --[[if IsValid(self.LHand_Grabbing_Winch) and IsValid(self.LHand_Grabbing) then
            self.LHand_Grabbing_Winch:DeleteOnRemove(self.LHand_Grabbing)
            self.LHand_Grabbing:DeleteOnRemove(self.LHand_Grabbing_Winch)
        end]]
        --self.LHand_Grabbing_Winch:SetSaveValue("m_start", Vector())
        --print(self.LHand_Grabbing_Winch:GetInternalVariable("m_start"))
        --print(self.LHand_Grabbing_Winch:SetSaveValue("m_totalLength", 0.))

    elseif IsValid(const) and not doLHand then

        --print(grabCond, self:HasKeyInput(IN_SPEED), own:KeyDown(IN_SPEED))
        const:Remove()
        self.LHand_Grabbing_Broken = false
        --if IsValid(self.LHand_Grabbing_Winch) then self.LHand_Grabbing_Winch:Remove() end
        self.LHand_GrabbingWorld = false
        self.LHand_GrabbingData = {}
        --caches.LastCrawl = ct

    end

    --print(self.LHand_Grabbing_Winch:GetInternalVariable("m_start"))


    local grabtrR = util.TraceLine({
        start = rhandpos,
        endpos = rhandpos + rhandang:Forward() * 3 + rhandang:Right() * 5,
        filter = generatedFilter,
        mins = Vector(-5, -5, -5),
        maxs = Vector(5, 5, 5),
        getRaw = true,
    })
    --self.DebugMdl:SetPos(grabtr.HitPos)
    local entR = grabtrR.HitWorld and Entity(0) or grabtrR.Entity

    local doRHand = grabCond and ((isPly and self:HasKeyInput(IN_WALK)) or (crawlCond and self:GetCachedVar("NPC_ShouldRHand"))) and self.RHand_NextGrab <= ct

    --print(ent, IsValid(ent), grabtr.HitWorld)
    if (IsValid(entR) or entR:IsWorld()) and doRHand and not IsValid(constR) and noArm then

        if not entR:IsRagdoll() and IsValid(getController(entR)) then
            entR = getController(entR):GetRagdoll()
        end

        --pObjs["ValveBiped.Bip01_R_Hand"].pObj:SetPos(grabtrR.HitPos + grabtrR.HitNormal * 5)
        --print("Create", ent)
        local pObjID = grabtrR.HitBoxBone and entR:TranslateBoneToPhysBone(grabtrR.HitBoxBone) or 0
        local pObj = entR:GetPhysicsObjectNum(pObjID)
        if not pObj then 
            pObj = entR:GetPhysicsObject()
            pObjID = 0
        end

        self.RHand_Grabbing = constraint.Weld(rag, entR, pObjs[rHandName].id, pObjID, 10000, false, false)
        self.RHand_Grabbing_Broken = true
        --print(self.RHand_Grabbing)
        self.RHand_GrabbingWorld = checkCanPull(entR)

        local wtl = WorldToLocal(grabtrR.HitPos, angle_zero, IsValid(pObj) and pObj:GetPos() or entR:GetPos(), IsValid(pObj) and pObj:GetAngles() or entR:GetAngles())

        self.RHand_GrabbingData = {
            ent = entR, 
            wtlPos = wtl,
            pObjID = pObjID,
        }

    elseif IsValid(constR) and (not doRHand or not noArm) then

        --print("Remove")
        constR:Remove()
        self.RHand_Grabbing_Broken = false
        self.RHand_GrabbingWorld = false
        self.RHand_GrabbingData = {}

    end

    local lWinch = self.LHand_Grabbing_Winch
    local rWinch = self.RHand_Grabbing_Winch

    -- Alr Listen
    -- 当我进游戏再次观察ZCity的布娃娃系统的时候我震惊了
    -- 我相信里面一定有神秘地精魔法让它效果这么好(Edit: 该死的反作用力)
    -- 但是很显然我贫瘠的大脑做不到独立思考出这玩意的运作方式, 只能自己想一个(Edit: 实际上是我考虑过的反作用力(实际上这是本质), 但没想到能逆天到直接ApplyForce)
    -- 向你介绍: 基于原版约束的抓握, 因为原版约束在物理的兼容性比该死的ShadowCTRL做的好114514倍

    if IsValid(const) then
        if in_forward then
            if not self.LHand_Grabbing_Winch_Forward and IsValid(lWinch) then
                lWinch:Remove()
            end

            local spd = VBoxInstalled and 9000 or 4500 --self.LHand_GrabbingWorld and 4500 or 2000
            --if not isSP then spd = spd * 2 end

            if not IsValid(lWinch) then
                local data = self.LHand_GrabbingData
                -- Z-City的参数(给我的感觉), 和我进去爬的时候的手部位置几乎一致所以我猜这就是他们爬行的参数
                lWinch = constraint.Elastic(rag, data.ent, pObjs["ValveBiped.Bip01_Spine2"].id, data.pObjID, (Vector(self.LowPose and (isPly and 0 or 3) or -6, 6, 2) - aea:Forward()), data.wtlPos, spd, 250, 1, "", 0, true, Color(255, 255, 255, 0))
                if lWinch then 
                    const:DeleteOnRemove(lWinch)
                end
                
                self.LHand_Grabbing_Winch = lWinch
            end

            if lWinch then
                lWinch:Fire("SetSpringLength", 1)
                lWinch:Fire("SetSpringConstant", spd * staminaLerp)
                self.LHand_Grabbing_Winch_Forward = true
            end
        elseif in_back then
            -- 这是他妈的一坨屎, 但是只能这么做(因为反作用力被占了况且这玩意已经半成形了(而且更稳定))
            -- 我觉得每Tick都移除再创造对性能影响太大了, 但是这玩意不能被Licensed.jpg
            if IsValid(lWinch) then
               lWinch:Remove()
            end

            local tPos = torso:GetPos()
            local dir = not isPly and (caches.NPC_MoveGoal - eyepos):GetNormalized() or aea:Forward()
            --shadowCtrls["ValveBiped.Bip01_L_Hand"] = nil
            --[[shadowCtrls["ValveBiped.Bip01_Spine2"].pos = LerpVector(0.8, tPos, in_forward and lhandpos or lhandpos - dir * 35 * mdlScale)]]

            local pos = LerpVector(0.8, tPos, in_forward and lhandpos or lhandpos + dir * 35 * mdlScale)
            pos = WorldToLocal(pos, angle_zero, torso:GetPos(), torso:GetAngles())
            
            local data = self.LHand_GrabbingData
            lWinch = constraint.Elastic(rag, data.ent, pObjs["ValveBiped.Bip01_Spine2"].id, data.pObjID, pos, data.wtlPos, (self.LHand_GrabbingWorld and 2000 or 1500) * staminaLerp, 250, 0.2, "", 0, true, Color(255, 255, 255, 0))
            if lWinch then const:DeleteOnRemove(lWinch) end

            self.LHand_Grabbing_Winch = lWinch

            if lWinch then
                lWinch:Fire("SetSpringLength", 0.1)
                self.LHand_Grabbing_Winch_Forward = false
            end
        elseif IsValid(lWinch) then 
            lWinch:Remove()
        end
    end
    if IsValid(constR) then
        if in_forward then
            if not self.RHand_Grabbing_Winch_Forward and IsValid(rWinch) then
                rWinch:Remove()
            end

            local spd = VBoxInstalled and 9000 or 4500 --self.RHand_GrabbingWorld and 4500 or 2000
            --if not isSP then spd = spd * 2 end

            if not IsValid(rWinch) then
                local data = self.RHand_GrabbingData
                rWinch = constraint.Elastic(rag, data.ent, pObjs["ValveBiped.Bip01_Spine2"].id, data.pObjID, (Vector(self.LowPose and (isPly and 0 or 3) or -6, 6, -2) - aea:Forward()), data.wtlPos, spd, 250, 1, "", 0, true, Color(255, 255, 255, 0))
                if rWinch then constR:DeleteOnRemove(rWinch) end

                self.RHand_Grabbing_Winch = rWinch
            end

            if rWinch then
                rWinch:Fire("SetSpringLength", 1)
                rWinch:Fire("SetSpringConstant", spd * staminaLerp)
                self.RHand_Grabbing_Winch_Forward = true
            end
        elseif in_back then
            if IsValid(rWinch) then
               rWinch:Remove()
            end

            local tPos = torso:GetPos()
            local dir = not isPly and (caches.NPC_MoveGoal - eyepos):GetNormalized() or aea:Forward()
            --shadowCtrls["ValveBiped.Bip01_L_Hand"] = nil
            --[[shadowCtrls["ValveBiped.Bip01_Spine2"].pos = LerpVector(0.8, tPos, in_forward and lhandpos or lhandpos - dir * 35 * mdlScale)]]

            local pos = LerpVector(0.8, tPos, in_forward and rhandpos or rhandpos + dir * 35 * mdlScale)
            pos = WorldToLocal(pos, angle_zero, torso:GetPos(), torso:GetAngles())
            
            local data = self.RHand_GrabbingData
            rWinch = constraint.Elastic(rag, data.ent, pObjs["ValveBiped.Bip01_Spine2"].id, data.pObjID, pos, data.wtlPos, (self.RHand_GrabbingWorld and 2000 or 1500) * staminaLerp, 250, 0.2, "", 0, true, Color(255, 255, 255, 0))
            if rWinch then constR:DeleteOnRemove(rWinch) end

            self.RHand_Grabbing_Winch = rWinch

            if rWinch then
                rWinch:Fire("SetSpringLength", 0.1)
                self.RHand_Grabbing_Winch_Forward = false
            end
        elseif IsValid(rWinch) then 
            rWinch:Remove()
        end
    end

end

local surfEnabled = getCV("surfing")
local surfNeedDuck = getCV("surfing_requireducking")
local surfOnGround = getCV("surfing_requireonground")
local surfSpdMul = getCV("surfing_speedmult")
local surfSpdMulMaxSpd = getCV("surfing_speedmult_maxspeed")
local surfSpdMin = getCV("surfing_minspeed")
local surfSpdMax = getCV("surfing_maxspeed")
local surfAnyDir = getCV("surfing_anydirection")
local forceMul = getCV("rag_forcemul")

-- 这是他妈的神迹!!!!!!!
function ENT:PhysicsSimulate(_, dt)
    --do return end

    self.MotionController_LastRun = CurTime()
    if self.PlayingDead or self:RunStatus("PhysicsSimulate", _, dt) then return end
    local own = self:GetOwner()

    local rag = self:GetRagdoll()
    local aea = self:GetAimEyeAngles()

    --local isPly = own:IsPlayer()

    ---local caches = self.Caches
    local mdlScale = rag.Savee_AdvRagKnockdown_ModelScale
    
    local shadowCtrls = table.Copy(self.ShadowCtrlData)
    local pObjs = self.RagPObjs

    local numpObjs = rag:GetPhysicsObjectCount()
    -- Breen.mdl
    local extrapObjs = numpObjs - 15
    local cvForceMul = forceMul:GetFloat()
   
    -- 起身
    if self.GettingUp then

        local generatedFilter = self:GenerateTraceFilter()
        local lfoot, rfoot = pObjs["ValveBiped.Bip01_L_Foot"] and pObjs["ValveBiped.Bip01_L_Foot"].pObj, pObjs["ValveBiped.Bip01_R_Foot"] and pObjs["ValveBiped.Bip01_R_Foot"].pObj

        local lFootOnGround = lfoot and util.TraceLine({start = lfoot:GetPos(), endpos = lfoot:GetPos() - Vector(0, 0, 10 * mdlScale), filter = generatedFilter})
        lFootOnGround = lfoot and (lFootOnGround.Hit or lFootOnGround.HitWorld)
        local rFootOnGround = rfoot and util.TraceLine({start = rfoot:GetPos(), endpos = rfoot:GetPos() - Vector(0, 0, 10 * mdlScale), filter = generatedFilter})
        rFootOnGround = rfoot and (rFootOnGround.Hit or rFootOnGround.HitWorld)

        --print(lFootOnGround)
        local absVel = util.QuickTrace(self.GetupAnimModel:GetPos(), Vector(0, 0, -10 * mdlScale), rag)
        absVel = (IsValid(absVel.Entity) and absVel.Entity:GetVelocity() or vector_origin) - rag:GetVelocity()

        local absVelLen = absVel:Length()

        local getupForceMul = 0.1
        if lFootOnGround then getupForceMul = getupForceMul + 0.65 end
        if rFootOnGround then getupForceMul = getupForceMul + 0.65 end

        getupForceMul = getupForceMul * Lerp((absVelLen - 200) / 100, 1, 0)

        
        local anim = self.GetupAnimModel
        local target = self.GettingUp_SyncingToOwner and self or anim
        --print(target)
        for i = 0, target:GetBoneCount() - 1 do
            local bName = target:GetBoneName(i)
            if shadowCtrls[bName] or not pObjs[bName] or not pObjs[bName].physBone or not boneWhiteList[bName] then continue end

            ---@type PhysObj
            --local pObj = pObjs[bName].pObj
            local pos, ang = target:GetBonePosition(i)
            --local mass = pObj:GetMass()
            --print(bName, mass)

            --[[if self.GettingUp_SyncingToOwner and pObj:IsMotionEnabled() then
                pObjs[bName].MotionDisabledByGetUp = true
                pObj:EnableMotion(false)
            elseif not self.GettingUp_SyncingToOwner and pObjs[bName].MotionDisabledByGetUp then
                pObj:EnableMotion(true)
            end]]
            local transition = Lerp(anim:GetCycle() / 0.2, 0.5, 1)

            shadowCtrls[bName] = {
                --secondstoarrive = 0.01,
                pos = pos,
                angle = ang,
                maxspeed = 45 * getupForceMul * transition * cvForceMul,
                maxspeeddamp = 145 * getupForceMul * (self.GettingUp_SyncingToOwner and 3 or 1) * cvForceMul,
                maxangular = 350 * getupForceMul * transition * cvForceMul,
                maxangulardamp = 1350 * cvForceMul,
                dampfactor = Lerp((anim:GetCycle() - 0.3) / 0.4, 0.2, 0.8),
                delta = self.GettingUp_SyncingToOwner and 0.05 or 0.1,
                noCorrection = true,
                addMass = true,
            }

        end

        --[[local hull = (own:OBBMaxs() - own:OBBMins()) / 2
        hull.z = 1

        local tr = rag:WaterLevel() >= 1 and {HitPos = rag:GetPos()} or util.TraceHull({
            start = rag:GetPos() + Vector(0, 0, 5), 
            endpos = rag:GetPos() - Vector(0, 0, 64),
            filter = {rag, own},
            mins = -hull,
            maxs = hull,
        })
        
        anim:SetPos(LerpVector(0.2, anim:GetPos(), tr.HitPos))]]

    end

    local forceMul = (1 + math.max(extrapObjs / 5, 0)) * math.min(1.5, self:GetStamina() / 60)
    for bName, data in pairs(shadowCtrls) do
        if not pObjs[bName] or not IsValid(pObjs[bName].pObj) then continue end
        local pObj = pObjs[bName].pObj
        --if string.find(bName, "UpperArm") then continue end


        --print(bName, data.angle)
        if not data.noCorrection and data.angle then
            _, data.angle = LocalToWorld(vector_origin, data.angle, vector_origin, aea)
        end

        if data.delta == "DT" then 
            data.delta = deltamul > 1 and dt * deltamul or dt
        end
        data.secondstoarrive = dt
        local mass = pObj:GetMass()

        for _, k in ipairs(shadowDatas) do
            data[k] = (data[k] or 0) * forceMul * (data.addMass and mass or 1) * cvForceMul
        end
        for _, k in ipairs(shadowDampDatas) do
            data[k] = (data[k] or 0) * forceMul * (data.addMass and mass or 1)
        end

        --data.maxspeed = 10
        
        pObj:ComputeShadowControl(data)
        pObj:Wake()
    end

    
    local surfEnabled = getCV(surfEnabled, "Bool")
    local surfNeedDuck = getCV(surfNeedDuck, "Bool")
    local surfOnGround = getCV(surfOnGround, "Bool")
    if not surfEnabled or (surfNeedDuck and not self:HasKeyInput(IN_DUCK)) or (surfOnGround and self.OnGroundState < 0.6) then return end

    local vel = rag:GetVelocity()
    local velLen = vel:Length()
    local surfSpdMin = getCV(surfSpdMin, "Float")

    local statusOverride = self:RunStatus("PhysicsSimulate_CanSurf", vel, velLen)
    if not statusOverride and (isbool(statusOverride) or velLen < surfSpdMin) then return end

    local surfSpdMulMaxSpd = getCV(surfSpdMulMaxSpd, "Float")
    local surfSpdMul = getCV(surfSpdMul, "Float")

    local surfSpdMax = getCV(surfSpdMax, "Float")
    if surfSpdMax > surfSpdMin then
        local lrp = (velLen - surfSpdMin) / (surfSpdMax - surfSpdMin)
        --print(lrp)
        surfSpdMul = Lerp(lrp, surfSpdMul, surfSpdMulMaxSpd)
    end

    local surfAnyDir = getCV(surfAnyDir, "Bool")
    
    local finalVel
    if surfAnyDir then
        finalVel = vel
    else
        local fwd = aea:Forward()
        finalVel = fwd * math.abs(fwd:Dot(vel))
    end

    local surf = self:RunStatus("PhysicsSimulate_Surfing", surfSpdMul)
    if isbool(surf) and not surf then return end
    
    surfSpdMul = surf or surfSpdMul
    finalVel = finalVel * dt * surfSpdMul

    for i = 0, rag:GetPhysicsObjectCount() - 1 do
        local pObj = rag:GetPhysicsObjectNum(i)
        pObj:AddVelocity(finalVel)
    end

end

if SERVER then return end

local noDrawBones = {
    "ValveBiped.Bip01_Head1",
    "ValveBiped.Bip01_L_UpperArm",
    "ValveBiped.Bip01_R_UpperArm",
}

-- 这玩意就在客户端(也就是你)有
local shouldDrawVM
local shouldDrawRagdoll

local huge = math.huge
-- 怪, 必须草一遍Owner的RenderOverride才能让DrawModel被使用
function ENT:Draw(fl)
    local own = self:GetOwner()
    local rag = self:GetRagdoll()

    -- 主观题(6分)
    -- 默认情况下 1tick约合0.0033s 那你猜猜这段时间里游戏渲染了几帧?(1分) 人脑能否反应这些瞬间闪烁的东西?(5分)

    -- 很怪, 只有这样才能防止它在移除后继续绘制
    if IsValid(own) and not own:GetNoDraw() then
        shouldDrawRagdoll = true
        rag:DrawModel(fl)
        shouldDrawRagdoll = false
    end

    --print(own.RenderOverride)
    if not IsValid(own) or own.RenderOverride then return end

    -- 和V1比起来这个东西的理论兼容性应该会更好
    -- 因为如果涉及到RenderOverride想绘制owner是一定要DrawModel的
    -- 这意味着根本没必要强制锁死RenderOverride

    -- 不知道为什么 需要设置两次
    -- 这个可以满足这个需求

    -- Outfitter Support, 但是懒得做
    /*local replaced = own:GetModel() ~= self:GetModel()
    local boneData

    if replaced then
        local data = {}
        local cmpModel = ClientsideModel(own:GetModel())
        SafeRemoveEntityDelayed(cmpModel, tickInterval)
        
        -- SVMAL
        -- 处理玩家现在模型的骨骼数据, 把它记录下来方便以后用
        local mtxp = Matrix()
        for i = 0, cmpModel:GetBoneCount() - 1 do
            cmpModel:CopyBoneMatrix(i, mtx)
            local pbi = cmpModel:GetBoneParent(i)
            cmpModel:CopyBoneMatrix(pbi, mtxp)
            if not mtx or not mtxp then continue end
            --[[
                目标是测出父骨骼到子骨骼的位置要动弹多少地方
                而不是子骨骼->父骨骼
                因为Boneindex肯定是先定义再Parent,这顺序不会变
            ]]
            local pos, ang = WorldToLocal(mtx:GetTranslation(), mtx:GetAngles(), mtxp:GetTranslation(), mtxp:GetAngles())
            local name = cmpModel:GetBoneName(i)
            data[name] = {
            	--ParentPos = mtxp:GetTranslation(),
            	--ParentAng = mtxp:GetAngles(),
            	Pos = pos,
            	Ang = ang,
            	--index = pbi,
	    	}
	    end
        boneData = data
    end*/

    local function func(_, fl)
        if not IsValid(self) then
            own.RenderOverride = nil
            return
        end

        if own:GetNoDraw() then return end

        --[[if own:GetMoveParent(true) ~= rag then
            --
        end]]

        --[[if replaced then
            rag:SetModel(self:GetModel())
        end]]

        own:DrawModel(fl)

    end

    -- 多人兼容
    own.RenderOverride = func

    timer.Simple(0, function()
        if not IsValid(own) then return end
        own.RenderOverride = func
    end)

end


local mtx = Matrix()
function ENT:CustomRagRenderOverride(fl)
    --do return end
    if not shouldDrawRagdoll then return end
    --if not shouldDrawVM then return end
    
    local ctrl = getController(self)
    if not IsValid(ctrl) then return end
    local own = ctrl:GetOwner()
    local ve = LocalPlayer():GetViewEntity()
    if ve ~= own or not IsValid(own) or (self.Initialized and own:GetMoveParent(true) ~= self) then return end

    own:SetupBones()

    if own:IsPlayer() and not getCV("luacode_preplayerdraw_disabled", "Bool") then
        hook.Run("PrePlayerDraw", own, fl)
    end

    -- Outfitter Support
    --[[if self:GetModel() ~= own:GetModel() and not IsValid(self.Savee_AdvRagKnockdown_FakeModel) then
        local mdl = ClientsideModel(own:GetModel())
        local rag = self
        function mdl:RenderOverride(fl)
            if not IsValid(rag) then self:Remove() return end
            self:DrawModel(fl)
        end
        mdl:SetParent(self)
        mdl:AddEffects(EF_BONEMERGE)
        mdl:AddEffects(EF_BONEMERGE_FASTCULL)

        --mdl:SetNoDraw(true)


        self.Savee_AdvRagKnockdown_FakeModel = mdl
    end
    self = IsValid(self.Savee_AdvRagKnockdown_FakeModel) and self.Savee_AdvRagKnockdown_FakeModel or self]]
    
    local ragNoDrawBones = self.Savee_AdvRagKnockdown_NoDrawBones
    if not ragNoDrawBones then
        self:SetupBones()

        ragNoDrawBones = {}

        local targetBIDs = {}
        for _, bName in ipairs(noDrawBones) do
            targetBIDs[#targetBIDs + 1] = self:LookupBone(bName)
        end

        for i = 0, self:GetBoneCount() - 1 do
            for _, id in ipairs(targetBIDs) do
                if not boneHasParent(self, i, id) then continue end
                ragNoDrawBones[i] = true
            end
        end
        --self.Savee_AdvRagKnockdown_PendingBoneMatrix = {}
        self.Savee_AdvRagKnockdown_NoDrawBones = ragNoDrawBones
        return
    end
    --local stored = {}
    local nb = self:GetBoneCount()

    for i = 0, nb - 1 do
        local bName = self:GetBoneName(i)
        if bName == "__INVALIDBONE__" then continue end
        --stored[i] = self:GetBoneMatrix(i)
        own:CopyBoneMatrix(i, mtx)
        
        --if ragNoDrawBones[i] and ve == own and (shouldDrawVM or bName == "ValveBiped.Bip01_Head1") then
        if (ragNoDrawBones[i] or bName == "ValveBiped.Bip01_Head1") and ve == own then
            --print(1)
            mtx:Scale(Vector(huge, huge, huge))
        end
        self:SetBoneMatrix(i, mtx)
        own:SetBoneMatrix(i, mtx)
    end

    self:DrawModel(fl)
    if own:IsPlayer() and not getCV("luacode_postplayerdraw_disabled", "Bool") then
        hook.Run("PostPlayerDraw", own, fl)
        self:SetupBones()
    end


    --[[for i, mtx in pairs(stored) do
        self:SetBoneMatrix(i, mtx)
    end]]

end


local xyzs = {"x", "y", "z"}

local function clampAng(ang, min, max)

    if getCV("control_luacode_dontclampeyeang", "Bool") then
        return ang
    end

    local newAng = Angle()
    for _, k in pairs(xyzs) do
        newAng[k] = math.Clamp(ang[k], isangle(min) and min[k] or min, isangle(max) and max[k] or max)
    end

    return newAng

end

local aimingSpdLerp = 0
local deltaAng = Angle(75, 75, 0)
function ENT:CalcView(ply, pos, ang, fov)

    --do return end
    local own = self:GetOwner()
    if LocalPlayer():GetViewEntity() ~= own then shouldDrawVM = false return end

    --[[if notDrawingVM then
        self.EyeAng = ang
        self.LastEyeAng = LerpAngle(math.min(1, FrameTime() * 65), self.LastEyeAng or self:GetAimEyeAngles(), ang)
        shouldDrawVM = false
        return
    end]]
    --[[if not IsValid(self.CSEnt) then
        self.CSEnt = ClientsideModel("models/hunter/plates/plate.mdl")
    end]]

    --print(ang, ply:EyeAngles())

    local rag = self:GetRagdoll()
    local eyeatt = rag:LookupAttachment("eyes")
    if eyeatt == 0 then return end
    --local delta = pos - own:EyePos(true)

    local eyepos = rag:GetAttachment(eyeatt).Pos
    local eyeang = rag:GetAttachment(eyeatt).Ang
    pos = eyepos --+ posOffset
    ang.p = eyeang.p
    ang.y = eyeang.y
    ang.r = eyeang.r

    local ea = (ply:GetEyeTrace().HitPos - eyepos):Angle()
    --local av = ply:GetAimVector():Angle()
    ea:Normalize()

    local viewPunch = ply:GetViewPunchAngles()

    --ply:SetViewPunchAngles(LerpAngle(0.5, viewPunch, Angle()))

    local aiming = self:GetAimingWeapon()

    local wep = ply:GetActiveWeapon()
    local noArm = true --noAimHTs[wepHT]
    --local isMeleeHT
    local wepHT

    if IsValid(wep) then
        if wep.CalcView then
            local newPos, newAng, newFov = wep:CalcView(ply, eyepos, ang, fov)
            pos = newPos or pos
            ang = newAng or ang
            fov = newFov or fov
            --print(1)
        end
        --print(1)

        wepHT = wep:GetHoldType()
        noArm = noAimHTs[wepHT] or (wep:IsScripted() and wep.ViewModel == "") --, isMeleeHT = noAimHTs[wepHT], meleeHTs[wepHT]
    end

    local consc = self:GetConsciousness()
    if consc < noArmVal then noArm = true end

    if (aiming or (noArm and ply:KeyDown(IN_ATTACK)) or ply:KeyDown(IN_ATTACK2)) then
        --print("FUCK")

        local aea = self:GetAimEyeAngles()
        aea:Normalize()

        -- 高效(?), 相比下面那坨玩意
        local _, wtl = WorldToLocal(vector_origin, aea, vector_origin, eyeang)
        _, ang = LocalToWorld(vector_origin, clampAng(wtl, -deltaAng, deltaAng), vector_origin, ang)
        
        aiming = true
    end

    --ang = ang + viewPunch
    _, ang = LocalToWorld(vector_origin, viewPunch, vector_origin, ang)
    --av:Normalize()

    --print(ply:EyePos(), eyepos)

    local hpos, hang = rag:GetBonePosition(rag:LookupBone("ValveBiped.Bip01_R_Hand"))

    hpos, hang = LocalToWorld(Vector(8, 0, -3), Angle(), hpos, hang)
    --print(ply:GetAimVector(), hang:Forward())

    --[[local tr = util.TraceLine({
        start = hpos,
        endpos = ply:EyePos() + ply:GetAimVector(true) * 10000,

        filter = {ply, rag},
    })

    self.CSEnt:SetPos(tr.HitPos)]]

    --ang = self:GetAimEyeAngles() --(tr.HitPos - eyepos):Angle()
    --ang:Normalize()
    --print(ang, eyeang)

    -- I Mean, 看看这坨史, 什么都解决不了, 真是太不懂事了
    --[[for _, k in pairs(xyzs) do
        local v = eyeang[k]
        local curV = ang[k]
        local min, max = v - 35, v + 35
        if min <= -180 then
            --print(2)
            min = min + 360
            local mid = (min + max) / 2
            --print(curV, min, max, mid)
            if min < curV and max > curV then
                ang[k] = curV > mid and min or max
            end
        elseif max >= 180 then
            max = max - 360
            local mid = (max + min) / 2
            if max < curV and min > curV then
                ang[k] = curV > mid and max or min
            end
            --print(curV, min, max, mid)
        else
            --print(v, curV, min, max)
            ang[k] = math.Clamp(curV, min, max)
        end
    end]]
    
    --print(ply:GetEyeTrace().HitPos, ply:EyeAngles(), tr.HitPos, ea)

    -- EyeAng是即时的, 理论上不应该碰它
    -- LastEyeAng是管缓动的, 是兼容性的(所以请考虑tickInterval * 65)
    -- LastEyeAngle(LerpAngle Ver)和ZCity的沙盒武器Port冲突(导致99成缓动, 大概率是因为FrameTime被草翻了)
    self.EyeAng = ang
    self.LastEyeAng = aiming and LerpAngle(aimingSpdLerp, self.LastEyeAng or self:GetAimEyeAngles(), ang) or ang
    aimingSpdLerp = aiming and math.Approach(aimingSpdLerp, 1, FrameTime()) or 0
    
    shouldDrawVM = not noArm and self:GetAimingWeapon()
    --ply:SetViewPunchAngles(Angle())
    --local vpa = ply:GetViewPunchAngles()
    --ply:SetViewPunchAngles(Angle())
    --print(vpa)

    --print(viewPunch)
    --print("HYW")
    local view = {
        origin = pos,
        angles = self.LastEyeAng,
        fov = fov,
        drawviewer = not shouldDrawVM,
    }
    --ply:GetViewModel():DrawModel()

    return view

end
function ENT:CalcViewModelView(wep, vm, oldPos, oldAng, pos, ang)

    --do return end

    local ply = LocalPlayer()

    if not IsValid(ply) or self:GetOwner() ~= ply or (IsValid(ply:GetViewEntity()) and ply:GetViewEntity() ~= ply) then return end

    local rag = self:GetRagdoll()
    local eyeatt = rag:LookupAttachment("eyes")
    if eyeatt == 0 then return end

    local eyepos = rag:GetAttachment(eyeatt).Pos
    local eyeang = self.EyeAng or rag:GetAttachment(eyeatt).Ang
    --pos = pos - eyeang:Forward() - eyeang:Up()

    --vm:InvalidateBoneCache()
    
    --print(eyeang)
    --print(oldAng, ply:EyeAngles())

    --ang = self:GetAimEyeAngles()
    local _, hang = rag:GetBonePosition(rag:LookupBone("ValveBiped.Bip01_R_Hand"))

    _, hang = LocalToWorld(vector_origin, Angle(0, 0, 180), vector_origin, hang)
    
    --[[local tr = util.TraceLine({
        start = ply:EyePos(),
        endpos = ply:EyePos() + ply:GetAimVector() * 65535,
        filter = {ply, rag},
    })]]
    local dir = ply:GetAimVector():Angle() --(tr.HitPos - eyepos):Angle() --eyeang --rag:GetAttachment(eyeatt).Ang
    --print(eyeang, dir)
    dir:Normalize()
    local dang = self.LastVMDeltaAng or Angle()
    self.LastVMDeltaAng = LerpAngle(FrameTime() * 5, dang, dir - eyeang)

    local lpos, lang = WorldToLocal(pos, ang, oldPos, oldAng)

    local lea = self.LastEyeAng or self:GetAimEyeAngles()
    local aeyeang = lea * 1

    pos, ang = LocalToWorld(lpos, lang, eyepos, aeyeang)
    -- 又一个歪打正着
    --ang:RotateAroundAxis(ang:Right(), dang.p)
    --ang:RotateAroundAxis(ang:Up(), dang.y)
    --ang:RotateAroundAxis(ang:Forward(), lea.r)
    --ang.r = 0
    --print(ang)

    --ang:RotateAroundAxis(ang:Forward(), lea.r)

    --local stuff = util.AimVector(ang, fov, gui.MouseX(), gui.MouseY(), ScrW(), ScrH())
    --ang = stuff:Angle()

    if IsValid(wep) then
        --local oldPos, oldAng = pos, ang
        if wep.GetViewModelPosition then 
            local newpos, newang = wep:GetViewModelPosition(pos, ang)
            pos, ang = newpos or pos, newang or ang
        end
        if wep.CalcViewModelView then 
            local newpos, newang = wep:CalcViewModelView(vm, pos, ang, oldPos, oldAng)
            pos, ang = newpos or pos, newang or ang
        end

        --pos, ang = pos or oldPos, ang or oldAng
    end
    --local viewPunch = ply:GetViewPunchAngles()
    --_, ang = LocalToWorld(vector_origin, viewPunch, vector_origin, ang)
    --local _, delta = WorldToLocal(vector_origin, angle_zero, eyepos, eyeang)
    --print(self:GetRArmDelta())
    local rArmDelta = self:GetRArmDelta()
    self.SmoothedRArmDelta = math.Approach(self.SmoothedRArmDelta or rArmDelta, rArmDelta, FrameTime())

    return pos, LerpAngle(self.SmoothedRArmDelta, ang, hang)

end

local cv_fov = GetConVar("viewmodel_fov")

local cachedHandModel = ""
local cachedHandData = {}
local cachedHandBoneWhitelist = {}

-- 你会想要把SVMAL的系统搬过来
-- 出于对双枪的兼容性(不, 实际上不兼容)
function ENT:PreDrawPlayerHands(hands, vm, ply, wep)

    --do return end

    local ply = LocalPlayer()

    if not IsValid(ply) or self:GetOwner() ~= ply or (IsValid(ply:GetViewEntity()) and ply:GetViewEntity() ~= ply) then return end
    local lArmDelta = self:GetLArmDelta()

    if lArmDelta <= 0 then return end

    --print(hands)
    
    local rag = self:GetRagdoll()
    local mdl = hands:GetModel()

    self.LastLArmDelta = Lerp(FrameTime() * 20, self.LastLArmDelta or lArmDelta, lArmDelta)
    lArmDelta = self.LastLArmDelta

    --vm:SetupBones()
    if isfunction(wep.DoLHIK) then
        wep:DoLHIK()
    end
    hands:SetupBones()

    -- FROM SVMAL
    -- 是的我抄我自己
    if cachedHandModel ~= mdl then
        local ref = ClientsideModel(mdl)
        ref:SetupBones()
        for bone = 0, ref:GetBoneCount() - 1 do

            if boneHasParent(ref, bone, ref:LookupBone("ValveBiped.Bip01_L_UpperArm") or ref:LookupBone("ValveBiped.Bip01_L_Forearm")) then
                cachedHandBoneWhitelist[bone] = true
            else continue end

            local parent = ref:GetBoneParent(bone)
            ref:CopyBoneMatrix(parent, mtx)
            
            if not mtx then continue end
            local pPos, pAng = mtx:GetTranslation(), mtx:GetAngles()

            ref:CopyBoneMatrix(bone, mtx)
            local cPos, cAng = mtx:GetTranslation(), mtx:GetAngles()
            cPos, cAng = WorldToLocal(cPos, cAng, pPos, pAng)

            cachedHandData[bone] = {cPos, cAng}
            
        end
        ref:Remove()
        cachedHandModel = mdl
    end

    -- targetFOV: 80-90
    local curFOV = IsValid(wep) and wep.ViewModelFOV or cv_fov:GetInt()
    local fovDelta = LerpVector(math.ease.InOutQuint(math.abs(curFOV - 90) / 25), vector_origin, ply:EyeAngles():Forward() * 10)
    for bone = 0, hands:GetBoneCount() - 1 do
        local name = hands:GetBoneName(bone)

        --print(name)
        if not cachedHandBoneWhitelist[bone] then continue end

        local bone2 = rag:LookupBone(name)
        -- 抽象, 理论上它们都应存在
        if not bone2 then
            local parent = hands:GetBoneParent(bone)
            local data = cachedHandData[parent]

            if not data then return end

            hands:CopyBoneMatrix(parent, mtx)
			local lPos,lAng = LocalToWorld(data[1], data[2], mtx:GetTranslation(), mtx:GetAngles())
        
            hands:CopyBoneMatrix(bone, mtx)
            local oldPos, oldAng = mtx:GetTranslation(), mtx:GetAngles()
            mtx:SetTranslation(LerpVector(lArmDelta, oldPos, lPos))
            mtx:SetAngles(LerpAngle(lArmDelta, oldAng, lAng))
            
            hands:SetBoneMatrix(bone, mtx)
            continue
        end

        rag:CopyBoneMatrix(bone2, mtx)
        local pos, ang = mtx:GetTranslation(), mtx:GetAngles()

        hands:CopyBoneMatrix(bone, mtx)
        mtx:SetTranslation(LerpVector(lArmDelta, mtx:GetTranslation(), pos + fovDelta))
        mtx:SetAngles(LerpAngle(lArmDelta, mtx:GetAngles(), ang))

        hands:SetBoneMatrix(bone, mtx)
    end

end

-- 客户端玩意
--[[function ENT:GetPlayerColor()
    local own = self:GetOwner()
    if not IsValid(own) then return end
    return own.GetPlayerColor and own:GetPlayerColor()
end
function ENT:GetActiveWeapon()
    local own = self:GetOwner()
    if not IsValid(own) then return end
    return own:GetActiveWeapon()
end
function ENT:GetWeapons()
    local own = self:GetOwner()
    if not IsValid(own) then return end
    return own:GetWeapons()
end]]


