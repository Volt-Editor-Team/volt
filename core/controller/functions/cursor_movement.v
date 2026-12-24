module functions

import core
import util
import math

pub fn move_cursor_right(mut app core.App) {
	mut buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport
	if buf.p_mode == .fuzzy {
		return
	}
	prev_y := view.cursor.y
	view.cursor.move_right_buffer(view.visible_lines, view.row_offset,
		view.tabsize)
	view.cursor.update_desired_col(view.width)

	if view.cursor.y != prev_y {
		view.update_offset(buf.buffer)
	}
}

pub fn move_cursor_left(mut app core.App) {
	mut buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport
	if buf.p_mode == .fuzzy {
		return
	}
	prev_y := view.cursor.y
	view.cursor.move_left_buffer(view.visible_lines, view.row_offset,
		view.tabsize)
	view.cursor.update_desired_col(view.width)
	if view.cursor.y != prev_y {
		view.update_offset(buf.buffer)
	}
}

pub fn move_cursor_down(mut app core.App) {
	mut buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport
	if buf.p_mode == .fuzzy {
		if buf.temp_cursor.y < buf.temp_data.len - 1 {
			buf.temp_cursor.y++
			view.update_offset_for_temp(buf.temp_cursor.y)
		}
		return
	}
	line := view.visible_lines[view.cursor.y - view.row_offset]

	// total wraps in the current line
	mut total_wraps := 0
	if line.len != 0 {
		total_wraps = util.char_count_expanded_tabs(line, view.tabsize) / view.width
	}

	// current wrap index
	cur_wrap := view.cursor.visual_x / view.width

	if cur_wrap < total_wraps {
		mut perfect_index := util.expand_tabs_to(line#[..view.cursor.x +
			view.width - 1], view.cursor.x + view.width - 1,
			view.tabsize)
		if view.cursor.x + view.width - 1 <= line.len {
			perfect_index++
		}
		view.cursor.move_to_x(line, perfect_index, view.tabsize)
	} else {
		view.cursor.move_down_buffer(view.visible_lines, view.row_offset,
			view.tabsize)
	}

	// update viewport offset
	view.update_offset(buf.buffer)
}

pub fn move_cursor_up(mut app core.App) {
	mut buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport
	if buf.p_mode == .fuzzy {
		if buf.temp_cursor.y > 0 {
			buf.temp_cursor.y--
			view.update_offset_for_temp(buf.temp_cursor.y)
		}
		return
	}
	relative_y := view.cursor.y - view.row_offset
	cur_wrap := util.char_count_expanded_tabs(view.visible_lines[relative_y]#[..view.cursor.x],
		view.tabsize) / view.width
	if cur_wrap == 0 {
		// line above is NOT the first line
		if view.cursor.y - 1 > 0 {
			line := view.visible_lines[relative_y - 1]

			mut total_wraps := 0
			if line.len != 0 {
				total_wraps = util.char_count_expanded_tabs(line, view.tabsize) / view.width
			}
			if total_wraps > 0 {
				view.cursor.move_up_buffer(view.visible_lines, view.row_offset,
					view.tabsize)
				mut index := total_wraps * view.width + view.cursor.x
				perfect_index := util.expand_tabs_to(line#[..index - 1],
					index - 1, view.tabsize)
				view.cursor.move_to_x(view.visible_lines[view.cursor.y - view.row_offset],
					perfect_index, view.tabsize)
			} else {
				view.cursor.move_up_buffer(view.visible_lines, view.row_offset,
					view.tabsize)
			}
		} else {
			view.cursor.move_up_buffer(view.visible_lines, view.row_offset,
				view.tabsize)
		}
	} else {
		line := view.visible_lines[relative_y]
		index := math.max(cur_wrap * view.width + view.cursor.desired_col,
			view.cursor.x)
		next_index := util.expand_tabs_to(line#[..index - view.width - 1],
			index - view.width - 1, view.tabsize)
		view.cursor.move_to_x(view.visible_lines[view.cursor.y - view.row_offset],
			math.min(next_index, view.cursor.desired_col), view.tabsize)
	}

	// update offset
	view.update_offset(buf.buffer)
}
