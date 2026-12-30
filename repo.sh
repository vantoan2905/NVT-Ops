#!/usr/bin/env bash
set -u

base_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
projects=(NVT-UI NVT-Server NVT-Infra NVT-Core NVT-Lib-local NVT-Skd NVT-Lib-APIs NVT-MCP-Server)

usage() {
  cat <<'HELP'
Usage: ./repo.sh <clone|status|fetch|update|push> <project|all>

Projects:
  NVT-UI (frontend), NVT-Server (backend), NVT-Infra (database),
  NVT-Core (core), NVT-Lib-local (local), NVT-Skd (sdk),
  NVT-Lib-APIs (api-lib), NVT-MCP-Server (mcp)

Commands:
  clone   Initialize a missing submodule at the commit recorded by the root.
  status  Show each repository's branch and working-tree status.
  fetch   Fetch changes from origin without modifying the working tree.
  update  Pull the current branch from origin using fast-forward only.
  push    Push the current branch to origin and set its upstream.

Examples:
  ./repo.sh clone all
  ./repo.sh status all
  ./repo.sh update frontend
  ./repo.sh push all
HELP
}

if [[ $# -eq 1 && ( $1 == -h || $1 == --help ) ]]; then usage; exit 0; fi
if [[ $# -ne 2 ]]; then usage >&2; exit 2; fi
command=$1
case "$command" in clone|status|fetch|update|push) ;; *) usage >&2; exit 2 ;; esac
case "$2" in
  all) selected=("${projects[@]}") ;;
  NVT-UI|frontend|ui|fe) selected=(NVT-UI) ;;
  NVT-Server|backend|be|server) selected=(NVT-Server) ;;
  NVT-Infra|database|db) selected=(NVT-Infra) ;;
  NVT-Core|ocr_core|core) selected=(NVT-Core) ;;
  NVT-Lib-local|ocr_local_lib|local) selected=(NVT-Lib-local) ;;
  NVT-Skd|ocr_skd|sdk|skd) selected=(NVT-Skd) ;;
  NVT-Lib-APIs|ocr_api_lib|api-lib) selected=(NVT-Lib-APIs) ;;
  NVT-MCP-Server|mcp_server|mcp) selected=(NVT-MCP-Server) ;;
  *) printf 'Unknown project: %s\n' "$2" >&2; usage >&2; exit 2 ;;
esac

run_project() {
  local project=$1 dir="$base_dir/$1" branch
  printf '\n==> %s (%s)\n' "$project" "$command"
  if [[ "$command" == clone ]]; then
    if [[ -d "$dir/.git" || -f "$dir/.git" ]]; then
      printf 'Repository already exists; leaving it unchanged.\n'
      return 0
    fi
    if ! git -C "$base_dir" submodule update --init -- "$project"; then return 1; fi
    if [[ $(git -C "$dir" rev-parse HEAD) == $(git -C "$dir" rev-parse origin/dev 2>/dev/null) ]]; then
      if git -C "$dir" show-ref --verify --quiet refs/heads/dev; then
        if [[ $(git -C "$dir" rev-parse refs/heads/dev) == $(git -C "$dir" rev-parse HEAD) ]]; then
          git -C "$dir" switch dev
        else
          printf 'Local dev differs from the recorded commit; leaving the submodule detached.\n'
        fi
      else
        git -C "$dir" switch --track -c dev origin/dev
      fi
    else
      printf 'The recorded commit differs from origin/dev; leaving the submodule at the recorded commit.\n'
    fi
    return $?
  fi
  if [[ ! -d "$dir/.git" && ! -f "$dir/.git" ]]; then
    printf 'Repository is missing: %s\n' "$dir" >&2
    return 1
  fi
  case "$command" in
    status) git -C "$dir" status --short --branch ;;
    fetch) git -C "$dir" fetch origin ;;
    update|push)
      branch=$(git -C "$dir" symbolic-ref --quiet --short HEAD) || {
        printf 'No branch is checked out in %s.\n' "$project" >&2
        return 1
      }
      if [[ "$command" == update ]]; then
        git -C "$dir" pull --ff-only origin "$branch"
      else
        git -C "$dir" push --set-upstream origin "$branch"
      fi
      ;;
  esac
}

failed=()
for project in "${selected[@]}"; do
  if ! run_project "$project"; then failed+=("$project"); fi
done
if (( ${#failed[@]} )); then
  printf '\nFailed: %s\n' "${failed[*]}" >&2
  exit 1
fi
