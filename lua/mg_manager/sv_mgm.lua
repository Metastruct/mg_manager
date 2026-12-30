local tag = "mg_manager"
local Player = FindMetaTable("Player")

_G.MG = _G.MG or {}
local MG = _G.MG

local restrictors = {
	build = 1,
	noclip = 2,
	fly = 3,
	superjump = 4,
	guns = 5,
	vehicle = 6,
	teleport = 7,
	hax = 8,
	timescale = 9,
	spectate = 10,
	ragdoll = 11,
	plgoto = 12,
	msitems = 13,
	pac = 14,
	bunnyhop = 15
}

local bad_entgroups = {
	starfall_processor = true,
	wire_dupeports = true,
	wire_explosives = true,
	wire_expressions = true,
	wire_teleporters = true
}

local area_reservations = {}

if MG.GetReservedAreas then
	area_reservations = MG.GetReservedAreas()
end

function Player:RestrictAll(restrict, wep_whitelist)
	if restrict == nil then
		restrict = true
	end

	for r in pairs(restrictors) do
		if r == "guns" then
			self:Restrict(r, wep_whitelist or restrict)

			continue
		end

		self:Restrict(r, restrict)
	end

	self:SetNetData(tag, restrict or nil)
end

-- stolen from knifing checks, might need additional checks
function Player:IsVolatile()
	if self:GetActiveItem() then
		return true, "msitems"
	end

	if MTA and MTA.IsWanted(self) then
		return true, "mta wanted"
	end

	if pacx and pacx.GetPlayerSize and pacx.GetPlayerSize(self) ~= 1 then
		return true, "pac"
	end

	if self.pac_movement then
		return true, "pac"
	end

	if self.IsBanned and self:IsBanned() then
		return true, "banned"
	end

	if self:GetLaggedMovementValue() ~= 1 then
		return true, "speedhack"
	end

	if not self:IsSolid() then
		return true, "nonsolid"
	end

	for k,v in next, bad_entgroups do
		if self:GetCount(k) > 0 then
			return true, "bad ents spawned"
		end
	end

	return false
end

-- regardless of guns
function Player:IsVanilla()
	return not self:IsVolatile() or self:GetNetData(tag)
end

function MG.GetReservedAreas()
	return area_reservations
end

function MG.IsAreaFree(mins, maxs)
	local ents_in_area = ents.FindInBox(mins, maxs)

	-- something like:
	-- if area has too many entities then return false end
	-- if area has minigame marker then return false end
end

function MG.ReserveArea(enforcer, mins, maxs)
	if not MG.IsAreaFree(mins, maxs) then return false end

	area_reservations[enforcer] = {mins, maxs}
end

function MG.FreeArea(enforcer)
	if not area_reservations[enforcer] then return end

	area_reservations[enforcer] = nil
end