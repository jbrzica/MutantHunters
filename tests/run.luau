--[[
	Test runner. From the project root run:
	    luau tests/run.luau
	Exits with an error if any test fails.
]]

local TestKit = require("./TestKit")

local specs = {
	require("./Config.spec"),
	require("./WeightedRandom.spec"),
	require("./CapsuleLedger.spec"),
	require("./Backpack.spec"),
	require("./ResearchLogic.spec"),
	require("./MutantLogic.spec"),
	require("./EconomyMath.spec"),
	require("./CombatMath.spec"),
	require("./Enchant.spec"),
	require("./EquipmentProgression.spec"),
	require("./ProgressionTiers.spec"),
	require("./ProgressionMath.spec"),
	require("./RateLimiter.spec"),
	require("./ZoneMath.spec"),
	require("./World.spec"),
	require("./LabVisibility.spec"),
	require("./Wildlife.spec"),
	require("./Quest.spec"),
	require("./LootRoller.spec"),
	require("./DataSchema.spec"),
	require("./ProfileStore.spec"),
	require("./V4.spec"),
	require("./Companion.spec"),
	require("./Gear.spec"),
	require("./Arena.spec"),
	require("./Boss.spec"),
	require("./Event.spec"),
	require("./Meta.spec"),
}

for _, spec in specs do
	spec(TestKit)
end

local results = TestKit.results()
for _, failure in results.failures do
	print("FAIL  " .. failure)
end
print(string.format("\n%d passed, %d failed", results.passed, results.failed))
if results.failed > 0 then
	error("TESTS FAILED")
end
