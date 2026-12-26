# SPDX-License-Identifier: GPL-3.0-or-later
# UrsaOS Fish defaults

# Keep interactive terminals quiet; the desktop already provides the UrsaOS
# welcome experience.
set -g fish_greeting
set -gx SHELL /usr/bin/fish

# Show the UrsaOS identity and a compact system overview once when a new
# interactive shell starts. Non-interactive commands and scripts remain quiet.
if status is-interactive; and type -q fastfetch
    fastfetch
end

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
