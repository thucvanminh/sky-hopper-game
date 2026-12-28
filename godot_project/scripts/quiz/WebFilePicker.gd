class_name WebFilePicker
extends Node

## Cross-platform CSV/TSV file picker for Learn Mode.
## Uses browser <input type="file"> via JavaScriptBridge on HTML5 Web,
## and native FileDialog on Desktop.

signal file_loaded(filename: String, content: String)
signal file_failed(reason: String)

var _dialog: FileDialog
var _js_cb: Variant = null

func _ready() -> void:
	if not OS.has_feature("web"):
		_dialog = FileDialog.new()
		_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_dialog.title = "Import Gimkit CSV / TSV"
		_dialog.filters = PackedStringArray(["*.csv, *.tsv, *.txt ; Question Spreadsheets"])
		_dialog.size = Vector2i(760, 480)
		_dialog.file_selected.connect(_on_desktop_file_selected)
		add_child(_dialog)
	else:
		_js_cb = JavaScriptBridge.create_callback(_on_web_file_callback)
		var win: JavaScriptObject = JavaScriptBridge.get_interface("window")
		if win != null:
			win._skyHopperOnFile = _js_cb

func open_picker() -> void:
	if OS.has_feature("web"):
		var js := """
		(function() {
			var inp = document.getElementById('sky-hopper-csv-input');
			if (inp) inp.remove();
			inp = document.createElement('input');
			inp.id = 'sky-hopper-csv-input';
			inp.type = 'file';
			inp.accept = '.csv,.tsv,.txt,text/csv,text/tab-separated-values';
			inp.style.display = 'none';
			inp.onchange = function(ev) {
				var file = ev.target.files && ev.target.files[0];
				if (!file) { inp.remove(); return; }
				var reader = new FileReader();
				reader.onload = function(re) {
					if (window._skyHopperOnFile) {
						window._skyHopperOnFile('ok', file.name, String(re.target.result || ''));
					}
					inp.remove();
				};
				reader.onerror = function() {
					if (window._skyHopperOnFile) {
						window._skyHopperOnFile('err', file.name, 'Could not read file.');
					}
					inp.remove();
				};
				reader.readAsText(file, 'UTF-8');
			};
			document.body.appendChild(inp);
			inp.click();
		})();
		"""
		JavaScriptBridge.eval(js)
	elif _dialog != null:
		_dialog.popup_centered()

func _on_desktop_file_selected(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		file_failed.emit("Could not open file: %s" % path)
		return
	var text: String = f.get_as_text()
	f.close()
	file_loaded.emit(path.get_file(), text)

func _on_web_file_callback(args: Array) -> void:
	if args.size() < 3:
		file_failed.emit("Invalid file callback.")
		return
	var status: String = str(args[0])
	var fname: String = str(args[1])
	var payload: String = str(args[2])
	if status == "ok":
		file_loaded.emit(fname, payload)
	else:
		file_failed.emit(payload)
