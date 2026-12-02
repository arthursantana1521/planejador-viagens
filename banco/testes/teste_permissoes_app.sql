-- =============================================================================
-- testes/teste_permissoes_app.sql
-- Confere que o usuário da aplicação (PLANEJADOR_APP) consegue fazer o que
-- precisa e é BARRADO no que não deve (gravar gasto direto, mexer na
-- auditoria, alterar estrutura).
-- RODAR COMO PLANEJADOR_APP, depois do instalar.sql e do 07_carga_exemplo.sql
-- (usa uma categoria de gasto existente).
-- Não deixa dados: tudo é desfeito com ROLLBACK no final.
--
-- Comandos que devem ser NEGADOS usam SQL dinâmico (EXECUTE IMMEDIATE):
-- em SQL estático o bloco inteiro nem compilaria, por falta de permissão.
-- =============================================================================

SET SERVEROUTPUT ON

-- Mesmo ajuste que o Spring Boot vai fazer: tabelas sem prefixo = schema PLANEJADOR.
ALTER SESSION SET CURRENT_SCHEMA = PLANEJADOR;

DECLARE
    C_SEM_PERMISSAO   CONSTANT NUMBER := -1031;  -- ORA-01031: privilégios insuficientes
    C_FALTA_PRIVILEGIO CONSTANT NUMBER := -41900; -- ORA-41900: falta o privilégio X em Y (Oracle 23ai+)
    C_NAO_EXISTE      CONSTANT NUMBER := -942;   -- ORA-00942: tabela ou view não existe

    V_USUARIO   USUARIO.ID%TYPE;
    V_VIAGEM    VIAGEM.ID%TYPE;
    V_CATEGORIA CATEGORIA_GASTO.ID%TYPE;
    V_GASTO     GASTO.ID%TYPE;
    V_PONTO     PONTO_INTERESSE.ID%TYPE;
    V_GEO       SDO_GEOMETRY;
    V_QTD       PLS_INTEGER;
    V_ACERTOS   PLS_INTEGER := 0;
    V_FALHAS    PLS_INTEGER := 0;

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

    -- Executa um comando que deve ser negado por falta de permissão.
    PROCEDURE DEVE_SER_NEGADO(P_TESTE VARCHAR2, P_COMANDO VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE P_COMANDO;
        FALHOU(P_TESTE, 'comando foi PERMITIDO');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE IN (C_SEM_PERMISSAO, C_FALTA_PRIVILEGIO, C_NAO_EXISTE) THEN
            OK(P_TESTE);
        ELSE
            FALHOU(P_TESTE, 'erro diferente do esperado: ' || SQLERRM);
        END IF;
    END;

BEGIN
    IF USER <> 'PLANEJADOR_APP' THEN
        RAISE_APPLICATION_ERROR(-20990, 'Rode este teste conectado como PLANEJADOR_APP (agora: ' || USER || ').');
    END IF;

    DBMS_OUTPUT.PUT_LINE('--- O que deve ser NEGADO ---');

    -- DDL primeiro: DDL faz COMMIT implícito, então roda antes de existir qualquer dado de teste.
    DEVE_SER_NEGADO('01 Nao consegue apagar tabela (DROP TABLE GASTO)', 'DROP TABLE PLANEJADOR.GASTO');
    DEVE_SER_NEGADO('02 Nao consegue alterar tabela (ALTER TABLE)',     'ALTER TABLE PLANEJADOR.GASTO ADD (X NUMBER)');
    DEVE_SER_NEGADO('03 Nao consegue criar tabela',                     'CREATE TABLE TABELA_INTRUSA (ID NUMBER)');

    DEVE_SER_NEGADO('04 Nao grava GASTO direto (INSERT)',
        'INSERT INTO GASTO (ID_VIAGEM, ID_PAGADOR, ID_CATEGORIA, DESCRICAO, VALOR, DATA_GASTO) VALUES (1, 1, 1, ''x'', 1, SYSDATE)');
    DEVE_SER_NEGADO('05 Nao altera GASTO direto (UPDATE)',  'UPDATE GASTO SET VALOR = 1');
    DEVE_SER_NEGADO('06 Nao apaga GASTO direto (DELETE)',   'DELETE FROM GASTO');
    DEVE_SER_NEGADO('07 Nao grava DIVISAO_GASTO direto',    'INSERT INTO DIVISAO_GASTO (ID_GASTO, ID_USUARIO, VALOR_PARTE) VALUES (1, 1, 1)');
    DEVE_SER_NEGADO('08 Nao altera DIVISAO_GASTO direto',   'UPDATE DIVISAO_GASTO SET VALOR_PARTE = 1');
    DEVE_SER_NEGADO('09 Nao forja AUDITORIA (INSERT)',
        'INSERT INTO AUDITORIA (TABELA, ID_REGISTRO, OPERACAO) VALUES (''X'', ''1'', ''I'')');
    DEVE_SER_NEGADO('10 Nao apaga AUDITORIA (DELETE)',      'DELETE FROM AUDITORIA');
    DEVE_SER_NEGADO('11 Nao altera CATEGORIA_GASTO',        'INSERT INTO CATEGORIA_GASTO (NOME) VALUES (''Intrusa'')');

    DBMS_OUTPUT.PUT_LINE('--- O que deve FUNCIONAR ---');

    BEGIN
        SELECT MIN(ID) INTO V_CATEGORIA FROM CATEGORIA_GASTO;
        IF V_CATEGORIA IS NULL THEN
            RAISE_APPLICATION_ERROR(-20991, 'Nenhuma categoria de gasto: rode 07_carga_exemplo.sql antes.');
        END IF;

        PKG_AUDITORIA.DEFINIR_USUARIO(-1);

        INSERT INTO USUARIO (NOME, EMAIL, SENHA_HASH) VALUES ('App Teste', 'app@teste.com', 'hash')
        RETURNING ID INTO V_USUARIO;
        INSERT INTO VIAGEM (TITULO, DATA_INICIO, DATA_FIM)
        VALUES ('Viagem App', DATE '2027-05-01', DATE '2027-05-03') RETURNING ID INTO V_VIAGEM;
        INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_VIAGEM, V_USUARIO, 'DONO');
        OK('12 Cria usuario, viagem e participante');
    EXCEPTION WHEN OTHERS THEN
        FALHOU('12 Cria usuario, viagem e participante', SQLERRM);
        RAISE; -- sem esses dados os próximos testes não fazem sentido
    END;

    BEGIN
        INSERT INTO ATIVIDADE (ID_VIAGEM, TITULO, INICIO, FIM)
        VALUES (V_VIAGEM, 'Atividade App', TIMESTAMP '2027-05-01 10:00:00', TIMESTAMP '2027-05-01 11:00:00');
        OK('13 Cria atividade (triggers de validacao rodam com permissao do dono)');
    EXCEPTION WHEN OTHERS THEN
        FALHOU('13 Cria atividade (triggers de validacao rodam com permissao do dono)', SQLERRM);
    END;

    BEGIN
        V_GEO := SDO_GEOMETRY(2001, 4326, SDO_POINT_TYPE(-46.6333, -23.5505, NULL), NULL, NULL);
        INSERT INTO PONTO_INTERESSE (NOME, CATEGORIA, CIDADE, PAIS, LOCALIZACAO)
        VALUES ('Ponto App', 'ATRACAO', 'Sao Paulo', 'Brasil', V_GEO) RETURNING ID INTO V_PONTO;

        SELECT COUNT(*) INTO V_QTD
          FROM PONTO_INTERESSE
         WHERE ID = V_PONTO
           AND SDO_WITHIN_DISTANCE(LOCALIZACAO, V_GEO, 'distance=1 unit=KM') = 'TRUE';
        IF V_QTD = 1 THEN
            OK('14 Cria ponto de interesse e faz busca espacial');
        ELSE
            FALHOU('14 Cria ponto de interesse e faz busca espacial', 'busca nao encontrou o ponto');
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('14 Cria ponto de interesse e faz busca espacial', SQLERRM);
    END;

    BEGIN
        PKG_GASTOS.REGISTRAR_GASTO(V_VIAGEM, V_USUARIO, V_CATEGORIA, 'Gasto App', 50,
                                   DATE '2027-05-02', 'IGUALITARIA', NULL, V_GASTO);
        SELECT COUNT(*) INTO V_QTD FROM DIVISAO_GASTO WHERE ID_GASTO = V_GASTO;
        IF V_QTD = 1 THEN
            OK('15 Registra gasto pelo PKG_GASTOS');
        ELSE
            FALHOU('15 Registra gasto pelo PKG_GASTOS', 'divisao com ' || V_QTD || ' parte(s)');
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('15 Registra gasto pelo PKG_GASTOS', SQLERRM);
    END;

    BEGIN
        SELECT COUNT(*) INTO V_QTD FROM VW_SALDO_PARTICIPANTE WHERE ID_VIAGEM = V_VIAGEM AND SALDO = 0;
        IF V_QTD = 1 THEN
            OK('16 Le saldos pela VW_SALDO_PARTICIPANTE');
        ELSE
            FALHOU('16 Le saldos pela VW_SALDO_PARTICIPANTE', 'qtd=' || V_QTD);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('16 Le saldos pela VW_SALDO_PARTICIPANTE', SQLERRM);
    END;

    BEGIN
        SELECT COUNT(*) INTO V_QTD
          FROM AUDITORIA
         WHERE TABELA = 'GASTO' AND ID_REGISTRO = TO_CHAR(V_GASTO) AND ID_USUARIO = -1;
        IF V_QTD = 1 THEN
            OK('17 Le a auditoria (gravada pelo trigger com o usuario da sessao)');
        ELSE
            FALHOU('17 Le a auditoria (gravada pelo trigger com o usuario da sessao)', 'qtd=' || V_QTD);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('17 Le a auditoria (gravada pelo trigger com o usuario da sessao)', SQLERRM);
    END;

    BEGIN
        PKG_GASTOS.EXCLUIR_GASTO(V_GASTO);
        OK('18 Exclui gasto pelo PKG_GASTOS');
    EXCEPTION WHEN OTHERS THEN
        FALHOU('18 Exclui gasto pelo PKG_GASTOS', SQLERRM);
    END;

    BEGIN
        PKG_GASTOS.REGISTRAR_GASTO(V_VIAGEM, V_USUARIO, V_CATEGORIA, 'Outro gasto', 20,
                                   DATE '2027-05-02', 'IGUALITARIA', NULL, V_GASTO);
        DELETE FROM VIAGEM WHERE ID = V_VIAGEM;
        SELECT COUNT(*) INTO V_QTD FROM GASTO WHERE ID_VIAGEM = V_VIAGEM;
        IF V_QTD = 0 THEN
            OK('19 Exclui viagem com gastos (cascata funciona para a aplicacao)');
        ELSE
            FALHOU('19 Exclui viagem com gastos (cascata funciona para a aplicacao)', V_QTD || ' gasto(s) sobraram');
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('19 Exclui viagem com gastos (cascata funciona para a aplicacao)', SQLERRM);
    END;

    ROLLBACK;
    PKG_AUDITORIA.LIMPAR_USUARIO;

    DBMS_OUTPUT.PUT_LINE('--- Resultado: ' || V_ACERTOS || ' OK, ' || V_FALHAS || ' falha(s). Dados desfeitos (ROLLBACK). ---');
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        PKG_AUDITORIA.LIMPAR_USUARIO;
        DBMS_OUTPUT.PUT_LINE('[ERRO NO TESTE] ' || SQLERRM);
        DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
END;
/
