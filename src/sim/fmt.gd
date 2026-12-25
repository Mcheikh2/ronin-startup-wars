## Number formatting shared by the simulation's headlines and the UI.
extends RefCounted


static func money(v: float) -> String:
	var a := absf(v)
	var neg := "-" if v < 0.0 else ""
	if a >= 1000000000.0:
		return "%s$%.2fB" % [neg, a / 1000000000.0]
	if a >= 1000000.0:
		return "%s$%.2fM" % [neg, a / 1000000.0]
	if a >= 10000.0:
		return "%s$%dk" % [neg, int(round(a / 1000.0))]
	if a >= 1000.0:
		return "%s$%.1fk" % [neg, a / 1000.0]
	return "%s$%d" % [neg, int(round(a))]


static func count(v: float) -> String:
	var a := absf(v)
	if a >= 1000000.0:
		return "%.2fM" % (v / 1000000.0)
	if a >= 10000.0:
		return "%dk" % int(round(v / 1000.0))
	if a >= 1000.0:
		return "%.1fk" % (v / 1000.0)
	return str(int(round(v)))


static func pct(v: float, decimals: int = 0) -> String:
	if decimals <= 0:
		return "%d%%" % int(round(v * 100.0))
	return ("%." + str(decimals) + "f%%") % (v * 100.0)


static func signed_pct(v: float) -> String:
	var p := int(round(v * 100.0))
	return ("+%d%%" % p) if p >= 0 else ("%d%%" % p)


static func date(week: int) -> String:
	var year := int(week / 52.0) + 1
	var w := week - (year - 1) * 52 + 1
	return "Y%d W%02d" % [year, w]
