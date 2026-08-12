# Visual Diff Reports Design

**Date:** 2026-01-15
**Status:** Approved
**GitHub Issue:** [#13 - FEAT-006: Visual Diff Reports](https://github.com/dallascrilley/broadside/issues/13)

## Overview

New `broadside report` command that generates an HTML report showing git diffs across all managed repositories for rapid review of AI-generated changes.

## Decisions

| Decision            | Choice                             | Rationale                                            |
| ------------------- | ---------------------------------- | ---------------------------------------------------- |
| Diff scope          | `git diff HEAD`                    | Captures staged + unstaged; no state tracking needed |
| Syntax highlighting | Inline CSS                         | Works offline, zero dependencies                     |
| Output location     | `./broadside-report-<timestamp>.html` | Follows capture.sh pattern                           |
| Browser open        | `open` on macOS                    | Auto-open for immediate review                       |

## Architecture

### Data Flow

```
1. Read session state → get directories array
2. For each directory:
   - Run `git diff HEAD --stat` for summary
   - Run `git diff HEAD` for full diff
3. Generate HTML with:
   - Summary table (files changed, +/- per repo)
   - Per-repo diff sections with CSS highlighting
4. Write to ./broadside-report-<timestamp>.html
5. Open in default browser
```

### HTML Structure

```html
<!DOCTYPE html>
<html>
  <head>
    <title>Broadside Diff Report</title>
    <style>
      /* Inline CSS for diff highlighting */
      body {
        font-family: system-ui;
        max-width: 1200px;
        margin: 0 auto;
        padding: 20px;
      }
      .repo {
        margin-bottom: 40px;
        border: 1px solid #ddd;
        border-radius: 8px;
      }
      .repo-header {
        background: #f5f5f5;
        padding: 12px 16px;
        border-bottom: 1px solid #ddd;
      }
      .diff {
        font-family: monospace;
        font-size: 13px;
        white-space: pre;
        overflow-x: auto;
      }
      .line-add {
        background: #e6ffed;
        color: #22863a;
      }
      .line-del {
        background: #ffeef0;
        color: #cb2431;
      }
      .line-hunk {
        background: #f1f8ff;
        color: #005cc5;
      }
      .file-header {
        background: #fafbfc;
        padding: 8px;
        font-weight: bold;
      }
      .summary {
        margin-bottom: 30px;
      }
      .clean {
        color: #22863a;
      }
    </style>
  </head>
  <body>
    <h1>Broadside Diff Report</h1>
    <p class="meta">Generated: {timestamp} | Session: {session}</p>

    <div class="summary">
      <h2>Summary</h2>
      <table>
        ...
      </table>
    </div>

    <div class="repos">
      <!-- Per-repo sections -->
    </div>
  </body>
</html>
```

### Diff Line Classification

```bash
# Classify each line for CSS class
case "$line" in
  +++*|---*)  echo "file-header" ;;
  @@*)        echo "line-hunk" ;;
  +*)         echo "line-add" ;;
  -*)         echo "line-del" ;;
  *)          echo "" ;;
esac
```

## Command Interface

```
broadside report [flags]

FLAGS:
  -o, --output <file>   Output file (default: ./broadside-report-<timestamp>.html)
  --no-open             Don't open in browser
  --json                Output summary as JSON instead of HTML
  -h, --help            Show help

EXAMPLES:
  broadside report                    # Generate and open HTML report
  broadside report -o ./review.html   # Custom output path
  broadside report --no-open          # Generate without opening
```

## Files to Create/Modify

| File                 | Change                     |
| -------------------- | -------------------------- |
| `commands/report.sh` | New - main implementation  |
| `broadside`             | Add report command routing |

## Acceptance Criteria

- [ ] `broadside report` generates timestamped HTML file
- [ ] Report shows summary table with per-repo stats
- [ ] Each repo section shows full diff with syntax highlighting
- [ ] Zero changes shows "All clean" message
- [ ] HTML auto-opens in default browser
- [ ] `--no-open` flag prevents auto-open
