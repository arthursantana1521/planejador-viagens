-- =============================================================================
-- testes/teste_pkg_gastos.sql
-- Testa PKG_GASTOS: divisão igualitária e personalizada, validações,
-- atualização, saldos (VW_SALDO_PARTICIPANTE) e acerto de contas.
-- Rodar como PLANEJADOR, depois do instalar.sql.
-- Não deixa dados: tudo é desfeito com ROLLBACK no final.
-- =============================================================================

SET SERVEROUTPUT ON

DECLARE
    V_U1        USUARIO.ID%TYPE;
    V_U2        USUARIO.ID%TYPE;
    V_U3        USUARIO.ID%TYPE;
    V_FORA      USUARIO.ID%TYPE;
    V_VIAGEM    VIAGEM.ID%TYPE;
    V_VIAGEM2   VIAGEM.ID%TYPE;
    V_CATEGORIA CATEGORIA_GASTO.ID%TYPE;
    V_GASTO     GASTO.ID%TYPE;
    V_QTD       PLS_INTEGER;
    V_SOMA      NUMBER;
    V_MAIOR     NUMBER;
    V_MENOR     NUMBER;
    V_ACERTO    CLOB;
    V_DE        NUMBER;
    V_PARA      NUMBER;
    V_VALOR     NUMBER;
    V_CODIGO    NUMBER;
    V_MENSAGEM  VARCHAR2(4000);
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

    PROCEDURE CONFERIR_ERRO(P_TESTE VARCHAR2, P_CODIGO_ESPERADO NUMBER,
                            P_CODIGO NUMBER, P_MENSAGEM VARCHAR2) IS
    BEGIN
        IF P_CODIGO = P_CODIGO_ESPERADO THEN
            OK(P_TESTE);
        ELSE
            FALHOU(P_TESTE, 'erro diferente do esperado: ' || P_MENSAGEM);
        END IF;
    END;

    -- Atalho para registrar gasto na viagem de teste.
    PROCEDURE REGISTRAR(P_VIAGEM NUMBER, P_PAGADOR NUMBER, P_DESCRICAO VARCHAR2, P_VALOR NUMBER,
                        P_TIPO VARCHAR2, P_DIVISAO VARCHAR2) IS
    BEGIN
        PKG_GASTOS.REGISTRAR_GASTO(P_VIAGEM, P_PAGADOR, V_CATEGORIA, P_DESCRICAO, P_VALOR,
                                   DATE '2027-01-11', P_TIPO, P_DIVISAO, V_GASTO);
    END;

BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Preparando dados de teste ---');

    INSERT INTO USUARIO (NOME, EMAIL, SENHA_HASH) VALUES ('U1', 'u1@teste.com', 'hash') RETURNING ID INTO V_U1;
    INSERT INTO USUARIO (NOME, EMAIL, SENHA_HASH) VALUES ('U2', 'u2@teste.com', 'hash') RETURNING ID INTO V_U2;
    INSERT INTO USUARIO (NOME, EMAIL, SENHA_HASH) VALUES ('U3', 'u3@teste.com', 'hash') RETURNING ID INTO V_U3;
    INSERT INTO USUARIO (NOME, EMAIL, SENHA_HASH) VALUES ('Fora', 'fora@teste.com', 'hash') RETURNING ID INTO V_FORA;

    INSERT INTO CATEGORIA_GASTO (NOME) VALUES ('Categoria Teste') RETURNING ID INTO V_CATEGORIA;

    -- Viagem 1: testes de divisão e validação
    INSERT INTO VIAGEM (TITULO, DATA_INICIO, DATA_FIM)
    VALUES ('Viagem Teste 1', DATE '2027-01-10', DATE '2027-01-15') RETURNING ID INTO V_VIAGEM;
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_VIAGEM, V_U1, 'DONO');
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_VIAGEM, V_U2, 'EDITOR');
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_VIAGEM, V_U3, 'CONVIDADO');

    -- Viagem 2: testes de saldo e acerto (números redondos)
    INSERT INTO VIAGEM (TITULO, DATA_INICIO, DATA_FIM)
    VALUES ('Viagem Teste 2', DATE '2027-01-10', DATE '2027-01-15') RETURNING ID INTO V_VIAGEM2;
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_VIAGEM2, V_U1, 'DONO');
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_VIAGEM2, V_U2, 'EDITOR');
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_VIAGEM2, V_U3, 'EDITOR');

    DBMS_OUTPUT.PUT_LINE('--- Testes ---');

    -- 1. Igualitária entre todos: 100 / 3 = 33,34 + 33,33 + 33,33
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Igualitaria todos', 100, 'IGUALITARIA', NULL);
        SELECT COUNT(*), SUM(VALOR_PARTE), MAX(VALOR_PARTE), MIN(VALOR_PARTE)
          INTO V_QTD, V_SOMA, V_MAIOR, V_MENOR
          FROM DIVISAO_GASTO WHERE ID_GASTO = V_GASTO;
        IF V_QTD = 3 AND V_SOMA = 100 AND V_MAIOR = 33.34 AND V_MENOR = 33.33 THEN
            OK('01 Igualitaria 100/3 = 33,34 + 33,33 + 33,33');
        ELSE
            FALHOU('01 Igualitaria 100/3 = 33,34 + 33,33 + 33,33',
                   'qtd=' || V_QTD || ' soma=' || V_SOMA || ' maior=' || V_MAIOR || ' menor=' || V_MENOR);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('01 Igualitaria 100/3 = 33,34 + 33,33 + 33,33', SQLERRM);
    END;

    -- 2. Igualitária só entre alguns
    BEGIN
        REGISTRAR(V_VIAGEM, V_U2, 'Igualitaria parcial', 50, 'IGUALITARIA', '[' || V_U1 || ',' || V_U2 || ']');
        SELECT COUNT(*), MIN(VALOR_PARTE), MAX(VALOR_PARTE)
          INTO V_QTD, V_MENOR, V_MAIOR
          FROM DIVISAO_GASTO WHERE ID_GASTO = V_GASTO;
        IF V_QTD = 2 AND V_MENOR = 25 AND V_MAIOR = 25 THEN
            OK('02 Igualitaria entre 2 participantes escolhidos');
        ELSE
            FALHOU('02 Igualitaria entre 2 participantes escolhidos', 'qtd=' || V_QTD);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('02 Igualitaria entre 2 participantes escolhidos', SQLERRM);
    END;

    -- 3. Personalizada válida
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Personalizada ok', 90, 'PERSONALIZADA',
                  '[{"idUsuario":' || V_U1 || ',"valor":30},{"idUsuario":' || V_U2 || ',"valor":60}]');
        SELECT COUNT(*), SUM(VALOR_PARTE) INTO V_QTD, V_SOMA FROM DIVISAO_GASTO WHERE ID_GASTO = V_GASTO;
        IF V_QTD = 2 AND V_SOMA = 90 THEN
            OK('03 Personalizada 30 + 60 = 90 aceita');
        ELSE
            FALHOU('03 Personalizada 30 + 60 = 90 aceita', 'qtd=' || V_QTD || ' soma=' || V_SOMA);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('03 Personalizada 30 + 60 = 90 aceita', SQLERRM);
    END;

    -- 4. Soma diferente do valor -> erro e o gasto NÃO fica gravado
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Soma errada', 100, 'PERSONALIZADA',
                  '[{"idUsuario":' || V_U1 || ',"valor":30},{"idUsuario":' || V_U2 || ',"valor":60}]');
        FALHOU('04 Soma das partes diferente do valor e barrada', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('04 Soma das partes diferente do valor e barrada', -20013, SQLCODE, SQLERRM);
    END;
    SELECT COUNT(*) INTO V_QTD FROM GASTO WHERE ID_VIAGEM = V_VIAGEM AND DESCRICAO = 'Soma errada';
    IF V_QTD = 0 THEN
        OK('05 Gasto com divisao invalida nao fica gravado (SAVEPOINT)');
    ELSE
        FALHOU('05 Gasto com divisao invalida nao fica gravado (SAVEPOINT)', 'gasto ficou gravado');
    END IF;

    -- 6. Usuário que não participa da viagem
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Com intruso', 100, 'PERSONALIZADA',
                  '[{"idUsuario":' || V_U1 || ',"valor":50},{"idUsuario":' || V_FORA || ',"valor":50}]');
        FALHOU('06 Usuario fora da viagem na divisao e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('06 Usuario fora da viagem na divisao e barrado', -20012, SQLCODE, SQLERRM);
    END;

    -- 7. Usuário repetido
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Repetido', 100, 'PERSONALIZADA',
                  '[{"idUsuario":' || V_U1 || ',"valor":50},{"idUsuario":' || V_U1 || ',"valor":50}]');
        FALHOU('07 Usuario repetido na divisao e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('07 Usuario repetido na divisao e barrado', -20014, SQLCODE, SQLERRM);
    END;

    -- 8. Mais de duas casas decimais
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Tres casas', 100, 'PERSONALIZADA',
                  '[{"idUsuario":' || V_U1 || ',"valor":33.333},{"idUsuario":' || V_U2 || ',"valor":66.667}]');
        FALHOU('08 Parte com tres casas decimais e barrada', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('08 Parte com tres casas decimais e barrada', -20016, SQLCODE, SQLERRM);
    END;

    -- 9. Tipo de divisão inválido
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Tipo errado', 100, 'METADE', NULL);
        FALHOU('09 Tipo de divisao invalido e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('09 Tipo de divisao invalido e barrado', -20010, SQLCODE, SQLERRM);
    END;

    -- 10. Divisão vazia
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Vazia', 100, 'PERSONALIZADA', '[]');
        FALHOU('10 Divisao vazia e barrada', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('10 Divisao vazia e barrada', -20011, SQLCODE, SQLERRM);
    END;

    -- 11. Atualizar gasto: novo valor e troca de personalizada para igualitária
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Para atualizar', 90, 'PERSONALIZADA',
                  '[{"idUsuario":' || V_U1 || ',"valor":90}]');
        PKG_GASTOS.ATUALIZAR_GASTO(V_GASTO, V_U2, V_CATEGORIA, 'Atualizado', 60,
                                   DATE '2027-01-12', 'IGUALITARIA', NULL);
        SELECT COUNT(*), SUM(VALOR_PARTE) INTO V_QTD, V_SOMA FROM DIVISAO_GASTO WHERE ID_GASTO = V_GASTO;
        IF V_QTD = 3 AND V_SOMA = 60 THEN
            OK('11 Atualizar gasto regrava a divisao');
        ELSE
            FALHOU('11 Atualizar gasto regrava a divisao', 'qtd=' || V_QTD || ' soma=' || V_SOMA);
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('11 Atualizar gasto regrava a divisao', SQLERRM);
    END;

    -- 12. Atualizar com divisão inválida -> gasto volta ao estado anterior
    BEGIN
        PKG_GASTOS.ATUALIZAR_GASTO(V_GASTO, V_U2, V_CATEGORIA, 'Nao deve ficar', 999,
                                   DATE '2027-01-12', 'PERSONALIZADA', '[{"idUsuario":' || V_U1 || ',"valor":1}]');
        FALHOU('12 Atualizacao invalida e desfeita', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        V_CODIGO   := SQLCODE;   -- guarda antes de rodar outros comandos
        V_MENSAGEM := SQLERRM;
        SELECT VALOR INTO V_VALOR FROM GASTO WHERE ID = V_GASTO;
        SELECT COUNT(*) INTO V_QTD FROM DIVISAO_GASTO WHERE ID_GASTO = V_GASTO;
        IF V_CODIGO = -20013 AND V_VALOR = 60 AND V_QTD = 3 THEN
            OK('12 Atualizacao invalida e desfeita');
        ELSE
            FALHOU('12 Atualizacao invalida e desfeita', 'valor=' || V_VALOR || ' partes=' || V_QTD || ' ' || V_MENSAGEM);
        END IF;
    END;

    -- 13. Atualizar gasto inexistente
    BEGIN
        PKG_GASTOS.ATUALIZAR_GASTO(-1, V_U1, V_CATEGORIA, 'X', 10, DATE '2027-01-12', 'IGUALITARIA', NULL);
        FALHOU('13 Atualizar gasto inexistente e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('13 Atualizar gasto inexistente e barrado', -20015, SQLCODE, SQLERRM);
    END;

    -- 14-16. Saldos e acerto de contas (viagem 2)
    --   U1 paga 90 dividido entre os 3 (30 cada)
    --   U2 paga 30 só para U3
    --   Saldos: U1 = 90 - 30 = +60 | U2 = 30 - 30 = 0 | U3 = 0 - 60 = -60
    --   Acerto esperado: U3 paga 60 para U1 (uma transferência só)
    BEGIN
        REGISTRAR(V_VIAGEM2, V_U1, 'Jantar', 90, 'IGUALITARIA', NULL);
        REGISTRAR(V_VIAGEM2, V_U2, 'Taxi do U3', 30, 'PERSONALIZADA', '[{"idUsuario":' || V_U3 || ',"valor":30}]');

        SELECT SUM(CASE WHEN ID_USUARIO = V_U1 AND SALDO =  60 THEN 1 ELSE 0 END)
             + SUM(CASE WHEN ID_USUARIO = V_U2 AND SALDO =   0 THEN 1 ELSE 0 END)
             + SUM(CASE WHEN ID_USUARIO = V_U3 AND SALDO = -60 THEN 1 ELSE 0 END),
               SUM(SALDO)
          INTO V_QTD, V_SOMA
          FROM VW_SALDO_PARTICIPANTE
         WHERE ID_VIAGEM = V_VIAGEM2;

        IF V_QTD = 3 THEN
            OK('14 Saldos: U1 +60, U2 0, U3 -60');
        ELSE
            FALHOU('14 Saldos: U1 +60, U2 0, U3 -60', V_QTD || ' de 3 saldos corretos');
        END IF;

        IF V_SOMA = 0 THEN
            OK('15 Soma dos saldos da viagem e zero');
        ELSE
            FALHOU('15 Soma dos saldos da viagem e zero', 'soma=' || V_SOMA);
        END IF;

        V_ACERTO := PKG_GASTOS.ACERTO_DE_CONTAS(V_VIAGEM2);
        SELECT COUNT(*), MAX(DE), MAX(PARA), MAX(VALOR)
          INTO V_QTD, V_DE, V_PARA, V_VALOR
          FROM JSON_TABLE(V_ACERTO, '$[*]'
                   COLUMNS (DE    NUMBER PATH '$.deIdUsuario',
                            PARA  NUMBER PATH '$.paraIdUsuario',
                            VALOR NUMBER PATH '$.valor'));
        IF V_QTD = 1 AND V_DE = V_U3 AND V_PARA = V_U1 AND V_VALOR = 60 THEN
            OK('16 Acerto de contas: U3 paga 60 para U1');
        ELSE
            FALHOU('16 Acerto de contas: U3 paga 60 para U1', DBMS_LOB.SUBSTR(V_ACERTO, 400, 1));
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('14-16 Saldos e acerto de contas', SQLERRM);
    END;

    -- 17. Acerto de viagem sem gastos = lista vazia
    BEGIN
        DELETE FROM GASTO WHERE ID_VIAGEM = V_VIAGEM2;
        V_ACERTO := PKG_GASTOS.ACERTO_DE_CONTAS(V_VIAGEM2);
        IF DBMS_LOB.SUBSTR(V_ACERTO, 10, 1) = '[]' THEN
            OK('17 Acerto de viagem sem gastos e lista vazia');
        ELSE
            FALHOU('17 Acerto de viagem sem gastos e lista vazia', DBMS_LOB.SUBSTR(V_ACERTO, 400, 1));
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('17 Acerto de viagem sem gastos e lista vazia', SQLERRM);
    END;

    -- 18. JSON malformado
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'JSON quebrado', 100, 'PERSONALIZADA', '[{"idUsuario": 1, "valor": ');
        FALHOU('18 JSON malformado e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('18 JSON malformado e barrado', -20017, SQLCODE, SQLERRM);
    END;

    -- 19. Campo faltando (sem "valor")
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Sem valor', 100, 'PERSONALIZADA', '[{"idUsuario":' || V_U1 || '}]');
        FALHOU('19 Item sem "valor" e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('19 Item sem "valor" e barrado', -20017, SQLCODE, SQLERRM);
    END;

    -- 20. JSON que não é lista
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Objeto', 100, 'IGUALITARIA', '{"ids": [1, 2]}');
        FALHOU('20 JSON que nao e lista e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('20 JSON que nao e lista e barrado', -20017, SQLCODE, SQLERRM);
    END;

    -- 21. Excluir gasto leva a divisão junto
    BEGIN
        REGISTRAR(V_VIAGEM, V_U1, 'Para excluir', 30, 'IGUALITARIA', NULL);
        PKG_GASTOS.EXCLUIR_GASTO(V_GASTO);
        SELECT (SELECT COUNT(*) FROM GASTO WHERE ID = V_GASTO)
             + (SELECT COUNT(*) FROM DIVISAO_GASTO WHERE ID_GASTO = V_GASTO)
          INTO V_QTD FROM DUAL;
        IF V_QTD = 0 THEN
            OK('21 Excluir gasto apaga o gasto e a divisao');
        ELSE
            FALHOU('21 Excluir gasto apaga o gasto e a divisao', V_QTD || ' registro(s) sobraram');
        END IF;
    EXCEPTION WHEN OTHERS THEN
        FALHOU('21 Excluir gasto apaga o gasto e a divisao', SQLERRM);
    END;

    -- 22. Excluir gasto inexistente
    BEGIN
        PKG_GASTOS.EXCLUIR_GASTO(-1);
        FALHOU('22 Excluir gasto inexistente e barrado', 'nao deu erro');
    EXCEPTION WHEN OTHERS THEN
        CONFERIR_ERRO('22 Excluir gasto inexistente e barrado', -20015, SQLCODE, SQLERRM);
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
