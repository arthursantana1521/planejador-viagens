# Planejador de Viagens

Planejador de viagens em grupo: roteiro por dia com mapa, registro e divisão de gastos entre participantes e dashboard de gastos.

> 🚧 Em desenvolvimento.

## Stack
- **Banco:** Oracle AI Database Free (PL/SQL, Oracle Spatial, window functions)
- **Back-end:** Java + Spring Boot (Spring Security + JWT)
- **Front-end:** React + Vite (Leaflet + OpenStreetMap)

## Estrutura
```
banco/      scripts SQL (DDL, packages, carga, consultas)
backend/    API Spring Boot
frontend/   aplicação React
docs/       decisões técnicas e lista de estudos
```

## Banco de dados

### Pré-requisitos
- [Oracle AI Database Free](https://www.oracle.com/database/free/) rodando localmente (PDB padrão `FREEPDB1`)
- SQLcl (`sql`) ou SQL*Plus (`sqlplus`) — ambos vêm com o Oracle Free

### Scripts (`banco/`), na ordem de execução
| Script | Roda como | O que faz |
|---|---|---|
| `00_criar_usuario.sql` | SYSTEM | Cria `PLANEJADOR` (dono do schema) e `PLANEJADOR_APP` (usado pela aplicação), com privilégio mínimo (pede as senhas) |
| `01_tabelas.sql` | PLANEJADOR | Tabelas e constraints |
| `02_indices.sql` | PLANEJADOR | Índices, regra de um dono por viagem e índice espacial |
| `03_triggers.sql` | PLANEJADOR | Regras de datas e de horários sobrepostos |
| `04_pkg_gastos.sql` | PLANEJADOR | View de saldos e package de gastos (divisão, validação, "quem paga quem") |
| `05_auditoria.sql` | PLANEJADOR | Package e triggers de auditoria |
| `06_permissoes_app.sql` | PLANEJADOR | Permissões do `PLANEJADOR_APP` (gasto só pelo package, auditoria só leitura) |
| `instalar.sql` | PLANEJADOR | Roda 01 → 06 em ordem e para no primeiro erro |
| `07_carga_exemplo.sql` | PLANEJADOR | Dados de exemplo (opcional, depois do `instalar.sql`) |
| `99_remover.sql` | PLANEJADOR | Apaga todos os objetos (para recriar do zero) |
| `testes/teste_regras_ddl.sql` | PLANEJADOR | 21 testes das regras do DDL |
| `testes/teste_pkg_gastos.sql` | PLANEJADOR | 22 testes do package de gastos |
| `testes/teste_auditoria.sql` | PLANEJADOR | 8 testes da auditoria |
| `testes/teste_permissoes_app.sql` | **PLANEJADOR_APP** | 19 testes do que a aplicação pode e não pode fazer (depois da carga) |

Os testes criam os próprios dados e desfazem tudo no final (`ROLLBACK`).

### Como rodar
```bash
cd banco

# 1. Criar o usuário (uma vez só). Pede a senha do SYSTEM e depois a senha do novo usuário.
sql system@localhost:1521/FREEPDB1 @00_criar_usuario.sql

# 2. Criar os objetos
sql planejador@localhost:1521/FREEPDB1 @instalar.sql

# 3. (Opcional) Carregar os dados de exemplo
sql planejador@localhost:1521/FREEPDB1 @07_carga_exemplo.sql
```

**Dois usuários de banco:** `PLANEJADOR` é o dono das tabelas e só é usado pelos scripts. A aplicação conecta como `PLANEJADOR_APP`, que não consegue alterar estrutura, gravar gasto sem passar pelo package nem mexer na auditoria.
Para recriar do zero: rode `@99_remover.sql` e depois `@instalar.sql` de novo.

**Pelo SQL Developer:** crie uma conexão para `system` e outra para `planejador` (host `localhost`, porta `1521`, **nome do serviço** `FREEPDB1`). Abra cada script por *Arquivo → Abrir*, escolha a conexão indicada na tabela e rode com **F5** (Executar Script).

### Testes do banco
```bash
sql planejador@localhost:1521/FREEPDB1 @testes/teste_regras_ddl.sql
sql planejador@localhost:1521/FREEPDB1 @testes/teste_pkg_gastos.sql
sql planejador@localhost:1521/FREEPDB1 @testes/teste_auditoria.sql
sql planejador_app@localhost:1521/FREEPDB1 @testes/teste_permissoes_app.sql
```
- **Regras do DDL:** dono único por viagem, atividades sem sobreposição e dentro das datas, gasto dentro das datas, pagador participante da viagem, alteração de datas da viagem protegida, CHECKs, busca espacial e exclusão em cascata.
- **Package de gastos:** divisão igualitária (com centavos) e personalizada, validações, tudo-ou-nada com savepoint, atualização, saldos e acerto de contas.
- **Auditoria:** I/U/D com estado anterior em JSON, usuário da aplicação, chaves compostas, cascata e rollback.
- **Permissões da aplicação:** `PLANEJADOR_APP` é barrado ao apagar/alterar tabelas, gravar gasto direto e mexer na auditoria; e consegue usar tudo o que a API vai precisar.

Cada script termina com `N OK, 0 falha(s)`.

> Senhas nunca ficam nos scripts nem no repositório: os scripts pedem na hora, e a aplicação Spring Boot vai ler a conexão de variáveis de ambiente.

## Back-end

### Pré-requisitos
- Java 25 (o Maven vem junto pelo wrapper `mvnw`)
- Banco criado (seção anterior) e Oracle rodando

### Configuração
Copie `backend/.env.exemplo` para `backend/.env` e preencha. O `.env` não vai para o git.

| Variável | Obrigatória | Para quê |
|---|---|---|
| `DB_URL`, `DB_USUARIO`, `DB_SENHA` | sim | Conexão com o Oracle (sempre como `PLANEJADOR_APP`) |
| `JWT_SEGREDO` | sim | Chave que assina os tokens de login (aleatória, 32+ caracteres; o `.env.exemplo` mostra como gerar) |
| `DEMO_SENHA` | não | Senha dos usuários de demonstração da carga (`@example.com`). Em branco = desligado |

### Como rodar
```bash
cd backend
mvnw.cmd test              # testes (os de integração precisam do Oracle)
mvnw.cmd spring-boot:run   # sobe a API em http://localhost:8080
```
Para conferir: abra http://localhost:8080/actuator/health — deve mostrar `"status":"UP"` e o banco (`db`) como `UP`.

### API
Rotas protegidas exigem o cabeçalho `Authorization: Bearer <token>` (token recebido no cadastro ou login, válido por 2h). Erros seguem o padrão RFC 9457 (`application/problem+json`).

| Método | Rota | Acesso | O que faz |
|---|---|---|---|
| POST | `/api/autenticacao/cadastro` | público | Cria a conta (`nome`, `email`, `senha`) e devolve o token |
| POST | `/api/autenticacao/login` | público | Entra com `email` e `senha` e devolve o token |
| GET | `/api/usuarios/atual` | com token | Dados do usuário logado |
| GET | `/actuator/health` | público | Status da API e do banco |

**Teste manual** (com a API rodando e `DEMO_SENHA` definida): crie `backend/http/http-client.private.env.json` com `{"local": {"demoSenha": "<a DEMO_SENHA>"}}` (fora do git) e rode, na pasta `backend`:
```powershell
powershell -ExecutionPolicy Bypass -File .\http\testar-autenticacao.ps1
```
O mesmo roteiro está em `backend/http/autenticacao.http`, para quem usa o cliente HTTP do IntelliJ Ultimate.

### Testes do back-end
| Classe | Tipo | O que verifica |
|---|---|---|
| `ConexaoBancoTests` | integração | Conecta como `PLANEJADOR_APP`, schema `PLANEJADOR` |
| `AutenticacaoIntegracaoTests` | integração (HTTP + Oracle) | Cadastro, login, usuário atual, 400/401/409, token adulterado, health público |
| `AutenticacaoServicoTests` | unitário (Mockito) | Normalização de e-mail, só hash gravado, mesma mensagem para e-mail inexistente e senha errada, limite de 72 bytes |
| `TokenServicoTests` | unitário | Conteúdo do token; recusa token expirado, de outra chave ou de outro emissor |
| `InicializadorSenhaDemoTests` | unitário (Mockito) | Login de demonstração liga/desliga pela `DEMO_SENHA` |

## Como a IA foi usada
Este projeto é construído com o Claude Code de forma conduzida: eu defino requisitos e decisões, a IA implementa, eu reviso e testo.
O registro está em [`docs/decisoes.md`](docs/decisoes.md) e [`docs/estudar.md`](docs/estudar.md).
Esta seção será detalhada ao longo do projeto (o que a IA fez, o que revisei, onde ela errou e como corrigi).

### Onde a IA errou
| Etapa | Erro | Como foi percebido | Correção |
|---|---|---|---|
| Banco — testes | O script de teste chamava uma função PL/SQL local (`PONTO`) dentro de comandos SQL, o que o Oracle não permite (`PLS-00231`). | Ao rodar o script no SQL Developer, o bloco não compilou. | O resultado da função passou a ser guardado em variáveis antes de ser usado no SQL. |
| Banco — package de gastos | A validação do JSON comparava um CLOB com `=` dentro de um comando SQL, o que o Oracle não permite (`ORA-22848`); o corpo do `PKG_GASTOS` ficou inválido. | A checagem de objetos inválidos no fim do `instalar.sql` parou a instalação. | A comparação foi para o PL/SQL usando `DBMS_LOB.SUBSTR`, que devolve VARCHAR2. |
| Banco — teste de permissões | O teste esperava o erro clássico de falta de permissão (`ORA-01031`), mas o Oracle 23ai/26ai usa um erro novo e mais específico (`ORA-41900`). 8 testes marcaram falha, embora o banco tivesse barrado tudo corretamente. | Lendo a mensagem de cada `[FALHOU]`: o erro era justamente "falta o privilégio". | O teste passou a aceitar também o `ORA-41900`. Lição: um teste que falha nem sempre é o código que está errado — às vezes é a expectativa do teste. |
| Back-end — teste do token | O teste lia o emissor do token com `getIssuer()`, que tenta convertê-lo em URL; o emissor do projeto é um nome simples (`planejador-viagens`). A API em si estava certa. | 1 de 30 testes falhou na primeira execução. | O teste passou a ler o campo como texto (`getClaimAsString("iss")`). |
| Back-end — script de teste manual | O script PowerShell lia o corpo das respostas de erro por `ErrorDetails`, que no Windows PowerShell 5.1 vem vazio; o script quebrou ao comparar as mensagens dos logins recusados. A API respondia certo. | Erro do próprio script ao rodar no terminal. | O corpo passou a ser lido direto da resposta. |
| Processo — segredo exposto | A chave `JWT_SEGREDO` gerada no terminal acabou colada na conversa junto com outra saída. | Percebido ao ler a saída colada. | Chave descartada e gerada de novo; o comando passou a copiar direto para a área de transferência (`Set-Clipboard`), sem exibir. |
