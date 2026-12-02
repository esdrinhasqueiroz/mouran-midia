# Funções compartilhadas pelos scripts de ads/bin. Não execute direto.

ADS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="$ADS_DIR/.env"
CONTAS_FILE="$ADS_DIR/contas.conf"

erro() { printf '\033[31mErro:\033[0m %s\n' "$*" >&2; exit 1; }
aviso() { printf '\033[33mAviso:\033[0m %s\n' "$*" >&2; }
ok() { printf '\033[32m✓\033[0m %s\n' "$*"; }

# Lê ads/.env e exporta as variáveis, removendo \r (arquivo salvo no Windows)
# e aspas em volta do valor. Variáveis já definidas no ambiente têm prioridade.
carregar_env() {
  [ -f "$ENV_FILE" ] || erro "ads/.env não encontrado. Rode: cp ads/.env.example ads/.env"
  local linha chave valor
  while IFS= read -r linha || [ -n "$linha" ]; do
    linha="${linha%$'\r'}"
    case "$linha" in ''|'#'*) continue ;; esac
    [[ "$linha" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] || continue
    chave="${linha%%=*}"
    valor="${linha#*=}"
    valor="${valor%\"}"; valor="${valor#\"}"
    valor="${valor%\'}"; valor="${valor#\'}"
    [ -n "${!chave:-}" ] && continue
    [ -n "$valor" ] && export "$chave=$valor"
  done < "$ENV_FILE"
  return 0
}

# Lista os apelidos definidos em ads/contas.conf
listar_clientes() {
  [ -f "$CONTAS_FILE" ] || return 0
  sed -e 's/\r$//' -e '/^[[:space:]]*#/d' -e '/^[[:space:]]*$/d' "$CONTAS_FILE" | cut -d= -f1
}

# Devolve o ID da conta (act_...) de um apelido de ads/contas.conf
conta_do_cliente() {
  local apelido="$1" conta
  [ -f "$CONTAS_FILE" ] || erro "ads/contas.conf não existe. Rode: cp ads/contas.conf.example ads/contas.conf"
  conta="$(sed -e 's/\r$//' "$CONTAS_FILE" | grep -E "^${apelido}=" | head -n1 | cut -d= -f2- | tr -d '[:space:]')"
  [ -n "$conta" ] || erro "cliente '$apelido' não está em ads/contas.conf. Disponíveis: $(listar_clientes | tr '\n' ' ')"
  case "$conta" in act_*) ;; *) conta="act_$conta" ;; esac
  printf '%s' "$conta"
}

exigir_meta_cli() {
  command -v meta >/dev/null 2>&1 || erro "CLI 'meta' não instalada. Rode: ads/bin/setup.sh"
}
