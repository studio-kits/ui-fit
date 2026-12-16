return function(t, modules)
	local UiFit = modules.UiFit
	local PHONE = { name = "phone", width = 667, height = 375, touch = true }
	local DESKTOP = { name = "desktop", width = 1920, height = 1080 }
	local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")

	local function make(class, props, children)
		local inst = Instance.new(class)
		for key, value in props do
			inst[key] = value
		end
		for _, child in children or {} do
			child.Parent = inst
		end
		return inst
	end
	local function screenGui(children, props)
		props = props or {}
		props.Name = props.Name or "Hud"
		props.ScreenInsets = props.ScreenInsets or Enum.ScreenInsets.None
		return make("ScreenGui", props, children)
	end
	local function button(name, x, y, w, h, props)
		local b = make("TextButton", { Name = name, Text = "", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h) })
		for key, value in props or {} do
			b[key] = value
		end
		return b
	end
	-- Problems as "screen problem path", sorted.
	local function found(guis, screens, options)
		options = options or {}
		options.screens = screens or { PHONE, DESKTOP }
		options.parent = playerGui
		local list = {}
		for _, p in UiFit.check(guis, options) do
			table.insert(list, p.screen .. " " .. p.problem .. " " .. p.path)
		end
		table.sort(list)
		return table.concat(list, "; ")
	end

	t.test("a UI that fits has no problems", function()
		local gui = screenGui({
			button("Shop", 20, 20, 120, 50),
			button("Corner", 0, 0, 100, 50, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.5) }),
		})
		t.expect.equal(found({ gui }), "")
	end)

	t.test("finds what runs off a small screen only", function()
		t.expect.equal(found({ screenGui({ button("Wide", 500, 100, 300, 50) }) }), "phone off-screen Hud.Wide")
	end)

	t.test("top bar and notch make the usable area smaller", function()
		local notch = { name = "notch", width = 932, height = 430, touch = true, notch = 59 }
		local gui = screenGui({
			button("Edge", 0, 0, 60, 60, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0) }),
			button("Tall", 0, 0, 60, 400),
		}, { ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets })
		t.expect.equal(found({ gui }, { notch }, { topInset = 58 }), "notch off-screen Hud.Tall")
	end)

	t.test("finds overlapping buttons, also across two ScreenGuis", function()
		local a = screenGui({ button("Run", 100, 100, 100, 50) }, { Name = "A" })
		local b = screenGui({ button("Drop", 150, 120, 100, 50) }, { Name = "B" })
		t.expect.equal(found({ a, b }, { DESKTOP }), "desktop overlap A.Run")
	end)

	t.test("a close button on a backdrop is fine", function()
		local gui = screenGui({
			button("Backdrop", 0, 0, 0, 0, { Size = UDim2.fromScale(1, 1) }),
			button("Close", 200, 100, 60, 60, { ZIndex = 2 }),
		})
		t.expect.equal(found({ gui }), "")
	end)

	t.test("content inside a scrolling list may be out of view", function()
		local list = make("ScrollingFrame", { Name = "List", Position = UDim2.fromOffset(100, 20), Size = UDim2.fromOffset(200, 200) }, {
			button("First", 0, 0, 180, 50),
			button("Last", 0, 900, 180, 50),
		})
		local under = button("Under", 100, 230, 180, 50)
		t.expect.equal(found({ screenGui({ list, under }) }), "")
	end)

	t.test("small buttons count on touch screens only", function()
		local gui = screenGui({ button("X", 300, 100, 24, 24) })
		t.expect.equal(found({ gui }), "phone small-button Hud.X")
		t.expect.equal(found({ gui }, nil, { minTap = 20 }), "")
	end)

	t.test("finds cut and tiny text", function()
		local function label(name, text, y, w, h, textSize)
			return make("TextLabel", { Name = name, Text = text, TextSize = textSize, Position = UDim2.fromOffset(100, y), Size = UDim2.fromOffset(w, h) })
		end
		local scaled = label("Scaled", "Hello", 250, 200, 9, 20)
		scaled.TextScaled = true
		local gui = screenGui({
			scaled,
			label("Fits", "Hello", 50, 200, 40, 20),
			label("Cut", "This sentence is far too long for its box", 100, 60, 20, 20),
			label("Tiny", "Hello", 150, 200, 40, 6),
		})
		t.expect.equal(found({ gui }, { PHONE }), "phone cut-text Hud.Cut; phone tiny-text Hud.Scaled; phone tiny-text Hud.Tiny")
	end)

	t.test("finds buttons under the jump button", function()
		local gui = screenGui({ button("Use", 0, 0, 60, 60, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -20) }) })
		t.expect.equal(found({ gui }, { PHONE }), "phone under-jump Hud.Use")
		t.expect.equal(found({ gui }, { PHONE }, { jumpButton = false }), "")
		local notch = { name = "notch", width = 932, height = 430, touch = true, notch = 59 }
		gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
		t.expect.equal(found({ gui }, { notch }), "notch under-jump Hud.Use")
	end)

	t.test("ignores hidden things and panels parked off-screen", function()
		local gui = screenGui({
			make("Frame", { Name = "Menu", Visible = false }, { button("A", 5000, 0, 50, 50) }),
			button("Parked", -900, 100, 200, 50),
		})
		local off = screenGui({ button("B", 1900, 0, 100, 50) }, { Enabled = false })
		t.expect.equal(found({ gui, off }), "")
	end)

	t.test("UIScale on a ScreenGui scales the contents", function()
		local gui = screenGui({
			make("UIScale", { Scale = 0.5 }),
			button("Right", 0, 0, 100, 100, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0) }),
			button("Wide", 0, 300, 1200, 100),
		})
		t.expect.equal(found({ gui }, { PHONE }), "")
		t.expect.equal(found({ gui }, { PHONE }, { minTap = 60 }), "phone small-button Hud.Right; phone small-button Hud.Wide")
	end)

	t.test("leaves the UI alone, runs no copied scripts and cleans up", function()
		local gui = screenGui({ button("A", 600, 10, 100, 50) })
		local code = Instance.new("LocalScript")
		code.Parent = gui:FindFirstChild("A")
		local seen = {}
		local watch = playerGui.DescendantAdded:Connect(function(inst)
			if inst:IsA("LuaSourceContainer") then
				table.insert(seen, inst)
			end
		end)
		found({ gui })
		watch:Disconnect()
		t.expect.equal(#seen, 0)
		t.expect.equal(gui.Parent, nil)
		t.expect.equal(#gui:GetDescendants(), 2)
		t.expect.equal(playerGui:FindFirstChild("UiFitCheck"), nil)
	end)

	t.test("the report says each thing once", function()
		local text = UiFit.report(UiFit.check({ screenGui({ button("Wide", 500, 100, 1500, 50) }) }, { screens = { PHONE, DESKTOP }, parent = playerGui }))
		t.expect.truthy(text:find("Hud.Wide", 1, true))
		t.expect.truthy(text:find("on phone, desktop", 1, true))
		t.expect.truthy(text:find("1 thing(s) to fix", 1, true))
	end)
end
