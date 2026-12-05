extends Node3D
## 四个移动的彩色白盒标靶只用于检查监控画面是否实时更新；不是敌人 AI。
@export var travel_meters := 3.0
@export var cycle_speed := 0.7
var _origin: Vector3
var _time := 0.0

func _ready() -> void:
	_origin = position

func _process(delta: float) -> void:
	_time += delta
	position = _origin + Vector3.UP * sin(_time * cycle_speed) * travel_meters
