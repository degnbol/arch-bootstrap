#!/usr/bin/env zsh
# First login after live.sh: make an ssh key, log in to GitHub, clone the
# private dotfiles, then run their setup.
# Usage: login.sh
set -euo pipefail
ping -c 1 github.com > /dev/null

# Nothing may write ~/.config before the dotfiles link it, so gh keeps this
# login in a folder of its own, deleted after the clone.
export GH_CONFIG_DIR=$(mktemp -d)
trap 'rm -r $GH_CONFIG_DIR' EXIT

[[ -e ~/.ssh/id_ed25519 ]] || ssh-keygen -t ed25519 -C "$USER@$(cat /etc/hostname)"
# Prints a code to enter at github.com/login/device, e.g. on a phone, and
# offers to upload the ssh key.
gh auth login --hostname github.com --git-protocol ssh --web
[[ -d ~/dotfiles ]] || gh repo clone degnbol/dotfiles ~/dotfiles

~/dotfiles/hosts/arch/install/user.sh
