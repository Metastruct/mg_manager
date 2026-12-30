local tag = "reserver"
local Player = FindMetaTable("Player")

function Player:IsReserved()
	return self:GetNetData(tag)
end

function Player:IsReservedFor(id)
	return self:GetNetData(tag) == id
end

function player.GetReservable()
	local ret = {}

	for k, v in pairs(player.GetAll()) do
		if not v:IsReserved() then
			ret[#ret + 1] = v
		end
	end
end

function player.GetReservations()
	local ret = {}

	for k, v in pairs(player.GetAll()) do
		local r = v:IsReserved()

		if r then
			ret[v] = r
		end
	end

	return ret
end

function player.GetReserved(id)
	local ret = {}

	for k, v in pairs(player.GetAll()) do
		if v:IsReserved() == id then
			ret[#ret + 1] = v
		end
	end

	return ret
end

function Player:Reserve(id)
	local prev = self:IsReserved()
	if prev and id then return false end

	if id then
		self:SetNetData(tag, id)
	else
		self:SetNetData(tag, nil)
	end

	hook.Run("PlayerReserved", self, id or false, prev)
end

function Player:UnReserve(id)
	local r = self:IsReserved()
	if id and id ~= r then return false end

	self:Reserve()

	return true
end