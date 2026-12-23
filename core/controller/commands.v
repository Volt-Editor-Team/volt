module controller

import util.constants { UserInput }
import functions
import events
import maple

const event_config = maple.load($embed_file('events.maple').to_string(), true) or { map[string]maple.ValueT{} }

fn handle_config_command(x voidptr, input UserInput) ! {
	mut app := get_app(x)
	mut buf := &app.buffers[app.active_buffer]
	mut view := &app.viewport

	mode := event_config.get(buf.mode.str()) or {
		return error('mode doesnt exist in event config')
	}
	event := mode.to_map().get(input.e.str()) or {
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

	match key_command.to_str().trim_space() {
		'change_mode_normal' { events.change_mode(mut buf, .normal, true) }
		'change_mode_insert' { events.change_mode(mut buf, .insert, true) }
		'change_mode_command' { events.change_mode(mut buf, .command, true) }
		'change_mode_goto' { events.change_mode(mut buf, .goto, true) }
		'change_mode_search' { events.change_mode(mut buf, .search, true) }
		'change_mode_menu' { events.change_mode(mut buf, .menu, true) }
		'toggle_menu' { buf.menu_state = !buf.menu_state }
		'previous_buffer' { functions.select_previous_buffer(mut app) }
		'next_buffer' { functions.select_next_buffer(mut app) }
		'delete_1' {
			// currently just deletes one character
			// will need to be changed when selections are supported
			events.delete_selection(mut buf, mut view, 1)
		}
		else {
			return error('key doesnt have an matching action')
		}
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
