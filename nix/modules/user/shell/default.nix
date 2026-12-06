# Shell and editor config links. Always on - every account that gets a home
# gets a shell.
{ config, lib, pkgs, inputs, ... }:

let
	link = config.lib.dotfiles.link;
	unstable = import inputs.nixpkgs-unstable {
		system = pkgs.stdenv.hostPlatform.system;
	};
	# nvim-treesitter with every grammar and its queries from nixpkgs, flattened
	# into one plugin dir (lua/, parser/*.so, queries/*). lazy.nvim uses it as
	# the plugin when the link exists - see nvim/lua/plugins/treesitter.lua.
	treesitter = pkgs.vimPlugins.nvim-treesitter.withAllGrammars;
	treesitterPack = pkgs.symlinkJoin {
		name = "nvim-treesitter-with-grammars";
		paths = [ treesitter ] ++ treesitter.dependencies;
	};
in
{
	# The zsh config loads sheldon, so it travels with the links.
	home.packages = with pkgs; [
		sheldon unstable.zellij neovim
	];

	programs.direnv = {
		enable = true;
		nix-direnv.enable = true;
	};

	# Linux only: the Mac has no systemd user manager, and zj is a plain
	# attach there.
	systemd.user.services = lib.mkIf pkgs.stdenv.isLinux {
		"zellij@" = {
			Unit = {
				Description = "Zellij session %i";
				After = [ "graphical-session.target" ];
			};
			Service = {
				Type = "forking";
				Environment = [ "TERM=xterm-256color" "COLORTERM=truecolor" ];
				ExecStart = "${unstable.zellij}/bin/zellij attach --create-background %i";
				ExecStop = "-${unstable.zellij}/bin/zellij kill-session %i";
			};
		};
	};

	home.file = {
		# zj: attach to a zellij session served by zellij@.service above.
		".local/bin/zj" = link "bin/zj";
		".zshrc" = link "zsh/zshrc";
		".zprofile" = link "zsh/zprofile";
		".tmux.conf" = link "tmux/tmux.conf";
		".tmate.conf" = link "tmux/tmate.conf";
	};

	xdg.dataFile."nvim/nix/nvim-treesitter".source = treesitterPack;

	xdg.configFile = {
		"zsh" = link "zsh/zsh";
		"sheldon" = link "zsh/sheldon";
		"nvim" = link "nvim";
		"zellij" = link "zellij";
	};
}
