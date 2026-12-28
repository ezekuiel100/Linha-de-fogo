class_name Dossier
extends Node3D
## Pasta escondida no mapa: gira devagar e brilha um pouco. Quem recolhe é main.gd.

## Distância em que a interface passa a mostrar o marcador.
const REVEAL := 12.0

var index := 0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var cover := Color("b5832f")
	Kit.box(self, Vector3(0.34, 0.44, 0.05), Vector3(0, 0.4, 0), cover).material_override = Kit.mat(cover, 0.5)
	Kit.box(self, Vector3(0.14, 0.05, 0.055), Vector3(-0.08, 0.63, 0), cover)
	Kit.box(self, Vector3(0.3, 0.4, 0.058), Vector3(0.02, 0.41, 0), Color("efe6cf"))
	Kit.box(self, Vector3(0.12, 0.12, 0.066), Vector3(0.02, 0.44, 0), Color("a5281f"), Vector3(0, 0, PI / 4.0))
	for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	rotation.y = fposmod(rotation.y + delta * 1.2, TAU)
