module controller

import util.constants { UserInput }
import core
import functions
import events
import maple
import os

const event_config = build_event_config()
const command_map = map[string]fn (mut app core.App){
	'change_mode_normal':               fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .normal, true)
	}
	'change_mode_insert':               fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .insert, true)
	}
	'change_mode_command':              fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .command, true)
	}
	'change_mode_goto':                 fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .goto, true)
	}
	'change_mode_search':               fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .search, true)
	}
	'change_mode_menu':                 fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .menu, true)
	}
	'toggle_menu':                      fn (mut app core.App) {
		functions.toggle_buffer_menu(mut app)
	}
	'previous_buffer':                  fn (mut app core.App) {
		functions.select_previous_buffer(mut app)
	}
	'next_buffer':                      fn (mut app core.App) {
		functions.select_next_buffer(mut app)
	}
	'delete_1':                         fn (mut app core.App) {
		// currently just deletes one character
		// will need to be changed when selections are supported
		events.delete_selection(mut app, 1)
	}
	'move_cursor_right':                fn (mut app core.App) {
		functions.move_cursor_right(mut app)
	}
	'move_cursor_left':                 fn (mut app core.App) {
		functions.move_cursor_left(mut app)
	}
	'move_cursor_down':                 fn (mut app core.App) {
		functions.move_cursor_down(mut app)
	}
	'move_cursor_up':                   fn (mut app core.App) {
		functions.move_cursor_up(mut app)
	}
	'create_buffer_from_line':          fn (mut app core.App) {
		functions.create_buffer_from_line(mut app)
	}
	'display_directory_contents':       fn (mut app core.App) {
		functions.display_contents_from_line(mut app)
	}
	'navigate_into_directory':          fn (mut app core.App) {
		functions.navigate_into_directory(mut app)
	}
	'navigate_into_parent_directory':   fn (mut app core.App) {
		functions.navigate_into_parent_directory(mut app)
	}
	'close_temp_context':               fn (mut app core.App) {
		functions.close_temp_context(mut app)
	}
	'directory_fuzzy_from_temp':        fn (mut app core.App) {
		functions.directory_fuzzy_from_temp(mut app)
	}
	'toggle_fuzzy_mode':                fn (mut app core.App) {
		functions.toggle_fuzzy_mode(mut app)
	}
	'file_fuzzy_from_temp':             fn (mut app core.App) {
		functions.file_fuzzy_from_temp(mut app)
	}
	'select_path_from_temp':            fn (mut app core.App) {
		functions.select_path_from_temp(mut app)
	}
	'open_selected_paths_from_temp':    fn (mut app core.App) {
		functions.open_selected_paths_from_temp(mut app)
	}
	'parent_directory_fuzzy_from_temp': fn (mut app core.App) {
		functions.parent_directory_fuzzy_from_temp(mut app)
	}
}

// in place deep merge 2 maple maps, breaking duplicate keys byt overwriting dict1's value with dict2's value
fn recursive_merge(mut dict1 map[string]maple.ValueT, dict2 map[string]maple.ValueT) map[string]maple.ValueT {
	// mut dict1 := map[string]maple.ValueT{}
	// merge dict2 into dict1
	for key, new_value in dict2 {
		if key in dict1 {
			existing_value := dict1[key] or { continue }
			if existing_value is map[string]maple.ValueT && new_value is map[string]maple.ValueT {
				mut existing_map := existing_value.to_map().clone()
				existing_map = recursive_merge(mut existing_map, new_value.to_map())
				dict1[key] = existing_map
			} else {
				// overwrite dict1 value with dict2
				dict1[key] = new_value
			}
		} else {
			// add dict2 value to dict1
			dict1[key] = new_value
		}
	}

	return dict1
}

fn expand_aliases(dict map[string]maple.ValueT) map[string]maple.ValueT {
	mut result := map[string]maple.ValueT{}
	for k, v in dict {
		mut value := v
		if v is map[string]maple.ValueT {
			value = expand_aliases(v.to_map())
		}
		keys := k.split('&')
		for key in keys {
			if key in result {
				mut existing := result[key] or { continue }
				if existing is map[string]maple.ValueT && value is map[string]maple.ValueT {
					mut existing_map := existing.to_map().clone()
					existing_map = recursive_merge(mut existing_map, value.to_map())
					result[key] = existing_map
				} else {
					result[key] = value
				}
			} else {
				result[key] = value
			}
		}
	}

	return result
}

fn build_event_config() map[string]maple.ValueT {
	base := maple.load($embed_file('events.maple').to_string(), true) or { map[string]maple.ValueT{} }
	os.write_file('config.txt', expand_aliases(base).str()) or { return expand_aliases(base) }
	return expand_aliases(base)
}

fn handle_config_command(x voidptr, input UserInput) ! {
	mut app := get_app(x)
	mut buf := &app.buffers[app.active_buffer]

	p_mode := event_config.get(buf.p_mode.str()) or {
		return error('persistant mode doesnt exist in event config')
	}

	mode := p_mode.get(buf.mode.str()) or {
		return error('mode doesnt exist in event config')
	}

	event := mode.get(input.e.str()) or {
		return error('event doesnt exist in event config')
	}

	modifier := event.to_map().get(input.mod.str()) or {
		return error('modifier doesnt exist in event config')
	}

	mut input_str := input.code.str()
	if input_str !in modifier.to_map() {
		input_str = input.code.str() + ' '
	}

	key_command := modifier.to_map()[input_str] or { return error('key doesnt have an matching action') }

	mut command_list := []maple.ValueT{}

	if key_command is []maple.ValueT {
		command_list << key_command.to_array()
	}

	if key_command is string {
		command_list << key_command.to_str()
	}

	if command_list.any(it.to_str() !in command_map) {
		return error('key doesnt have an matching action')
	}

	for command in command_list {
		command_map[command.to_str()](mut app)
	}
}

fn handle_command(x voidptr, input UserInput) {
	mut app := get_app(x)
	app.mtx.lock()

	mut buf := &app.buffers[app.active_buffer]

	defer {
		buf.needs_render = true
		app.mtx.unlock()
	}

	handle_config_command(x, input) or {
		// default behavior
		match buf.mode {
			.insert {
				handle_insert_mode_event(x, input.mod, input.e, input.code)
			}
			.command {
				handle_command_mode_event(x, input.mod, input.e, input.code)
			}
			.menu {
				handle_menu_mode_event(x, input.mod, input.e, input.code)
			}
			.goto {
				handle_goto_mode_event(x, input.mod, input.e, input.code)
			}
			.search {
				handle_search_mode_event(x, input.mod, input.e, input.code)
			}
			else {}
		}
	}
}
