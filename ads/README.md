# Ads via API — Meta Ads (e Google Ads)

Ler e gerenciar as contas de anúncio dos clientes pelo terminal, usando a CLI
oficial da Meta (`meta-ads`). Os tokens ficam em `ads/.env`, que **nunca** vai para o git.

```
ads/
├── .env.example          # nomes das variáveis (copie para .env e preencha)
├── contas.conf.example   # apelido do cliente = ID da conta (copie para contas.conf)
├── bin/
│   ├── setup.sh          # instala uv + CLI meta e cria .env / contas.conf
│   ├── checar.sh         # diagnóstico: .env, token, acesso às contas
│   ├── meta              # atalho da CLI: carrega o .env e escolhe o cliente (-c)
│   ├── relatorio.sh      # baixa campanhas + métricas e gera resumo.csv
│   └── resumo.py         # usado pelo relatorio.sh
├── windows/
│   ├── salvar-chave.ps1  # área de transferência → cofre, sem exibir
│   └── testar-meta.ps1   # leitura de teste com o token do cofre
├── google/
│   └── gerar_refresh_token.py
└── dados/                # saída dos relatórios (ignorada pelo git)
```

> **Windows:** a CLI da Meta só roda em Linux/macOS. Instale o WSL uma vez
> (`wsl --install -d Ubuntu` no PowerShell) e rode tudo dentro do Ubuntu.

---

## Windows sem WSL (recomendado para começar)

As chaves ficam num **cofre fora do projeto**: `%USERPROFILE%\.config\conexao-ads\chaves`.
Nunca cole token no chat nem em arquivo dentro do projeto.

```powershell
# 1. clique em "Copiar" na tela do token e rode (grava sem exibir e limpa a área de transferência):
powershell -ExecutionPolicy Bypass -File ads\windows\salvar-chave.ps1 -Nome META_ACCESS_TOKEN

# 2. teste: dono do token, tipo, validade, permissões e contas que ele enxerga
powershell -ExecutionPolicy Bypass -File ads\windows\testar-meta.ps1
powershell -ExecutionPolicy Bypass -File ads\windows\testar-meta.ps1 -Conta act_1234567890
```

Pronto quando o teste mostrar **Tipo: SYSTEM_USER**, **Expira: nunca** e as contas dos clientes.
Os scripts de `ads/bin` (CLI `meta`, relatórios) exigem WSL. Dentro dele, aponte para o mesmo cofre:
`export CONEXAO_ADS_CHAVES=/mnt/c/Users/<você>/.config/conexao-ads/chaves`.

## 1. Configurar a Meta (uma vez por Business Manager, ~40 min)

A ordem importa: pular um passo faz a geração do token abrir **sem nenhuma permissão disponível**.

1. **Criar o app:** em developers.facebook.com, vá em *Criar app → Outro → Empresa* e
   vincule ao **mesmo BM** que tem as contas. Casos de uso: *Criar e gerenciar anúncios*,
   *Mensurar desempenho* e *Capturar leads* (se usar formulários). Não precisa publicar nem enviar para revisão.
2. **Criar o usuário do sistema:** em *Configurações do Negócio → Usuários → Usuários do sistema → Adicionar*,
   com a função **Admin**, no mesmo BM.
3. **Atribuir ativos ao usuário do sistema** com *Adicionar ativos*:
   - as **contas de anúncio**, com acesso total;
   - o **app** do passo 1, na aba *Apps*, com **"Gerenciar app"**. É aqui que todo mundo trava.
4. **Gerar o token:** clique em *Gerar novo token*, escolha o app e a expiração **"Nunca"**, e marque:
   `ads_read`, `ads_management`, `business_management`, `leads_retrieval`,
   `pages_show_list`, `pages_read_engagement`.
   O token aparece **uma única vez**.
5. **ID da conta:** está na URL do Gerenciador de Anúncios (`act=<ID>`). É diferente do Business ID.

> **Contas de clientes em outros BMs:** peça ao cliente para compartilhar a conta de
> anúncio com o BM da Mouran **como parceiro** e atribua a conta ao usuário do sistema.
> Assim um único token cobre todos os clientes.

## 2. Instalar e testar

```bash
ads/bin/setup.sh          # instala a CLI e cria ads/.env e ads/contas.conf
```

Preencha `ads/.env` num editor de código:

```
ACCESS_TOKEN=<token do passo 4>
AD_ACCOUNT_ID=act_<id da conta padrão>
```

E cadastre os clientes em `ads/contas.conf`:

```
padaria=act_1234567890
academia=act_9876543210
```

```bash
ads/bin/checar.sh         # valida o .env e faz uma chamada real à API
```

> Cole o token, salve e não selecione o valor com o mouse: um assistente de IA no
> editor pode registrar o que você seleciona. Se o token vazar, gere outro e revogue o antigo.

## 3. Usar

O atalho `ads/bin/meta` funciona igual à CLI `meta`, mas carrega o `.env` e aceita `-c <cliente>`.

### Ler

```bash
ads/bin/meta -c padaria ads campaign list --limit 50
ads/bin/meta -c padaria ads adset list <CAMPAIGN_ID>
ads/bin/meta -c padaria ads insights get --date-preset last_7d
ads/bin/meta -c padaria ads insights get --campaign-id <ID> --time-increment daily
ads/bin/meta -c padaria ads insights get --breakdown age --breakdown gender
ads/bin/meta -c padaria -o json ads campaign list > campanhas.json
ads/bin/meta ads adaccount list            # todas as contas que o token enxerga
```

### Relatórios

```bash
ads/bin/relatorio.sh -c padaria                         # últimos 7 dias
ads/bin/relatorio.sh --todos -p last_month              # todos os clientes do contas.conf
ads/bin/relatorio.sh -c padaria --desde 2026-11-01 --ate 2026-11-30
```

Cada execução cria `ads/dados/meta/<cliente>/<data>_<periodo>/` com:
`campanhas.json`, `conjuntos.json`, `anuncios.json`, `insights_conta.json`,
`insights_diario.json`, `insights_campanhas/<id>.json` e **`resumo.csv`**
(gasto, impressões, alcance, CTR, CPC, CPM, leads, conversas, compras e o custo por resultado).
O CSV abre direto no Excel ou no Google Sheets.

### Gerenciar

Todo comando que altera a conta pede confirmação, mostrando a conta e o comando.
Teste antes com `--execution-options validate_only`: a Meta valida o comando sem aplicar nada.

```bash
# pausar / ativar
ads/bin/meta -c padaria ads campaign update <ID> --status PAUSED
ads/bin/meta -c padaria ads campaign update <ID> --status ACTIVE

# orçamento — em CENTAVOS (15000 = R$ 150,00)
ads/bin/meta -c padaria ads campaign update <ID> --daily-budget 15000 --execution-options validate_only
ads/bin/meta -c padaria ads campaign update <ID> --daily-budget 15000

# criar (nasce PAUSADA por padrão; ative depois com update --status ACTIVE)
ads/bin/meta -c padaria ads campaign create --name "Leads Dez" --objective OUTCOME_LEADS --daily-budget 5000
ads/bin/meta ads adset create --help
ads/bin/meta ads ad create --help
```

Em automação (cron, CI), defina `META_SEM_CONFIRMAR=1` para pular a confirmação.

### Automatizar (exemplo com cron)

Relatório de todos os clientes toda segunda às 7h:

```cron
0 7 * * 1  cd /caminho/mouran-midia && ads/bin/relatorio.sh --todos -p last_7d >> ads/dados/cron.log 2>&1
```

---

## Google Ads (em preparação)

As variáveis já estão no `.env.example`. Comece pelo pedido de **Acesso Básico**, porque a aprovação leva até 5 dias úteis.

1. **Token de desenvolvedor:** na MCC, em *Ferramentas → Configuração → API Center*. Ele sai como *Acesso de Teste*.
2. **Acesso Básico:** pelo formulário em support.google.com/adspolicy/contact/new_token_application.
   Ele pede o **número do projeto Cloud** (11 a 12 dígitos) e um documento (.pdf/.doc) descrevendo a ferramenta.
   Marque só *Relatórios* e *Gestão de campanha* (nunca criação de contas), com usuários apenas internos.
   O documento precisa ser coerente com o que foi marcado.
3. **Google Cloud:** crie um projeto e ative a *Google Ads API*. Na tela de consentimento, escolha o tipo **Externo**
   e preencha só o mínimo, sem logo nem domínio. Adicione o seu e-mail em *Usuários de teste*.
4. **Credencial:** *ID do cliente OAuth* do tipo **App para computador**. Ela gera `GOOGLE_ADS_CLIENT_ID` e `GOOGLE_ADS_CLIENT_SECRET`.
5. **Publique o app** (console.cloud.google.com/auth/audience). Em modo Teste, o token expira a cada 7 dias.
6. **Refresh token:**
   ```bash
   uv run ads/google/gerar_refresh_token.py
   ```
7. `GOOGLE_ADS_LOGIN_CUSTOMER_ID` é o ID da MCC, **sem traços**.

Com o Acesso Básico aprovado, a CLI sugerida é a [gaarf](https://github.com/google/ads-api-report-fetcher) (oficial do Google).

---

## Quando der errado

| Sintoma | Causa | Solução |
|---|---|---|
| `No matching distribution found` | Python antigo (a CLI exige 3.12+) | Instale via `ads/bin/setup.sh` (o uv baixa o Python certo) |
| `no wheels matching win_amd64` | A CLI não tem versão para Windows | Rode dentro do WSL |
| "Nenhuma permissão disponível" ao gerar o token | O usuário do sistema não tem função no app | Atribua o app com **"Gerenciar app"** |
| `could not parse statement` | Linhas soltas ou duplicadas no `.env` | Deixe só `VARIAVEL=valor`, comentários e linhas vazias (`checar.sh` aponta a linha) |
| `No ad account configured` | `AD_ACCOUNT_ID` vazio ou cliente sem conta | Confira o `.env` / `contas.conf` |
| Credencial válida é recusada | `.env` salvo com CRLF (Windows) | `sed -i 's/\r$//' ads/.env` |
| Conta não aparece no `adaccount list` | A conta não foi atribuída ao usuário do sistema | Adicione-a em *Adicionar ativos* |
| `Erro 403: access_denied` (Google) | O app está em modo teste e o e-mail não está na lista | Adicione o e-mail em *Usuários de teste* |
| Autenticação do Google quebra toda semana | O app OAuth está em modo "Teste" | Publique o app e gere o token de novo |
