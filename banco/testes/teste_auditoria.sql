-- =============================================================================
-- testes/teste_auditoria.sql
-- Testa os triggers de auditoria e o PKG_AUDITORIA.
-- Rodar como PLANEJADOR, depois do instalar.sql.
-- Não deixa dados: tudo é desfeito com ROLLBACK no final.
-- =============================================================================

SET SERVEROUTPUT ON

DECLARE
    V_DONO       USUARIO.ID%TYPE;
    V_VIAGEM     VIAGEM.ID%TYPE;
    V_CATEGORIA  CATEGORIA_GASTO.ID%TYPE;
    V_GASTO      GASTO.ID%TYPE;
    V_ULTIMO_ID  AUDITORIA.ID%TYPE;
    V_QTD        PLS_INTEGER;
    V_OPERACAO   AUDITORIA.OPERACAO%TYPE;
    V_ID_USUARIO AUDITORIA.ID_USUARIO%TYPE;
    V_TEXTO      VARCHAR2(200);
    V_NUMERO     NUMBER;
    V_ACERTOS    PLS_INTEGER := 0;
    V_FALHAS     PLS_INTEGER := 0;

    PROCEDURE OK(P_TESTE VARCHAR2) IS
    BEGIN
        V_ACERTOS := V_ACERTOS + 1;
        DBMS_OUTPUT.PUT_LINE('[OK]      ' || P_TESTE);
    END;

    PROCEDURE FALHOU(P_TESTE VARCHAR2, P_DETALHE VARCHAR2) IS
    BEGIN
        V_FALHAS := V_FALHAS + 1;
        DBMS_OUTPUT.PUT_LINE('[FALHOU]  ' || P_TESTE || ' -> ' || P_DETALHE);
    END;

BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Preparando dados de teste ---');

    -- Só olha registros de auditoria criados por este teste
    SELECT NVL(MAX(ID), 0) INTO V_ULTIMO_ID FROM AUDITORIA;

    INSERT INTO USUARIO (NOME, EMAIL, SENHA_HASH) VALUES ('Dono', 'dono.aud@teste.com', 'hash')
    RETURNING ID INTO V_DONO;
    INSERT INTO CATEGORIA_GASTO (NOME) VALUES ('Categoria Auditoria') RETURNING ID INTO V_CATEGORIA;

    PKG_AUDITORIA.DEFINIR_USUARIO(V_DONO);

    DBMS_OUTPUT.PUT_LINE('--- Testes ---');

    -- 1. INSERT registra 'I', sem dados anteriores, com o usuário da sessão
    INSERT INTO VIAGEM (TITULO, DATA_INICIO, DATA_FIM)
    VALUES ('Viagem Auditada', DATE '2027-02-01', DATE '2027-02-05') RETURNING ID INTO V_VIAGEM;

    SELECT COUNT(*), MAX(OPERACAO), MAX(ID_USUARIO)
      INTO V_QTD, V_OPERACAO, V_ID_USUARIO
      FROM AUDITORIA
     WHERE ID > V_ULTIMO_ID AND TABELA = 'VIAGEM' AND ID_REGISTRO = TO_CHAR(V_VIAGEM)
       AND DADOS_ANTERIORES IS NULL;

    IF V_QTD = 1 AND V_OPERACAO = 'I' THEN
        OK('01 INSERT em VIAGEM gera auditoria I sem dados anteriores');
    ELSE
        FALHOU('01 INSERT em VIAGEM gera auditoria I sem dados anteriores', 'qtd=' || V_QTD);
    END IF;

    IF V_ID_USUARIO = V_DONO THEN
        OK('02 Auditoria grava o usuario definido por PKG_AUDITORIA.DEFINIR_USUARIO');
    ELSE
        FALHOU('02 Auditoria grava o usuario definido por PKG_AUDITORIA.DEFINIR_USUARIO',
               'id_usuario=' || NVL(TO_CHAR(V_ID_USUARIO), 'NULL'));
    END IF;

    -- 3. UPDATE guarda o estado anterior em JSON
    UPDATE VIAGEM SET TITULO = 'Titulo Novo' WHERE ID = V_VIAGEM;

    SELECT MAX(JSON_VALUE(DADOS_ANTERIORES, '$.TITULO'))
      INTO V_TEXTO
      FROM AUDITORIA
     WHERE ID > V_ULTIMO_ID AND TABELA = 'VIAGEM' AND ID_REGISTRO = TO_CHAR(V_VIAGEM) AND OPERACAO = 'U';

    IF V_TEXTO = 'Viagem Auditada' THEN
        OK('03 UPDATE guarda o titulo anterior em DADOS_ANTERIORES');
    ELSE
        FALHOU('03 UPDATE guarda o titulo anterior em DADOS_ANTERIORES', 'titulo=' || NVL(V_TEXTO, 'NULL'));
    END IF;

    -- 4. Chave composta de PARTICIPANTE no formato "viagem:usuario"
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_VIAGEM, V_DONO, 'DONO');

    SELECT COUNT(*) INTO V_QTD
      FROM AUDITORIA
     WHERE ID > V_ULTIMO_ID AND TABELA = 'PARTICIPANTE' AND ID_REGISTRO = V_VIAGEM || ':' || V_DONO;

    IF V_QTD = 1 THEN
        OK('04 PARTICIPANTE auditado com chave "viagem:usuario"');
    ELSE
        FALHOU('04 PARTICIPANTE auditado com chave "viagem:usuario"', 'qtd=' || V_QTD);
    END IF;

    -- 5. Gasto pelo package: audita GASTO e DIVISAO_GASTO
    PKG_GASTOS.REGISTRAR_GASTO(V_VIAGEM, V_DONO, V_CATEGORIA, 'Gasto auditado', 100,
                               DATE '2027-02-02', 'IGUALITARIA', NULL, V_GASTO);

    SELECT COUNT(*) INTO V_QTD
      FROM AUDITORIA
     WHERE ID > V_ULTIMO_ID
       AND ((TABELA = 'GASTO' AND ID_REGISTRO = TO_CHAR(V_GASTO))
         OR (TABELA = 'DIVISAO_GASTO' AND ID_REGISTRO = V_GASTO || ':' || V_DONO));

    IF V_QTD = 2 THEN
        OK('05 Registrar gasto audita GASTO e DIVISAO_GASTO');
    ELSE
        FALHOU('05 Registrar gasto audita GASTO e DIVISAO_GASTO', 'qtd=' || V_QTD);
    END IF;

    -- 6. DELETE em cascata audita os filhos com os dados anteriores
    DELETE FROM VIAGEM WHERE ID = V_VIAGEM;

    SELECT MAX(JSON_VALUE(DADOS_ANTERIORES, '$.VALOR' RETURNING NUMBER))
      INTO V_NUMERO
      FROM AUDITORIA
     WHERE ID > V_ULTIMO_ID AND TABELA = 'GASTO' AND ID_REGISTRO = TO_CHAR(V_GASTO) AND OPERACAO = 'D';

    SELECT COUNT(*) INTO V_QTD
      FROM AUDITORIA
     WHERE ID > V_ULTIMO_ID AND OPERACAO = 'D'
       AND TABELA IN ('VIAGEM', 'PARTICIPANTE', 'GASTO', 'DIVISAO_GASTO');

    IF V_NUMERO = 100 AND V_QTD = 4 THEN
        OK('06 Excluir viagem audita a viagem e os filhos apagados em cascata');
    ELSE
        FALHOU('06 Excluir viagem audita a viagem e os filhos apagados em cascata',
               'valor=' || NVL(TO_CHAR(V_NUMERO), 'NULL') || ' qtd=' || V_QTD);
    END IF;

    -- 7. Sem usuário definido, ID_USUARIO fica NULL
    PKG_AUDITORIA.LIMPAR_USUARIO;
    INSERT INTO VIAGEM (TITULO, DATA_INICIO, DATA_FIM)
    VALUES ('Sem usuario', DATE '2027-02-01', DATE '2027-02-02') RETURNING ID INTO V_VIAGEM;

    SELECT MAX(ID_USUARIO), COUNT(*) INTO V_ID_USUARIO, V_QTD
      FROM AUDITORIA
     WHERE ID > V_ULTIMO_ID AND TABELA = 'VIAGEM' AND ID_REGISTRO = TO_CHAR(V_VIAGEM);

    IF V_QTD = 1 AND V_ID_USUARIO IS NULL THEN
        OK('07 Sem usuario definido, ID_USUARIO fica NULL');
    ELSE
        FALHOU('07 Sem usuario definido, ID_USUARIO fica NULL', 'id_usuario=' || V_ID_USUARIO);
    END IF;

    -- 8. ROLLBACK desfaz também a auditoria (mesma transação)
    ROLLBACK;
    SELECT COUNT(*) INTO V_QTD FROM AUDITORIA WHERE ID > V_ULTIMO_ID;
    IF V_QTD = 0 THEN
        OK('08 ROLLBACK desfaz a auditoria junto com a alteracao');
    ELSE
        FALHOU('08 ROLLBACK desfaz a auditoria junto com a alteracao', V_QTD || ' registro(s) sobraram');
    END IF;

    DBMS_OUTPUT.PUT_LINE('--- Resultado: ' || V_ACERTOS || ' OK, ' || V_FALHAS || ' falha(s). Dados desfeitos (ROLLBACK). ---');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        PKG_AUDITORIA.LIMPAR_USUARIO;
        DBMS_OUTPUT.PUT_LINE('[ERRO NO TESTE] ' || SQLERRM);
        DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
END;
/
