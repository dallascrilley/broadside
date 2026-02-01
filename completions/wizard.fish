# Fish completion for wizard (tmux-wizard)
# Place in ~/.config/fish/completions/wizard.fish

# Disable file completions by default
complete -c wizard -f

# Global flags
complete -c wizard -n '__fish_use_subcommand' -s h -l help -d 'Show help'
complete -c wizard -n '__fish_use_subcommand' -l version -d 'Show version'
complete -c wizard -n '__fish_use_subcommand' -s v -l verbose -d 'Verbose output'
complete -c wizard -n '__fish_use_subcommand' -s q -l quiet -d 'Suppress non-essential output'
complete -c wizard -n '__fish_use_subcommand' -l session -d 'Target tmux session name' -r
complete -c wizard -n '__fish_use_subcommand' -l no-color -d 'Disable colors'
complete -c wizard -n '__fish_use_subcommand' -l dry-run -d 'Preview without executing'

# Subcommands
complete -c wizard -n '__fish_use_subcommand' -a launch -d 'Spawn a provider in directories'
complete -c wizard -n '__fish_use_subcommand' -a broadcast -d 'Send prompt to all panes'
complete -c wizard -n '__fish_use_subcommand' -a capture -d 'Capture output from all panes'
complete -c wizard -n '__fish_use_subcommand' -a status -d 'Show pane status'
complete -c wizard -n '__fish_use_subcommand' -a monitor -d 'Live dashboard view'
complete -c wizard -n '__fish_use_subcommand' -a wait -d 'Block until all panes are idle'
complete -c wizard -n '__fish_use_subcommand' -a recipe -d 'Manage saved workflows'
complete -c wizard -n '__fish_use_subcommand' -a plan -d 'Run a multi-session plan'
complete -c wizard -n '__fish_use_subcommand' -a aggregate -d 'Combine outputs into summary'
complete -c wizard -n '__fish_use_subcommand' -a report -d 'Generate HTML diff report'
complete -c wizard -n '__fish_use_subcommand' -a kill -d 'Kill the wizard session'
complete -c wizard -n '__fish_use_subcommand' -a cleanup -d 'Remove merged worktrees'
complete -c wizard -n '__fish_use_subcommand' -a completion -d 'Print shell completion script'

# launch
complete -c wizard -n '__fish_seen_subcommand_from launch' -s p -l pattern -d 'Directory pattern' -r
complete -c wizard -n '__fish_seen_subcommand_from launch' -s m -l model -d 'Model name' -r -a 'haiku sonnet opus'
complete -c wizard -n '__fish_seen_subcommand_from launch' -l codex -d 'Use Codex provider'
complete -c wizard -n '__fish_seen_subcommand_from launch' -l gemini -d 'Use Gemini provider'
complete -c wizard -n '__fish_seen_subcommand_from launch' -l opencode -d 'Use OpenCode provider'
complete -c wizard -n '__fish_seen_subcommand_from launch' -l panes-only -d 'Create panes only'
complete -c wizard -n '__fish_seen_subcommand_from launch' -l no-agents -d 'Alias for --panes-only'
complete -c wizard -n '__fish_seen_subcommand_from launch' -l max -d 'Maximum panes' -r
complete -c wizard -n '__fish_seen_subcommand_from launch' -l no-sync -d 'Disable synchronized panes'
complete -c wizard -n '__fish_seen_subcommand_from launch' -l no-attach -d 'Do not attach to session'
complete -c wizard -n '__fish_seen_subcommand_from launch' -l filter-has-file -d 'Only dirs with this file' -r -F
complete -c wizard -n '__fish_seen_subcommand_from launch' -l filter-branch -d 'Only repos on this branch' -r
complete -c wizard -n '__fish_seen_subcommand_from launch' -l dry-run -d 'Preview without executing'
complete -c wizard -n '__fish_seen_subcommand_from launch' -s h -l help -d 'Show help'

# broadcast
complete -c wizard -n '__fish_seen_subcommand_from broadcast' -s f -l file -d 'Read prompt from file' -r -F
complete -c wizard -n '__fish_seen_subcommand_from broadcast' -s y -l yes -d 'Skip confirmation'
complete -c wizard -n '__fish_seen_subcommand_from broadcast' -l dry-run -d 'Preview without executing'
complete -c wizard -n '__fish_seen_subcommand_from broadcast' -s h -l help -d 'Show help'

# capture
complete -c wizard -n '__fish_seen_subcommand_from capture' -s o -l output -d 'Output directory' -r -a '(__fish_complete_directories)'
complete -c wizard -n '__fish_seen_subcommand_from capture' -l format -d 'Output format' -r -a 'text json'
complete -c wizard -n '__fish_seen_subcommand_from capture' -s l -l lines -d 'Scrollback lines' -r
complete -c wizard -n '__fish_seen_subcommand_from capture' -l watch -d 'Continuous capture'
complete -c wizard -n '__fish_seen_subcommand_from capture' -s h -l help -d 'Show help'

# status
complete -c wizard -n '__fish_seen_subcommand_from status' -l json -d 'JSON output'
complete -c wizard -n '__fish_seen_subcommand_from status' -l watch -d 'Live updates'
complete -c wizard -n '__fish_seen_subcommand_from status' -s h -l help -d 'Show help'

# wait
complete -c wizard -n '__fish_seen_subcommand_from wait' -l timeout -d 'Timeout in seconds' -r
complete -c wizard -n '__fish_seen_subcommand_from wait' -s h -l help -d 'Show help'

# recipe
complete -c wizard -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run list show delete' -a create -d 'Create a recipe'
complete -c wizard -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run list show delete' -a save -d 'Save from current session'
complete -c wizard -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run list show delete' -a run -d 'Run a saved recipe'
complete -c wizard -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run list show delete' -a list -d 'List available recipes'
complete -c wizard -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run list show delete' -a show -d 'Show recipe details'
complete -c wizard -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run list show delete' -a delete -d 'Delete a recipe'

# plan
complete -c wizard -n '__fish_seen_subcommand_from plan; and not __fish_seen_subcommand_from run' -a run -d 'Run a plan'
complete -c wizard -n '__fish_seen_subcommand_from plan' -s f -l file -d 'Plan file' -r -F
complete -c wizard -n '__fish_seen_subcommand_from plan' -l force -d 'Kill/recreate existing sessions'
complete -c wizard -n '__fish_seen_subcommand_from plan' -l no-prompts -d 'Skip sending prompts'
complete -c wizard -n '__fish_seen_subcommand_from plan' -l dry-run -d 'Preview without executing'
complete -c wizard -n '__fish_seen_subcommand_from plan' -s h -l help -d 'Show help'

# aggregate
complete -c wizard -n '__fish_seen_subcommand_from aggregate' -l format -d 'Output format' -r -a 'summary diff concat'
complete -c wizard -n '__fish_seen_subcommand_from aggregate' -s o -l output -d 'Output file' -r -F
complete -c wizard -n '__fish_seen_subcommand_from aggregate' -l dir -d 'Input directory' -r -a '(__fish_complete_directories)'
complete -c wizard -n '__fish_seen_subcommand_from aggregate' -l json -d 'JSON output'
complete -c wizard -n '__fish_seen_subcommand_from aggregate' -s h -l help -d 'Show help'

# report
complete -c wizard -n '__fish_seen_subcommand_from report' -s o -l output -d 'Output file' -r -F
complete -c wizard -n '__fish_seen_subcommand_from report' -l no-open -d 'Do not open in browser'
complete -c wizard -n '__fish_seen_subcommand_from report' -s h -l help -d 'Show help'

# kill
complete -c wizard -n '__fish_seen_subcommand_from kill' -s y -l yes -d 'Skip confirmation'
complete -c wizard -n '__fish_seen_subcommand_from kill' -l dry-run -d 'Preview without executing'
complete -c wizard -n '__fish_seen_subcommand_from kill' -s h -l help -d 'Show help'

# cleanup
complete -c wizard -n '__fish_seen_subcommand_from cleanup' -s n -l dry-run -d 'Preview without removing'
complete -c wizard -n '__fish_seen_subcommand_from cleanup' -s f -l force -d 'Remove all worktrees'
complete -c wizard -n '__fish_seen_subcommand_from cleanup' -s a -l all -d 'Also remove empty run dirs'
complete -c wizard -n '__fish_seen_subcommand_from cleanup' -s d -l dir -d 'Worktree root directory' -r -a '(__fish_complete_directories)'
complete -c wizard -n '__fish_seen_subcommand_from cleanup' -s h -l help -d 'Show help'

# completion
complete -c wizard -n '__fish_seen_subcommand_from completion' -a 'bash zsh fish' -d 'Shell type'
