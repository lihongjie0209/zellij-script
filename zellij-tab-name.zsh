#!/usr/bin/env zsh

# Rename the active Zellij tab from the current directory and Git ref.
zellij_tab_name_update() {
  # Outside Zellij there is no tab to rename. Keeping this a no-op makes the
  # hook safe in terminals that share the same shell configuration.
  [[ -n ${ZELLIJ_SESSION_NAME:-} || -n ${ZELLIJ:-} ]] || return 0
  (( $+commands[zellij] )) || return 0

  local directory=${PWD:t}
  [[ -n $directory ]] || directory=/

  local ref=''
  if command git -C "$PWD" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    # An attached HEAD is best represented by its branch. For a detached HEAD,
    # prefer an exact tag and finally fall back to the abbreviated commit ID.
    ref=$(command git -C "$PWD" symbolic-ref --quiet --short HEAD 2>/dev/null) ||
      ref=$(command git -C "$PWD" describe --tags --exact-match HEAD 2>/dev/null) ||
      ref=$(command git -C "$PWD" rev-parse --short HEAD 2>/dev/null) ||
      ref=''
  fi

  local tab_name=$directory
  [[ -n $ref ]] && tab_name+=" [$ref]"

  # Do not allow unusual refs or directory names to inject line breaks.
  tab_name=${tab_name//$'\n'/ }
  tab_name=${tab_name//$'\r'/ }

  # Resolve this shell's pane to a stable tab ID. `current-tab-info` describes
  # the client's focused tab, which can differ when this hook runs in a
  # background pane.
  [[ -n ${ZELLIJ_PANE_ID:-} ]] || return 0
  local pane_key="terminal_${ZELLIJ_PANE_ID}"
  local panes tabs tab_id='' current_name=''
  panes=$(command zellij action list-panes --tab 2>/dev/null) || return 0

  local line
  while IFS= read -r line; do
    if [[ $line == *"  $pane_key  terminal  "* ]]; then
      tab_id=${line%%  *}
      break
    fi
  done <<< "$panes"

  [[ -n $tab_id ]] || return 0

  tabs=$(command zellij action list-tabs 2>/dev/null) || return 0
  while IFS= read -r line; do
    if [[ $line == "$tab_id  "* ]]; then
      current_name=${line#"$tab_id  "}
      current_name=${current_name#*  }
      break
    fi
  done <<< "$tabs"

  [[ $current_name == $tab_name ]] && return 0
  # Unlike the interactive rename action, this operation directly replaces
  # the name and remains safe when prompt hooks run concurrently.
  command zellij action rename-tab-by-id "$tab_id" "$tab_name" >/dev/null 2>&1
}

if [[ ${ZSH_EVAL_CONTEXT:-} == *:file ]]; then
  # Sourced from .zshrc: refresh before every prompt. This covers directory and
  # branch changes without firing twice for a single `cd` command.
  autoload -Uz add-zsh-hook
  add-zsh-hook -d chpwd zellij_tab_name_update 2>/dev/null
  add-zsh-hook -d precmd zellij_tab_name_update 2>/dev/null
  add-zsh-hook precmd zellij_tab_name_update
  zellij_tab_name_update
else
  zellij_tab_name_update
fi
