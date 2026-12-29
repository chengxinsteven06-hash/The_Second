extends Node

## 时间、季节、天气与前三天软着陆规则。
## 游戏内 10 分钟 = 现实 7 秒；一天 06:00 (360) ~ 次日 02:00 (1560)。

const SEASONS: Array[String] = ["spring", "summer", "autumn", "winter"]
const SEASON_NAMES: Dictionary = {
	"spring": "春",
	"summer": "夏",
	"autumn": "秋",
	"winter": "冬",
}
const WEATHER_NAMES: Dictionary = {
	"clear": "晴",
	"rain": "雨",
	"fog": "灰雾",
	"snow": "雪",
	"blood_moon": "血月",
}

const START_MINUTE: int = 360        # 06:00
const NIGHT_MINUTE: int = 1200       # 20:00
const DEFAULT_CURFEW_MINUTE: int = 1560  # 02:00
const SECONDS_PER_TEN_MIN: float = 7.0
const DAYS_PER_SEASON: int = 28

var year: int = 1
var season: String = "spring"
var day: int = 1
var minute_of_day: int = START_MINUTE
var weather: String = "clear"
var first_seal_inspected: bool = false
var paused: bool = false
var _accum: float = 0.0


func reset_clock() -> void:
	year = 1
	season = "spring"
	day = 1
	minute_of_day = START_MINUTE
	weather = "clear"
	first_seal_inspected = false
	paused = false
	_accum = 0.0
	EventBus.time_changed.emit(year, season, day, minute_of_day)
	EventBus.weather_changed.emit(weather)
	EventBus.soft_landing_changed.emit(is_soft_landing())


func _process(delta: float) -> void:
	if paused:
		return
	if Net.is_client():
		return
	_accum += delta
	while _accum >= SECONDS_PER_TEN_MIN:
		_accum -= SECONDS_PER_TEN_MIN
		advance_minutes(10)


func is_soft_landing() -> bool:
	return year == 1 and season == "spring" and day <= 3 and not first_seal_inspected


func mark_first_seal_inspected() -> void:
	if not first_seal_inspected:
		var was_soft: bool = is_soft_landing()
		first_seal_inspected = true
		if was_soft:
			EventBus.soft_landing_changed.emit(false)


func is_night() -> bool:
	return minute_of_day >= NIGHT_MINUTE


func is_blood_moon() -> bool:
	return weather == "blood_moon" and is_night()


func is_raining() -> bool:
	return weather == "rain"


func get_weekday() -> int:
	# 0 = 周一 .. 4 = 周五 .. 6 = 周日
	return (day - 1) % 7


func get_season_cn() -> String:
	return str(SEASON_NAMES.get(season, season))


func get_weather_cn() -> String:
	return str(WEATHER_NAMES.get(weather, weather))


func get_time_text() -> String:
	var normalized: int = minute_of_day % 1440
	var h: int = normalized / 60
	var m: int = normalized % 60
	return "%02d:%02d" % [h, m]


func get_date_text() -> String:
	return "第%d年 %s %d日" % [year, get_season_cn(), day]


func get_total_days() -> int:
	var s_idx: int = maxi(0, SEASONS.find(season))
	return (year - 1) * 4 * DAYS_PER_SEASON + s_idx * DAYS_PER_SEASON + day


func get_curfew_minute(has_pocketwatch: bool = false) -> int:
	return DEFAULT_CURFEW_MINUTE + (60 if has_pocketwatch else 0)


func advance_minutes(amount: int) -> void:
	minute_of_day += amount
	EventBus.time_changed.emit(year, season, day, minute_of_day)


func set_time(hh: int, mm: int) -> void:
	var total: int = hh * 60 + mm
	if hh < 6:
		total += 1440
	minute_of_day = clampi(total, START_MINUTE, DEFAULT_CURFEW_MINUTE + 60)
	EventBus.time_changed.emit(year, season, day, minute_of_day)


func set_day_number(target_day: int) -> void:
	var was_soft: bool = is_soft_landing()
	day = clampi(target_day, 1, DAYS_PER_SEASON)
	weather = _roll_weather()
	EventBus.time_changed.emit(year, season, day, minute_of_day)
	EventBus.weather_changed.emit(weather)
	if was_soft != is_soft_landing():
		EventBus.soft_landing_changed.emit(is_soft_landing())


func advance_day() -> void:
	var was_soft: bool = is_soft_landing()
	day += 1
	if day > DAYS_PER_SEASON:
		day = 1
		var idx: int = SEASONS.find(season)
		idx += 1
		if idx >= SEASONS.size():
			idx = 0
			year += 1
		season = SEASONS[idx]
	minute_of_day = START_MINUTE
	_accum = 0.0
	weather = _roll_weather()
	EventBus.day_advanced.emit(year, season, day, weather)
	EventBus.time_changed.emit(year, season, day, minute_of_day)
	EventBus.weather_changed.emit(weather)
	if was_soft != is_soft_landing():
		EventBus.soft_landing_changed.emit(is_soft_landing())


func _roll_weather() -> String:
	if day == DAYS_PER_SEASON:
		return "blood_moon"
	if year == 1 and season == "spring" and day == 1:
		return "clear"
	var salt: String = "y%d_%s_d%d" % [year, season, day]
	var r: float = RngService.derive_rng(&"weather", salt).randf()
	if season == "winter":
		if r < 0.35:
			return "snow"
		if r < 0.55:
			return "fog"
		return "clear"
	if r < 0.22:
		return "rain"
	if r < 0.38:
		return "fog"
	return "clear"


func to_dict() -> Dictionary:
	return {
		"year": year,
		"season": season,
		"day": day,
		"minute_of_day": minute_of_day,
		"weather": weather,
		"first_seal_inspected": first_seal_inspected,
	}


func from_dict(d: Dictionary) -> void:
	year = maxi(1, int(d.get("year", 1)))
	season = str(d.get("season", "spring"))
	if not SEASONS.has(season):
		season = "spring"
	day = clampi(int(d.get("day", 1)), 1, DAYS_PER_SEASON)
	minute_of_day = int(d.get("minute_of_day", START_MINUTE))
	weather = str(d.get("weather", "clear"))
	first_seal_inspected = bool(d.get("first_seal_inspected", false))
	_accum = 0.0
	EventBus.time_changed.emit(year, season, day, minute_of_day)
	EventBus.weather_changed.emit(weather)
	EventBus.soft_landing_changed.emit(is_soft_landing())
