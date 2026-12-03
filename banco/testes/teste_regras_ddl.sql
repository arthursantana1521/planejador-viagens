-- =============================================================================
-- testes/teste_regras_ddl.sql
-- Testa as regras do DDL (constraints, índice de dono único, triggers,
-- exclusão em cascata e índice espacial).
-- Rodar como PLANEJADOR, depois do instalar.sql.
-- Não deixa dados: tudo é desfeito com ROLLBACK no final.
-- =============================================================================

SET SERVEROUTPUT ON

DECLARE
    V_USUARIO_DONO    USUARIO.ID%TYPE;
    V_USUARIO_EDITOR  USUARIO.ID%TYPE;
    V_USUARIO_FORA    USUARIO.ID%TYPE;
    V_VIAGEM          VIAGEM.ID%TYPE;
    V_CATEGORIA       CATEGORIA_GASTO.ID%TYPE;
    V_PONTO           PONTO_INTERESSE.ID%TYPE;
    V_ATIVIDADE       ATIVIDADE.ID%TYPE;
    V_GASTO           GASTO.ID%TYPE;
    V_QTD             PLS_INTEGER;
    V_GEO_CRISTO      SDO_GEOMETRY;
    V_GEO_COPACABANA  SDO_GEOMETRY;
    V_ACERTOS         PLS_INTEGER := 0;
    V_FALHAS          PLS_INTEGER := 0;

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

    -- Chamado no EXCEPTION de um teste que DEVERIA dar erro.
    PROCEDURE CONFERIR_ERRO(P_TESTE VARCHAR2, P_CODIGO_ESPERADO NUMBER,
                            P_CODIGO NUMBER, P_MENSAGEM VARCHAR2) IS
    BEGIN
        IF P_CODIGO = P_CODIGO_ESPERADO THEN
            OK(P_TESTE);
        ELSE
            FALHOU(P_TESTE, 'erro diferente do esperado: ' || P_MENSAGEM);
        END IF;
    END;

    -- Monta um ponto (longitude, latitude) em WGS84.
    -- Função local: só pode ser chamada em PL/SQL, não dentro de comandos SQL
    -- (PLS-00231). Por isso o resultado vai para variáveis antes de ser usado.
    FUNCTION PONTO(P_LONGITUDE NUMBER, P_LATITUDE NUMBER) RETURN SDO_GEOMETRY IS
    BEGIN
        RETURN SDO_GEOMETRY(2001, 4326, SDO_POINT_TYPE(P_LONGITUDE, P_LATITUDE, NULL), NULL, NULL);
    END;

BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Preparando dados de teste ---');

    V_GEO_CRISTO     := PONTO(-43.2105, -22.9519);  -- Cristo Redentor
    V_GEO_COPACABANA := PONTO(-43.1822, -22.9711);  -- Praia de Copacabana

    INSERT INTO USUARIO (NOME, EMAIL, SENHA_HASH)
    VALUES ('Dono Teste', 'dono@teste.com', 'hash') RETURNING ID INTO V_USUARIO_DONO;
    INSERT INTO USUARIO (NOME, EMAIL, SENHA_HASH)
    VALUES ('Editor Teste', 'editor@teste.com', 'hash') RETURNING ID INTO V_USUARIO_EDITOR;
    INSERT INTO USUARIO (NOME, EMAIL, SENHA_HASH)
    VALUES ('Fora Teste', 'fora@teste.com', 'hash') RETURNING ID INTO V_USUARIO_FORA;

    INSERT INTO VIAGEM (TITULO, DATA_INICIO, DATA_FIM, ORCAMENTO)
    VALUES ('Viagem Teste', DATE '2027-01-10', DATE '2027-01-15', 5000)
    RETURNING ID INTO V_VIAGEM;

    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_VIAGEM, V_USUARIO_DONO, 'DONO');
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_VIAGEM, V_USUARIO_EDITOR, 'EDITOR');

    INSERT INTO CATEGORIA_GASTO (NOME) VALUES ('Categoria Teste') RETURNING ID INTO V_CATEGORIA;

    -- Cristo Redentor (Rio de Janeiro)
    INSERT INTO PONTO_INTERESSE (NOME, CATEGORIA, CIDADE, PAIS, LOCALIZACAO)
    VALUES ('Cristo Redentor', 'ATRACAO', 'Rio de Janeiro', 'Brasil', V_GEO_CRISTO)
    RETURNING ID INTO V_PONTO;

    DBMS_OUTPUT.PUT_LINE('--- Testes ---');

    -- 1. Dono único por viagem
    BEGIN
        INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_VIAGEM, V_USUARIO_FORA, 'DONO');
        FALHOU('01 Segundo DONO na mesma viagem e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('01 Segundo DONO na mesma viagem e barrado', -1, SQLCODE, SQLERRM);
    END;

    -- 2. Atividade válida
    BEGIN
        INSERT INTO ATIVIDADE (ID_VIAGEM, ID_PONTO_INTERESSE, TITULO, INICIO, FIM)
        VALUES (V_VIAGEM, V_PONTO, 'Visita ao Cristo',
                TIMESTAMP '2027-01-10 09:00:00', TIMESTAMP '2027-01-10 11:00:00')
        RETURNING ID INTO V_ATIVIDADE;
        OK('02 Atividade dentro das datas e aceita');
    EXCEPTION WHEN OTHERS THEN
        FALHOU('02 Atividade dentro das datas e aceita', SQLERRM);
    END;

    -- 3. Atividade que só encosta na anterior (11:00 -> 12:00)
    BEGIN
        INSERT INTO ATIVIDADE (ID_VIAGEM, TITULO, INICIO, FIM)
        VALUES (V_VIAGEM, 'Almoco', TIMESTAMP '2027-01-10 11:00:00', TIMESTAMP '2027-01-10 12:00:00');
        OK('03 Atividade que so encosta na anterior e aceita');
    EXCEPTION WHEN OTHERS THEN
        FALHOU('03 Atividade que so encosta na anterior e aceita', SQLERRM);
    END;

    -- 4. Atividade sobreposta
    BEGIN
        INSERT INTO ATIVIDADE (ID_VIAGEM, TITULO, INICIO, FIM)
        VALUES (V_VIAGEM, 'Sobreposta', TIMESTAMP '2027-01-10 10:30:00', TIMESTAMP '2027-01-10 11:30:00');
        FALHOU('04 Atividade sobreposta e barrada', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('04 Atividade sobreposta e barrada', -20002, SQLCODE, SQLERRM);
    END;

    -- 5. UPDATE que cria sobreposição
    BEGIN
        UPDATE ATIVIDADE SET FIM = TIMESTAMP '2027-01-10 11:30:00' WHERE ID = V_ATIVIDADE;
        FALHOU('05 UPDATE que cria sobreposicao e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('05 UPDATE que cria sobreposicao e barrado', -20002, SQLCODE, SQLERRM);
    END;

    -- 6. Atividade antes do início da viagem
    BEGIN
        INSERT INTO ATIVIDADE (ID_VIAGEM, TITULO, INICIO, FIM)
        VALUES (V_VIAGEM, 'Antes', TIMESTAMP '2027-01-09 10:00:00', TIMESTAMP '2027-01-09 11:00:00');
        FALHOU('06 Atividade antes da viagem e barrada', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('06 Atividade antes da viagem e barrada', -20001, SQLCODE, SQLERRM);
    END;

    -- 7. Atividade no último dia, até 23:59 (permitida)
    BEGIN
        INSERT INTO ATIVIDADE (ID_VIAGEM, TITULO, INICIO, FIM)
        VALUES (V_VIAGEM, 'Ultima noite', TIMESTAMP '2027-01-15 22:00:00', TIMESTAMP '2027-01-15 23:59:00');
        OK('07 Atividade no ultimo dia ate 23:59 e aceita');
    EXCEPTION WHEN OTHERS THEN
        FALHOU('07 Atividade no ultimo dia ate 23:59 e aceita', SQLERRM);
    END;

    -- 8. Atividade que passa do último dia
    BEGIN
        INSERT INTO ATIVIDADE (ID_VIAGEM, TITULO, INICIO, FIM)
        VALUES (V_VIAGEM, 'Depois', TIMESTAMP '2027-01-15 23:59:30', TIMESTAMP '2027-01-16 01:00:00');
        FALHOU('08 Atividade que passa do ultimo dia e barrada', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('08 Atividade que passa do ultimo dia e barrada', -20001, SQLCODE, SQLERRM);
    END;

    -- 9. Fim antes do início
    BEGIN
        INSERT INTO ATIVIDADE (ID_VIAGEM, TITULO, INICIO, FIM)
        VALUES (V_VIAGEM, 'Invertida', TIMESTAMP '2027-01-12 10:00:00', TIMESTAMP '2027-01-12 09:00:00');
        FALHOU('09 Atividade com fim antes do inicio e barrada', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('09 Atividade com fim antes do inicio e barrada', -2290, SQLCODE, SQLERRM);
    END;

    -- 10. Gasto válido + divisão
    BEGIN
        INSERT INTO GASTO (ID_VIAGEM, ID_PAGADOR, ID_CATEGORIA, DESCRICAO, VALOR, DATA_GASTO)
        VALUES (V_VIAGEM, V_USUARIO_DONO, V_CATEGORIA, 'Jantar', 100, DATE '2027-01-11')
        RETURNING ID INTO V_GASTO;
        INSERT INTO DIVISAO_GASTO (ID_GASTO, ID_USUARIO, VALOR_PARTE) VALUES (V_GASTO, V_USUARIO_DONO, 30);
        INSERT INTO DIVISAO_GASTO (ID_GASTO, ID_USUARIO, VALOR_PARTE) VALUES (V_GASTO, V_USUARIO_EDITOR, 70);
        OK('10 Gasto dentro das datas e divisao aceitos');
    EXCEPTION WHEN OTHERS THEN
        FALHOU('10 Gasto dentro das datas e divisao aceitos', SQLERRM);
    END;

    -- 11. Gasto fora das datas
    BEGIN
        INSERT INTO GASTO (ID_VIAGEM, ID_PAGADOR, ID_CATEGORIA, DESCRICAO, VALOR, DATA_GASTO)
        VALUES (V_VIAGEM, V_USUARIO_DONO, V_CATEGORIA, 'Fora', 50, DATE '2027-01-20');
        FALHOU('11 Gasto fora das datas e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('11 Gasto fora das datas e barrado', -20003, SQLCODE, SQLERRM);
    END;

    -- 12. Pagador que não participa da viagem (FK composta)
    BEGIN
        INSERT INTO GASTO (ID_VIAGEM, ID_PAGADOR, ID_CATEGORIA, DESCRICAO, VALOR, DATA_GASTO)
        VALUES (V_VIAGEM, V_USUARIO_FORA, V_CATEGORIA, 'Intruso', 50, DATE '2027-01-11');
        FALHOU('12 Pagador fora da viagem e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('12 Pagador fora da viagem e barrado', -2291, SQLCODE, SQLERRM);
    END;

    -- 13. Valor negativo
    BEGIN
        INSERT INTO GASTO (ID_VIAGEM, ID_PAGADOR, ID_CATEGORIA, DESCRICAO, VALOR, DATA_GASTO)
        VALUES (V_VIAGEM, V_USUARIO_DONO, V_CATEGORIA, 'Negativo', -10, DATE '2027-01-11');
        FALHOU('13 Gasto com valor negativo e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('13 Gasto com valor negativo e barrado', -2290, SQLCODE, SQLERRM);
    END;

    -- 14. Encurtar a viagem deixando atividade/gasto de fora
    BEGIN
        UPDATE VIAGEM SET DATA_FIM = DATE '2027-01-12' WHERE ID = V_VIAGEM;
        FALHOU('14 Encurtar viagem com atividade fora e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('14 Encurtar viagem com atividade fora e barrado', -20004, SQLCODE, SQLERRM);
    END;

    -- 15. E-mail com maiúscula
    BEGIN
        INSERT INTO USUARIO (NOME, EMAIL, SENHA_HASH) VALUES ('Maiuscula', 'Ana@Teste.com', 'hash');
        FALHOU('15 E-mail com maiuscula e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('15 E-mail com maiuscula e barrado', -2290, SQLCODE, SQLERRM);
    END;

    -- 16/17. Busca espacial: o Cristo fica a ~3,6 km deste ponto de Copacabana,
    --        então deve aparecer num raio de 10 km e não num raio de 1 km.
    BEGIN
        SELECT COUNT(*) INTO V_QTD
          FROM PONTO_INTERESSE
         WHERE ID = V_PONTO
           AND SDO_WITHIN_DISTANCE(LOCALIZACAO, V_GEO_COPACABANA, 'distance=10 unit=KM') = 'TRUE';
        IF V_QTD = 1 THEN
            OK('16 Busca espacial encontra ponto a menos de 10 km');
        ELSE
            FALHOU('16 Busca espacial encontra ponto a menos de 10 km', 'nao encontrou');
        END IF;

        SELECT COUNT(*) INTO V_QTD
          FROM PONTO_INTERESSE
         WHERE ID = V_PONTO
           AND SDO_WITHIN_DISTANCE(LOCALIZACAO, V_GEO_COPACABANA, 'distance=1 unit=KM') = 'TRUE';
        IF V_QTD = 0 THEN
            OK('17 Busca espacial ignora ponto a mais de 1 km');
        ELSE
            FALHOU('17 Busca espacial ignora ponto a mais de 1 km', 'encontrou');
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('16/17 Busca espacial', SQLERRM);
    END;

    -- 18. Excluir a viagem apaga tudo em cascata (inclusive gasto -> participante)
    BEGIN
        DELETE FROM VIAGEM WHERE ID = V_VIAGEM;

        SELECT (SELECT COUNT(*) FROM PARTICIPANTE WHERE ID_VIAGEM = V_VIAGEM)
             + (SELECT COUNT(*) FROM ATIVIDADE    WHERE ID_VIAGEM = V_VIAGEM)
             + (SELECT COUNT(*) FROM GASTO        WHERE ID_VIAGEM = V_VIAGEM)
             + (SELECT COUNT(*) FROM DIVISAO_GASTO WHERE ID_GASTO = V_GASTO)
          INTO V_QTD
          FROM DUAL;

        IF V_QTD = 0 THEN
            OK('18 Excluir viagem apaga participantes, atividades, gastos e divisoes');
        ELSE
            FALHOU('18 Excluir viagem apaga participantes, atividades, gastos e divisoes', V_QTD || ' registro(s) sobraram');
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('18 Excluir viagem apaga participantes, atividades, gastos e divisoes', SQLERRM);
    END;

    -- 19. Usuário sem nenhuma forma de login
    BEGIN
        INSERT INTO USUARIO (NOME, EMAIL) VALUES ('Sem login', 'semlogin@teste.com');
        FALHOU('19 Usuario sem senha e sem Google e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('19 Usuario sem senha e sem Google e barrado', -2290, SQLCODE, SQLERRM);
    END;

    -- 20. Usuário só com Google (sem senha)
    BEGIN
        INSERT INTO USUARIO (NOME, EMAIL, GOOGLE_ID) VALUES ('So Google', 'google@teste.com', '1234567890');
        OK('20 Usuario so com Google e aceito');
    EXCEPTION WHEN OTHERS THEN
        FALHOU('20 Usuario so com Google e aceito', SQLERRM);
    END;

    -- 21. Mesma conta Google em dois usuários
    BEGIN
        INSERT INTO USUARIO (NOME, EMAIL, GOOGLE_ID) VALUES ('Google 2', 'google2@teste.com', '1234567890');
        FALHOU('21 Mesma conta Google em dois usuarios e barrada', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('21 Mesma conta Google em dois usuarios e barrada', -1, SQLCODE, SQLERRM);
    END;

    ROLLBACK;

    DBMS_OUTPUT.PUT_LINE('--- Resultado: ' || V_ACERTOS || ' OK, ' || V_FALHAS || ' falha(s). Dados desfeitos (ROLLBACK). ---');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('[ERRO NA PREPARACAO] ' || SQLERRM);
        DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
END;
/
