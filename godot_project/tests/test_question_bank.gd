extends SceneTree

## Headless verification for QuestionBank Gimkit CSV/TSV parser and sanitizer.
## Run: godot --headless --path godot_project --script res://tests/test_question_bank.gd

const QuestionBankScript := preload("res://scripts/quiz/QuestionBank.gd")

func _init() -> void:
	var failures: Array[String] = []

	# 1. Standard Gimkit CSV with UTF-8 BOM, Vietnamese text, and quoted commas
	var csv := "\ufeffQuestion,Correct Answer,Incorrect Answer 1,Incorrect Answer 2,Incorrect Answer 3\n"
	csv += "\"Hello, world!\" nghĩa là gì?,Xin chào thế giới!,Tạm biệt!,Cảm ơn!,Xin lỗi!\n"
	csv += "7 x 8 = ?,56,54,48,64\n"
	csv += "Bad row only one column\n"

	var parsed: Dictionary = QuestionBankScript.parse_gimkit_csv(csv)
	var qs: Array = parsed.get("questions", [])
	var errs: Array = parsed.get("errors", [])
	if qs.size() != 2:
		failures.append("Expected 2 valid questions, got %d" % qs.size())
	if errs.size() != 1:
		failures.append("Expected 1 parse error for bad row, got %d" % errs.size())
	if qs.size() >= 1 and not str(qs[0]["q"]).begins_with("\"Hello"):
		# Check quoted comma preserved properly
		if not str(qs[0]["q"]).contains("Hello, world!"):
			failures.append("Quoted comma not preserved: %s" % str(qs[0]["q"]))
	if qs.size() >= 1 and str(qs[0]["correct"]) != "Xin chào thế giới!":
		failures.append("Vietnamese UTF-8 correct answer mismatch: %s" % str(qs[0]["correct"]))

	# 2. TSV delimiter detection
	var tsv := "Question\tCorrect Answer\tIncorrect Answer 1\nCapital of Japan?\tTokyo\tOsaka\n"
	var parsed_tsv: Dictionary = QuestionBankScript.parse_gimkit_csv(tsv)
	if (parsed_tsv.get("questions", []) as Array).size() != 1:
		failures.append("TSV parsing failed")

	# 3. Max 100 cap
	var big_list: Array = []
	for i in range(125):
		big_list.append({ "q": "Q%d" % i, "correct": "A", "wrong": ["B", "C"] })
	var capped: Array[Dictionary] = QuestionBankScript.sanitize_questions(big_list)
	if capped.size() != 100:
		failures.append("Expected cap at 100 questions, got %d" % capped.size())

	if failures.size() > 0:
		for msg in failures:
			printerr("FAIL: %s" % msg)
		quit(1)
		return

	print("PASS: test_question_bank (Gimkit CSV/TSV + UTF-8 + quoted commas + cap 100)")
	quit(0)
