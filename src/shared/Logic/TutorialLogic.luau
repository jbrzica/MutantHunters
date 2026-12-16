--!strict
--[[
	TutorialLogic (pure)
	====================
	Advances the saved tutorial state ({ Step, Done, Skipped }) from a facts table.
	Several steps can complete at once (a returning player who already did everything finishes
	immediately). Skip and restart are explicit player choices.
]]

local TutorialLogic = {}

export type State = { Step: number, Done: boolean, Skipped: boolean }

--[[
	Moves `state` forward while the current step's fact meets its target.
	Returns the ids of the steps completed by this call (empty when nothing changed).
]]
function TutorialLogic.advance(state: State, steps: { any }, facts: { [string]: number }): { string }
	local completed = {}
	if state.Done then
		return completed
	end
	while state.Step <= #steps do
		local step = steps[state.Step]
		if (facts[step.Fact] or 0) >= step.Target then
			table.insert(completed, step.Id)
			state.Step += 1
		else
			break
		end
	end
	if state.Step > #steps then
		state.Done = true
	end
	return completed
end

function TutorialLogic.skip(state: State)
	state.Done = true
	state.Skipped = true
end

function TutorialLogic.restart(state: State)
	state.Step = 1
	state.Done = false
	state.Skipped = false
end

-- The step to show (nil when finished or skipped).
function TutorialLogic.current(state: State, steps: { any }): any?
	if state.Done then
		return nil
	end
	return steps[state.Step]
end

return TutorialLogic
