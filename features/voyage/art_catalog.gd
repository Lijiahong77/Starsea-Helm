extends RefCounted
## Inspection only: mounting, unlocking and shooting are deliberately not commands here.
const RIG=preload("res://features/turrets/v01_rig.gd")
const ENEMIES=preload("res://features/enemies/enemy_art_v01.gd")
const IDS=["ship","main","point_defense","rapid","heavy","spread","anti_air","anti_armor","area","lance","interceptor","bomber","drone_carrier","drone","jammer","armored"]
const TITLES=["货船 A · 出厂外观","舰首主炮","标准点防炮","速射炮","重炮","散射炮","防空炮","反甲炮","范围炮","长枪炮","小型拦截机","中型轰炸机","无人机母机","子无人机","电子干扰机","重甲敌机"]
static func model(id:String)->Node3D:
	if id=="ship":return preload("res://features/voyage/factory_ship_a.tscn").instantiate()
	if id=="main":return preload("res://art_v01/combat/turret_01_bow_main.glb").instantiate()
	if RIG.TYPES.has(id):return RIG.TYPES[id].art.instantiate()
	return ENEMIES.MODELS[id].instantiate() if ENEMIES.MODELS.has(id) else null
