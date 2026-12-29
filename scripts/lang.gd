extends Node
## Other languages. The scenes come translated in story/text/<language>/; everything the game's own code says is English in the
## source and goes through Lang.t() at the point where it is drawn. (Game/src/core/i18n.ts)

const LANGS := [["en", "English"], ["pt-BR", "Português (Brasil)"], ["ja", "日本語"]]
## Shown before the game switches into a language nobody native has read through yet.
const UNPROOFED := {
	"pt-BR": ["Em orgulhosa homenagem à era de ouro dos jogos dos anos 90, nossas traduções para português brasileiro e japonês ainda não passaram por revisão nativa.\nEspere eventuais excentricidades charmosas — considere isso um autêntico recurso retrô.", "Continuar"],
	"ja": ["90年代の名作ゲーム黄金期への敬意を込め、日本語およびブラジルポルトガル語訳はネイティブ監修前の状態でお届けしております。\nときおり見かける愛嬌たっぷりの言い回しも、懐かしのレトロ仕様としてお楽しみください。", "続ける"],
}
signal changed

var lang := "en"
var _exact: Dictionary = {}
var _patterns: Array = []      # { re, head, now, holes }
var _cache: Dictionary = {}
var _hole := RegEx.create_from_string("\\$\\{(?:[^{}]|\\{(?:[^{}]|\\{[^{}]*\\})*\\})*\\}")
var _num_tail := RegEx.create_from_string("^([^\\d:]+?)(:? )(\\d[\\d,.%]*)$")
var _count := RegEx.create_from_string("^([^\\n]*[^\\s\\d]) *( \\(\\d+\\))$")
var _num_head := RegEx.create_from_string("^(\\d[\\d,.]*) ([^\\d]+)$")
## For finding what is still English in another language: AFG_WANTING=<file> writes down, at the end, every text that came through
## untranslated.
var _wanting := OS.get_environment("AFG_WANTING")
var _no_words: Dictionary = {}
var _word := RegEx.create_from_string("[A-Za-z]{2}")
var _gaps := RegEx.create_from_string(" {2,}")
var _marker := RegEx.create_from_string("^([^\\p{L}\\p{N}]+)([\\s\\S]+)$")

func _init() -> void:
	var sys := OS.get_locale().to_lower()
	var guess := "pt-BR" if sys.begins_with("pt") else ("ja" if sys.begins_with("ja") else "en")
	var want := str(Prefs.get_pref("lang", guess))
	var forced := OS.get_environment("AFG_LANG")
	use(forced if forced != "" else want)

func set_language(id: String) -> void:
	Prefs.set_pref("lang", id)
	use(id)
	Story.reload()
	changed.emit()

func use(id: String) -> void:
	lang = id if LANGS.any(func(l: Array) -> bool: return l[0] == id) else "en"
	_exact.clear()
	_patterns.clear()
	_cache.clear()
	# English has a list as well: the writer's wording for sentences the build wrote.
	_learn(Defs.read_json("res://story/text/%s/_strings.json" % lang))

func _esc(x: String) -> String:
	var out := ""
	for c in x:
		out += ("\\" + c) if "\\^$.*+?()[]{}|".contains(c) else c
	return out

func _learn(strings: Dictionary) -> void:
	for old: String in strings:
		var now: Variant = strings[old]
		if old == "" or not (now is String) or now == "" or now == old:
			continue
		var holes: Array = []
		for m in _hole.search_all(old):
			holes.append(m.get_string())
		if holes.is_empty():
			_exact[old] = now
			continue
		var jammed := false
		for n in range(2, holes.size()):
			jammed = jammed or old.contains(holes[n - 2] + holes[n - 1] + holes[n])
		if jammed:
			continue
		var any := "[\\s\\S]" if old.contains("\n") else "[^\\n]"
		var gap := "(%s*?)" % any if old.contains("  ·  ") else "((?:(?!  ·  )%s)*?)" % any
		var src := "^"
		var rest := old
		for h: String in holes:
			var i := rest.find(h)
			src += _esc(rest.substr(0, i)) + gap
			rest = rest.substr(i + h.length())
		src += _esc(rest) + "$"
		_patterns = _patterns.filter(func(p: Dictionary) -> bool: return p["src"] != src)
		_patterns.append({"gap": _hole.sub(old, "", true).contains("  "), "src": src, "re": null, "head": old.substr(0, old.find(holes[0])), "now": now, "holes": holes, "loose": _hole.sub(old, "", true).strip_edges() in ["the", "of"]})
	_patterns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["src"].length() > b["src"].length())

## A piece of text in the language being played, or as it came if there is nothing for it.
func t(text: String) -> String:
	if text == "" or (_exact.is_empty() and _patterns.is_empty()):
		return text
	if _cache.has(text):
		return _cache[text]
	var out: Variant = _exact.get(text)
	if out == null:
		var bare := text.strip_edges()
		if bare != text and _exact.has(bare):
			out = text.replace(bare, _exact[bare])
	if out == null:
		var gapped := _gaps.search(text) != null
		for p in _patterns:
			if p["head"] != "" and not text.begins_with(p["head"]):
				continue
			# a blank is a word or a name: it does not reach over a gap into the next sentence
			if gapped and not p["gap"] or p["loose"] and text.contains(": "):
				continue
			if p["re"] == null:
				p["re"] = RegEx.create_from_string(p["src"])
			var m: RegExMatch = p["re"].search(text)
			if m:
				var made: String = p["now"]
				var sure: bool = not p["loose"]
				for n in p["holes"].size():
					var part := m.get_string(n + 1)
					var said := t(part)
					sure = sure or said != part or part.is_valid_int()
					made = made.replace(p["holes"][n], said)
				if not sure:
					continue   # "X the Y" or "X of Y" around words nobody has translated: a sentence of its own, not this pattern
				out = made
				break
	if out == null and lang != "en":
		for sep in ["\n", "  ·  ", " · "]:
			if text.contains(sep):
				var parts: Array = []
				for x in text.split(sep):
					parts.append(t(x))
				out = sep.join(parts)
				break
		if out == null and _gaps.search(text.strip_edges()):   # several sentences or columns, two or more spaces apart
			var made := ""
			var at := 0
			for m in _gaps.search_all(text):
				made += t(text.substr(at, m.get_start() - at)) + m.get_string()
				at = m.get_end()
			out = made + t(text.substr(at))
		if out == null and text.ends_with(".") and _exact.has(text.trim_suffix(".")):
			out = _exact[text.trim_suffix(".")] + ("。" if lang == "ja" else ".")
		if out == null:
			var m := _num_tail.search(text)
			if m and _exact.has(m.get_string(1)):
				out = _exact[m.get_string(1)] + m.get_string(2) + m.get_string(3)
		if out == null:
			var m := _num_head.search(text)
			if m and _exact.has(m.get_string(2)):
				out = m.get_string(1) + " " + _exact[m.get_string(2)]
		if out == null:   # "Golden Glow Turnip (8)"
			var m := _count.search(text)
			if m and t(m.get_string(1)) != m.get_string(1):
				out = t(m.get_string(1)) + m.get_string(2)
		if out == null and text[0] != text[0].to_lower():   # "Hits harder": the list has it without its capital
			var said: Variant = _exact.get(text[0].to_lower() + text.substr(1))
			if said != null:
				out = str(said)[0].to_upper() + str(said).substr(1)
		if out == null:
			var m := _marker.search(text)
			if m:
				var x := t(m.get_string(2))
				if x != m.get_string(2):
					out = m.get_string(1) + x
	if out == null:
		out = text
		if _wanting != "" and lang != "en" and not _no_words.has(text) and _word.search(text):
			_no_words[text] = true
	if _cache.size() > 6000:
		_cache.clear()
	_cache[text] = out
	return out

func _exit_tree() -> void:
	if _wanting != "":
		var f := FileAccess.open(_wanting, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(_no_words.keys().map(func(x: String) -> String: return x.c_escape())))
