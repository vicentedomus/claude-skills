#!/bin/bash
# Comprueba pr-summary-on-merge.sh en repos temporales desechables, sin red.
# Correr a mano tras tocar el hook:  bash hooks/pr-summary-on-merge.check.sh
# Cada caso monta su repo en un mktemp -d y fabrica refs/remotes/origin/main a
# mano, así que el `git fetch` del hook falla en silencio (ruta sin remoto).
H="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/pr-summary-on-merge.sh"
fallos=0

ok()      { if [ "$2" = "$3" ]; then echo "  OK   $1"; else echo "  FALLO $1: esperaba '$3', obtuve '$2'"; fallos=$((fallos+1)); fi; }
tiene()   { case "$2" in *"$3"*) echo "  OK   $1";; *) echo "  FALLO $1"; fallos=$((fallos+1));; esac; }
no_tiene(){ case "$2" in *"$3"*) echo "  FALLO $1"; fallos=$((fallos+1));; *) echo "  OK   $1";; esac; }

# Un repo con un commit en origin/main firmado por <$1>.
mk() {
  d="$(mktemp -d)"; git -C "$d" init -q
  git -C "$d" -c user.name=x -c user.email="$1" commit -q --allow-empty -m merge
  git -C "$d" update-ref refs/remotes/origin/main HEAD; echo "$d"
}
mcp()  { printf '{"tool_input":{"pullNumber":449}}' | CLAUDE_PROJECT_DIR="$1" PR_SUMMARY_OWNER_EMAIL="$2" "$H" 2>/dev/null | jq -r '.hookSpecificOutput.additionalContext // empty'; }
# $2 = stdout del comando: el hook exige ver en ella que el merge ocurrió.
API_OK='{"sha":"abc123","merged":true,"message":"Pull Request successfully merged"}'
CLI_OK='✓ Merged pull request #N (titulo)'
bash_run() { jq -n --arg c "$1" --arg o "${2-}" '{tool_name:"Bash",tool_input:{command:$c},tool_response:{stdout:$o,stderr:"",interrupted:false}}' | CLAUDE_PROJECT_DIR="$vacio" "$H" 2>/dev/null; }
ctx()  { bash_run "$1" "${2-}" | jq -r '.hookSpecificOutput.additionalContext // empty'; }
vacio="$(mktemp -d)"

echo "1. vía MCP: pide el resumen del PR"
tiene "número de PR" "$(mcp "$vacio" "")" "#449"

echo "2. red de firma: apagada sin PR_SUMMARY_OWNER_EMAIL"
no_tiene "sin aviso aunque el autor sea ajeno" "$(mcp "$(mk ajeno@example.com)" "")" "DEPLOYMENT BLOQUEADO"

echo "3. red de firma encendida: autor ajeno → avisa"
c="$(mcp "$(mk ajeno@example.com)" dueno@example.com)"
tiene "avisa del bloqueo"         "$c" "DEPLOYMENT BLOQUEADO"
tiene "nombra al autor"           "$c" "ajeno@example.com"
tiene "manda el commit vacío"     "$c" "--allow-empty"
tiene "sigue pidiendo el resumen" "$c" "#449"

echo "4. red de firma encendida: autor = dueño → sin aviso"
no_tiene "sin aviso espurio" "$(mcp "$(mk dueno@example.com)" dueno@example.com)" "DEPLOYMENT BLOQUEADO"

echo "5. red encendida sin repo git: no rompe"
tiene "pide el resumen" "$(mcp "$vacio" dueno@example.com)" "#449"

echo "6. payload sin número de PR: salida vacía"
ok "salida vacía" "$(printf '{"tool_input":{}}' | CLAUDE_PROJECT_DIR="$vacio" "$H" 2>/dev/null)" ""

echo "7. vía Bash: gh api -X PUT …/pulls/N/merge y gh pr merge N"
tiene "gh api -X PUT"            "$(ctx 'gh api -X PUT repos/o/r/pulls/612/merge -f merge_method=squash' "$API_OK")" "#612"
tiene "gh api --method PUT"      "$(ctx 'gh api --method PUT repos/o/r/pulls/7/merge' "$API_OK")" "#7"
tiene "gh api -XPUT pegado"      "$(ctx 'gh api -XPUT repos/o/r/pulls/8/merge' "$API_OK")" "#8"
tiene "dice cómo editar sin MCP" "$(ctx 'gh api -X PUT repos/o/r/pulls/9/merge' "$API_OK")" "gh api -X PATCH repos/{owner}/{repo}/pulls/9"
tiene "gh pr merge 615"          "$(ctx 'gh pr merge 615 --merge' "$CLI_OK")" "#615"
tiene "gh pr merge #616"         "$(ctx 'gh pr merge #616 --squash' "$CLI_OK")" "#616"

echo "8. vía Bash, comandos que NO mergean: salida vacía"
ok "GET de …/merge"         "$(bash_run 'gh api repos/o/r/pulls/612/merge' "$API_OK")" ""
ok "PUT a auto_merge"       "$(bash_run 'gh api -X PUT repos/o/r/pulls/612/ccr/auto_merge -f merge_method=squash' "$API_OK")" ""
ok "PATCH del cuerpo"       "$(bash_run 'gh api -X PATCH repos/o/r/pulls/612 -f body=x' "$API_OK")" ""
ok "git merge"              "$(bash_run 'git merge --no-edit FETCH_HEAD' "$API_OK")" ""
ok "comando sin relación"   "$(bash_run 'npm test' "$API_OK")" ""

echo "9. vía Bash, solo MENCIONAN el merge (heredoc, echo, grep): salida vacía"
ok "echo que lo cita"        "$(bash_run 'echo "gh api -X PUT repos/o/r/pulls/5/merge"' "$API_OK")" ""
ok "grep que lo busca"       "$(bash_run "grep -n 'gh pr merge 5' CLAUDE.md" "$CLI_OK")" ""
ok "heredoc que lo documenta" "$(bash_run $'cat > notas.sh <<\'X\'\ntiene "x" "$(ctx \'gh api -X PUT repos/o/r/pulls/612/merge\')"\nX' "$API_OK")" ""

echo "10. vía Bash, merge real encadenado: sí cuenta"
tiene "cd && gh api -X PUT"   "$(ctx 'cd repo && gh api -X PUT repos/o/r/pulls/5/merge' "$API_OK")" "#5"
tiene "push && gh pr merge"   "$(ctx 'git push && gh pr merge 77 --merge' "$CLI_OK")" "#77"
tiene "en su propia línea"    "$(ctx $'git fetch origin\ngh api -X PUT repos/o/r/pulls/78/merge -f merge_method=merge' "$API_OK")" "#78"

echo "11. vía Bash, merge sin PRUEBA en la salida: salida vacía"
ok "falló (sin merged:true)"  "$(bash_run 'gh api -X PUT repos/o/r/pulls/5/merge' '{"message":"Pull Request is not mergeable"}')" ""
ok "&& citado entre comillas (el falso positivo real)" "$(bash_run $'tiene "x" "$(ctx \'cd repo && gh api -X PUT repos/o/r/pulls/5/merge\')"' '  OK   x')" ""

echo; [ "$fallos" -eq 0 ] && echo "TODO OK" || { echo "$fallos FALLO(S)"; exit 1; }
