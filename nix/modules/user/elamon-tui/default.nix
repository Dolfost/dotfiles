# elamon-tui: Elamon in a terminal (github.com/Dolfost/elamon-tui), a client
# of elamond like the Android app and the web page: tissot's dashboards (the
# EcoFlow, aorus, Control; hosts/tissot/power/elamon.nix) drawn live, and
# their actions. Wraps the flake's own home-manager module, which only
# installs the package.
#
# The pairing is not managed here. `elamon-tui pair <host>` once per machine,
# with the code of `elamond pair` on tissot, writes the token to
# ~/.config/elamon-tui/machines.json (mode 600); `elamond clients` there shows
# it as an android client of an unknown version until elamond knows the kind.
{ config, lib, inputs, ... }:

{
	imports = [ inputs.elamon-tui.homeManagerModules.default ];

	options.dotfiles.elamon-tui.enable =
		lib.mkEnableOption "elamon-tui, the terminal client for Elamon";

	config = lib.mkIf config.dotfiles.elamon-tui.enable {
		programs.elamon-tui.enable = true;
	};
}
