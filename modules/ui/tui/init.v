module tui

import core.controller as ctl
import util.constants { UserInput }

import term.ui as t

pub fn get_tui(x voidptr) &TuiApp {
	return unsafe { &TuiApp(x) }
}

pub struct TuiApp {
pub mut:
	core  voidptr
	tui   &TuiContext = unsafe { nil }
	theme TuiTheme
}

type TuiContext = t.Context

pub fn TuiApp.new(core voidptr) &TuiApp {
	mut tui_app := &TuiApp{}
	tui_app.initialize_tui(core)

	return tui_app
}

pub fn (mut tui_app TuiApp) initialize_tui(core voidptr) {
	tui_app.core = core
	app := ctl.get_app(core)
	app.mtx.rlock()
	defer { app.mtx.runlock() }

	tui_app.theme = TuiTheme.new(app.theme)
	tui_app.tui = t.init(
		init_fn:        redraw_loop
		user_data:      tui_app
		event_fn:       event_wrapper
		frame_fn:       redraw_loop
		capture_events: true
		hide_cursor:    true
		frame_rate:     120
	)
}

pub fn event_wrapper(e &t.Event, x voidptr) {
	if e.typ == .key_down {
		mut tui_app := get_tui(x)
		mut app := ctl.get_app(tui_app.core)
		app.mtx.lock()

		mut buf := &app.buffers[app.active_buffer]

		// handle menu toggle regardless
		if e.modifiers == if @OS == 'windows' {
			t.Modifiers.ctrl
		} else {
			t.Modifiers.alt
		} {
			if e.code == .m {
				buf.menu_state = !buf.menu_state
				buf.needs_render = true
				return
			}
		}

		app.mtx.unlock()
		// if not menu toggle, send to event loop
		event_type := convert_event_type(e.typ)
		key_code := convert_key_code(e.code)
		modifier := convert_modifier(e.modifiers)
		input := UserInput{
			mod:  modifier
			e:    event_type
			code: key_code
		}

		ctl.event_loop(input, tui_app.core)
		// buf.needs_render = true
	}
}
