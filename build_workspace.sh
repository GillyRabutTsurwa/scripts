#!/bin/bash

SESSION="${1:-su}"
HELPER_FILE="$(find "$HOME/.scripts" -type f -name "helpers.sh" 2> /dev/null)"
HELPER_FILE_SYMLINK="$(find /usr/local/bin/ -type l -name "helpers" 2> /dev/null)"
# shellcheck disable=SC1090
source "$HELPER_FILE_SYMLINK" || source "$HELPER_FILE"
# 1. créer la séance et ses fenêtres avec le variable
tmux new-session -d -s "$SESSION" -n "code"
tmux send-keys -t "${SESSION}:code" "z $SESSION && nvim ." Enter
tmux new-window -t "$SESSION" -n "servers"
tmux send-keys -t "${SESSION}:servers" "z $SESSION && ncdu" Enter
tmux new-window -t "$SESSION" -n "command-centre"
tmux send-keys -t "${SESSION}:command-centre" "z $SESSION && eza --long --icons" Enter
# 2. faire passer le variable à AppleScript (macOS only)
if command -v kitty; then
  echo "Launching Kitty..."
  kitty --detach tmux attach-session -t "$SESSION"
else
  if uname -a | grep --quiet "Darwin"; then
    echo "Detected MacOS"
    echo "Launching iTerm..."
    osascript -e "tell application \"iTerm\" to create window with default profile" -e "tell application \"iTerm\" to tell current session of current window to write text \"tmux attach-session -t '$SESSION'\""
  elif uname -a | grep --quiet "Linux"; then
    echo "Detected a Linux OS"
    echo "Launching Gnome Terminal..."
    gnome-terminal -- tmux attach-session -t "$SESSION"
  else
    fail "This script works on a MacOS only... or you're using Windows"
  fi
fi
