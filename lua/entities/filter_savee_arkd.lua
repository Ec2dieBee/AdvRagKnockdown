
ENT.Base = "base_filter"
ENT.Type = "filter"

function ENT:PassesFilter(_, ent)
    local result = not ent:IsRagdoll() or not IsValid(Savee_AdvRagKnockdown_GetController(ent))
    return result
end

