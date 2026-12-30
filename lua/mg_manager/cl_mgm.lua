local tag = "mg_manager"
local Player = FindMetaTable("Player")

function Player:IsVanilla()
	if self ~= LocalPlayer() then return end
	return self:GetNetData(tag)
end