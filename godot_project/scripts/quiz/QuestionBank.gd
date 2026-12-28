class_name QuestionBank
extends RefCounted

## Gimkit-compatible CSV/TSV parser and sanitizer for Learn Mode.
## Standard format: Question,Correct Answer,Incorrect Answer 1,Incorrect Answer 2,Incorrect Answer 3

const MIN_QUESTIONS: int = 1
const MAX_QUESTIONS: int = 100
const MAX_TEXT_LEN: int = 220
const MAX_ANSWER_LEN: int = 100

static func sanitize_question(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw as Dictionary
	var q: String = str(d.get("q", d.get("question", ""))).strip_edges().left(MAX_TEXT_LEN)
	var correct: String = str(d.get("correct", d.get("answer", ""))).strip_edges().left(MAX_ANSWER_LEN)
	if q == "" or correct == "":
		return {}
	var wrong_raw: Variant = d.get("wrong", [])
	var wrong: Array[String] = []
	if typeof(wrong_raw) == TYPE_ARRAY:
		for item in (wrong_raw as Array):
			var w: String = str(item).strip_edges().left(MAX_ANSWER_LEN)
			if w != "" and w != correct and not wrong.has(w):
				wrong.append(w)
				if wrong.size() >= 3:
					break
	if wrong.is_empty():
		return {}
	return {
		"q": q,
		"correct": correct,
		"wrong": wrong,
	}

static func sanitize_questions(raw_list: Variant, max_count: int = MAX_QUESTIONS) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(raw_list) != TYPE_ARRAY:
		return out
	for item in (raw_list as Array):
		var clean: Dictionary = sanitize_question(item)
		if not clean.is_empty():
			out.append(clean)
			if out.size() >= max_count:
				break
	return out

static func get_csv_template() -> String:
	return "\n".join([
		"Question,Correct Answer,Incorrect Answer 1,Incorrect Answer 2,Incorrect Answer 3",
		"What is the capital of France?,Paris,London,Berlin,Madrid",
		"What is 7 x 8?,56,54,48,64",
		"\"Hello, world!\" translates to Vietnamese as?,Xin chào thế giới!,Tạm biệt!,Cảm ơn!,Chúc ngủ ngon!",
	])

static func parse_gimkit_csv(raw_text: String) -> Dictionary:
	var text: String = raw_text
	if text.begins_with("\ufeff"):
		text = text.substr(1)
	text = text.replace("\r\n", "\n").replace("\r", "\n")

	var lines: PackedStringArray = text.split("\n", false)
	var questions: Array[Dictionary] = []
	var errors: Array[String] = []

	if lines.is_empty():
		errors.append("File is empty.")
		return { "questions": questions, "errors": errors }

	var delim: String = _detect_delimiter(lines[0])
	var start_idx: int = 0
	var first_cols: Array[String] = _parse_csv_line(lines[0], delim)
	if first_cols.size() >= 2:
		var h0: String = first_cols[0].strip_edges().to_lower()
		var h1: String = first_cols[1].strip_edges().to_lower()
		if h0.contains("question") or h1.contains("correct") or h0 == "câu hỏi":
			start_idx = 1

	for i in range(start_idx, lines.size()):
		var line: String = lines[i].strip_edges()
		if line == "":
			continue
		var cols: Array[String] = _parse_csv_line(lines[i], delim)
		if cols.size() < 3:
			errors.append("Line %d: need Question, Correct Answer, and at least 1 Incorrect Answer." % (i + 1))
			continue
		var q: String = cols[0].strip_edges().left(MAX_TEXT_LEN)
		var correct: String = cols[1].strip_edges().left(MAX_ANSWER_LEN)
		var wrong: Array[String] = []
		for j in range(2, cols.size()):
			var w: String = cols[j].strip_edges().left(MAX_ANSWER_LEN)
			if w != "" and w != correct and not wrong.has(w):
				wrong.append(w)
				if wrong.size() >= 3:
					break
		if q == "" or correct == "" or wrong.is_empty():
			errors.append("Line %d: missing Question, Correct Answer, or Incorrect Answer." % (i + 1))
			continue
		questions.append({
			"q": q,
			"correct": correct,
			"wrong": wrong,
		})
		if questions.size() >= MAX_QUESTIONS:
			if i + 1 < lines.size():
				errors.append("Reached max limit of %d questions; extra rows were ignored." % MAX_QUESTIONS)
			break

	return { "questions": questions, "errors": errors }

static func _detect_delimiter(header_line: String) -> String:
	var tabs: int = header_line.count("\t")
	var commas: int = header_line.count(",")
	return "\t" if tabs > commas else ","

static func _parse_csv_line(line: String, delim: String) -> Array[String]:
	var fields: Array[String] = []
	var cur: String = ""
	var in_quotes: bool = false
	var i: int = 0
	var n: int = line.length()
	while i < n:
		var ch: String = line[i]
		if in_quotes:
			if ch == "\"":
				if i + 1 < n and line[i + 1] == "\"":
					cur += "\""
					i += 1
				else:
					in_quotes = false
			else:
				cur += ch
		else:
			if ch == "\"":
				in_quotes = true
			elif ch == delim:
				fields.append(cur)
				cur = ""
			else:
				cur += ch
		i += 1
	fields.append(cur)
	return fields
