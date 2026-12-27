#!/bin/bash
# -*- coding: utf-8, tab-width: 2 -*-


function rmssi_cli_init () {
  export LANG{,UAGE}=en_US.UTF-8  # make error messages search engine-friendly
  set -o errexit -o pipefail
  trap 'echo T: "Failed at $BASH_SOURCE line $LINENO: $BASH_COMMAND" >&2' ERR
  local PROG_NAME='ersatz-readme-ssi'
  TRACE=": $PROG_NAME: "

  [ "$#" == 0 ] || return 4$(
    echo E$TRACE "No CLI arguments supported, but got $#." >&2)

  exec <README.md
  local OUTPUT=()
  local TMPF="tmp.README.new-$EPOCHSECONDS-$$.md"
  exec 6>"$TMPF"
  local BUF= LNUM=0 TRACE=
  while rmssi_read_next_line BUF; do rmssi_default_state_line; done
  exec 6<&-
  exec </dev/null
  mv --no-target-directory -- "$TMPF" README.md
}


function rmssi_read_next_line () {
  [ "$1" == BUF ] || local BUF=
  eval "$1="
  IFS= read -rs BUF || return $?
  BUF="${BUF%$'\r'}"
  (( LNUM += 1 ))
  TRACE=": $PROG_NAME: line $LNUM:"
  [ "$1" == BUF ] || eval "$1"'="$BUF"'
}


function rmssi_default_state_line () {
  echo "$BUF" >&6
  case "$BUF" in
    '<!--#'*' -->' ) BUF="${BUF#'<!--#'}"; BUF="${BUF%' -->'}";;
    *'<!--#'* ) echo W$TRACE 'Stray command start!' >&2; return 0;;
    * ) return 0;;
  esac
  local CMD_NAME="${BUF%%[^a-z]*}"
  BUF="${BUF:${#CMD_NAME}}"
  local BAD="$BUF"
  BAD="${BAD//$'\x22'/}"
  BAD="${BAD//[A-Za-z0-9._ =-]}"
  [ -z "$BAD" ] || return 4$(
    echo E$TRACE "Unsupported characters in command arguments: $BAD" >&2)
  local CMD_ARGS=
  local RGX=' *([a-z]+)="([^"]*)"'
  while [[ "$BUF" =~ $RGX ]]; do
    CMD_ARGS+=" [${BASH_REMATCH[1]}]='${BASH_REMATCH[2]}'"
    BUF="${BUF:${#BASH_REMATCH[0]}}"
  done
  local TRACE="$TRACE command $CMD_NAME:"
  # echo D$TRACE $FUNCNAME: "cmd args:$CMD_ARGS"
  unset BAD RGX
  rmssi_start_"${CMD_NAME:-E_EMPTY_COMMAND_NAME}"
}


function rmssi_start_echo () {
  local -A "CMD_DICT=($CMD_ARGS)"

  local SRC="${CMD_DICT[json]}"
  unset CMD_DICT[json]
  [ -f "$SRC" ] || return 4$(
    echo E$TRACE "JSON input file is not a regular file: SRC" >&2)
  local KEY=".${CMD_DICT[key]}"
  unset CMD_DICT[key]
  local VAL="$(jq --raw-output --compact-output "$KEY" -- "$SRC")"
  [ -n "$VAL" ] || echo W$TRACE "Empty value for $KEY." >&2
  echo "$VAL" | fmt --width=78 >&6

  local KEY="${CMD_DICT[underline]}"
  unset CMD_DICT[underline]
  VAL="${VAL//[^x]/x}"
  [ -z "$KEY" ] || echo "${VAL//x/$KEY}" >&6

  local END='<!--/#echo -->'
  echo "$END" >&6

  KEY="${!CMD_DICT[*]}"
  [ -z "$KEY" ] || return 4$(echo E$TRACE "Unsupported options: $KEY" >&2)

  local DEL=
  for BUF in $(seq 5); do
    rmssi_read_next_line BUF || break
    [ "$BUF" != "$END" ] || return 0
    DEL+="$BUF"$'\n'
  done
  echo -n "$DEL" >&6
  echo E$TRACE "Missing echo end mark!" >&2
  return 4
}


function rmssi_start_toc () {
  case "$CMD_ARGS" in
    " [stop]='scan'" ) ;;
    * )
      echo E$TRACE "No TOC support in this version.$CMD_ARGS" >&2
      return 4;;
  esac
}










rmssi_cli_init "$@"; exit $?
