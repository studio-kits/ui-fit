--!strict
-- Lays your ScreenGuis out at several screen sizes and reports what doesn't fit. It measures copies, so your UI is
-- never changed, and the copies are removed afterwards.

local GuiService = game:GetService("GuiService")

export type Screen = { name: string, width: number, height: number, touch: boolean?, notch: number? }
export type Problem = { screen: string, path: string, problem: string, detail: string }
export type Options = {
	screens: { Screen }?,
	minTap: number?, -- smallest comfortable button on a touch screen, in pixels
	minText: number?, -- smallest readable TextSize
	topInset: number?, -- height of Roblox's top bar
	jumpButton: boolean?, -- false if your game hides the jump button
	parent: Instance?, -- where the copies go while they are measured
}
type Rect = { x0: number, y0: number, x1: number, y1: number }
type Item = { object: GuiObject, path: string, full: Rect, seen: Rect?, area: Rect, scrolls: boolean }

local UiFit = {}

-- Sizes are what the game sees, not the physical pixels of the phone.
UiFit.SCREENS = {
	{ name = "small phone", width = 667, height = 375, touch = true },
	{ name = "Android phone", width = 800, height = 360, touch = true },
	{ name = "notch phone", width = 932, height = 430, touch = true, notch = 59 },
	{ name = "tablet", width = 1024, height = 768, touch = true },
	{ name = "laptop", width = 1366, height = 768 },
	{ name = "full HD", width = 1920, height = 1080 },
} :: { Screen }

UiFit.ADVICE = {
	["off-screen"] = "Use Scale for positions, or anchor it to the nearest edge with AnchorPoint.",
	overlap = "Two buttons share space, so a tap can hit the wrong one. Move one, or put both in a UIListLayout.",
	["small-button"] = "Too small for a finger. Make it bigger on touch screens.",
	["cut-text"] = "The text doesn't fit. Make the box bigger, turn on TextWrapped, or use AutomaticSize.",
	["tiny-text"] = "Hard to read on a phone. Add a UITextSizeConstraint, or give the text more room.",
	["under-jump"] = "Roblox's jump button sits here on touch screens.",
}

local function cut(a: Rect, b: Rect): Rect?
	local r = { x0 = math.max(a.x0, b.x0), y0 = math.max(a.y0, b.y0), x1 = math.min(a.x1, b.x1), y1 = math.min(a.y1, b.y1) }
	return if r.x1 > r.x0 and r.y1 > r.y0 then r else nil
end

local function size(r: Rect): number
	return (r.x1 - r.x0) * (r.y1 - r.y0)
end

-- The part of the screen a ScreenGui may use, from its ScreenInsets.
local function areaFor(gui: ScreenGui, screen: Screen, topInset: number): Rect
	local notch = screen.notch or 0
	local insets = gui.ScreenInsets
	if insets == Enum.ScreenInsets.None then
		return { x0 = 0, y0 = 0, x1 = screen.width, y1 = screen.height }
	end
	local top = if insets == Enum.ScreenInsets.CoreUISafeInsets then topInset else 0
	local bottom = if insets == Enum.ScreenInsets.TopbarSafeInsets then topInset else screen.height
	return { x0 = notch, y0 = top, x1 = screen.width - notch, y1 = bottom }
end

-- Where Roblox's own touch controls put the jump button, as long as avatar abilities are off.
local function jumpRect(screen: Screen): Rect
	local small = math.min(screen.width, screen.height) <= 500
	local button = if small then 70 else 120
	local x = screen.width - (screen.notch or 0) - (button * 1.5 - 10)
	local y = if small then screen.height - button - 20 else screen.height - button * 1.75
	return { x0 = x, y0 = y, x1 = x + button, y1 = y + button }
end

local function copyInto(gui: ScreenGui, area: Rect, view: Frame): Frame
	local root = Instance.new("Frame")
	root.Name = gui.Name
	root.BackgroundTransparency = 1
	root.Position = UDim2.fromOffset(area.x0, area.y0)
	root.Size = UDim2.fromOffset(area.x1 - area.x0, area.y1 - area.y0)
	for _, child in gui:GetChildren() do
		if child:IsA("LuaSourceContainer") then
			continue
		end
		local copy = child:Clone()
		if not copy then
			continue
		end
		for _, inst in copy:GetDescendants() do
			if inst:IsA("LuaSourceContainer") then
				inst:Destroy()
			end
		end
		if copy:IsA("UIScale") then
			-- On a ScreenGui, UIScale scales the contents and not the screen. Undo its effect on this frame.
			local scale = math.max(copy.Scale, 0.001)
			root.Size = UDim2.fromOffset((area.x1 - area.x0) / scale, (area.y1 - area.y0) / scale)
		end
		copy.Parent = root
	end
	root.Parent = view
	return root
end

local function collect(root: Frame, area: Rect, view: Frame, items: { Item })
	local origin = view.AbsolutePosition
	local function rect(object: GuiObject): Rect
		local p, s = object.AbsolutePosition - origin, object.AbsoluteSize
		return { x0 = p.X, y0 = p.Y, x1 = p.X + s.X, y1 = p.Y + s.Y }
	end
	local function walk(parent: Instance, path: string, clip: Rect?, scrolls: boolean)
		for _, child in parent:GetChildren() do
			if child:IsA("GuiObject") then
				if not child.Visible or (child:IsA("CanvasGroup") and child.GroupTransparency >= 1) then
					continue
				end
				local full = rect(child)
				local here = path .. "." .. child.Name
				local seen = if clip then cut(full, clip) else nil
				table.insert(items, { object = child, path = here, full = full, seen = seen, area = area, scrolls = scrolls })
				local inner = if child.ClipsDescendants then seen else clip
				walk(child, here, inner, scrolls or child:IsA("ScrollingFrame"))
			elseif child:IsA("Folder") then
				walk(child, path .. "." .. child.Name, clip, scrolls)
			end
		end
	end
	walk(root, root.Name, { x0 = 0, y0 = 0, x1 = view.AbsoluteSize.X, y1 = view.AbsoluteSize.Y }, false)
end

local function hasText(object: Instance): boolean
	return (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox"))
		and object.Text ~= ""
		and object.TextTransparency < 1
end

local function contains(a: Rect, b: Rect): boolean
	return a.x0 <= b.x0 + 1 and a.y0 <= b.y0 + 1 and a.x1 >= b.x1 - 1 and a.y1 >= b.y1 - 1
end

-- Checks everything that is visible right now. It waits a few frames for each screen size.
function UiFit.check(guis: { ScreenGui }, options: Options?): { Problem }
	local o: Options = options or {}
	local screens = o.screens or UiFit.SCREENS
	local minTap, minText = o.minTap or 40, o.minText or 9
	local topInset = o.topInset or math.max(GuiService:GetGuiInset().Y, 36)
	local player = game:GetService("Players").LocalPlayer
	local parent = o.parent or (if player then player:FindFirstChildOfClass("PlayerGui") else game:GetService("CoreGui"))

	local problems: { Problem } = {}
	local parked: { [string]: number } = {} -- how many screens something is completely outside of
	local away: { Problem } = {}

	for _, screen in screens do
		local holder = Instance.new("ScreenGui")
		holder.Name = "UiFitCheck"
		holder.ResetOnSpawn = false
		holder.ScreenInsets = Enum.ScreenInsets.None
		local view = Instance.new("Frame")
		view.BackgroundTransparency = 1
		view.Size = UDim2.fromOffset(screen.width, screen.height)
		view.Position = UDim2.fromOffset(0, 20000) -- out of sight
		view.Parent = holder

		local ok, err = pcall(function()
			local roots = {}
			for _, gui in guis do
				if gui:IsA("ScreenGui") and gui.Enabled then
					local area = areaFor(gui, screen, topInset)
					table.insert(roots, { frame = copyInto(gui, area, view), area = area })
				end
			end
			holder.Parent = parent
			for _ = 1, 3 do
				task.wait()
			end
			if math.abs(view.AbsoluteSize.X - screen.width) > 1 then
				error("The UI could not be laid out. Keep the Studio window open and visible while this runs.", 0)
			end

			local items: { Item } = {}
			for _, root in roots do
				collect(root.frame, root.area, view, items)
			end
			local function add(item: Item, problem: string, detail: string): Problem
				return { screen = screen.name, path = item.path, problem = problem, detail = detail }
			end

			local buttons: { Item } = {}
			for _, item in items do
				local object, full, area = item.object, item.full, item.area
				local isButton = object:IsA("GuiButton")
				if not (isButton or hasText(object)) or size(full) <= 0 then
					continue
				end
				if not item.scrolls then
					local inside = cut(full, area)
					local out = math.max(area.x0 - full.x0, area.y0 - full.y0, full.x1 - area.x1, full.y1 - area.y1)
					if not inside then
						parked[item.path] = (parked[item.path] or 0) + 1
						table.insert(away, add(item, "off-screen", "completely outside the screen"))
						continue
					elseif out > 2 then
						-- A full-screen backdrop is meant to reach past the edges.
						if not contains(full, area) then
							table.insert(problems, add(item, "off-screen", string.format("%d px past the edge", math.round(out))))
						end
					end
				end
				if not item.seen then
					continue
				end
				if hasText(object) then
					local text = object :: TextLabel
					if not text.TextFits and text.TextTruncate == Enum.TextTruncate.None then
						table.insert(problems, add(item, "cut-text", string.format("%q", text.Text:sub(1, 40))))
					elseif screen.touch then
						-- TextScaled ignores TextSize, so work back from the height, which is about 1.5 times the size.
						local textSize = if text.TextScaled then text.TextBounds.Y / 1.5 else text.TextSize
						if textSize > 0 and textSize < minText then
							table.insert(problems, add(item, "tiny-text", string.format("text size %d", math.round(textSize))))
						end
					end
				end
				if isButton then
					table.insert(buttons, item)
					local w, h = full.x1 - full.x0, full.y1 - full.y0
					if screen.touch and math.min(w, h) < minTap - 0.5 then
						table.insert(problems, add(item, "small-button", string.format("%d x %d px", math.round(w), math.round(h))))
					end
					if screen.touch and o.jumpButton ~= false then
						local jump = jumpRect(screen)
						if cut(item.seen, jump) and not contains(item.seen, jump) then
							table.insert(problems, add(item, "under-jump", "overlaps the jump button"))
						end
					end
				end
			end

			for i, a in buttons do
				for j = i + 1, #buttons do
					local b = buttons[j]
					local seenA, seenB = a.seen :: Rect, b.seen :: Rect
					local shared = cut(seenA, seenB)
					-- A button inside another one, or a backdrop behind a panel, is done on purpose.
					if not shared or contains(seenA, seenB) or contains(seenB, seenA) then
						continue
					end
					if size(shared) >= 0.05 * math.min(size(seenA), size(seenB)) then
						table.insert(problems, add(a, "overlap", "shares space with " .. b.path))
					end
				end
			end
		end)
		holder:Destroy()
		if not ok then
			error(err, 0)
		end
	end

	-- Something outside every screen is parked there on purpose, such as a panel that slides in.
	for _, problem in away do
		if parked[problem.path] < #screens then
			table.insert(problems, problem)
		end
	end
	return problems
end

-- Groups the problems by object, so one mistake on five screens is one line.
function UiFit.report(problems: { Problem }): string
	local order, groups = {}, {}
	for _, p in problems do
		local key = p.path .. "|" .. p.problem
		if not groups[key] then
			groups[key] = { first = p, screens = {} }
			table.insert(order, key)
		end
		if not table.find(groups[key].screens, p.screen) then
			table.insert(groups[key].screens, p.screen)
		end
	end
	local lines, used = {}, {}
	for _, key in order do
		local group = groups[key]
		local p = group.first
		table.insert(lines, string.format("%s: %s (%s) on %s", p.problem, p.path, p.detail, table.concat(group.screens, ", ")))
		used[p.problem] = true
	end
	for problem in used do
		table.insert(lines, string.format("  %s: %s", problem, UiFit.ADVICE[problem]))
	end
	table.insert(lines, string.format("%d thing(s) to fix", #order))
	return table.concat(lines, "\n")
end

return UiFit
