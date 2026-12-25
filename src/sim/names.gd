## Original names for people and companies, drawn from the simulation's own RNG so a seed
## always produces the same cast.
extends RefCounted

const FIRST := [
	"Ada", "Bram", "Cleo", "Dev", "Edda", "Femi", "Goran", "Hana", "Ines", "Jules", "Kofi", "Lior",
	"Mira", "Nadia", "Oskar", "Priya", "Quinn", "Rosa", "Sami", "Tove", "Uma", "Vik", "Wren", "Xiu",
	"Yara", "Zeno", "Amara", "Bodhi", "Caio", "Dalia", "Emil", "Farah", "Gus", "Hiro", "Ilse", "Joao",
	"Kira", "Lena", "Malik", "Noor", "Otto", "Pia", "Rafa", "Sol", "Teo", "Ugo", "Vera", "Wim",
	"Yusuf", "Zara", "Ayo", "Birgit", "Chidi", "Dora", "Eero", "Fen", "Greta", "Hamid", "Ivo", "Juno",
]
const LAST := [
	"Brask", "Delvin", "Ferro", "Halden", "Ishii", "Jovic", "Kettle", "Lund", "Marsh", "Novak",
	"Okafor", "Pell", "Quist", "Rook", "Sato", "Tamm", "Ueda", "Voss", "Wilde", "Yilmaz", "Zane",
	"Achterberg", "Bello", "Castell", "Dunmore", "Eklund", "Farrow", "Gale", "Hollis", "Iversen",
	"Juhl", "Krane", "Lowell", "Mendes", "Nyberg", "Orme", "Pike", "Ruud", "Strand", "Thorne",
]
const COMPANY_ADJ := [
	"Quiet", "Paper", "Second", "Brass", "Tiny", "Honest", "Orange", "Square", "Lucky", "Sober",
	"Polite", "Analog", "Patient", "Spare", "Plain", "Early",
]
const COMPANY_NOUN := [
	"Anvil", "Comet", "Lantern", "Pigeon", "Kettle", "Signal", "Ferry", "Harbor", "Ladder", "Bureau",
	"Engine", "Moth", "Teapot", "Compass", "Parcel", "Stapler",
]
const COMPANY_SUFFIX := ["", " Labs", " & Co.", " Software", " Systems", " Works"]


static func person(rng: RandomNumberGenerator) -> String:
	return "%s %s" % [FIRST[rng.randi_range(0, FIRST.size() - 1)], LAST[rng.randi_range(0, LAST.size() - 1)]]


static func company(rng: RandomNumberGenerator) -> String:
	var adj: String = COMPANY_ADJ[rng.randi_range(0, COMPANY_ADJ.size() - 1)]
	var noun: String = COMPANY_NOUN[rng.randi_range(0, COMPANY_NOUN.size() - 1)]
	var suffix: String = COMPANY_SUFFIX[rng.randi_range(0, COMPANY_SUFFIX.size() - 1)]
	return adj + " " + noun + suffix


static func pick(rng: RandomNumberGenerator, list: Array) -> String:
	return str(list[rng.randi_range(0, list.size() - 1)])
