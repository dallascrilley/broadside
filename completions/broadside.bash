# Bash completion for broadside
# Source this file or add to ~/.bash_completion.d/

_broadside() {
  local cur prev words cword
  _init_completion || return

  local commands="launch broadcast dispatch capture status monitor wait recipe plan pipeline aggregate report test metrics inject escalations msg kill cleanup events completion"
  local global_flags="--help --version --verbose --quiet --session --no-color --dry-run --events-off"

  # Find the subcommand position
  local subcmd=""
  local i
  for ((i = 1; i < cword; i++)); do
    case "${words[i]}" in
      -*)  continue ;;
      *)   subcmd="${words[i]}"; break ;;
    esac
  done

  case "$subcmd" in
    launch)
      COMPREPLY=($(compgen -W "--pattern --model --codex --gemini --opencode --panes-only --no-agents --max --no-sync --no-attach --filter-has-file --filter-branch --changed --changed-uncommitted --depth --interactive --dry-run --help" -- "$cur"))
      return
      ;;
    broadcast)
      COMPREPLY=($(compgen -W "--file --template --only-idle --only-dir --panes --retries --yes --dry-run --help" -- "$cur"))
      return
      ;;
    dispatch)
      COMPREPLY=($(compgen -W "--file --json --template --skip-unmatched --yes --help" -- "$cur"))
      return
      ;;
    capture)
      COMPREPLY=($(compgen -W "--output --format --lines --watch --retries --help" -- "$cur"))
      return
      ;;
    status)
      COMPREPLY=($(compgen -W "--json --watch --help" -- "$cur"))
      return
      ;;
    monitor)
      COMPREPLY=($(compgen -W "--help" -- "$cur"))
      return
      ;;
    wait)
      COMPREPLY=($(compgen -W "--timeout --poll --help" -- "$cur"))
      return
      ;;
    recipe)
      local recipe_subcmds="create save run compose list show delete"
      # Check if a recipe subcommand is already present
      local recipe_sub=""
      for ((i = i + 1; i < cword; i++)); do
        case "${words[i]}" in
          create|save|run|compose|list|show|delete) recipe_sub="${words[i]}"; break ;;
        esac
      done
      if [[ -z "$recipe_sub" ]]; then
        COMPREPLY=($(compgen -W "$recipe_subcmds --help" -- "$cur"))
      else
        COMPREPLY=($(compgen -W "--help" -- "$cur"))
      fi
      return
      ;;
    plan)
      local plan_subcmds="run"
      local plan_sub=""
      for ((i = i + 1; i < cword; i++)); do
        case "${words[i]}" in
          run) plan_sub="run"; break ;;
        esac
      done
      if [[ -z "$plan_sub" ]]; then
        COMPREPLY=($(compgen -W "$plan_subcmds --help" -- "$cur"))
      else
        COMPREPLY=($(compgen -W "--file --force --no-prompts --dry-run --help" -- "$cur"))
      fi
      return
      ;;
    pipeline)
      COMPREPLY=($(compgen -W "--prompt --prompt-file --template --aggregate --timeout --output --on-error --retries --keep-session --pattern --model --codex --gemini --opencode --no-attach --yes status --help" -- "$cur"))
      return
      ;;
    aggregate)
      COMPREPLY=($(compgen -W "--format --output --input --dir --json --help" -- "$cur"))
      return
      ;;
    events)
      COMPREPLY=($(compgen -W "--tail --type --since --json --clear --help" -- "$cur"))
      return
      ;;
    report)
      COMPREPLY=($(compgen -W "--input --output --no-open --help" -- "$cur"))
      return
      ;;
    test)
      local test_subcmds="aggregate"
      local test_sub=""
      for ((i = i + 1; i < cword; i++)); do
        case "${words[i]}" in
          aggregate) test_sub="${words[i]}"; break ;;
        esac
      done
      if [[ -z "$test_sub" ]]; then
        COMPREPLY=($(compgen -W "--runner --dir --max --timeout --session --no-attach --help $test_subcmds" -- "$cur"))
      else
        COMPREPLY=($(compgen -W "--run-dir --help" -- "$cur"))
      fi
      return
      ;;
    metrics)
      COMPREPLY=($(compgen -W "--json --last --help" -- "$cur"))
      return
      ;;
    inject)
      COMPREPLY=($(compgen -W "--pane --all --file --text --help" -- "$cur"))
      return
      ;;
    escalations)
      COMPREPLY=($(compgen -W "list show --last --file --help" -- "$cur"))
      return
      ;;
    msg)
      local msg_subcmds="publish subscribe"
      local msg_sub=""
      for ((i = i + 1; i < cword; i++)); do
        case "${words[i]}" in
          publish|subscribe) msg_sub="${words[i]}"; break ;;
        esac
      done
      if [[ -z "$msg_sub" ]]; then
        COMPREPLY=($(compgen -W "$msg_subcmds --help" -- "$cur"))
      else
        COMPREPLY=($(compgen -W "--topic --text --ttl --help" -- "$cur"))
      fi
      return
      ;;
    kill)
      COMPREPLY=($(compgen -W "--yes --dry-run --help" -- "$cur"))
      return
      ;;
    cleanup)
      COMPREPLY=($(compgen -W "--dry-run --force --all --dir --help" -- "$cur"))
      return
      ;;
    completion)
      COMPREPLY=($(compgen -W "bash zsh fish" -- "$cur"))
      return
      ;;
    *)
      ;;
  esac

  # Complete commands or global flags
  if [[ "$cur" == -* ]]; then
    COMPREPLY=($(compgen -W "$global_flags" -- "$cur"))
  else
    COMPREPLY=($(compgen -W "$commands" -- "$cur"))
  fi
}

complete -F _broadside broadside
