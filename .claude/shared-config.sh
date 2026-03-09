#!/bin/bash
# Shared visual constants for statusline scripts.
# Source this file: source "$HOME/.claude/shared-config.sh"

# Retro Legends palette (ANSI truecolor, ANSI C quoting)
C_RED=$'\e[38;2;222;84;84m'
C_YELLOW=$'\e[38;2;247;191;43m'
C_GREEN=$'\e[38;2;69;235;69m'
C_GRAY=$'\e[38;2;76;89;76m'
C_CYAN=$'\e[38;2;64;217;230m'
C_BLUE=$'\e[38;2;64;102;242m'
C_PURPLE=$'\e[38;2;191;76;242m'
C_RESET=$'\e[0m'

# Shared thresholds
THRESHOLD_RED=80
THRESHOLD_YELLOW=60
BAR_WIDTH=10
