#compdef broadside
# Zsh completion for broadside
# Place in $fpath or source directly

_broadside() {
  local -a commands
  commands=(
    'launch:Spawn a provider in directories'
    'broadcast:Send prompt to all panes'
    'dispatch:Send unique prompts to each pane'
    'capture:Capture output from all panes'
    'status:Show pane status (idle/busy)'
    'monitor:Live dashboard view of all panes'
    'wait:Block until all panes are idle'
    'recipe:Manage saved workflows'
    'plan:Run a multi-session plan (JSON)'
    'pipeline:Run launch->broadcast->wait->capture->aggregate'
    'aggregate:Combine outputs into summary'
    'report:Generate HTML diff report'
    'test:Run test suites in parallel'
    'metrics:Show metrics and history'
    'inject:Send context to panes'
    'escalations:List/view escalated errors'
    'msg:Publish/subscribe messages'
    'kill:Kill the broadside session'
    'cleanup:Remove merged worktrees and branches'
    'events:View structured event log'
    'completion:Print shell completion script'
  )

  _arguments -C \
    '(-h --help)'{-h,--help}'[Show help]' \
    '--version[Show version]' \
    '(-v --verbose)'{-v,--verbose}'[Verbose output]' \
    '(-q --quiet)'{-q,--quiet}'[Suppress non-essential output]' \
    '--session[Target tmux session name]:session:' \
    '--no-color[Disable colors]' \
    '--dry-run[Preview without executing]' \
    '--events-off[Disable event logging]' \
    '1:command:->cmds' \
    '*::arg:->args'

  case $state in
    cmds)
      _describe -t commands 'broadside commands' commands
      ;;
    args)
      case $words[1] in
        launch)
          _arguments \
            '(-p --pattern)'{-p,--pattern}'[Directory pattern]:pattern:' \
            '(-m --model)'{-m,--model}'[Model name]:model:(haiku sonnet opus)' \
            '--codex[Use Codex provider]' \
            '--gemini[Use Gemini provider]' \
            '--opencode[Use OpenCode provider]' \
            '--panes-only[Create panes only (no agents)]' \
            '--no-agents[Alias for --panes-only]' \
            '--max[Maximum panes]:count:' \
            '--no-sync[Disable synchronized panes]' \
            '--no-attach[Do not attach to session]' \
            '*--filter-has-file[Only dirs with this file]:file:_files' \
            '*--filter-branch[Only repos on this branch]:branch:' \
            '--changed=[Only dirs with changes vs base branch]:branch:' \
            '--changed-uncommitted[Only dirs with uncommitted changes]' \
            '--depth[Directory depth for --changed mapping]:depth:' \
            '(-i --interactive)'{-i,--interactive}'[Select directories via TUI checklist]' \
            '--dry-run[Preview without executing]' \
            '(-h --help)'{-h,--help}'[Show help]' \
            '1:directory:_directories'
          ;;
        broadcast)
          _arguments \
            '(-f --file)'{-f,--file}'[Read prompt from file]:file:_files' \
            '(-t --template)'{-t,--template}'[Enable template variable expansion]' \
            '--only-idle[Only send to idle panes]' \
            '--only-dir[Only send to panes matching glob]:pattern:' \
            '--panes[Only send to specific pane indices]:indices:' \
            '--retries[Retry failed sends up to n times]:count:' \
            '(-y --yes)'{-y,--yes}'[Skip confirmation]' \
            '--dry-run[Preview without executing]' \
            '(-h --help)'{-h,--help}'[Show help]' \
            '1:prompt:'
          ;;
        dispatch)
          _arguments \
            '--file[Prompts file (line N = pane N)]:file:_files' \
            '--json[JSON map file (dir -> prompt)]:file:_files -g "*.json"' \
            '--template[Expand template variables]' \
            '--skip-unmatched[Skip panes without matching prompt]' \
            '(-y --yes)'{-y,--yes}'[Skip confirmation]' \
            '(-h --help)'{-h,--help}'[Show help]'
          ;;
        capture)
          _arguments \
            '(-o --output)'{-o,--output}'[Output directory]:dir:_directories' \
            '--format[Output format]:format:(text json)' \
            '(-l --lines)'{-l,--lines}'[Scrollback lines]:lines:' \
            '--watch[Continuous capture]' \
            '--retries[Retry failed captures up to n times]:count:' \
            '(-h --help)'{-h,--help}'[Show help]'
          ;;
        status)
          _arguments \
            '--json[JSON output]' \
            '--watch[Live updates]' \
            '(-h --help)'{-h,--help}'[Show help]'
          ;;
        wait)
          _arguments \
            '(-t --timeout)'{-t,--timeout}'[Timeout in seconds]:seconds:' \
            '--poll[Poll interval in seconds]:seconds:' \
            '(-h --help)'{-h,--help}'[Show help]'
          ;;
        recipe)
          local -a recipe_cmds
          recipe_cmds=(
            'create:Create a recipe interactively'
            'save:Save a recipe from current session'
            'run:Run a saved recipe'
            'compose:Compose recipes into a sequence'
            'list:List available recipes'
            'show:Show recipe details'
            'delete:Delete a recipe'
          )
          _arguments \
            '(-h --help)'{-h,--help}'[Show help]' \
            '1:subcommand:->recipe_cmds'
          case $state in
            recipe_cmds)
              _describe -t recipe_cmds 'recipe commands' recipe_cmds
              ;;
          esac
          ;;
        plan)
          _arguments \
            '(-h --help)'{-h,--help}'[Show help]' \
            '1:subcommand:(run)' \
            '(-f --file)'{-f,--file}'[Plan file]:file:_files -g "*.json"' \
            '--force[Kill/recreate existing sessions]' \
            '--no-prompts[Skip sending prompts]' \
            '--dry-run[Preview without executing]'
          ;;
        pipeline)
          _arguments \
            '1:subcommand:(status)' \
            '--prompt[Prompt to broadcast]:prompt:' \
            '--prompt-file[Read prompt from file]:file:_files' \
            '--template[Expand template variables]' \
            '--aggregate[Aggregate format]:format:(summary diff concat)' \
            '--timeout[Max seconds to wait]:seconds:' \
            '--output[Capture output directory]:dir:_directories' \
            '--on-error[Error handling mode]:mode:(abort continue)' \
            '--retries[Retry failed pane operations up to n times]:count:' \
            '--keep-session[Keep session after pipeline]' \
            '(-p --pattern)'{-p,--pattern}'[Directory pattern]:pattern:' \
            '(-m --model)'{-m,--model}'[Model name]:model:(haiku sonnet opus)' \
            '--codex[Use Codex provider]' \
            '--gemini[Use Gemini provider]' \
            '--opencode[Use OpenCode provider]' \
            '--no-attach[Do not attach to session]' \
            '(-y --yes)'{-y,--yes}'[Skip confirmation]' \
            '(-h --help)'{-h,--help}'[Show help]' \
            '*:directory:_directories'
          ;;
        aggregate)
          _arguments \
            '--format[Output format]:format:(summary diff concat)' \
            '(-o --output)'{-o,--output}'[Output file]:file:_files' \
            '--input[Input directory]:dir:_directories' \
            '--dir[Input directory]:dir:_directories' \
            '--json[JSON output]' \
            '(-h --help)'{-h,--help}'[Show help]'
          ;;
        report)
          _arguments \
            '(-i --input)'{-i,--input}'[Saved capture directory]:directory:_files -/' \
            '(-o --output)'{-o,--output}'[Output file]:file:_files' \
            '--no-open[Do not open in browser]' \
            '(-h --help)'{-h,--help}'[Show help]'
          ;;
        test)
          _arguments \
            '(-h --help)'{-h,--help}'[Show help]' \
            '1:subcommand:(aggregate)' \
            '--runner[Runner name]:runner:(jest pytest go)' \
            '--dir[Project directory]:dir:_directories' \
            '--max[Max panes]:count:' \
            '--timeout[Timeout seconds]:seconds:' \
            '--session[Session name]:session:' \
            '--no-attach[Do not attach]' \
            '--run-dir[Run directory]:dir:_directories'
          ;;
        metrics)
          _arguments \
            '(-h --help)'{-h,--help}'[Show help]' \
            '--json[Output raw metrics JSON]' \
            '--last[Show last N recipe runs]:count:'
          ;;
        inject)
          _arguments \
            '(-h --help)'{-h,--help}'[Show help]' \
            '--pane[Target pane index]:index:' \
            '--all[Send to all panes]' \
            '--file[Read context from file]:file:_files' \
            '--text[Context text]:text:'
          ;;
        escalations)
          _arguments \
            '(-h --help)'{-h,--help}'[Show help]' \
            '1:subcommand:(list show)' \
            '--last[Limit list to N entries]:count:' \
            '--file[Escalation file]:file:_files'
          ;;
        msg)
          _arguments \
            '(-h --help)'{-h,--help}'[Show help]' \
            '1:subcommand:(publish subscribe)' \
            '--topic[Topic name]:topic:(discoveries errors requests completions)' \
            '--text[Message text]:text:' \
            '--ttl[Override TTL in seconds]:seconds:'
          ;;
        kill)
          _arguments \
            '(-y --yes)'{-y,--yes}'[Skip confirmation]' \
            '--dry-run[Preview without executing]' \
            '(-h --help)'{-h,--help}'[Show help]'
          ;;
        cleanup)
          _arguments \
            '(-n --dry-run)'{-n,--dry-run}'[Preview without removing]' \
            '(-f --force)'{-f,--force}'[Remove all worktrees]' \
            '(-a --all)'{-a,--all}'[Also remove empty run directories]' \
            '(-d --dir)'{-d,--dir}'[Worktree root directory]:dir:_directories' \
            '(-h --help)'{-h,--help}'[Show help]'
          ;;
        events)
          _arguments \
            '--tail[Show last N events]:count:' \
            '--type[Filter by event type]:type:(session.created session.killed broadcast.sent capture.completed aggregate.completed pane.all_idle dispatch.sent pipeline.started pipeline.completed pane.operation.retry pane.operation.failed)' \
            '--since[Show events after timestamp]:timestamp:' \
            '--json[Raw JSONL output]' \
            '--clear[Clear the event log]' \
            '(-h --help)'{-h,--help}'[Show help]'
          ;;
        completion)
          _arguments '1:shell:(bash zsh fish)'
          ;;
      esac
      ;;
  esac
}

_broadside "$@"
