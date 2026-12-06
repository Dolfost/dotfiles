So You decided to tinkle with macOS configuration. How brave of You! Good luck
with this rabbithole.

# General
The Mac is a host of the Nix config like the Linux machines:
`nix/hosts/mac`, under [nix-darwin](https://github.com/nix-darwin/nix-darwin).
It brings the command-line tools, the home (shell, nvim, ssh, git, the
agents), the Homebrew packages and the macOS defaults.

On a new Mac, with the repository at `~/dotfiles`:

1. Install Nix with the official installer (not Determinate's: nix-darwin
   manages the Nix daemon itself):

       sh <(curl -L https://nixos.org/nix/install)

2. In a new terminal, the first switch:

       sudo nix --extra-experimental-features 'nix-command flakes' \
         run nix-darwin/nix-darwin-26.05#darwin-rebuild -- switch --flake ~/dotfiles

   The configuration is looked up by hostname, and that is `dmac`
   (`scutil --get LocalHostName`). On a Mac of another name add `#dmac` to
   the flake.

After that:

    sudo darwin-rebuild switch

If the switch stops at a file in `/etc` it did not expect, move the file
aside as the message says and run it again. Files in the home that were in
the way of a link are kept beside it as `<name>.hm-bak`.

### Homebrew
Homebrew is installed by the switch too (nix-homebrew), and what it has
installed is the list in `nix/hosts/mac/homebrew`: every switch installs
what is missing from there and uninstalls what is not in it, so a formula
or cask that should stay goes into that file. Nothing is upgraded by a
switch; that is still `brew upgrade`.

The `Brewfile` in the repository root is the list from before that, for a
Mac without Nix:

    brew bundle install

from the repo root, or specify brewfile
location with `--file`.

### Linux-like keyboard binds
To change input method with `Shift+Command` the Karabiner-Elements can be used.
Also it is used to swap caps lock and escape.

# Specifics
## zathura
With Nix it is nixpkgs' zathura, plugins included (`nix/hosts/mac`), and
there is nothing to set up. It is a command and not an app bundle, so macOS
cannot be told to open PDFs with it. What follows is the Homebrew way, which
can: for a Mac without Nix.

There is no official zathura build for macOS, so you have to use
[homebrew-zathura](https://github.com/homebrew-zathura/homebrew-zathura). 
Note that zathura requires either
`zathura-pdf-mupdf` or `zathura-pdf-poppler` plugin in order to render PDFs.

    brew install zathura-cb zathura-djvu zathura-pdf-mupdf zathura-ps

After installing required plugins run the 

    d=$(brew --prefix zathura)/lib/zathura ; mkdir -p $d ; for n in cb djvu pdf-mupdf pdf-poppler ps ; do p=$(brew --prefix zathura-$n)/lib$n.dylib ; [[ -f $p ]] && ln -s $p $d ; done

to symlink them to the place zathura can find.

But this is not all --- to make the zathura the default pdf viewer OS-wide you have also to 

    curl https://raw.githubusercontent.com/homebrew-zathura/homebrew-zathura/refs/heads/master/convert-into-app.sh | sh

to make it into app bundle. It should be run after installing new plugins
(obiviously).

#### Uninstall 
It can not be uninstalled without uninstalling dependencies first:

    brew uninstall --force zathura-pdf-mupdf
    brew uninstall --ignore-dependencies --force girara
    brew uninstall zathura

## defaults
The macOS defaults are `system.defaults` in `nix/hosts/mac` and are applied
on every switch. Without Nix, `defaults.sh` in the repository root sets the
same ones (and one more for yabai); you can run it as-is to apply all of
them at once.
