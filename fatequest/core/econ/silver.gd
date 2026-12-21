extends RefCounted

## Keep the existing integer save format. Prices are set before a choice,
## so the quote, the affordability check and the payment use the same amount.
const UNIT := 100
const STEP := 50


static func up(amount: int) -> int:
	return (amount + STEP - 1) / STEP * STEP


static func nearest(amount: int) -> int:
	return signi(amount) * ((absi(amount) + STEP / 2) / STEP) * STEP


static func price(amount: int) -> int:
	return maxi(STEP, nearest(amount)) if amount > 0 else 0


static func text(amount: int) -> String:
	var value := nearest(amount)
	return ("-" if value < 0 else "") + str(absi(value) / UNIT) + (".5" if value % UNIT else "")


static func share(total: int, count: int) -> int:
	return (total / STEP + count / 2) / count * STEP
