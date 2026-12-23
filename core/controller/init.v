module controller

import core

pub fn get_app(x voidptr) &core.App {
	return unsafe { &core.App(x) }
}


