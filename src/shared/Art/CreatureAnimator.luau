--!strict
--[[
	CreatureAnimator
	================
	Procedural animation for CreatureFactory models (no uploaded animation assets needed).

	Every visual part of a creature carries the attribute Seg = segment name, and each segment has
	a pivot part "Seg_<name>". The animator caches, once, where every part sits relative to its
	segment pivot, then each update:
	  * computes ONE CFrame per segment from the clip (idle / move / attack / hit / recall / reveal),
	  * moves every part with a single workspace:BulkMoveTo call (cheap even for 50+ parts).
	Segment families animated by name: Head (look/nod), Body (breathing), Tail<n> (wave with phase),
	Wing* / Fin* (flap), Leg* (alternating stride), Arm* (swing). Unknown names stay rigid.

	LOD: update(..., detail = false) only moves the whole model (one PivotTo), for far creatures.
	Clips are cosmetic only: damage is decided on the server, never by an animation.

	  local anim = CreatureAnimator.new(model, plan)   -- plan = SpeciesConfig.Species[id].Plan
	  anim:play("Attack")                              -- one-shot clips: Attack, Hit, Reveal, Recall
	  anim:update(baseCFrame, time, moveSpeed01, detail)
	  anim:destroy()
]]

local CreatureAnimator = {}
CreatureAnimator.__index = CreatureAnimator

local FLOATERS = { Floater = true, Orbiter = true, Nullwing = true, Bird = false }

-- One-shot clip lengths (seconds)
local CLIP_LENGTH: { [string]: number } = { Attack = 0.45, Hit = 0.3, Reveal = 0.6, Recall = 0.35 }

type Segment = {
	Name: string,
	Kind: string, -- "Head" | "Body" | "Tail" | "Wing" | "Leg" | "Arm" | "Other"
	Index: number, -- tail index / leg order
	Side: number, -- -1 left, 1 right, 0 centre
	Front: number, -- 1 front leg, -1 back leg, 0 middle
	Pivot: CFrame, -- pivot relative to the model root
	Parts: { BasePart },
	Offsets: { CFrame }, -- part relative to the pivot
}

export type Animator = typeof(setmetatable(
	{} :: {
		Model: Model,
		Root: BasePart,
		Float: boolean,
		Segments: { Segment },
		Rigid: { BasePart },
		RigidOffsets: { CFrame },
		Clip: string?,
		ClipStart: number,
		Phase: number,
		Gaze: number,
		PartList: { BasePart },
		CFrameList: { CFrame },
	},
	CreatureAnimator
))

local function classify(name: string): (string, number, number, number)
	local side = if string.find(name, "L$") or string.find(name, "L%d*$")
		then -1
		elseif string.find(name, "R$") or string.find(name, "R%d*$") then 1
		else 0
	if string.sub(name, 1, 4) == "Tail" then
		return "Tail", tonumber(string.match(name, "%d+")) or 1, 0, 0
	elseif string.sub(name, 1, 4) == "Wing" or string.sub(name, 1, 3) == "Fin" then
		return "Wing", 1, side, 0
	elseif string.sub(name, 1, 3) == "Leg" then
		local front = if string.find(name, "^LegF") then 1 elseif string.find(name, "^LegB") then -1 else 0
		return "Leg", 1, side, front
	elseif string.sub(name, 1, 3) == "Arm" then
		return "Arm", 1, side, 0
	elseif name == "Head" then
		return "Head", 1, 0, 0
	elseif name == "Body" then
		return "Body", 1, 0, 0
	end
	return "Other", 1, side, 0
end

function CreatureAnimator.new(model: Model, plan: string?): Animator
	local root = model.PrimaryPart :: BasePart
	local rootInverse = root.CFrame:Inverse()
	local pivots: { [string]: CFrame } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			local segName = child:GetAttribute("SegPivot")
			if type(segName) == "string" then
				pivots[segName] = rootInverse * child.CFrame
			end
		end
	end
	local byName: { [string]: Segment } = {}
	local segments: { Segment } = {}
	local rigid: { BasePart } = {}
	local rigidOffsets: { CFrame } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root and d:GetAttribute("SegPivot") == nil then
			local rel = rootInverse * d.CFrame
			local segName = d:GetAttribute("Seg")
			local pivot = if type(segName) == "string" then pivots[segName] else nil
			if type(segName) == "string" and pivot then
				local segment = byName[segName]
				if not segment then
					local kind, index, side, front = classify(segName)
					segment = {
						Name = segName,
						Kind = kind,
						Index = index,
						Side = side,
						Front = front,
						Pivot = pivot,
						Parts = {},
						Offsets = {},
					}
					byName[segName] = segment
					table.insert(segments, segment)
				end
				table.insert(segment.Parts, d)
				table.insert(segment.Offsets, pivot:Inverse() * rel)
			else
				table.insert(rigid, d)
				table.insert(rigidOffsets, rel)
			end
		end
	end
	local self = setmetatable({
		Model = model,
		Root = root,
		Float = plan ~= nil and FLOATERS[plan] == true,
		Segments = segments,
		Rigid = rigid,
		RigidOffsets = rigidOffsets,
		Clip = nil :: string?,
		ClipStart = 0,
		Gaze = 0,
		Phase = math.random() * 10, -- creatures of the same species don't move in sync
		PartList = {},
		CFrameList = {},
	}, CreatureAnimator)
	return self
end

function CreatureAnimator.play(self: Animator, clip: string)
	self.Clip = clip
	self.ClipStart = os.clock()
end

-- 0..1 progress of the current one-shot clip, or nil.
local function clipProgress(self: Animator): (string?, number)
	local clip = self.Clip
	if not clip then
		return nil, 0
	end
	local length = CLIP_LENGTH[clip] or 0.4
	local p = (os.clock() - self.ClipStart) / length
	if p >= 1 then
		self.Clip = nil
		return nil, 0
	end
	return clip, p
end

local function segmentPose(segment: Segment, t: number, move: number, clip: string?, p: number, gaze: number): CFrame
	local swing = math.sin(t * (2 + move * 7))
	local kind = segment.Kind
	local pulse = if clip == "Attack" then math.sin(p * math.pi) else 0
	if kind == "Tail" then
		local a = math.sin(t * 2.2 - segment.Index * 0.7) * (0.12 + move * 0.1)
		return CFrame.Angles(0, a, 0)
	elseif kind == "Wing" then
		local flap = math.sin(t * (3 + move * 6)) * (0.18 + move * 0.25) + pulse * 0.4
		return CFrame.Angles(0, 0, -segment.Side * flap)
	elseif kind == "Leg" then
		local phase = if segment.Side * segment.Front >= 0 then 0 else math.pi
		return CFrame.Angles(math.sin(t * 8 + phase) * 0.45 * move, 0, 0)
	elseif kind == "Arm" then
		return CFrame.Angles(-pulse * 0.9 + swing * 0.08, 0, 0)
	elseif kind == "Head" then
		local look = math.sin(t * 0.6) * 0.15 + gaze
		return CFrame.Angles(-pulse * 0.35 + math.sin(t * 1.3) * 0.04, look, 0)
	elseif kind == "Body" then
		local breath = 1 + math.sin(t * 1.8) * 0.015
		return CFrame.new(0, (breath - 1) * 2, 0)
	end
	return CFrame.identity
end

--[[
	base   = where the creature stands (ground point, facing its look direction)
	time   = os.clock() or server time
	move   = 0 (standing) .. 1 (running)
	detail = true: animate segments; false: move the model as one block (far LOD)
]]
function CreatureAnimator.update(self: Animator, base: CFrame, time: number, move: number, detail: boolean)
	local t = time + self.Phase
	local clip, p = clipProgress(self)
	-- Whole-body motion: bob/hover, attack lunge, hit recoil, reveal/recall scale-like squash.
	local bob = if self.Float then math.sin(t * 1.6) * 0.35 + 0.8 else math.abs(math.sin(t * 8)) * 0.15 * move
	local lunge = if clip == "Attack" then math.sin(p * math.pi) * 1.2 else 0
	local recoil = if clip == "Hit" then math.sin(p * math.pi) * 0.5 else 0
	local sink = if clip == "Recall" then p * 1.5 elseif clip == "Reveal" then (1 - p) * 1.5 else 0
	local body = base * CFrame.new(0, bob - sink, -lunge + recoil)
	if not detail then
		self.Model:PivotTo(body)
		return
	end
	local parts = self.PartList
	local cframes = self.CFrameList
	table.clear(parts)
	table.clear(cframes)
	table.insert(parts, self.Root)
	table.insert(cframes, body)
	for i, part in self.Rigid do
		table.insert(parts, part)
		table.insert(cframes, body * self.RigidOffsets[i])
	end
	for _, segment in self.Segments do
		local pose = body * segment.Pivot * segmentPose(segment, t, move, clip, p, self.Gaze)
		for i, part in segment.Parts do
			table.insert(parts, part)
			table.insert(cframes, pose * segment.Offsets[i])
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

function CreatureAnimator.destroy(self: Animator)
	table.clear(self.Segments)
	table.clear(self.Rigid)
	table.clear(self.PartList)
	table.clear(self.CFrameList)
end

return CreatureAnimator
