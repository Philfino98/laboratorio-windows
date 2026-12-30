#!/bin/bash
# Guarda o que o teste ja mostrou, para eu nao precisar esperar o fim. So mexe na referencia refs/parcial/<teste>.
saida="$1"; nome="$2"; url="$3"
while sleep 420; do
  t=$(mktemp -d); mkdir -p "$t/$nome"
  cp "$saida"/*.json "$saida"/*.txt "$saida"/*.jpg "$t/$nome/" 2>/dev/null
  cd "$t" && git init -q . && git add -A && git -c user.name=laboratorio -c user.email=laboratorio@users.noreply.github.com commit -qm "Parcial $nome" && git push -q -f "$url" "HEAD:refs/parcial/$nome" 2>/dev/null
  cd / && rm -rf "$t"
done
