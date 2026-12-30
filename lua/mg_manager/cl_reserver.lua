local tag = "reserver"
local Player = FindMetaTable("Player")

function Player:IsReserved()
	if self ~= LocalPlayer() then return false end
	return self:GetNetData(tag)
end

function Player:IsReservedFor(id)
	if self ~= LocalPlayer() then return false end
	return self:GetNetData(tag) == id
end

hook.Add("NetData", tag, function(ply, k, v)
	if k == tag then
		hook.Run("PlayerReserved", ply, val or false)
	end
end)