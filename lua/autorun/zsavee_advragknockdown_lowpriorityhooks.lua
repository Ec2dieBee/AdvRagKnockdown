-- 这里装着低优先级钩子方便其它插件烹饪
-- 原理大致如下(从另外一个lua里直接搬过来的)
-- Hook的运行是按照什么"内存加载顺序"来的, 因为这就是pair的工作方式
-- Table keys in Lua have no specific order, and will be returned in whatever order they exist in memory. This may not always be in ascending order or alphabetical order. If you need to iterate over an array in order, use ipairs.
-- (Lua中的Table键无特定顺序, 并且会按照它们存在于内存中的顺序返还, 这可能不总是以递进或顺字母表排序. 如果你要以特定顺序遍历一个Array, 去用ipairs)
-- 显然我们要草翻这个世界的所有子弹, 所以修改子弹的钩子必须被挂到首位, that's it
AddCSLuaFile()

for _, data in ipairs(SAVEE_ADVRAGKNOCKDOWN_LOWPRIOHOOKS) do
    hook.Add(data[1], data[2], data[3])
end

local tickInterval = engine.TickInterval()

--[[local cvPrefix = "savee_advragknockdown_"
local cvTags = {FCVAR_ARCHIVE, FCVAR_REPLICATED}
local cv_kd_agressivemode = CreateConVar(cvPrefix .. "_luacode_agressivemode", 1, cvTags, "[需重启]使用激进手段处理一些hook以确保功能正常运行", 0, 1)

-- 激进兼容
if cv_kd_agressivemode:GetBool() then
    local targets = {
        "InputMouseApply",
    }
    timer.Simple(tickInterval * 2, function()
        local hooks = hook.GetTable()
        for _, hookName in ipairs(targets) do
            if not hooks[hookName] then continue end
            local funcs = {}
            for name, func in pairs(hooks[hookName]) do
                if isentity(name) or string.StartsWith(name, "Savee_AdvRagKnockdown_") then continue end
                print(name)
                --funcs[name] = func
                hooks[hookName][name] = nil
                next(hooks[hookName])
                timer.Simple(tickInterval, function()
                    hook.Add(hookName, name, func)
                end)
            end
        end
    end)
end]]
