# Receipts (modules/user/receipts): the `receipts` command, to look at and
# correct what Claude filed in Paperless and to ask what a month cost. The
# filing itself runs on tissot (hosts/tissot/services/receipts.nix).
{ config, ... }:

{
	home-manager.users.${config.dotfiles.user}.dotfiles.receipts.enable = true;
}
