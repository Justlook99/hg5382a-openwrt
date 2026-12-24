"use strict";
import { popen } from "fs";

export default {
	status: function() {
		let running = false;
		let p = popen("/etc/init.d/zerotier", ["running"], "r");
		if (p) {
			let out = p.read("all") || "";
			p.close();
			running = (out.indexOf("running") !== -1);
		}
		let address = "";
		let p2 = popen("/usr/bin/zerotier-cli", ["info"], "r");
		if (p2) {
			let line = p2.read("line") || "";
			p2.close();
			let cols = split(line, /\s+/);
			if (cols.length >= 3) address = cols[2];
		}
		return { running: running, address: address };
	}
};
