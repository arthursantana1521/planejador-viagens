# =============================================================================
# testar-autenticacao.ps1
# Faz as mesmas requisições do autenticacao.http, sem precisar do cliente HTTP
# do IntelliJ (recurso pago). A API precisa estar rodando.
#
# Rodar de dentro da pasta backend:
#   powershell -ExecutionPolicy Bypass -File .\http\testar-autenticacao.ps1
#
# A senha da demo vem de http/http-client.private.env.json (fora do git).
# O script nunca mostra a senha nem o token inteiro.
# =============================================================================

$ErrorActionPreference = 'Stop'

$base      = (Get-Content "$PSScriptRoot\http-client.env.json" -Raw | ConvertFrom-Json).local.base
$demoSenha = (Get-Content "$PSScriptRoot\http-client.private.env.json" -Raw | ConvertFrom-Json).local.demoSenha

function Enviar-Requisicao {
    param([string]$Titulo, [string]$Metodo, [string]$Rota, $Corpo, [string]$Token, [int]$Esperado)

    $parametros = @{ Uri = "$base$Rota"; Method = $Metodo; UseBasicParsing = $true; Headers = @{} }
    if ($Token) { $parametros.Headers.Authorization = "Bearer $Token" }
    if ($Corpo) {
        $parametros.Body = [Text.Encoding]::UTF8.GetBytes(($Corpo | ConvertTo-Json -Compress))
        $parametros.ContentType = 'application/json; charset=utf-8'
    }

    try {
        $resposta = Invoke-WebRequest @parametros
        $status = [int]$resposta.StatusCode
        $texto = [Text.Encoding]::UTF8.GetString($resposta.RawContentStream.ToArray())
    } catch {
        if (-not $_.Exception.Response) { throw "API nao respondeu em $base. Ela esta rodando?" }
        $status = [int]$_.Exception.Response.StatusCode
        $texto = $_.ErrorDetails.Message
        # No PowerShell 5.1 o ErrorDetails às vezes vem vazio: lê o corpo direto da resposta.
        if (-not $texto -and $_.Exception.Response -is [System.Net.WebResponse]) {
            $leitor = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream(), [Text.Encoding]::UTF8)
            $texto = $leitor.ReadToEnd()
            $leitor.Dispose()
        }
    }

    $resultado = if ($status -eq $Esperado) { '[OK]    ' } else { '[FALHOU]' }
    Write-Host ("{0} {1} -> {2} (esperado {3})" -f $resultado, $Titulo, $status, $Esperado)
    return $texto
}

Write-Host "--- Testando $base ---"

# 1. Login da Ana (usuário de demonstração)
$login = Enviar-Requisicao '1. Login da Ana' POST '/api/autenticacao/login' `
    @{ email = 'ana.souza@example.com'; senha = $demoSenha } $null 200
$token = $null
if ($login) { $token = ($login | ConvertFrom-Json).token }
if ($token) { Write-Host ("          token recebido: {0}... ({1} caracteres)" -f $token.Substring(0, 20), $token.Length) }

# 2. Usuário atual com o token
$atual = Enviar-Requisicao '2. Usuario atual com token' GET '/api/usuarios/atual' $null $token 200
if ($atual) { Write-Host "          resposta: $atual" }

# 3. Sem token
$null = Enviar-Requisicao '3. Usuario atual sem token' GET '/api/usuarios/atual' $null $null 401

# 4 e 5. Senha errada x e-mail inexistente: a mensagem tem que ser a mesma
$senhaErrada = Enviar-Requisicao '4. Senha errada' POST '/api/autenticacao/login' `
    @{ email = 'ana.souza@example.com'; senha = 'senha-errada-123' } $null 401
$emailInexistente = Enviar-Requisicao '5. E-mail inexistente' POST '/api/autenticacao/login' `
    @{ email = 'ninguem@example.com'; senha = 'senha-errada-123' } $null 401
$detalhe4 = if ($senhaErrada) { ($senhaErrada | ConvertFrom-Json).detail } else { '(sem corpo)' }
$detalhe5 = if ($emailInexistente) { ($emailInexistente | ConvertFrom-Json).detail } else { '(sem corpo)' }
Write-Host "          mensagem do 4: $detalhe4"
Write-Host "          mensagem do 5: $detalhe5"
if ($detalhe4 -eq $detalhe5) { Write-Host '[OK]     4 e 5 tem a mesma mensagem' } else { Write-Host '[FALHOU] 4 e 5 tem mensagens diferentes' }

# 6. Cadastro inválido
$invalido = Enviar-Requisicao '6. Cadastro invalido' POST '/api/autenticacao/cadastro' `
    @{ nome = ''; email = 'sem-arroba'; senha = '123' } $null 400
if ($invalido) { Write-Host ("          campos: {0}" -f (($invalido | ConvertFrom-Json).campos | ConvertTo-Json -Compress)) }
