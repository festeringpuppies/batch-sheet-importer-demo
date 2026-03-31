@tool
extends Node

# BUG: When run in batch mode, data in tres files can get mangled on repeat runs.
# This bug can be avoided by changing the output tres file name with each run.
# This bug can also be avoided by running bsi_gui.tcsn directly instead of as an addon.
#
# The bug seems to occur on repeat runs when the tres file from the first run
# was previewed in the editor and then deleted before BSI was run again with the 
# same output tres file name.  It (maybe) showed up around 4.3 or 4.4.

const SHOW_DEBUG: bool = false

const HIGHLIGHT_COLOR: Color = Color.RED
const PROCESSED_ICON: Resource = preload("res://addons/batch_sheet/checkmark.svg")
const REMOVE_SHEET: bool = true # take "sheet" out of the animation name if it's in the file name

var num_columns: int = -999
var frames_per_animation: int = 5
var unique_dict: Dictionary = { }
var extension_dict: Dictionary = { }
var frame_width: float = -999.0
var frame_height: float = -999.0
var frames_per_second: int = 5
var the_path: String
var loop_animation: bool
var start_frame_number: int


func _ready() -> void:
	_on_check_select_toggled(true)


func reset_items() -> void:
	%ItemList.clear()
	unique_dict = { }
	extension_dict = { }
	num_columns = -999
	frame_width = -999.0
	frame_height = -999.0


# the input "anim" is there for the batch mode, so it can
# look for specific files.
func process_directory(dir: String, anim: String = "") -> Array[String]:
	the_path = dir
	
	var directory_contents: Array[String] = dir_contents(dir)
	var names: Array[String] = []

	for x in directory_contents:
		var tmp: Array = x.rsplit(".")
		names.push_back(tmp[0])
		extension_dict[tmp[0]] = tmp[1]

	var stripped: Array[String] = []

	var regex := RegEx.new()

	# guessed at this based on
	# https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Regular_expressions/Cheatsheet
	regex.compile("\\w(?<=" + anim + "_sheet)(?<digit>[0-9])")

	for x in names:
		for result in regex.search_all(x):
			stripped.push_back(x.substr(0, result.get_start("digit")))

	for x in names:
		if x.ends_with(anim + "_sheet"):
			stripped.push_back(x)

	return stripped


# NOTE:  This came from the documentation
func dir_contents(path) -> Array[String]:
	var stuff: Array[String] = []
	var dir := DirAccess.open(path)
	if dir:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while file_name != "":
			if dir.current_is_dir():
				pass
			else:
				if is_image_file(file_name):
					stuff.push_back(file_name)

			file_name = dir.get_next()
	else:
		push_warning("An error occurred when trying to access the path.")

	return stuff


# TODO:  Find a built-in way to check for supported image formats (or expand this list)
func is_image_file(file_name: String) -> bool:
	return file_name.ends_with("png") or file_name.ends_with("jpg") or file_name.ends_with("bmp")


func pop_up_save_window() -> void:
	var file_dialog := FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	file_dialog.access = FileDialog.ACCESS_RESOURCES
	file_dialog.add_filter("*.tres")
	file_dialog.connect("file_selected", _on_save_dialog_file_selected)
	add_child(file_dialog)
	file_dialog.popup_centered_ratio(0.5)


func process_files(selected_animations: Array[String], output_file: String, reset_file: bool) -> void:
	var sprite_frames: SpriteFrames

	if reset_file or !FileAccess.file_exists(output_file):
		sprite_frames = SpriteFrames.new()
	else:
		sprite_frames = ResourceLoader.load(output_file)

	for x in selected_animations:
		do_stuff_gui(sprite_frames, x)

	ResourceSaver.save(sprite_frames, output_file)


func do_stuff_gui(sprite_frames: SpriteFrames, anim: String) -> void:
	if !unique_dict.has(anim):
		return

	var nfiles: int = unique_dict[anim]
	var current_indx: int = 0

	if SHOW_DEBUG:
		print(nfiles)
		print(unique_dict)
		print(extension_dict)

	for indx in nfiles:
		var tmpstr: String = anim + str(indx + 1)
		if !extension_dict.has(tmpstr): # only works for batch mode (maybe)
			tmpstr = anim

		var filename: String = the_path + "/" + tmpstr + "." + extension_dict[tmpstr]
		
		# band-aid for single files
		if !FileAccess.file_exists(filename):
			push_warning("file ", filename, "does not exist.  trying without the number.")
			filename = the_path + "/" + anim + "." + extension_dict[anim]

		if FileAccess.file_exists(filename):
			current_indx = read_file_gui(anim, filename, sprite_frames, current_indx)
		else:
			push_warning("the file ", filename, "was not found")


func read_file_gui(
		anim_prefix: String,
		fname: String,
		sprite_frames: SpriteFrames,
		initial_anim_num: int,
) -> int:
	var row: int = 0
	var col: int = 0
	var current_anim: String
	var full_spritesheet: Texture = load(fname)

	var image_size: Vector2 = full_spritesheet.get_size()

	var num_rows: int

	if frame_width < -900.0 or frame_height < -900.0:
		frame_width = image_size.x / num_columns
		num_rows = int(image_size.y / frame_width)
		frame_height = image_size.y / num_rows
	else:
		num_columns = int(image_size.x / frame_width)
		num_rows = int(image_size.y / frame_height)

	var sprite_size: Vector2 = Vector2(frame_width, frame_height)

	# TODO:  Do this in a nicer way?
	var nanim: int = floori(num_columns * num_rows / float(frames_per_animation))

	var total_anim_num: int = 0

	if SHOW_DEBUG:
		print(anim_prefix)
		print(num_rows, " x ", num_columns)
		print(frame_height, " x ", frame_width)
		print(nanim)
		print("frames per animation: ", frames_per_animation)

	for anim in nanim:
		if nanim > 1:
			# HACK:  Try to accommodate spritesheets that don't start on animation/direction 0
			# (NOTE:  This assumes 8-direction animation.)
			total_anim_num = wrapi(anim + initial_anim_num + start_frame_number, 0, 8)
			current_anim = anim_prefix + "_" + str(total_anim_num)
		else:
			current_anim = anim_prefix

		if REMOVE_SHEET:
			current_anim = current_anim.replacen("_sheet", "")

		if sprite_frames.has_animation(current_anim):
			sprite_frames.clear(current_anim)
		else:
			sprite_frames.add_animation(current_anim)

		sprite_frames.set_animation_loop(current_anim, loop_animation)
		sprite_frames.set_animation_speed(current_anim, float(frames_per_second))

		for kframe in frames_per_animation:
			var frame_tex: AtlasTexture = AtlasTexture.new()
			frame_tex.atlas = full_spritesheet
			frame_tex.region = Rect2(Vector2(col, row) * sprite_size, sprite_size)
			sprite_frames.add_frame(current_anim, frame_tex)
			col += 1
			if col == num_columns:
				col = 0
				row += 1

	return nanim + initial_anim_num


func do_stuff_batch(
		local_sprite_frames: SpriteFrames,
		local_anim: String,
		local_path: String,
		local_num_columns: int,
		local_frames_per_animation: int,
		local_frames_per_second: int,
		local_start_frame_number: int,
		local_loop_animation: bool,
		local_unique_dict: Dictionary,
		local_extension_dict: Dictionary,
) -> void:
	if not local_unique_dict.has(local_anim):
		return

	var nfiles: int = local_unique_dict[local_anim]
	var current_indx: int = 0

	if SHOW_DEBUG:
		print("anim: ", local_anim)
		print("local: ", local_unique_dict)
		print(unique_dict)
		print(extension_dict)
		print(nfiles)

	for indx in nfiles:
		var tmpstr: String = local_anim + str(indx + 1)
		if not extension_dict.has(tmpstr):
			tmpstr = local_anim

		# TODO: Look for a joinpath command?
		var tmp_ext: String = (local_extension_dict[tmpstr] if local_extension_dict.has(tmpstr) else "png")
		var filename: String = local_path + "/" + tmpstr + "." + tmp_ext
		if not FileAccess.file_exists(filename):
			tmp_ext = (local_extension_dict[local_anim] if local_extension_dict.has(local_anim) else "png")
			filename = local_path + "/" + local_anim + "." + tmp_ext

		if FileAccess.file_exists(filename):
			current_indx = read_file_batch(
				local_anim,
				filename,
				local_sprite_frames,
				current_indx,
				local_num_columns,
				local_frames_per_animation,
				local_frames_per_second,
				local_start_frame_number,
				local_loop_animation,
			)
		else:
			push_warning("the file ", filename, " was not found")

	if SHOW_DEBUG:
		print("done anim: ", local_anim)
		print("done local: ", local_unique_dict)


func read_file_batch(
		anim_prefix: String,
		fname: String,
		sprite_frames: SpriteFrames,
		initial_anim_num: int,
		local_num_columns: int,
		local_frames_per_animation: int,
		local_frames_per_second: int,
		local_start_frame_number: int,
		local_loop_animation: bool,
) -> int:

	var row: int = 0
	var col: int = 0
	var current_anim: String

	var full_spritesheet: Texture2D = load(fname)
	var image_size: Vector2 = full_spritesheet.get_size()

	var local_frame_width: float = image_size.x / local_num_columns
	var num_rows: int = int(image_size.y / local_frame_width)
	var local_frame_height: float = image_size.y / num_rows

	var sprite_size: Vector2 = Vector2(local_frame_width, local_frame_height)
	var nanim: int = floori(local_num_columns * num_rows / float(local_frames_per_animation))
	var total_anim_num: int = 0

	for anim in nanim:
		if nanim > 1:
			total_anim_num = wrapi(anim + initial_anim_num + local_start_frame_number, 0, 8)
			current_anim = anim_prefix + "_" + str(total_anim_num)
		else:
			current_anim = anim_prefix

		if REMOVE_SHEET:
			current_anim = current_anim.replacen("_sheet", "")

		if sprite_frames.has_animation(current_anim):
			sprite_frames.clear(current_anim)
		else:
			sprite_frames.add_animation(current_anim)

		sprite_frames.set_animation_loop(current_anim, local_loop_animation)
		sprite_frames.set_animation_speed(current_anim, float(local_frames_per_second))

		for kframe in local_frames_per_animation:
			var frame_tex: AtlasTexture = AtlasTexture.new()
			frame_tex.atlas = full_spritesheet
			frame_tex.region = Rect2(Vector2(col, row) * sprite_size, sprite_size)
			sprite_frames.add_frame(current_anim, frame_tex)
			col += 1
			if col == local_num_columns:
				col = 0
				row += 1

			frame_tex = null

	return nanim + initial_anim_num


# this version can read multiple cases.
# each case starts with a header with "#" in it.
func load_csv_as_array(filepath: String) -> Array:
	if not FileAccess.file_exists(filepath):
		return Array()

	var file := FileAccess.open(filepath, FileAccess.READ)

	var tmp: Array
	var stuff: Array

	var ncases: int = 0
	var headers: Array
	var folders: Array
	var outfiles: Array

	while !file.eof_reached():
		var line := file.get_csv_line()
		if line.size() <= 1:
			continue

		if line[0].begins_with("#"):
			ncases += 1
			if ncases > 1:
				stuff.push_back(tmp.duplicate())

			tmp.clear()
			headers.push_back(line)
			folders.push_back(file.get_csv_line())
			outfiles.push_back(file.get_csv_line())
		else:
			tmp.push_back(line)

	stuff.push_back(tmp.duplicate())

	file.close()

	return [headers, folders, outfiles, stuff]


func _on_batch_file_button(thang: int) -> void:
	var file_dialog := FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = thang
	file_dialog.add_filter("*.csv")
	file_dialog.connect("file_selected", _on_batch_dialog_file_selected)
	add_child(file_dialog)
	file_dialog.popup_centered_ratio(0.5)


func _on_batch_button_res_pressed() -> void:
	_on_batch_file_button(FileDialog.ACCESS_RESOURCES)


func _on_batch_button_pressed() -> void:
	_on_batch_file_button(FileDialog.ACCESS_FILESYSTEM)


func _on_batch_dialog_file_selected(path: String) -> void:
	%BatchNameEdit.text = path


func _on_check_select_toggled(toggled_on: bool) -> void:
	%VBoxItemList.visible = !toggled_on
	%VBoxMiddle.visible = !toggled_on
	%VBoxRegular.visible = !toggled_on
	%BatchPanel.visible = toggled_on


func _on_file_dialog_dir_selected(dir: String) -> void:
	reset_items()

	the_path = dir

	var stripped: Array[String] = process_directory(dir)
	var unique: Array[String] = []

	for x in stripped:
		if !unique.has(x):
			unique.push_back(x)
			unique_dict[x] = 0

	for x in unique:
		unique_dict[x] = stripped.count(x)

	var stringthang: String = ""
	for x in unique:
		stringthang = stringthang + x + " : " + str(unique_dict[x]) + "\n"
		%ItemList.add_item(x)

	%animation_list.text = stringthang

	# BUG: this isn't doing anything, it seems + it isn't giving me an error that the property doesn't exist
	%edit_framesper.add_theme_color_override("font_color", HIGHLIGHT_COLOR)

	for x in range(%ItemList.item_count):
		%ItemList.select(x, false)


func _on_file_dialog_canceled() -> void:
	get_tree().quit()


# this indicates there could be some extra stuff required:
# https://stackoverflow.com/questions/72793663/editorfiledialog-or-filedialog-popup-from-editorscript
func _on_button_pressed() -> void:
	pop_up_save_window()


func _on_save_dialog_file_selected(path: String) -> void:
	%FileNameEdit.text = path


func _on_btn_select_pressed() -> void:
	for i in range(%ItemList.item_count):
		%ItemList.select(i, false)


func _on_btn_deselect_pressed() -> void:
	%ItemList.deselect_all()


func _on_process_button_pressed() -> void:
	var items: Array = %ItemList.get_selected_items()
	var stuff_to_process: Array[String] = []
	var output_file: String

	start_frame_number = %start_anim_num.value

	for x in items:
		stuff_to_process.push_back(%ItemList.get_item_text(x))

	if %CheckButton.button_pressed:
		# we're going off the number of columns
		var ncols_text: String = %edit_columns.text
		if ncols_text.is_empty():
			%edit_columns.add_theme_color_override("font_placeholder_color", HIGHLIGHT_COLOR)
			return

		num_columns = ncols_text.to_int()
	else:
		# get the sprite size
		var width_text: String = %edit_width.text
		var height_text: String = %edit_height.text

		if width_text.is_empty():
			%edit_width.add_theme_color_override("font_placeholder_color", HIGHLIGHT_COLOR)

		if height_text.is_empty():
			%edit_height.add_theme_color_override("font_placeholder_color", HIGHLIGHT_COLOR)

		if height_text.is_empty() or width_text.is_empty():
			return

		frame_width = width_text.to_int()
		frame_height = height_text.to_int()

	# TODO:  Go back to regular lineedit or mod this so the color changes from HIGHLIGHT_COLOR when a value's entered?
	frames_per_animation = %edit_framesper.value

	# get the output file name
	output_file = %FileNameEdit.text

	if output_file.is_empty():
		pop_up_save_window()

	# get whether or not to start the file over
	var reset_file: bool = %check_reset_file.button_pressed

	loop_animation = %check_loop.button_pressed

	frames_per_second = %edit_fps.value

	process_files(stuff_to_process, output_file, reset_file)

	# just be lazy and do this here & assume everything worked.
	for x in items:
		%ItemList.set_item_icon(x, PROCESSED_ICON)


func _on_check_button_toggled(toggled_on: bool) -> void:
	if toggled_on:
		%edit_columns.editable = true
		%edit_width.editable = false
		%edit_height.editable = false
	else:
		%edit_columns.editable = false
		%edit_width.editable = true
		%edit_height.editable = true


func _on_load_button_pressed() -> void:
	# BUG:  The window has a weird line in it.  It goes away if you go into a folder and come back out.

	var file_dialog := FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	file_dialog.access = FileDialog.ACCESS_RESOURCES
	file_dialog.connect("dir_selected", _on_file_dialog_dir_selected)
	add_child(file_dialog)
	file_dialog.popup_centered_ratio(0.5)


func _on_batch_mode_pressed() -> void:

	var filename: String = %BatchNameEdit.text
	if filename == "thang.csv" or filename.is_empty():
		filename = "res://test_frames_info.csv"

	var csv_info: Array = load_csv_as_array(filename)
	var ncases: int = csv_info[0].size()
	
	if SHOW_DEBUG:
		print("ncases = ", ncases)
		print("csv_info = ", csv_info)

	for indx in ncases:
		# Use local variables instead of global state
		var local_path: String = csv_info[1][indx][0].strip_edges()
		var output_file: String = csv_info[2][indx][0].strip_edges()
		var animations: Array = csv_info[3][indx]
		var sprite_frames := SpriteFrames.new()
		var local_unique_dict: Dictionary = { }
		var local_extension_dict: Dictionary = { }

		for x in animations:
			# Do NOT call reset_items() here, as it resets global state
			var anim: String = x[0].strip_edges()
			var local_num_columns: int = x[1].to_int()
			var local_frames_per_animation: int = x[2].to_int()
			var local_frames_per_second: int = x[3].to_int()
			var local_start_frame_number: int = x[4].to_int()
			var tmpthing: String = x[5].strip_edges().to_lower()
			var local_loop_animation: bool = tmpthing in ["true", "1"]

			# Use local dicts for this animation
			var nfiles: int = process_directory(local_path, anim).size()
			local_unique_dict[anim + "_sheet"] = nfiles

			if SHOW_DEBUG:
				print(anim)
				print(sprite_frames)
				print(local_path)
				print(local_num_columns)
				print(local_frames_per_second)
				print(local_start_frame_number)
				print(local_loop_animation)
				print(local_unique_dict)
				print(local_extension_dict)

			# Pass all local state to do_new_stuff (you'll need to refactor do_new_stuff to accept these as arguments)
			do_stuff_batch(sprite_frames, 
				anim + "_sheet", 
				local_path, 
				local_num_columns, 
				local_frames_per_animation, 
				local_frames_per_second, 
				local_start_frame_number, 
				local_loop_animation, 
				local_unique_dict, 
				local_extension_dict)

		ResourceSaver.save(sprite_frames, output_file)

		# this doesn't fix the bug, but might not be a bad practice
		sprite_frames = null

