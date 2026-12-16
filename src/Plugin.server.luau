-- UI Fit: Studio plugin with one button. It measures copies of your UI and reports; it never changes anything.
if not game:GetService("RunService"):IsEdit() then
	return
end

local UiFit = require(script.UiFit)

local toolbar = plugin:CreateToolbar("UI Fit")
local button = toolbar:CreateButton(
	"Check UI",
	"Find UI that doesn't fit on phones, tablets and desktops",
	"rbxasset://textures/StudioSharedUI/search.png"
)
button.ClickableWhenViewportHidden = true

local busy = false
button.Click:Connect(function()
	button:SetActive(false)
	if busy then
		return
	end
	busy = true
	local guis = {}
	for _, inst in game:GetService("StarterGui"):GetDescendants() do
		if inst:IsA("ScreenGui") then
			table.insert(guis, inst)
		end
	end
	local ok, result = pcall(UiFit.check, guis)
	if ok then
		print(string.format("[UI Fit] %d ScreenGui(s) in StarterGui\n%s", #guis, UiFit.report(result)))
	else
		warn("[UI Fit] " .. tostring(result))
	end
	busy = false
end)
