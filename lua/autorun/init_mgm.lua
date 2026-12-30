require("landmark")
if not landmark then return end

if SERVER then
	AddCSLuaFile("mg_manager/cl_mgm.lua")
	AddCSLuaFile("mg_manager/cl_restrictors.lua")
	AddCSLuaFile("mg_manager/cl_reserve.lua")

	include("mg_manager/sv_mgm.lua")
	include("mg_manager/sv_restrictors.lua")
	include("mg_manager/sv_reserver.lua")

	return
end

if CLIENT then
	include("mg_manager/cl_mgm.lua")
	include("mg_manager/cl_restrictors.lua")
	include("mg_manager/cl_reserver.lua")
end