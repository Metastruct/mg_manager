local tag = "restrictors"
util.AddNetworkString(tag)

local Player = FindMetaTable("Player")
local MOVETYPE_WALK, MOVETYPE_LADDER = MOVETYPE_WALK, MOVETYPE_LADDER

local whitelisted_guns = {
	gmod_camera = true,
	selfportrait_camera = true,
	cryptophone = true,
	theater_goggles = true,
	help_book = true,
	coffee = true,
	petpet = true,
	medkit_thrower = true,
	weapon_vrmod_empty = true,
	none = true,
	weapon_none = true
}

local registered = {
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

local restrictors = {}
local net_pending = {}

local function get_state(ply)
	local st = restrictors[ply]

	if not st then
		st = {}
		for key in pairs(registered) do
			st[key] = {}
		end
		restrictors[ply] = st
	end

	return st
end

local nprio = 0
local function get_priority() -- only for what needs it like guns
	nprio = nprio + 1
	return nprio
end

local function network_restrictors(ply)
	if not IsValid(ply) then return end

	local st = get_state(ply)
	local payload = {}

	for key in pairs(registered) do
		if key ~= "guns" then
			payload[key] = next(st[key]) ~= nil
		end
	end

	payload.guns_whitelist = st.guns_whitelist

	payload = util.TableToJSON(payload)
	payload = util.Compress(payload)

	net.Start(tag)
	net.WriteData(payload, #payload)
	net.Send(ply)
end

local function perform_restrict(ply, key, restrict, enforcer)
	if not enforcer then
		ErrorNoHaltWithStack("Restriction needs to be tagged!")

		return false
	end

	get_state(ply)[key][enforcer] = restrict and 1 or nil
	net_pending[ply] = true
end

local function is_restricted(ply, key)
	if not IsValid(ply) or not ply.IsPlayer or not ply:IsPlayer() then return end
	return next(get_state(ply)[key]) ~= nil
end

local function can_build(ply)
	if not IsValid(ply) or not ply:IsPlayer() then return end
	if is_restricted(ply, "build") then return false end
end

local function get_standing(restrictor)
	local ret, standing = nil, -1

	for k, v in pairs(restrictor) do
		if v.priority > standing then
			ret, standing = v.whitelist, v.priority
		end
	end

	return ret
end

local function bad_class(class)
	return class:find("prop_dynamic") or class:find("prop_door") or class:find("func_") or class:find("lua_npc") or class:find("player_physics")
end

local function restrict_guns(ply, whitelist, enforcer, priority)
	if not enforcer then
		ErrorNoHaltWithStack("Restriction needs to be tagged!")

		return
	end

	local st = get_state(ply)

	local wl
	if whitelist then
		wl = {}
		if istable(whitelist) then
			if whitelist[1] then
				for _, class in pairs(whitelist) do
					wl[class] = true
				end
			else
				for class, v in pairs(whitelist) do
					if v then wl[class] = true end
				end
			end
		end

		for class in pairs(whitelisted_guns) do
			wl[class] = true
		end
	end

	st.guns[enforcer] = wl and { whitelist = wl, priority = get_priority() + (priority and 2 ^ 40 or 0) } or nil
	st.guns_whitelist = get_standing(st.guns)

	net_pending[ply] = true
end

function Player:Restrict(key, restrict, enforcer, priority)
	if not registered[key] then
		ErrorNoHaltWithStack("Unknown restriction '" .. tostring(key) .. "'")

		return false
	end

	if key == "guns" then
		-- restrict = whitelist
		return restrict_guns(self, restrict, enforcer, priority)
	end

	if perform_restrict(self, key, restrict, enforcer) == false then return false end

	if key == "noclip" and self:GetMoveType() == MOVETYPE_NOCLIP and not self:InVehicle() then
		self:SetMoveType(MOVETYPE_WALK)
	elseif key == "fly" and self:IsFlying() then
		self:SetFlying(false)
	end
end

function Player:IsRestricted(key)
	return is_restricted(self, key)
end

function Player:GetRestrictors()
	return get_state(self)
end

function Player:RestrictGuns(whitelist, enforcer, priority) -- compat
	return self:Restrict("guns", whitelist, enforcer, priority)
end

function Player:SetAllowBuild(allow, enforcer) -- compat
	self:Restrict("build", not allow, enforcer)
end

function Player:SetAllowNoclip(allow, enforcer) -- compat
	self:Restrict("noclip", not allow, enforcer)
end

function Player:CanBuild(ent) -- compat
	if self.Unrestricted then return true end

	ent = ent and isentity(ent) and ent:IsValid() and ent

	if ent then
		if ent.ms_notouch or (ent:GetClass():find("func_", 1, true) and ent:CPPIGetOwner() == nil) then
			return false
		end

		local ret = hook.Run("CanBuild", self, ent)
		if ret ~= nil then
			return ret
		end
	end

	return not is_restricted(self, "build")
end

function Player:CanNoclip() -- compat
	local mt = self:GetMoveType()
	if mt ~= MOVETYPE_WALK and mt ~= MOVETYPE_LADDER then return true end
	if self.Unrestricted then return true end

	return not is_restricted(self, "noclip")
end

function Player:CanUseGun(gun, ent) -- compat
	local ret = hook.Run("CanUseGun", self, gun, ent)
	if ret ~= nil then
		return ret
	end

	local t = get_state(self).guns_whitelist
	return not t or t[gun]
end

function Player:RestrictFly(restrict, enforcer) -- compat
	return self:Restrict("fly", restrict, enforcer)
end

function Player:CanFly() -- compat
	return not is_restricted(self, "fly")
end

for k, h in pairs({
	superjump = "CanSSJump",
	vehicle = "CanPlayerEnterVehicle",
	teleport = "CanPlayerTeleport",
	hax = "CanPlayerHax",
	timescale = "CanPlayerTimescale",
	spectate = "CanPlayerSpectate",
	ragdoll = "CanPlayerRagdoll",
	msitems = "CanPlyUseMSItems",
	pac = "PrePACConfigApply",
	bunnyhop = "CanPlayerBunnyHop"
}) do
	hook.Add(h, tag, function(ply)
		if is_restricted(ply, k) then return false end
	end)
end

hook.Add("PlayerFullyConnected", tag, function(ply)
	network_restrictors(ply)
end)

hook.Add("PlayerDisconnected", tag, function(ply)
	restrictors[ply] = nil
	net_pending[ply] = nil
end)

hook.Add("Tick", tag, function()
	for ply in pairs(net_pending) do
		net_pending[ply] = nil

		if IsValid(ply) then
			network_restrictors(ply)
		end
	end
end)

hook.Add("CanPlyGoto", tag, function(ply, line, ent)
	if isentity(line) then
		ent = line
	end

	if isentity(ent) and IsValid(ent) and ent:IsPlayer() and is_restricted(ply, "plgoto") then
		return false
	end
end)

hook.Add("PlayerNoClip", tag, function(ply, want)
	if want == false then return end
	if is_restricted(ply, "noclip") then return false end
end)

hook.Add("PlayerFly", tag, function(ply)
	if is_restricted(ply, "fly") then return false end
end)

hook.Add("PlayerSwitchWeapon", tag, function(ply, old_weapon, new_weapon)
	if not IsValid(new_weapon) or new_weapon.unrestricted_gun then return end

	local class = new_weapon:GetClass()
	local t = get_state(ply).guns_whitelist
	if t and not t[class] then return true end
end)

hook.Add("PhysgunPickup", tag, function(ply, ent)
	local class = IsValid(ent) and ent:GetClass()
	if not class or class == "player_physics" or class == "player" then return end

	if is_restricted(ply, "build") then return false end
end)

hook.Add("CanProperty", tag, function(ply, property, ent)
	if not IsValid(ent) or ent:IsPlayer() or not ply or not ply:IsPlayer() then return end

	local class = ent:GetClass()
	if not class then return end

	if ply.Unrestricted then return true end
	if bad_class(class) then return false end
	if is_restricted(ply, "build") then return false end
end)

hook.Add("CanTool", tag, function(ply, tr, tm)
	if not ply:IsPlayer() then return end

	-- hax for weapon seat
	if tm == "measuringstick" then return end
	if tm == "camera" then return end

	local ent = tr and IsValid(tr.Entity) and tr.Entity
	local class = ent and ent:GetClass()

	-- fix for pac perms checking
	if tm == "paint" and ent and ent:IsPlayer() then return end

	if tm == "paint" and class == "func_reflective_glass" then return true end
	if class and not IsValid(ent:CPPIGetOwner()) and bad_class(class) then return false end

	if is_restricted(ply, "build") then return false end
end)

hook.Add("PlayerGiveSWEP", tag, function(ply, class)
	local t = get_state(ply).guns_whitelist
	if t and t[class] then return false end
end)

hook.Add("OnPhysgunReload", tag, function(_, ply)
	return can_build(ply)
end)

hook.Add("PlayerSpawnSENT", tag, function(ply, sent_type)
	if sent_type == "sent_friendly_gift" then return end
	return can_build(ply)
end)

for _, h in pairs({
	"CanPlayerUnfreeze",
	"PlayerSpawnEffect",
	"PlayerSpawnVehicle",
	"PlayerSpawnNPC",
	"PlayerSpawnRagdoll",
	"PlayerSpawnProp",
	"PlayerSpawnObject",
	"PlayerSpawnSWEP"
}) do
	hook.Add(h, tag, can_build)
end