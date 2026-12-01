"""Semeia a tabela `trechos` do Supabase com a saida da pipeline (issue #60).

Rodar da raiz do repositorio:

    python tools/pipeline/export_trechos.py --geojson cm.geojson --out trechos.ndjson
    python tools/pipeline/semear_supabase.py --arquivo trechos.ndjson

Destino:

- Supabase local (`supabase start`): o padrao, http://127.0.0.1:54321.
- Projeto publicado: `--url https://<projeto>.supabase.co`.

A chave **secreta** (secret key / service_role, em Project Settings > API Keys,
ou `supabase status` no local) vai pela variavel de ambiente
`SUPABASE_SECRET_KEY`, nunca por argumento (argumento fica no historico do
terminal):

    $env:SUPABASE_SECRET_KEY = "<secret key>"      # PowerShell
    export SUPABASE_SECRET_KEY="<secret key>"      # bash

A chave secreta ignora o RLS: e justamente por isso que as politicas do banco
nao deixam cliente nenhum gravar em `trechos`. A linha gravada tem a MESMA forma
que `lib/services/trechos_repository.dart` le (`trechoDaLinha`).

So usa a biblioteca padrao (urllib): nao ha nada para instalar.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any, Callable, Iterable, Iterator

from export_trechos import caminho_seguro

#: Tabela gravada (a mesma lida por `lib/services/trechos_repository.dart`).
TABELA = "trechos"

ARQUIVO_PADRAO = Path("trechos.ndjson")
URL_PADRAO = "http://127.0.0.1:54321"
VARIAVEL_CHAVE = "SUPABASE_SECRET_KEY"

#: Linhas por requisicao de upsert.
TAMANHO_LOTE = 500


def validar_url(url: str) -> str:
    """URL base do projeto (so http/https, sem caminho, query ou credenciais)."""
    texto = (url or "").strip().rstrip("/")
    partes = urllib.parse.urlsplit(texto)
    if (
        partes.scheme not in ("http", "https")
        or not partes.hostname
        or partes.username
        or partes.password
        or partes.path
        or partes.query
        or partes.fragment
    ):
        raise ValueError(f"url do Supabase invalida: {url!r}")
    return texto


def para_linha(documento: dict[str, Any]) -> dict[str, Any]:
    """Uma linha do NDJSON -> linha da tabela `trechos`."""
    if not isinstance(documento, dict):
        raise ValueError("linha do NDJSON nao e um objeto JSON")

    identificador = documento.get("id")
    if not isinstance(identificador, str) or not identificador:
        raise ValueError(f"documento sem id: {documento!r}")

    centroide = documento.get("centroide")
    if not isinstance(centroide, list) or len(centroide) != 2:
        raise ValueError(f"{identificador}: centroide invalido: {centroide!r}")

    geometria = documento.get("geometria") or []
    if not isinstance(geometria, list) or len(geometria) < 2:
        raise ValueError(f"{identificador}: geometria precisa de 2+ vertices")

    geohash_consulta = documento.get("geohashConsulta")
    if not isinstance(geohash_consulta, str) or not geohash_consulta:
        raise ValueError(f"{identificador}: sem geohashConsulta")

    return {
        "id": identificador,
        "via": documento.get("via"),
        "classe": documento.get("classe"),
        "municipio": documento.get("municipio"),
        "uf": documento.get("uf"),
        "geometria": [[float(p[0]), float(p[1])] for p in geometria],
        "centroide_lat": float(centroide[0]),
        "centroide_lng": float(centroide[1]),
        "geohash_consulta": geohash_consulta,
        "release": documento.get("release"),
        "atualizado_em": documento.get("atualizadoEm"),
    }


def ler_linhas(caminho: Path) -> Iterator[dict[str, Any]]:
    """Le o NDJSON do export, uma linha (trecho) por vez."""
    with caminho.open(encoding="utf-8") as arquivo:
        for numero, linha in enumerate(arquivo, start=1):
            texto = linha.strip()
            if not texto:
                continue
            try:
                documento = json.loads(texto)
            except json.JSONDecodeError as erro:
                raise ValueError(f"linha {numero} nao e JSON: {erro}") from erro

            try:
                yield para_linha(documento)
            except ValueError as erro:
                raise ValueError(f"linha {numero}: {erro}") from erro


def escrever(
    enviar: Callable[[list[dict[str, Any]]], None],
    linhas: Iterable[dict[str, Any]],
    tamanho_lote: int = TAMANHO_LOTE,
) -> int:
    """Manda as linhas em lotes de `tamanho_lote`; devolve quantas gravou."""
    gravados = 0
    lote: list[dict[str, Any]] = []
    for linha in linhas:
        lote.append(linha)
        if len(lote) == tamanho_lote:
            enviar(lote)
            gravados += len(lote)
            print(f"  {gravados} trechos gravados")
            lote = []
    if lote:
        enviar(lote)
        gravados += len(lote)
    return gravados


class ClienteRest:
    """Chamadas ao PostgREST do Supabase com a chave secreta."""

    def __init__(self, url: str, chave: str) -> None:
        self._base = f"{validar_url(url)}/rest/v1/{TABELA}"
        if not chave:
            raise SystemExit(
                f"defina a variavel {VARIAVEL_CHAVE} com a secret key do projeto"
            )
        self._chave = chave

    def _requisicao(self, metodo: str, url: str, corpo: Any = None) -> None:
        dados = None if corpo is None else json.dumps(corpo).encode("utf-8")
        requisicao = urllib.request.Request(url, data=dados, method=metodo)
        requisicao.add_header("apikey", self._chave)
        requisicao.add_header("Authorization", f"Bearer {self._chave}")
        requisicao.add_header("Content-Type", "application/json")
        # upsert: rodar de novo atualiza os trechos em vez de duplicar
        requisicao.add_header(
            "Prefer", "resolution=merge-duplicates,return=minimal"
        )
        try:
            with urllib.request.urlopen(requisicao, timeout=60):
                pass
        except urllib.error.HTTPError as erro:
            detalhe = erro.read().decode("utf-8", "replace")
            raise SystemExit(f"{metodo} {TABELA}: HTTP {erro.code}: {detalhe}")

    def enviar(self, lote: list[dict[str, Any]]) -> None:
        self._requisicao("POST", self._base, lote)

    def limpar(self) -> None:
        # o PostgREST exige filtro no DELETE; `id not null` pega todas as linhas
        self._requisicao("DELETE", f"{self._base}?id=not.is.null")


def criar_parser() -> argparse.ArgumentParser:
    """Argumentos da CLI (separado de `main` para os testes lerem os padroes)."""
    parser = argparse.ArgumentParser(description="trechos -> Supabase")
    parser.add_argument(
        "--arquivo",
        type=Path,
        default=ARQUIVO_PADRAO,
        help="NDJSON gerado pelo export_trechos.py",
    )
    parser.add_argument(
        "--url",
        default=os.environ.get("SUPABASE_URL") or URL_PADRAO,
        help="URL do projeto (padrao: SUPABASE_URL ou o Supabase local)",
    )
    parser.add_argument(
        "--limpar",
        action="store_true",
        help="apaga os trechos existentes antes de gravar",
    )
    return parser


def main() -> int:
    argumentos = criar_parser().parse_args()

    origem = caminho_seguro(argumentos.arquivo)
    if not origem.is_file():
        print(f"nao achei o NDJSON: {origem}", file=sys.stderr)
        print(
            "rode antes: python tools/pipeline/export_trechos.py --out trechos.ndjson",
            file=sys.stderr,
        )
        return 1

    cliente = ClienteRest(argumentos.url, os.environ.get(VARIAVEL_CHAVE, ""))
    print(f"supabase: {validar_url(argumentos.url)}")

    if argumentos.limpar:
        cliente.limpar()
        print(f"{TABELA}: linhas antigas removidas")

    gravados = escrever(cliente.enviar, ler_linhas(origem))
    print(f"{TABELA}: {gravados} trechos gravados de {origem}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
