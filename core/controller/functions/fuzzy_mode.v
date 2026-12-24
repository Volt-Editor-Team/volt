module functions

import core
import events
import os

pub fn close_temp_context(mut app core.App) {
	mut buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport

	if !buf.is_temp_context {
		return
	}

	// restore settings
	buf.p_mode = buf.temp_mode
	events.change_mode(mut buf, .normal, false)
	view.update_offset(buf.buffer)
	view.fill_visible_lines(buf.buffer)

	// delete temp stuff
	// buf.temp_label = ''
	// buf.temp_data.clear()
	buf.clear_all_temp_data()
	buf.file_ch.close()
}

pub fn directory_fuzzy_from_temp_line(mut app core.App) {
	mut buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport
	if buf.temp_data.len > 0 {
		file := buf.temp_data[buf.temp_cursor.y].string()

		path := buf.temp_path + os.path_separator + file

		if os.is_dir(path) {
			buf.temp_path = path
			// delete temp stuff
			buf.temp_label = ''
			buf.temp_data.clear()
			buf.file_ch.close()
			buf.p_mode = buf.temp_mode
			buf.temp_fuzzy_type = .dir
			// reset and open fuzzy
			buf.open_fuzzy_find(buf.temp_path, .directory, mut view)
		}
	}
}
