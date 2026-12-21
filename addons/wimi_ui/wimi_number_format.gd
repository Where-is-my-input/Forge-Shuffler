class_name WimiNumberFormat
extends RefCounted
## Numbers as players read them: compact counts (1.2K, 3.4M), clocks and
## stopwatches, and digits grouped, decimal marks, percent signs and currency
## symbols placed the way each language writes them.
##
##   WimiNumberFormat.compact(1234567)          # "1.23M"
##   WimiNumberFormat.stopwatch(3729)           # "1:02:09"
##   WimiNumberFormat.grouped(12500, "de")      # "12.500"
##   WimiNumberFormat.decimal(3.5, 1, "fr")     # "3,5"
##   WimiNumberFormat.percent(85, "tr")         # "%85"
##   WimiNumberFormat.money(1250, "€", false, "de")  # "1.250 €"
##
## `locale` "" means TranslationServer's current locale. A regional locale
## ("de_AT", "pt-BR") uses its own style when listed, else its language's,
## else English's. All static.

## Compact suffixes: thousand, million, billion, trillion, and on up to 10^33.
const SUFFIXES := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]
const NBSP := " "
const NNBSP := " "
## Per language: [thousands separator, decimal mark, digits before grouping
## starts]. Spanish and Polish leave four-digit numbers whole ("1500" but
## "12.500"); French and Russian group with a no-break space, so a number
## never breaks across lines.
const NUMBER_STYLE := {
	"en": [",", ".", 4], "de": [".", ",", 4], "es": [".", ",", 5], "fr": [NNBSP, ",", 4],
	"it": [".", ",", 4], "nl": [".", ",", 4], "pl": [NBSP, ",", 5], "pt": [".", ",", 4],
	"pt_BR": [".", ",", 4], "tr": [".", ",", 4], "ru": [NBSP, ",", 4], "uk": [NBSP, ",", 4],
	"ja": [",", ".", 4], "ko": [",", ".", 4], "zh": [",", ".", 4],
}
## Languages that put a currency symbol after the amount ("1.250 €").
const MONEY_AFTER := ["de", "es", "fr", "it", "pl", "ru", "uk", "pt"]
## Languages that put it before with a space ("R$ 1.250").
const MONEY_SPACED := ["pt_BR", "nl"]
## Per language: [sign before the number, space between].
const PERCENT_STYLE := {
	"en": [false, ""], "de": [false, NBSP], "es": [false, ""], "fr": [false, NBSP],
	"pl": [false, ""], "pt": [false, ""], "tr": [true, ""], "ru": [false, NBSP],
	"ja": [false, ""], "ko": [false, ""], "zh": [false, ""],
}


## `value` in at most four significant characters: "5", "2.5", "999",
## "1.23K", "12.3K", "123K", "1.23M"... "∞" for infinity or NaN.
static func compact(value: float) -> String:
	if is_nan(value) or is_inf(value):
		return "∞"
	var negative := value < 0.0
	var v := absf(value)
	var text: String
	if v < 10.0:
		text = ("%.1f" % v).trim_suffix(".0")
	elif v < 1000.0:
		text = "%d" % floori(v)
	else:
		var tier := 0
		while v >= 1000.0 and tier < SUFFIXES.size() - 1:
			v /= 1000.0
			tier += 1
		var suffix: String = SUFFIXES[tier]
		if v < 10.0:
			text = "%.2f%s" % [v, suffix]
		elif v < 100.0:
			text = "%.1f%s" % [v, suffix]
		else:
			text = "%d%s" % [floori(v), suffix]
	return ("-" if negative else "") + text


## A length of time to the second: "0:05", "3:05", "1:02:09".
static func stopwatch(seconds: float) -> String:
	var total := maxi(0, floori(seconds))
	@warning_ignore("integer_division")
	var hours := total / 3600
	@warning_ignore("integer_division")
	var minutes := (total % 3600) / 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, total % 60]
	return "%d:%02d" % [minutes, total % 60]


## A time with tenths or hundredths, for a race: "1:05.25" (`decimals` 2).
static func race_time(seconds: float, decimals: int = 2) -> String:
	var safe := maxf(0.0, seconds)
	var scale := pow(10.0, decimals)
	var whole := floori(safe)
	var fraction := floori((safe - whole) * scale + 0.0001)
	if decimals <= 0:
		return stopwatch(whole)
	return "%s.%s" % [stopwatch(whole), str(fraction).pad_zeros(decimals)]


## A time of day on a 24-hour clock: "14:05".
static func clock(hours: int, minutes: int) -> String:
	return "%02d:%02d" % [posmod(hours, 24), posmod(minutes, 60)]


## `value` with its digits grouped as `locale` groups them: "12,500",
## "12.500", "12 500".
static func grouped(value: int, locale: String = "") -> String:
	var style := _number_style(locale)
	var digits := str(value).trim_prefix("-")
	if digits.length() >= int(style[2]):
		var separator := String(style[0])
		var out := ""
		var count := 0
		for i in range(digits.length() - 1, -1, -1):
			out = digits[i] + out
			count += 1
			if count % 3 == 0 and i > 0:
				out = separator + out
		digits = out
	return ("-" if value < 0 else "") + digits


## `value` with `places` decimals, `locale`'s decimal mark and grouping:
## "12.5", "12,5", "1,234.5".
static func decimal(value: float, places: int = 1, locale: String = "") -> String:
	if places <= 0:
		return grouped(roundi(value), locale)
	var style := _number_style(locale)
	var text := ("%." + str(places) + "f") % absf(value)
	var whole := text.get_slice(".", 0)
	var fraction := text.get_slice(".", 1)
	var out := grouped(whole.to_int(), locale) + String(style[1]) + fraction
	var negative := value < 0.0 and not is_zero_approx(snappedf(value, pow(10.0, -places)))
	return ("-" if negative else "") + out


## `value` per cent, as `locale` writes it: "85%", "85 %", "%85".
static func percent(value: int, locale: String = "") -> String:
	var style: Array = _lookup(PERCENT_STYLE, locale)
	var space := String(style[1])
	return "%" + space + grouped(value, locale) if bool(style[0]) else grouped(value, locale) + space + "%"


## `amount` of money with `symbol` where `locale` puts a currency sign:
## "$1,250", "1.250 €", "R$ 1.250"; "-$40" owed. `signed` adds "+" to a gain.
static func money(amount: int, symbol: String = "$", signed: bool = false, locale: String = "") -> String:
	# Its digits without their sign, never absi(amount): the most negative int
	# has no positive of its own.
	return _money(grouped(amount, locale).trim_prefix("-"), amount < 0, symbol, signed and amount > 0, locale)


## Money with cents: "$1.85", "1,85 €".
static func money_cents(amount: float, symbol: String = "$", locale: String = "") -> String:
	return _money(decimal(absf(amount), 2, locale), amount < 0.0, symbol, false, locale)


## `text` with its first letter a capital as `locale` writes one: Turkish's
## dotted i becomes a dotted İ ("itfaiye" -> "İtfaiye"), where to_upper()
## would make it a dotless I.
static func first_capital(text: String, locale: String = "") -> String:
	if text.is_empty():
		return text
	var first := text.left(1)
	if _language(locale) == "tr" and first == "i":
		first = char(0x130)
	return first.to_upper() + text.substr(1)


static func _money(digits: String, negative: bool, symbol: String, plus: bool, locale: String) -> String:
	var key := _key(locale)
	var language := _language(locale)
	var body: String
	if MONEY_SPACED.has(key) or MONEY_SPACED.has(language):
		body = symbol + NBSP + digits
	elif MONEY_AFTER.has(key) or (MONEY_AFTER.has(language) and not MONEY_SPACED.has(key)):
		body = digits + NBSP + symbol
	else:
		body = symbol + digits
	if negative:
		return "-" + body
	return ("+" if plus else "") + body


static func _number_style(locale: String) -> Array:
	return _lookup(NUMBER_STYLE, locale)


## `table`'s entry for `locale`: the full code ("pt_BR"), else its language
## ("pt"), else English's.
static func _lookup(table: Dictionary, locale: String) -> Array:
	var key := _key(locale)
	if table.has(key):
		return table[key]
	var language := _language(locale)
	if table.has(language):
		return table[language]
	return table["en"]


## "pt-BR" -> "pt_BR"; "" -> the current locale.
static func _key(locale: String) -> String:
	var code := locale if locale != "" else TranslationServer.get_locale()
	return code.replace("-", "_")


## "pt_BR" -> "pt".
static func _language(locale: String) -> String:
	return _key(locale).get_slice("_", 0).to_lower()
