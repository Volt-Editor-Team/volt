module fs

import os
import runtime

pub enum Encoding {
	utf8
	utf16le
	utf16be
}

pub fn detect_encoding(path string) Encoding {
	mut f := os.open(path) or { os.File{} }
	defer { f.close() }
	data := f.read_bytes(2)
	if data.len >= 2 {
		if data[0] == 0xFF && data[1] == 0xFE {
			return .utf16le
		}
		if data[0] == 0xFE && data[1] == 0xFF {
			return .utf16be
		}
	}
	return .utf8
}

pub fn detect_data_encoding(data []u8) Encoding {
	if data.len >= 2 {
		if data[0] == 0xFF && data[1] == 0xFE {
			return .utf16le
		}
		if data[0] == 0xFE && data[1] == 0xFF {
			return .utf16be
		}
	}
	return .utf8
}

fn decode_utf16le(data []u8) []rune {
	mut idx := 2 // skip 0xFF 0xFE BOM

	if data.len < 65536 {
		return decode_utf16le_bytes_to_runes(data[idx..])
	}

	num_threads := runtime.nr_jobs()

	mut chunk_size := (data.len - idx) / num_threads
	chunk_size += chunk_size & 1
	if chunk_size < 2 {
		chunk_size = 2
	}

	mut threads := []thread []rune{}
	for i in 0..num_threads {
		if idx >= data.len {
			break
		}

		mut end := if i == num_threads - 1 { data.len } else { idx + chunk_size }
		if end > data.len {
			end = data.len
		}
		if end < data.len && (end & 1) != 0 {
			end++
		}

		if end >= idx + 2 && end + 2 <= data.len {
			last_unit := u16(data[end - 2]) | (u16(data[end - 1]) << 8)
			if last_unit >= 0xD800 && last_unit <= 0xDBFF {
				end += 2
			}
		}

		threads << spawn decode_utf16le_bytes_to_runes(data[idx..end])
		idx = end
	}

	mut result := []rune{cap: (data.len / 2) * 3}
	for t in threads {
		result << t.wait()
	}
	return result
}

fn decode_utf16le_bytes_to_runes(data []u8) []rune {
	mut runes := []rune{cap: (data.len / 2) * 3}
	mut i := 0
	for i + 1 < data.len {
		low := u16(data[i])
		high := u16(data[i + 1])
		unit := (high << 8) | low
		i += 2

		// Handle surrogate pairs
		if unit >= 0xD800 && unit <= 0xDBFF && i + 1 < data.len {
			low2 := u16(data[i])
			high2 := u16(data[i + 1])
			unit2 := (high2 << 8) | low2

			if unit2 >= 0xDC00 && unit2 <= 0xDFFF {
				i += 2
				codepoint := 0x10000 + ((unit - 0xD800) << 10) + (unit2 - 0xDC00)
				cur_rune := rune(codepoint)
				if cur_rune != `\t` {
					runes << cur_rune
				}
				continue
			}
		}

		// Normal BMP character
		cur_rune := rune(unit)
		if cur_rune != `\t` {
			runes << cur_rune
		}
	}

	return runes
}

fn decode_utf16le_rune_list(data []u8) [][]rune {
	mut runes := [][]rune{cap: (data.len / 502)}
	mut cur_line := []rune{cap: 1024}
	mut i := 2 // skip 0xFF 0xFE BOM

	for i + 1 < data.len {
		low := u16(data[i])
		high := u16(data[i + 1])
		unit := (high << 8) | low
		i += 2

		// Handle surrogate pairs
		if unit >= 0xD800 && unit <= 0xDBFF && i + 1 < data.len {
			low2 := u16(data[i])
			high2 := u16(data[i + 1])
			unit2 := (high2 << 8) | low2

			if unit2 >= 0xDC00 && unit2 <= 0xDFFF {
				i += 2
				codepoint := 0x10000 + ((unit - 0xD800) << 10) + (unit2 - 0xDC00)
				cur_rune := rune(codepoint)
				if cur_rune != `\t` {
					if cur_rune == `\n` {
						runes << cur_line
						cur_line.clear()
					} else {
						cur_line << cur_rune
					}
				}
				continue
			}
		}

		// Normal BMP character
		cur_rune := rune(unit)
		if cur_rune != `\t` && cur_rune != `\n` {
			cur_line << cur_rune
		}
		runes << cur_line
	}

	return runes
}

fn load_text_file(path string) []rune {
	encoding := detect_encoding(path)

	return match encoding {
		.utf16le {
			decode_utf16le(os.read_bytes(path) or { [] })
		}
		.utf16be {
			'UTF-16 BE not implemented yet'.runes()
		}
		.utf8 {
			text := os.read_file(path) or { '' }

			if text.len < 65536 {
				return text.runes().filter(it != `\r`)
			}

			num_threads := runtime.nr_jobs()
			chunk_size := text.len / num_threads
			mut start := 0
			mut threads := []thread []rune{}

			for i in 0..num_threads {
				if start >= text.len {
					break
				}

				mut end := if i == num_threads - 1 { text.len } else { start + chunk_size }

				threads << spawn convert_strings_to_runes(text[start..end])

				start = if end < text.len { end + 1 } else { text.len }
			}

			mut result := []rune{cap: 1024}

			for t in threads {
				result << t.wait()
			}

			if text.len > 0 && text[text.len - 1] == `\n` {
				result << []rune{}
			}

			return result
		}
	}
}

fn load_text_string_lines(path string) []string {
	// encoding := detect_data_encoding(bytes)
	encoding := detect_encoding(path)

	return match encoding {
		.utf16le {
			decode_utf16le(os.read_bytes(path) or { [] }).string().split_into_lines()
		}
		.utf16be {
			['UTF-16 BE not implemented yet']
		}
		.utf8 {
			text := os.read_file(path) or { '' }
			if text.len < 65536 {
				return text.split_into_lines()
			}

			num_threads := runtime.nr_jobs()
			chunk_size := text.len / num_threads
			mut start := 0
			mut threads := []thread []string{}

			for i in 0..num_threads {
				if start >= text.len {
					break
				}

				mut end := if i == num_threads - 1 { text.len } else { start + chunk_size }

				for end < text.len && text[end] != `\n` {
					end++
				}

				threads << spawn convert_string_to_string_lines(text[start..end])

				start = if end < text.len { end + 1 } else { text.len }
			}

			mut result := []string{cap: 1024}

			for t in threads {
				result << t.wait()
			}

			if text.len > 0 && text[text.len - 1] == `\n` {
				result << []string{}
			}

			return result
		}
	}
}

fn convert_string_to_string_lines(text string) []string {
	return text.split_into_lines()
}

fn convert_strings_to_runes(text string) []rune {
	return text.runes()
}

fn convert_lines_to_rune_lines(lines []string) [][]rune {
	mut res := [][]rune{len: lines.len}
	for i, line in lines {
		res[i] = line.runes()
	}
	return res
}

fn load_text_rune_lines(path string) [][]rune {
	encoding := detect_encoding(path)
	bytes := os.read_bytes(path) or { [] }

	return match encoding {
		.utf16le {
			decode_utf16le_rune_list(bytes)
		}
		.utf16be {
			['UTF-16 BE not implemented yet'.runes()]
		}
		.utf8 {
			lines := bytes.bytestr().split_into_lines()

			if lines.len < 2000 {
				return lines.map(it.runes())
			}

			num_threads := runtime.nr_jobs()
			chunk_size := (lines.len + num_threads - 1) / num_threads

			mut threads := []thread [][]rune{}
			for i := 0; i < lines.len; i += chunk_size {
				end := if i + chunk_size < lines.len { i + chunk_size } else { lines.len }
				threads << spawn convert_lines_to_rune_lines(lines[i..end])
			}

			mut result := [][]rune{cap: lines.len}

			for t in threads {
				result << t.wait()
			}

			return result
		}
	}
}

pub fn read_file_runes(path string) ![]rune {
	abs_path := os.real_path(path)

	if os.exists(abs_path) {
		if os.is_file(abs_path) && os.is_readable(abs_path) {
			return load_text_file(abs_path)
		} else {
			return error('Unable to read file')
		}
	} else {
		return error('Could not find file')
	}
}

pub fn read_file_string_lines(path string) ![]string {
	abs_path := os.real_path(path)

	if os.exists(abs_path) {
		if os.is_file(abs_path) && os.is_readable(abs_path) {
			return load_text_string_lines(abs_path)
		} else {
			return error('Unable to read file')
		}
	} else {
		return error('Could not find file')
	}
}

pub fn read_file_rune_lines(path string) ![][]rune {
	abs_path := os.real_path(path)

	if os.exists(abs_path) {
		if os.is_file(abs_path) && os.is_readable(abs_path) {
			return load_text_rune_lines(abs_path)
		} else {
			return error('Unable to read file')
		}
	} else {
		return error('Could not find file')
	}
}

pub fn write_file(path string, buffer []string) (bool, string) {
	// build absolute path
	abs_path := if os.is_abs_path(path) { path } else { os.getwd() + os.path_separator + path }

	// split path
	dir, name, ext := os.split_path(abs_path)

	// create file if it doesn't already exist
	if !os.exists(abs_path) {
		return false, 'Error: Path does not exist ${name}${ext} '
	}

	// if path isn't a file, return error message
	if !os.is_file(abs_path) {
		return false, 'Error: Path is not a file: ${name}${ext}'
	}

	// build temperary name
	temp_path := dir + '.volt_temp.' + name + '.tmp'

	// create temporary file
	os.create(temp_path) or { return false, 'Error: An error occured during write: ${name}${ext}' }

	// write to temporary file
	os.write_lines(temp_path, buffer) or {
		return false, 'Error: Unable to write to file: ${name}${ext}'
	}

	// flush
	os.flush()

	// replace original file
	// this operation is atomic in major os'
	//
	// creating the temporary file and only replacing at the end
	// makes this operation safe from file corruption caused by mid-save crashing
	os.mv(temp_path, abs_path) or { return false, 'Error finalizing write' }

	return true, 'Success: Successfully wrote to ${name}${ext}'
}

pub fn get_working_dir() string {
	return os.abs_path('.') + os.path_separator
}

pub fn get_working_dir_paths() (string, []string) {
	current_path := get_working_dir()
	mut entries := os.ls(current_path) or { [''] }
	entries = entries.map(if is_dir(it) {
		it + os.path_separator
	} else {
		it
	})
	return current_path, entries
}

pub fn get_paths_from_parent_dir(path string) (string, []string) {
	trimmed_path := path.trim_right(os.path_separator)
	parent_dir_path := os.dir(trimmed_path)
	base_path := parent_dir_path + os.path_separator
	mut entries := os.ls(parent_dir_path) or { [''] }
	entries = entries.map(if is_dir(base_path + it) { it + os.path_separator } else { it })
	return base_path, entries
}

pub fn get_paths_from_dir(base_path string, dir string) (string, []string) {
	dir_path := base_path + dir
	mut entries := os.ls(dir_path) or { [''] }
	entries = entries.map(if is_dir(dir_path + it) { it + os.path_separator } else { it })
	return dir_path, entries
}

pub fn path_exists(path string) bool {
	abs_path := os.abs_path(path)
	return os.exists(abs_path)
}

pub fn is_dir(path string) bool {
	abs_path := os.abs_path(path)
	if os.exists(abs_path) && os.is_dir(abs_path) {
		return true
	}
	return false
}

pub fn get_dir_or_parent_dir(base_path string) string {
	mut path := base_path
	if !is_dir(path) {
		path = os.dir(path)
	}

	return path
}
