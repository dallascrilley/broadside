# Bash completion for wizard (tmux-wizard)
# Source this file or add to ~/.bash_completion.d/

_wizard() {
  local cur prev words cword
  _init_completion || return

  local commands="launch broadcast capture status monitor wait recipe plan aggregate report kill cleanup completion"
  local global_flags="--help --version --verbose --quiet --session --no-color --dry-run"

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
      COMPREPLY=($(compgen -W "--pattern --model --codex --gemini --opencode --panes-only --no-agents --max --no-sync --no-attach --filter-has-file --filter-branch --dry-run --help" -- "$cur"))
      return
      ;;
    broadcast)
      COMPREPLY=($(compgen -W "--file --yes --dry-run --help" -- "$cur"))
      return
      ;;
    capture)
      COMPREPLY=($(compgen -W "--output --format --lines --watch --help" -- "$cur"))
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
      COMPREPLY=($(compgen -W "--timeout --help" -- "$cur"))
      return
      ;;
    recipe)
      local recipe_subcmds="create save run list show delete"
      # Check if a recipe subcommand is already present
      local recipe_sub=""
      for ((i = i + 1; i < cword; i++)); do
        case "${words[i]}" in
          create|save|run|list|show|delete) recipe_sub="${words[i]}"; break ;;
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
    aggregate)
      COMPREPLY=($(compgen -W "--format --output --dir --json --help" -- "$cur"))
      return
      ;;
    report)
      COMPREPLY=($(compgen -W "--output --no-open --help" -- "$cur"))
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

complete -F _wizard wizard
