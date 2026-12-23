module functions

import core
import buffer

pub fn select_previous_buffer(mut app core.App) {
	mut buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport

	if buf.cmd.command.len > 0 {
		buf.cmd.command = ''
	}

	view.existing_cursors[app.active_buffer] = view.cursor
	view.existing_offsets[app.active_buffer] = view.row_offset
	if app.buffers.len > 1 {
		if app.active_buffer == 0 {
			app.active_buffer = app.buffers.len - 1
		} else {
			app.active_buffer -= 1
		}
	}

	view.row_offset = if view.existing_offsets.keys().contains(app.active_buffer) {
		view.existing_offsets[app.active_buffer]
	} else {
		0
	}
	if view.existing_cursors.keys().contains(app.active_buffer) {
		view.cursor = view.existing_cursors[app.active_buffer]
	} else {
		view.cursor.x = 0
		view.cursor.y = 0
		view.cursor.flat_index = 0
		view.cursor.visual_x = 0
		view.cursor.desired_col = 0
	}

	view.update_offset(app.buffers[app.active_buffer].buffer)
	view.fill_visible_lines(app.buffers[app.active_buffer].buffer)
	buf.needs_render = true
}

pub fn select_next_buffer(mut app core.App) {
	mut buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport

	if buf.cmd.command.len > 0 {
		buf.cmd.command = ''
	}

	view.existing_cursors[app.active_buffer] = view.cursor
	view.existing_offsets[app.active_buffer] = view.row_offset
	if app.buffers.len > 1 {
		if app.active_buffer == 0 {
			app.active_buffer = app.buffers.len - 1
		} else {
			app.active_buffer -= 1
		}
	}

	view.row_offset = if view.existing_offsets.keys().contains(app.active_buffer) {
		view.existing_offsets[app.active_buffer]
	} else {
		0
	}
	if view.existing_cursors.keys().contains(app.active_buffer) {
		view.cursor = view.existing_cursors[app.active_buffer]
	} else {
		view.cursor.x = 0
		view.cursor.y = 0
		view.cursor.flat_index = 0
		view.cursor.visual_x = 0
		view.cursor.desired_col = 0
	}

	view.update_offset(app.buffers[app.active_buffer].buffer)
	view.fill_visible_lines(app.buffers[app.active_buffer].buffer)
	buf.needs_render = true
}
