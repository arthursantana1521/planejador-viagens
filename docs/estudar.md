# O que estudar

Recursos que a IA usou neste projeto e que ainda preciso aprender.
Para cada item: o que é, por que foi usado e onde aparece no projeto.

Status: ⬜ não estudado · 🟨 estudando · ✅ entendi

---

## Banco (Etapa 2 — DDL)

### ⬜ Colunas IDENTITY (`GENERATED ALWAYS AS IDENTITY`)
- **O que é:** o Oracle gera o valor da chave sozinho (por baixo, usa uma sequence).
- **Por quê:** substitui o par sequence + trigger. `ALWAYS` proíbe informar o ID manualmente.
- **Onde:** todas as tabelas com `ID` em `banco/01_tabelas.sql`.
- **Estudar:** diferença entre `ALWAYS`, `BY DEFAULT` e `BY DEFAULT ON NULL`; como o JPA lida com `GenerationType.IDENTITY`.

### ⬜ Constraints CHECK, UNIQUE e nomeadas
- **O que é:** regras declarativas que o banco garante em qualquer gravação.
- **Por quê:** validar status, papel, valores positivos, datas sem hora etc. direto no banco — mesmo que a aplicação falhe.
- **Onde:** `CK_*` e `UK_*` em `banco/01_tabelas.sql`.
- **Estudar:** limitações do CHECK (só olha a própria linha); `REGEXP_LIKE`; por que nomear constraints.

### ⬜ Chave primária e estrangeira compostas
- **O que é:** PK/FK formada por mais de uma coluna.
- **Por quê:** PARTICIPANTE é identificado por (viagem, usuário); `FK_GASTO_PAGADOR` usa (viagem, pagador) para garantir que o pagador participa daquela viagem.
- **Onde:** `PK_PARTICIPANTE`, `PK_DIVISAO_GASTO`, `FK_GASTO_PAGADOR`.
- **Estudar:** como mapear chave composta no JPA (`@EmbeddedId` / `@IdClass`).

### ⬜ `ON DELETE CASCADE` e `ON DELETE SET NULL`
- **O que é:** o que acontece com os filhos quando o pai é excluído.
- **Por quê:** excluir viagem apaga tudo dela; excluir ponto de interesse só desvincula a atividade.
- **Onde:** FKs em `banco/01_tabelas.sql`.
- **Estudar:** comportamento padrão (sem cláusula = bloqueia); riscos de cascata.

### ⬜ Índice único baseado em função
- **O que é:** índice sobre uma expressão, não só sobre colunas.
- **Por quê:** `CASE WHEN PAPEL = 'DONO' THEN ID_VIAGEM END` só gera valor para donos; linhas com NULL não entram no índice. Resultado: no máximo um DONO por viagem.
- **Onde:** `UX_PARTICIPANTE_UM_DONO` em `banco/02_indices.sql`.
- **Estudar:** como o Oracle trata NULL em índices B-tree; outros usos (ex.: busca por `UPPER(nome)`).

### ⬜ Índices em chaves estrangeiras
- **O que é:** índice nas colunas da FK no lado filho.
- **Por quê:** sem ele, excluir/alterar o pai faz full scan no filho e pode travar a tabela filha inteira.
- **Onde:** `IX_*` em `banco/02_indices.sql`.
- **Estudar:** "unindexed foreign keys" e locks no Oracle; índice composto e ordem das colunas.

### ⬜ Oracle Spatial (`SDO_GEOMETRY`, SRID 4326, índice espacial)
- **O que é:** tipo de dado e funções para geometria/geografia. SRID 4326 = WGS84 (latitude/longitude do GPS e do OpenStreetMap).
- **Por quê:** guardar a localização dos pontos de interesse e, depois, buscar "perto de mim" e calcular distâncias.
- **Onde:** `PONTO_INTERESSE.LOCALIZACAO`; metadados em `USER_SDO_GEOM_METADATA` e índice `SPATIAL_INDEX_V2` em `banco/02_indices.sql`.
- **Estudar:** como montar um ponto (`SDO_GEOMETRY(2001, 4326, SDO_POINT_TYPE(lon, lat, NULL), NULL, NULL)` — longitude primeiro!), tolerância, `SDO_WITHIN_DISTANCE`, `SDO_NN`, `SDO_GEOM.SDO_DISTANCE`.

### ⬜ Tipo `JSON` nativo
- **O que é:** coluna que armazena JSON em formato binário otimizado (Oracle 21c+).
- **Por quê:** guardar o estado anterior de registros de qualquer tabela na AUDITORIA.
- **Onde:** `AUDITORIA.DADOS_ANTERIORES`.
- **Estudar:** `JSON_OBJECT`, `JSON_VALUE`, dot notation (`a.dados_anteriores.nome`).

### ⬜ Triggers e `RAISE_APPLICATION_ERROR`
- **O que é:** código PL/SQL executado automaticamente antes/depois de INSERT/UPDATE/DELETE. `RAISE_APPLICATION_ERROR` lança um erro com código próprio (-20000 a -20999).
- **Por quê:** regras que constraint não cobre (comparar com outra tabela ou com outras linhas).
- **Onde:** `banco/03_triggers.sql`.
- **Estudar:** `BEFORE`/`AFTER`, `FOR EACH ROW`, `:NEW`/`:OLD`, `UPDATE OF coluna`; como o Spring recebe esses erros (`SQLException.getErrorCode()`).

### ⬜ Compound trigger e erro de tabela mutante (ORA-04091)
- **O que é:** trigger com seções `BEFORE STATEMENT`, `BEFORE EACH ROW`, `AFTER EACH ROW` e `AFTER STATEMENT`, compartilhando variáveis.
- **Por quê:** trigger de linha não pode consultar a própria tabela (ela está "mutando"). Guardamos os IDs por linha e checamos sobreposição no `AFTER STATEMENT`, quando a consulta é permitida.
- **Onde:** `TRG_ATIVIDADE_VALIDAR`.
- **Estudar:** por que o ORA-04091 existe; coleções PL/SQL (`TABLE OF`, `EXTEND`).

### ⬜ Lock com `SELECT ... FOR UPDATE` (concorrência)
- **O que é:** trava as linhas lidas até o fim da transação; outra sessão que tentar travar a mesma linha espera.
- **Por quê:** sem isso, duas sessões poderiam inserir atividades sobrepostas ao mesmo tempo (cada uma não enxerga a outra antes do commit). Travando a VIAGEM, as gravações na mesma viagem viram uma fila.
- **Onde:** triggers de ATIVIDADE e GASTO.
- **Estudar:** consistência de leitura no Oracle (read committed), condição de corrida, deadlock, `NOWAIT`/`WAIT n`.

### ⬜ Detecção de sobreposição de intervalos
- **O que é:** dois intervalos [A, B) e [C, D) se sobrepõem quando `A < D AND C < B`.
- **Por quê:** regra "sem atividades sobrepostas".
- **Onde:** `AFTER STATEMENT` de `TRG_ATIVIDADE_VALIDAR`.
- **Estudar:** por que essa fórmula cobre todos os casos (desenhar os casos numa linha do tempo ajuda).

### ⬜ Funções locais PL/SQL x comandos SQL (PLS-00231)
- **O que é:** uma função declarada dentro de um bloco PL/SQL só existe para o PL/SQL; o motor SQL não a enxerga, então ela não pode aparecer dentro de `INSERT`/`SELECT`.
- **Por quê:** foi o erro da IA no script de teste (ver README, "Onde a IA errou").
- **Onde:** `banco/testes/teste_regras_ddl.sql`.
- **Estudar:** diferença entre o motor PL/SQL e o motor SQL ("context switch"); funções em package (essas podem ser usadas em SQL) e a cláusula `WITH FUNCTION`.

## Administração e scripts

### ⬜ Usuário com privilégio mínimo, quota e PDB
- **O que é:** criar um usuário só com os privilégios necessários; quota limita o espaço no tablespace. No Oracle Free, usuários de aplicação ficam na PDB `FREEPDB1`, não no `CDB$ROOT`.
- **Por quê:** segurança (menor privilégio) e organização.
- **Onde:** `banco/00_criar_usuario.sql`.
- **Estudar:** arquitetura multitenant (CDB/PDB), system privileges x object privileges, roles, por que não usar DBA na aplicação.

### ⬜ Variáveis de substituição do SQL*Plus/SQLcl (`DEFINE`, `ACCEPT ... HIDE`, `&`)
- **O que é:** variáveis do cliente, substituídas no texto do script antes de enviar ao banco. `HIDE` não mostra o que é digitado.
- **Por quê:** pedir a senha na hora, sem gravá-la no script. `SET VERIFY OFF` evita que o comando com a senha seja impresso.
- **Onde:** `banco/00_criar_usuario.sql`.
- **Estudar:** `&` x `&&`, `UNDEFINE`, `@` x `@@`, `WHENEVER SQLERROR`.
