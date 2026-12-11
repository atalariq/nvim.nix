# Public editor profile. Host deployment lives in the private inventory.

default:
    @just --list

fmt:
    stylua config/nvim

test:
    bash tests/test_link.sh

check: test
    nix flake check --no-build --no-update-lock-file --no-write-lock-file

# Link the minimal portable profile into $HOME without Nix.
link:
    ./scripts/link.sh

unlink:
    ./scripts/link.sh --undo

# Build the nvf editor used on Nix hosts, without activating anything.
build:
    nix build .#neovim-full --no-link
