extends RefCounted
## V1 §§6–7: fixed request schedule, no live difficulty adjustment.
const Stats = preload("res://scripts/world/enemy_variant.gd")
const TICKS_PER_SECOND := 60
const FieldDefinition = preload("res://scripts/world/battlefield_definition.gd")
const FIELDS := [
	preload("res://data/battlefields/spring.tres"),
	preload("res://data/battlefields/summer.tres"),
	preload("res://data/battlefields/autumn.tres"),
	preload("res://data/battlefields/winter.tres"),
]
const CLEARANCE_CELLS := 2
# V1 targets used the full front field. Keep the target ratios, not the old
# nominal cell counts, when excluding the two-row player clearance.
const ORIGINAL_TARGET_CELLS := [96,144,207,264,507,507,507,507,736,736,736,736,1323,1323,1323,1323]
const DATA := [
	{"stage":1, "duration":180, "cadence":12, "phases":[
		{"phase":1,"start":0,"end":36,"first":0,"last":24,"requests":3,"formation":"M","widths":[4,4,4],"depth":3,"units":[[1,"N",32,36]],"cells":36,"special":[]},
		{"phase":2,"start":36,"end":72,"first":36,"last":60,"requests":3,"formation":"M","widths":[4,4,4],"depth":3,"units":[[2,"N",32,36]],"cells":36,"special":[]},
		{"phase":3,"start":72,"end":108,"first":72,"last":96,"requests":3,"formation":"M","widths":[4,4,4],"depth":3,"units":[[3,"N",32,36]],"cells":36,"special":[]},
		{"phase":4,"start":108,"end":144,"first":108,"last":132,"requests":3,"formation":"M","widths":[4,4,4],"depth":3,"units":[[1,"N",32,20],[2,"N",32,16]],"cells":36,"special":[]},
		{"phase":5,"start":144,"end":180,"first":144,"last":168,"requests":3,"formation":"W","widths":[6,6,6],"depth":3,"units":[[3,"N",32,27],[1,"N",32,27]],"cells":54,"special":[]},
	]},
	{"stage":2, "duration":240, "cadence":14, "phases":[
		{"phase":1,"start":0,"end":48,"first":0,"last":42,"requests":4,"formation":"M","widths":[6,6,6],"depth":3,"units":[[4,"N",32,54]],"cells":54,"special":[]},
		{"phase":2,"start":48,"end":96,"first":56,"last":84,"requests":3,"formation":"M","widths":[6,6,6],"depth":3,"units":[[5,"N",32,34],[7,"N",32,20]],"cells":54,"special":[]},
		{"phase":3,"start":96,"end":144,"first":98,"last":140,"requests":4,"formation":"V","widths":[6,6,6],"depth":3,"units":[[10,"N",32,18],[1,"N",32,22]],"cells":40,"special":[]},
		{"phase":4,"start":144,"end":192,"first":154,"last":182,"requests":3,"formation":"M","widths":[6,6,6],"depth":3,"units":[[4,"N",32,27],[5,"N",32,27]],"cells":54,"special":[]},
		{"phase":5,"start":192,"end":240,"first":196,"last":238,"requests":4,"formation":"W","widths":[8,8,8],"depth":3,"units":[[10,"N",32,28],[7,"N",32,24],[2,"N",32,20]],"cells":72,"special":[]},
	]},
	{"stage":3, "duration":300, "cadence":20, "phases":[
		{"phase":1,"start":0,"end":60,"first":0,"last":40,"requests":3,"formation":"M","widths":[8,8,8],"depth":3,"units":[[8,"N",32,72]],"cells":72,"special":[]},
		{"phase":2,"start":60,"end":120,"first":60,"last":100,"requests":3,"formation":"M","widths":[8,8,8],"depth":3,"units":[[11,"N",32,30],[3,"N",32,42]],"cells":72,"special":[]},
		{"phase":3,"start":120,"end":180,"first":120,"last":160,"requests":3,"formation":"L","widths":[8,8,8],"depth":3,"units":[[14,"N",32,22],[5,"N",32,50]],"cells":72,"special":[]},
		{"phase":4,"start":180,"end":240,"first":180,"last":220,"requests":3,"formation":"R","widths":[8,8,8],"depth":3,"units":[[14,"N",32,32],[11,"N",32,32],[8,"N",32,8]],"cells":72,"special":[]},
		{"phase":5,"start":240,"end":300,"first":240,"last":280,"requests":3,"formation":"R","widths":[8,8,8],"depth":3,"units":[[14,"N",32,16],[11,"N",32,20],[5,"N",32,36]],"cells":72,"special":[]},
	]},
	{"stage":4, "duration":360, "cadence":43, "phases":[
		{"phase":1,"start":0,"end":72,"first":0,"last":43,"requests":2,"formation":"M","widths":[9,10,9],"depth":6,"units":[[6,"N",32,120],[9,"N",32,48]],"cells":168,"special":[]},
		{"phase":2,"start":72,"end":144,"first":86,"last":129,"requests":2,"formation":"L","widths":[9,10,9],"depth":6,"units":[[12,"N",32,62],[5,"N",32,106]],"cells":168,"special":[]},
		{"phase":3,"start":144,"end":216,"first":172,"last":215,"requests":2,"formation":"R","widths":[9,10,9],"depth":6,"units":[[14,"N",32,44],[11,"N",32,44],[6,"N",32,80]],"cells":168,"special":[]},
		{"phase":4,"start":216,"end":288,"first":258,"last":258,"requests":1,"formation":"V","widths":[9,10,9],"depth":6,"units":[[10,"N",32,49],[9,"N",32,11],[1,"N",32,66]],"cells":126,"special":[]},
		{"phase":5,"start":288,"end":360,"first":301,"last":344,"requests":2,"formation":"R","widths":[9,10,9],"depth":6,"units":[[14,"N",32,44],[11,"N",32,44],[6,"N",32,80]],"cells":168,"special":[[12,"E",64,1],[14,"N",32,43],[11,"N",32,43],[6,"N",32,78]]},
	]},
	{"stage":5, "duration":360, "cadence":19, "phases":[
		{"phase":1,"start":0,"end":72,"first":0,"last":57,"requests":4,"formation":"M","widths":[12,12,12],"depth":5,"units":[[13,"N",32,86],[2,"N",32,94]],"cells":180,"special":[]},
		{"phase":2,"start":72,"end":144,"first":76,"last":133,"requests":4,"formation":"V","widths":[12,12,12],"depth":5,"units":[[15,"N",32,59],[1,"N",32,76]],"cells":135,"special":[]},
		{"phase":3,"start":144,"end":216,"first":152,"last":209,"requests":4,"formation":"X","widths":[12,12,12],"depth":5,"units":[[17,"N",32,51],[13,"N",32,41],[5,"N",32,55]],"cells":147,"special":[]},
		{"phase":4,"start":216,"end":288,"first":228,"last":285,"requests":4,"formation":"M","widths":[12,12,12],"depth":5,"units":[[4,"N",32,30],[2,"N",32,150]],"cells":180,"special":[]},
		{"phase":5,"start":288,"end":360,"first":304,"last":342,"requests":3,"formation":"X","widths":[12,12,12],"depth":5,"units":[[13,"N",32,51],[15,"N",32,46],[17,"N",32,50]],"cells":147,"special":[[17,"S",64,1],[13,"N",32,49],[15,"N",32,45],[17,"N",32,49]]},
	]},
	{"stage":6, "duration":480, "cadence":27, "phases":[
		{"phase":1,"start":0,"end":96,"first":0,"last":81,"requests":4,"formation":"M","widths":[12,12,12],"depth":5,"units":[[18,"N",32,80],[3,"N",32,100]],"cells":180,"special":[]},
		{"phase":2,"start":96,"end":192,"first":108,"last":189,"requests":4,"formation":"R","widths":[12,12,12],"depth":5,"units":[[6,"N",32,90],[16,"N",32,90]],"cells":180,"special":[]},
		{"phase":3,"start":192,"end":288,"first":216,"last":270,"requests":3,"formation":"V","widths":[12,12,12],"depth":5,"units":[[23,"N",32,50],[13,"N",32,51],[17,"N",32,34]],"cells":135,"special":[]},
		{"phase":4,"start":288,"end":384,"first":297,"last":378,"requests":4,"formation":"G","widths":[12,12,12],"depth":5,"units":[[18,"N",32,13],[16,"N",32,36],[5,"N",32,68]],"cells":117,"special":[]},
		{"phase":5,"start":384,"end":480,"first":405,"last":459,"requests":3,"formation":"X","widths":[12,12,12],"depth":5,"units":[[18,"N",32,56],[16,"N",32,43],[13,"N",32,48]],"cells":147,"special":[[23,"E",64,2],[18,"N",32,53],[16,"N",32,41],[13,"N",32,45]]},
	]},
	{"stage":7, "duration":540, "cadence":32, "phases":[
		{"phase":1,"start":0,"end":108,"first":0,"last":96,"requests":4,"formation":"M","widths":[12,12,12],"depth":5,"units":[[19,"N",32,69],[4,"N",32,111]],"cells":180,"special":[]},
		{"phase":2,"start":108,"end":216,"first":128,"last":192,"requests":3,"formation":"L","widths":[12,12,12],"depth":5,"units":[[21,"N",32,76],[15,"N",32,104]],"cells":180,"special":[]},
		{"phase":3,"start":216,"end":324,"first":224,"last":320,"requests":4,"formation":"R","widths":[12,12,12],"depth":5,"units":[[21,"N",32,42],[19,"N",32,53],[26,"N",32,21],[18,"N",32,64]],"cells":180,"special":[]},
		{"phase":4,"start":324,"end":432,"first":352,"last":416,"requests":3,"formation":"G","widths":[12,12,12],"depth":5,"units":[[26,"N",32,14],[14,"N",32,34],[2,"N",32,69]],"cells":117,"special":[]},
		{"phase":5,"start":432,"end":540,"first":448,"last":512,"requests":3,"formation":"R","widths":[12,12,12],"depth":5,"units":[[21,"N",32,48],[19,"N",32,48],[26,"N",32,18],[18,"N",32,66]],"cells":180,"special":[[21,"E",96,1],[21,"N",32,46],[19,"N",32,46],[26,"N",32,17],[18,"N",32,62]]},
	]},
	{"stage":8, "duration":600, "cadence":33, "phases":[
		{"phase":1,"start":0,"end":120,"first":0,"last":99,"requests":4,"formation":"L","widths":[12,12,12],"depth":5,"units":[[20,"N",32,56],[25,"N",32,124]],"cells":180,"special":[]},
		{"phase":2,"start":120,"end":240,"first":132,"last":231,"requests":4,"formation":"V","widths":[12,12,12],"depth":5,"units":[[24,"N",32,45],[13,"N",32,57],[16,"N",32,33]],"cells":135,"special":[]},
		{"phase":3,"start":240,"end":360,"first":264,"last":330,"requests":3,"formation":"H","widths":[12,12,12],"depth":5,"units":[[20,"N",32,43],[27,"N",32,14],[25,"N",32,76],[19,"N",32,47]],"cells":180,"special":[]},
		{"phase":4,"start":360,"end":480,"first":363,"last":462,"requests":4,"formation":"G","widths":[12,12,12],"depth":5,"units":[[25,"N",32,22],[26,"N",32,22],[6,"N",32,73]],"cells":117,"special":[]},
		{"phase":5,"start":480,"end":600,"first":495,"last":594,"requests":4,"formation":"H","widths":[12,12,12],"depth":5,"units":[[20,"N",32,40],[27,"N",32,14],[16,"N",32,47],[25,"N",32,79]],"cells":180,"special":[[24,"B",96,1],[25,"S",64,1],[20,"N",32,37],[27,"N",32,13],[16,"N",32,43],[25,"N",32,74]]},
	]},
	{"stage":9, "duration":600, "cadence":34, "phases":[
		{"phase":1,"start":0,"end":120,"first":0,"last":102,"requests":4,"formation":"M","widths":[14,16,14],"depth":6,"units":[[28,"N",32,88],[29,"N",32,176]],"cells":264,"special":[]},
		{"phase":2,"start":120,"end":240,"first":136,"last":238,"requests":4,"formation":"L","widths":[14,16,14],"depth":6,"units":[[30,"N",32,99],[17,"N",32,165]],"cells":264,"special":[]},
		{"phase":3,"start":240,"end":360,"first":272,"last":340,"requests":3,"formation":"X","widths":[14,16,14],"depth":6,"units":[[29,"N",32,114],[15,"N",32,84],[28,"N",32,18]],"cells":216,"special":[]},
		{"phase":4,"start":360,"end":480,"first":374,"last":476,"requests":4,"formation":"G","widths":[14,16,14],"depth":6,"units":[[30,"N",32,19],[8,"N",32,76],[29,"N",32,76]],"cells":171,"special":[]},
		{"phase":5,"start":480,"end":600,"first":510,"last":578,"requests":3,"formation":"R","widths":[14,16,14],"depth":6,"units":[[30,"N",32,66],[29,"N",32,127],[17,"N",32,71]],"cells":264,"special":[[28,"S",64,2],[30,"N",32,64],[29,"N",32,123],[17,"N",32,69]]},
	]},
	{"stage":10, "duration":720, "cadence":43, "phases":[
		{"phase":1,"start":0,"end":144,"first":0,"last":129,"requests":4,"formation":"L","widths":[14,16,14],"depth":6,"units":[[31,"N",32,95],[29,"N",32,169]],"cells":264,"special":[]},
		{"phase":2,"start":144,"end":288,"first":172,"last":258,"requests":3,"formation":"R","widths":[14,16,14],"depth":6,"units":[[32,"N",32,112],[9,"N",32,120],[33,"N",32,32]],"cells":264,"special":[]},
		{"phase":3,"start":288,"end":432,"first":301,"last":430,"requests":4,"formation":"H","widths":[14,16,14],"depth":6,"units":[[31,"N",32,61],[32,"N",32,51],[33,"N",32,20],[26,"N",32,25],[13,"N",32,107]],"cells":264,"special":[]},
		{"phase":4,"start":432,"end":576,"first":473,"last":559,"requests":3,"formation":"G","widths":[14,16,14],"depth":6,"units":[[31,"N",32,21],[6,"N",32,75],[29,"N",32,75]],"cells":171,"special":[]},
		{"phase":5,"start":576,"end":720,"first":602,"last":688,"requests":3,"formation":"H","widths":[14,16,14],"depth":6,"units":[[32,"N",32,77],[33,"N",32,27],[26,"N",32,28],[9,"N",32,132]],"cells":264,"special":[[31,"E",96,2],[32,"N",32,72],[33,"N",32,25],[26,"N",32,26],[9,"N",32,123]]},
	]},
	{"stage":11, "duration":780, "cadence":44, "phases":[
		{"phase":1,"start":0,"end":156,"first":0,"last":132,"requests":4,"formation":"M","widths":[14,16,14],"depth":6,"units":[[35,"N",32,159],[16,"N",32,105]],"cells":264,"special":[]},
		{"phase":2,"start":156,"end":312,"first":176,"last":308,"requests":4,"formation":"L","widths":[14,16,14],"depth":6,"units":[[36,"N",32,117],[30,"N",32,117],[34,"N",32,30]],"cells":264,"special":[]},
		{"phase":3,"start":312,"end":468,"first":352,"last":440,"requests":3,"formation":"X","widths":[14,16,14],"depth":6,"units":[[35,"N",32,96],[36,"N",32,50],[23,"N",32,57],[33,"N",32,13]],"cells":216,"special":[]},
		{"phase":4,"start":468,"end":624,"first":484,"last":616,"requests":4,"formation":"G","widths":[14,16,14],"depth":6,"units":[[34,"N",32,12],[19,"N",32,61],[29,"N",32,98]],"cells":171,"special":[]},
		{"phase":5,"start":624,"end":780,"first":660,"last":748,"requests":3,"formation":"X","widths":[14,16,14],"depth":6,"units":[[35,"N",32,90],[36,"N",32,50],[34,"N",32,15],[19,"N",32,61]],"cells":216,"special":[[36,"E",96,2],[35,"S",64,2],[35,"N",32,79],[36,"N",32,44],[34,"N",32,13],[19,"N",32,54]]},
	]},
	{"stage":12, "duration":900, "cadence":54, "phases":[
		{"phase":1,"start":0,"end":180,"first":0,"last":162,"requests":4,"formation":"L","widths":[14,16,14],"depth":6,"units":[[37,"N",32,68],[28,"N",32,98],[38,"N",32,98]],"cells":264,"special":[]},
		{"phase":2,"start":180,"end":360,"first":216,"last":324,"requests":3,"formation":"R","widths":[14,16,14],"depth":6,"units":[[32,"N",32,65],[39,"N",32,22],[38,"N",32,99],[24,"N",32,78]],"cells":264,"special":[]},
		{"phase":3,"start":360,"end":540,"first":378,"last":486,"requests":3,"formation":"H","widths":[14,16,14],"depth":6,"units":[[37,"N",32,52],[34,"N",32,21],[40,"N",32,21],[38,"N",32,94],[36,"N",32,76]],"cells":264,"special":[]},
		{"phase":4,"start":540,"end":720,"first":540,"last":702,"requests":4,"formation":"G","widths":[14,16,14],"depth":6,"units":[[28,"N",32,29],[39,"N",32,22],[25,"N",32,120]],"cells":171,"special":[]},
		{"phase":5,"start":720,"end":900,"first":756,"last":864,"requests":3,"formation":"H","widths":[14,16,14],"depth":6,"units":[[37,"N",32,31],[39,"N",32,24],[40,"N",32,24],[38,"N",32,98],[24,"N",32,87]],"cells":264,"special":[[37,"B",128,1],[37,"E",64,2],[37,"N",32,28],[39,"N",32,22],[40,"N",32,22],[38,"N",32,89],[24,"N",32,79]]},
	]},
	{"stage":13, "duration":720, "cadence":23, "phases":[
		{"phase":1,"start":0,"end":144,"first":0,"last":138,"requests":7,"formation":"M","widths":[20,20,20],"depth":5,"units":[[41,"N",32,75],[29,"N",32,225]],"cells":300,"special":[]},
		{"phase":2,"start":144,"end":288,"first":161,"last":276,"requests":6,"formation":"V","widths":[20,20,20],"depth":5,"units":[[43,"N",32,72],[42,"N",32,22],[13,"N",32,131]],"cells":225,"special":[]},
		{"phase":3,"start":288,"end":432,"first":299,"last":414,"requests":6,"formation":"X","widths":[20,20,20],"depth":5,"units":[[35,"N",32,101],[43,"N",32,50],[42,"N",32,17],[23,"N",32,77]],"cells":245,"special":[]},
		{"phase":4,"start":432,"end":576,"first":437,"last":575,"requests":7,"formation":"G","widths":[20,20,20],"depth":5,"units":[[41,"N",32,25],[29,"N",32,152],[33,"N",32,18]],"cells":195,"special":[]},
		{"phase":5,"start":576,"end":720,"first":598,"last":713,"requests":6,"formation":"X","widths":[20,20,20],"depth":5,"units":[[43,"N",32,38],[42,"N",32,19],[35,"N",32,134],[41,"N",32,54]],"cells":245,"special":[[43,"E",96,3],[43,"S",64,2],[43,"N",32,33],[42,"N",32,16],[35,"N",32,115],[41,"N",32,46]]},
	]},
	{"stage":14, "duration":840, "cadence":32, "phases":[
		{"phase":1,"start":0,"end":168,"first":0,"last":160,"requests":6,"formation":"L","widths":[20,20,20],"depth":5,"units":[[45,"N",32,78],[30,"N",32,93],[38,"N",32,129]],"cells":300,"special":[]},
		{"phase":2,"start":168,"end":336,"first":192,"last":320,"requests":5,"formation":"R","widths":[20,20,20],"depth":5,"units":[[45,"N",32,78],[44,"N",32,92],[46,"N",32,29],[37,"N",32,101]],"cells":300,"special":[]},
		{"phase":3,"start":336,"end":504,"first":352,"last":480,"requests":5,"formation":"H","widths":[20,20,20],"depth":5,"units":[[45,"N",32,54],[44,"N",32,72],[46,"N",32,25],[40,"N",32,23],[38,"N",32,126]],"cells":300,"special":[]},
		{"phase":4,"start":504,"end":672,"first":512,"last":640,"requests":5,"formation":"G","widths":[20,20,20],"depth":5,"units":[[37,"N",32,33],[44,"N",32,60],[30,"N",32,102]],"cells":195,"special":[]},
		{"phase":5,"start":672,"end":840,"first":672,"last":832,"requests":6,"formation":"R","widths":[20,20,20],"depth":5,"units":[[44,"N",32,47],[46,"N",32,24],[45,"N",32,79],[38,"N",32,150]],"cells":300,"special":[[45,"E",128,2],[44,"E",96,2],[44,"N",32,39],[46,"N",32,20],[45,"N",32,66],[38,"N",32,125]]},
	]},
	{"stage":15, "duration":900, "cadence":32, "phases":[
		{"phase":1,"start":0,"end":180,"first":0,"last":160,"requests":6,"formation":"M","widths":[20,20,20],"depth":5,"units":[[48,"N",32,83],[36,"N",32,126],[19,"N",32,91]],"cells":300,"special":[]},
		{"phase":2,"start":180,"end":360,"first":192,"last":352,"requests":6,"formation":"R","widths":[20,20,20],"depth":5,"units":[[22,"N",32,56],[47,"N",32,106],[32,"N",32,138]],"cells":300,"special":[]},
		{"phase":3,"start":360,"end":540,"first":384,"last":512,"requests":5,"formation":"X","widths":[20,20,20],"depth":5,"units":[[48,"N",32,82],[42,"N",32,23],[47,"N",32,54],[41,"N",32,86]],"cells":245,"special":[]},
		{"phase":4,"start":540,"end":720,"first":544,"last":704,"requests":6,"formation":"G","widths":[20,20,20],"depth":5,"units":[[22,"N",32,19],[36,"N",32,94],[19,"N",32,82]],"cells":195,"special":[]},
		{"phase":5,"start":720,"end":900,"first":736,"last":896,"requests":6,"formation":"H","widths":[20,20,20],"depth":5,"units":[[22,"N",32,55],[47,"N",32,40],[42,"N",32,25],[36,"N",32,159],[40,"N",32,21]],"cells":300,"special":[[48,"E",128,2],[22,"E",96,2],[48,"S",64,2],[22,"N",32,45],[47,"N",32,32],[42,"N",32,20],[36,"N",32,128],[40,"N",32,17]]},
	]},
	{"stage":16, "duration":900, "cadence":33, "phases":[
		{"phase":1,"start":0,"end":180,"first":0,"last":165,"requests":6,"formation":"R","widths":[20,20,20],"depth":5,"units":[[49,"N",32,34],[45,"N",32,67],[44,"N",32,64],[29,"N",32,135]],"cells":300,"special":[]},
		{"phase":2,"start":180,"end":360,"first":198,"last":330,"requests":5,"formation":"X","widths":[20,20,20],"depth":5,"units":[[43,"N",32,40],[48,"N",32,79],[42,"N",32,20],[35,"N",32,106]],"cells":245,"special":[[43,"E",96,3],[43,"N",32,35],[48,"N",32,71],[42,"N",32,18],[35,"N",32,94]]},
		{"phase":3,"start":360,"end":540,"first":363,"last":528,"requests":6,"formation":"H","widths":[20,20,20],"depth":5,"units":[[37,"N",32,56],[45,"N",32,40],[46,"N",32,20],[40,"N",32,16],[47,"N",32,72],[38,"N",32,96]],"cells":300,"special":[]},
		{"phase":4,"start":540,"end":720,"first":561,"last":693,"requests":5,"formation":"G","widths":[20,20,20],"depth":5,"units":[[28,"N",32,35],[39,"N",32,15],[41,"N",32,52],[29,"N",32,93]],"cells":195,"special":[[49,"E",96,2],[28,"N",32,32],[39,"N",32,13],[41,"N",32,48],[29,"N",32,84]]},
		{"phase":5,"start":720,"end":900,"first":726,"last":891,"requests":6,"formation":"Z","widths":[20,20,20],"depth":5,"units":[[45,"N",32,50],[48,"N",32,50],[44,"N",32,32],[47,"N",32,47],[42,"N",32,16],[46,"N",32,16],[40,"N",32,13],[35,"N",32,76]],"cells":300,"special":[[49,"B",160,1],[49,"E",96,2],[48,"S",64,3],[45,"N",32,41],[48,"N",32,41],[44,"N",32,26],[47,"N",32,39],[42,"N",32,13],[46,"N",32,13],[40,"N",32,10],[35,"N",32,62]]},
	]},
]

static func get_stage(stage: int) -> Dictionary:
	if stage < 1 or stage > DATA.size():
		return {}
	var result: Dictionary = DATA[stage - 1].duplicate(true)
	var season := floori(float(stage - 1) / 4.0)
	var field: FieldDefinition = FIELDS[season]
	result["season"] = season + 1
	result["field_width"] = field.world_size.x
	result["wall_top"] = field.wall_top
	result["stop_y"] = field.wall_top - CLEARANCE_CELLS * FieldDefinition.CELL
	# Odd grid counts use the boundary on the upper side of the exact midpoint.
	result["blockade_y"] = floori(float(result.stop_y) / (2.0 * FieldDefinition.CELL)) * FieldDefinition.CELL
	result["duration_ticks"] = int(result.duration) * TICKS_PER_SECOND
	result["anchor_speed"] = float((Stats.DEPTH[stage - 1] + 1) * 32) / float(result.cadence)
	result["D_ref"] = Stats.D_REF[stage - 1]
	result["K_ref"] = Stats.K_REF[stage - 1]
	result["target_cells"] = roundi(float(ORIGINAL_TARGET_CELLS[stage - 1]) * float(result.stop_y) / float(result.wall_top))
	return result

static func requests(stage: int, seed: int = 0) -> Array[Dictionary]:
	var profile := get_stage(stage)
	var result: Array[Dictionary] = []
	if profile.is_empty():
		return result
	var sequence := 0
	for time in range(0, int(profile.duration), int(profile.cadence)):
		var phase_index := floori(5.0 * time / float(profile.duration))
		var phase: Dictionary = profile.phases[phase_index]
		var special: bool = time == int(phase.first) and not phase.special.is_empty()
		var units: Array = phase.special if special else phase.units
		result.append({"stage":stage, "phase":phase_index + 1, "sequence":sequence, "scheduled_tick":time * TICKS_PER_SECOND, "formation":phase.formation, "widths":phase.widths.duplicate(), "depth":phase.depth, "nominal_cells":phase.cells, "unit_specs":units.duplicate(true), "special_once":special, "seed":seed ^ (stage * 100003 + sequence * 7919)})
		sequence += 1
	return result
