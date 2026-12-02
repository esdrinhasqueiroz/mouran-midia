# /// script
# requires-python = ">=3.10"
# dependencies = ["google-auth-oauthlib>=1.2"]
# ///
"""Gera o GOOGLE_ADS_REFRESH_TOKEN. Abre o navegador uma vez para autorizar.

Pré-requisito: GOOGLE_ADS_CLIENT_ID e GOOGLE_ADS_CLIENT_SECRET preenchidos em ads/.env
(credencial OAuth do tipo "App para computador", app publicado — fora do modo Teste).

    uv run ads/google/gerar_refresh_token.py

O token é gravado direto em ads/.env e não é impresso na tela.
"""
import re
import sys
from pathlib import Path

from google_auth_oauthlib.flow import InstalledAppFlow

ENV = Path(__file__).resolve().parent.parent / ".env"
ESCOPO = ["https://www.googleapis.com/auth/adwords"]


def ler_env():
    valores = {}
    for linha in ENV.read_text(encoding="utf-8").splitlines():
        linha = linha.rstrip("\r")
        if "=" in linha and not linha.lstrip().startswith("#"):
            chave, valor = linha.split("=", 1)
            valores[chave.strip()] = valor.strip().strip("'\"")
    return valores


def gravar(chave, valor):
    texto = ENV.read_text(encoding="utf-8").replace("\r\n", "\n")
    linha = f"{chave}={valor}"
    if re.search(rf"^{chave}=.*$", texto, flags=re.M):
        texto = re.sub(rf"^{chave}=.*$", lambda _: linha, texto, flags=re.M)
    else:
        texto = texto.rstrip("\n") + f"\n{linha}\n"
    ENV.write_text(texto, encoding="utf-8")


def main():
    if not ENV.exists():
        sys.exit("ads/.env não encontrado. Rode: cp ads/.env.example ads/.env")
    env = ler_env()
    cid, secret = env.get("GOOGLE_ADS_CLIENT_ID"), env.get("GOOGLE_ADS_CLIENT_SECRET")
    if not cid or not secret:
        sys.exit("Preencha GOOGLE_ADS_CLIENT_ID e GOOGLE_ADS_CLIENT_SECRET em ads/.env")

    fluxo = InstalledAppFlow.from_client_config(
        {"installed": {
            "client_id": cid,
            "client_secret": secret,
            "auth_uri": "https://accounts.google.com/o/oauth2/auth",
            "token_uri": "https://oauth2.googleapis.com/token",
        }},
        scopes=ESCOPO,
    )
    # access_type=offline + prompt=consent: sem os dois o refresh token não vem.
    cred = fluxo.run_local_server(port=0, access_type="offline", prompt="consent")
    if not cred.refresh_token:
        sys.exit("O Google não devolveu refresh token. Revogue o acesso em "
                 "myaccount.google.com/permissions e rode de novo.")
    gravar("GOOGLE_ADS_REFRESH_TOKEN", cred.refresh_token)
    print("✓ GOOGLE_ADS_REFRESH_TOKEN gravado em ads/.env")


if __name__ == "__main__":
    main()
