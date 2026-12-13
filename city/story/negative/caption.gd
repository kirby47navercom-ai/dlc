extends Resource
## 각 컷의 글과 장면을 인스펙터에서 나란히 편집한다.
@export_file("*.tscn") var picture: String
@export var place: String
@export var question: String
@export var names: PackedStringArray
@export var observations: PackedStringArray
@export var verbs: PackedStringArray
@export var hints: PackedStringArray
@export var wrong: PackedStringArray
@export var solved: String
@export var latent: String
@export var obscured: String
@export var separated: String
