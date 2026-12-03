extends RefCounted
# Own LCG so a seed gives the same game on every Godot version.
var state = 1

func _init(seed_value = 1):
	state = int(seed_value) & 0x7fffffff

func next_int(n):
	state = (state * 1103515245 + 12345) & 0x7fffffff
	return (state >> 8) % n

func shuffle(arr):
	for i in range(arr.size() - 1, 0, -1):
		var j = next_int(i + 1)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
