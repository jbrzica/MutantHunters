--!strict
-- Prints the v0.3 world, cave and quest data in readable form (used to write and check the docs).
-- Run from the project root: luau tools/world_report.luau
local WorldConfig = require("../src/shared/Config/WorldConfig")
local CaveConfig = require("../src/shared/Config/CaveConfig")
local QuestConfig = require("../src/shared/Config/QuestConfig")

local function v(a: { number }?): string
	if not a then
		return "-"
	end
	return string.format("(%g, %g, %g)", a[1], a[2], a[3])
end

print("== Tiers ==")
for tier, info in WorldConfig.Tiers do
	print(tier, info.Built, v(info.Bounds.Min), v(info.Bounds.Max))
end
print("== Connections ==")
for _, c in WorldConfig.Connections do
	print(c.Id, c.Kind, tostring(c.From), "->", tostring(c.To), c.Future and "FUTURE" or "", v(c.Position))
end
print("== Reserved ==")
for _, r in WorldConfig.ReservedAreas do
	print(r.Id, v(r.Min), v(r.Max), r.Note or "")
end
print("== Extraction routes ==")
for _, r in WorldConfig.ExtractionRoutes do
	print(r.Id, r.Kind, r.Description or "", r.TargetSeconds and table.concat(r.TargetSeconds, "-") or "")
end
print("== Boss arenas ==")
for _, a in WorldConfig.BossArenas do
	print(a.BossId, a.Region, v(a.Center), a.Radius)
end
print("== Guardians ==")
for _, g in WorldConfig.Guardians do
	print(g.GuardId, g.EnemyId, g.Region, v(g.Position))
end
print("== Enemy groups ==")
for _, g in WorldConfig.EnemyGroups do
	print(g.EnemyId, g.Region, g.Count)
end
print("== Cave layers ==")
for _, l in CaveConfig.Layers do
	print(l.Layer, l.Name, l.Region, l.StoryGate or "", v(l.Zone.Min), v(l.Zone.Max))
end
print("== Rooms ==")
for _, r in CaveConfig.Rooms do
	print(r.Id, "L" .. r.Layer, r.Name or "", r.DeadEnd and ("DEADEND: " .. tostring(r.Purpose)) or "", v(r.Center))
end
print("== Entrances ==")
for _, e in CaveConfig.Entrances do
	print(e.Id, e.Room, e.Hidden and "hidden" or "", v(e.Surface))
end
print("== Sealed doors ==")
for _, d in CaveConfig.SealedDoors do
	print(d.Id or "?", d.Room or "", d.Note or d.Message or "")
end
print("== NPC placements ==")
for _, p in CaveConfig.NpcPlacements do
	print(p.NpcId, p.Room)
end
print("== Object placements ==")
for _, p in CaveConfig.ObjectPlacements do
	print(p.ObjectId, p.Room or "", v(p.Surface))
end
print("== Landmarks ==")
for _, p in CaveConfig.LandmarkPlacements do
	print(p.LandmarkId, p.Room, p.Radius)
end
for _, p in CaveConfig.SurfaceLandmarks do
	print(p.LandmarkId, "surface", v(p.Position), p.Radius)
end
print("== Courses ==")
for _, list in { CaveConfig.Courses, CaveConfig.SurfaceCourses } do
	for _, c in list do
		print(c.CourseId, c.Room or "surface", #c.Checkpoints, c.Secret and "SECRET" or "")
	end
end
print("== Bosses/guardians in cave ==")
for _, a in CaveConfig.BossArenas do
	print(a.BossId, a.Room)
end
for _, g in CaveConfig.Guardians do
	print(g.GuardId, g.EnemyId, g.Room)
end
print("== Quests ==")
for id, q in QuestConfig.Quests do
	local objectives = {}
	for _, o in q.Objectives do
		table.insert(
			objectives,
			o.Type
				.. ":"
				.. tostring(
					o.Target
						or (o.Targets and table.concat(o.Targets, "/"))
						or (o.Sequence and table.concat(o.Sequence, ">"))
				)
		)
	end
	local r = q.Rewards or {}
	local requires = q.Requires and q.Requires.Quests and table.concat(q.Requires.Quests, ",") or ""
	print(
		id,
		q.Giver,
		q.Chapter,
		q.Name,
		"| req:",
		requires,
		q.Requires and q.Requires.Level or "",
		"| obj:",
		table.concat(objectives, "; "),
		"| rew: xp",
		r.Xp,
		"coins",
		r.Coins,
		"eggs",
		r.Eggs and table.concat(r.Eggs, ",") or "",
		"ench",
		r.Enchantment and (r.Enchantment.Type .. r.Enchantment.Level) or "",
		"clue",
		r.Clue or "",
		"chapter",
		r.Chapter or "",
		q.Repeatable and "REPEAT" or "",
		q.ExclusiveGroup or ""
	)
end
