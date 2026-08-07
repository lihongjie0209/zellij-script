#!/usr/bin/env zsh

_zellij_tab_name_log() {
  [[ ${ZELLIJ_TAB_NAME_DEBUG:-0} == 1 ]] || return 0

  local log_file=${ZELLIJ_TAB_NAME_LOG_FILE:-${XDG_STATE_HOME:-$HOME/.local/state}/zellij-tab-name/debug.log}
  command mkdir -p "${log_file:h}" 2>/dev/null || return 0

  local timestamp
  zmodload zsh/datetime 2>/dev/null
  if (( $+builtins[strftime] )); then
    strftime -s timestamp '%Y-%m-%dT%H:%M:%S%z' $EPOCHSECONDS
  else
    timestamp=unknown-time
  fi
  printf '%s pid=%d session=%q pane=%q %s\n' \
    "$timestamp" $$ "${ZELLIJ_SESSION_NAME:-unknown}" \
    "${ZELLIJ_PANE_ID:-unknown}" "$*" >>| "$log_file" 2>/dev/null
}

# Rename the active Zellij tab from the current directory and Git ref.
zellij_tab_name_update() {
  # Outside Zellij there is no tab to rename. Keeping this a no-op makes the
  # hook safe in terminals that share the same shell configuration.
  [[ -n ${ZELLIJ_SESSION_NAME:-} || -n ${ZELLIJ:-} ]] || return 0
  (( $+commands[zellij] )) || return 0

  local directory=${PWD:t}
  [[ -n $directory ]] || directory=/

  local ref=''
  _zellij_tab_name_log "event=start cwd=${(q)PWD}"

  if command git -C "$PWD" rev-parse --is-inside-work-tree </dev/null >/dev/null 2>&1; then
    # An attached HEAD is best represented by its branch. For a detached HEAD,
    # prefer an exact tag and finally fall back to the abbreviated commit ID.
    ref=$(command git -C "$PWD" symbolic-ref --quiet --short HEAD </dev/null 2>/dev/null) ||
      ref=$(command git -C "$PWD" describe --tags --exact-match HEAD </dev/null 2>/dev/null) ||
      ref=$(command git -C "$PWD" rev-parse --short HEAD </dev/null 2>/dev/null) ||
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
  if ! panes=$(command zellij action list-panes --tab </dev/null 2>/dev/null); then
    _zellij_tab_name_log "event=error operation=list-panes"
    return 0
  fi

  local line
  while IFS= read -r line; do
    if [[ $line == *"  $pane_key  terminal  "* ]]; then
      tab_id=${line%%  *}
      break
    fi
  done <<< "$panes"

  if [[ -z $tab_id ]]; then
    _zellij_tab_name_log "event=error operation=resolve-tab"
    return 0
  fi

  if ! tabs=$(command zellij action list-tabs </dev/null 2>/dev/null); then
    _zellij_tab_name_log "event=error operation=list-tabs tab_id=$tab_id"
    return 0
  fi
  while IFS= read -r line; do
    if [[ $line == "$tab_id  "* ]]; then
      current_name=${line#"$tab_id  "}
      current_name=${current_name#*  }
      break
    fi
  done <<< "$tabs"

  if [[ $current_name == $tab_name ]]; then
    _zellij_tab_name_log "event=noop tab_id=$tab_id name=${(q)tab_name}"
    return 0
  fi
  # Unlike the interactive rename action, this operation directly replaces
  # the name and remains safe when prompt hooks run concurrently.
  if command zellij action rename-tab-by-id "$tab_id" "$tab_name" </dev/null >/dev/null 2>&1; then
    _zellij_tab_name_log \
      "event=renamed tab_id=$tab_id old=${(q)current_name} new=${(q)tab_name}"
  else
    _zellij_tab_name_log "event=error operation=rename tab_id=$tab_id"
  fi
}

# Never let the foreground prompt hook own terminal input while it performs
# Zellij CLI operations. The subshell captures PWD and pane environment at the
# time it is scheduled, and &! prevents job-control messages at the prompt.
zellij_tab_name_schedule_update() {
  zellij_tab_name_update </dev/null &!
}

if [[ ${ZSH_EVAL_CONTEXT:-} == *:file ]]; then
  # Sourced from .zshrc: schedule one isolated update before every prompt.
  autoload -Uz add-zsh-hook
  add-zsh-hook -d chpwd zellij_tab_name_update 2>/dev/null
  add-zsh-hook -d precmd zellij_tab_name_update 2>/dev/null
  add-zsh-hook -d precmd zellij_tab_name_schedule_update 2>/dev/null
  add-zsh-hook precmd zellij_tab_name_schedule_update
else
  zellij_tab_name_update
fi
