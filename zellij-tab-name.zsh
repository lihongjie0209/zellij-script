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
  command zellij action rename-tab "$tab_name" >/dev/null 2>&1
}

if [[ ${ZSH_EVAL_CONTEXT:-} == *:file ]]; then
  # Sourced from .zshrc: refresh after cd and before every prompt. The precmd
  # hook also notices branch changes that happen without changing directory.
  autoload -Uz add-zsh-hook
  add-zsh-hook -d chpwd zellij_tab_name_update 2>/dev/null
  add-zsh-hook -d precmd zellij_tab_name_update 2>/dev/null
  add-zsh-hook chpwd zellij_tab_name_update
  add-zsh-hook precmd zellij_tab_name_update
  zellij_tab_name_update
else
  zellij_tab_name_update
fi
