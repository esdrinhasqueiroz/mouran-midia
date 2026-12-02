#!/usr/bin/env bash
# Instala a CLI da Meta e prepara os arquivos de configuração. Pode rodar de novo
# a qualquer momento (atualiza a CLI e não sobrescreve o que já foi preenchido).
set -euo pipefail
source "$(dirname "$0")/_comum.sh"

case "$(uname -s)" in
  Linux|Darwin) ;;
  *) erro "a CLI da Meta só roda em Linux/macOS. No Windows, use o WSL: wsl --install -d Ubuntu" ;;
esac

if ! command -v uv >/dev/null 2>&1; then
  echo "Instalando o uv (gerenciador de Python)..."
  curl -LsSf https://astral.sh/uv/install.sh | sh
  export PATH="$HOME/.local/bin:$PATH"
fi
ok "uv $(uv --version | awk '{print $2}')"

echo "Instalando/atualizando a CLI meta-ads..."
uv tool install --upgrade meta-ads --python 3.12 >/dev/null
export PATH="$HOME/.local/bin:$PATH"
ok "meta $(meta --version 2>/dev/null | awk '{print $NF}')"

if [ ! -f "$ENV_FILE" ]; then
  cp "$ADS_DIR/.env.example" "$ENV_FILE"
  chmod 600 "$ENV_FILE"
  ok "criado ads/.env — preencha ACCESS_TOKEN e AD_ACCOUNT_ID"
else
  ok "ads/.env já existe (mantido)"
fi

if [ ! -f "$CONTAS_FILE" ]; then
  cp "$ADS_DIR/contas.conf.example" "$CONTAS_FILE"
  ok "criado ads/contas.conf — cadastre os apelidos dos clientes"
else
  ok "ads/contas.conf já existe (mantido)"
fi

case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *)
  aviso "adicione ~/.local/bin ao PATH: echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.bashrc" ;;
esac

echo
echo "Próximo passo: preencha ads/.env e rode ads/bin/checar.sh"
