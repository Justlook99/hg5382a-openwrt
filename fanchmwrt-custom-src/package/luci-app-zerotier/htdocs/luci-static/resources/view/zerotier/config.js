/* ZeroTier LuCI configuration - native LuCI 25.12 view */
/* SPDX-License-Identifier: Apache-2.0 */
"use strict";
"require fs";
"require form";
"require ui";
"require uci";
"require view";

function renderStatus() {
	return L.resolveDefault(fs.exec_direct("/etc/init.d/zerotier", [ "running" ]), "").then(function(out) {
		var box = document.getElementById("zt-status");
		if (!box) return;
		box.textContent = "";
		if ((out || "").indexOf("running") !== -1) {
			box.appendChild(E("b", { "style": "color:green" }, [ "ZeroTier: " + _("RUNNING") ]));
		} else {
			box.appendChild(E("b", { "style": "color:red" }, [ "ZeroTier: " + _("NOT RUNNING") ]));
		}
	}).catch(function() {
		var box = document.getElementById("zt-status");
		if (box) {
			box.textContent = "";
			box.appendChild(E("b", { "style": "color:red" }, [ "ZeroTier: " + _("NOT RUNNING") ]));
		}
	});
}

return view.extend({
	load: function() {
		return uci.load("zerotier");
	},

	render: function() {
		var m, s, o;

		m = new form.Map("zerotier",
			_("ZeroTier"),
			_("ZeroTier is an open source, cross-platform virtual LAN suitable for NAT traversal. Enable the service, add a Network ID, then authorize this device in your ZeroTier controller."));

		/* Status */
		s = m.section(form.NamedSection, "_status", "zerotier");
		s.title = _("Service Status");
		s.anonymous = true;
		s.render = function() {
			return Promise.resolve(E("div", { "id": "zt-status", "class": "cbi-section-node" }, [
				E("em", {}, [ _("Collecting data...") ])
			]));
		};

		/* Global */
		s = m.section(form.NamedSection, "global", "zerotier", _("General Settings"));
		s.anonymous = true;

		o = s.option(form.Flag, "enabled", _("Enable ZeroTier"));
		o.default = "0";
		o.rmempty = false;

		o = s.option(form.Value, "port", _("Listen Port"));
		o.datatype = "port";
		o.placeholder = "9993";
		o.description = _("ZeroTier listening port, default 9993.");

		o = s.option(form.Value, "secret", _("Identity Secret"));
		o.password = true;
		o.size = 64;
		o.description = _("Client identity secret. Leave empty to auto-generate on first start.");

		o = s.option(form.Flag, "nat", _("Auto NAT (LAN access)"));
		o.default = "0";
		o.description = _("Allow ZeroTier clients to access your LAN network.");

		/* Networks - add/remove */
		s = m.section(form.TypedSection, "network", _("Joined Networks"));
		s.anonymous = true;
		s.addremove = true;
		s.description = _("Add a network below, then authorize the device ID in your ZeroTier controller.");

		o = s.option(form.Value, "id", _("Network ID"));
		o.datatype = "macaddr";
		o.required = true;
		o.placeholder = "8056c2e21c000001";
		o.description = _("16-character ZeroTier network ID.");

		o = s.option(form.Flag, "allow_managed", _("Allow Managed"));
		o.default = "1";
		o = s.option(form.Flag, "allow_global", _("Allow Global"));
		o.default = "0";
		o = s.option(form.Flag, "allow_default", _("Allow Default Route"));
		o.default = "0";
		o = s.option(form.Flag, "allow_dns", _("Allow DNS"));
		o.default = "0";

		return m.render().then(function(map) {
			renderStatus();
			return map;
		});
	},

	handleSaveApply: null,
	handleSave: null,
	handleReset: null
});
