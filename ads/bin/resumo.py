#!/usr/bin/env python3
"""Lê os JSON baixados por relatorio.sh e gera um CSV por campanha.

    resumo.py ids  <campanhas.json>     -> imprime um ID de campanha por linha
    resumo.py csv  <pasta do relatório> -> imprime o CSV no stdout
"""
import csv
import json
import sys
from pathlib import Path

# Tipos de ação mais usados por agência de tráfego. Ajuste conforme o objetivo.
RESULTADOS = {
    "leads": ["lead", "onsite_conversion.lead_grouped", "offsite_conversion.fb_pixel_lead"],
    "conversas": ["onsite_conversion.messaging_conversation_started_7d"],
    "compras": ["purchase", "offsite_conversion.fb_pixel_purchase", "omni_purchase"],
}


def linhas(caminho):
    """Aceita lista pura ou resposta da API no formato {"data": [...]}."""
    try:
        dados = json.loads(Path(caminho).read_text(encoding="utf-8") or "[]")
    except (OSError, json.JSONDecodeError):
        return []
    if isinstance(dados, dict):
        dados = dados.get("data", [dados])
    return [d for d in dados if isinstance(d, dict)]


def num(valor):
    try:
        return float(valor)
    except (TypeError, ValueError):
        return 0.0


def soma_acoes(acoes, tipos):
    vistos = {a.get("action_type"): num(a.get("value")) for a in acoes or []}
    # Os tipos de uma mesma família se sobrepõem; usa o maior em vez de somar.
    return max((vistos.get(t, 0.0) for t in tipos), default=0.0)


def reais(centavos):
    return f"{num(centavos) / 100:.2f}" if centavos not in (None, "") else ""


def csv_relatorio(pasta):
    pasta = Path(pasta)
    campanhas = {c.get("id"): c for c in linhas(pasta / "campanhas.json")}
    campos = ["campanha_id", "campanha", "status", "objetivo", "orcamento_diario",
              "orcamento_total", "gasto", "impressoes", "alcance", "frequencia",
              "cliques_link", "ctr", "cpc", "cpm", *RESULTADOS, *(f"custo_por_{k[:-1]}" for k in RESULTADOS)]
    saida = csv.DictWriter(sys.stdout, fieldnames=campos)
    saida.writeheader()
    for cid, camp in campanhas.items():
        ins = next(iter(linhas(pasta / "insights_campanhas" / f"{cid}.json")), {})
        gasto = num(ins.get("spend"))
        linha = {
            "campanha_id": cid,
            "campanha": camp.get("name") or ins.get("campaign_name", ""),
            "status": camp.get("effective_status") or camp.get("status", ""),
            "objetivo": camp.get("objective", ""),
            "orcamento_diario": reais(camp.get("daily_budget")),
            "orcamento_total": reais(camp.get("lifetime_budget")),
            "gasto": f"{gasto:.2f}",
            "impressoes": int(num(ins.get("impressions"))),
            "alcance": int(num(ins.get("reach"))),
            "frequencia": f"{num(ins.get('frequency')):.2f}",
            "cliques_link": int(num(ins.get("inline_link_clicks"))),
            "ctr": f"{num(ins.get('ctr')):.2f}",
            "cpc": f"{num(ins.get('cpc')):.2f}",
            "cpm": f"{num(ins.get('cpm')):.2f}",
        }
        for nome, tipos in RESULTADOS.items():
            qtd = soma_acoes(ins.get("actions"), tipos)
            linha[nome] = int(qtd)
            linha[f"custo_por_{nome[:-1]}"] = f"{gasto / qtd:.2f}" if qtd else ""
        saida.writerow(linha)


if __name__ == "__main__":
    if len(sys.argv) != 3 or sys.argv[1] not in ("ids", "csv"):
        sys.exit(__doc__)
    if sys.argv[1] == "ids":
        for c in linhas(sys.argv[2]):
            if c.get("id"):
                print(c["id"])
    else:
        csv_relatorio(sys.argv[2])
