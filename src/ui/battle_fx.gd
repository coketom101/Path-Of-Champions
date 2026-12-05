extends RefCounted
# Battle animations. The combat screen is rebuilt after every move, so animations come from what changed
# between two renders: plan() compares a snapshot of the board before with the battle now (plus the engine's
# fx list of plays, casts and strikes) and returns a list of steps; play() runs them on the new widgets.
# plan() is plain data and tested headless. The "effects" setting picks how much runs:
#   full: everything (lunges, fly-ins, shakes, the cast card); reduced: flashes and fades only; off: nothing.

const STRIKE_GAP = 0.28     # seconds between one strike and the next in a combat
const LUNGE_IN = 0.13       # attacker moving to its target
const LUNGE_OUT = 0.22      # and back
const CAST_GAP = 0.45
const BIG_HIT = 5           # damage numbers this size or more are drawn bigger, with a bigger burst
const HUGE_HIT = 10         # and these are huge and golden (Power Fantasy fights reach them often)
const HIT_STOP_MIN = 4      # a hit this big on a unit freezes the action for a moment (full effects only)
const NEXUS_STOP_MIN = 3    # the same for Nexus damage
const HIT_STOP = 0.07       # seconds the action freezes
const HIT_STOP_SCALE = 0.06 # how slow time runs during the freeze
const ROUND_BANNER = 1.3    # seconds the round banner stays up
const ZAP_FLIGHT = 0.2      # a bolt of ability damage flying from its source to its target
const ZAP_MAX = 12          # at most this many such bolts in one move (a board-wide burn shows a dozen, not fifty)
const HudWidgets = preload("res://src/ui/hud_widgets.gd")
const Juice = preload("res://src/ui/battle_juice.gd")
const FxTheme = preload("res://src/ui/ui_theme.gd")

# Settings (main.apply_settings, settings_model.gd): animation speed (2.0 = twice as fast), screen shakes and
# bright flashes (off for photosensitive players: no white-hot flashes or bursts, numbers and fades stay).
static var speed = 1.0
static var shake = true
static var flashes = true

# Damage and healing number colours: red and green, or the colour-blind palette's pair (UITheme.colour_mode).
static func _hurt_colour() -> Color:
	return FxTheme.bad() if FxTheme.colour_safe else Color(1.0, 0.4, 0.4)

static func _heal_colour() -> Color:
	return FxTheme.good() if FxTheme.colour_safe else Color(0.5, 1.0, 0.5)

# Every battle animation tween runs through here so the animation speed setting applies to all of them.
static func _tween(node) -> Tween:
	var t = node.create_tween()
	t.set_speed_scale(clamp(speed, 0.25, 8.0))
	return t

# What the board looks like now, for the next plan().
static func snapshot(game):
	var units = {}
	for p in range(2):
		var i = 0
		for u in game.players[p]["board"]:
			var hp = game.health_of(u)
			var status = []
			if u.get("frozen", false):
				status.append("frostbite")
			if u.get("stunned", false):
				status.append("stun")
			if u.get("silenced", false):
				status.append("silence")
			units[u["uid"]] = {"side": p, "card": u["card"], "health": hp, "power": game.power_of(u), "slot": i,
				"max": hp + int(u.get("damage", 0)), "kw": game.keywords_of(u), "status": status}
			i += 1
	return {"units": units, "nexus": [game.players[0]["nexus"], game.players[1]["nexus"]],
		"round": game.round_num, "over": game.phase == "over", "winner": game.winner,
		"lost": [int(game.players[0].get("nexus_lost", 0)), int(game.players[1].get("nexus_lost", 0))],
		"played": int(game.players[0]["counters"].get("cards_played_round", 0)), "token": [game.players[0]["attack_token"], game.players[1]["attack_token"]],
		"hand": game.players[0]["hand"].duplicate(), "hand_n": [game.players[0]["hand"].size(), game.players[1]["hand"].size()],
		"mana": [[game.players[0]["mana"], game.players[0]["gems"], game.players[0]["spell_mana"]],
			[game.players[1]["mana"], game.players[1]["gems"], game.players[1]["spell_mana"]]]}

# Which of your hand cards are new since the last render (drawn or created): indexes into the new hand.
# Cards only ever join at the end, so the new ones are the ones left over after matching the old hand in order.
static func new_hand_cards(before_hand, after_hand):
	var left = {}
	for id in before_hand:
		left[id] = left.get(id, 0) + 1
	var out = []
	for i in range(after_hand.size()):
		var id = after_hand[i]
		if left.get(id, 0) > 0:
			left[id] -= 1
		else:
			out.append(i)
	return out

# How hard the screen shakes for this much Nexus damage, in pixels.
static func quake_for(amount):
	return clamp(3.0 + amount * 1.6, 4.0, 16.0)

# The steps to show for the change from `before` (a snapshot) to `after` (a snapshot), given the engine fx
# entries added in between. Each step: {anim, at (seconds from now), ...}.
static func plan(before, after, events, level):
	if level == "off" or before.is_empty():
		return []
	var full = level == "full"
	var out = []
	var impact = {}        # uid or "nexus0"/"nexus1" -> when it is first struck
	# a new round: a banner across the table saying whose attack it is
	if int(after.get("round", 0)) > int(before.get("round", 0)) and int(after.get("round", 0)) > 0:
		var tok = after.get("token", [false, false])
		var holder = 0 if tok[0] else (1 if tok[1] else -1)
		out.append({"anim": "round", "at": 0.0, "round": int(after["round"]), "side": holder, "slide": full})
	var t = 0.0
	# spells resolving: the card shows in the middle of the table, one after another
	var cast_t = 0.0
	for e in events:
		if e.get("t") == "cast":
			out.append({"anim": "cast", "at": cast_t, "card": e["card"], "side": e["p"]})
			cast_t += CAST_GAP if full else 0.25
	# effects of a spell land once its card has been seen
	var after_cast = 0.3 if cast_t > 0.0 else 0.0
	# strikes in combat: the attacker lunges at its target, the target flashes when hit
	var n = 0
	var prev = {}
	var landed = {}        # uid or "nexus0"/"nexus1" -> [{at, to}] for each strike, in order (strike by strike)
	# damage from abilities and spells (op damage/drain, the Wyrm's bite): a bolt flies from its source to what it
	# hurts and the hit lands when it arrives (full effects; a spell's own bolt already flies to its chosen target)
	var zaps = []
	var zap_land = {}      # uid or "nexus0"/"nexus1" -> when the first bolt reaches it
	var cast_targets = {}
	for e in events:
		if e.get("t") == "cast" and typeof(e.get("target", -1)) == TYPE_INT:
			cast_targets[e["target"]] = true
	for e in events:
		if e.get("t") == "zap" or e.get("t") == "wyrm":
			if not full or zaps.size() >= ZAP_MAX:
				continue
			var src = int(e.get("src", -1))
			var key = ("nexus%d" % int(e["nexus"])) if e.has("nexus") else e.get("dst", -1)
			if e.get("t") == "wyrm":
				key = "nexus%d" % int(e.get("p", 0))
			if (typeof(key) == TYPE_INT and src == key) or (src == -1 and cast_targets.has(key)):
				continue
			# launched as the strike before it lands (or once the spell has been seen)
			var launch = (n - 1) * STRIKE_GAP + LUNGE_IN if n > 0 else after_cast
			var z = {"anim": "zap", "at": launch, "src": src, "side": int(e.get("p", 0)), "kind": "curse" if e.get("t") == "wyrm" else "hurt"}
			if typeof(key) == TYPE_STRING:
				z["nexus"] = int(key.substr(5))
				if e.get("t") == "wyrm":
					z["side"] = -1   # the Wyrm rises from the middle of the table
			else:
				z["uid"] = key
			zaps.append(z)
			if not zap_land.has(key):
				zap_land[key] = launch + ZAP_FLIGHT
			continue
		if e.get("t") != "strike":
			continue
		# a blocker strikes back at the same moment as the attacker strikes it
		var counter = prev.has("dst") and e.has("dst") and prev["dst"] == e["src"] and prev["src"] == e["dst"]
		if counter:
			n -= 1
		var at = n * STRIKE_GAP
		if counter:
			out.append({"anim": "clash", "at": at + (LUNGE_IN if full else 0.0), "a": e["dst"], "b": e["src"]})
		prev = {} if counter else e
		var key = ("nexus%d" % e["nexus"]) if e.has("nexus") else e["dst"]
		if not impact.has(key):
			impact[key] = at + (LUNGE_IN if full else 0.0)
		if e.has("hp") or e.has("nx"):
			if not landed.has(key):
				landed[key] = []
			landed[key].append({"at": at + (LUNGE_IN if full else 0.0), "to": int(e.get("hp", e.get("nx", 0)))})
		if full:
			# blade: a Volley's Spectral Blade flies all the way into its target as a sword of light
			var step = {"anim": "lunge", "at": at, "uid": e["src"], "trail": true, "card": str(e.get("card", "")), "blade": e.get("blade", false),
				"side": int(before["units"].get(e["src"], after["units"].get(e["src"], {})).get("side", 0))}
			if e.has("nexus"):
				step["nexus"] = e["nexus"]
			else:
				step["target"] = e["dst"]
			out.append(step)
		n += 1
	var struck = n * STRIKE_GAP + (LUNGE_IN if full else 0.0)
	out.append_array(zaps)
	# units: damage, healing, deaths and arrivals
	for uid in after["units"]:
		var now = after["units"][uid]
		if before["units"].has(uid):
			var was = before["units"][uid]["health"]
			if landed.has(uid):
				_strike_steps(out, "hit", "heal", "uid", uid, was, now["health"], landed[uid], struck, full)
			elif now["health"] < was:
				var dmg = was - now["health"]
				out.append({"anim": "hit", "at": impact.get(uid, zap_land.get(uid, after_cast)), "uid": uid, "amount": dmg, "shake": full,
					"size": hit_size(dmg), "from": was, "to": now["health"], "stop": full and dmg >= HIT_STOP_MIN})
			elif now["health"] > was:
				out.append({"anim": "heal", "at": after_cast, "uid": uid, "amount": now["health"] - was, "from": was, "to": now["health"]})
		else:
			out.append({"anim": "summon", "at": 0.0, "uid": uid, "side": now["side"], "fly": full, "card": now["card"]})
	for uid in before["units"]:
		if not after["units"].has(uid):
			var was = before["units"][uid]
			out.append({"anim": "death", "at": impact.get(uid, zap_land.get(uid, struck if n > 0 else after_cast)) + 0.08, "uid": uid,
				"side": was["side"], "card": was["card"], "fall": full})
	# survivors stay where they were until the dead have faded, then slide to their new places
	var settle = 0.0
	for st in out:
		if st["anim"] == "death":
			settle = max(settle, float(st["at"]) + 0.35)
	out.append({"anim": "settle", "at": settle})
	for p in range(2):
		var d = after["nexus"][p] - before["nexus"][p]
		if landed.has("nexus%d" % p):
			_strike_steps(out, "nexus_hit", "nexus_heal", "side", p, before["nexus"][p], after["nexus"][p], landed["nexus%d" % p], struck, full)
		elif d < 0:
			# Nexus damage without a strike of its own (Overwhelm spill, Impact) lands with the blows, not before them
			out.append({"anim": "nexus_hit", "at": impact.get("nexus%d" % p, zap_land.get("nexus%d" % p, struck if n > 0 else after_cast)), "side": p, "amount": -d, "shake": full,
				"size": hit_size(-d), "from": before["nexus"][p], "to": after["nexus"][p],
				"quake": quake_for(-d) if full else 0.0, "stop": full and -d >= NEXUS_STOP_MIN})
		elif d > 0:
			out.append({"anim": "nexus_heal", "at": after_cast, "side": p, "amount": d, "from": before["nexus"][p], "to": after["nexus"][p]})
	# cards arriving in your hand fly in from your deck, one after another; the enemy's hand count ticks up
	if before.has("hand") and after.has("hand"):
		var k = 0
		for i in new_hand_cards(before["hand"], after["hand"]):
			out.append({"anim": "draw", "at": 0.1 + k * 0.12, "index": i, "side": 0, "fly": full})
			k += 1
	# mana: spent gems fade out, refilled and new gems light up
	if before.has("mana") and after.has("mana"):
		for p in range(2):
			if before["mana"][p] != after["mana"][p]:
				out.append({"anim": "mana", "at": after_cast, "side": p, "from": before["mana"][p], "to": after["mana"][p]})
	# champion level-ups: once the blows that caused them have landed, the card flips over to its new form
	# (from: the face it showed before; a chain of forms in one move flips once, from the first to the last)
	var flipped = {}
	for e in events:
		if e.get("t") == "level_up" and after["units"].has(e["uid"]):
			var uid = e["uid"]
			if flipped.has(uid):
				flipped[uid]["card"] = e.get("card", "")
				flipped[uid]["path_name"] = e.get("path_name", flipped[uid]["path_name"]) if str(e.get("path_name", "")) != "" else flipped[uid]["path_name"]
				continue
			var was = before["units"].get(uid, after["units"][uid])
			var step = {"anim": "level_up", "at": max(struck if n > 0 else 0.0, after_cast) + 0.1, "uid": uid, "big": full,
				"from": e.get("from", was.get("card", "")), "card": e.get("card", after["units"][uid]["card"]),
				"path_name": str(e.get("path_name", "")),
				"from_power": int(was.get("power", after["units"][uid].get("power", 0))), "from_health": int(was.get("health", 0)),
				"to_health": int(after["units"][uid]["health"])}
			flipped[uid] = step
			out.append(step)
	# the new form's extra Health shows when the card turns over, not as a heal before it
	if not flipped.is_empty():
		out = out.filter(func(st): return not (st["anim"] == "heal" and flipped.has(st.get("uid", -1))))
	# the bigger moments: stat and keyword pops, spell bolts, kill callouts, combos, the finishing blow (battle_juice.gd)
	Juice.extra(before, after, events, full, out, {"after_cast": after_cast, "struck": struck, "strikes": n})
	# Health that comes with a stat buff is not healing: the buff chip says it
	var grown = {}
	for st in out:
		if st["anim"] == "buff" and int(st["health"]) > 0:
			grown[st["uid"]] = int(st["health"])
	if not grown.is_empty():
		out = out.filter(func(st): return not (st["anim"] == "heal" and grown.has(st.get("uid", -1)) and int(st["amount"]) <= grown[st["uid"]]))
	return out

# Strike by strike: one hit per strike that lands, each taking the number from where the last one left it,
# then whatever else changed it (Overwhelm spill, Last Breath, healing) lands once the fighting is over.
static func _strike_steps(out, hurt, heal, key, id, was, final, hits, struck, full):
	var cur = was
	for h in hits:
		if h["to"] < cur:
			_change_step(out, hurt, key, id, cur, h["to"], h["at"], full)
			cur = h["to"]
	if final < cur:
		_change_step(out, hurt, key, id, cur, final, struck, full)
	elif final > cur:
		var st = {"anim": heal, "at": struck, key: id, "amount": final - cur, "from": cur, "to": final}
		out.append(st)

static func _change_step(out, anim, key, id, from, to, at, full):
	var amount = from - to
	var st = {"anim": anim, "at": at, key: id, "amount": amount, "shake": full, "size": hit_size(amount), "from": from, "to": to}
	if anim == "nexus_hit":
		st["quake"] = quake_for(amount) if full else 0.0
		st["stop"] = full and amount >= NEXUS_STOP_MIN
	else:
		st["stop"] = full and amount >= HIT_STOP_MIN
	out.append(st)

# "normal", "big" or "huge": how a damage number of this size is drawn.
static func hit_size(amount):
	return "huge" if amount >= HUGE_HIT else ("big" if amount >= BIG_HIT else "normal")

const NUMBER_FONT = {"normal": 28, "big": 40, "huge": 56}

# How long a plan takes to finish, in seconds.
static func duration(steps):
	var end = 0.0
	for s in steps:
		end = max(end, float(s["at"]) + (1.0 if s["anim"] == "cast" else (1.2 if s["anim"] == "level_up" else (ROUND_BANNER if s["anim"] == "round" else Juice.duration_of(s["anim"])))))
	return end

# ---------- running a plan on widgets (only inside the scene tree) ----------
# Health and Nexus numbers keep their old values until each hit lands, so nothing is spoiled in advance.
# Called on the new widgets straight away, before the first frame is drawn; play() lands the new values.
static func hold(steps, widgets, orbs, more = {}):
	var held = {}
	for s in steps:
		if s["anim"] == "draw":
			var hand = more.get("hand", [])
			if s["index"] < hand.size() and is_instance_valid(hand[s["index"]]):
				hand[s["index"]].modulate.a = 0.0   # shown when it flies in
			continue
		if s["anim"] == "mana":
			var mw = more.get("mana", [null, null])[s["side"]]
			if is_instance_valid(mw):
				mw.hold_mana(s["from"])
			continue
		var hk = ("n%d" % s["side"]) if s["anim"].begins_with("nexus") else str(s.get("uid", ""))
		if s["anim"] in ["hit", "heal", "nexus_hit", "nexus_heal"]:
			if held.has(hk):
				continue
			held[hk] = true
		if s["anim"] == "summon" and is_instance_valid(widgets.get(s["uid"])):
			widgets[s["uid"]].modulate.a = 0.0   # shown by play() when it arrives
		elif s["anim"] in ["hit", "heal"] and s.has("from"):
			var hw = widgets.get(s["uid"])
			if is_instance_valid(hw) and "info" in hw and hw.info.has("health"):
				hw.info["health"] = s["from"]
				hw.queue_redraw()
		elif s["anim"] in ["nexus_hit", "nexus_heal"] and s.has("from") and s["side"] < orbs.size() and is_instance_valid(orbs[s["side"]]):
			orbs[s["side"]].value = s["from"]
			orbs[s["side"]].queue_redraw()

# host: a node in the tree to own the tweens; layer: a full-screen Control for ghosts and bursts;
# widgets: uid -> CardWidget now on the board; old_rects: uid -> global Rect2 from the previous render;
# orbs: [your Nexus orb, enemy Nexus orb]; make_card: Callable(card_id, size) -> a CardWidget for ghosts.
# origin: {"card", "rect"} for a card you have just played from your hand: it flies from there to the board.
# more: {"hand": hand widgets, "deck": [your deck pile rect, enemy deck pile rect], "mana": [mana widgets]}.
static func play(steps, layer, widgets, old_rects, orbs, make_card, center = Vector2.ZERO, origin = {}, more = {}):
	Juice.speed = speed
	Juice.shake = shake
	Juice.flashes = flashes
	if center == Vector2.ZERO:
		center = layer.get_viewport_rect().size / 2
	Juice.schedule_sounds(steps, layer, more.get("sfx", Callable()))
	# first put every survivor back where it was drawn before, so nothing jumps while the dead fade out
	var settle_at = 0.0
	for s in steps:
		if s["anim"] == "settle":
			settle_at = float(s["at"])
	for uid in widgets:
		var w = widgets[uid]
		if is_instance_valid(w) and old_rects.has(uid):
			var now = w.get_global_rect()
			var shift = old_rects[uid].position - now.position
			# a unit that moves between the bench and the battle lane also changes size: it grows or shrinks on the way
			var grow = old_rects[uid].size.x / now.size.x if now.size.x > 0 else 1.0
			if shift.length() > 2.0 or abs(grow - 1.0) > 0.05:
				var home = w.position
				w.position = home + shift
				var t = _tween(w).set_parallel(true)
				t.tween_property(w, "position", home, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(settle_at)
				if abs(grow - 1.0) > 0.05:
					# no hover while it grows or shrinks: the hover tween would fight over the scale
					var filter = w.mouse_filter
					w.mouse_filter = Control.MOUSE_FILTER_IGNORE
					w.pivot_offset = Vector2.ZERO
					w.scale = Vector2(grow, grow)
					t.tween_property(w, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(settle_at)
					t.chain().tween_callback(func():
						w.pivot_offset = w.size / 2
						w.mouse_filter = filter)
	# a champion about to level up shows its old face until the flip
	for s in steps:
		if s["anim"] == "level_up" and is_instance_valid(widgets.get(s["uid"])):
			_old_face(widgets[s["uid"]], s, make_card)
	# the dead first: their ghosts stand where they were until they fall, so a unit that dies in this move (an
	# Ephemeral attacker, a Volley blade, an attacker killed by its blocker) can still be seen charging in
	var ghosts = {}
	for s in steps:
		if s["anim"] == "death" and old_rects.has(s["uid"]) and make_card.is_valid():
			var r = old_rects[s["uid"]]
			var ghost = make_card.call(s["card"], r.size)
			if ghost != null:
				_fall(layer, ghost, r, s.get("fall", false), float(s["at"]))
				ghosts[s["uid"]] = ghost
			if s.get("fall", false):
				Juice.shatter(layer, r, Color(1.0, 0.6, 0.3) if s["side"] == 1 else Color(0.55, 0.75, 1.0), float(s["at"]) + 0.06, int(s["uid"]))
	var origin_used = false
	for s in steps:
		var a = s["anim"]
		var at = float(s["at"])
		match a:
			"lunge":
				var w = widgets.get(s["uid"])
				var ghost = not is_instance_valid(w)
				if ghost:
					w = ghosts.get(s["uid"])
				var to = _target_point(s, widgets, old_rects, orbs)
				if to == Vector2.ZERO:
					continue
				var col = Color(1.0, 0.85, 0.45) if s.get("side", 0) == 0 else Color(1.0, 0.45, 0.4)
				if s.get("blade", false):
					# a Volley blade: a sword of light leaves its card and flies all the way into the target
					var from = _center_of(w) if is_instance_valid(w) else old_rects.get(s["uid"], Rect2()).get_center()
					if from == Vector2.ZERO:
						from = center + Vector2(0, 220 if s.get("side", 0) == 0 else -220)
					Juice.blade(layer, from, to, at, LUNGE_IN, Color(0.6, 0.9, 1.0) if s.get("side", 0) == 0 else Color(1.0, 0.55, 0.75))
					if ghost and is_instance_valid(w):
						_launch_fade(w, at)
					elif is_instance_valid(w):
						_lunge(w, to, at)
				elif is_instance_valid(w):
					_lunge(w, to, at, ghost)
					if s.get("trail", false):
						Juice.streak(layer, _center_of(w), to, at, col)
			"zap":
				var to = _target_point(s, widgets, old_rects, orbs)
				var src = s.get("src", -1)
				var sw = widgets.get(src)
				if not is_instance_valid(sw):
					sw = ghosts.get(src)
				var from = _center_of(sw) if is_instance_valid(sw) else old_rects.get(src, Rect2()).get_center()
				if from == Vector2.ZERO:
					# no unit behind it (a spell, a Round Start burn): it comes from that side of the table
					var off = {0: 40, 1: -40}.get(int(s.get("side", 0)), 0)
					from = center + Vector2(0, off)
				if to != Vector2.ZERO and from.distance_to(to) > 8.0:
					Juice.bolt(layer, from, to, at, Juice.BOLT_COLOURS.get(s.get("kind", "hurt"), Color.WHITE), ZAP_FLIGHT)
			"hit":
				var w = widgets.get(s["uid"])
				if is_instance_valid(w):
					var size = s.get("size", "normal")
					_flash(w, Color(1.9, 0.6, 0.55), at)
					_number(w, "-%d" % s["amount"], Color(1.0, 0.82, 0.3) if size == "huge" else _hurt_colour(), at, NUMBER_FONT.get(size, 28))
					_land_stat(w, s.get("to", -1), at)
					if s.get("shake", false):
						_shake(w, at, 1.0 + min(s["amount"], 8) * 0.15)
					_burst(layer, _center_of(w), Color(1.0, 0.45, 0.3), at, {"normal": 1.0, "big": 1.5, "huge": 2.1}.get(size, 1.0))
					if s.get("stop", false):
						_hit_stop(layer, at)
			"heal":
				var w = widgets.get(s["uid"])
				if is_instance_valid(w):
					_flash(w, Color(0.7, 1.6, 0.8), at)
					_number(w, "+%d" % s["amount"], _heal_colour(), at)
					_land_stat(w, s.get("to", -1), at)
			"summon":
				var w = widgets.get(s["uid"])
				if is_instance_valid(w):
					var from_hand = not origin_used and s.get("fly", false) and s["side"] == 0 and origin.get("card", "") == s.get("card", "~") and origin.has("rect")
					if from_hand:
						origin_used = true
						_arrive_from(layer, w, origin["rect"], at)
					else:
						_arrive(w, s["side"], s.get("fly", false), at)
			"nexus_hit", "nexus_heal":
				var orb = orbs[s["side"]] if s["side"] < orbs.size() else null
				if is_instance_valid(orb):
					var hurt = a == "nexus_hit"
					_flash(orb, Color(1.9, 0.6, 0.55) if hurt else Color(0.7, 1.6, 0.8), at)
					var nsize = s.get("size", "normal") if hurt else "normal"
					_number(orb, ("-%d" if hurt else "+%d") % s["amount"], Color(1.0, 0.82, 0.3) if nsize == "huge" else (_hurt_colour() if hurt else _heal_colour()), at, NUMBER_FONT.get(nsize, 28))
					_land_nexus(orb, s.get("to", -1), at)
					if hurt:
						_burst(layer, _center_of(orb), Color(1.0, 0.35, 0.25), at, {"normal": 1.4, "big": 1.9, "huge": 2.6}.get(nsize, 1.4))
						if float(s.get("quake", 0.0)) > 0.0:
							_quake(layer.get_parent(), float(s["quake"]), at)
						if s.get("stop", false):
							_hit_stop(layer, at)
			"level_up":
				var w = widgets.get(s["uid"])
				if is_instance_valid(w):
					if w.has_meta("new_face"):
						_level_flip(layer, w, s, at)
					else:
						_level_flourish(layer, w, at, s.get("big", true))
					if s.get("big", true):
						_quake(layer.get_parent(), 6.0, at + (FLIP_HALF if w.has_meta("new_face") else 0.0))
			"round":
				_round_banner(layer, s["round"], s["side"], at, s.get("slide", false), center)
			"draw":
				var hand = more.get("hand", [])
				var decks = more.get("deck", [])
				if s["index"] < hand.size() and is_instance_valid(hand[s["index"]]):
					var from = decks[0] if decks.size() > 0 else Rect2()
					_draw_in(hand[s["index"]], from, at, s.get("fly", false))
			"mana":
				var mw = more.get("mana", [null, null])[s["side"]]
				if is_instance_valid(mw):
					mw.play_mana(s["from"], s["to"], at)
			"clash":
				var wa = widgets.get(s["a"])
				var wb = widgets.get(s["b"])
				var pa = _center_of(wa) if is_instance_valid(wa) else old_rects.get(s["a"], Rect2()).get_center()
				var pb = _center_of(wb) if is_instance_valid(wb) else old_rects.get(s["b"], Rect2()).get_center()
				if pa != Vector2.ZERO and pb != Vector2.ZERO:
					Juice.clash(layer, (pa + pb) / 2.0, at, int(s["a"]) * 31 + int(s["b"]))
			"buff", "debuff":
				var w = widgets.get(s["uid"])
				if is_instance_valid(w):
					var col = Color(1.0, 0.84, 0.3) if a == "buff" else Color(0.8, 0.5, 1.0)
					_number(w, s["text"], col, at, 24)
					if s.get("rise", false):
						Juice.rise(w, col, at, a == "buff")
					else:
						_flash(w, Color(1.5, 1.35, 0.8) if a == "buff" else Color(1.2, 0.9, 1.5), at)
			"keyword":
				var w = widgets.get(s["uid"])
				var lookup = more.get("keyword", Callable())
				if is_instance_valid(w):
					var slot = 0
					for kw in s["ids"]:
						var found = lookup.call(kw) if lookup.is_valid() else {}
						var label = str(found.get("name", str(kw).get_slice(":", 1) if ":" in str(kw) else str(kw))).to_upper()
						Juice.tag(layer, w, label, found.get("icon"), Color(1.0, 0.84, 0.4), at, s.get("punch", false), slot)
						slot += 1
			"status":
				var w = widgets.get(s["uid"])
				if is_instance_valid(w) and Juice.STATUS_TEXT.has(s["what"]):
					var st = Juice.STATUS_TEXT[s["what"]]
					Juice.tag(layer, w, st[0], null, st[1], at, true)
					Juice.ring(layer, _center_of(w), st[1], at, 1.3)
			"bolt":
				var w = widgets.get(s["uid"])
				var to = _center_of(w) if is_instance_valid(w) else old_rects.get(s["uid"], Rect2()).get_center()
				if to != Vector2.ZERO:
					Juice.bolt(layer, center + Vector2(0, 40 if s.get("side", 0) == 0 else -40), to, at,
						Juice.BOLT_COLOURS.get(s.get("kind", "magic"), Color.WHITE))
			"callout":
				Juice.callout(layer, s["text"], center + Vector2(0, -110), at, Color(1.0, 0.8, 0.3), 54 if s.get("n", 2) >= 3 else 46, s.get("punch", false))
			"combo":
				var hand = more.get("hand", [])
				var spot = center + Vector2(-260, 170)
				for hw in hand:
					if is_instance_valid(hw):
						spot = hw.get_global_rect().position + Vector2(-90, -24)
						break
				Juice.callout(layer, "COMBO x%d" % s["n"], spot, at, Color(0.55, 0.95, 1.0), 28 + min(s["n"], 6) * 3, s.get("punch", false), "", 0.4)
			"finisher":
				var orb = orbs[s["loser"]] if s["loser"] < orbs.size() else null
				if s.get("slow", false):
					_hit_stop(layer, at, Juice.SLOW_SCALE, Juice.SLOW_SECONDS)
					_quake(layer.get_parent(), 18.0, at)
				Juice.screen_flash(layer, Color(1.0, 0.95, 0.85) if s.get("win", false) else Color(0.8, 0.05, 0.05), at, 0.35)
				if is_instance_valid(orb):
					var orect = orb.get_global_rect()
					Juice.ring(layer, orect.get_center(), Color(1.0, 0.85, 0.4), at, 2.2)
					Juice.ring(layer, orect.get_center(), Color(1.0, 0.5, 0.3), at + 0.12, 3.4)
					if s.get("slow", false):
						Juice.shatter(layer, orect, Color(1.0, 0.75, 0.35) if s.get("win", false) else Color(0.6, 0.8, 1.0), at, 4242, 2.0)
				Juice.hold_banner(more.get("banner"), at + (0.75 if s.get("slow", false) else 0.3), s.get("slow", false))
			"flawless":
				Juice.callout(layer, "FLAWLESS", center + Vector2(0, 110), at, Color(0.75, 1.0, 0.95), 40, s.get("punch", false),
					str(more.get("flawless_reward", "Your Nexus took no damage")), 1.6)
			"cast":
				if make_card.is_valid():
					var c = make_card.call(s["card"], Vector2(168, 236))
					if c != null:
						var start = Rect2()
						if not origin_used and s["side"] == 0 and origin.get("card", "") == s["card"] and origin.has("rect"):
							origin_used = true
							start = origin["rect"]
						_show_cast(layer, c, s["side"], at, center, start)

# A damage or healing number rising from a widget, when the hit lands.
static func _number(w, text, color, at, font_size = 28):
	var t = _tween(w)
	t.tween_interval(at)
	t.tween_callback(func():
		var f = HudWidgets.floating(text, color, font_size)
		f.position = Vector2(w.size.x / 2 - font_size * 0.5, -font_size * 0.3)
		w.add_child(f))

# The held health number changes to its new value as the hit lands, with a pop.
static func _land_stat(w, value, at):
	if value < 0 or not ("info" in w):
		return
	var t = _tween(w)
	t.tween_interval(at)
	t.tween_callback(func():
		w.info["health"] = value
		w.queue_redraw())
	if "stat_pop" in w:
		t.tween_property(w, "stat_pop", 1.0, 0.05)
		t.tween_property(w, "stat_pop", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

static func _land_nexus(orb, value, at):
	if value < 0:
		return
	var t = _tween(orb)
	t.tween_interval(at)
	t.tween_callback(func():
		orb.value = value
		orb.queue_redraw())
	t.tween_property(orb, "pop", 1.0, 0.05)
	t.tween_property(orb, "pop", 0.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# ---------- level-up card flip ----------
const FLIP_LIFT = 0.16      # the card rises before it turns
const FLIP_HALF = 0.17      # each half of the turn (old face to edge, edge to new face)
const FLIP_SCALE = 1.16

# The face a levelling champion shows until it flips: the old card's name, art and text with its old numbers.
# The new face is kept in the widget's "new_face" meta for _level_flip. Needs a CardWidget (info + name_label).
static func _old_face(w, s, make_card):
	if not ("info" in w) or not make_card.is_valid() or str(s.get("from", "")) == "" or s.get("from") == s.get("card"):
		return
	var old_card = make_card.call(s["from"], w.size)
	if old_card == null:
		return
	var new_info = w.info
	var old_info = new_info.duplicate()
	for k in ["id", "name", "art", "art_file", "keywords", "keyword_ids", "text", "kind", "subtitle", "items", "level"]:
		if old_card.info.has(k):
			old_info[k] = old_card.info[k]
		else:
			old_info.erase(k)
	if old_info.has("power"):
		old_info["power"] = s.get("from_power", old_info["power"])
	if old_info.has("health"):
		old_info["health"] = s.get("from_health", old_info["health"])
	old_card.free()
	w.set_meta("new_face", new_info)
	_show_face(w, old_info)

static func _show_face(w, face):
	if w.has_method("show_face"):
		w.show_face(face)
		return
	w.info = face
	if "name_label" in w and w.name_label != null:
		w.name_label.text = str(face.get("name", ""))
	if "text_label" in w and w.text_label != null and face.has("text"):
		w.text_label.text = str(face["text"])
	w.queue_redraw()

# The card rises, turns edge-on, comes back showing the new form in a golden burst, and settles.
# big (full effects): the lift, light rays and a second burst; reduced effects: just the turn.
static func _level_flip(layer, w, s, at):
	var big = s.get("big", true)
	var new_face = w.get_meta("new_face")
	w.remove_meta("new_face")
	new_face["health"] = s.get("to_health", new_face.get("health", 0)) if new_face.has("health") else 0
	if not new_face.has("health"):
		new_face.erase("health")
	w.pivot_offset = w.size / 2
	var lift = FLIP_LIFT if big else 0.0
	var top = FLIP_SCALE if big else 1.0
	var t = _tween(w)
	t.tween_interval(at)
	if big:
		t.tween_property(w, "scale", Vector2(top, top), lift).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(w, "scale", Vector2(0.0, top * 1.04), FLIP_HALF).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(func(): _show_face(w, new_face))
	t.tween_property(w, "scale", Vector2(top, top), FLIP_HALF).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if big:
		t.tween_interval(0.12)
		t.tween_property(w, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var reveal = at + lift + FLIP_HALF
	_flash(w, Color(2.2, 1.8, 0.7), reveal)
	_number(w, "LEVEL UP", Color(1.0, 0.86, 0.35), reveal, 30)
	if str(s.get("path_name", "")) != "":
		_number(w, str(s["path_name"]).to_upper(), Color(1.0, 0.95, 0.75), reveal + 0.22, 18)
	if big:
		_rays(layer, _center_of(w), w.size.y * 1.5, at, lift + 2.0 * FLIP_HALF + 0.35, w.get_parent())
		_burst(layer, _center_of(w), Color(1.0, 0.85, 0.35), reveal, 2.4)
		_burst(layer, _center_of(w), Color(1.0, 0.95, 0.7), reveal + 0.18, 3.2)

# Slowly turning golden light rays behind a levelling card.
static func _rays(layer, at_pos, reach, at, length, w_parent = null):
	var r = Rays.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Vector2(reach, reach) * 1.2
	r.pivot_offset = r.size / 2
	r.modulate.a = 0.0
	# behind the card: first child of the card's slot when there is one, else on the effects layer
	var holder = layer if w_parent == null else w_parent
	holder.add_child(r)
	if holder != layer:
		holder.move_child(r, 0)
	r.global_position = at_pos - r.size / 2
	var t = _tween(r)
	t.tween_interval(at)
	t.set_parallel(true)
	t.tween_property(r, "modulate:a", 1.0, 0.2)
	t.tween_property(r, "rotation", 0.9, length + 0.4)
	t.chain().tween_property(r, "modulate:a", 0.0, 0.4).set_delay(max(0.0, length - 0.2))
	t.chain().tween_callback(r.queue_free)

class Rays extends Control:
	func _draw():
		var c = size / 2
		var r = size.x / 2
		draw_circle(c, r * 0.45, Color(1.0, 0.85, 0.4, 0.12))
		for i in range(12):
			var a = TAU * i / 12.0
			var a2 = a + 0.11
			var pts = PackedVector2Array([c, c + Vector2(cos(a), sin(a)) * r, c + Vector2(cos(a2), sin(a2)) * r])
			draw_colored_polygon(pts, Color(1.0, 0.86, 0.4, 0.16 if i % 2 == 0 else 0.09))

# A champion levelling up: golden flash, a swelling pop, two bursts and a "LEVEL UP" banner.
static func _level_flourish(layer, w, at, big):
	_flash(w, Color(2.2, 1.8, 0.7), at)
	_burst(layer, _center_of(w), Color(1.0, 0.85, 0.35), at, 2.4)
	_burst(layer, _center_of(w), Color(1.0, 0.95, 0.7), at + 0.18, 3.2)
	_number(w, "LEVEL UP", Color(1.0, 0.86, 0.35), at, 30)
	if big:
		w.pivot_offset = w.size / 2
		var t = _tween(w)
		t.tween_interval(at)
		t.tween_property(w, "scale", Vector2(1.18, 1.18), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_property(w, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

static func _center_of(n):
	return n.get_global_rect().get_center()

# stay: a ghost of a unit that dies in this move charges in and fades where it struck (it does not go back).
static func _lunge(w, to, at, stay = false):
	var home = w.position
	var reach = (to - _center_of(w)) * 0.6
	if reach.length() > 150:
		reach = reach.normalized() * 150
	w.z_index = 5
	var t = _tween(w)
	t.tween_interval(at)
	t.tween_property(w, "position", home + reach, LUNGE_IN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if stay:
		return
	t.tween_property(w, "position", home, LUNGE_OUT).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(func(): w.z_index = 0)

# A Volley blade's card dims as the blade leaves it (it vanishes for good when it dies).
static func _launch_fade(w, at):
	var t = _tween(w)
	t.tween_interval(at)
	t.tween_property(w, "modulate:a", 0.35, 0.1)

# Where a strike or a bolt lands: a unit (on the board now, or where it stood), or a Nexus orb.
static func _target_point(s, widgets, old_rects, orbs) -> Vector2:
	if s.has("nexus"):
		var i = int(s["nexus"])
		return _center_of(orbs[i]) if i < orbs.size() and is_instance_valid(orbs[i]) else Vector2.ZERO
	var key = s.get("target", s.get("uid", -1)) if s["anim"] == "lunge" else s.get("uid", -1)
	var tw = widgets.get(key)
	if is_instance_valid(tw):
		return _center_of(tw)
	if old_rects.has(key):
		return old_rects[key].get_center()
	return Vector2.ZERO

static func _flash(w, color, at):
	if not flashes:
		return
	var base = w.modulate
	var t = _tween(w)
	t.tween_interval(at)
	t.tween_property(w, "modulate", color, 0.06)
	t.tween_property(w, "modulate", base, 0.3)

static func _shake(w, at, strength = 1.0):
	if not shake:
		return
	var home = w.position
	var t = _tween(w)
	t.tween_interval(at + 0.02)
	for dx in [7, -6, 4, -2]:
		t.tween_property(w, "position", home + Vector2(dx * strength, 0), 0.04)
	t.tween_property(w, "position", home, 0.05)

static func _arrive(w, side, fly, at):
	var home = w.position
	w.modulate.a = 0.0
	w.pivot_offset = w.size / 2
	var t = _tween(w)
	t.tween_interval(at)
	if fly:
		w.position = home + Vector2(0, 110 if side == 0 else -110)
		w.scale = Vector2(0.7, 0.7)
		t.set_parallel(true)
		t.tween_property(w, "position", home, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(at)
		t.tween_property(w, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(at)
		t.tween_property(w, "modulate:a", 1.0, 0.18).set_delay(at)
	else:
		t.tween_property(w, "modulate:a", 1.0, 0.22)

static func _fall(layer, ghost, rect, fall, at):
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ghost)
	ghost.global_position = rect.position
	ghost.size = rect.size
	ghost.pivot_offset = rect.size / 2
	var t = _tween(ghost)
	t.tween_interval(at)
	t.tween_property(ghost, "modulate", Color(2.0, 0.6, 0.5, 1.0), 0.08)
	t.set_parallel(true)
	t.tween_property(ghost, "modulate", Color(0.4, 0.3, 0.35, 0.0), 0.45).set_delay(0.08)
	if fall:
		t.tween_property(ghost, "scale", Vector2(0.72, 0.72), 0.45).set_delay(0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(ghost, "rotation_degrees", 9.0, 0.45).set_delay(0.08)
		t.tween_property(ghost, "position:y", ghost.position.y + 26, 0.45).set_delay(0.08)
	t.chain().tween_callback(ghost.queue_free)

static func _show_cast(layer, card, side, at, center, start = Rect2()):
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(card)
	if center == Vector2.ZERO:
		center = layer.get_viewport_rect().size / 2
	var home = center - card.size / 2
	card.position = home + Vector2(0, -60 if side == 1 else 60)
	card.pivot_offset = card.size / 2
	card.scale = Vector2(0.75, 0.75)
	if start.size.x > 0:
		# a spell you have just played rises from where it left your hand
		card.global_position = start.get_center() - card.size / 2
		card.scale = Vector2.ONE * (start.size.x / card.size.x)
	card.modulate.a = 0.0
	var t = _tween(card)
	t.tween_interval(at)
	t.set_parallel(true)
	t.tween_property(card, "position", home, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(at)
	t.tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(at)
	t.tween_property(card, "modulate:a", 1.0, 0.16).set_delay(at)
	t.chain().tween_interval(0.5)
	t.chain().tween_property(card, "modulate:a", 0.0, 0.25)
	t.chain().tween_callback(card.queue_free)

static func _burst(layer, at_pos, color, delay, size_mul = 1.0):
	if not flashes:
		return
	var b = Burst.new()
	b.color = color
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.size = Vector2(120, 120) * size_mul
	b.global_position = at_pos - b.size / 2
	b.modulate.a = 0.0
	layer.add_child(b)
	var t = _tween(b)
	t.tween_interval(delay)
	t.tween_property(b, "modulate:a", 1.0, 0.04)
	t.set_parallel(true)
	t.tween_property(b, "grow", 1.0, 0.35).set_delay(0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "modulate:a", 0.0, 0.35).set_delay(0.04)
	t.chain().tween_callback(b.queue_free)

# An expanding ring with a soft glow, for hits.
class Burst extends Control:
	var color = Color.WHITE
	var grow = 0.0:
		set(v):
			grow = v
			queue_redraw()

	func _draw():
		var c = size / 2
		var r = size.x * (0.18 + 0.3 * grow)
		draw_circle(c, r * 0.8, Color(color, 0.25 * (1.0 - grow)))
		draw_arc(c, r, 0, TAU, 40, Color(color, 0.9), 3.0 + 3.0 * (1.0 - grow), true)
		for i in range(8):
			var a = TAU * i / 8.0 + 0.3
			var d = Vector2(cos(a), sin(a))
			draw_line(c + d * r * 0.9, c + d * r * (1.15 + 0.25 * grow), Color(color.lightened(0.3), 0.9), 2.0, true)

# ---------- the meatier moments: play arcs, impacts, level-ups, round banners ----------

# A card arriving in your hand slides out of your deck pile, turns and settles into its place in the fan.
static func _draw_in(w, from_rect, at, fly):
	var home = w.lift_home if "lift_home" in w and w.lift_home != null else w.position
	var rot = w.lift_rot if "lift_rot" in w else w.rotation_degrees
	var t = _tween(w)
	t.tween_interval(at)
	if not fly or from_rect.size.x <= 0:
		t.tween_callback(func(): w.modulate.a = 1.0)
		w.modulate.a = 0.0
		t.tween_property(w, "modulate:a", 1.0, 0.2)
		return
	# property tweens read their start when their step begins, so the start values are given with from()
	var start = w.position + (from_rect.get_center() - w.size / 2 - w.global_position)
	w.pivot_offset = w.size / 2
	t.tween_callback(func():
		w.z_index = 8
		w.modulate.a = 1.0)
	t.set_parallel(true)
	t.tween_property(w, "position", home, 0.34).from(start).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(w, "scale", Vector2.ONE, 0.34).from(Vector2(0.35, 0.35)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(w, "rotation_degrees", rot, 0.34).from(-25.0)
	t.chain().tween_callback(func(): w.z_index = 0)

# A card played from your hand arcs from where it left the hand to its slot on the board, then lands with a thud.
static func _arrive_from(layer, w, from_rect, at):
	var home = w.position
	var start = home + (from_rect.position - w.global_position)
	var lift = Vector2(0, -min(140.0, 40.0 + abs(start.y - home.y) * 0.35))
	var ctrl = (start + home) / 2.0 + lift
	var s0 = clamp(from_rect.size.x / max(1.0, w.size.x), 0.6, 1.6)
	w.pivot_offset = w.size / 2
	w.position = start
	w.scale = Vector2(s0, s0)
	w.modulate.a = 1.0
	w.z_index = 6
	var t = _tween(w)
	t.tween_interval(at)
	t.tween_method(func(k):
		var a = start.lerp(ctrl, k)
		var b = ctrl.lerp(home, k)
		w.position = a.lerp(b, k)
		w.scale = Vector2.ONE * lerp(s0, 1.12, k), 0.0, 1.0, 0.26).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_callback(func():
		w.z_index = 0
		if is_instance_valid(layer):
			_burst(layer, w.get_global_rect().get_center() + Vector2(0, w.size.y * 0.35), Color(0.75, 0.82, 1.0), 0.0, 1.1)
			_quake(layer.get_parent(), 3.0, 0.0))
	t.tween_property(w, "scale", Vector2(1.04, 0.96), 0.06)
	t.tween_property(w, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# Shakes the whole battle screen. A new shake replaces one still running, and the screen always ends where it started.
static func _quake(target, strength, at):
	if not shake or not is_instance_valid(target):
		return
	var t0 = _tween(target)
	t0.tween_interval(at)
	t0.tween_callback(func():
		if not is_instance_valid(target):
			return
		var old = target.get_meta("quake_tween") if target.has_meta("quake_tween") else null
		if old != null and old.is_valid():
			old.kill()
		var home = target.get_meta("quake_home") if target.has_meta("quake_home") else target.position
		target.set_meta("quake_home", home)
		target.position = home
		var t = _tween(target)
		target.set_meta("quake_tween", t)
		var k = strength
		for i in range(6):
			var dir = Vector2(1, 0).rotated(i * 2.4 + 0.5)
			t.tween_property(target, "position", home + dir * k, 0.035)
			k *= 0.62
		t.tween_property(target, "position", home, 0.05)
		t.tween_callback(func(): target.remove_meta("quake_home")))

# Hit-stop: time nearly freezes for a moment as a big hit lands. Overlapping stops share one restore.
static var _stops = 0
static var _base_scale = 1.0

static func _hit_stop(node, at, scale = HIT_STOP_SCALE, seconds = HIT_STOP):
	if not node.is_inside_tree():
		return
	var tree = node.get_tree()
	var t = _tween(node)
	t.tween_interval(at)
	t.tween_callback(func():
		if _stops == 0:
			_base_scale = Engine.time_scale
		_stops += 1
		Engine.time_scale = _base_scale * scale
		tree.create_timer(seconds, true, false, true).timeout.connect(func():
			_stops = max(0, _stops - 1)
			if _stops == 0:
				Engine.time_scale = _base_scale))

# "ROUND 5" across the middle of the table, with whose attack it is.
static func _round_banner(layer, round_num, side, at, slide, center):
	var b = Banner.new()
	b.title = "ROUND %d" % round_num
	b.subtitle = "YOUR ATTACK" if side == 0 else ("ENEMY ATTACK" if side == 1 else "")
	b.accent = Color("#e2b85a") if side == 0 else (Color("#9ff0c8") if side == 1 else Color("#8f97b8"))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp = layer.get_viewport_rect().size
	if center == Vector2.ZERO:
		center = vp / 2
	b.size = Vector2(620, 96)
	b.global_position = center - b.size / 2
	b.modulate.a = 0.0
	layer.add_child(b)
	var home = b.position
	if slide:
		b.position = home + Vector2(-60, 0)
	var t = _tween(b)
	t.tween_interval(at)
	t.set_parallel(true)
	t.tween_property(b, "modulate:a", 1.0, 0.18)
	t.tween_property(b, "position", home, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(b, "sweep", 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.chain().tween_interval(ROUND_BANNER - 0.6)
	t.chain().tween_property(b, "modulate:a", 0.0, 0.3)
	t.chain().tween_callback(b.queue_free)

class Banner extends Control:
	const UITheme = preload("res://src/ui/ui_theme.gd")
	var title = ""
	var subtitle = ""
	var accent = Color.WHITE
	var sweep = 0.0:
		set(v):
			sweep = v
			queue_redraw()

	func _draw():
		var w = size.x
		var h = size.y
		var mid = w / 2
		# a dark band that fades out at both ends, with gold rules that sweep outwards
		var steps = 24
		for i in range(steps):
			var x0 = w * i / steps
			var d = abs((x0 + w / steps / 2) - mid) / mid
			draw_rect(Rect2(x0, 8, w / steps + 1, h - 16), Color(0.01, 0.02, 0.08, 0.94 * (1.0 - d * d * d)))
		var half = mid * sweep
		draw_line(Vector2(mid - half, 8), Vector2(mid + half, 8), Color(accent, 0.9), 2.0, true)
		draw_line(Vector2(mid - half, h - 8), Vector2(mid + half, h - 8), Color(accent, 0.9), 2.0, true)
		var font = UITheme.display(800, 6)
		if font == null:
			font = get_theme_default_font()
		var fs = 40
		var tw = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var y = h / 2 + (2 if subtitle == "" else -4) + font.get_ascent(fs) * 0.35
		draw_string_outline(font, Vector2(mid - tw / 2, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(mid - tw / 2, y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#f3ead2"))
		if subtitle != "":
			var sf = UITheme.display(700, 4)
			if sf == null:
				sf = font
			var sw = sf.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(sf, Vector2(mid - sw / 2, h - 16), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, accent)
