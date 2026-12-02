#!/usr/bin/env bash
# Baixa campanhas, conjuntos, anúncios e métricas de uma conta (ou de todas)
# para ads/dados/meta/<cliente>/<data>_<periodo>/ e gera um resumo.csv.
#
#   ads/bin/relatorio.sh                       # conta do .env, últimos 7 dias
#   ads/bin/relatorio.sh -c padaria -p last_30d
#   ads/bin/relatorio.sh --todos -p last_month
#   ads/bin/relatorio.sh -c padaria --desde 2026-11-01 --ate 2026-11-30
set -euo pipefail
source "$(dirname "$0")/_comum.sh"

uso() { sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit "${1:-0}"; }

clientes=(); periodo="last_7d"; desde=""; ate=""
while [ $# -gt 0 ]; do
  case "$1" in
    -c|--cliente) clientes+=("$2"); shift 2 ;;
    --todos) while IFS= read -r c; do clientes+=("$c"); done < <(listar_clientes); shift ;;
    -p|--periodo) periodo="$2"; shift 2 ;;
    --desde) desde="$2"; shift 2 ;;
    --ate) ate="$2"; shift 2 ;;
    -h|--help) uso ;;
    *) echo "opção desconhecida: $1" >&2; uso 1 ;;
  esac
done
if [ -n "$desde" ] || [ -n "$ate" ]; then
  [ -n "$desde" ] && [ -n "$ate" ] || erro "use --desde e --ate juntos"
  datas=(--since "$desde" --until "$ate"); rotulo="${desde}_a_${ate}"
else
  datas=(--date-preset "$periodo"); rotulo="$periodo"
fi

carregar_env
exigir_meta_cli
command -v python3 >/dev/null 2>&1 || erro "python3 não encontrado (necessário para o resumo.csv)"

METRICAS="campaign_name,spend,impressions,reach,frequency,clicks,inline_link_clicks,ctr,cpc,cpm,actions,cost_per_action_type"
CAMPOS_CAMPANHA="id,name,status,effective_status,objective,daily_budget,lifetime_budget,budget_remaining,start_time,stop_time"

baixar_conta() {
  local nome="$1" conta="$2"
  local destino="$ADS_DIR/dados/meta/$nome/$(date +%F)_$rotulo"
  mkdir -p "$destino/insights_campanhas"
  echo "== $nome ($conta) → ${destino#$ADS_DIR/}"
  export AD_ACCOUNT_ID="$conta"

  meta -o json ads campaign list --limit 500 --fields "$CAMPOS_CAMPANHA" > "$destino/campanhas.json"
  meta -o json ads adset list --limit 500 > "$destino/conjuntos.json"
  meta -o json ads ad list --limit 500 > "$destino/anuncios.json"
  meta -o json ads insights get "${datas[@]}" --fields "${METRICAS#campaign_name,}" > "$destino/insights_conta.json"
  meta -o json ads insights get "${datas[@]}" --time-increment daily --limit 500 \
    --fields spend,impressions,reach,clicks,ctr,cpc,cpm,actions > "$destino/insights_diario.json"

  python3 "$ADS_DIR/bin/resumo.py" ids "$destino/campanhas.json" | while IFS= read -r id; do
    meta -o json ads insights get "${datas[@]}" --campaign-id "$id" --fields "$METRICAS" \
      > "$destino/insights_campanhas/$id.json" 2>/dev/null \
      || { rm -f "$destino/insights_campanhas/$id.json"; aviso "sem métricas para a campanha $id"; }
  done

  python3 "$ADS_DIR/bin/resumo.py" csv "$destino" > "$destino/resumo.csv"
  ok "$(($(wc -l < "$destino/resumo.csv") - 1)) campanha(s) em ${destino#$ADS_DIR/}/resumo.csv"
}

if [ ${#clientes[@]} -eq 0 ]; then
  [ -n "${AD_ACCOUNT_ID:-}" ] || erro "defina AD_ACCOUNT_ID no .env ou use -c <cliente>"
  baixar_conta "${AD_ACCOUNT_ID}" "$AD_ACCOUNT_ID"
else
  for c in "${clientes[@]}"; do
    baixar_conta "$c" "$(conta_do_cliente "$c")" || aviso "falhou para $c, seguindo para o próximo"
  done
fi
