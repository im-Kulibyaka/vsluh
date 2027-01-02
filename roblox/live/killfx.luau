-- Эффект удара и убийства Organator, снятый с его модуля: вспышка колец, кровавые куски со следами, отброс, звуки.
-- shared.KillFx(тело, куда отбросить): им бьёт live/harken.luau. shared.KillRings(место, во сколько раз крупнее) - одни кольца.
-- shared.SlamFx(точка на земле, во сколько раз крупнее) - удар о землю Organator: волна, столб ветра, дым.
local api = ...
local Debris = game:GetService("Debris")
-- count - сколько частиц за раз, flat - кольца лежат поперёк удара, look - свойства излучателя
local EMITTERS = {
	{ count = 2, flat = false, look = { Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.25, 0.5, 0 }, { 1, 1, 0 } }, Lifetime = { 0.25, 0.5 }, Speed = { 0, 0 }, LightEmission = 1, Size = { { 0, 0, 0 }, { 0.375, 0.938, 0.313 }, { 1, 12.5, 0 } }, Texture = "rbxassetid://7016047535" } },
	{ count = 2, flat = false, look = { Orientation = "VelocityPerpendicular", LightEmission = 1, Transparency = { { 0, 1, 0 }, { 0.25, 0.75, 0 }, { 1, 1, 0 } }, Lifetime = { 0.5, 1 }, Speed = { 0.001, 0.001 }, Size = { { 0, 0, 0 }, { 0.375, 1.563, 0.156 }, { 1, 12.5, 0 } }, SpreadAngle = { -360, 360 }, Texture = "rbxassetid://838367768" } },
	{ count = 2, flat = false, look = { FlipbookMode = "OneShot", FlipbookFramerate = { 45, 45 }, Size = { { 0, 0.313, 0 }, { 0.375, 1.563, 0.313 }, { 1, 12.5, 0 } }, Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.25, 0, 0 }, { 0.75, 0, 0 }, { 1, 1, 0 } }, Lifetime = { 0.125, 0.25 }, Speed = { 0, 0 }, LightEmission = 1, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://10198434999" } },
	{ count = 2, flat = false, look = { FlipbookMode = "OneShot", LightEmission = 1, SpreadAngle = { -360, 360 }, ZOffset = 1, Rotation = { -360, 360 }, Transparency = { { 0, 0, 0 }, { 1, 1, 0 } }, Lifetime = { 1, 2 }, Speed = { 0, 0 }, Size = { { 0, 2.5, 0.313 }, { 1, 12.5, 0 } }, FlipbookLayout = "Grid8x8", Texture = "rbxassetid://10536350143" } },
	{ count = 5, flat = true, look = { Orientation = "VelocityPerpendicular", Rotation = { -360, 360 }, Transparency = { { 0, 0.354, 0.175 }, { 0.201, 0.698, 0.143 }, { 0.662, 0.915, 0.085 }, { 1, 1, 0 } }, Lifetime = { 0.09, 0.15 }, Speed = { 0.004, 0.004 }, SpreadAngle = { 15, 15 }, Size = { { 0, 1.267, 1.267 }, { 0.195, 12.159, 8.263 }, { 0.612, 23.811, 9.638 }, { 1, 29.89, 10.639 } }, Texture = "rbxassetid://13478831328" } },
	{ count = 3, flat = true, look = { RotSpeed = { -55, 55 }, Orientation = "VelocityPerpendicular", Rotation = { -360, 360 }, Transparency = { { 0, 0.354, 0.175 }, { 0.201, 0.698, 0.143 }, { 0.662, 0.915, 0.085 }, { 1, 1, 0 } }, Lifetime = { 0.23, 0.35 }, Speed = { 0.013, 0.013 }, SpreadAngle = { 11, 11 }, Size = { { 0, 4.107, 4.107 }, { 0.194, 16.212, 7.692 }, { 0.608, 26.851, 8.433 }, { 1, 32.17, 8.359 } }, Texture = "rbxassetid://11820076505" } },
	{ count = 4, flat = true, look = { LightEmission = 1, Orientation = "VelocityPerpendicular", Rotation = { -360, 360 }, Transparency = { { 0, 0.354, 0.175 }, { 0.201, 0.698, 0.143 }, { 0.662, 0.915, 0.085 }, { 1, 1, 0 } }, Lifetime = { 0.11, 0.17 }, Speed = { 0.005, 0.005 }, SpreadAngle = { 13, 13 }, Size = { { 0, 1.541, 1.541 }, { 0.195, 14.792, 10.052 }, { 0.612, 28.967, 11.725 }, { 1, 36.362, 12.943 } }, Texture = "rbxassetid://11198241185" } },
	{ count = 4, flat = true, look = { Lifetime = { 0.15, 0.23 }, Speed = { 0.005, 0.005 }, Brightness = 5, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://14353972558", FlipbookMode = "OneShot", SpreadAngle = { 15, 15 }, Rotation = { -360, 360 }, Transparency = { { 0, 0.423, 0.228 }, { 0.234, 0.73, 0.195 }, { 0.693, 0.899, 0.101 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", LightEmission = 1, Size = { { 0, 3.033, 3.033 }, { 0.2, 16.381, 9.979 }, { 0.633, 31.245, 11.06 }, { 1, 39.435, 9.1 } } } },
	{ count = 13, flat = true, look = { RotSpeed = { -230, 230 }, Orientation = "VelocityPerpendicular", Rotation = { -360, 360 }, Transparency = { { 0, 0.556, 0.19 }, { 0.211, 0.767, 0.166 }, { 0.701, 0.947, 0.053 }, { 1, 1, 0 } }, Lifetime = { 0.55, 2.3 }, Speed = { 0.004, 0.004 }, SpreadAngle = { 18, 18 }, Size = { { 0, 4.18, 4.18 }, { 0.237, 18.81, 10.235 }, { 0.602, 29.521, 9.704 }, { 1, 32.917, 8.882 } }, Texture = "rbxassetid://13417315210" } },
	{ count = 15, flat = true, look = { RotSpeed = { -350, 350 }, Orientation = "VelocityPerpendicular", Rotation = { -360, 360 }, Transparency = { { 0, 0.556, 0.19 }, { 0.211, 0.767, 0.166 }, { 0.701, 0.947, 0.053 }, { 1, 1, 0 } }, Lifetime = { 0.55, 2.7 }, Speed = { 0.006, 0.006 }, SpreadAngle = { 20, 20 }, Size = { { 0, 6.144, 6.144 }, { 0.237, 27.646, 15.043 }, { 0.602, 43.389, 14.263 }, { 1, 48.381, 13.055 } }, Texture = "rbxassetid://13417315284" } },
	{ count = 2, flat = false, look = { Color = { { 0, "550000" }, { 1, "550000" } }, ZOffset = 0.3, SpreadAngle = { 360, 360 }, Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.105, 0.824, 0 }, { 0.284, 0.914, 0 }, { 1, 1, 0 } }, Lifetime = { 0.25, 0.5 }, Speed = { 0.002, 0.002 }, Brightness = 5, Size = { { 0, 0, 4.727 }, { 0.1, 9.416, 4.727 }, { 0.2, 14.267, 4.727 }, { 0.3, 16.609, 4.727 }, { 0.4, 17.78, 4.727 }, { 0.5, 18.38, 4.727 }, { 0.6, 18.683, 4.727 }, { 0.7, 18.827, 4.727 }, { 0.8, 18.888, 4.727 }, { 0.9, 18.906, 4.727 }, { 1, 18.908, 4.727 }, { 1, 18.908, 4.727 } }, Texture = "rbxassetid://16074677231" } },
	{ count = 15, flat = false, look = { FlipbookFramerate = { 5, 8 }, Drag = 5, ZOffset = 8, Lifetime = { 0.9, 2 }, Speed = { 16.958, 50.874 }, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://13712007292", Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.076, 0.471, 0 }, { 1, 1, 0 } }, SpreadAngle = { 360, 360 }, Size = { { 0, 0, 6.783 }, { 0.1, 4.349, 6.783 }, { 0.2, 8.459, 6.783 }, { 0.3, 12.299, 6.783 }, { 0.4, 15.836, 6.783 }, { 0.5, 19.025, 6.783 }, { 0.6, 21.81, 6.783 }, { 0.7, 24.117, 6.783 }, { 0.8, 25.846, 6.783 }, { 0.9, 26.872, 6.783 }, { 1, 27.133, 6.783 }, { 1, 27.133, 6.783 } }, Color = { { 0, "550000" }, { 1, "550000" } } } },
	{ count = 8, flat = false, look = { Color = { { 0, "550000" }, { 1, "550000" } }, ZOffset = 0.3, Lifetime = { 0.225, 0.8 }, Speed = { 0.004, 0.004 }, Brightness = 5, Texture = "rbxassetid://12506449597", RotSpeed = { -300, 300 }, Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.099, 0.834, 0 }, { 1, 1, 0 } }, Size = { { 0, 0, 7.133 }, { 0.1, 14.208, 7.133 }, { 0.2, 21.528, 7.133 }, { 0.3, 25.062, 7.133 }, { 0.4, 26.829, 7.133 }, { 0.5, 27.734, 7.133 }, { 0.6, 28.191, 7.133 }, { 0.7, 28.409, 7.133 }, { 0.8, 28.5, 7.133 }, { 0.9, 28.528, 7.133 }, { 1, 28.531, 7.133 }, { 1, 28.531, 7.133 } }, Orientation = "VelocityPerpendicular", SpreadAngle = { 360, 360 } } },
	{ count = 3, flat = false, look = { Color = { { 0, "550000" }, { 1, "550000" } }, ZOffset = 0.3, Lifetime = { 0.225, 0.8 }, Speed = { 0.004, 0.004 }, Brightness = 5, Texture = "rbxassetid://12506449597", RotSpeed = { -300, 300 }, Rotation = { -360, 360 }, Transparency = { { 0, 1, 0 }, { 0.099, 0.834, 0 }, { 1, 1, 0 } }, Size = { { 0, 0, 7.846 }, { 0.1, 15.628, 7.846 }, { 0.2, 23.681, 7.846 }, { 0.3, 27.568, 7.846 }, { 0.4, 29.512, 7.846 }, { 0.5, 30.507, 7.846 }, { 0.6, 31.01, 7.846 }, { 0.7, 31.25, 7.846 }, { 0.8, 31.35, 7.846 }, { 0.9, 31.38, 7.846 }, { 1, 31.384, 7.846 }, { 1, 31.384, 7.846 } }, Orientation = "VelocityPerpendicular", SpreadAngle = { 15, 15 } } },
}
-- Удар о землю: ring - кольца пыли, high - высота над землёй (false - со всей площадки)
local SLAM = {
	{ count = 5, ring = true, look = { Orientation = "VelocityPerpendicular", Rotation = { -360, 360 }, Transparency = { { 0, 0.354, 0.175 }, { 0.201, 0.698, 0.143 }, { 0.662, 0.915, 0.085 }, { 1, 1, 0 } }, Lifetime = { 0.09, 0.15 }, Speed = { 0.01, 0.01 }, SpreadAngle = { 15, 15 }, Size = { { 0, 3, 3 }, { 0.195, 28.801, 19.572 }, { 0.612, 56.401, 22.83 }, { 1, 70.802, 25.201 } }, Texture = "rbxassetid://13478831328" } },
	{ count = 3, ring = true, look = { Lifetime = { 0.23, 0.35 }, Speed = { 0.031, 0.031 }, Texture = "rbxassetid://11820076505", RotSpeed = { -55, 55 }, Size = { { 0, 9.727, 9.727 }, { 0.194, 38.401, 18.221 }, { 0.608, 63.601, 19.974 }, { 1, 76.202, 19.8 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0.354, 0.175 }, { 0.201, 0.698, 0.143 }, { 0.662, 0.915, 0.085 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", SpreadAngle = { 11, 11 } } },
	{ count = 4, ring = true, look = { Lifetime = { 0.11, 0.17 }, Speed = { 0.012, 0.012 }, Texture = "rbxassetid://11198241185", Size = { { 0, 3.65, 3.65 }, { 0.195, 35.037, 23.81 }, { 0.612, 68.614, 27.774 }, { 1, 86.133, 30.657 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0.354, 0.175 }, { 0.201, 0.698, 0.143 }, { 0.662, 0.915, 0.085 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", LightEmission = 1, SpreadAngle = { 13, 13 } } },
	{ count = 4, ring = true, look = { Lifetime = { 0.15, 0.23 }, Speed = { 0.011, 0.011 }, Brightness = 5, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://14353972558", FlipbookMode = "OneShot", SpreadAngle = { 15, 15 }, Rotation = { -360, 360 }, Transparency = { { 0, 0.423, 0.228 }, { 0.234, 0.73, 0.195 }, { 0.693, 0.899, 0.101 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", LightEmission = 1, Size = { { 0, 7.185, 7.185 }, { 0.2, 38.801, 23.637 }, { 0.633, 74.01, 26.198 }, { 1, 93.41, 21.556 } } } },
	{ count = 13, ring = true, look = { Lifetime = { 0.55, 2.3 }, Speed = { 0.01, 0.01 }, Texture = "rbxassetid://13417315210", RotSpeed = { -230, 230 }, Size = { { 0, 9.901, 9.901 }, { 0.237, 44.555, 24.243 }, { 0.602, 69.927, 22.987 }, { 1, 77.972, 21.04 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0.556, 0.19 }, { 0.211, 0.767, 0.166 }, { 0.701, 0.947, 0.053 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", SpreadAngle = { 18, 18 } } },
	{ count = 15, ring = true, look = { Lifetime = { 0.55, 2.7 }, Speed = { 0.015, 0.015 }, Texture = "rbxassetid://13417315284", RotSpeed = { -350, 350 }, Size = { { 0, 14.552, 14.552 }, { 0.237, 65.486, 35.632 }, { 0.602, 102.776, 33.785 }, { 1, 114.6, 30.924 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0.556, 0.19 }, { 0.211, 0.767, 0.166 }, { 0.701, 0.947, 0.053 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", SpreadAngle = { 20, 20 } } },
	{ count = 5, high = false, look = { Drag = 5, LightEmission = 1, Rotation = { -90, -90 }, Orientation = "VelocityParallel", Lifetime = { 0.05, 0.15 }, Speed = { 148.045, 592.18 }, Brightness = 70, Size = { { 0, 37.842, 0 }, { 0.57, 5.02, 0 }, { 1, 0, 0 } }, Texture = "rbxassetid://12363818754" } },
	{ count = 3, high = false, look = { LightEmission = 1, Rotation = { -90, -90 }, Orientation = "VelocityParallel", Lifetime = { 0.052, 0.15 }, Speed = { 59.218, 592.18 }, Brightness = 70, Size = { { 0, 37.842, 0 }, { 0.198, 4.39, 0 }, { 1, 0, 0 } }, Texture = "rbxassetid://12363816474" } },
	{ count = 10, high = false, look = { Drag = 5, Lifetime = { 0.052, 1.5 }, Speed = { 14.804, 444.135 }, Brightness = 70, Texture = "rbxassetid://8747784536", Size = { { 0, 37.842, 0 }, { 0.198, 4.39, 0 }, { 1, 0, 0 } }, Rotation = { -90, -90 }, Orientation = "VelocityParallel", LightEmission = 1, Squash = { { 0, 0.972, 0 }, { 1, 0, 0 } } } },
	{ count = 4, high = false, look = { Color = { { 0, "535353" }, { 1, "535353" } }, Drag = 9, Lifetime = { 0.51, 1.7 }, Speed = { 0, 18.92 }, Brightness = 0.3, Texture = "rbxassetid://12685367098", FlipbookMode = "OneShot", RotSpeed = { -60, 60 }, SpreadAngle = { 14, 14 }, Rotation = { -360, 360 }, Transparency = { { 0, 0.703, 0 }, { 1, 1, 0 } }, LightEmission = 1, Orientation = "VelocityPerpendicular", Size = { { 0, 0, 14.804 }, { 0.1, 19.472, 14.804 }, { 0.2, 27.578, 14.804 }, { 0.3, 32.844, 14.804 }, { 0.4, 36.586, 14.804 }, { 0.5, 39.328, 14.804 }, { 0.6, 41.336, 14.804 }, { 0.7, 42.77, 14.804 }, { 0.8, 43.725, 14.804 }, { 0.9, 44.261, 14.804 }, { 1, 44.413, 14.804 }, { 1, 44.413, 14.804 } } } },
	{ count = 10, high = false, look = { Drag = 2, ZOffset = 1.028, LightInfluence = 1, Lifetime = { 0.5, 1.5 }, Speed = { 14.804, 266.481 }, Brightness = 8.315, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://12144047227", FlipbookMode = "OneShot", Squash = { { 0, 1.25, 0 }, { 1, 1.25, 0 } }, Rotation = { 90, 90 }, Transparency = { { 0, 1, 0 }, { 0.254, 0.887, 0 }, { 1, 1, 0 } }, Orientation = "VelocityParallel", Size = { { 0, 8.016, 0 }, { 1, 8.016, 0 } } } },
	{ count = 5, high = false, look = { Color = { { 0, "8c8c8c" }, { 1, "8c8c8c" } }, Lifetime = { 0.5, 0.5 }, Speed = { 0.002, 0.002 }, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://14595543880", FlipbookMode = "OneShot", Size = { { 0, 0, 8.883 }, { 0.1, 12.981, 8.883 }, { 0.2, 18.386, 8.883 }, { 0.3, 21.896, 8.883 }, { 0.4, 24.391, 8.883 }, { 0.5, 26.218, 8.883 }, { 0.6, 27.558, 8.883 }, { 0.7, 28.513, 8.883 }, { 0.8, 29.15, 8.883 }, { 0.9, 29.507, 8.883 }, { 1, 29.609, 8.883 }, { 1, 29.609, 8.883 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0.883, 0 }, { 1, 1, 0 } }, LightEmission = 1, Orientation = "VelocityPerpendicular", FlipbookFramerate = { 16, 16 }, SpreadAngle = { 20, 20 } } },
	{ count = 5, high = false, look = { Color = { { 0, "8c8c8c" }, { 1, "8c8c8c" } }, Drag = 5, Lifetime = { 0.5, 0.5 }, Speed = { 14.804, 444.135 }, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://14595543880", FlipbookMode = "OneShot", Size = { { 0, 0, 14.804 }, { 0.1, 19.472, 14.804 }, { 0.2, 27.578, 14.804 }, { 0.3, 32.844, 14.804 }, { 0.4, 36.586, 14.804 }, { 0.5, 39.328, 14.804 }, { 0.6, 41.336, 14.804 }, { 0.7, 42.77, 14.804 }, { 0.8, 43.725, 14.804 }, { 0.9, 44.261, 14.804 }, { 1, 44.413, 14.804 }, { 1, 44.413, 14.804 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0.883, 0 }, { 1, 1, 0 } }, LightEmission = 1, Orientation = "VelocityPerpendicular", FlipbookFramerate = { 16, 16 } } },
	{ count = 5, high = 0, look = { Lifetime = { 0.1, 0.1 }, Speed = { 0.003, 0.003 }, Brightness = 25, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://17143192550", FlipbookMode = "OneShot", SpreadAngle = { 10, 10 }, Rotation = { 0, 360 }, Orientation = "VelocityPerpendicular", LightEmission = 1, Size = { { 0, 0, 14.804 }, { 0.1, 19.472, 14.804 }, { 0.2, 27.578, 14.804 }, { 0.3, 32.844, 14.804 }, { 0.4, 36.586, 14.804 }, { 0.5, 39.328, 14.804 }, { 0.6, 41.336, 14.804 }, { 0.7, 42.77, 14.804 }, { 0.8, 43.725, 14.804 }, { 0.9, 44.261, 14.804 }, { 1, 44.413, 14.804 }, { 1, 44.413, 14.804 } } } },
	{ count = 5, high = 0, look = { LightInfluence = 1, Lifetime = { 0.5, 1.5 }, Speed = { 0.003, 0.003 }, Texture = "rbxassetid://15602659755", Size = { { 0, 0, 14.804 }, { 0.1, 29.663, 14.804 }, { 0.2, 39.345, 14.804 }, { 0.3, 45.57, 14.804 }, { 0.4, 49.979, 14.804 }, { 0.5, 53.206, 14.804 }, { 0.6, 55.571, 14.804 }, { 0.7, 57.262, 14.804 }, { 0.8, 58.393, 14.804 }, { 0.9, 59.032, 14.804 }, { 1, 59.218, 14.804 }, { 1, 59.218, 14.804 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0, 0 }, { 0.132, 0.806, 0 }, { 0.254, 0.946, 0 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", SpreadAngle = { 20, 20 } } },
	{ count = 5, high = 0, look = { LightInfluence = 1, Lifetime = { 0.5, 2 }, Speed = { 0.003, 0.003 }, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://14002381549", FlipbookMode = "OneShot", SpreadAngle = { 20, 20 }, Rotation = { -360, 360 }, Transparency = { { 0, 0.909, 0 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", Size = { { 0, 0, 14.804 }, { 0.1, 29.663, 14.804 }, { 0.2, 39.345, 14.804 }, { 0.3, 45.57, 14.804 }, { 0.4, 49.979, 14.804 }, { 0.5, 53.206, 14.804 }, { 0.6, 55.571, 14.804 }, { 0.7, 57.262, 14.804 }, { 0.8, 58.393, 14.804 }, { 0.9, 59.032, 14.804 }, { 1, 59.218, 14.804 }, { 1, 59.218, 14.804 } } } },
	{ count = 10, high = 0, look = { Lifetime = { 0.5, 1.5 }, Speed = { 0.003, 0.003 }, Brightness = 2, Texture = "rbxassetid://15254061120", Size = { { 0, 0, 14.804 }, { 0.1, 22.248, 14.804 }, { 0.2, 29.509, 14.804 }, { 0.3, 34.178, 14.804 }, { 0.4, 37.484, 14.804 }, { 0.5, 39.904, 14.804 }, { 0.6, 41.678, 14.804 }, { 0.7, 42.946, 14.804 }, { 0.8, 43.794, 14.804 }, { 0.9, 44.274, 14.804 }, { 1, 44.413, 14.804 }, { 1, 44.413, 14.804 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0.799, 0 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", LightEmission = 1, SpreadAngle = { 20, 20 } } },
	{ count = 10, high = 0, look = { Lifetime = { 0.5, 1.5 }, Speed = { 0.003, 0.003 }, Brightness = 2, Texture = "rbxassetid://15459014793", Size = { { 0, 0, 29.609 }, { 0.1, 29.663, 29.609 }, { 0.2, 39.345, 29.609 }, { 0.3, 45.57, 29.609 }, { 0.4, 49.979, 29.609 }, { 0.5, 53.206, 29.609 }, { 0.6, 55.571, 29.609 }, { 0.7, 57.262, 29.609 }, { 0.8, 58.393, 29.609 }, { 0.9, 59.032, 29.609 }, { 1, 59.218, 29.609 }, { 1, 59.218, 29.609 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0.926, 0 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", LightEmission = 1, SpreadAngle = { 20, 20 } } },
	{ count = 3, high = 0, look = { Lifetime = { 0.5, 1.5 }, Speed = { 0.003, 0.003 }, Brightness = 2, Texture = "rbxassetid://11995396686", Size = { { 0, 0, 14.804 }, { 0.1, 22.248, 14.804 }, { 0.2, 29.509, 14.804 }, { 0.3, 34.178, 14.804 }, { 0.4, 37.484, 14.804 }, { 0.5, 39.904, 14.804 }, { 0.6, 41.678, 14.804 }, { 0.7, 42.946, 14.804 }, { 0.8, 43.794, 14.804 }, { 0.9, 44.274, 14.804 }, { 1, 44.413, 14.804 }, { 1, 44.413, 14.804 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0.799, 0 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", LightEmission = 1, SpreadAngle = { 20, 20 } } },
	{ count = 5, high = 0, look = { Lifetime = { 0.5, 1.5 }, Speed = { 0.003, 0.003 }, Brightness = 2, Texture = "rbxassetid://14933806469", Size = { { 0, 0, 29.609 }, { 0.1, 29.663, 29.609 }, { 0.2, 39.345, 29.609 }, { 0.3, 45.57, 29.609 }, { 0.4, 49.979, 29.609 }, { 0.5, 53.206, 29.609 }, { 0.6, 55.571, 29.609 }, { 0.7, 57.262, 29.609 }, { 0.8, 58.393, 29.609 }, { 0.9, 59.032, 29.609 }, { 1, 59.218, 29.609 }, { 1, 59.218, 29.609 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0.966, 0 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", LightEmission = 1, SpreadAngle = { 20, 20 } } },
	{ count = 1, high = 0, look = { Lifetime = { 0.5, 1.5 }, Speed = { 0.003, 0.003 }, Brightness = 2, Texture = "rbxassetid://11820076505", Size = { { 0, 0, 14.804 }, { 0.1, 22.248, 14.804 }, { 0.2, 29.509, 14.804 }, { 0.3, 34.178, 14.804 }, { 0.4, 37.484, 14.804 }, { 0.5, 39.904, 14.804 }, { 0.6, 41.678, 14.804 }, { 0.7, 42.946, 14.804 }, { 0.8, 43.794, 14.804 }, { 0.9, 44.274, 14.804 }, { 1, 44.413, 14.804 }, { 1, 44.413, 14.804 } }, Rotation = { -360, 360 }, Transparency = { { 0, 0.926, 0 }, { 1, 1, 0 } }, Orientation = "VelocityPerpendicular", LightEmission = 1, SpreadAngle = { 20, 20 } } },
	{ count = 5, high = 19.321, look = { Lifetime = { 0.1, 0.1 }, Speed = { 0.003, 0.003 }, Brightness = 25, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://17143192550", FlipbookMode = "OneShot", SpreadAngle = { 10, 10 }, Rotation = { 0, 360 }, Orientation = "VelocityPerpendicular", LightEmission = 1, Size = { { 0, 0, 14.804 }, { 0.1, 12.981, 14.804 }, { 0.2, 18.386, 14.804 }, { 0.3, 21.896, 14.804 }, { 0.4, 24.391, 14.804 }, { 0.5, 26.218, 14.804 }, { 0.6, 27.558, 14.804 }, { 0.7, 28.513, 14.804 }, { 0.8, 29.15, 14.804 }, { 0.9, 29.507, 14.804 }, { 1, 29.609, 14.804 }, { 1, 29.609, 14.804 } } } },
	{ count = 5, high = 32.653, look = { Lifetime = { 0.1, 0.1 }, Speed = { 0.003, 0.003 }, Brightness = 25, FlipbookLayout = "Grid4x4", Texture = "rbxassetid://17143192550", FlipbookMode = "OneShot", SpreadAngle = { 10, 10 }, Rotation = { 0, 360 }, Orientation = "VelocityPerpendicular", LightEmission = 1, Size = { { 0, 0, 0 }, { 0.1, 6.491, 0 }, { 0.2, 9.193, 0 }, { 0.3, 10.948, 0 }, { 0.4, 12.195, 0 }, { 0.5, 13.109, 0 }, { 0.6, 13.779, 0 }, { 0.7, 14.257, 0 }, { 0.8, 14.575, 0 }, { 0.9, 14.754, 0 }, { 1, 14.804, 0 }, { 1, 14.804, 0 } } } },
}
local HITS = { 110747531848532, 84444135405978, 114831997887849, 136418574994417, 102101784494410, 100708454518827, 105305174628865 }
local BITES = { 18512264302, 18512270266, 18512265986, 18512268597 }
local SWINGS = { 101164100, 153647529 }

local function make(class, parent, properties)
	local item = Instance.new(class)
	for name, value in properties do
		item[name] = value
	end
	item.Parent = parent
	return item
end
local function pairsOf(list, build) -- точки { время, значение } в последовательность
	local points = {}
	for index, point in list do
		points[index] = build(point)
	end
	return points
end
local function numbers(list)
	return NumberSequence.new(pairsOf(list, function(point)
		return NumberSequenceKeypoint.new(point[1], point[2], math.min(point[3], 1e3))
	end))
end
local KINDS = {
	Size = numbers, Transparency = numbers,
	Color = function(list)
		return ColorSequence.new(pairsOf(list, function(point)
			return ColorSequenceKeypoint.new(point[1], Color3.fromHex(point[2]))
		end))
	end,
}
for _, name in { "Lifetime", "Speed", "Rotation", "RotSpeed", "FlipbookFramerate" } do
	KINDS[name] = function(list)
		return NumberRange.new(list[1], list[2])
	end
end
KINDS.Squash = numbers
KINDS.SpreadAngle = function(list)
	return Vector2.new(list[1], list[2])
end
local flash = make("Part", nil, { Name = "KillFlash", Size = Vector3.one * 1.25, Transparency = 1, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false })
local middle, center = make("Attachment", flash, { Name = "Middle" }), make("Attachment", flash, { Name = "Center", CFrame = CFrame.Angles(-math.pi / 2, 0, 0) })
local function emitter(info, parent)
	local item = Instance.new("ParticleEmitter")
	item.Enabled, item.Rate = false, 5
	for name, value in info.look do
		local ok, problem = pcall(function()
			item[name] = if KINDS[name] then KINDS[name](value) else value
		end)
		if not ok then
			warn("Эффект убийства: " .. name .. " " .. tostring(problem))
		end
	end
	item:SetAttribute("Count", info.count)
	item.Parent = parent
end
for _, info in EMITTERS do
	emitter(info, if info.flat then center else middle)
end
local wind = flash:Clone()
wind:ClearAllChildren()
wind.Name, wind.Size = "SlamFlash", Vector3.new(14.8, 0.05, 14.8)
do
	local spots = {}
	for _, info in SLAM do
		local key = if info.ring then "ring" else info.high
		if key and not spots[key] then -- кольца лежат на земле, остальные друг над другом
			spots[key] = make("Attachment", wind, { CFrame = if info.ring then CFrame.new() else CFrame.new(0, info.high, 0) })
		end
		emitter(info, if key then spots[key] else wind)
	end
end
local function play(part, id, volume, speed, rough)
	local sound = make("Sound", nil, { SoundId = "rbxassetid://" .. id, Volume = volume, PlaybackSpeed = speed, RollOffMaxDistance = 250 })
	if rough then
		make("DistortionSoundEffect", sound, { Level = 0.75 })
	end
	sound.Parent = part
	sound:Play()
	Debris:AddItem(sound, 7)
end

local function burst(sample, place, size)
	local spot = sample:Clone()
	spot.CFrame = place
	local whole = Instance.new("Model")
	whole.Name = "KillRings"
	spot.Parent = whole
	if size ~= 1 then
		whole:ScaleTo(size) -- частицы растут вместе с моделью
	end
	whole.Parent = workspace
	Debris:AddItem(whole, 4)
	task.delay(0.05, function() -- чтобы деталь успела появиться на экранах
		for _, item in spot:GetDescendants() do
			if item:IsA("ParticleEmitter") then
				item:Emit(item:GetAttribute("Count"))
			end
		end
	end)
end
shared.KillFx = function(body, way, still) -- still: тело не отлетает
	local at = body.Position
	burst(flash, CFrame.lookAlong(at, way), 1)
	for _ = 1, 18 do
		local bit = make("Part", nil, {
			Name = "KillBit", Size = Vector3.new(0.5 + math.random() * 0.4, 0.5 + math.random() * 0.35, 0.6 + math.random() * 0.25), Color = Color3.fromHex("420001"), Material = Enum.Material.Mud,
			CanTouch = false, CanQuery = false, CFrame = CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, 0),
		})
		bit.CollisionGroup = body.CollisionGroup
		local high, low = make("Attachment", bit, { Position = Vector3.new(0, 0.416, 0) }), make("Attachment", bit, { Position = Vector3.new(0, -0.416, 0) })
		make("Trail", bit, { Attachment0 = low, Attachment1 = high, Texture = "rbxassetid://83017286384387", Color = ColorSequence.new(Color3.fromHex("afafaf")), Lifetime = 1, MinLength = 0.271, FaceCamera = true, Transparency = NumberSequence.new(0, 1), LightInfluence = 1 })
		bit.Parent = workspace
		bit.AssemblyLinearVelocity = Vector3.new(math.random(-30, 30), math.random(10, 45), math.random(-30, 30)) + way * 25
		Debris:AddItem(bit, 10)
	end
	play(body, HITS[math.random(#HITS)], 5, 0.8, true)
	play(body, BITES[math.random(#BITES)], 3, 0.8, true)
	play(body, SWINGS[math.random(#SWINGS)], 4, 1)
	play(body, 9114228524, 6, 0.7)
	if not still and not body.Anchored then -- тело отлетает
		body:SetNetworkOwner(nil)
		Debris:AddItem(make("BodyVelocity", body, { Velocity = way * 45 + Vector3.new(0, 25, 0), MaxForce = Vector3.one * math.huge, P = 1250 }), 0.3)
	end
end
shared.KillRings = function(place, size)
	burst(flash, place, size)
end
shared.SlamFx = function(point, size)
	burst(wind, CFrame.new(point + Vector3.new(0, 0.3, 0)), size)
end
api.onStop(function()
	shared.KillFx, shared.KillRings, shared.SlamFx = nil, nil, nil
end)
return "Эффект убийства готов"
