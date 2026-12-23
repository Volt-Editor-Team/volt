module controller

import util.constants { UserInput }

fn worker(x voidptr) {
	mut app := get_app(x)

	for {
		input := <-app.event_chan or { break }
		handle_command(x, input)
	}
}

pub fn event_loop(input UserInput, x voidptr) {
	mut app := get_app(x)

	if app.event_chan.cap == 0 {
		app.event_chan = chan UserInput{cap: 128}
		spawn worker(x)
	}

	app.event_chan <- input
}
