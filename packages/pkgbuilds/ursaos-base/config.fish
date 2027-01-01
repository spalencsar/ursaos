# SPDX-License-Identifier: GPL-3.0-or-later
# UrsaOS Fish defaults

# Keep interactive terminals quiet; the desktop already provides the UrsaOS
# welcome experience.
set -g fish_greeting
set -gx SHELL /usr/bin/fish

# Include user-local binaries (npm --prefix ~/.local, pip --user, etc.)
if test -d "$HOME/.local/bin"
    fish_add_path -g "$HOME/.local/bin"
end

# Keep world-writable dirs (e.g. NFS mounts) readable without harsh solid backgrounds.
set -gx LS_COLORS (string join ':' -- $LS_COLORS 'ow=01;34' 'tw=01;34' 'st=01;34')

# Official Arch command-not-found integration. pkgfile-update.timer keeps its
# database current on installed systems.
if status is-interactive; and test -r /usr/share/doc/pkgfile/command-not-found.fish
    source /usr/share/doc/pkgfile/command-not-found.fish
end

# Use the packaged Starship prompt for every interactive Fish shell.
if status is-interactive; and type -q starship
    starship init fish | source
end

# Interactive quality-of-life default. Fish abbreviations visibly expand on
# the command line, while /usr/bin/cat remains unchanged for scripts.
if status is-interactive; and type -q bat
    abbr --add cat 'bat --style header,snip,changes'
end
