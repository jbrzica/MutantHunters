--!strict
-- Local glassware for the nearest generated labs. Gameplay parts and placement stay on the server.
local Tags = game:GetService("CollectionService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local LabVisibility = require(Shared.Logic.LabVisibility)
local Rarities = require(Shared.Config.RarityConfig).Rarities
local Controller = {}
local TAG = "MH_ResearchLab"
local cf, rot, v, rgb = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local slate, trim, silver = rgb(31, 46, 65), rgb(87, 112, 131), rgb(199, 214, 220)
local cyan, amber = rgb(55, 241, 222), rgb(253, 172, 49)
local phaseColor: { [string]: Color3 } = {
	Offline = trim,
	Idle = rgb(103, 173, 244),
	Active = cyan,
	Paused = amber,
	Ready = rgb(165, 250, 86),
}

local function make(p: Instance, name: string, at: CFrame, size: Vector3, color: Color3, glow: boolean?): Part
	local b = Instance.new("Part")
	b.Name = name
	b.Anchored = true
	b.CanTouch = false
	b.CanCollide = false
	b.CanQuery = false
	b.CastShadow = false
	b.CFrame = at
	b.Size = size
	b.Color = color
	b.Material = if glow then Enum.Material.Neon else Enum.Material.Metal
	b.Parent = p
	return b
end
local function disc(p: Instance, o: CFrame, d: number, h: number, tint: Color3, glow: boolean?): Part
	local b = make(p, "Seal", o * rot(0, 0, math.pi / 2), v(h, d, d), tint, glow)
	b.Shape = Enum.PartType.Cylinder
	return b
end
local function glass(p: Instance, o: CFrame, d: number, h: number, tint: Color3?)
	local b = disc(p, o, d, h, tint or cyan)
	b.Material = Enum.Material.SmoothPlastic
	b.Name = "Containment"
	b.Transparency = 0.84
end

-- Physical readouts are occluded by walls and disappear with the streamed room.
local function sign(p: Instance, at: CFrame, w: number, h: number, text: string, ink: Color3)
	local plate = make(p, "Display", at, v(w, h, 0.12), rgb(9, 22, 38))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.MaxDistance = 50
	gui.CanvasSize = Vector2.new(w * 52, h * 52)
	gui.Parent = plate
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.94, 0.84)
	label.Position = UDim2.fromScale(0.03, 0.08)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = ink
	label.Text = text
	label.Parent = gui
end

local function gallery(p: Instance, o: CFrame, index: number)
	local navy = rgb(15, 29, 48)
	local gold = rgb(255, 191, 79)
	-- The upper fascia sits above the chamber lids, clear of the glass.
	local fascia = o * cf(-2.3, 11.42, -3.24)
	for _, s in { -1, 1 } do
		make(p, "Suspension", fascia * cf(s * 10.4, 1.76, 0), v(0.25, 2.1, 0.24), slate)
	end
	make(p, "Fascia", fascia, v(26.9, 2.7, 0.26), navy)
	sign(
		p,
		fascia * cf(0, 0, 0.19) * rot(0, math.pi, 0),
		10.4,
		1.55,
		string.format("LAB  %02d   /   GENETICS", index),
		cyan
	)
	for _, s in { -1, 1 } do
		for i = 0, 9 do
			local angle = i * 0.68
			local y = 0.73 * math.sin(angle)
			local x = s * (5.9 + i * 0.74)
			make(p, "BasePair", fascia * cf(x, 0, 0.18), v(0.092, math.max(0.1, 2 * math.abs(y)), 0.08), trim)
			for _, strand in { -1, 1 } do
				local bead = make(
					p,
					"Helix",
					fascia * cf(x, y * strand, 0.28 + 0.07 * strand * math.cos(angle)),
					v(0.36, 0.36, 0.36),
					if strand == 1 then cyan else gold,
					true
				)
				bead.Shape = Enum.PartType.Ball
			end
		end
		-- Recessed overhead ducts follow the chamber banks.
		make(p, "Conduit", o * cf(10 * s, 13.35, -1), v(1.6, 0.62, 31), trim)
		for i = -2, 2 do
			make(p, "Rib", o * cf(10 * s, 12.99, i * 6), v(1.96, 0.19, 0.67), slate)
		end
	end
	local lamp = o * cf(-2, 12.88, 4)
	for i = 0, 11 do
		local at = lamp * rot(0, i * math.pi / 6, 0) * cf(0, 0, 4)
		make(p, "LampHousing", at, v(2.26, 0.47, 0.63), navy)
		make(p, "Halo", at * cf(0, -0.25, 0), v(1.93, 0.08, 0.32), if i % 3 == 0 then cyan else silver, true)
	end
	-- Low floor inlays lead from the doorway to the existing deposit disc.
	for i = 0, 3 do
		local at = o * cf(-1.3 - 1.42 * i, 0.255, 11)
		for _, s in { -1, 1 } do
			make(p, "Chevron", at * cf(0, 0, s * 0.42) * rot(0, -s * 0.61, 0), v(0.24, 0.05, 1.16), gold, true)
		end
	end
	for i = 0, 11 do
		local at = o * cf(-10, 0.24, 11) * rot(0, i * math.pi / 6, 0) * cf(0, 0, 3.98)
		make(p, "Intake", at, v(1.95, 0.06, 0.55), navy)
		make(p, "IntakeLight", at * cf(0, 0.05, 0), v(1.49, 0.045, 0.15), gold, true)
	end
	sign(p, o * cf(-10, 10.15, 16.76), 10, 1.54, "CAPSULE   /   INTAKE", gold)
	-- A vault for samples, with contrasting warm and cold storage drawers.
	for i = 0, 2 do
		local f = o * cf(-16.09, 1.65, 7.1 - i * 4.05)
		make(p, "ColdStorage", f, v(1.69, 2.79, 3.98), navy)
		for j = -1, 1 do
			local front = f * cf(0.88, 0.79 * j, 0)
			make(p, "Drawer", front, v(0.12, 0.69, 3.65), trim)
			make(p, "Pull", front * cf(0.12, 0, 0), v(0.13, 0.14, 1.72), silver)
			make(p, "Latch", front * cf(0.09, 0, 1.43), v(0.07, 0.2, 0.29), if i == 0 then gold else cyan, true)
		end
	end
end

local function chamber(p: Instance, o: CFrame, slot: number)
	local accent = if slot <= 4 then rgb(162, 139, 250) else rgb(58, 205, 190)
	local face = o * cf(0, 9.25, 2.49) * rot(0, math.pi, 0)
	sign(p, face, 2.3, 0.73, string.format("POD  %02d", slot), accent)
	disc(p, o * cf(0, 0.31, 0), 5.18, 0.15, slate)
	for i = 0, 5 do
		local ring = o * rot(0, i * math.pi / 3, 0) * cf(0, 0.4, 2.36)
		make(p, "Locator", ring, v(1.04, 0.07, 0.17), cyan, true)
	end
	disc(p, o * cf(0, 0.5, 0), 4.45, 0.35, trim)
	disc(p, o * cf(0, 1.52, 0), 4.36, 0.11, accent, true)
	glass(p, o * cf(0, 5.25, 0), 4.5, 7.1, accent)
	disc(p, o * cf(0, 8.87, 0), 4.55, 0.12, accent, true)
	disc(p, o * cf(0, 9.25, 0), 4.9, 0.6, slate)
	disc(p, o * cf(0, 9.77, 0), 3.7, 0.46, silver)
	disc(p, o * cf(0, 11.8, 0), 1.2, 3.8, trim)
	for _, s in { -1, 1 } do
		local upright = o * cf(1.69 * s, 5.28, -1.47)
		make(p, "Stanchion", upright, v(0.39, 7.55, 0.46), slate)
		make(p, "Strip", upright * cf(0, 1.22, 0.24), v(0.13, 3.66, 0.05), cyan, true)
	end
end

local function interior(p: Instance, lab: Instance, floor: BasePart)
	local origin = floor.CFrame * cf(0, -0.1, 0)
	gallery(p, origin, tonumber(lab:GetAttribute("LabIndex")) or 0)
	for i = 0, 2 do
		local lamp = origin * cf(13.45, 8.48, -10 + i * 8)
		make(p, "Arm", lamp * cf(1.65, 0, 0), v(3.65, 0.25, 0.3), slate)
		make(p, "Shade", lamp, v(1.49, 0.42, 4.7), slate)
		local tube = make(p, "Task lamp", lamp * cf(0, -0.23, 0), v(1.12, 0.08, 4.28), rgb(255, 176, 81), true)
		local warm = Instance.new("PointLight")
		warm.Color = rgb(255, 182, 112)
		warm.Brightness = 1.7
		warm.Range = 8
		warm.Parent = tube
	end
	local pad = origin * cf(-2, 0.43, 4)
	make(p, "LandingDeck", pad, v(6.11, 0.07, 6.11), slate)
	for i = 0, 3 do
		local band = pad * rot(0, i * math.pi / 2, 0)
		make(p, "Threshold", band * cf(0, 0.06, 2.79), v(5.7, 0.05, 0.15), cyan, true)
		make(p, "Corner", band * cf(2.85, 0.06, 2.85), v(0.53, 0.08, 0.53), amber, true)
	end
	for i = -1, 1 do
		make(p, "Hunter mark", pad * cf(i * 0.81, 0.05, 0) * rot(0, -0.31, 0), v(0.43, 0.045, 2.74 - i * 0.36), silver)
	end
	for _, b in lab:GetChildren() do
		if b:IsA("BasePart") and b:GetAttribute("Slot") then
			chamber(
				p,
				cf(b.Position.X, origin.Y, b.Position.Z) * origin.Rotation,
				tonumber(b:GetAttribute("Slot")) or 0
			)
		end
	end
	for _, s in { -1, 1 } do
		local f = origin * cf(s * 6, 0, 0)
		make(p, "Soffit", f * cf(0, 13.43, 0), v(3, 0.91, 34), slate)
		make(p, "Light", f * cf(0, 12.95, 0), v(0.6, 0.13, 32), rgb(104, 161, 182), true)
		make(p, "FloorTrack", f * cf(0, 0.21, 6), v(0.54, 0.06, 22), slate)
		make(p, "Guide", f * cf(0, 0.25, 6), v(0.11, 0.04, 21.8), cyan, true)
		-- Interior wall panels break up the reflective white shell without changing any doors.
		local side = origin * cf(s * 17.22, 9.56, 0)
		make(p, "Liner", side, v(0.35, 7.44, 34.8), trim)
		for j = -2, 2 do
			local panel = side * cf(-0.2 * s, 0, 6.7 * j)
			make(p, "VentedPanel", panel, v(0.3, 6.68, 6.52), rgb(130, 153, 167))
			make(p, "Vent", panel * cf(-0.18 * s, 2.4, 0), v(0.08, 0.42, 4.87), slate)
			make(p, "Indicator", panel * cf(-0.23 * s, 2.4, 1.76), v(0.05, 0.12, 0.72), cyan, true)
		end
		local rail = origin * cf(0, 6.6, 16.9 * s)
		if s < 0 then
			make(p, "Skirting", origin * cf(0, 0.68, -16.96), v(32, 0.9, 0.52), trim)
			make(p, "Backdrop", rail, v(33, 11.4, 0.65), slate)
			for i = -2, 2 do
				make(p, "Panel", rail * cf(i * 6.45, 0, 0.43), v(6.23, 9.8, 0.28), trim)
				make(p, "Strip", rail * cf(i * 6.45, 3.78, 0.59), v(5.1, 0.16, 0.09), cyan, true)
			end
		end
	end
	local wall = origin * cf(-16.85, 5.9, 3)
	make(p, "SpecimenLibrary", wall, v(0.88, 10.6, 12), slate)
	for i = -1, 1 do
		local shelf = wall * cf(0.73, 2.65 * i, 0)
		make(p, "Shelf", shelf, v(1.42, 0.27, 11.6), silver)
		for j = -3, 3 do
			local bottle = shelf * cf(0.27, 1, j * 1.52)
			local tints = { rgb(135, 191, 81), rgb(59, 158, 156), rgb(241, 147, 55), rgb(146, 105, 219) }
			local h = 1.13 + 0.19 * ((j + 2 * i) % 4)
			local vial = disc(p, bottle * cf(0, h / 2 - 0.8, 0), 0.83, h, tints[1 + (j + i) % 4])
			vial.Material = Enum.Material.SmoothPlastic
			vial.Transparency = 0.16
			disc(p, bottle * cf(0, h - 0.68, 0), 0.91, 0.25, trim)
			if j % 2 == 0 then
				disc(p, bottle * cf(0, -0.41, 0), 0.86, 0.2, silver)
			end
		end
	end
	local light = Instance.new("PointLight")
	light.Color = rgb(180, 234, 255)
	light.Range = 22
	light.Brightness = 0.48
	light.Parent = make(p, "Skylight", origin * cf(0, 12.8, -3), v(3.2, 0.28, 6), rgb(98, 143, 158), true)
end

local function readings(p: Instance, lab: Instance, floor: BasePart)
	local tier = tonumber(lab:GetAttribute("UpgradeLevel")) or 0
	for i = 1, 4 do
		local t = floor.CFrame * cf(16.55, 10.3, 1.32 * i + 6)
		make(p, "Level", t, v(0.36, 2, 0.86), if i <= tier then amber else trim, i <= tier)
	end
	for _, b in lab:GetChildren() do
		if not b:IsA("BasePart") or not b.Name:match("^ResearchBench%d+$") then
			continue
		end
		local phase = tostring(b:GetAttribute("ResearchPhase") or "Offline")
		local light = phaseColor[phase] or trim
		local id = b.Name:match("%d+$") or "?"
		local display = b.CFrame * cf(2.52, 8.35, 0) * rot(0, math.pi / 2, 0)
		sign(
			p,
			display,
			5.9,
			1.31,
			"BAY 0" .. id .. "   /   " .. string.upper(phase),
			if phase == "Offline" then silver else light
		)
		local sample = Rarities[tostring(b:GetAttribute("SampleRarity") or "")]
		local t = b.CFrame * cf(-0.45, 1.72, 0)
		make(p, "Status", t * cf(-1.72, -0.35, 0), v(0.08, 0.33, 5.6), light, true)
		disc(p, t * cf(0, 0.2, 0), 2.42, 0.38, slate)
		glass(p, t * cf(0, 1.44, 0), 2, 2.16)
		disc(p, t * cf(0, 2.55, 0), 2.16, 0.24, light, true)
		disc(p, t * cf(0, 2.82, 0), 2.3, 0.32, trim)
		if sample then
			local color = sample.Color
			local crystal = make(
				p,
				"Sample",
				t * cf(0, 1.45, 0) * rot(0.53, 0, 0.68),
				v(1, 1, 1),
				rgb(color[1], color[2], color[3]),
				true
			)
			crystal.Transparency = 0.15
		end
	end
end

type Entry = { floor: BasePart, root: Folder, readout: Folder, signature: string, count: number }
local shown: { [Instance]: Entry } = {}
local function retire(lab: Instance)
	local entry = shown[lab]
	if entry then
		entry.root:Destroy()
		shown[lab] = nil
	end
end
local function show(lab: Instance, floor: BasePart)
	-- Slots and benches can stream in after the tagged model.
	local keys = { tostring(lab:GetAttribute("UpgradeLevel")) }
	local count = 0
	for _, b in lab:GetChildren() do
		if b:IsA("BasePart") and b:GetAttribute("Slot") then
			count += 1
		end
		if b.Name:match("^ResearchBench%d+$") then
			table.insert(
				keys,
				b.Name .. tostring(b:GetAttribute("ResearchPhase")) .. tostring(b:GetAttribute("SampleRarity"))
			)
		end
	end
	local signature = table.concat(keys, "/")
	local entry = shown[lab]
	if not entry or floor ~= entry.floor or count ~= entry.count or not entry.root.Parent then
		retire(lab)
		local root = Instance.new("Folder")
		root.Name = "LabDetails"
		interior(root, lab, floor)
		local readout = Instance.new("Folder")
		readout.Name = "Readings"
		readout.Parent = root
		root.Parent = floor
		entry = { floor = floor, root = root, readout = readout, signature = "", count = count }
		shown[lab] = entry
	end
	if entry.signature ~= signature then
		entry.signature = signature
		entry.readout:ClearAllChildren()
		readings(entry.readout, lab, floor)
	end
end
local function update(eye: Vector3)
	local choices: { LabVisibility.Candidate } = {}
	local indexed: { [number]: { lab: Instance, floor: BasePart } } = {}
	for _, lab in Tags:GetTagged(TAG) do
		local floor = lab:FindFirstChild("Floor")
		local id = lab:GetAttribute("LabIndex")
		if type(id) == "number" and floor and floor:IsA("BasePart") and floor:IsDescendantOf(workspace) then
			table.insert(choices, { id = id, distance = (eye - floor.Position).Magnitude, shown = shown[lab] ~= nil })
			indexed[id] = { lab = lab, floor = floor }
		end
	end
	local active: { [Instance]: boolean } = {}
	for _, id in LabVisibility.nearest(choices) do
		local choice = indexed[id]
		active[choice.lab] = true
		show(choice.lab, choice.floor)
	end
	for lab in shown do
		if not active[lab] then
			retire(lab)
		end
	end
end
function Controller.Start()
	Tags:GetInstanceRemovedSignal(TAG):Connect(retire)
	task.spawn(function()
		while true do
			local camera = workspace.CurrentCamera
			if camera then
				update(camera.CFrame.Position)
			end
			task.wait(0.45)
		end
	end)
end
return Controller
