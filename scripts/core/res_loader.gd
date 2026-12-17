class_name ResLoader
extends RefCounted
## Loads every .tres in a folder (handles the ".remap" suffix of exported builds).


static func load_dir(path: String) -> Array[Resource]:
	var out: Array[Resource] = []
	var dir := DirAccess.open(path)
	if dir == null:
		push_error("ResLoader: cannot open %s" % path)
		return out
	for file in dir.get_files():
		var f := file.trim_suffix(".remap")
		if f.ends_with(".tres"):
			var res := load("%s/%s" % [path, f])
			if res != null:
				out.append(res)
	return out
