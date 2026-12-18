local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local StarterPack = game:GetService("StarterPack")

local InstallAssets = {}

local function ensureFolder(parent, name, generated)
	local existing = parent:FindFirstChild(name)
	if existing then
		assert(existing:GetAttribute("RedesignGenerated") == true, name .. " already exists and is not owned by Redesign")
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder:SetAttribute("RedesignGenerated", generated)
	folder.Parent = parent
	return folder
end

local function createRemote(parent, name)
	local existing = parent:FindFirstChild(name)
	if existing then
		assert(existing:IsA("RemoteEvent") and existing:GetAttribute("RedesignGenerated") == true, name .. " already exists and is not owned by Redesign")
		return existing
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote:SetAttribute("RedesignGenerated", true)
	remote.Parent = parent
	return remote
end

local function createInputTree()
	local inputs = ensureFolder(ReplicatedStorage, "Inputs", true)
	local existing = inputs:FindFirstChild("RedesignWeapon")
	if existing then
		assert(existing:GetAttribute("RedesignGenerated") == true, "Inputs.RedesignWeapon already exists and is not owned by Redesign")
		existing:Destroy()
	end
	local context = Instance.new("InputContext")
	context.Name = "RedesignWeapon"
	context.Priority = 1000
	context.Enabled = true
	context.Sink = false
	context:SetAttribute("RedesignGenerated", true)
	context.Parent = inputs
	local action = Instance.new("InputAction")
	action.Name = "FireRocket"
	action.Type = Enum.InputActionType.Bool
	action.Enabled = true
	action.Parent = context
	for _, bindingInfo in ipairs({
		{ name = "MouseFire", keyCode = Enum.KeyCode.MouseLeftButton },
		{ name = "GamepadFire", keyCode = Enum.KeyCode.ButtonR2 },
	}) do
		local binding = Instance.new("InputBinding")
		binding.Name = bindingInfo.name
		binding.Type = Enum.InputBindingType.Automatic
		binding.KeyCode = bindingInfo.keyCode
		binding.Parent = action
	end
	return context, action
end

function InstallAssets.run()
	assert(not RunService:IsRunning(), "asset installation must run in Studio Edit mode")
	local workspace = game:GetService("Workspace")
	local weaponSource = workspace:FindFirstChild("rpg")
	local rocketSource = workspace:FindFirstChild("rocket") or workspace:FindFirstChild("Rocket")
	assert(weaponSource and weaponSource:IsA("Model"), "Workspace.rpg is required")
	assert(rocketSource and rocketSource:IsA("Model"), "Workspace.rocket or Workspace.Rocket is required")

	local assets = ensureFolder(ServerStorage, "RedesignAssets", true)
	local previousRocket = assets:FindFirstChild("RocketTemplate")
	if previousRocket then
		assert(previousRocket:GetAttribute("RedesignGenerated") == true, "ServerStorage.RedesignAssets.RocketTemplate is not owned by Redesign")
		previousRocket:Destroy()
	end
	local rocketTemplate = rocketSource:Clone()
	rocketTemplate.Name = "RocketTemplate"
	rocketTemplate:SetAttribute("RedesignGenerated", true)
	for _, instance in ipairs(rocketTemplate:GetDescendants()) do
		if instance:IsA("BasePart") then
			instance.Anchored = true
			instance.CanCollide = false
			instance.CanTouch = false
			instance.CanQuery = false
			instance.Massless = true
		end
	end
	rocketTemplate.Parent = assets

	local previousTool = StarterPack:FindFirstChild("Redesign RPG")
	if previousTool then
		assert(previousTool:GetAttribute("RedesignGenerated") == true, "StarterPack.Redesign RPG already exists and is not owned by Redesign")
		previousTool:Destroy()
	end
	local tool = Instance.new("Tool")
	tool.Name = "Redesign RPG"
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:SetAttribute("RedesignGenerated", true)
	tool:SetAttribute("RedesignWeapon", true)
	local visuals = weaponSource:Clone()
	visuals.Name = "WeaponVisuals"
	local handle = visuals:FindFirstChild("grip_geom", true)
	assert(handle and handle:IsA("BasePart"), "Workspace.rpg is missing the grip_geom BasePart")
	handle.Name = "Handle"
	handle.Anchored = false
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true
	handle.Parent = tool
	for _, instance in ipairs(visuals:GetDescendants()) do
		if instance:IsA("BasePart") then
			instance.Anchored = false
			instance.CanCollide = false
			instance.CanTouch = false
			instance.CanQuery = false
			instance.Massless = true
			if instance ~= handle then
				local weld = Instance.new("WeldConstraint")
				weld.Name = "RedesignWeaponWeld"
				weld.Part0 = handle
				weld.Part1 = instance
				weld.Parent = handle
			end
		end
	end
	visuals.Parent = tool
	tool.Parent = StarterPack

	local remotes = ensureFolder(ReplicatedStorage, "RedesignRemotes", true)
	createRemote(remotes, "FireRocket")
	createRemote(remotes, "ProjectileFx")
	createRemote(remotes, "LightFlash")
	local benchControl = ensureFolder(ReplicatedStorage, "RedesignBenchControl", true)
	createRemote(benchControl, "Result")
	local context, action = createInputTree()
	local report = {
		status = "installed",
		weaponSource = weaponSource:GetFullName(),
		rocketSource = rocketSource:GetFullName(),
		rocketTemplate = rocketTemplate:GetFullName(),
		tool = tool:GetFullName(),
		toolHandle = handle:GetFullName(),
		inputContext = context:GetFullName(),
		inputAction = action:GetFullName(),
		originalWeaponPreserved = weaponSource.Parent == workspace,
		originalRocketPreserved = rocketSource.Parent == workspace,
		spawnPreserved = workspace:FindFirstChild("SpawnLocation") ~= nil,
	}
	return game:GetService("HttpService"):JSONEncode(report)
end

return InstallAssets