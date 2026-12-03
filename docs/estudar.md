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

## Banco (Etapa 3 — package, auditoria e carga)

### ⬜ Packages PL/SQL (especificação e corpo)
- **O que é:** agrupa procedures, funções, tipos e constantes. A *especificação* é a parte pública (o "contrato"); o *corpo* é a implementação, e o que só existe nele é privado.
- **Por quê:** `PKG_GASTOS` expõe só `REGISTRAR_GASTO`, `ATUALIZAR_GASTO`, `VALIDAR_DIVISAO` e `ACERTO_DE_CONTAS`; as rotinas de gravação de divisão ficam escondidas no corpo.
- **Onde:** `banco/04_pkg_gastos.sql`, `banco/05_auditoria.sql`.
- **Estudar:** spec x body, parâmetros `IN`/`OUT`, `%TYPE`, por que recompilar o corpo não invalida quem chama.

### ⬜ SAVEPOINT e ROLLBACK TO SAVEPOINT
- **O que é:** um ponto de marcação dentro da transação; dá pra desfazer só o que veio depois dele.
- **Por quê:** se a divisão de um gasto falhar, o package desfaz o gasto e a divisão sem desfazer o resto da transação de quem chamou.
- **Onde:** `REGISTRAR_GASTO` e `ATUALIZAR_GASTO`.
- **Estudar:** transação no Oracle, por que packages normalmente não fazem COMMIT, como isso conversa com o `@Transactional` do Spring.

### ⬜ JSON no Oracle: `JSON_TABLE`, `JSON_OBJECT`, `JSON_VALUE`, `JSON_OBJECT_T`/`JSON_ARRAY_T`
- **O que é:** `JSON_TABLE` transforma JSON em linhas e colunas; `JSON_OBJECT` monta JSON em SQL; `JSON_VALUE` lê um campo; `JSON_OBJECT_T`/`JSON_ARRAY_T` montam JSON em PL/SQL.
- **Por quê:** receber a divisão do gasto do Java, guardar o estado anterior na auditoria e devolver o acerto de contas.
- **Onde:** `04_pkg_gastos.sql`, `05_auditoria.sql`, testes.
- **Estudar:** sintaxe de path (`$[*]`, `$.campo`), comportamento em JSON inválido (`NULL ON ERROR` x `ERROR ON ERROR`).

### ⬜ `BULK COLLECT` e coleções de registros
- **O que é:** carrega o resultado de um SELECT inteiro numa coleção PL/SQL de uma vez (em vez de linha a linha).
- **Por quê:** o acerto de contas carrega credores e devedores em listas e anda por elas com dois índices.
- **Onde:** `GRAVAR_IGUALITARIA` e `ACERTO_DE_CONTAS`.
- **Estudar:** `TYPE ... IS RECORD`, `TABLE OF`, `FORALL`, cuidado com memória em consultas grandes (`LIMIT`).

### ⬜ Algoritmo guloso de acerto de contas
- **O que é:** a cada passo, casa o maior devedor com o maior credor e transfere o menor dos dois valores; quem zera sai da lista.
- **Por quê:** transforma os saldos em uma lista curta de "fulano paga X para ciclano".
- **Onde:** `PKG_GASTOS.ACERTO_DE_CONTAS`.
- **Estudar:** por que gera no máximo n−1 transferências; por que achar o mínimo absoluto é um problema difícil (NP-difícil).

### ⬜ Views
- **O que é:** consulta salva com nome, usada como se fosse tabela.
- **Por quê:** o saldo de cada participante é usado pelo package, pela API e pelo dashboard; a view centraliza a regra.
- **Onde:** `VW_SALDO_PARTICIPANTE`.
- **Estudar:** view x materialized view; mapear view como entidade somente leitura no JPA (`@Immutable`).

### ⬜ Triggers de auditoria e predicados `INSERTING`/`UPDATING`/`DELETING`
- **O que é:** num trigger disparado por várias operações, esses predicados dizem qual delas aconteceu.
- **Por quê:** um trigger por tabela grava I/U/D e, em U/D, o estado anterior (`:OLD`) em JSON.
- **Onde:** `TRG_AUD_*` em `05_auditoria.sql`.
- **Estudar:** por que a auditoria roda na mesma transação (e quando faria sentido `PRAGMA AUTONOMOUS_TRANSACTION`); alternativas prontas do Oracle (Unified Auditing, Flashback Data Archive).

### ⬜ `CLIENT_IDENTIFIER`, `DBMS_SESSION` e `SYS_CONTEXT`
- **O que é:** um "rótulo" que a aplicação coloca na sessão do banco; `SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER')` lê esse rótulo.
- **Por quê:** todas as requisições usam o mesmo usuário de banco (PLANEJADOR); o rótulo diz qual usuário da aplicação fez a alteração.
- **Onde:** `PKG_AUDITORIA`.
- **Estudar:** pool de conexões (HikariCP) e por que é obrigatório limpar o identificador ao devolver a conexão.

### ⬜ Privilégios de objeto, usuário de aplicação e *definer rights*
- **O que é:** além dos privilégios de sistema (CREATE TABLE...), o dono pode dar privilégios por objeto (`GRANT SELECT ON GASTO TO ...`). Packages e triggers rodam, por padrão, com os direitos de quem os criou (*definer rights*), não de quem chama.
- **Por quê:** o `PLANEJADOR_APP` só lê GASTO, mas grava gasto chamando o `PKG_GASTOS`, que roda como PLANEJADOR. Assim a regra de negócio vira uma "porta única" garantida pelo banco.
- **Onde:** `banco/06_permissoes_app.sql`, `banco/testes/teste_permissoes_app.sql`.
- **Estudar:** `AUTHID DEFINER` x `AUTHID CURRENT_USER`; `ALTER SESSION SET CURRENT_SCHEMA`; sinônimos; por que SQL estático sem permissão nem compila (e o teste usa `EXECUTE IMMEDIATE`); DDL faz COMMIT implícito.

### ⬜ CLOB x VARCHAR2 (ORA-22848)
- **O que é:** CLOB guarda texto grande (até terabytes); VARCHAR2 vai até 4000 bytes em SQL (32767 em PL/SQL). Funções como `SUBSTR`/`LTRIM` aplicadas num CLOB devolvem CLOB, e em SQL um CLOB não pode ser comparado com `=`, usado em `ORDER BY`, `GROUP BY` etc.
- **Por quê:** foi o segundo erro da IA (ver README, "Onde a IA errou"). A divisão do gasto chega como CLOB para não ter limite de tamanho.
- **Onde:** `VALIDAR_JSON_DIVISAO` em `banco/04_pkg_gastos.sql`.
- **Estudar:** `DBMS_LOB.SUBSTR`, `DBMS_LOB.COMPARE`, `TO_CHAR` em CLOB, quando usar CLOB x VARCHAR2.

## Back-end (Etapa 4 — base)

### ⬜ Configuração do Spring Boot (`application.yml`, variáveis de ambiente, `.env`)
- **O que é:** o Spring junta configurações de vários lugares (arquivo, variáveis de ambiente, argumentos) com uma ordem de prioridade. `${DB_SENHA}` é trocado pelo valor da variável na hora de subir.
- **Por quê:** a senha do banco nunca fica no código; em desenvolvimento ela vem do `backend/.env`, lido por `spring.config.import`.
- **Onde:** `backend/src/main/resources/application.yml`, `backend/.env.exemplo`.
- **Estudar:** ordem de precedência das propriedades no Spring Boot; perfis (`application-dev.yml`); `@ConfigurationProperties`.

### ⬜ Pool de conexões (HikariCP) e `connection-init-sql`
- **O que é:** o Spring mantém um conjunto de conexões abertas e reaproveita entre requisições. `connection-init-sql` roda uma vez em cada conexão nova do pool.
- **Por quê:** cada conexão do `PLANEJADOR_APP` passa a enxergar as tabelas do schema `PLANEJADOR` sem prefixo.
- **Onde:** `application.yml`.
- **Estudar:** por que abrir conexão é caro; tamanho do pool; por que estado de sessão (como o `CLIENT_IDENTIFIER` da auditoria) precisa ser limpo antes de devolver a conexão.

### ⬜ `ddl-auto: validate` e o papel do Hibernate
- **O que é:** o Hibernate (JPA) pode criar/alterar tabelas sozinho (`create`, `update`) ou só conferir (`validate`).
- **Por quê:** aqui a estrutura é dos scripts SQL; o Hibernate só confere e a aplicação para logo ao subir se uma entidade não bater com a tabela.
- **Onde:** `application.yml`.
- **Estudar:** por que `update` é perigoso em produção; Flyway/Liquibase como alternativa para versionar o banco.

### ⬜ Spring Boot Actuator (`/actuator/health`)
- **O que é:** endpoints prontos de monitoramento; o `health` diz se a aplicação e suas dependências (banco) estão de pé.
- **Por quê:** jeito rápido de provar que a API subiu e conectou no Oracle.
- **Onde:** `application.yml` (seção `management`).
- **Estudar:** quais endpoints existem e por que não expor todos (`env`, `heapdump` vazam segredos).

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
