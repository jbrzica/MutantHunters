--!strict
--[[
	ParkourLogic (pure logic)
	=========================
	Server-side validation of parkour runs. The client never says "I finished"; the server sees the
	player touch checkpoint parts and calls touch() with the time and the player's position.

	Rules:
	  - A run starts by touching checkpoint 1.
	  - Checkpoints count only in order. Touching a later one early ("skipping") does nothing.
	  - Touching an earlier one again (after a fall) keeps the progress: no long restarts.
	  - Every segment is speed-checked: distance / time must stay under MaxSpeed (teleports fail and
	    cancel the run).
	  - A run expires after MaxDurationSeconds.
	  - Finishing only REPORTS completion. Rewards are decided by QuestLogic (quest objective or a
	    one-time hidden claim), so finishing twice can never pay twice.
	No Roblox APIs and no require(). Positions are {x, y, z} arrays.
]]

export type Run = { CourseId: string, Next: number, StartedAt: number, LastAt: number, LastPos: { number } }

local ParkourLogic = {}

ParkourLogic.Defaults = {
	MaxSpeed = 55, -- studs/second between checkpoints (walk 16, jumps and falls are faster; teleports are not)
	MinSegmentSeconds = 0.25, -- two checkpoints can't be touched in the same instant
	MaxDurationSeconds = 600,
}

local function distance(a: { number }, b: { number }): number
	local dx, dy, dz = a[1] - b[1], a[2] - b[2], a[3] - b[3]
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

--[[
	Returns (newRun, result). result:
	  "Started"   run begun at checkpoint 1
	  "Advanced"  reached the next checkpoint
	  "Finished"  reached the last checkpoint (run is cleared: newRun = nil)
	  "Resumed"   touched an earlier checkpoint (no change)
	  "Skipped"   touched a checkpoint too far ahead (ignored)
	  "TooFast"   speed check failed (run cancelled)
	  "Ignored"   no run and not checkpoint 1, or a different course
]]
function ParkourLogic.touch(
	run: Run?,
	courseId: string,
	checkpointCount: number,
	index: number,
	now: number,
	position: { number },
	rules: any?
): (Run?, string)
	local r = rules or ParkourLogic.Defaults
	if run and (run.CourseId ~= courseId or now - run.StartedAt > r.MaxDurationSeconds) then
		run = nil -- touching another course or an old run starts fresh
	end
	if not run then
		if index == 1 then
			return { CourseId = courseId, Next = 2, StartedAt = now, LastAt = now, LastPos = position }, "Started"
		end
		return nil, "Ignored"
	end
	if index < run.Next then
		return run, "Resumed"
	end
	if index > run.Next then
		return run, "Skipped"
	end
	local dt = now - run.LastAt
	if dt < r.MinSegmentSeconds or distance(run.LastPos, position) / math.max(dt, 1e-3) > r.MaxSpeed then
		return nil, "TooFast"
	end
	if index >= checkpointCount then
		return nil, "Finished"
	end
	run.Next = index + 1
	run.LastAt = now
	run.LastPos = position
	return run, "Advanced"
end

return ParkourLogic
