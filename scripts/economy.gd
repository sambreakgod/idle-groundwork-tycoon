extends RefCounted

static func price(item: Dictionary, level: int, discount: int) -> int:
	return int(ceil(item.cost * pow(item.growth, level) * (1.0 - discount * 0.03)))

static func quote(item: Dictionary, level: int, amount: int, allowance: float, discount: int) -> Dictionary:
	var limit := mini(int(item.max) - level, amount if amount > 0 else int(item.max))
	var total := 0
	var count := 0
	for offset in range(limit):
		var next := price(item, level + offset, discount)
		if amount == 0 and total + next > allowance:
			break
		total += next
		count += 1
	return {"count": count, "cost": total}

static func pounds(value: float, decimals: int = 0) -> String:
	if decimals > 0 and value < 1000.0:
		return "£%.1f" % value
	var digits := str(int(value))
	var formatted := ""
	for i in range(digits.length()):
		if i > 0 and (digits.length() - i) % 3 == 0:
			formatted += ","
		formatted += digits[i]
	return "£" + formatted
