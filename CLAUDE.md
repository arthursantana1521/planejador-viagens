# CLAUDE.md — Planejador de Viagens

Projeto 1 do portfólio. Planejador de viagens em grupo: roteiro por dia com mapa, registro e divisão de gastos entre participantes, dashboard de gastos.

## Objetivo do projeto
Mostrar que o autor sabe **construir software usando IA** (Claude Code) de forma conduzida: ele define requisitos e decisões, a IA implementa, ele revisa e testa.

## Regras pra IA neste projeto
- Pode usar recursos avançados (PL/SQL, Spatial, Spring Security etc.) mesmo que o autor ainda não domine.
- Sempre que usar algo avançado, registrar em `docs/estudar.md` um resumo curto: o que é, por que foi usado e o que estudar pra entender.
- Manter o processo visível:
  - `CLAUDE.md` com regras e decisões (este arquivo)
  - `docs/decisoes.md` com o registro de decisões técnicas (o quê e por quê)
  - `docs/estudar.md` com os assuntos que a IA usou e o autor ainda precisa aprender
  - Seção "Como a IA foi usada" no README: o que a IA fez, o que foi revisado, onde ela errou e como foi corrigido
  - Testes automatizados como prova de verificação
- Ser transparente: nunca apresentar o projeto como se o autor dominasse algo que ainda não domina.
- Trabalhar por etapas: ao final de cada etapa, parar e mostrar o que foi feito antes de seguir.

## Idioma, código e commits
- Variáveis, funções, classes, tabelas, colunas e comentários em **português**. Só a sintaxe da linguagem fica em inglês.
- Na dúvida sobre o idioma de algum texto, perguntar antes.
- Seguir boas práticas e manter tudo organizado.
- Commits no padrão Conventional Commits com descrição em português: `feat: ...`, `fix: ...`, `docs: ...`, `chore: ...`, `test: ...`, `refactor: ...`.

## Segurança
- Senhas e credenciais **nunca** vão para o código nem para o repositório: usar variáveis de ambiente.
- `.env` fica fora do git (ver `.gitignore`); quando necessário, versionar só um `.env.exemplo` sem valores reais.
- Senhas de usuário armazenadas apenas como hash BCrypt.

## Stack
- Banco: **Oracle AI Database Free**, local. Não trocar de banco.
- Back-end: Java + Spring Boot — o autor usa **IntelliJ** (instruções de execução/teste do back-end devem ser pelo IntelliJ)
- Front-end: React + Vite — o autor usa **VS Code**
- Banco: o autor roda os scripts no **SQL Developer**

## Escopo do MVP
**Oracle (essencial)**
- Modelagem com constraints (sem atividades sobrepostas no mesmo dia, gasto dentro das datas da viagem)
- Oracle Spatial: atrações perto de um ponto, distância do roteiro
- Package PL/SQL de gastos: saldo de cada participante e quem paga quem
- Relatórios com window functions: gasto acumulado x orçamento, gasto por categoria
- Trigger de auditoria

**Java**
- API em camadas (controller → service → repository), DTOs, validação, erros padronizados
- Spring Security + JWT com papéis: DONO, EDITOR, CONVIDADO (só visualiza)
- Testes: JUnit + Mockito, alguns de integração

**Front**
- Mapa (Leaflet + OpenStreetMap), timeline do roteiro, dashboard de gastos, responsivo
- Chamadas da API centralizadas num lugar só (facilita o modo demo com MSW)

## Modelagem (v1, validada em 02/12/2026)
| Tabela | Campos principais |
|---|---|
| USUARIO | id, nome, email (único), senha_hash (BCrypt, opcional), google_id (único, opcional), criado_em |
| VIAGEM | id, titulo, descricao, data_inicio, data_fim, orcamento, status, criado_em |
| PARTICIPANTE | id_viagem, id_usuario, papel (DONO/EDITOR/CONVIDADO), entrou_em |
| PONTO_INTERESSE | id, nome, categoria, endereco, cidade, pais, localizacao (SDO_GEOMETRY) |
| ATIVIDADE | id, id_viagem, id_ponto_interesse (opcional), titulo, inicio, fim, observacao |
| CATEGORIA_GASTO | id, nome |
| GASTO | id, id_viagem, id_pagador, id_categoria, descricao, valor, data_gasto |
| DIVISAO_GASTO | id_gasto, id_usuario, valor_parte |
| AUDITORIA | id, tabela, id_registro, operacao, id_usuario, data_hora, dados_anteriores |

`LOCAL` foi renomeada para `PONTO_INTERESSE` (LOCAL é palavra-chave do Oracle).

## Convenções do banco
- Nomes de tabelas, colunas e objetos em português, **maiúsculos, sem aspas e sem acento**.
- IDs com `GENERATED ALWAYS AS IDENTITY`.
- Prefixos: `PK_`, `FK_`, `UK_`, `CK_` (constraints), `IX_`/`UX_` (índices), `TRG_` (triggers).
- Scripts em `banco/` numerados na ordem de execução. `00_criar_usuario.sql` roda como SYSTEM; o resto roda como o dono do schema (`PLANEJADOR`), via `instalar.sql`.
- Dois usuários, ambos com privilégio mínimo (sem DBA):
  - `PLANEJADOR` (dono do schema, só scripts): CREATE SESSION, TABLE, SEQUENCE, VIEW, PROCEDURE, TRIGGER e quota no tablespace.
  - `PLANEJADOR_APP` (usado pelo Spring Boot): só CREATE SESSION + permissões por objeto em `06_permissoes_app.sql`. Só **lê** GASTO, DIVISAO_GASTO, CATEGORIA_GASTO e AUDITORIA; grava gastos pelo `PKG_GASTOS`. Sessão com `CURRENT_SCHEMA = PLANEJADOR`.
  - A aplicação **nunca** conecta como `PLANEJADOR`.
- Todo objeto novo que a aplicação precise usar ganha o GRANT correspondente em `06_permissoes_app.sql` e um caso em `testes/teste_permissoes_app.sql`.
- Script SQL não lê variável de ambiente: senha pedida com `ACCEPT ... HIDE`. Variáveis de ambiente ficam para a conexão do Spring Boot.
- Erros de regra de negócio no banco usam `RAISE_APPLICATION_ERROR` com códigos documentados no cabeçalho do script (-20001 em diante).
- Gastos e divisões são gravados **só** pelo `PKG_GASTOS` (registrar, atualizar, excluir) — garantido por permissão, não só por convenção. JPA mapeia GASTO/DIVISAO_GASTO como somente leitura. Divisão é passada em JSON (validado; JSON inválido = erro -20017).
- Packages não fazem COMMIT: quem chama controla a transação.
- Auditoria: a aplicação chama `PKG_AUDITORIA.DEFINIR_USUARIO(id)` no início de cada requisição e `LIMPAR_USUARIO` no fim.
- Funções PL/SQL locais (declaradas dentro de um bloco) não podem ser usadas dentro de comandos SQL (PLS-00231): guardar o resultado em variável antes.
- Todo script novo de lógica no banco ganha um teste em `banco/testes/` (formato `[OK]`/`[FALHOU]`, com ROLLBACK no final).

## Decisões
- Dono fica em PARTICIPANTE (índice único por função garante um dono por viagem).
- Horários sobrepostos e atividade dentro das datas da viagem: via trigger/procedure com lock (Oracle não tem constraint pra isso).
- Divisão de gastos: igualitária **e** personalizada; sempre grava as partes em DIVISAO_GASTO; o package valida soma = valor.
- Locais: carga de exemplo pra demo + criação pela busca no mapa (Nominatim/OpenStreetMap).
- Moeda única (BRL) no MVP.

Histórico detalhado em `docs/decisoes.md`.

## Convenções do back-end
- Spring Boot 4.2 + Java 25, Maven Wrapper (`mvnw.cmd`), pacote base `br.com.planejadorviagens`.
- Credenciais só por variável de ambiente (`DB_URL`, `DB_USUARIO`, `DB_SENHA`, `DEMO_SENHA`); em desenvolvimento, `backend/.env` (fora do git). Todo novo parâmetro sensível entra no `backend/.env.exemplo` sem valor.
- Conecta como `PLANEJADOR_APP`; `ddl-auto: validate` — o Hibernate nunca cria nem altera tabelas. Mudança de estrutura é sempre em `banco/`.
- `ConexaoBancoTests` e outros testes com `@SpringBootTest` são de integração: precisam do Oracle rodando e do `.env`.
- Login: fase 1 e-mail/senha + JWT; fase 2 Google (mesmo JWT). Ver D30/D31.
- Pacotes por funcionalidade; classes com sufixo em português: `Controlador`, `Servico`, `Repositorio`, `Requisicao`, `Resposta`, `Excecao` (D40). DTOs como `record`.
- Camadas: controlador → serviço → repositório (controlador nunca acessa repositório).
- JWT (HS256, `JWT_SEGREDO`) só identifica o usuário (`sub` = ID). Papéis são por viagem e consultados em PARTICIPANTE a cada requisição, nunca guardados no token (D35).
- Erros: lançar subclasse de `ExcecaoDeNegocio`; o `TratadorErros` responde no padrão ProblemDetail (D39). Nunca expor detalhe interno na mensagem.
- Records com senha sobrescrevem `toString()` para não vazar a senha em log.
- Testes de integração usam `@ActiveProfiles("teste")`; os de HTTP usam MockMvc + `@Transactional` (nada fica no banco).

## Regras de portabilidade do banco
- Código específico do Oracle só nos scripts `.sql`/packages, nunca espalhado no Java.
- Java acessa o banco só pela camada de repository.
- CRUD simples via JPA; só as partes especiais chamam procedures/queries nativas.

## Estrutura do repositório
```
planejador-viagens/
├── banco/       # scripts .sql: ddl, packages, carga, consultas
├── backend/     # Spring Boot
├── frontend/    # React + Vite
├── docs/        # decisoes.md, estudar.md
├── CLAUDE.md
└── README.md
```

## Como mostrar o projeto
- Front na Vercel em modo demonstração (dados simulados com MSW + aviso de que o sistema completo roda com Spring Boot + Oracle).
- Sistema completo rodando local para demonstração ao vivo.
- README forte (modelo do banco, queries de destaque, prints) + vídeo curto + docker-compose.

## Fora do MVP (evolução futura)
Câmbio com histórico, consulta hierárquica país → cidade → atração, JSON Relational Duality Views, DBMS_SCHEDULER, clima, voos, chat, upload de fotos.
