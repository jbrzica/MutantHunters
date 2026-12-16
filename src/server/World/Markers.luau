--!strict
--[[
	Markers
	=======
	Gameplay is driven by MARKERS: parts with a CollectionService tag and a few attributes.
	The generated greybox creates them automatically; in an authored Studio world the developers place
	them by hand (MAP_BUILDING_GUIDE.md lists every tag, attribute and expected path).

	Only markers INSIDE Workspace.World are read. Runtime objects (Workspace.Runtime) are never markers.
]]

local CollectionService = game:GetService("CollectionService")

local Markers = {}

-- Tag names (stable: authored maps depend on them, never rename).
Markers.Tags = {
	LabPlot = "MH_LabPlot", -- Part. Attr LabIndex (1..MaxPlayers). Center = lab center, top = floor, Front face = door
	HubSpawn = "MH_HubSpawn", -- SpawnLocation. Where players appear.
	Station = "MH_Station", -- Part (the counter). Attr StationId (MapLayout.Hub.Stations ids)
	CapsuleSpawn = "MH_CapsuleSpawn", -- Part. Attr Tier, Region ("A"|"B"|"C"), Luck (optional, default 1)
	EnemySpawn = "MH_EnemySpawn", -- Part. Attr EnemyId, Tier, Region
	Guardian = "MH_Guardian", -- Part. Attr GuardId, EnemyId, Tier, Region
	BossArena = "MH_BossArena", -- Part (arena center). Attr BossId, Tier, Region
	Npc = "MH_NPC", -- Part (where the NPC stands). Attr NpcId
	QuestObject = "MH_QuestObject", -- Part. Attr ObjectId
	Landmark = "MH_Landmark", -- Part. Attr LandmarkId, Radius
	Checkpoint = "MH_ParkourCheckpoint", -- Part (touch pad). Attr CourseId, Index (1 = start, last = finish)
	Shortcut = "MH_Shortcut", -- Part. Attr ShortcutId, End ("A"|"B")
	Zone = "MH_Zone", -- Part (box, rotation 0/90/180/270 only). Attr ZoneName, Safe, Tier, Region, CaveLayer, StoryGate
	Reserved = "MH_Reserved", -- Part covering a reserved area. Attr ReservedId. NOTHING else may be inside.
	Gate = "MH_Gate", -- Part on a connection. Attr ConnectionId (WorldConfig.Connections)
}

-- Creates an invisible, anchored, non-colliding marker part (used by the greybox generator).
function Markers.create(
	tag: string,
	name: string,
	cframe: CFrame,
	size: Vector3,
	attributes: { [string]: any },
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = tag == Markers.Tags.Checkpoint -- only checkpoints need touch events
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.CFrame = cframe
	for key, value in attributes do
		part:SetAttribute(key, value)
	end
	CollectionService:AddTag(part, tag)
	part.Parent = parent
	return part
end

-- All tagged instances of `tag` that are inside `root` (Workspace.World).
function Markers.collect(root: Instance, tag: string): { Instance }
	local list = {}
	for _, instance in CollectionService:GetTagged(tag) do
		if instance:IsDescendantOf(root) then
			table.insert(list, instance)
		end
	end
	return list
end

-- Reads a required attribute; records a readable problem if it is missing or the wrong type.
function Markers.attr(instance: Instance, name: string, kind: string, problems: { string }): any
	local value = instance:GetAttribute(name)
	if typeof(value) ~= kind then
		table.insert(
			problems,
			string.format("%s (%s) needs attribute %s (%s)", instance:GetFullName(), instance.ClassName, name, kind)
		)
		return nil
	end
	return value
end

return Markers
