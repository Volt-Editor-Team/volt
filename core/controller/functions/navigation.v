module functions

import core
import util
import events

pub fn change_buffer_mode(mut app core.App, mode util.Mode, open_menu bool) {
	mut buf := &app.buffers[app.active_buffer]
	events.change_mode(mut buf, mode, open_menu)
}

pub fn toggle_buffer_menu(mut app core.App) {
	mut buf := &app.buffers[app.active_buffer]
	buf.menu_state = !buf.menu_state
}

pub fn select_previous_buffer(mut app core.App) {
	mut view := &app.viewport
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

	mut buf := &app.buffers[app.active_buffer]
	buf.needs_render = true
}

pub fn select_next_buffer(mut app core.App) {
	mut view := &app.viewport
	view.existing_cursors[app.active_buffer] = view.cursor
	view.existing_offsets[app.active_buffer] = view.row_offset
	if app.buffers.len > 1 {
		if app.active_buffer == app.buffers.len - 1 {
			app.active_buffer = 0
		} else {
			app.active_buffer += 1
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

	mut buf := &app.buffers[app.active_buffer]
	buf.needs_render = true
}
