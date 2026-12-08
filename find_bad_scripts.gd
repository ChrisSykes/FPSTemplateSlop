@tool
extends EditorScript

func _run() -> void:
	print("--- scanning scenes ---")
	_scan("res://")
	print("--- scan done ---")

func _scan(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for d in dir.get_directories():
		if not d.begins_with("."):
			_scan(path.path_join(d))
	for f in dir.get_files():
		if f.ends_with(".tscn"):
			_check(path.path_join(f))

func _check(file: String) -> void:
	var text := FileAccess.get_file_as_string(file)

	# id -> script path
	var scripts := {}
	var re_ext := RegEx.create_from_string('\\[ext_resource type="Script"[^\\]]*path="([^"]+)"[^\\]]*id="([^"]+)"')
	for m in re_ext.search_all(text):
		scripts[m.get_string(2)] = m.get_string(1)

	var re_node := RegEx.create_from_string('^\\[node name="([^"]+)"(?: type="([^"]+)")?')
	var re_script := RegEx.create_from_string('^script = ExtResource\\("([^"]+)"\\)')

	var node_name := ""
	var node_type := ""
	for line in text.split("\n"):
		var n := re_node.search(line)
		if n:
			node_name = n.get_string(1)
			node_type = n.get_string(2)
			continue
		var s := re_script.search(line)
		if s and node_type != "":
			var script_path: String = scripts.get(s.get_string(1), "")
			var script := load(script_path) as Script
			if script:
				var base := script.get_instance_base_type()
				if not ClassDB.is_parent_class(node_type, base):
					print("BAD: ", file, "  node '", node_name, "' is ", node_type,
						" but script ", script_path, " needs ", base)
