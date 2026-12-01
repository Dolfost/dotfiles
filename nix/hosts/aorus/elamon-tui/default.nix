# The Elamon terminal client (modules/user/elamon-tui) for tissot's elamond.
# Paired once by hand: `elamond pair` on tissot, `elamon-tui pair
# tissot.<tailnet>` here.
{ config, ... }: {
	home-manager.users.${config.dotfiles.user}.dotfiles.elamon-tui.enable = true;
}
