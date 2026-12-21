# Services the phone hosts for the network, one file each.
{ ... }:

{
	imports = [
		./pihole.nix
		./ntfy.nix
		./docs.nix
		./wiki.nix
		./paperless.nix
		./receipts.nix
		./ledger.nix
		./mi-unlock.nix
	];
}
