extends RefCounted
## All progress as one line of text that can be kept anywhere and loaded on another phone.
## It looks like TOLL1.<check>.<packed data>. The check finds missing or changed letters, it is no lock.

const MARK := "TOLL"
const VERSION := 1
const MOST := 4 << 20 # bytes after unpacking, so a made-up code cannot fill the memory
## What a code holds, and the kind of value each part must have.
const PARTS := {"beaten": TYPE_DICTIONARY, "map": TYPE_STRING, "hero": TYPE_STRING, "xp": TYPE_INT, "builds": TYPE_DICTIONARY, "skill_xp": TYPE_DICTIONARY,
	"owned": TYPE_ARRAY, "ranks": TYPE_DICTIONARY, "gear": TYPE_DICTIONARY, "bag": TYPE_DICTIONARY, "extras": TYPE_DICTIONARY, "dust": TYPE_INT, "next": TYPE_INT, "auto_break": TYPE_ARRAY}

static func write(progress: Dictionary) -> String:
	var data := Marshalls.raw_to_base64(var_to_bytes(progress).compress(FileAccess.COMPRESSION_GZIP))
	return "%s%d.%s.%s" % [MARK, VERSION, _check(data), data]

static func _check(data: String) -> String:
	return data.md5_text().left(8)

## Finds a code in any text, even with line breaks or a message around it. Gives [progress, ""] or [{}, what is wrong].
static func read(text: String) -> Array:
	if text.strip_edges() == "":
		return [{}, "Nothing is copied yet. Copy a progress code first, then tap Paste."]
	var find := RegEx.create_from_string(MARK + "(\\d+)\\.([0-9a-f]{8})\\.([A-Za-z0-9+/=\\s]+)")
	var hit := find.search(text)
	if hit == null:
		return [{}, "The copied text holds no progress code. A code starts with %s%d." % [MARK, VERSION]]
	if int(hit.get_string(1)) > VERSION:
		return [{}, "This code comes from a newer version of the game. Update the game first."]
	var data := _whole(hit.get_string(3), hit.get_string(2))
	if data == "":
		return [{}, "Part of this code is missing or changed. Copy the whole code again."]
	var raw := Marshalls.base64_to_raw(data).decompress_dynamic(MOST, FileAccess.COMPRESSION_GZIP)
	var progress = bytes_to_var(raw) if raw.size() > 4 else null
	if not progress is Dictionary:
		return [{}, "This code cannot be read."]
	for part in PARTS:
		if typeof(progress.get(part)) != PARTS[part]:
			return [{}, "This code cannot be read."]
	return [progress, ""]

## Chat apps break long lines, and words may follow the code. The check tells where it really ends.
static func _whole(rest: String, check: String) -> String:
	var data := ""
	var space := RegEx.create_from_string("\\S+")
	for piece in space.search_all(rest):
		data += piece.get_string()
		if _check(data) == check:
			return data
	return ""
