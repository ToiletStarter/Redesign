local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Light = {}
Light.__index = Light

function Light.new()
	local effect = Lighting:FindFirstChild("RedesignExplosionFlash")
	if not effect then
		effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "RedesignExplosionFlash"
		effect.Brightness = 0
		effect.Contrast = 0
		effect.Saturation = 0
		effect.TintColor = Color3.new(1, 1, 1)
		effect.Parent = Lighting
	end
	return setmetatable({ effect = effect, tween = nil }, Light)
end

function Light:flash(intensity)
	if self.tween then
		self.tween:Cancel()
	end
	local amount = math.clamp(intensity or 0.35, 0, 0.65)
	self.effect.Brightness = amount
	self.effect.Contrast = amount * 0.5
	self.effect.TintColor = Color3.fromRGB(255, 230, 190)
	self.tween = TweenService:Create(self.effect, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
		Contrast = 0,
		TintColor = Color3.new(1, 1, 1),
	})
	self.tween:Play()
end

function Light:destroy()
	if self.tween then
		self.tween:Cancel()
	end
	if self.effect and self.effect.Parent == Lighting then
		self.effect:Destroy()
	end
end

return Light