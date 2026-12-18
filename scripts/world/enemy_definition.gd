extends RefCounted
const COUNT := 49
const CELL := 32
var id: int
var name: String
var resist_element: String
var resist_ratio: float
var barrier: String
var atlas_row: int
var atlas_col: int
var first_stage: int
var attack_mode: String

func atlas_rect() -> Rect2i:
	return Rect2i((atlas_col-1)*CELL,(atlas_row-1)*CELL,CELL,CELL)

func is_valid() -> bool:
	return id in range(1,COUNT+1) and not name.is_empty() and first_stage in range(1,17) and resist_ratio >= 0 and resist_ratio <= 1 and atlas_row == floori((id-1)/7.0)+1 and atlas_col == (id-1)%7+1
