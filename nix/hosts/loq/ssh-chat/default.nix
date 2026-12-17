{ ... }:

{
	imports = [ ../../../modules/system/ssh-chat ];

	dotfiles.ssh-chat = {
		port = 14159;
		# Kyiv time, the system's zone (modules/system/locale).
		timestamp = "time";
		claude = {
			enable = true;
			web = true;
		};
		# This laptop sits in an office: a popup with the message text is readable
		# from behind, and the port is reachable by the whole network.
		notify = "discreet";
		whitelist = [
			# the claude bot, ~/.local/state/lchat-claude/key.pub
			"ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKPMVpN4lygTqz5Z1V7T+UtifJijRb7jcWwFrHcnFbWk lchat-claude"
			# ruslana
			"ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOpqZ9KmYM/9qWtOt2XSJ9GlCy9rw9+owysPrWN21G3m ruslana-lchat"
		];
		admins = [
			"ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIN39JLlSkaHxZ6EjJmxU5NFNGFnDOJnCkQd3ouIWLkwB vladyslav@loq"
		];
	};
}
