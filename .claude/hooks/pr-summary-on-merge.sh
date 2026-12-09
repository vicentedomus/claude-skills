#!/usr/bin/env bash
# PostToolUse hook (matchers: mcp__github__merge_pull_request y Bash) — TEMPLATE repo-agnóstico.
#
# Tras mergear un PR —con la herramienta MCP de GitHub o, donde no la hay (Claude
# Code on the web), con `gh api -X PUT …/pulls/N/merge` o `gh pr merge N` desde
# Bash—, le recuerda a Claude que reescriba el título y el cuerpo de ESE PR con el
# formato estándar de resumen (ver el CLAUDE.md del repo → sección "Resumen de PR
# al mergear"). El hook NO genera el resumen —eso lo hace Claude, que tiene el
# contexto del PR—; solo inyecta la instrucción (con el número de PR ya resuelto)
# vía additionalContext.
#
# Opcional — red de firma del commit en main (Vercel Hobby). Si el repo define
# PR_SUMMARY_OWNER_EMAIL (bloque "env" de .claude/settings.json), tras el merge se
# compara el autor del HEAD de origin/main con ese correo. Un squash-merge hereda el
# autor de los commits de la RAMA, y Vercel Hobby autoriza el build por el autor del
# commit: un PR ajeno squasheado deja producción en Blocked. Sin la variable no se
# comprueba nada (cada repo decide si le aplica).
#
# Cópialo a .claude/hooks/pr-summary-on-merge.sh en el repo consumidor y
# regístralo como PostToolUse con LOS DOS matchers (ver el README de
# claude-skills, "Cableado del resumen de PR al mergear").
#
# Entrada: payload JSON del evento PostToolUse por stdin.
# Salida:  JSON con hookSpecificOutput.additionalContext por stdout (no bloquea).

input="$(cat)"

# Vía MCP, el número de PR viene en tool_input. El servidor MCP usa "pullNumber";
# aceptamos "pull_number" por robustez ante cambios de esquema.
pr="$(printf '%s' "$input" | jq -r '.tool_input.pullNumber // .tool_input.pull_number // empty' 2>/dev/null)"

# Vía Bash (el matcher "Bash" nos llama en CADA comando): solo cuenta un merge de
# verdad. `gh api …/pulls/N/merge` sin PUT es un GET que pregunta si ya está
# mergeado, así que el PUT es obligatorio. El resto de comandos sale aquí, mudo.
# Y solo si el segmento (línea, o trozo entre &&, ||, ; y |) EMPIEZA por `gh`: un
# heredoc, un echo o un grep que solo MENCIONAN el comando no han mergeado nada.
if [ -z "$pr" ]; then
  cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"
  segs="$(printf '%s\n' "$cmd" | sed -E 's/(&&|\|\||;|\|)/\n/g')"
  pr="$(printf '%s\n' "$segs" | grep -E '^[[:space:]]*gh[[:space:]]+api[[:space:]]' \
        | grep -E -- '(-X|--method)[ =]?PUT' \
        | sed -nE 's#.*pulls/([0-9]+)/merge([^a-zA-Z_/]|$).*#\1#p' | head -1)"
  [ -z "$pr" ] && pr="$(printf '%s\n' "$segs" \
        | sed -nE 's#^[[:space:]]*gh[[:space:]]+pr[[:space:]]+merge[[:space:]]+\#?([0-9]+).*#\1#p' | head -1)"
  # Y solo con PRUEBA en la salida de que mergeó: el corte por segmentos no entiende
  # comillas (un `&& gh api …` citado dentro de un string cuenta como segmento), y
  # un falso positivo es peor que un aviso perdido: manda reescribir un PR ajeno.
  # gh api responde {"merged":true,…}; gh pr merge, «✓ Merged pull request #N».
  if [ -n "$pr" ]; then
    out="$(printf '%s' "$input" | jq -r '.tool_response | if type=="object" then (.stdout // "") else tostring end' 2>/dev/null)"
    printf '%s' "$out" | grep -qiE '"merged"[[:space:]]*:[[:space:]]*true|merged pull request' || pr=""
  fi
fi

# Sin número de PR (payload inesperado o comando que no mergea): no inyectamos nada.
[ -z "$pr" ] && exit 0

msg="$(cat <<MSG
Acabas de mergear el PR #${pr}. Política del repo ("Resumen de PR al mergear", en CLAUDE.md): ahora reescribe POR COMPLETO el título y el cuerpo de ese PR con mcp__github__update_pull_request (si esa tool no existe, como en Claude Code on the web: gh api -X PATCH repos/{owner}/{repo}/pulls/${pr} -f title=… -f body=…) usando la plantilla estándar: ## Resumen (1-3 frases), ## Índice de implementaciones (lista numerada con archivos/commits clave), ## PRs relacionados (autolinkea los #NNN que detectes en commits/contexto; omite si no hay) y ## Verificación. El título debe ser un resumen conciso, imperativo y con scope. Hazlo directamente, sin preguntar, salvo que el merge haya fallado.
MSG
)"

# ── Red opcional: ¿quién firma el commit que acaba de quedar en main? ─────────
# Best-effort: sin red, sin remoto o sin git seguimos sin aviso — un hook que
# rompe es peor que un hook mudo.
duenio="${PR_SUMMARY_OWNER_EMAIL:-}"
if [ -n "$duenio" ] && cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null && git rev-parse --git-dir >/dev/null 2>&1; then
  git fetch -q origin main 2>/dev/null
  autor="$(git log -1 --format=%ae origin/main 2>/dev/null)"
  if [ -n "$autor" ] && [ "$autor" != "$duenio" ]; then
    msg="$msg

AVISO — DEPLOYMENT BLOQUEADO. El commit que quedó en main lo firma <$autor>, no el
dueño de la cuenta (<$duenio>): Vercel Hobby autoriza el build por el AUTOR del
commit, así que el deployment de producción va a quedar Blocked. Lo causa el
squash-merge, que hereda el autor de los commits de la rama (mergea los PRs ajenos
con merge commit). Un redeploy NO lo arregla: reconstruye el mismo commit.
Arréglalo ahora: commit vacío encima de main, firmado por el dueño, y push.
    git commit --allow-empty -m 'chore: desbloquear el deployment de main' && git push origin main"
  fi
fi

jq -n --arg c "$msg" '{hookSpecificOutput:{hookEventName:"PostToolUse",additionalContext:$c}}'
