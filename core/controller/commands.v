module controller

import util.constants { UserInput }
import core
import functions
import events
import maple

const event_config = build_event_config()
const command_map = map[string]fn (mut app core.App){
	'change_mode_normal':  fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .normal, true)
	}
	'change_mode_insert':  fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .insert, true)
	}
	'change_mode_command': fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .command, true)
	}
	'change_mode_goto':    fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .goto, true)
	}
	'change_mode_search':  fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .search, true)
	}
	'change_mode_menu':    fn (mut app core.App) {
		functions.change_buffer_mode(mut app, .menu, true)
	}
	'toggle_menu':         fn (mut app core.App) {
		functions.toggle_buffer_menu(mut app)
	}
	'previous_buffer':     fn (mut app core.App) { functions.select_previous_buffer(mut app) }
	'next_buffer':         fn (mut app core.App) { functions.select_next_buffer(mut app) }
	'delete_1':            fn (mut app core.App) {
		// currently just deletes one character
		// will need to be changed when selections are supported
		events.delete_selection(mut app, 1)
	}
	'move_cursor_right':   fn (mut app core.App) {
		functions.move_cursor_right(mut app)
	}
	'move_cursor_left':    fn (mut app core.App) {
		functions.move_cursor_left(mut app)
	}
	'move_cursor_down':    fn (mut app core.App) {
		functions.move_cursor_down(mut app)
	}
	'move_cursor_up':      fn (mut app core.App) {
		functions.move_cursor_up(mut app)
	}
}

// in place deep merge 2 maple maps, breaking duplicate keys byt overwriting dict1's value with dict2's value
fn recursive_merge(mut dict1 map[string]maple.ValueT, dict2 map[string]maple.ValueT) map[string]maple.ValueT {
	// merge dict2 into dict1
	for key, new_value in dict2 {
		if key in dict1 {
			existing_value := dict1[key] or { continue }
			if existing_value is map[string]maple.ValueT && new_value is map[string]maple.ValueT {
				recursive_merge(mut existing_value.to_map(), new_value.to_map())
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
					result[key] = recursive_merge(mut existing.to_map(), value.to_map())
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
	return expand_aliases(base)
}

fn handle_config_command(x voidptr, input UserInput) ! {
	mut app := get_app(x)
	mut buf := &app.buffers[app.active_buffer]

	mode := event_config.get(buf.mode.str()) or {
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
			.normal {
				handle_normal_mode_event(x, input.mod, input.e, input.code)
			}
			.insert {
				match input.code {
					.up, .down, .left, .right {
						handle_normal_mode_event(x, input.mod, input.e, input.code)
					}
					else {
						handle_insert_mode_event(x, input.mod, input.e, input.code)
					}
				}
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
		}
	}
}
