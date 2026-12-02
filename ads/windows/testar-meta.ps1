<#
Testa o token da Meta lendo o cofre por dentro. Nunca exibe o token.

  powershell -ExecutionPolicy Bypass -File ads\windows\testar-meta.ps1
  powershell -ExecutionPolicy Bypass -File ads\windows\testar-meta.ps1 -Conta act_1234567890
  powershell -ExecutionPolicy Bypass -File ads\windows\testar-meta.ps1 -Csv contas-meta.csv

Mostra: de quem é o token, tipo, validade, permissões, as contas que ele enxerga
e (com -Conta) as campanhas de uma conta. Só leitura.
#>
param(
  [string]$Conta,
  [string]$Csv,
  [string]$Versao = 'v27.0'
)
$ErrorActionPreference = 'Stop'

$arq = Join-Path $HOME '.config\conexao-ads\chaves'
if (-not (Test-Path -LiteralPath $arq)) {
  Write-Host "Erro: cofre não encontrado ($arq). Rode antes o salvar-chave.ps1." -ForegroundColor Red
  exit 1
}
$linha = Get-Content -LiteralPath $arq | Where-Object { $_ -match '^META_ACCESS_TOKEN=' } | Select-Object -First 1
if (-not $linha) {
  Write-Host 'Erro: META_ACCESS_TOKEN não está no cofre.' -ForegroundColor Red
  exit 1
}
$token = $linha.Substring('META_ACCESS_TOKEN='.Length).Trim()
$cab = @{ Authorization = "Bearer $token" }
$base = "https://graph.facebook.com/$Versao"

function Chamar([string]$url) {
  try {
    return Invoke-RestMethod -Uri $url -Headers $cab -Method Get
  } catch {
    $e = $null
    try { $e = ($_.ErrorDetails.Message | ConvertFrom-Json).error } catch {}
    if ($e) { throw "Meta recusou: [código $($e.code)] $($e.message)" }
    throw "Falha na chamada: $($_.Exception.Message)"
  }
}

try {
  # 1. De quem é o token
  $eu = Chamar "$base/me?fields=id,name"
  Write-Host "Token de: $($eu.name) (id $($eu.id))"

  # 2. Tipo, validade e permissões
  $dbg = (Chamar "$base/debug_token?input_token=$([uri]::EscapeDataString($token))").data
  $expira = if ($dbg.expires_at -eq 0) { 'nunca' } else { [DateTimeOffset]::FromUnixTimeSeconds($dbg.expires_at).LocalDateTime }
  Write-Host "Tipo: $($dbg.type)   App: $($dbg.application) ($($dbg.app_id))   Válido: $($dbg.is_valid)   Expira: $expira"
  Write-Host "Permissões: $($dbg.scopes -join ', ')"
  if ($dbg.type -ne 'SYSTEM_USER') {
    Write-Host 'Aviso: não é token de usuário do sistema. Gere no Business Manager > Usuários do sistema.' -ForegroundColor Yellow
  }
  if ($dbg.expires_at -ne 0) {
    Write-Host 'Aviso: este token expira. O certo é expiração "Nunca".' -ForegroundColor Yellow
  }

  # 3. Contas de anúncio que o token enxerga (com paginação)
  $contas = @()
  $url = "$base/me/adaccounts?fields=name,account_id,account_status,business_name&limit=100"
  while ($url) {
    $r = Chamar $url
    $contas += $r.data
    $url = $r.paging.next
  }
  $status = @{ 1 = 'ATIVA'; 2 = 'DESATIVADA'; 3 = 'PAGAMENTO PENDENTE'; 7 = 'EM REVISÃO'; 9 = 'EM CARÊNCIA'; 100 = 'FECHAMENTO PENDENTE'; 101 = 'ENCERRADA' }
  $tabela = $contas | ForEach-Object {
    [pscustomobject]@{
      id      = "act_$($_.account_id)"
      conta   = $_.name
      status  = if ($status.ContainsKey([int]$_.account_status)) { $status[[int]$_.account_status] } else { $_.account_status }
      empresa = $_.business_name
    }
  } | Sort-Object conta
  Write-Host ""
  Write-Host "Contas que o token enxerga: $($contas.Count)" -ForegroundColor Green
  $tabela | Format-Table -AutoSize | Out-String -Width 200 | Write-Host
  if ($Csv) {
    $tabela | Export-Csv -LiteralPath $Csv -NoTypeInformation -Encoding UTF8
    Write-Host "Lista salva em $Csv"
  }

  # 4. Leitura numa conta específica
  if ($Conta) {
    if ($Conta -notlike 'act_*') { $Conta = "act_$Conta" }
    $camps = Chamar "$base/$Conta/campaigns?fields=name,effective_status,objective&limit=10"
    Write-Host "Campanhas de $Conta (até 10): $(@($camps.data).Count)" -ForegroundColor Green
    $camps.data | Format-Table name, effective_status, objective -AutoSize | Out-String -Width 200 | Write-Host
  }
} catch {
  Write-Host "Erro: $($_.Exception.Message)" -ForegroundColor Red
  exit 1
}
