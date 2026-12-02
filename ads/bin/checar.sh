#!/usr/bin/env bash
# Diagnóstico da configuração: arquivo .env, token e acesso às contas.
set -uo pipefail
source "$(dirname "$0")/_comum.sh"

falhas=0
falha() { printf '\033[31m✗\033[0m %s\n' "$*"; falhas=$((falhas+1)); }

command -v meta >/dev/null 2>&1 && ok "CLI meta instalada" || falha "CLI meta não encontrada (rode ads/bin/setup.sh)"

if [ ! -f "$ENV_FILE" ]; then
  falha "ads/.env não existe (cp ads/.env.example ads/.env)"
else
  ok "ads/.env encontrado"
  if grep -q $'\r' "$ENV_FILE"; then
    falha "ads/.env tem quebra de linha do Windows (CRLF). Corrija com: sed -i 's/\r\$//' ads/.env"
  fi
  invalidas="$(grep -nvE '^[[:space:]]*(#.*)?$|^[A-Za-z_][A-Za-z0-9_]*=' "$ENV_FILE" | cut -d: -f1 | tr '\n' ' ')"
  [ -n "$invalidas" ] && falha "linhas inválidas no ads/.env: $invalidas(só VARIAVEL=valor, comentário ou vazia)"
  if [ "$(uname -s)" != Darwin ] && [ "$(stat -c %a "$ENV_FILE" 2>/dev/null)" != 600 ]; then
    aviso "permissão do ads/.env não é 600. Sugestão: chmod 600 ads/.env"
  fi
fi

carregar_env 2>/dev/null || true
[ -n "${ACCESS_TOKEN:-}" ] && ok "ACCESS_TOKEN definido" || falha "ACCESS_TOKEN vazio"
case "${AD_ACCOUNT_ID:-}" in
  act_*) ok "AD_ACCOUNT_ID = $AD_ACCOUNT_ID" ;;
  "") falha "AD_ACCOUNT_ID vazio" ;;
  *) falha "AD_ACCOUNT_ID deve começar com act_ (ex.: act_$AD_ACCOUNT_ID)" ;;
esac

if [ -f "$CONTAS_FILE" ]; then
  ok "clientes em ads/contas.conf: $(listar_clientes | tr '\n' ' ')"
else
  aviso "ads/contas.conf não existe (opcional, para trocar de cliente com -c)"
fi

if [ "$falhas" -gt 0 ] || ! command -v meta >/dev/null 2>&1; then
  echo; echo "$falhas problema(s). Corrija antes de testar a API."; exit 1
fi

echo; echo "Testando a API da Meta..."
if meta ads adaccount list --limit 50; then
  ok "token válido — essas são as contas que ele enxerga"
else
  falha "a API recusou. Veja a seção 'Quando der errado' em ads/README.md"
fi
if meta ads campaign list --limit 5; then
  ok "leitura de campanhas da conta $AD_ACCOUNT_ID funcionando"
else
  falha "não leu campanhas de $AD_ACCOUNT_ID (a conta está atribuída ao usuário do sistema?)"
fi
exit $((falhas > 0))
