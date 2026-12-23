extends RefCounted
## Verlängerung von Level 4 hinter dem Stollenmund (gemeinsam für extend_level_4.gd, das die
## Kollision und das Gameplay in scenes/level_4.tscn setzt, und build_cave_shells.gd, das den
## sichtbaren Fels baut). Vorwärts ist -Z.
##
##   Stollenmund (bis z -134) → Tür → Lehmgang (-134 bis -140, 3,5 m breit)
##   → Lehmhalle (-140 bis -162, 14 m breit): Treibsand von -143 bis -159, Steininseln als Weg
##   → Kluft (-162 bis -186): kein Boden, 10 m tief, Felspfeiler und ein schwebender Stein
##   → Portalkammer (-186 bis -200, 12 m breit), Portal bei -196.

const STOLLEN_END := -134.0
const GANG_END := -140.0
const GANG_HALF := 1.75
const DOOR_HALF := 1.43
const DOOR_TOP := 2.4
const HALL_HALF := 7.0
const HALL_END := -162.0
const HALL_CEIL := 5.5
const SAND_Z0 := -143.0
const SAND_Z1 := -159.0
const SAND_Y := -0.08
const KLUFT_END := -186.0
const KLUFT_FLOOR := -10.0
const CHAMBER_HALF := 6.0
const CHAMBER_END := -200.0
const CHAMBER_CEIL := 6.5
const PORTAL_Z := -196.0

## Steininseln im Treibsand: [x, z, radius]. Oberkante ISLAND_TOP.
const ISLAND_TOP := 0.2
const ISLANDS := [
	[-1.5, -144.6, 0.68],
	[0.8, -146.6, 0.66],
	[-0.6, -149.0, 0.7],
	[1.8, -150.8, 0.66],
	[0.2, -153.0, 0.68],
	[-2.0, -154.6, 0.66],
	[-0.2, -156.8, 0.7],
]

## Felspfeiler in der Kluft: [x, z, Oberkante y, radius].
const PILLARS := [
	[0.0, -164.3, 0.0, 0.9],
	[1.6, -167.0, 0.45, 0.8],
	[-0.4, -169.6, 0.9, 0.78],
	[0.6, -178.0, 0.3, 0.8],
	[-1.0, -180.9, 0.0, 0.8],
	[0.4, -183.6, 0.0, 0.8],
]

## Schwebender Stein zwischen Pfeiler 3 und 4: Mitte (Oberkante), Größe, Gleitweg.
const FLOAT_POS := Vector3(-0.6, 0.6, -172.2)
const FLOAT_SIZE := Vector3(1.8, 0.4, 1.8)
const FLOAT_TRAVEL := Vector3(0.0, 0.0, -2.4)
const FLOAT_PERIOD := 5.5
