# Testes da sincronização de skills compartilhadas.
# Os consumidores são repositórios git locais e o gh é simulado por um binário falso.

setup() {
  ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
  TMP="$BATS_TEST_TMPDIR"
  SOURCE="$TMP/source/.agents/skills"
  CONFIG="$TMP/sync.json"
  ORIGIN="$TMP/origin.git"
  BIN="$TMP/bin"
  GH_LOG="$TMP/gh.log"
  GH_STATE="$TMP/gh-state"
  export GH_LOG GH_STATE

  mkdir -p "$SOURCE/linguagem-simples" "$SOURCE/commit-push-pr" "$BIN"

  cat > "$BIN/gh" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GH_LOG"
if [ "$1 $2" = "pr list" ]; then
  [ -f "$GH_STATE" ] && cat "$GH_STATE"
  exit 0
fi
if [ "$1 $2" = "pr create" ]; then
  printf '12\n' > "$GH_STATE"
fi
exit 0
SH
  chmod +x "$BIN/gh"

  cat > "$SOURCE/linguagem-simples/SKILL.md" <<'MD'
# Linguagem simples
Versão 1.
MD
  cat > "$SOURCE/commit-push-pr/SKILL.md" <<'MD'
# Commit, push e PR
Versão 1.
MD

  printf '%s' "{\"consumers\": [{\"repository\": \"$ORIGIN\", \"skills\": [\"linguagem-simples\", \"commit-push-pr\"]}]}" > "$CONFIG"

  git init -q --bare -b main "$ORIGIN"
  git clone -q "$ORIGIN" "$TMP/seed"
  mkdir -p "$TMP/seed/.agents/skills"
  cp -R "$SOURCE/." "$TMP/seed/.agents/skills/"
  git -C "$TMP/seed" add -A
  git -C "$TMP/seed" -c user.name=teste -c user.email=teste@teste commit -qm "seed"
  git -C "$TMP/seed" push -q origin main
}

run_sync() {
  run env \
    GH_TOKEN=teste-token \
    SKILLS_CONFIG="$CONFIG" \
    SKILLS_SOURCE_DIR="$SOURCE" \
    SKILLS_WORKSPACE="$TMP/work-$(date +%s%N)" \
    PATH="$BIN:$PATH" \
    bash "$ROOT/scripts/sync-skills.sh"
}

@test "não abre PR quando as skills estão iguais" {
  run_sync
  [ "$status" -eq 0 ]
  [[ "$output" == *"nenhum PR necessário"* ]]
  ! grep -q "pr create" "$GH_LOG"
}

@test "abre PR quando uma skill é atualizada na origem" {
  printf 'Versão 2.\n' >> "$SOURCE/linguagem-simples/SKILL.md"
  run_sync
  [ "$status" -eq 0 ]
  grep -q "pr create" "$GH_LOG"
  BODY="$(find "$TMP" -name 'pr-*.md' | head -1)"
  grep -q 'linguagem-simples' "$BODY"
  grep -q '— atualizada' "$BODY"
  grep -q 'eu-joao/devops@' "$BODY"
  skill="$(git --git-dir="$ORIGIN" show "chore/sync-skills:.agents/skills/linguagem-simples/SKILL.md")"
  [[ "$skill" == *"Versão 2."* ]]
  [[ "$skill" == *"Versão 1."* ]]
}

@test "publica apenas o consumidor desatualizado" {
  printf '%s' "{\"consumers\": [{\"repository\": \"$ORIGIN\", \"skills\": [\"linguagem-simples\"]}, {\"repository\": \"$TMP/igual.git\", \"skills\": [\"linguagem-simples\"]}]}" > "$CONFIG"
  git init -q --bare -b main "$TMP/igual.git"
  git clone -q "$TMP/igual.git" "$TMP/seed-igual"
  mkdir -p "$TMP/seed-igual/.agents/skills/linguagem-simples"
  printf 'Versão 2.\n' >> "$SOURCE/linguagem-simples/SKILL.md"
  cp "$SOURCE/linguagem-simples/SKILL.md" "$TMP/seed-igual/.agents/skills/linguagem-simples/"
  git -C "$TMP/seed-igual" add -A
  git -C "$TMP/seed-igual" -c user.name=teste -c user.email=teste@teste commit -qm "seed"
  git -C "$TMP/seed-igual" push -q origin main

  run_sync
  [ "$status" -eq 0 ]
  [[ "$output" == *"nenhum PR necessário"* ]]
  [ "$(grep -c "pr create" "$GH_LOG")" -eq 1 ]
}

@test "execução posterior atualiza o PR existente sem duplicar" {
  printf 'Versão 2.\n' >> "$SOURCE/linguagem-simples/SKILL.md"
  run_sync
  [ "$status" -eq 0 ]

  printf 'Versão 3.\n' >> "$SOURCE/linguagem-simples/SKILL.md"
  run_sync
  [ "$status" -eq 0 ]
  [ "$(grep -c "pr create" "$GH_LOG")" -eq 1 ]
  skill="$(git --git-dir="$ORIGIN" show "chore/sync-skills:.agents/skills/linguagem-simples/SKILL.md")"
  [[ "$skill" == *"Versão 3."* ]]
}

@test "relata diferenças sem publicar quando não há token" {
  printf 'Versão 2.\n' >> "$SOURCE/linguagem-simples/SKILL.md"
  run env -u GH_TOKEN \
    SKILLS_CONFIG="$CONFIG" \
    SKILLS_SOURCE_DIR="$SOURCE" \
    SKILLS_WORKSPACE="$TMP/work-$(date +%s%N)" \
    PATH="$BIN:$PATH" \
    bash "$ROOT/scripts/sync-skills.sh"
  [ "$status" -eq 0 ]
  [[ "$output" == *"GH_TOKEN não está definido"* ]]
  ! git --git-dir="$ORIGIN" rev-parse --verify "refs/heads/chore/sync-skills" >/dev/null 2>&1
}
