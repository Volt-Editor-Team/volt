module functions

import core
import os
import fs
import events

// TODO: doesnt work if selecting file outside of working directory
// TODO: this function should do anything if a path is not valid
pub fn create_buffer_from_line(mut app core.App) {
	buf := &app.buffers[app.active_buffer]
	view := &app.viewport
	path := buf.buffer.line_at(view.cursor.y).string()
	app.add_new_buffer(
		name:   os.file_name(path)
		path:   buf.path + path
		// tabsize: view.tabsize
		type:   .gap
		mode:   .normal
		p_mode: .default
	)
}

// TODO: display is bad and create_buffer_from_line doesnt work on displayed contents
pub fn display_contents_from_line(mut app core.App) {
	buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport
	if buf.p_mode != .directory {
		return
	}

	cur_line := buf.buffer.line_at(view.cursor.y)
	path := cur_line.string()
	if fs.is_dir(path) {
		directory := fs.get_dir_or_parent_dir(path)
		new_paths := os.ls(directory) or { [] }
		cursor_save := view.cursor
		view.cursor.move_to_x(cur_line, cur_line.len, view.tabsize)

		// then insert each path in ls
		for p in new_paths {
			mut to_insert := []rune{}
			to_insert << `\n`
			to_insert << `\t`
			to_insert << p.runes()
			events.insert_many(mut app, to_insert)
		}

		view.cursor = cursor_save
	}
}

pub fn navigate_into_directory(mut app core.App) {
	mut buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport
	if buf.p_mode != .directory {
		return
	}

	path := buf.buffer.line_at(view.cursor.y).string()

	if fs.is_dir(buf.path + path) {
		parent_dir, paths := fs.get_paths_from_dir(buf.path, path)
		buf.path = parent_dir
		replacement_runes := [][]rune{len: paths.len, init: paths[index].runes()}
		buf.buffer.replace_with_temp(replacement_runes)

		view.cursor.x = 0
		view.cursor.y = 0
		view.cursor.flat_index = 0
	}
}

pub fn navigate_into_parent_directory(mut app core.App) {
	mut buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport
	if buf.p_mode != .directory {
		return
	}
	parent_dir, paths := fs.get_paths_from_parent_dir(buf.path)
	buf.path = parent_dir
	replacement_runes := [][]rune{len: paths.len, init: paths[index].runes()}
	buf.buffer.replace_with_temp(replacement_runes)

	view.cursor.x = 0
	view.cursor.y = 0
	view.cursor.flat_index = 0
}
