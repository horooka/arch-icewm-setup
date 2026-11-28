MESSAGE() {
  zenity --info --text="$1"
}

XTERM() {
  STARTUP_COMMAND="$1" \
    xterm -fullscreen -hold -e zsh -ic \
    'source "$HOME/.config/shsharedfuncs.sh"; eval "$STARTUP_COMMAND"; exec zsh -i'
}

#=================================================
#              WORKFLOW continuation
#=================================================

run_msg_go() {
  output_mod="$(navapp msg-get "$@" 2>&1)"
  rc_mod=$?
  if [[ $rc_mod -ne 1 ]]; then
    MESSAGE "$output_mod"
    # else
    # MESSAGE "ERROR: $output_mod"
    # Do nothing if msg is not presented for dest
  fi
}

run_file_go() {
  output_mod="$(navapp file-get "$@" 2>&1)"
  rc_mod=$?
  if [[ $rc_mod -ne 1 ]]; then
    $EDITOR "$output_mod"
    # else
    # MESSAGE "ERROR: $output_mod"
    # Do nothing if file is not presented for dest
  fi
}

run_go() {
  output_go="$(navapp get "$@" 2>&1)"
  rc_go=$?
  case $rc_go in
  0)
    cd "$output_go"
    return 0
    ;;
  2)
    $EDITOR "$output_go"
    return 0
    ;;
  3)
    MESSAGE "$output_go"
    return $?
    ;;
  4)
    eval $output_go
    return 0
    ;;
  *)
    echo "ERROR: $output_go"
    return $rc_go
    ;;
  esac
}

run_go_filter() {
  output_go_filter="$(navapp get-filter "$@" 2>&1)"
  rc_go_filter=$?
  case $rc_go_filter in
  0)
    cd "$output_go_filter"
    return 0
    ;;
  2)
    $EDITOR "$output_go_filter"
    return 0
    ;;
  3)
    MESSAGE "$output_go_filter"
    return $?
    ;;
  4)
    eval $output_go_filter
    return 0
    ;;
  *)
    echo "ERROR: $output_go_filter"
    return $rc_go_filter
    ;;
  esac
}

nav() {
  if [[ -z $1 ]]; then
    echo "Usage: nav [COMMAND] [ARGS]\n"
    echo "Commands:"
    echo "  list [<group>] [-c|-s]          lists dests"
    echo "  list-filter <cond> [-c|-s]      lists dests satisfying condition"
    echo "  present [<layout>] [--static]   interactive panes from config or provided one (--static prints once)"
    echo "  go <dest> [-c|-s]               cd/display/open/execute depends on dest's dir / msg / file / cmd fields priority"
    echo "  msg <dest> [-c|-s]              performs msg opening on dest"
    echo "  file <dest> [-c|-s]             performs file opening on dest"
    echo "  msg-go <dest> [-c|-s]           displays msg and performs go"
    echo "  file-go <dest> [-c|-s]          displays file and performs go"
    echo "  go-filter <cond> [-c|-s]        performs go on first dest satisfying condition"
    echo "  edit <dest> [-c|-s]             edits a dest line in place (readline, prefilled)"
    echo "  rm <dest> [-f] [-c|-s]          removes a dest (asks for confirmation; -f skips)"
    echo "  add <group> [line]              appends a dest line to the group"
    echo "  edit-group <group>              edits a group body in \$EDITOR"
    echo "  edit-dict                       opens navdict.ini"
    echo "  query <query> [-f]              allows to query the navdict into stdout ([-f] adds the field header)"
    echo "  dates [opts]                    lists dests with dates sorted by date (--upcoming [N], --past, --reverse, --all, --limit N)"
    echo "  dests-list                      emits dests for shell completion (color params, display, value)"
    echo "  <dest>                          gives the resolved target of a dest, preferred over eponymous commands"
    echo ""
    echo "Flags:"
    echo "  -c  reuse the previously compiled filter"
    echo "  -s  compile the filter but do not cache it"
    return 1
  fi

  case $1 in
  present)
    local present_arg="${2:-}"
    local present_static=0
    if [[ "$present_arg" == "--static" ]]; then
      present_static=1
      present_arg=""
    elif [[ -n "$present_arg" && "${3:-}" == "--static" ]]; then
      present_static=1
    fi
    if ((present_static)) || [[ ! -t 0 ]]; then
      if [[ -n "$present_arg" ]]; then
        navapp present "$present_arg" --static
      else
        navapp present --static
      fi
      return $?
    fi
    if [[ -n "$present_arg" ]]; then
      selection="$(navapp present "$present_arg")"
    else
      selection="$(navapp present)"
    fi
    rc=$?
    if ((rc >= 10 && rc <= 14)) && [[ -z "$selection" ]]; then
      echo "Present returned no destination"
      return 1
    fi
    case $rc in
    0)
      return 0
      ;;
    10)
      run_go "$selection"
      ;;
    11)
      run_msg_go "$selection"
      ;;
    12)
      run_file_go "$selection"
      ;;
    13)
      navapp edit "$selection"
      ;;
    14)
      navapp rm "$selection"
      ;;
    *)
      return $rc
      ;;
    esac
    return $?
    ;;
  dests-list)
    navapp dests-list "${@:2}"
    return $?
    ;;
  list | list-filter)
    navapp "${@:1}"
    return $?
    ;;
  startup)
    startup_command="$(navapp get-startup 2>&1)"
    rc=$?
    if [[ $rc -eq 0 ]]; then
      XTERM "$startup_command"
      return 0
    else
      echo "ERROR: "on_startup" setting is not provided"
      return $rc
    fi
    ;;
  go | msg-go | file-go)
    if [[ -z $2 ]]; then
      echo "Usage: $1 <dest>"
      return 1
    fi
    case $1 in
    msg-go)
      run_msg_go "${@:2}"
      ;;
    file-go)
      run_file_go "${@:2}"
      ;;
    esac
    run_go "${@:2}"
    return $?
    ;;
  file | msg)
    if [[ -z $2 ]]; then
      echo "Usage: $1 <dest>"
      return 1
    fi
    case $1 in
    msg)
      run_msg_go "${@:2}"
      ;;
    file)
      run_file_go "${@:2}"
      ;;
    esac
    return $?
    ;;
  go-filter)
    if [[ -z $2 ]]; then
      echo "Usage: go-filter <cond>"
      return 1
    fi
    run_go_filter "${@:2}"
    return $?
    ;;
  add)
    navapp add "${@:2}"
    return $?
    ;;
  rm)
    navapp rm "${@:2}"
    return $?
    ;;
  edit)
    navapp edit "${@:2}"
    return $?
    ;;
  edit-group)
    navapp edit-group "${@:2}"
    return $?
    ;;
  edit-dict)
    $EDITOR ~/.config/navdict.ini
    return 0
    ;;
  query)
    if [[ -z $2 ]]; then
      echo "Usage: query <query>"
      return 1
    fi
    output="$(navapp query "${@:2}" 2>&1)"
    rc=$?
    if [[ $rc -eq 0 ]]; then
      [[ -n "$output" ]] && echo "$output"
      return 0
    else
      echo "ERROR: $output"
      return $rc
    fi
    ;;
  dates)
    navapp dates "${@:2}"
    return $?
    ;;
  esac
  output="$(navapp get "${@:1}" 2>&1)"
  rc=$?
  if [[ $rc -ne 1 ]]; then
    echo "$output"
    return 0
  else
    echo "ERROR: $output"
    return $rc
  fi
}
