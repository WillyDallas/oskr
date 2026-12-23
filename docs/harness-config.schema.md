# `harness-config.json` schema (v1)

Each project consumed by Oskr has a `harness-config.json` at its root
(or under `.claude/`, per the install layout). The harness reads this
file to discover the configured forge (GitHub Projects v2 or Forgejo),
paths, and per-project context.

```jsonc
{
  "name": "wonderloom",
  "forge": "github",                 // "github" (default) | "forgejo"
  "github": {
    "owner": "Wonderloom-books",
    "repo": "wonderloom",
    "project_number": 5
  },
  // For forge "forgejo", replace the `github` block with a `forgejo` one
  // (token comes from $FORGEJO_TOKEN, not this file):
  //   "forgejo": { "base_url": "https://git.example.org", "owner": "org", "repo": "name" },
  "workflow": {
    "kind": "delivery-8col",
    "column_names": {
    },
    "actionable_columns": [
      "scoping",
      "planning",
      "ready"
    ]
  },
  "paths": {
    "plans": "docs/plans",
    "research": "docs/research",
    "plan_archive": "docs/_local_archive"
  },
  "agent_context": {
    "project_name": "Wonderloom",
    "tech_stack": "React + TypeScript + Vite frontend, Supabase Edge Functions + Deno backend"
  },
  "e2e_gate": {
    "enabled": true,
    "script": "scripts/check-e2e-prereqs.sh"
  }
}
```

## Field reference

| Field | Purpose |
|-------|---------|
| `name` | Short slug for logs and dispatcher output |
| `forge` | Backend selector: `github` (default) or `forgejo` — see [design/blacksmith.md](design/blacksmith.md) |
| `github.owner` / `github.repo` / `github.project_number` | GitHub board identifiers (when `forge` is `github`) |
| `forgejo.base_url` / `forgejo.owner` / `forgejo.repo` | Forgejo instance + repo (when `forge` is `forgejo`); PAT from `$FORGEJO_TOKEN` |
| `workflow.kind` | Only `delivery-8col` in v1 (no code reads the value; it labels the shape) — see seed issue #10 for pluggable shapes |
| `workflow.column_names` | Optional aliases when display names diverge from the canonical 8 |
| `workflow.actionable_columns` | Columns the dispatcher should poll |
| `paths.plans` / `paths.research` / `paths.plan_archive` | Per-project doc layout |
| `agent_context` | Substituted into agent prompts as `{{PROJECT_NAME}}` and `{{TECH_STACK}}` |
| `e2e_gate` | Optional pre-PR gate script |

## Notes

- `board-constants.sh` (option-ID hardcoding) is eliminated. A new
  `harness-lib.sh` resolves column NAMES to GitHub Project v2 option
  UUIDs at runtime via a per-session in-memory cache.
- The harness is opinionated about the 8-column workflow shape
  (Backlog → Scoping → Planning → Plan Approval → Ready → In Progress
  → In Review → Done) and its human gates; it is flexible about
  display names and which columns the dispatcher polls.

## Global config — `.oskr/config.json` (workspace tier)

Written once by `/oskr-setup` (`bin/oskr-setup.sh`); read as the **lower-precedence**
default layer by the two-tier resolver (project `harness-config.json` always wins).
Holds only **non-secret** shared defaults — credentials live in the workspace `.env`
(`FORGEJO_TOKEN`) / the `gh` keychain, never here.

```jsonc
{
  "version": 1,
  "forge": "github",              // default backend for new projects
  "base_branch": "main",          // default base branch
  "github":  { "owner": "" },     // optional default GitHub owner
  "forgejo": { "base_url": "" },  // optional default Forgejo base URL
  "hjarne_dir": "",               // optional brain location (see below)
  "memory_dir": ""                // optional project-memory location (see below)
}
```

`hjarne_dir` moves the brain out of `<workspace>/hjarne`, for example into an
Obsidian vault. An absolute path is used as-is, `~/…` expands against `$HOME`,
anything else is relative to the workspace root. Unset, empty or unreadable means
the default. Every brain read and write resolves through
`hjarne_brain_for_workspace` (`bin/hjarne-lib.sh`), including the setup skeleton.
oskr never moves an existing brain: move the folder first, then set the key.

`memory_dir` does the same for Claude Code's project memory, with the same path
rules. Each project gets `<memory_dir>/<name>`. When it is set, `init-project` links
every new project, and `oskr-setup.sh memory-link` writes the pointer to the
gitignored `.claude/settings.local.json`. Unset, memory-link uses
`<workspace>/memory/<name>` and the tracked `.claude/settings.json`.
