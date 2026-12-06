#!/usr/bin/env bash
# Compara as skills compartilhadas com os consumidores e abre PRs apenas onde houver diferenças.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG="${SKILLS_CONFIG:-$SCRIPT_DIR/../.agents/skills/sync.json}"
SOURCE_DIR="${SKILLS_SOURCE_DIR:-$SCRIPT_DIR/../.agents/skills}"
WORKSPACE="${SKILLS_WORKSPACE:-$(mktemp -d)}"
BRANCH="chore/sync-skills"
COMMIT_MESSAGE="chore: sincroniza skills compartilhadas do devops"
PR_TITLE="chore: sincroniza skills compartilhadas do devops"
GH_TOKEN="${GH_TOKEN:-}"

if [ ! -f "$CONFIG" ]; then
  echo "Configuração não encontrada: $CONFIG" >&2
  exit 2
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "jq é necessário para ler $CONFIG" >&2
  exit 2
fi

if ORIGIN_SHA="$(git -C "$SCRIPT_DIR/.." rev-parse HEAD 2>/dev/null)"; then
  ORIGIN="eu-joao/devops@${ORIGIN_SHA:0:12}"
else
  ORIGIN="eu-joao/devops"
fi

clone_url() {
  case "$1" in
    http://* | https://* | ssh://* | file://* | /*)
      printf '%s\n' "$1"
      ;;
    *)
      if [ -n "$GH_TOKEN" ]; then
        printf 'https://x-access-token:%s@github.com/%s.git\n' "$GH_TOKEN" "$1"
      else
        printf 'https://github.com/%s.git\n' "$1"
      fi
      ;;
  esac
}

ensure_pr() {
  local repo="$1" base="$2" body_file="$3"
  if [ -n "$(gh pr list --repo "$repo" --head "$BRANCH" --state open)" ]; then
    echo "$repo: PR existente atualizado."
  else
    gh pr create --repo "$repo" --base "$base" --head "$BRANCH" --title "$PR_TITLE" --body-file "$body_file"
  fi
}

sync_consumer() {
  local repo="$1" base="$2" skills="$3"
  local slug copy skill entry body_file
  local -a changed=()
  slug="$(printf '%s' "$repo" | tr '/' '-')"
  copy="$WORKSPACE/$slug"
  git clone -q "$(clone_url "$repo")" "$copy"

  for skill in $skills; do
    if [ ! -d "$SOURCE_DIR/$skill" ]; then
      echo "Skill de origem não encontrada: $skill" >&2
      exit 2
    fi
    if [ ! -d "$copy/.agents/skills/$skill" ]; then
      changed+=("$skill:adicionada")
    elif ! diff -rq "$SOURCE_DIR/$skill" "$copy/.agents/skills/$skill" >/dev/null; then
      changed+=("$skill:atualizada")
    fi
  done

  if [ "${#changed[@]}" -eq 0 ]; then
    echo "$repo: skills atualizadas; nenhum PR necessário."
    return 0
  fi

  printf '%s: diferenças em %s.\n' "$repo" "${changed[*]}"
  if [ -z "$GH_TOKEN" ]; then
    echo "::warning::$repo está desatualizado, mas GH_TOKEN não está definido; nenhum PR será aberto." >&2
    return 0
  fi

  git -C "$copy" config user.name "github-actions[bot]"
  git -C "$copy" config user.email "41898282+github-actions[bot]@users.noreply.github.com"
  if git -C "$copy" ls-remote --exit-code --heads origin "$BRANCH" >/dev/null 2>&1; then
    git -C "$copy" fetch -q origin "$BRANCH"
    git -C "$copy" checkout -q -B "$BRANCH" FETCH_HEAD
  else
    git -C "$copy" checkout -q -B "$BRANCH"
  fi

  body_file="$WORKSPACE/pr-$slug.md"
  {
    echo "## Origem"
    echo
    echo "Skills copiadas de [$ORIGIN](https://github.com/eu-joao/devops/tree/main/.agents/skills). Atualização automática do workflow de sincronização de skills; revise antes de aprovar."
    echo
    echo "## Skills sincronizadas"
    echo
    for entry in "${changed[@]}"; do
      echo "- \`${entry%%:*}\` — ${entry#*:}"
    done
    echo
    echo "## Como validar"
    echo
    echo "Compare cada pasta em \`.agents/skills/\` com a versão correspondente na origem em \`eu-joao/devops\`."
  } > "$body_file"

  for entry in "${changed[@]}"; do
    skill="${entry%%:*}"
    rm -rf "$copy/.agents/skills/$skill"
    cp -R "$SOURCE_DIR/$skill" "$copy/.agents/skills/$skill"
  done
  git -C "$copy" add .agents/skills

  if [ -z "$(git -C "$copy" status --porcelain)" ]; then
    echo "$repo: branch $BRANCH já reflete a origem; PR aberto permanece."
  else
    git -C "$copy" commit -q -m "$COMMIT_MESSAGE" -m "Origem: $ORIGIN"
    git -C "$copy" push -q origin "$BRANCH"
  fi
  ensure_pr "$repo" "$base" "$body_file"
}

REPOS="$(jq -r '.consumers[].repository' "$CONFIG")"
if [ -z "$REPOS" ]; then
  echo "Nenhum consumidor configurado em $CONFIG."
  exit 0
fi

while IFS= read -r repo; do
  base="$(jq -r --arg repo "$repo" '.consumers[] | select(.repository == $repo) | .base // "main"' "$CONFIG")"
  skills="$(jq -r --arg repo "$repo" '.consumers[] | select(.repository == $repo) | .skills[]' "$CONFIG")"
  sync_consumer "$repo" "$base" "$skills"
done <<< "$REPOS"
