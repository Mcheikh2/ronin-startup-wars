## A group of people stored as parallel packed arrays (one index per person).
## Used twice: the company's staff and the current pool of job candidates.
## uid 0 is always the founder.
extends RefCounted

var uids := PackedInt32Array()
var names := PackedStringArray()
var roles := PackedInt32Array()
var traits := PackedInt32Array()
var skill := PackedFloat64Array()
var salary := PackedFloat64Array()      # yearly; for candidates, the asking salary
var expect := PackedFloat64Array()      # yearly salary they think they are worth
var morale := PackedFloat64Array()      # 0..100
var burnout := PackedFloat64Array()     # 0..100
var tenure := PackedInt32Array()        # weeks at the company
var leave := PackedInt32Array()         # weeks of leave remaining (no output while > 0)
var looks := PackedInt32Array()         # appearance seed for the pixel-art sprite
var agent := PackedInt32Array()         # 1 when this person supervises an AI agent seat this week


func count() -> int:
	return uids.size()


func add(uid: int, person_name: String, role: int, trait_id: int, skill_value: float, salary_value: float, look: int) -> int:
	uids.append(uid)
	names.append(person_name)
	roles.append(role)
	traits.append(trait_id)
	skill.append(skill_value)
	salary.append(salary_value)
	expect.append(salary_value)
	morale.append(68.0)
	burnout.append(8.0)
	tenure.append(0)
	leave.append(0)
	looks.append(look)
	agent.append(0)
	return uids.size() - 1


func remove_at(i: int) -> void:
	uids.remove_at(i)
	names.remove_at(i)
	roles.remove_at(i)
	traits.remove_at(i)
	skill.remove_at(i)
	salary.remove_at(i)
	expect.remove_at(i)
	morale.remove_at(i)
	burnout.remove_at(i)
	tenure.remove_at(i)
	leave.remove_at(i)
	looks.remove_at(i)
	agent.remove_at(i)


func clear() -> void:
	while count() > 0:
		remove_at(count() - 1)


func index_of(uid: int) -> int:
	for i in uids.size():
		if uids[i] == uid:
			return i
	return -1


func is_founder(i: int) -> bool:
	return uids[i] == 0


func count_role(role: int) -> int:
	var n := 0
	for r in roles:
		if r == role:
			n += 1
	return n


func count_trait(trait_id: int) -> int:
	var n := 0
	for t in traits:
		if t == trait_id:
			n += 1
	return n


func average(values: PackedFloat64Array) -> float:
	if values.is_empty():
		return 0.0
	var s := 0.0
	for v in values:
		s += v
	return s / values.size()


func to_dict() -> Dictionary:
	return {
		"uids": Array(uids), "names": Array(names), "roles": Array(roles), "traits": Array(traits),
		"skill": Array(skill), "salary": Array(salary), "expect": Array(expect), "morale": Array(morale),
		"burnout": Array(burnout), "tenure": Array(tenure), "leave": Array(leave), "looks": Array(looks),
		"agent": Array(agent),
	}


func from_dict(d: Dictionary) -> void:
	uids = PackedInt32Array(d["uids"])
	names = PackedStringArray(d["names"])
	roles = PackedInt32Array(d["roles"])
	traits = PackedInt32Array(d["traits"])
	skill = PackedFloat64Array(d["skill"])
	salary = PackedFloat64Array(d["salary"])
	expect = PackedFloat64Array(d["expect"])
	morale = PackedFloat64Array(d["morale"])
	burnout = PackedFloat64Array(d["burnout"])
	tenure = PackedInt32Array(d["tenure"])
	leave = PackedInt32Array(d["leave"])
	looks = PackedInt32Array(d["looks"])
	agent = PackedInt32Array(d["agent"])
