{ pkgs, config, ... }:

let
	inherit (pkgs.stdenv) isDarwin;
in
{
	imports = [ ../../modules/user ];

	home.username = "vladyslav";
	home.homeDirectory = (if isDarwin then "/Users" else "/home") + "/${config.home.username}";

	home.packages = with pkgs; [
		tree
		lua-language-server
	];

	programs.git = {
		enable = true;
		# Credentials go to the keyring: libsecret on Linux, the login keychain
		# on the Mac (nixpkgs' git has that helper built in there).
		package = if isDarwin then pkgs.git else pkgs.git.override { withLibsecret = true; };
		ignores = [ "*~" ".direnv/" ];
		settings = {
			credential.helper = if isDarwin then "osxkeychain" else "libsecret";
			user.name = "Vladyslav Rehan";
			user.email = "rehanvladyslav@gmail.com";
			alias = {
				s = "status --short --branch";
				l = "log --oneline --graph --decorate";
				d = "diff";
			};
			init.defaultBranch = "main";
			push.autoSetupRemote = true;
			pull.rebase = true;
			rebase.autoStash = true;
			diff.algorithm = "histogram";
			core.editor = "nvim";
		};
	};

	home.stateVersion = "26.05"; # DO NOT CHANGE
}
