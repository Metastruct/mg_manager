local tag = "restrictors"

local Player = FindMetaTable("Player")
local MOVETYPE_WALK, MOVETYPE_LADDER = MOVETYPE_WALK, MOVETYPE_LADDER

-- only network what matters for prediction?
local restrictors = {
	build = false,
	noclip = false,
	fly = false,
	superjump = false,
	guns_whitelist = nil
}

local function is_restricted(ply, key)
	if ply ~= LocalPlayer() then return false end
	return restrictors[key] == true
end

local function bad_class(class)
	return class:find("prop_dynamic") or class:find("prop_door") or class:find("func_") or class:find("lua_npc") or class:find("player_physics")
end

function Player:IsRestricted(key)
	return is_restricted(self, key)
end

function Player:GetRestrictors()
	if self ~= LocalPlayer() then return false end
	return restrictors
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

function Player:CanFly() -- compat
	return not is_restricted(self, "fly")
end

function Player:CanSuperjump() -- compat
	local ret = hook.Run("CanSSJump", self)
	if ret ~= nil then
		return ret
	end

	return not is_restricted(self, "superjump")
end

function Player:CanUseGun(gun, ent) -- compat
	if self ~= LocalPlayer() then return true end

	local ret = hook.Run("CanUseGun", self, gun, ent)
	if ret ~= nil then return ret end

	local wl = restrictors.guns_whitelist
	return not wl or wl[gun] == true
end

hook.Add("PlayerNoClip", tag, function(ply, want)
	if want == false then return end
	if is_restricted(ply, "noclip") then return false end
end)

hook.Add("PlayerFly", tag, function(ply)
	if ply.InLobby and ply:InLobby() and ply:CanFly() then return true end
	if is_restricted(ply, "fly") then return false end
end)

hook.Add("PlayerSwitchWeapon", tag, function(ply, old_weapon, new_weapon)
	if not IsValid(new_weapon) or new_weapon.unrestricted_gun then return end

	local class = new_weapon:GetClass()
	if not ply:CanUseGun(class, new_weapon) then
		if IsFirstTimePredicted() then
			surface.PlaySound("buttons/combine_button2.wav")
		end

		return true
	end
end)

hook.Add("PhysgunPickup", tag, function(ply,ent)
	local class = IsValid(ent) and ent:GetClass()
	if not class or class == "player_physics" or class == "player" then return end

	if not ply:CanBuild(ent) then return false end
end)

hook.Add("CanProperty", tag, function(ply,property, ent)
	if not IsValid(ent) or ent:IsPlayer() or not ply or not ply:IsPlayer() then return end

	local class = ent:GetClass()
	if not class then return end

	if ply.Unrestricted then return true end
	if bad_class(class) then return false end
	if not ply:CanBuild(ent) then return false end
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

	if not ply:CanBuild(ent) then return false end
end)

net.Receive(tag, function(len)
	local payload = net.ReadData(len / 8)
	payload = util.Decompress(payload)
	payload = util.JSONToTable(payload)

	restrictors.build = payload.build
	restrictors.noclip = payload.noclip
	restrictors.fly = payload.fly
	restrictors.superjump = payload.superjump
	restrictors.guns_whitelist = payload.guns_whitelist
end)