## Every tunable number of the economy, in one place.
## Constants only: the simulation, the bots, the balance harness and the UI all read from here,
## so a balance change is one edit and docs/BALANCE.md can be regenerated from the same numbers.
extends RefCounted

const GAME_VERSION := "0.1.0"
const SAVE_FORMAT := "ronin-startup-wars-save"
const SAVE_VERSION := 1

# --- Calendar --------------------------------------------------------------------------------------
const WEEKS_PER_YEAR := 52
const WEEKS_PER_MONTH := 4
const MAX_WEEKS := 260                 # the run ends after five years
const EVENT_GRACE_WEEKS := 5           # no random event cards before this week
const EVENT_CHANCE := 0.17             # chance of a random event card in a week (after the grace weeks)
const EVENT_CHANCE_LATE := 0.04        # added from year 3 on

# --- Goals -----------------------------------------------------------------------------------------
const ARR_TARGET := 10_000_000.0       # win: annual recurring revenue at or above this
const EXIT_STAKE_TARGET := 30_000_000.0  # win: sell the company and your own stake is worth this much

# --- Customer segments -----------------------------------------------------------------------------
const SEG_COUNT := 3
const SEG_INDIE := 0
const SEG_TEAMS := 1
const SEG_ENTERPRISE := 2
const SEG_NAMES := ["Indie", "Teams", "Enterprise"]
const SEG_LOAD := [1.0, 6.0, 40.0]                  # server load units per customer
const SEG_FEATURE_REQ := [12.0, 60.0, 160.0]        # shipped features for full fit with the segment
const SEG_MIN_FIT := 0.35                           # below this share of the requirement the segment ignores you
const SEG_BASE_CHURN := [0.016, 0.009, 0.004]       # weekly churn before modifiers
const SEG_BUG_CHURN := [0.020, 0.030, 0.045]        # extra weekly churn per unit of bug density
const SEG_PRICE_ELASTICITY := [1.6, 1.0, 0.5]       # acquisition falls as price^-elasticity
const SEG_PRICE_CHURN := [0.020, 0.012, 0.006]      # extra weekly churn per +100 % of price
const SEG_BUY_RATE := [0.003, 0.0023, 0.0019]      # share of the untaken market shopping each week
const SEG_INCIDENT_CHURN := [1.0, 1.6, 2.6]         # how much each segment punishes incidents
const SEG_SUPPORT_NEED := [700.0, 140.0, 18.0]      # customers one support point can look after
const NO_PURCHASE_PULL := 1.3                       # attractiveness of "keep using spreadsheets"
const RIVAL_SWITCH_CHURN := 0.006                   # extra churn per unit of value gap to the best rival
const RIVAL_POACH_RATE := 0.004                     # rivals' customers you win per unit of value lead

const PRICE_STEPS := [0.7, 0.85, 1.0, 1.2, 1.45]
const PRICE_DEFAULT_STEP := 2

# --- Markets (the product category chosen at the start) --------------------------------------------
const MARKETS := [
	{
		"id": "devtools", "name": "Developer tools", "product": "Rubber Duck Pro",
		"pitch": "An AI code reviewer for tired teams.",
		"tam": [33500.0, 3650.0, 252.0], "price": [24.0, 199.0, 3600.0],
		"tam_growth": 0.0031, "cash": 45000.0, "climate": 0.0, "server_mult": 1.0,
	},
	{
		"id": "vertical", "name": "Vertical SaaS", "product": "Molar",
		"pitch": "Scheduling software for dental clinics.",
		"tam": [9800.0, 6650.0, 182.0], "price": [39.0, 289.0, 5200.0],
		"tam_growth": 0.0024, "cash": 40000.0, "climate": -0.15, "server_mult": 0.8,
	},
	{
		"id": "aiplatform", "name": "AI platform", "product": "Agentry",
		"pitch": "Agents as a service for back offices.",
		"tam": [21000.0, 2940.0, 364.0], "price": [20.0, 349.0, 6400.0],
		"tam_growth": 0.0047, "cash": 50000.0, "climate": 0.25, "server_mult": 1.5,
	},
]

# --- People ----------------------------------------------------------------------------------------
const ROLE_ENGINEER := 0
const ROLE_GROWTH := 1
const ROLE_SUPPORT := 2
const ROLE_NAMES := ["Engineer", "Growth", "Support"]
const ROLE_SALARY_BASE := [68000.0, 58000.0, 44000.0]
const ROLE_SALARY_SKILL := [112000.0, 90000.0, 52000.0]
const SALARY_YEARLY_INFLATION := 0.03
const HEAD_OVERHEAD_WEEK := 260.0          # laptop, software, benefits per person per week
const HIRE_FEE_WEEKS := 2.0                # recruiting and onboarding, in weeks of salary
const SEVERANCE_WEEKS := 4.0
const JOB_AD_COST := 1500.0
const CANDIDATE_POOL := 4
const CANDIDATE_REFRESH_WEEKS := 4
const RAMP_WEEKS := 8.0                    # new hires start at half output and ramp up
const JUNIOR_SKILL := 0.35

enum Trait { PERFECTIONIST, COWBOY, MENTOR, NIGHT_OWL, PROMPT_WHISPERER, FIREFIGHTER, NINE_TO_FIVER, HYPE_MACHINE }
const TRAIT_COUNT := 8
const TRAIT_NAMES := ["Perfectionist", "Cowboy", "Mentor", "Night owl", "Prompt whisperer", "Firefighter", "Nine-to-fiver", "Hype machine"]
const TRAIT_BLURBS := [
	"Ships slower, breaks almost nothing, fixes bugs properly.",
	"Ships fast, writes debt, deploys on Fridays.",
	"Juniors grow faster around them. Slightly slower themselves.",
	"Fast after midnight. Burns out faster too.",
	"Makes every AI agent seat worth more and calmer.",
	"Shines in incidents, keeps operations covered.",
	"Never crunches, never burns out. Never stays late either.",
	"Launches and campaigns land louder.",
]
const TRAIT_OUTPUT := [0.85, 1.25, 0.9, 1.12, 1.0, 1.0, 0.95, 1.0]
const TRAIT_DEBT := [0.45, 1.9, 0.9, 1.1, 1.0, 1.0, 0.95, 1.0]
const TRAIT_BURN := [1.15, 0.9, 1.0, 1.35, 1.0, 1.1, 0.5, 1.0]
const TRAIT_WEIGHTS := [12.0, 12.0, 9.0, 12.0, 10.0, 10.0, 12.0, 9.0]

# Policies: 0 sustainable, 1 normal, 2 crunch
const CRUNCH_NAMES := ["Sustainable", "Normal", "Crunch"]
const CRUNCH_OUTPUT := [0.9, 1.0, 1.2]
const CRUNCH_BURN := [-2.5, 0.8, 3.5]
const CRUNCH_DEBT := [0.85, 1.0, 1.35]
const CRUNCH_MORALE := [4.0, 0.0, -10.0]

# --- Product ---------------------------------------------------------------------------------------
const FEATURE_PER_POINT := 0.6             # features made per engineering point spent on features
const DEBT_PER_FEATURE := 0.4              # debt written per feature made (before trait/crunch/agent multipliers)
const DEBT_PAYDOWN_PER_POINT := 1.2
const DEBT_VELOCITY_DRAG := 1.4            # velocity = 1 / (1 + drag * debt ratio)
const BUGS_PER_FIX_POINT := 2.5
const LAUNCH_BUG_RATE := 0.5               # bugs per shipped feature at zero debt
const BUG_TRICKLE := 0.03                  # bugs found per week per sqrt(load)
## Weekly chance that a content, fairly paid person leaves anyway (about 4% a year), and the
## extra chance per unit of underpayment (expected minus paid, over expected; capped at 0.5).
const QUIT_BASE_WEEKLY := 0.0008
const QUIT_UNDERPAID_WEEKLY := 0.012
const MVP_FEATURES := 6.0                  # pending features needed for the first launch
const PATCH_FEATURES := 3.0                # pending features needed for later launches
const LAUNCH_COOLDOWN := 4                 # weeks between launches
const LAUNCH_FULL_HYPE_GAP := 12.0         # launching more often than this gets less press
const HYPE_DECAY := 0.85
const START_REPUTATION := 20.0
const TEAM_OVERHEAD := 0.014               # coordination cost per engineer above four

# --- Servers and operations -------------------------------------------------------------------------
const SERVER_CAPACITY := 500.0             # load units per server
const SERVER_COST_WEEK := 260.0
const SERVER_PLAN_NAMES := ["Lean", "Balanced", "Safe"]
const SERVER_PLAN_UTIL := [0.95, 0.75, 0.55]
const OPS_NEED_BASE := 0.3
const OPS_NEED_PER_SQRT_SERVER := 0.35
const INCIDENT_BASE := 0.01
const INCIDENT_SCALE := 0.003              # added per sqrt(server count): big fleets fail more
const INCIDENT_DEBT := 0.06
const INCIDENT_OVERLOAD := 0.45
const INCIDENT_BUGS := 0.02
const INCIDENT_MAX := 0.6

# --- AI agents and tokens ----------------------------------------------------------------------------
const AGENT_TIER_NAMES := ["Assist", "Pair", "Autopilot"]
const AGENT_SEAT_MONTH := [30.0, 90.0, 300.0]       # subscription per seat per 4-week month
const AGENT_BOOST := [0.15, 0.32, 0.6]              # extra output of the supervising engineer
const AGENT_TOKENS_WEEK := [1.0, 3.0, 8.0]          # million tokens per seat per week (per point of output)
const AGENT_DEBT := [1.1, 1.35, 2.0]                # debt multiplier on the agent-made share of features
const AGENT_CHAOS := [0.0, 0.004, 0.012]            # incident chance added per active seat
const TOKEN_PRICE_M := 12.0                         # dollars per million tokens in the budget
const TOKEN_OVERAGE_MULT := 2.0                     # auto top-up pays this multiple per million
const TOKEN_BUDGET_STEPS := [0.0, 10.0, 30.0, 80.0, 200.0, 500.0]   # million tokens per month
const MAX_AGENT_SEATS := 64

# --- Marketing ---------------------------------------------------------------------------------------
const MARKETING_STEPS := [0.0, 500.0, 1000.0, 2000.0, 5000.0, 10000.0, 20000.0, 40000.0]
const MARKETING_PRESENCE := 0.45            # presence = 1 + k * sqrt(spend / 1000)
const CAMPAIGNS := [
	{"name": "Meetup sponsorship", "cost": 2500.0, "weeks": 4, "boost": [0.6, 0.2, 0.0], "hype": 4.0, "rep": 1.0, "needs_growth": 0},
	{"name": "Podcast ads", "cost": 9000.0, "weeks": 6, "boost": [0.7, 0.5, 0.1], "hype": 8.0, "rep": 1.0, "needs_growth": 0},
	{"name": "Conference booth", "cost": 22000.0, "weeks": 6, "boost": [0.2, 0.8, 0.6], "hype": 6.0, "rep": 3.0, "needs_growth": 1},
	{"name": "Billboard downtown", "cost": 55000.0, "weeks": 8, "boost": [0.9, 0.7, 0.2], "hype": 16.0, "rep": 2.0, "needs_growth": 1},
	{"name": "Enterprise roadshow", "cost": 90000.0, "weeks": 10, "boost": [0.0, 0.3, 1.6], "hype": 2.0, "rep": 4.0, "needs_growth": 2},
]

# --- Office ------------------------------------------------------------------------------------------
const OFFICES := [
	{"name": "Kitchen table", "desks": 2, "rent": 0.0, "fitout": 0.0, "morale": -4.0, "relief": 0.0, "rep": 0.0},
	{"name": "Co-working corner", "desks": 6, "rent": 900.0, "fitout": 6000.0, "morale": 2.0, "relief": 0.2, "rep": 2.0},
	{"name": "Loft above a bakery", "desks": 14, "rent": 3200.0, "fitout": 30000.0, "morale": 6.0, "relief": 0.5, "rep": 5.0},
	{"name": "The old print works", "desks": 32, "rent": 8500.0, "fitout": 110000.0, "morale": 9.0, "relief": 0.8, "rep": 8.0},
	{"name": "Glass tower, floor 31", "desks": 64, "rent": 21000.0, "fitout": 320000.0, "morale": 12.0, "relief": 1.0, "rep": 12.0},
]

# --- Funding -----------------------------------------------------------------------------------------
const ROUNDS := [
	{"name": "Pre-seed", "min_arr": 0.0, "needs_launch": false, "ref_valuation": 1000000.0, "growth_expect": 0.0},
	{"name": "Seed", "min_arr": 60000.0, "needs_launch": true, "ref_valuation": 3000000.0, "growth_expect": 0.0},
	{"name": "Series A", "min_arr": 900000.0, "needs_launch": true, "ref_valuation": 15000000.0, "growth_expect": 0.15},
	{"name": "Series B", "min_arr": 3500000.0, "needs_launch": true, "ref_valuation": 50000000.0, "growth_expect": 0.10},
	{"name": "Series C", "min_arr": 8000000.0, "needs_launch": true, "ref_valuation": 120000000.0, "growth_expect": 0.08},
]
const DILUTION_STEPS := [0.10, 0.15, 0.20, 0.25]
const RAISE_WEEKS := 4
const RAISE_RETRY_WEEKS := 8
const SHOP_WEEKS := 6
const SHOP_MIN_VALUATION := 12000000.0
const OFFER_MIN_VALUATION := 25000000.0
const INVESTORS := ["Lanternfish Ventures", "Bramble Capital", "North Pier Partners", "Greyhound Growth", "Saltmarsh Fund", "Kiln Street Capital"]
const ACQUIRERS := ["Omnivore Inc.", "Grand Central Software", "Hexagon Holdings", "Megalith Cloud", "Bigly Systems"]

# --- Rivals ------------------------------------------------------------------------------------------
const RIVAL_COPYCAT := 0
const RIVAL_INCUMBENT := 1
const RIVAL_BLITZ := 2
const RIVALS := [
	{"name": "Klonkware", "style": 0, "tagline": "Ships what you shipped, three weeks later, cheaper.",
		"features": 2.0, "velocity": 1.1, "quality": 55.0, "rep": 28.0, "cash": 600000.0,
		"price": [0.8, 0.85, 0.9], "focus": [1.25, 1.0, 0.4], "start_share": [0.0, 0.0, 0.0], "burn": 5000.0},
	{"name": "Monolith & Daughters", "style": 1, "tagline": "Forty years old. Sells to procurement, not people.",
		"features": 90.0, "velocity": 0.8, "quality": 70.0, "rep": 62.0, "cash": 20000000.0,
		"price": [1.6, 1.3, 1.15], "focus": [0.3, 0.9, 1.6], "start_share": [0.02, 0.08, 0.18], "burn": 60000.0},
	{"name": "Blitzly", "style": 2, "tagline": "Raised a fortune. Spends it loudly.",
		"features": 8.0, "velocity": 2.0, "quality": 46.0, "rep": 38.0, "cash": 2500000.0,
		"price": [0.9, 0.95, 1.0], "focus": [1.0, 1.2, 0.8], "start_share": [0.01, 0.02, 0.01], "burn": 30000.0},
]
const RIVAL_ROUND_CASH := [3000000.0, 10000000.0, 30000000.0, 60000000.0]
const RIVAL_RESPAWN_WEEKS := [20, 40]   # a dead rival's slot is taken by a newcomer after this many weeks
const NEW_RIVALS := [
	{"name": "Stackrabbit", "style": 0, "tagline": "Out of stealth with a very familiar feature list."},
	{"name": "Murmurly", "style": 2, "tagline": "Seed-funded, loud, and hiring everyone."},
	{"name": "Quokkaflow", "style": 0, "tagline": "Cheaper than you. Also, somehow, cuter."},
	{"name": "Plinthware", "style": 2, "tagline": "Four ex-incumbent engineers and a growth hacker."},
	{"name": "Hullabaloo Labs", "style": 2, "tagline": "Launches every week, on purpose."},
	{"name": "Okayso", "style": 0, "tagline": "Your product, in a different shade of grey."},
]
