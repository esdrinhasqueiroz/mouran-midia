<#
Grava o que está na área de transferência no cofre de chaves, sem exibir o valor.

  1. Clique em "Copiar" na tela do token.
  2. No PowerShell, na pasta do projeto:
       powershell -ExecutionPolicy Bypass -File ads\windows\salvar-chave.ps1 -Nome META_ACCESS_TOKEN

Cofre: %USERPROFILE%\.config\conexao-ads\chaves (fora de qualquer projeto).
Uma linha por chave, no formato NOME=valor. Rodar de novo com o mesmo nome substitui o valor.
#>
param(
  [Parameter(Mandatory = $true)]
  [ValidatePattern('^[A-Z][A-Z0-9_]*$')]
  [string]$Nome
)
$ErrorActionPreference = 'Stop'

$dir = Join-Path $HOME '.config\conexao-ads'
$arq = Join-Path $dir 'chaves'
New-Item -ItemType Directory -Force -Path $dir | Out-Null

$valor = Get-Clipboard -Raw
if ([string]::IsNullOrWhiteSpace($valor)) {
  Write-Host 'Erro: área de transferência vazia. Clique em Copiar e rode de novo.' -ForegroundColor Red
  exit 1
}
# Remove espaços, quebras de linha e caracteres invisíveis que vêm junto na cópia.
$valor = $valor -replace '[\s​‌‍﻿]', ''

if ($valor.Length -lt 20) {
  Write-Host "Erro: o conteúdo copiado não parece uma chave ($($valor.Length) caracteres)." -ForegroundColor Red
  exit 1
}
if ($Nome -like 'META_*' -and -not $valor.StartsWith('EAA')) {
  Write-Host 'Aviso: token da Meta costuma começar com EAA. Confira se copiou o token certo.' -ForegroundColor Yellow
}

$linhas = @()
if (Test-Path -LiteralPath $arq) {
  $linhas = @(Get-Content -LiteralPath $arq | Where-Object { $_ -notmatch "^$Nome=" })
}
$linhas += "$Nome=$valor"
# UTF-8 sem BOM e quebra de linha Unix, para o WSL ler igual.
[IO.File]::WriteAllText($arq, (($linhas -join "`n") + "`n"), (New-Object Text.UTF8Encoding $false))

# Só o usuário atual lê e escreve o arquivo.
& icacls $arq /inheritance:r /grant:r "$($env:USERDOMAIN)\$($env:USERNAME):(R,W)" | Out-Null

Set-Clipboard -Value ' '
Write-Host "OK: $Nome gravado no cofre ($($valor.Length) caracteres). Área de transferência limpa." -ForegroundColor Green
