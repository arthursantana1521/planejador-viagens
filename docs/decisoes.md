# Registro de decisões técnicas

Formato: data — decisão — por quê.

## 02/12/2026 — Modelagem v1

### D01 — Banco Oracle AI Database Free, local
**Por quê:** gratuito, continua o que é visto na FIAP e permite usar recursos que diferenciam o projeto (PL/SQL, Spatial, window functions). Não haverá troca de banco.

### D02 — Dono da viagem fica em PARTICIPANTE
**O quê:** não existe coluna `id_dono` em VIAGEM; o dono é o participante com papel `DONO`.
**Por quê:** um único lugar para papéis (DONO/EDITOR/CONVIDADO). Um índice único baseado em função garante no máximo um dono por viagem.

### D03 — Sobreposição de horários e datas da atividade via trigger/procedure com lock
**Por quê:** o Oracle não tem constraint declarativa que compare linhas diferentes (sobreposição de intervalos). A validação fica no banco, com lock na viagem para evitar condição de corrida entre inserções simultâneas.

### D04 — Divisão de gastos igualitária e personalizada, sempre gravada em DIVISAO_GASTO
**Por quê:** gravar sempre as partes simplifica os cálculos de saldo (uma fonte só). O package de gastos valida que a soma das partes = valor do gasto.

### D05 — Pontos de interesse: carga de exemplo + criação pela busca no mapa
**Por quê:** a demo precisa funcionar sem dependência externa; a busca via Nominatim/OpenStreetMap permite cadastrar novos locais com coordenadas reais.

### D06 — Moeda única (BRL) no MVP
**Por quê:** câmbio com histórico aumenta muito a complexidade; fica para evolução futura.

### D07 — Código específico do Oracle só nos scripts SQL
**Por quê:** manter o Java limpo e testável; CRUD simples via JPA e só as partes especiais chamam procedures/queries nativas, sempre pela camada de repository.

### D08 — Credenciais fora do código e do repositório
**O quê:** a aplicação (Spring Boot) lê a conexão de variáveis de ambiente; scripts SQL pedem a senha na hora (ver D11).
**Por quê:** segurança básica; nenhum segredo no código ou no histórico do git.

## 02/12/2026 — Scripts DDL (Etapa 2)

### D09 — Tabela LOCAL renomeada para PONTO_INTERESSE
**Por quê:** `LOCAL` é palavra-chave do Oracle; usar exigiria aspas em todo lugar e causaria erros confusos. A FK em ATIVIDADE virou `ID_PONTO_INTERESSE`.

### D10 — Convenção de nomes
**O quê:** português, maiúsculo, sem aspas e sem acento. Prefixos `PK_`, `FK_`, `UK_`, `CK_`, `IX_`, `UX_`, `TRG_`.
**Por quê:** sem aspas o Oracle trata nomes como case-insensitive (evita `"Viagem"` ≠ `VIAGEM`); sem acento evita problemas de encoding entre cliente e banco. Constraints nomeadas deixam as mensagens de erro legíveis (`CK_GASTO_VALOR` em vez de `SYS_C0012345`).

### D11 — Senha do usuário do banco pedida com ACCEPT ... HIDE
**O quê:** `00_criar_usuario.sql` pede a senha interativamente; o script não lê variável de ambiente.
**Por quê:** SQL*Plus/SQLcl não têm forma limpa e portável de ler variáveis de ambiente; pedir a senha não deixa rastro no arquivo nem no git. Variáveis de ambiente ficam para a conexão do Spring Boot.

### D12 — Usuário do projeto com privilégio mínimo
**O quê:** `PLANEJADOR` recebe só CREATE SESSION, TABLE, SEQUENCE, VIEW, PROCEDURE, TRIGGER e quota de 500 MB em USERS. Nada de DBA. O script de criação roda como SYSTEM; todo o resto como PLANEJADOR.
**Por quê:** princípio do menor privilégio — se a credencial da aplicação vazar, o estrago fica restrito ao próprio schema. CREATE SEQUENCE também é exigido pelo índice espacial.

### D13 — Scripts numerados na ordem de execução
**O quê:** `00_criar_usuario.sql` (SYSTEM), `01_tabelas.sql`, `02_indices.sql`, `03_triggers.sql`, orquestrados por `instalar.sql`; `99_remover.sql` apaga tudo para recriar do zero.
**Por quê:** qualquer pessoa recria o banco seguindo a ordem, sem adivinhar dependências. O `instalar.sql` para no primeiro erro e falha também se algum objeto ficar inválido.

### D14 — IDs com GENERATED ALWAYS AS IDENTITY
**Por quê:** o banco gera a chave sem sequence/trigger manual; `ALWAYS` impede que alguém informe um ID na mão e cause conflito. A carga de exemplo busca IDs por chaves naturais (ex.: e-mail).

### D15 — Validação de atividades: compound trigger + lock na VIAGEM (detalha D03)
**O quê:** `TRG_ATIVIDADE_VALIDAR` checa datas por linha e sobreposição no fim do comando; antes, trava a linha da VIAGEM com `SELECT ... FOR UPDATE`. Atividades que só encostam (fim = início da outra) são permitidas. Atividade pode atravessar a meia-noite.
**Por quê:** checar sobreposição exige ler a própria tabela (proibido em trigger de linha — tabela mutante). O lock serializa gravações na mesma viagem, evitando que duas sessões insiram atividades sobrepostas ao mesmo tempo.

### D16 — Gasto dentro das datas e alteração de datas da viagem protegida
**O quê:** `TRG_GASTO_VALIDAR_DATA` valida DATA_GASTO; `TRG_VIAGEM_VALIDAR_DATAS` impede mudar as datas da viagem se isso deixar atividades/gastos de fora.
**Por quê:** sem o trigger em VIAGEM, a regra de datas poderia ser burlada alterando a viagem depois.

### D17 — Pagador do gasto validado por FK composta
**O quê:** `GASTO (ID_VIAGEM, ID_PAGADOR)` referencia `PARTICIPANTE (ID_VIAGEM, ID_USUARIO)`.
**Por quê:** garante de forma declarativa que só participante da viagem paga gasto dela, sem trigger. Para DIVISAO_GASTO (que não tem ID_VIAGEM) essa checagem fica no package de gastos, junto com soma das partes = valor.

### D18 — Exclusões em cascata a partir da VIAGEM
**O quê:** excluir a viagem apaga participantes, atividades e gastos (e as divisões). Excluir um ponto de interesse só zera `ATIVIDADE.ID_PONTO_INTERESSE`. Usuários e categorias não são apagados em cascata.
**Por quê:** viagem é a "dona" desses dados; já usuário/categoria removidos por engano não devem levar dados de outras viagens junto.

### D19 — AUDITORIA sem FKs e com JSON
**O quê:** `ID_REGISTRO` é texto (chaves compostas como `"id1:id2"`), `ID_USUARIO` sem FK, `DADOS_ANTERIORES` do tipo JSON nativo.
**Por quê:** o histórico precisa sobreviver à exclusão do registro original e do usuário; JSON guarda o estado anterior de qualquer tabela numa coluna só.

### D20 — E-mail sempre em minúsculas
**O quê:** `CHECK (EMAIL = LOWER(EMAIL))` + `UNIQUE (EMAIL)`; a aplicação normaliza antes de gravar.
**Por quê:** evita contas duplicadas como `Ana@x.com` e `ana@x.com` sem precisar de índice por função, e mantém o mapeamento JPA simples.
