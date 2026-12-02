-- =============================================================================
-- 04_pkg_gastos.sql
-- View de saldos + package PKG_GASTOS (registro de gastos com divisão,
-- validação e acerto de contas "quem paga quem").
-- Rodar como PLANEJADOR (normalmente via instalar.sql).
--
-- Regra: gastos e divisões são SEMPRE gravados pelo package, nunca por
-- INSERT/UPDATE direto — é ele que garante soma das partes = valor.
--
-- Códigos de erro:
--   -20010  Tipo de divisão inválido
--   -20011  Divisão vazia
--   -20012  Usuário da divisão não participa da viagem
--   -20013  Soma das partes diferente do valor do gasto
--   -20014  Usuário repetido na divisão
--   -20015  Gasto não encontrado
--   -20016  Parte com mais de duas casas decimais
--   -20017  JSON da divisão inválido (malformado, não é lista ou campo faltando)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Saldo de cada participante: quanto pagou, quanto deve (soma das partes) e a
-- diferença. Saldo positivo = tem a receber; negativo = tem a pagar.
-- A soma dos saldos de uma viagem é sempre zero.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW VW_SALDO_PARTICIPANTE AS
SELECT P.ID_VIAGEM,
       P.ID_USUARIO,
       U.NOME,
       NVL(PG.TOTAL_PAGO, 0)                             AS TOTAL_PAGO,
       NVL(DV.TOTAL_DEVIDO, 0)                           AS TOTAL_DEVIDO,
       NVL(PG.TOTAL_PAGO, 0) - NVL(DV.TOTAL_DEVIDO, 0)   AS SALDO
  FROM PARTICIPANTE P
  JOIN USUARIO U
    ON U.ID = P.ID_USUARIO
  LEFT JOIN (SELECT ID_VIAGEM, ID_PAGADOR, SUM(VALOR) AS TOTAL_PAGO
               FROM GASTO
              GROUP BY ID_VIAGEM, ID_PAGADOR) PG
    ON PG.ID_VIAGEM = P.ID_VIAGEM
   AND PG.ID_PAGADOR = P.ID_USUARIO
  LEFT JOIN (SELECT G.ID_VIAGEM, D.ID_USUARIO, SUM(D.VALOR_PARTE) AS TOTAL_DEVIDO
               FROM DIVISAO_GASTO D
               JOIN GASTO G ON G.ID = D.ID_GASTO
              GROUP BY G.ID_VIAGEM, D.ID_USUARIO) DV
    ON DV.ID_VIAGEM = P.ID_VIAGEM
   AND DV.ID_USUARIO = P.ID_USUARIO;

-- -----------------------------------------------------------------------------
-- Especificação (o que fica visível para quem chama)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE PKG_GASTOS AS

    DIVISAO_IGUALITARIA   CONSTANT VARCHAR2(20) := 'IGUALITARIA';
    DIVISAO_PERSONALIZADA CONSTANT VARCHAR2(20) := 'PERSONALIZADA';

    -- Registra um gasto e sua divisão, numa operação só.
    --   P_TIPO_DIVISAO = 'IGUALITARIA':
    --       P_DIVISAO = lista de IDs de usuário em JSON, ex.: '[1, 2, 3]'
    --       ou NULL para dividir entre todos os participantes da viagem.
    --       Centavos que sobram vão para os primeiros IDs (ordem crescente).
    --   P_TIPO_DIVISAO = 'PERSONALIZADA':
    --       P_DIVISAO = '[{"idUsuario": 1, "valor": 30.00}, {"idUsuario": 2, "valor": 70.00}]'
    -- Não faz COMMIT: quem chama controla a transação.
    PROCEDURE REGISTRAR_GASTO (
        P_ID_VIAGEM     IN  GASTO.ID_VIAGEM%TYPE,
        P_ID_PAGADOR    IN  GASTO.ID_PAGADOR%TYPE,
        P_ID_CATEGORIA  IN  GASTO.ID_CATEGORIA%TYPE,
        P_DESCRICAO     IN  GASTO.DESCRICAO%TYPE,
        P_VALOR         IN  GASTO.VALOR%TYPE,
        P_DATA_GASTO    IN  GASTO.DATA_GASTO%TYPE,
        P_TIPO_DIVISAO  IN  VARCHAR2,
        P_DIVISAO       IN  CLOB,
        O_ID_GASTO      OUT GASTO.ID%TYPE
    );

    -- Altera os dados do gasto e regrava a divisão (mesmas regras do REGISTRAR_GASTO).
    PROCEDURE ATUALIZAR_GASTO (
        P_ID_GASTO      IN  GASTO.ID%TYPE,
        P_ID_PAGADOR    IN  GASTO.ID_PAGADOR%TYPE,
        P_ID_CATEGORIA  IN  GASTO.ID_CATEGORIA%TYPE,
        P_DESCRICAO     IN  GASTO.DESCRICAO%TYPE,
        P_VALOR         IN  GASTO.VALOR%TYPE,
        P_DATA_GASTO    IN  GASTO.DATA_GASTO%TYPE,
        P_TIPO_DIVISAO  IN  VARCHAR2,
        P_DIVISAO       IN  CLOB
    );

    -- Exclui o gasto (a divisão vai junto, em cascata).
    PROCEDURE EXCLUIR_GASTO (P_ID_GASTO IN GASTO.ID%TYPE);

    -- Confere a divisão gravada de um gasto (lança erro se estiver inválida).
    PROCEDURE VALIDAR_DIVISAO (P_ID_GASTO IN GASTO.ID%TYPE);

    -- "Quem paga quem" para zerar os saldos da viagem, em JSON:
    -- [{"deIdUsuario": 3, "deNome": "...", "paraIdUsuario": 1, "paraNome": "...", "valor": 60}]
    -- Algoritmo guloso: casa o maior devedor com o maior credor até zerar.
    -- Gera no máximo (participantes - 1) transferências.
    FUNCTION ACERTO_DE_CONTAS (P_ID_VIAGEM IN VIAGEM.ID%TYPE) RETURN CLOB;

END PKG_GASTOS;
/

-- -----------------------------------------------------------------------------
-- Corpo (implementação)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY PKG_GASTOS AS

    TYPE T_LISTA_IDS IS TABLE OF USUARIO.ID%TYPE;

    -- ---------------------------------------------------------------------
    -- Rejeita JSON malformado, que não seja lista, ou com campos faltando/
    -- de tipo errado. Sem isso, JSON_TABLE devolveria NULL em silêncio.
    -- ---------------------------------------------------------------------
    PROCEDURE VALIDAR_JSON_DIVISAO (
        P_TIPO_DIVISAO  IN VARCHAR2,
        P_DIVISAO       IN CLOB
    ) IS
        C_ESPACOS    CONSTANT VARCHAR2(4) := ' ' || CHR(9) || CHR(10) || CHR(13);
        V_VALIDO     PLS_INTEGER;
        V_PRIMEIRO   VARCHAR2(1);
        V_INCOMPLETO PLS_INTEGER;
    BEGIN
        IF P_DIVISAO IS NULL THEN
            RETURN; -- igualitária sem lista = todos; personalizada sem lista cai em "divisão vazia"
        END IF;

        SELECT CASE WHEN P_DIVISAO IS JSON THEN 1 ELSE 0 END
          INTO V_VALIDO
          FROM DUAL;

        -- Primeiro caractere fora espaços/quebras de linha. Feito em PL/SQL com
        -- DBMS_LOB.SUBSTR (devolve VARCHAR2): em SQL, comparar CLOB com "=" dá ORA-22848.
        V_PRIMEIRO := DBMS_LOB.SUBSTR(LTRIM(P_DIVISAO, C_ESPACOS), 1, 1);

        IF V_VALIDO = 0 OR V_PRIMEIRO IS NULL OR V_PRIMEIRO <> '[' THEN
            RAISE_APPLICATION_ERROR(-20017, 'JSON da divisao invalido: esperado uma lista [...].');
        END IF;

        IF P_TIPO_DIVISAO = DIVISAO_IGUALITARIA THEN
            SELECT COUNT(*)
              INTO V_INCOMPLETO
              FROM JSON_TABLE(P_DIVISAO, '$[*]' COLUMNS (ID_USUARIO NUMBER PATH '$'))
             WHERE ID_USUARIO IS NULL;
            IF V_INCOMPLETO > 0 THEN
                RAISE_APPLICATION_ERROR(-20017, 'JSON da divisao invalido: esperado lista de IDs, ex.: [1, 2, 3].');
            END IF;
        ELSIF P_TIPO_DIVISAO = DIVISAO_PERSONALIZADA THEN
            SELECT COUNT(*)
              INTO V_INCOMPLETO
              FROM JSON_TABLE(P_DIVISAO, '$[*]'
                       COLUMNS (ID_USUARIO NUMBER PATH '$.idUsuario',
                                VALOR      NUMBER PATH '$.valor'))
             WHERE ID_USUARIO IS NULL OR VALOR IS NULL;
            IF V_INCOMPLETO > 0 THEN
                RAISE_APPLICATION_ERROR(-20017,
                    'JSON da divisao invalido: cada item precisa de "idUsuario" e "valor" numericos.');
            END IF;
        END IF;
    END VALIDAR_JSON_DIVISAO;

    -- ---------------------------------------------------------------------
    -- Grava as partes de divisão igualitária.
    -- ---------------------------------------------------------------------
    PROCEDURE GRAVAR_IGUALITARIA (
        P_ID_GASTO   IN GASTO.ID%TYPE,
        P_ID_VIAGEM  IN VIAGEM.ID%TYPE,
        P_VALOR      IN GASTO.VALOR%TYPE,
        P_DIVISAO    IN CLOB
    ) IS
        V_IDS            T_LISTA_IDS;
        V_PARTE_BASE     NUMBER(12,2);
        V_CENTAVOS_RESTO PLS_INTEGER;
        V_PARTE          NUMBER(12,2);
    BEGIN
        IF P_DIVISAO IS NULL THEN
            SELECT ID_USUARIO
              BULK COLLECT INTO V_IDS
              FROM PARTICIPANTE
             WHERE ID_VIAGEM = P_ID_VIAGEM
             ORDER BY ID_USUARIO;
        ELSE
            SELECT ID_USUARIO
              BULK COLLECT INTO V_IDS
              FROM JSON_TABLE(P_DIVISAO, '$[*]' COLUMNS (ID_USUARIO NUMBER PATH '$'))
             ORDER BY ID_USUARIO;
        END IF;

        IF V_IDS.COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20011, 'Divisao vazia: informe ao menos um participante.');
        END IF;

        -- Ex.: 100,00 / 3 -> base 33,33 e sobra 1 centavo -> 33,34 + 33,33 + 33,33
        V_PARTE_BASE     := TRUNC(P_VALOR / V_IDS.COUNT, 2);
        V_CENTAVOS_RESTO := ROUND((P_VALOR - V_PARTE_BASE * V_IDS.COUNT) * 100);

        FOR I IN 1 .. V_IDS.COUNT LOOP
            V_PARTE := V_PARTE_BASE + CASE WHEN I <= V_CENTAVOS_RESTO THEN 0.01 ELSE 0 END;

            -- Valores muito pequenos (ex.: 0,01 entre 3) deixam partes zeradas: não grava.
            IF V_PARTE > 0 THEN
                INSERT INTO DIVISAO_GASTO (ID_GASTO, ID_USUARIO, VALOR_PARTE)
                VALUES (P_ID_GASTO, V_IDS(I), V_PARTE);
            END IF;
        END LOOP;
    END GRAVAR_IGUALITARIA;

    -- ---------------------------------------------------------------------
    -- Grava as partes de divisão personalizada.
    -- ---------------------------------------------------------------------
    PROCEDURE GRAVAR_PERSONALIZADA (
        P_ID_GASTO  IN GASTO.ID%TYPE,
        P_DIVISAO   IN CLOB
    ) IS
        V_CASAS_INVALIDAS PLS_INTEGER;
    BEGIN
        -- NUMBER(12,2) arredondaria 33,333 para 33,33 em silêncio: barra antes.
        SELECT COUNT(*)
          INTO V_CASAS_INVALIDAS
          FROM JSON_TABLE(P_DIVISAO, '$[*]' COLUMNS (VALOR NUMBER PATH '$.valor'))
         WHERE VALOR <> ROUND(VALOR, 2);

        IF V_CASAS_INVALIDAS > 0 THEN
            RAISE_APPLICATION_ERROR(-20016, 'Valor da parte com mais de duas casas decimais.');
        END IF;

        INSERT INTO DIVISAO_GASTO (ID_GASTO, ID_USUARIO, VALOR_PARTE)
        SELECT P_ID_GASTO, ID_USUARIO, VALOR
          FROM JSON_TABLE(P_DIVISAO, '$[*]'
                   COLUMNS (ID_USUARIO NUMBER PATH '$.idUsuario',
                            VALOR      NUMBER PATH '$.valor'));
    END GRAVAR_PERSONALIZADA;

    -- ---------------------------------------------------------------------
    -- Apaga a divisão atual do gasto, grava a nova e valida.
    -- ---------------------------------------------------------------------
    PROCEDURE GRAVAR_DIVISAO (
        P_ID_GASTO      IN GASTO.ID%TYPE,
        P_ID_VIAGEM     IN VIAGEM.ID%TYPE,
        P_VALOR         IN GASTO.VALOR%TYPE,
        P_TIPO_DIVISAO  IN VARCHAR2,
        P_DIVISAO       IN CLOB
    ) IS
    BEGIN
        VALIDAR_JSON_DIVISAO(P_TIPO_DIVISAO, P_DIVISAO);

        DELETE FROM DIVISAO_GASTO WHERE ID_GASTO = P_ID_GASTO;

        CASE P_TIPO_DIVISAO
            WHEN DIVISAO_IGUALITARIA THEN
                GRAVAR_IGUALITARIA(P_ID_GASTO, P_ID_VIAGEM, P_VALOR, P_DIVISAO);
            WHEN DIVISAO_PERSONALIZADA THEN
                GRAVAR_PERSONALIZADA(P_ID_GASTO, P_DIVISAO);
            ELSE
                RAISE_APPLICATION_ERROR(-20010, 'Tipo de divisao invalido: use IGUALITARIA ou PERSONALIZADA.');
        END CASE;

        VALIDAR_DIVISAO(P_ID_GASTO);
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            RAISE_APPLICATION_ERROR(-20014, 'Usuario repetido na divisao.');
    END GRAVAR_DIVISAO;

    -- ---------------------------------------------------------------------
    PROCEDURE VALIDAR_DIVISAO (P_ID_GASTO IN GASTO.ID%TYPE) IS
        V_ID_VIAGEM       GASTO.ID_VIAGEM%TYPE;
        V_VALOR           GASTO.VALOR%TYPE;
        V_QTD_PARTES      PLS_INTEGER;
        V_SOMA_PARTES     NUMBER;
        V_NAO_PARTICIPAM  PLS_INTEGER;
    BEGIN
        BEGIN
            SELECT ID_VIAGEM, VALOR INTO V_ID_VIAGEM, V_VALOR FROM GASTO WHERE ID = P_ID_GASTO;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20015, 'Gasto ' || P_ID_GASTO || ' nao encontrado.');
        END;

        SELECT COUNT(*), NVL(SUM(VALOR_PARTE), 0)
          INTO V_QTD_PARTES, V_SOMA_PARTES
          FROM DIVISAO_GASTO
         WHERE ID_GASTO = P_ID_GASTO;

        IF V_QTD_PARTES = 0 THEN
            RAISE_APPLICATION_ERROR(-20011, 'Divisao vazia: informe ao menos um participante.');
        END IF;

        SELECT COUNT(*)
          INTO V_NAO_PARTICIPAM
          FROM DIVISAO_GASTO D
         WHERE D.ID_GASTO = P_ID_GASTO
           AND NOT EXISTS (SELECT 1
                             FROM PARTICIPANTE P
                            WHERE P.ID_VIAGEM  = V_ID_VIAGEM
                              AND P.ID_USUARIO = D.ID_USUARIO);

        IF V_NAO_PARTICIPAM > 0 THEN
            RAISE_APPLICATION_ERROR(-20012, 'Ha usuario na divisao que nao participa da viagem.');
        END IF;

        IF V_SOMA_PARTES <> V_VALOR THEN
            RAISE_APPLICATION_ERROR(-20013,
                'Soma das partes (' || TO_CHAR(V_SOMA_PARTES, 'FM999999990.00') ||
                ') diferente do valor do gasto (' || TO_CHAR(V_VALOR, 'FM999999990.00') || ').');
        END IF;
    END VALIDAR_DIVISAO;

    -- ---------------------------------------------------------------------
    PROCEDURE REGISTRAR_GASTO (
        P_ID_VIAGEM     IN  GASTO.ID_VIAGEM%TYPE,
        P_ID_PAGADOR    IN  GASTO.ID_PAGADOR%TYPE,
        P_ID_CATEGORIA  IN  GASTO.ID_CATEGORIA%TYPE,
        P_DESCRICAO     IN  GASTO.DESCRICAO%TYPE,
        P_VALOR         IN  GASTO.VALOR%TYPE,
        P_DATA_GASTO    IN  GASTO.DATA_GASTO%TYPE,
        P_TIPO_DIVISAO  IN  VARCHAR2,
        P_DIVISAO       IN  CLOB,
        O_ID_GASTO      OUT GASTO.ID%TYPE
    ) IS
    BEGIN
        -- Se a divisão falhar, o gasto também é desfeito (tudo ou nada),
        -- sem mexer no que o chamador já tinha feito antes na transação.
        SAVEPOINT SP_REGISTRAR_GASTO;

        INSERT INTO GASTO (ID_VIAGEM, ID_PAGADOR, ID_CATEGORIA, DESCRICAO, VALOR, DATA_GASTO)
        VALUES (P_ID_VIAGEM, P_ID_PAGADOR, P_ID_CATEGORIA, P_DESCRICAO, P_VALOR, P_DATA_GASTO)
        RETURNING ID INTO O_ID_GASTO;

        GRAVAR_DIVISAO(O_ID_GASTO, P_ID_VIAGEM, P_VALOR, P_TIPO_DIVISAO, P_DIVISAO);
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_REGISTRAR_GASTO;
            O_ID_GASTO := NULL;
            RAISE;
    END REGISTRAR_GASTO;

    -- ---------------------------------------------------------------------
    PROCEDURE ATUALIZAR_GASTO (
        P_ID_GASTO      IN  GASTO.ID%TYPE,
        P_ID_PAGADOR    IN  GASTO.ID_PAGADOR%TYPE,
        P_ID_CATEGORIA  IN  GASTO.ID_CATEGORIA%TYPE,
        P_DESCRICAO     IN  GASTO.DESCRICAO%TYPE,
        P_VALOR         IN  GASTO.VALOR%TYPE,
        P_DATA_GASTO    IN  GASTO.DATA_GASTO%TYPE,
        P_TIPO_DIVISAO  IN  VARCHAR2,
        P_DIVISAO       IN  CLOB
    ) IS
        V_ID_VIAGEM GASTO.ID_VIAGEM%TYPE;
    BEGIN
        SAVEPOINT SP_ATUALIZAR_GASTO;

        UPDATE GASTO
           SET ID_PAGADOR   = P_ID_PAGADOR,
               ID_CATEGORIA = P_ID_CATEGORIA,
               DESCRICAO    = P_DESCRICAO,
               VALOR        = P_VALOR,
               DATA_GASTO   = P_DATA_GASTO
         WHERE ID = P_ID_GASTO
        RETURNING ID_VIAGEM INTO V_ID_VIAGEM;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20015, 'Gasto ' || P_ID_GASTO || ' nao encontrado.');
        END IF;

        GRAVAR_DIVISAO(P_ID_GASTO, V_ID_VIAGEM, P_VALOR, P_TIPO_DIVISAO, P_DIVISAO);
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO SP_ATUALIZAR_GASTO;
            RAISE;
    END ATUALIZAR_GASTO;

    -- ---------------------------------------------------------------------
    PROCEDURE EXCLUIR_GASTO (P_ID_GASTO IN GASTO.ID%TYPE) IS
    BEGIN
        DELETE FROM GASTO WHERE ID = P_ID_GASTO;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20015, 'Gasto ' || P_ID_GASTO || ' nao encontrado.');
        END IF;
    END EXCLUIR_GASTO;

    -- ---------------------------------------------------------------------
    FUNCTION ACERTO_DE_CONTAS (P_ID_VIAGEM IN VIAGEM.ID%TYPE) RETURN CLOB IS
        TYPE T_SALDO IS RECORD (
            ID_USUARIO USUARIO.ID%TYPE,
            NOME       USUARIO.NOME%TYPE,
            VALOR      NUMBER
        );
        TYPE T_LISTA_SALDOS IS TABLE OF T_SALDO;

        V_CREDORES      T_LISTA_SALDOS;
        V_DEVEDORES     T_LISTA_SALDOS;
        V_I             PLS_INTEGER := 1;
        V_J             PLS_INTEGER := 1;
        V_VALOR         NUMBER;
        V_TRANSFERENCIA JSON_OBJECT_T;
        V_RESULTADO     JSON_ARRAY_T := JSON_ARRAY_T();
    BEGIN
        SELECT ID_USUARIO, NOME, SALDO
          BULK COLLECT INTO V_CREDORES
          FROM VW_SALDO_PARTICIPANTE
         WHERE ID_VIAGEM = P_ID_VIAGEM AND SALDO > 0
         ORDER BY SALDO DESC, ID_USUARIO;

        SELECT ID_USUARIO, NOME, -SALDO
          BULK COLLECT INTO V_DEVEDORES
          FROM VW_SALDO_PARTICIPANTE
         WHERE ID_VIAGEM = P_ID_VIAGEM AND SALDO < 0
         ORDER BY SALDO ASC, ID_USUARIO;

        WHILE V_I <= V_CREDORES.COUNT AND V_J <= V_DEVEDORES.COUNT LOOP
            V_VALOR := LEAST(V_CREDORES(V_I).VALOR, V_DEVEDORES(V_J).VALOR);

            V_TRANSFERENCIA := JSON_OBJECT_T();
            V_TRANSFERENCIA.PUT('deIdUsuario',   V_DEVEDORES(V_J).ID_USUARIO);
            V_TRANSFERENCIA.PUT('deNome',        V_DEVEDORES(V_J).NOME);
            V_TRANSFERENCIA.PUT('paraIdUsuario', V_CREDORES(V_I).ID_USUARIO);
            V_TRANSFERENCIA.PUT('paraNome',      V_CREDORES(V_I).NOME);
            V_TRANSFERENCIA.PUT('valor',         V_VALOR);
            V_RESULTADO.APPEND(V_TRANSFERENCIA);

            V_CREDORES(V_I).VALOR  := V_CREDORES(V_I).VALOR  - V_VALOR;
            V_DEVEDORES(V_J).VALOR := V_DEVEDORES(V_J).VALOR - V_VALOR;

            IF V_CREDORES(V_I).VALOR = 0 THEN
                V_I := V_I + 1;
            END IF;
            IF V_DEVEDORES(V_J).VALOR = 0 THEN
                V_J := V_J + 1;
            END IF;
        END LOOP;

        RETURN V_RESULTADO.TO_CLOB;
    END ACERTO_DE_CONTAS;

END PKG_GASTOS;
/
