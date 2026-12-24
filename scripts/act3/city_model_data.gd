extends Resource
## Jakulo aus der Ferne, gebaut aus Level 8 mit tools/act3/build_city_far.gd. Koordinaten wie in
## Level 8. "Fels" ist der Felsklotz mit der Tür, aus dem Leo in Level 8 kommt.

@export var stone: ArrayMesh          ## Mauern, Treppen, Wasser, Rasen: je Material eine Fläche
@export var cliff: ArrayMesh          ## dasselbe für den Fels
## Meshy-Modelle: je Eintrag {scene, node, places: Array[Transform3D], cliff: bool}
@export var models: Array[Dictionary] = []
