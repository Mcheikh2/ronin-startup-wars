## The poster palette. Four colours do the work (bone, ink, signal orange, deep green); the rest
## are tints of them for secondary blocks, rules and chart fills.
extends RefCounted

const BONE := Color("#EEE8DA")
const BONE_DARK := Color("#DED5C1")
const BONE_DEEP := Color("#C7BBA2")
const PAPER := Color("#F8F4EA")
const INK := Color("#141414")
const INK_SOFT := Color("#46423B")
const INK_FAINT := Color("#8A8478")
const ORANGE := Color("#FF5A1F")
const ORANGE_DARK := Color("#C9400F")
const ORANGE_TINT := Color("#FFD8C6")
const GREEN := Color("#0F4D3A")
const GREEN_MID := Color("#2F7A5C")
const GREEN_TINT := Color("#C8D9CB")
const DIM := Color(0.08, 0.08, 0.08, 0.62)

## Customer segments in charts: Indie, Teams, Enterprise.
const SEGMENT := [ORANGE, GREEN, INK]
## Rivals in charts.
const RIVAL := [Color("#8A8478"), Color("#5E5A52"), Color("#B3AA98")]

const KIND_COLORS := {
	"chaos": ORANGE, "people": GREEN, "market": INK, "money": GREEN, "product": INK,
	"macro": INK_SOFT, "rival": ORANGE_DARK, "absurd": ORANGE, "system": INK,
	"incident": ORANGE, "launch": GREEN, "followup": INK_SOFT, "company": INK, "team": GREEN,
}
const KIND_LABELS := {
	"chaos": "CHAOS", "people": "PEOPLE", "market": "MARKET", "money": "MONEY", "product": "PRODUCT",
	"macro": "ECONOMY", "rival": "RIVALS", "absurd": "OFFICE LIFE", "system": "BREAKING",
	"incident": "INCIDENT", "launch": "LAUNCH", "followup": "FOLLOW-UP", "company": "COMPANY", "team": "TEAM",
}
