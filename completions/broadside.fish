# Fish completion for broadside
# Place in ~/.config/fish/completions/broadside.fish

# Disable file completions by default
complete -c broadside -f

# Global flags
complete -c broadside -n '__fish_use_subcommand' -s h -l help -d 'Show help'
complete -c broadside -n '__fish_use_subcommand' -l version -d 'Show version'
complete -c broadside -n '__fish_use_subcommand' -s v -l verbose -d 'Verbose output'
complete -c broadside -n '__fish_use_subcommand' -s q -l quiet -d 'Suppress non-essential output'
complete -c broadside -n '__fish_use_subcommand' -l session -d 'Target tmux session name' -r
complete -c broadside -n '__fish_use_subcommand' -l no-color -d 'Disable colors'
complete -c broadside -n '__fish_use_subcommand' -l dry-run -d 'Preview without executing'
complete -c broadside -n '__fish_use_subcommand' -l events-off -d 'Disable event logging'

# Subcommands
complete -c broadside -n '__fish_use_subcommand' -a launch -d 'Spawn a provider in directories'
complete -c broadside -n '__fish_use_subcommand' -a broadcast -d 'Send prompt to all panes'
complete -c broadside -n '__fish_use_subcommand' -a dispatch -d 'Send unique prompts to each pane'
complete -c broadside -n '__fish_use_subcommand' -a capture -d 'Capture output from all panes'
complete -c broadside -n '__fish_use_subcommand' -a status -d 'Show pane status'
complete -c broadside -n '__fish_use_subcommand' -a monitor -d 'Live dashboard view'
complete -c broadside -n '__fish_use_subcommand' -a wait -d 'Block until all panes are idle'
complete -c broadside -n '__fish_use_subcommand' -a recipe -d 'Manage saved workflows'
complete -c broadside -n '__fish_use_subcommand' -a plan -d 'Run a multi-session plan'
complete -c broadside -n '__fish_use_subcommand' -a pipeline -d 'Run launch->broadcast->wait->capture->aggregate'
complete -c broadside -n '__fish_use_subcommand' -a aggregate -d 'Combine outputs into summary'
complete -c broadside -n '__fish_use_subcommand' -a report -d 'Generate HTML diff report'
complete -c broadside -n '__fish_use_subcommand' -a test -d 'Run test suites in parallel'
complete -c broadside -n '__fish_use_subcommand' -a metrics -d 'Show metrics and history'
complete -c broadside -n '__fish_use_subcommand' -a inject -d 'Send context to panes'
complete -c broadside -n '__fish_use_subcommand' -a escalations -d 'List/view escalated errors'
complete -c broadside -n '__fish_use_subcommand' -a msg -d 'Publish/subscribe messages'
complete -c broadside -n '__fish_use_subcommand' -a kill -d 'Kill the broadside session'
complete -c broadside -n '__fish_use_subcommand' -a cleanup -d 'Remove merged worktrees'
complete -c broadside -n '__fish_use_subcommand' -a events -d 'View structured event log'
complete -c broadside -n '__fish_use_subcommand' -a completion -d 'Print shell completion script'

# launch
complete -c broadside -n '__fish_seen_subcommand_from launch' -s p -l pattern -d 'Directory pattern' -r
complete -c broadside -n '__fish_seen_subcommand_from launch' -s m -l model -d 'Model name' -r -a 'haiku sonnet opus'
complete -c broadside -n '__fish_seen_subcommand_from launch' -l codex -d 'Use Codex provider'
complete -c broadside -n '__fish_seen_subcommand_from launch' -l gemini -d 'Use Gemini provider'
complete -c broadside -n '__fish_seen_subcommand_from launch' -l opencode -d 'Use OpenCode provider'
complete -c broadside -n '__fish_seen_subcommand_from launch' -l panes-only -d 'Create panes only'
complete -c broadside -n '__fish_seen_subcommand_from launch' -l no-agents -d 'Alias for --panes-only'
complete -c broadside -n '__fish_seen_subcommand_from launch' -l max -d 'Maximum panes' -r
complete -c broadside -n '__fish_seen_subcommand_from launch' -l no-sync -d 'Disable synchronized panes'
complete -c broadside -n '__fish_seen_subcommand_from launch' -l no-attach -d 'Do not attach to session'
complete -c broadside -n '__fish_seen_subcommand_from launch' -l filter-has-file -d 'Only dirs with this file' -r -F
complete -c broadside -n '__fish_seen_subcommand_from launch' -l filter-branch -d 'Only repos on this branch' -r
complete -c broadside -n '__fish_seen_subcommand_from launch' -l changed -d 'Only dirs with changes vs base branch' -r
complete -c broadside -n '__fish_seen_subcommand_from launch' -l changed-uncommitted -d 'Only dirs with uncommitted changes'
complete -c broadside -n '__fish_seen_subcommand_from launch' -l depth -d 'Directory depth for --changed mapping' -r
complete -c broadside -n '__fish_seen_subcommand_from launch' -s i -l interactive -d 'Select directories via TUI checklist'
complete -c broadside -n '__fish_seen_subcommand_from launch' -l dry-run -d 'Preview without executing'
complete -c broadside -n '__fish_seen_subcommand_from launch' -s h -l help -d 'Show help'

# broadcast
complete -c broadside -n '__fish_seen_subcommand_from broadcast' -s f -l file -d 'Read prompt from file' -r -F
complete -c broadside -n '__fish_seen_subcommand_from broadcast' -s t -l template -d 'Enable template variable expansion'
complete -c broadside -n '__fish_seen_subcommand_from broadcast' -l only-idle -d 'Only send to idle panes'
complete -c broadside -n '__fish_seen_subcommand_from broadcast' -l only-dir -d 'Only send to panes matching glob' -r
complete -c broadside -n '__fish_seen_subcommand_from broadcast' -l panes -d 'Only send to specific pane indices' -r
complete -c broadside -n '__fish_seen_subcommand_from broadcast' -l retries -d 'Retry failed sends up to n times' -r
complete -c broadside -n '__fish_seen_subcommand_from broadcast' -s y -l yes -d 'Skip confirmation'
complete -c broadside -n '__fish_seen_subcommand_from broadcast' -l dry-run -d 'Preview without executing'
complete -c broadside -n '__fish_seen_subcommand_from broadcast' -s h -l help -d 'Show help'

# dispatch
complete -c broadside -n '__fish_seen_subcommand_from dispatch' -l file -d 'Prompts file (line N = pane N)' -r -F
complete -c broadside -n '__fish_seen_subcommand_from dispatch' -l json -d 'JSON map file (dir -> prompt)' -r -F
complete -c broadside -n '__fish_seen_subcommand_from dispatch' -l template -d 'Expand template variables'
complete -c broadside -n '__fish_seen_subcommand_from dispatch' -l skip-unmatched -d 'Skip panes without matching prompt'
complete -c broadside -n '__fish_seen_subcommand_from dispatch' -s y -l yes -d 'Skip confirmation'
complete -c broadside -n '__fish_seen_subcommand_from dispatch' -s h -l help -d 'Show help'

# capture
complete -c broadside -n '__fish_seen_subcommand_from capture' -s o -l output -d 'Output directory' -r -a '(__fish_complete_directories)'
complete -c broadside -n '__fish_seen_subcommand_from capture' -l format -d 'Output format' -r -a 'text json'
complete -c broadside -n '__fish_seen_subcommand_from capture' -s l -l lines -d 'Scrollback lines' -r
complete -c broadside -n '__fish_seen_subcommand_from capture' -l watch -d 'Continuous capture'
complete -c broadside -n '__fish_seen_subcommand_from capture' -l retries -d 'Retry failed captures up to n times' -r
complete -c broadside -n '__fish_seen_subcommand_from capture' -s h -l help -d 'Show help'

# status
complete -c broadside -n '__fish_seen_subcommand_from status' -l json -d 'JSON output'
complete -c broadside -n '__fish_seen_subcommand_from status' -l watch -d 'Live updates'
complete -c broadside -n '__fish_seen_subcommand_from status' -s h -l help -d 'Show help'

# wait
complete -c broadside -n '__fish_seen_subcommand_from wait' -s t -l timeout -d 'Timeout in seconds' -r
complete -c broadside -n '__fish_seen_subcommand_from wait' -l poll -d 'Poll interval in seconds' -r
complete -c broadside -n '__fish_seen_subcommand_from wait' -s h -l help -d 'Show help'

# recipe
complete -c broadside -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run compose list show delete' -a create -d 'Create a recipe'
complete -c broadside -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run compose list show delete' -a save -d 'Save from current session'
complete -c broadside -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run compose list show delete' -a run -d 'Run a saved recipe'
complete -c broadside -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run compose list show delete' -a compose -d 'Compose recipes'
complete -c broadside -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run compose list show delete' -a list -d 'List available recipes'
complete -c broadside -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run compose list show delete' -a show -d 'Show recipe details'
complete -c broadside -n '__fish_seen_subcommand_from recipe; and not __fish_seen_subcommand_from create save run compose list show delete' -a delete -d 'Delete a recipe'

# plan
complete -c broadside -n '__fish_seen_subcommand_from plan; and not __fish_seen_subcommand_from run' -a run -d 'Run a plan'
complete -c broadside -n '__fish_seen_subcommand_from plan' -s f -l file -d 'Plan file' -r -F
complete -c broadside -n '__fish_seen_subcommand_from plan' -l force -d 'Kill/recreate existing sessions'
complete -c broadside -n '__fish_seen_subcommand_from plan' -l no-prompts -d 'Skip sending prompts'
complete -c broadside -n '__fish_seen_subcommand_from plan' -l dry-run -d 'Preview without executing'
complete -c broadside -n '__fish_seen_subcommand_from plan' -s h -l help -d 'Show help'

# pipeline
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l prompt -d 'Prompt to broadcast' -r
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l prompt-file -d 'Read prompt from file' -r -F
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l template -d 'Expand template variables'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l aggregate -d 'Aggregate format' -r -a 'summary diff concat'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l timeout -d 'Max seconds to wait' -r
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l output -d 'Capture output directory' -r -a '(__fish_complete_directories)'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l on-error -d 'Error handling mode' -r -a 'abort continue'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l retries -d 'Retry failed pane operations up to n times' -r
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l keep-session -d 'Keep session after pipeline'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -s p -l pattern -d 'Directory pattern' -r
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -s m -l model -d 'Model name' -r -a 'haiku sonnet opus'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l codex -d 'Use Codex provider'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l gemini -d 'Use Gemini provider'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l opencode -d 'Use OpenCode provider'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -l no-attach -d 'Do not attach to session'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -s y -l yes -d 'Skip confirmation'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -s h -l help -d 'Show help'
complete -c broadside -n '__fish_seen_subcommand_from pipeline' -a status -d 'Show pipeline status'

# aggregate
complete -c broadside -n '__fish_seen_subcommand_from aggregate' -l format -d 'Output format' -r -a 'summary diff concat'
complete -c broadside -n '__fish_seen_subcommand_from aggregate' -s o -l output -d 'Output file' -r -F
complete -c broadside -n '__fish_seen_subcommand_from aggregate' -l dir -d 'Input directory' -r -a '(__fish_complete_directories)'
complete -c broadside -n '__fish_seen_subcommand_from aggregate' -l json -d 'JSON output'
complete -c broadside -n '__fish_seen_subcommand_from aggregate' -s h -l help -d 'Show help'

# report
complete -c broadside -n '__fish_seen_subcommand_from report' -s i -l input -d 'Saved capture directory' -r -F
complete -c broadside -n '__fish_seen_subcommand_from report' -s o -l output -d 'Output file' -r -F
complete -c broadside -n '__fish_seen_subcommand_from report' -l no-open -d 'Do not open in browser'
complete -c broadside -n '__fish_seen_subcommand_from report' -s h -l help -d 'Show help'

# test
complete -c broadside -n '__fish_seen_subcommand_from test; and not __fish_seen_subcommand_from aggregate' -a aggregate -d 'Aggregate last run'
complete -c broadside -n '__fish_seen_subcommand_from test; and not __fish_seen_subcommand_from aggregate' -l runner -d 'Runner name' -r -a 'jest pytest go'
complete -c broadside -n '__fish_seen_subcommand_from test; and not __fish_seen_subcommand_from aggregate' -l dir -d 'Project directory' -r -a '(__fish_complete_directories)'
complete -c broadside -n '__fish_seen_subcommand_from test; and not __fish_seen_subcommand_from aggregate' -l max -d 'Max panes' -r
complete -c broadside -n '__fish_seen_subcommand_from test; and not __fish_seen_subcommand_from aggregate' -l timeout -d 'Timeout seconds' -r
complete -c broadside -n '__fish_seen_subcommand_from test; and not __fish_seen_subcommand_from aggregate' -l session -d 'Session name' -r
complete -c broadside -n '__fish_seen_subcommand_from test; and not __fish_seen_subcommand_from aggregate' -l no-attach -d 'Do not attach'
complete -c broadside -n '__fish_seen_subcommand_from test; and __fish_seen_subcommand_from aggregate' -l run-dir -d 'Run directory' -r -a '(__fish_complete_directories)'
complete -c broadside -n '__fish_seen_subcommand_from test' -s h -l help -d 'Show help'

# metrics
complete -c broadside -n '__fish_seen_subcommand_from metrics' -l json -d 'Output raw metrics JSON'
complete -c broadside -n '__fish_seen_subcommand_from metrics' -l last -d 'Show last N recipe runs' -r
complete -c broadside -n '__fish_seen_subcommand_from metrics' -s h -l help -d 'Show help'

# inject
complete -c broadside -n '__fish_seen_subcommand_from inject' -l pane -d 'Target pane index' -r
complete -c broadside -n '__fish_seen_subcommand_from inject' -l all -d 'Send to all panes'
complete -c broadside -n '__fish_seen_subcommand_from inject' -l file -d 'Read context from file' -r -F
complete -c broadside -n '__fish_seen_subcommand_from inject' -l text -d 'Context text' -r
complete -c broadside -n '__fish_seen_subcommand_from inject' -s h -l help -d 'Show help'

# escalations
complete -c broadside -n '__fish_seen_subcommand_from escalations; and not __fish_seen_subcommand_from list show' -a list -d 'List escalations'
complete -c broadside -n '__fish_seen_subcommand_from escalations; and not __fish_seen_subcommand_from list show' -a show -d 'Show escalation'
complete -c broadside -n '__fish_seen_subcommand_from escalations' -l last -d 'Limit list to N entries' -r
complete -c broadside -n '__fish_seen_subcommand_from escalations' -l file -d 'Escalation file' -r -F
complete -c broadside -n '__fish_seen_subcommand_from escalations' -s h -l help -d 'Show help'

# msg
complete -c broadside -n '__fish_seen_subcommand_from msg; and not __fish_seen_subcommand_from publish subscribe' -a publish -d 'Publish a message'
complete -c broadside -n '__fish_seen_subcommand_from msg; and not __fish_seen_subcommand_from publish subscribe' -a subscribe -d 'Read messages'
complete -c broadside -n '__fish_seen_subcommand_from msg; and __fish_seen_subcommand_from publish' -l topic -d 'Topic name' -r -a 'discoveries errors requests completions'
complete -c broadside -n '__fish_seen_subcommand_from msg; and __fish_seen_subcommand_from publish' -l text -d 'Message text' -r
complete -c broadside -n '__fish_seen_subcommand_from msg; and __fish_seen_subcommand_from publish' -l ttl -d 'Override TTL in seconds' -r
complete -c broadside -n '__fish_seen_subcommand_from msg; and __fish_seen_subcommand_from subscribe' -l topic -d 'Topic name' -r -a 'discoveries errors requests completions'
complete -c broadside -n '__fish_seen_subcommand_from msg; and __fish_seen_subcommand_from subscribe' -l ttl -d 'Override TTL in seconds' -r
complete -c broadside -n '__fish_seen_subcommand_from msg' -s h -l help -d 'Show help'

# kill
complete -c broadside -n '__fish_seen_subcommand_from kill' -s y -l yes -d 'Skip confirmation'
complete -c broadside -n '__fish_seen_subcommand_from kill' -l dry-run -d 'Preview without executing'
complete -c broadside -n '__fish_seen_subcommand_from kill' -s h -l help -d 'Show help'

# cleanup
complete -c broadside -n '__fish_seen_subcommand_from cleanup' -s n -l dry-run -d 'Preview without removing'
complete -c broadside -n '__fish_seen_subcommand_from cleanup' -s f -l force -d 'Remove all worktrees'
complete -c broadside -n '__fish_seen_subcommand_from cleanup' -s a -l all -d 'Also remove empty run dirs'
complete -c broadside -n '__fish_seen_subcommand_from cleanup' -s d -l dir -d 'Worktree root directory' -r -a '(__fish_complete_directories)'
complete -c broadside -n '__fish_seen_subcommand_from cleanup' -s h -l help -d 'Show help'

# events
complete -c broadside -n '__fish_seen_subcommand_from events' -l tail -d 'Show last N events' -r
complete -c broadside -n '__fish_seen_subcommand_from events' -l type -d 'Filter by event type' -r -a 'session.created session.killed broadcast.sent capture.completed aggregate.completed pane.all_idle dispatch.sent pipeline.started pipeline.completed pane.operation.retry pane.operation.failed'
complete -c broadside -n '__fish_seen_subcommand_from events' -l since -d 'Show events after timestamp' -r
complete -c broadside -n '__fish_seen_subcommand_from events' -l json -d 'Raw JSONL output'
complete -c broadside -n '__fish_seen_subcommand_from events' -l clear -d 'Clear the event log'
complete -c broadside -n '__fish_seen_subcommand_from events' -s h -l help -d 'Show help'

# completion
complete -c broadside -n '__fish_seen_subcommand_from completion' -a 'bash zsh fish' -d 'Shell type'
