extends Resource
## 두 판독법의 현장과 기록. 두 번째 조사에서 이미 확인한 진술은 건너뛸 수 있다.
@export var title: String
@export_range(0,6) var district:=0
@export var spot: String
@export var other: String
@export var witness: String
@export var offsets:=Vector2.ZERO
@export var markings:=PackedStringArray()
@export var senses:=PackedInt32Array()
@export var caption:=PackedStringArray()
@export var controls:=PackedStringArray()
@export var assistance:=PackedStringArray()
@export var benefits:=PackedStringArray()
@export var recalls:=PackedStringArray()
@export_group("기억")
@export_multiline var start:String
@export_multiline var route_a:String
@export_multiline var route_b:String
@export_multiline var finish:String
