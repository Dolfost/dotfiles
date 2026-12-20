# The syncthing fleet, as one machine sees it: which folders exist and who
# carries them, and from that the devices and folders that go into
# services.syncthing.settings. Plain Nix, no module, because two modules read
# it: the NixOS one beside this file and home-manager's on the Mac
# (../../../hosts/mac/syncthing), whose settings take the same shape.
#
# `me` is the machine's name in facts.nix.
{ lib, me }:

let
	facts = import ../../../facts.nix;

	topology = {
		books    = { id = "n9zmf-v33nw"; members = [ "aorus" "loq" "rodin" "mac" "tissot" ]; };
		obsidian = { id = "qqank-em9du"; members = [ "aorus" "loq" "rodin" "mac" "tissot" "stick" ]; };
		guitar   = { id = "fuck2-fuck2"; members = [ "aorus" "mac" "loq" "tissot" ]; };
		avatars  = { id = "fuck1-fuck1"; members = [ "aorus" "rodin" "mac" "loq" "tissot" "stick" ]; };
		sync  = { id = "fuck3-fuck3"; members = [ "aorus" "rodin" "mac" "loq" "tissot" "stick" ]; };
		maps     = { id = "uq9w8-ex5kk"; members = [ "aorus" "rodin" "mac" "loq" ]; };
		# Paperless on tissot (hosts/tissot/services/paperless.nix). scans is
		# its inbox: a scan saved on the phone is imported there and then
		# disappears from both ends. paperless-backup is the nightly export.
		scans            = { id = "paperless-scans"; members = [ "rodin" "tissot" ]; };
		paperless-backup = { id = "paperless-backup"; members = [ "tissot" "aorus" ]; };
		# The money ledger behind Fava on tissot (hosts/tissot/services/ledger.nix):
		# a copy off the phone of what was entered by hand.
		ledger           = { id = "ledger"; members = [ "tissot" "aorus" ]; };
	};

	# Every other machine in facts with a syncthing_id.
	peers = lib.filterAttrs
		(name: machine: name != me && machine ? syncthing_id)
		facts.hosts;
in
{
	# Dialed directly over the tailnet when the address is known (phones and
	# the mac fall back to discovery).
	devices = lib.mapAttrs (name: machine: {
		id = machine.syncthing_id;
		addresses =
			lib.optional (machine ? ts_ipv4) "tcp://${machine.ts_ipv4}:22000"
			++ [ "dynamic" ];
	}) peers;

	# Folder name (a key of the topology) -> local path, for the folders this
	# machine carries. Naming one it is not a member of fails the build.
	folders = paths: lib.mapAttrs (name: path:
		assert lib.assertMsg
			(topology ? ${name} && lib.elem me topology.${name}.members)
			"syncthing: ${me} maps the folder '${name}', which it is not a member of (see the topology in modules/system/syncthing/fleet.nix).";
		{
			inherit (topology.${name}) id;
			inherit path;
			label = name;
			devices = lib.filter (member: peers ? ${member}) topology.${name}.members;
		}) paths;
}
