-- Удары Locust на корточках (под низким потолком и по кнопке «ПРИСЕСТЬ»), берёт их monster.luau по имени обычной позы.
-- Голова и иглы не выше 17.5 над землёй, в том числе на полпути между позами: посчитано по скелету.
-- Чего в позе нет, то остаётся от приседа: вторая рука и ноги
local api = ...
local LOW = {
	ROAR = {
		Waist = { 2, 0, 0 }, Neck = { 58, 0, 0 }, LeftShoulder = { 22, 0, -76 }, LeftElbow = { 61, 0, 24 }, LeftWrist = { -10, 0, -17 }, RightShoulder = { 60, 0, 132 },
		RightElbow = { 111, 0, -80 }, RightWrist = { -34, 0, 0 },
	},
	STAB_BACK = {
		Waist = { -14, -26, 0 }, Neck = { 36, 34, 10 }, RightShoulder = { 55, 0, 13 }, RightElbow = { -131, 0, 25 }, RightWrist = { -143, 0, -2 },
	},
	STAB_HIT = {
		Root = { -38, 8, 0 }, Waist = { -22, 20, 0 }, Neck = { 58, -26, -6 }, RightShoulder = { 117, 0, 50 }, RightElbow = { 59, 0, -21 }, RightWrist = { -18, 0, -1 },
		LeftHip = { 108, 0, -12 }, LeftKnee = { -88, 0, 0 }, RightHip = { -14, 0, 14 }, RightKnee = { -16, 0, 0 },
	},
	STAB_AFTER = {
		Root = { -34, 4, 0 }, Waist = { -20, 10, 0 }, Neck = { 52, -12, 16 }, RightShoulder = { 63, 0, 39 }, RightElbow = { 95, 0, 11 }, RightWrist = { -34, 0, -8 },
		LeftHip = { 108, 0, -12 }, LeftKnee = { -88, 0, 0 }, RightHip = { 10, 0, 14 }, RightKnee = { -40, 0, 0 },
	},
	SCYTHE_BACK = {
		Waist = { -14, 34, 8 }, Neck = { 36, -44, -12 }, LeftShoulder = { 47, 0, -21 }, LeftElbow = { 56, 0, -4 }, LeftWrist = { -35, 0, -18 },
	},
	SCYTHE_HIT = {
		Root = { -36, -10, 0 }, Waist = { -22, -26, -6 }, Neck = { 54, 36, 8 }, LeftShoulder = { 94, 0, -32 }, LeftElbow = { 40, 0, 11 }, LeftWrist = { 20, 0, 27 },
		LeftHip = { 108, 0, -12 }, LeftKnee = { -88, 0, 0 }, RightHip = { -14, 0, 14 }, RightKnee = { -16, 0, 0 },
	},
	SCYTHE_AFTER = {
		Root = { -34, -16, 0 }, Waist = { -22, -42, -8 }, Neck = { 52, 56, 14 }, LeftShoulder = { 83, 0, -42 }, LeftElbow = { 59, 0, 43 }, LeftWrist = { 11, 0, 1 },
		LeftHip = { 108, 0, -12 }, LeftKnee = { -88, 0, 0 }, RightHip = { -14, 0, 14 }, RightKnee = { -16, 0, 0 },
	},
	IMPALE_BACK = {
		Root = { -28, 0, 0 }, Waist = { -16, 0, 0 }, Neck = { 38, 0, 10 }, LeftShoulder = { 118, 0, -107 }, LeftElbow = { 167, 0, 42 }, LeftWrist = { 11, 0, 9 },
		RightShoulder = { 51, 0, 72 }, RightElbow = { 170, 0, 34 }, RightWrist = { -107, 0, -16 }, LeftHip = { 84, 0, -16 }, LeftKnee = { -104, 0, 0 }, RightHip = { 66, 0, 16 }, RightKnee = { -104, 0, 0 },
	},
	IMPALE_HIT = {
		Root = { -44, 0, 0 }, Waist = { -28, 0, 0 }, Neck = { 70, 0, 0 }, LeftShoulder = { 120, 0, -8 }, LeftElbow = { 55, 0, 19 }, LeftWrist = { -43, 0, 17 },
		RightShoulder = { 120, 0, 15 }, RightElbow = { 70, 0, -8 }, RightWrist = { -68, 0, -5 }, LeftHip = { 104, 0, -14 }, LeftKnee = { -96, 0, 0 }, RightHip = { 88, 0, 14 }, RightKnee = { -100, 0, 0 },
	},
	IMPALE_STUCK = {
		Root = { -38, 5, 0 }, Waist = { -24, -10, 5 }, Neck = { 60, 14, 22 }, LeftShoulder = { 92, 0, 5 }, LeftElbow = { 86, 0, -5 }, LeftWrist = { -73, 0, 20 },
		RightShoulder = { 71, 0, 58 }, RightElbow = { 108, 0, -16 }, RightWrist = { -36, 0, -36 }, LeftHip = { 100, 0, -14 }, LeftKnee = { -98, 0, 0 }, RightHip = { 80, 0, 14 }, RightKnee = { -102, 0, 0 },
	},
	SWING = {
		Waist = { -8, -34, 0 }, Neck = { 32, 30, 0 }, RightShoulder = { 33, 0, 62 }, RightElbow = { 118, 0, 19 }, RightWrist = { -44, 0, 11 },
	},
	TOSS = {
		Waist = { -26, 26, 0 }, Neck = { 48, -18, 0 }, RightShoulder = { 133, 0, 34 }, RightElbow = { 85, 0, -41 }, RightWrist = { -35, 0, -2 },
	},
	SKEWER_BACK = {
		Waist = { -14, -22, 0 }, Neck = { 36, 28, 0 }, RightShoulder = { 52, 0, 10 }, RightElbow = { -142, 0, 36 }, RightWrist = { -131, 0, 5 },
	},
	SKEWER_HIT = {
		Root = { -40, 6, 0 }, Waist = { -24, 14, 0 }, Neck = { 62, -16, 0 }, RightShoulder = { 98, 0, 39 }, RightElbow = { 70, 0, -4 }, RightWrist = { -7, 0, -7 },
		LeftHip = { 108, 0, -12 }, LeftKnee = { -88, 0, 0 }, RightHip = { -14, 0, 14 }, RightKnee = { -16, 0, 0 },
	},
	SKEWER_HOLD = {
		Waist = { -10, 10, 0 }, Neck = { 38, -10, 0 },
	},
	SKEWER_POKE = {
		Waist = { -20, -14, 0 }, Neck = { 46, 16, 0 },
	},
}
-- Зеркальный укол. Ноги те же: сменив их, на полпути выпрямился бы в потолок
local function mirror(source)
	local result = {}
	for name, angle in source do
		local other = if name:find("Left") then name:gsub("Left", "Right") else name:gsub("Right", "Left")
		result[other] = { angle[1], -angle[2], -angle[3] }
	end
	return result
end
LOW.STAB_BACK_LEFT, LOW.STAB_HIT_LEFT = mirror(LOW.STAB_BACK), mirror(LOW.STAB_HIT)
for _, name in { "LeftHip", "LeftKnee", "RightHip", "RightKnee" } do
	LOW.STAB_HIT_LEFT[name] = LOW.STAB_HIT[name]
end
shared.LocustLow = LOW
api.onStop(function()
	if shared.LocustLow == LOW then
		shared.LocustLow = nil
	end
end)
return "Удары на корточках готовы"
