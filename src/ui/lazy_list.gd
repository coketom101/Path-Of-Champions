extends RefCounted
# Lazy list slots: a long list or grid of cards inside a ScrollContainer only builds what is on screen.
#
# LazyList.slot(parent, size, build) adds a plain placeholder Control of `size` to `parent` (a flow, grid or box)
# and calls build.call(slot) later, once the slot scrolls within reach of the visible area (one screen above and
# below). Slots far away (FREE_SCREENS) give their contents back, so a list of 1500 cards keeps a few dozen alive.
# Slots keep their place and size, so the list scrolls and lays out as if every card were there.
#
# The first EAGER slots of a list build at once (the first screen shows straight away, and code that looks at the
# first entries right after building a screen still finds them). A slot outside any ScrollContainer builds at once
# too. Outside the scene tree (the test runner: no frames, nothing scrolls) there are no slots at all: slot() calls
# build with the list itself and returns null. build_all(root) builds every slot under `root` (drive tools).
#
# The slot's contents must be built from data captured by the build Callable: a slot can be built, freed and
# built again as the player scrolls back and forth.

const EAGER = 24          # slots per list built straight away
const AHEAD_SCREENS = 1.0  # build slots within this many screens above and below the visible area
const FREE_SCREENS = 4.0   # free a built slot once it is this many screens away
const PER_FRAME = 12       # slots built per check beyond the ones on screen (the rest follow on the next frames)
const MAX_PER_FRAME = 48   # at most this many per check, even on screen

# Slots built so far (tests).
static func built_total() -> int:
	return LazyListCounter.n

static func plan(view: Rect2, rects: Array) -> Array:
	return LazyPlan.plan(view, rects)

# A placeholder for one entry. `build` receives the slot and adds the entry's nodes to it; the slot stretches
# them over itself. `wide` lets the slot fill the row's width (list rows, grid cells that expand).
static func slot(parent: Node, size: Vector2, build: Callable, wide = false) -> Variant:
	if not parent.is_inside_tree():
		# No frames, no scrolling (the test runner): the entry goes straight into the list, with no slot around it.
		LazyListCounter.bump()
		build.call(parent)
		return null
	var s = Slot.new()
	s.custom_minimum_size = size
	s.size = size
	s.build = build
	s.mouse_filter = Control.MOUSE_FILTER_PASS
	if wide:
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Count the eager ones per scrolling list (a list can hold several grids, one per group).
	var owner = parent
	while owner != null and not (owner is ScrollContainer):
		owner = owner.get_parent()
	if owner == null:
		owner = parent
	# A list (re)built in this frame: [frame, slots so far]. A refill in a later frame starts again.
	var frame = Engine.get_process_frames()
	var seen = owner.get_meta("lazy_eager", [frame, 0])
	var before = int(seen[1]) if int(seen[0]) == frame else 0
	owner.set_meta("lazy_eager", [frame, before + 1])
	parent.add_child(s)
	if before < EAGER:
		s.make()
	return s

# Builds every slot under `root` now.
static func build_all(root: Node):
	if root is Slot:
		root.make()
	for k in root.get_children():
		build_all(k)

# The slots under `root` that have their contents (tests).
static func built_slots(root: Node) -> Array:
	var out = []
	if root is Slot and root.built:
		out.append(root)
	for k in root.get_children():
		out.append_array(built_slots(k))
	return out

class Slot extends Container:
	var build: Callable
	var built = false
	var _watcher = null

	func make():
		if built or not build.is_valid():
			return
		built = true
		LazyListCounter.bump()
		build.call(self)

	func unmake():
		if not built:
			return
		built = false
		# Keep the height it had, so the list does not jump when it builds again.
		custom_minimum_size = Vector2(custom_minimum_size.x, max(custom_minimum_size.y, size.y))
		for k in get_children():
			remove_child(k)
			k.queue_free()

	# A built slot is as big as its contents need (at least its own size): an estimate grows to fit.
	func _get_minimum_size() -> Vector2:
		var m = Vector2.ZERO
		for k in get_children():
			if k is Control and k.visible:
				m = m.max(k.get_combined_minimum_size())
		return m

	func _notification(what):
		if what == NOTIFICATION_SORT_CHILDREN:
			for k in get_children():
				if k is Control:
					fit_child_in_rect(k, Rect2(Vector2.ZERO, size))
		elif what == NOTIFICATION_ENTER_TREE:
			var sc = get_parent()
			while sc != null and not (sc is ScrollContainer):
				sc = sc.get_parent()
			if sc == null:
				make()
				return
			_watcher = Watcher.of(sc)
			_watcher.slots.append(self)
			if not item_rect_changed.is_connected(_moved):
				item_rect_changed.connect(_moved)
			_watcher.poke()
		elif what == NOTIFICATION_EXIT_TREE:
			if _watcher != null:
				_watcher.slots.erase(self)
				_watcher = null

	func _moved():
		if _watcher != null:
			_watcher.poke()

# Which slots to build and which to free, from the visible area and each slot's [rect, built] (pure, tested).
# Returns [to build (on-screen ones first), to free, on screen].
class LazyPlan:
	static func plan(view: Rect2, rects: Array) -> Array:
		var near = view.grow_individual(view.size.x * AHEAD_SCREENS, view.size.y * AHEAD_SCREENS, view.size.x * AHEAD_SCREENS, view.size.y * AHEAD_SCREENS)
		var far = view.grow_individual(view.size.x * FREE_SCREENS, view.size.y * FREE_SCREENS, view.size.x * FREE_SCREENS, view.size.y * FREE_SCREENS)
		var visible = []
		var ahead = []
		var gone = []
		for i in range(rects.size()):
			var r = rects[i][0]
			if rects[i][1]:
				if not far.intersects(r):
					gone.append(i)
			elif view.intersects(r):
				visible.append(i)
			elif near.intersects(r):
				ahead.append(i)
		return [visible + ahead, gone, visible]

# Kept as a separate static holder so Slot (an inner class) can count builds.
class LazyListCounter:
	static var n = 0
	static func bump():
		n += 1

# One per ScrollContainer: checks its slots after a scroll, a resize or a layout change (once per frame).
class Watcher extends RefCounted:
	var scroll: ScrollContainer
	var slots = []
	var queued = false

	static func of(sc: ScrollContainer) -> Watcher:
		if sc.has_meta("lazy_watcher"):
			return sc.get_meta("lazy_watcher")
		var w = Watcher.new()
		w.scroll = sc
		sc.set_meta("lazy_watcher", w)
		sc.get_v_scroll_bar().value_changed.connect(func(_v): w.poke())
		sc.get_h_scroll_bar().value_changed.connect(func(_v): w.poke())
		sc.resized.connect(w.poke)
		return w

	func poke():
		if queued or not is_instance_valid(scroll) or not scroll.is_inside_tree():
			return
		queued = true
		# On the next frame: by then the containers have laid the slots out (a deferred call can run before
		# that, while every slot still sits at the top and looks visible).
		scroll.get_tree().process_frame.connect(check, CONNECT_ONE_SHOT)

	func check():
		queued = false
		if not is_instance_valid(scroll) or not scroll.is_inside_tree() or not scroll.is_visible_in_tree():
			return
		var view = scroll.get_global_rect()
		if view.size.y <= 0:
			return
		var live = []
		var rects = []
		for sl in slots:
			if is_instance_valid(sl) and sl.is_visible_in_tree():
				live.append(sl)
				rects.append([sl.get_global_rect(), sl.built])
		var p = LazyPlan.plan(view, rects)
		for i in p[1]:
			live[i].unmake()
		var todo = p[0]
		var n = 0
		for i in todo:
			if n >= MAX_PER_FRAME or (n >= PER_FRAME and i not in p[2]):
				break
			live[i].make()
			n += 1
		if todo.size() > n:
			# The rest on the next frame.
			poke()
