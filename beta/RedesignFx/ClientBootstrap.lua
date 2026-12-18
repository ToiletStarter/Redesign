local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Redesign Voxel"):WaitForChild("Config"))
local Fx = require(ReplicatedStorage:WaitForChild("Redesign Fx"):WaitForChild("Fx"))
local Light = require(ReplicatedStorage:WaitForChild("Redesign Light"):WaitForChild("Light"))
local localPlayer = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("RedesignRemotes")
local fireRemote = remotes:WaitForChild("FireRocket")
local projectileFx = remotes:WaitForChild("ProjectileFx")
local lightRemote = remotes:WaitForChild("LightFlash")
local inputContext = ReplicatedStorage:WaitForChild("Inputs"):WaitForChild("RedesignWeapon")
local fireAction = inputContext:WaitForChild("FireRocket")
local fx = Fx.new()
local light = Light.new()

local function equippedWeapon()
	local character = localPlayer.Character
	if not character then
		return nil
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") and child:GetAttribute("RedesignWeapon") == true then
			return child
		end
	end
	return nil
end

fireAction.Pressed:Connect(function()
	local tool = equippedWeapon()
	local camera = workspace.CurrentCamera
	if not tool or not camera then
		return
	end
	local handle = tool:FindFirstChild("Handle")
	local direction = camera.CFrame.LookVector.Unit
	if handle and handle:IsA("BasePart") then
		fx:muzzle(handle.Position + direction * 2, direction)
	end
	fireRemote:FireServer(direction)
end)

projectileFx.OnClientEvent:Connect(function(eventName, id, origin, direction, speed)
	if eventName == "ProjectileStart" then
		fx:startProjectile(id, origin, direction, speed)
	elseif eventName == "ProjectileStop" then
		fx:stopProjectile(id)
	elseif eventName == "Explosion" then
		fx:explosion(id, origin)
	end
end)

lightRemote.OnClientEvent:Connect(function(position, intensity)
	light:flash(intensity or 0.35)
end)

local function waitForCharacter()
	if localPlayer.Character then
		return localPlayer.Character
	end
	return localPlayer.CharacterAdded:Wait()
end

waitForCharacter()
if Config.weapon.cooldown <= 0 then
	error("weapon cooldown must be positive")
end