extends RefCounted

const Catalog = preload("res://scripts/catalog.gd")

static func price(item: Dictionary, level: int, discount: int, specialty: float = 0.0) -> int:
	var balance := Catalog.balance
	var starting_cost: float = balance.initial_prices.get(item.id, item.cost * balance.initial_price_multiplier[item.scope])
	var growth: float = item.growth * balance.price_growth_multiplier
	return int(ceil(starting_cost * pow(growth, level) * maxf(0.35, 1.0 - discount * 0.03 - specialty)))

static func quote(item: Dictionary, level: int, amount: int, allowance: float, discount: int, specialty: float = 0.0) -> Dictionary:
	var limit := mini(int(item.max) - level, amount if amount > 0 else int(item.max))
	var total := 0
	var count := 0
	for offset in range(limit):
		var next := price(item, level + offset, discount, specialty)
		if amount == 0 and total + next > allowance:
			break
		total += next
		count += 1
	return {"count": count, "cost": total}

static func pounds(value: float, decimals: int = 0) -> String:
	if decimals > 0 and value < 1000.0:
		return "£%.*f" % [decimals, value]
	var digits := str(int(value))
	var formatted := ""
	for i in range(digits.length()):
		if i > 0 and (digits.length() - i) % 3 == 0:
			formatted += ","
		formatted += digits[i]
	return "£" + formatted
