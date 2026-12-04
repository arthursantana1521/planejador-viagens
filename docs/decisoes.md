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

## 02/12/2026 — Package de gastos, auditoria e carga (Etapa 3)

### D21 — Ordem dos scripts: package → auditoria → carga
**O quê:** `04_pkg_gastos.sql`, `05_auditoria.sql`, `06_permissoes_app.sql` (no `instalar.sql`) e `07_carga_exemplo.sql` (separado).
**Por quê:** a carga grava os gastos pelo package (e assim também o testa); a auditoria já registra os dados de exemplo. A carga fica fora do `instalar.sql` para dar pra criar o schema vazio (ex.: testes).

### D22 — Gastos e divisões gravados só pelo PKG_GASTOS
**O quê:** `REGISTRAR_GASTO` e `ATUALIZAR_GASTO` gravam o gasto e a divisão juntos e validam: soma das partes = valor, todos participam da viagem, sem usuário repetido, no máximo 2 casas decimais.
**Por quê:** a regra "soma = valor" envolve várias linhas de duas tabelas — não dá pra garantir com constraint. Para não depender de disciplina, o usuário da aplicação **não tem permissão** de gravar nessas tabelas (ver D29); só o dono do schema conseguiria burlar, e ele não é usado pela aplicação.

### D23 — Divisão recebida em JSON
**O quê:** igualitária: `[1, 2, 3]` (ou NULL = todos os participantes); personalizada: `[{"idUsuario": 1, "valor": 30.00}]`. Lido com `JSON_TABLE`.
**Por quê:** passar listas do Java para PL/SQL exigiria tipos SQL (`CREATE TYPE`, privilégio que o usuário não tem) ou APIs específicas do driver Oracle. JSON é texto: simples no Java, sem privilégio extra, e o formato é o mesmo que a API REST vai receber. Não há risco de injeção: o JSON é sempre parâmetro, nunca vira SQL dinâmico.
**Endurecimento:** por padrão `JSON_TABLE` transforma JSON inválido em "nenhuma linha" sem avisar. O package valida antes (`IS JSON`, precisa ser lista, cada item com os campos numéricos esperados) e rejeita com o erro -20017.

### D24 — Centavos da divisão igualitária
**O quê:** cada um recebe o valor truncado em 2 casas; os centavos que sobram vão, um a um, para os participantes de menor ID. Partes que ficariam zeradas não são gravadas.
**Por quê:** 100/3 precisa virar 33,34 + 33,33 + 33,33 (soma exata). A regra é determinística, então o mesmo gasto sempre gera a mesma divisão.

### D25 — Package não faz COMMIT; usa SAVEPOINT
**O quê:** quem chama controla a transação. Se a divisão falhar, o package desfaz só o que ele fez (`ROLLBACK TO SAVEPOINT`) e relança o erro.
**Por quê:** o Spring (`@Transactional`) precisa decidir quando confirmar; um COMMIT escondido no package quebraria isso. O savepoint garante "tudo ou nada" para o gasto mesmo se o chamador não fizer rollback.

### D26 — Saldo em view, "quem paga quem" no package
**O quê:** `VW_SALDO_PARTICIPANTE` (pago, devido, saldo). `PKG_GASTOS.ACERTO_DE_CONTAS` devolve JSON com as transferências, usando algoritmo guloso (maior devedor paga ao maior credor).
**Por quê:** saldo é consulta pura — view é simples de usar no Java e em relatórios. O acerto é um algoritmo (laço), então fica em PL/SQL. O guloso gera no máximo n−1 transferências; não garante o mínimo absoluto (problema difícil), mas é o padrão de apps como Splitwise no modo simples.

### D27 — Auditoria por trigger, com usuário via CLIENT_IDENTIFIER
**O quê:** triggers `TRG_AUD_*` em VIAGEM, PARTICIPANTE, ATIVIDADE, GASTO e DIVISAO_GASTO. O usuário vem de `PKG_AUDITORIA.DEFINIR_USUARIO` (grava no `CLIENT_IDENTIFIER` da sessão). Mesma transação da alteração.
**Por quê:** o banco não sabe quem é o usuário da aplicação (todos conectam como PLANEJADOR); o identificador da sessão é o jeito padrão do Oracle de passar isso. O Java precisa **definir no início e limpar no fim** de cada requisição, por causa do pool de conexões. USUARIO fica fora (não copiar `SENHA_HASH`); PONTO_INTERESSE e CATEGORIA_GASTO são cadastros compartilhados.

### D28 — Carga de exemplo sem senha utilizável
**O quê:** usuários fictícios (`@example.com`) com `SENHA_HASH = 'SEM_SENHA_DEFINIDA'`.
**Por quê:** opção mais segura — nenhum hash de senha no repositório (até o hash de uma senha de demo fraca pode ser quebrado). Como a demo terá login: ver D30. Coordenadas dos pontos de interesse são aproximadas.

### D29 — Usuário separado para a aplicação (PLANEJADOR_APP)
**O quê:** `PLANEJADOR` é o dono do schema e só roda scripts. O Spring Boot conecta como `PLANEJADOR_APP`, que tem só CREATE SESSION + permissões por objeto (`06_permissoes_app.sql`):
- leitura e escrita em USUARIO, VIAGEM, PARTICIPANTE, PONTO_INTERESSE, ATIVIDADE;
- **só leitura** em GASTO, DIVISAO_GASTO, CATEGORIA_GASTO, AUDITORIA e na view de saldos;
- EXECUTE em PKG_GASTOS (registrar, atualizar, **excluir** gasto) e PKG_AUDITORIA.
**Por quê:** se a credencial da aplicação vazar (ou houver SQL injection), o atacante não consegue apagar tabelas, forjar/apagar auditoria nem gravar gasto com divisão inconsistente. Funciona porque packages e triggers rodam com os direitos do dono (*definer rights*). Custo: o Spring precisa usar `CURRENT_SCHEMA = PLANEJADOR` e mapear GASTO/DIVISAO_GASTO como somente leitura. Verificado por `testes/teste_permissoes_app.sql`.

## 03/12/2026 — Login e base do back-end (Etapa 4)

### D30 — Login de demonstração com senha vinda de variável de ambiente
**O quê:** os usuários da carga de exemplo recebem senha quando o Spring sobe, a partir de `DEMO_SENHA` (no `.env`); o hash BCrypt é gerado na hora e gravado no banco. Sem `DEMO_SENHA`, nada acontece.
**Por quê:** nem a senha nem o hash vão para o repositório (substitui o "a decidir" da D28). Descartado um botão "entrar sem senha": se ficasse ligado fora da demo, qualquer pessoa entraria. Na Vercel o front roda com MSW, então lá o login é simulado.

### D31 — Login com Google numa fase posterior, banco já preparado
**O quê:** fase 1 = e-mail/senha + JWT; fase 2 = Google (front obtém o ID token, o Spring valida e emite o **mesmo** JWT). O banco já foi ajustado: `SENHA_HASH` opcional, `GOOGLE_ID` (claim `sub`) único e `CK_USUARIO_FORMA_LOGIN` (precisa de senha ou Google).
**Por quê:** JWT com papéis bem feito vale mais que dois logins pela metade; preparar a tabela agora evita refazê-la depois. **Regra de segurança para a fase 2:** só vincular uma conta Google a um usuário existente com o mesmo e-mail se o Google informar `email_verified = true` — senão dá para sequestrar contas.

### D32 — Até a primeira versão, mudanças no banco editam o DDL direto
**O quê:** a coluna `GOOGLE_ID` entrou direto no `01_tabelas.sql`; o banco local é recriado (`99_remover` → `instalar` → carga).
**Por quê:** não há dados reais ainda; scripts de migração (ou Flyway) só fazem sentido depois que existir um banco que não pode ser apagado.

### D33 — Base do back-end
**O quê:**
- Spring Boot 4.2.0 (estável atual), Java 25 (LTS), Maven Wrapper (não exige Maven instalado). Pacote `br.com.planejadorviagens`.
- Credenciais só por variável de ambiente (`DB_URL`, `DB_USUARIO`, `DB_SENHA`); para desenvolvimento, `backend/.env` (fora do git) lido via `spring.config.import`. Modelo em `backend/.env.exemplo`.
- Conecta como `PLANEJADOR_APP`; o pool executa `ALTER SESSION SET CURRENT_SCHEMA = PLANEJADOR` em cada conexão nova, e o Hibernate usa `default_schema = PLANEJADOR`.
- `ddl-auto: validate`: o Hibernate nunca cria nem altera tabelas; só confere se as entidades batem com o banco.
- `open-in-view: false`; Actuator expõe só `/actuator/health`, com status dos componentes e sem detalhes internos.
- Spring Security entra na próxima etapa, junto com o JWT (antes disso ele só bloquearia tudo com uma senha gerada).
**Por quê:** a estrutura do banco tem dono (os scripts) e a aplicação não tem nem permissão para alterá-la (D29) — `validate` é coerente com isso e pega divergência logo ao subir.

## 03/12/2026 — Autenticação (Etapa 5a)

### D34 — JWT próprio, assinado com HMAC-SHA256
**O quê:** a API emite o próprio token (JWT) no cadastro e no login; o Spring Security (módulo *resource server*) valida assinatura, validade e emissor em toda requisição. A chave vem de `JWT_SEGREDO` (mínimo 32 caracteres; a API não sobe sem ela). Sem sessão no servidor e sem CSRF (o token vai no cabeçalho `Authorization`, não em cookie).
**Por quê:** HS256 com uma chave só é o mais simples quando quem emite e quem valida é a mesma aplicação. RS256 (par de chaves) só compensa quando outros serviços precisam validar o token.

### D35 — Papéis por viagem NÃO vão no token
**O quê:** o token só diz quem é o usuário (`sub` = ID, mais o e-mail). Se ele é DONO, EDITOR ou CONVIDADO é consultado em PARTICIPANTE a cada requisição (Etapa 5b).
**Por quê:** o papel é por viagem (a mesma pessoa é dona de uma e convidada em outra) e pode mudar a qualquer momento; no token ficaria desatualizado até ele expirar.

### D36 — Token de 2 horas, sem refresh token no MVP
**O quê:** validade de 2h; ao expirar, o usuário faz login de novo. Sair = o front descarta o token.
**Por quê:** simplicidade. **Limitação conhecida:** um token roubado vale até expirar (não há lista de tokens revogados). Refresh token e revogação ficam para depois do MVP.

### D37 — Login não revela quais e-mails têm conta
**O quê:** e-mail inexistente, senha errada e conta só-Google dão a mesma resposta (401, "E-mail ou senha inválidos."). Quando o e-mail não existe, a senha é conferida contra um hash fictício, para a resposta demorar o mesmo tempo.
**Por quê:** evita que alguém descubra contas testando e-mails (pela mensagem ou pelo tempo de resposta). **Limitação aceita:** o cadastro responde 409 para e-mail já usado; esconder isso exigiria confirmação por e-mail, fora do MVP.

### D38 — Senha entre 8 caracteres e 72 bytes
**Por quê:** o BCrypt ignora o que passa de 72 bytes — duas senhas diferentes depois disso virariam iguais. O limite é conferido em bytes (letra acentuada ocupa 2).

### D39 — Erros no padrão RFC 9457 (ProblemDetail)
**O quê:** todo erro responde `application/problem+json` com `status`, `title` e `detail` em português; erros de validação trazem `campos` (qual campo falhou e por quê). Erro inesperado vira 500 genérico, com o detalhe só no log. Exceções de negócio herdam de `ExcecaoDeNegocio`, que define o status HTTP.
**Por quê:** formato padrão que o front trata num lugar só, sem vazar detalhes internos (stack trace, SQL).

### D40 — Organização e nomes do código Java
**O quê:** pacotes por funcionalidade (`autenticacao`, `usuario`, `seguranca`, `erro`, `demo`), não por camada. Classes em português com sufixo do papel: `...Controlador`, `...Servico`, `...Repositorio`, `...Requisicao`, `...Resposta`, `...Excecao`. Métodos de repositório seguem a convenção do Spring Data (`findByEmail`), que é obrigatória para ele gerar a consulta.
**Por quê:** tudo de uma funcionalidade fica junto; os nomes seguem a regra de idioma do projeto.

### D41 — Testes de integração com perfil "teste"
**O quê:** `@ActiveProfiles("teste")` usa `src/test/resources/application-teste.yml`, com uma chave JWT exclusiva de testes e o login de demo desligado. Os testes HTTP (MockMvc) rodam com `@Transactional`: tudo é desfeito no final.
**Por quê:** os testes não dependem do `JWT_SEGREDO` do `.env` nem deixam lixo no banco.
