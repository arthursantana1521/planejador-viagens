-- =============================================================================
-- 03_triggers.sql
-- Regras que o Oracle não consegue expressar com constraint declarativa
-- (comparam linhas diferentes ou tabelas diferentes).
-- Rodar como PLANEJADOR (normalmente via instalar.sql).
--
-- Códigos de erro (RAISE_APPLICATION_ERROR):
--   -20001  Atividade fora das datas da viagem
--   -20002  Atividade com horário sobreposto a outra da mesma viagem
--   -20003  Gasto fora das datas da viagem
--   -20004  Novas datas da viagem deixariam atividades ou gastos de fora
--
-- Concorrência: os triggers de ATIVIDADE e GASTO travam a linha da VIAGEM
-- (SELECT ... FOR UPDATE). Assim, duas sessões não conseguem inserir
-- atividades sobrepostas ao mesmo tempo, nem alterar as datas da viagem
-- enquanto outra sessão grava uma atividade/gasto nela.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- ATIVIDADE: dentro das datas da viagem e sem sobreposição.
-- Compound trigger: a checagem de sobreposição precisa consultar a própria
-- ATIVIDADE, o que não é permitido em trigger de linha (ORA-04091, tabela
-- mutante). Por isso os IDs são guardados por linha e checados no AFTER STATEMENT.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER TRG_ATIVIDADE_VALIDAR
FOR INSERT OR UPDATE OF ID_VIAGEM, INICIO, FIM ON ATIVIDADE
COMPOUND TRIGGER

    TYPE T_LISTA_IDS IS TABLE OF ATIVIDADE.ID%TYPE;
    V_IDS T_LISTA_IDS := T_LISTA_IDS();

    BEFORE EACH ROW IS
        V_DATA_INICIO VIAGEM.DATA_INICIO%TYPE;
        V_DATA_FIM    VIAGEM.DATA_FIM%TYPE;
    BEGIN
        SELECT DATA_INICIO, DATA_FIM
          INTO V_DATA_INICIO, V_DATA_FIM
          FROM VIAGEM
         WHERE ID = :NEW.ID_VIAGEM
           FOR UPDATE;

        -- DATA_FIM é o último dia da viagem: a atividade pode ir até 23:59:59 dele.
        IF :NEW.INICIO < V_DATA_INICIO OR :NEW.FIM > V_DATA_FIM + 1 THEN
            RAISE_APPLICATION_ERROR(-20001, 'Atividade fora das datas da viagem.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL; -- viagem inexistente: deixa a FK FK_ATIVIDADE_VIAGEM acusar o erro
    END BEFORE EACH ROW;

    AFTER EACH ROW IS
    BEGIN
        V_IDS.EXTEND;
        V_IDS(V_IDS.LAST) := :NEW.ID;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        V_CONFLITOS PLS_INTEGER;
    BEGIN
        FOR I IN 1 .. V_IDS.COUNT LOOP
            -- Dois intervalos se sobrepõem quando cada um começa antes do outro terminar.
            -- Encostar (fim de uma = início da outra) é permitido.
            SELECT COUNT(*)
              INTO V_CONFLITOS
              FROM ATIVIDADE A
              JOIN ATIVIDADE B
                ON B.ID_VIAGEM = A.ID_VIAGEM
               AND B.ID       <> A.ID
               AND B.INICIO    < A.FIM
               AND A.INICIO    < B.FIM
             WHERE A.ID = V_IDS(I);

            IF V_CONFLITOS > 0 THEN
                RAISE_APPLICATION_ERROR(-20002, 'Atividade com horario sobreposto a outra da mesma viagem.');
            END IF;
        END LOOP;
    END AFTER STATEMENT;

END TRG_ATIVIDADE_VALIDAR;
/

-- -----------------------------------------------------------------------------
-- GASTO: data dentro das datas da viagem.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER TRG_GASTO_VALIDAR_DATA
BEFORE INSERT OR UPDATE OF ID_VIAGEM, DATA_GASTO ON GASTO
FOR EACH ROW
DECLARE
    V_DATA_INICIO VIAGEM.DATA_INICIO%TYPE;
    V_DATA_FIM    VIAGEM.DATA_FIM%TYPE;
BEGIN
    SELECT DATA_INICIO, DATA_FIM
      INTO V_DATA_INICIO, V_DATA_FIM
      FROM VIAGEM
     WHERE ID = :NEW.ID_VIAGEM
       FOR UPDATE;

    IF :NEW.DATA_GASTO NOT BETWEEN V_DATA_INICIO AND V_DATA_FIM THEN
        RAISE_APPLICATION_ERROR(-20003, 'Gasto fora das datas da viagem.');
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL; -- viagem inexistente: deixa a FK acusar o erro
END TRG_GASTO_VALIDAR_DATA;
/

-- -----------------------------------------------------------------------------
-- VIAGEM: ao mudar as datas, nada pode ficar fora do novo período.
-- (Sem isso, as regras acima poderiam ser burladas alterando a viagem.)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER TRG_VIAGEM_VALIDAR_DATAS
AFTER UPDATE OF DATA_INICIO, DATA_FIM ON VIAGEM
FOR EACH ROW
DECLARE
    V_FORA PLS_INTEGER;
BEGIN
    SELECT COUNT(*)
      INTO V_FORA
      FROM DUAL
     WHERE EXISTS (SELECT 1
                     FROM ATIVIDADE
                    WHERE ID_VIAGEM = :NEW.ID
                      AND (INICIO < :NEW.DATA_INICIO OR FIM > :NEW.DATA_FIM + 1))
        OR EXISTS (SELECT 1
                     FROM GASTO
                    WHERE ID_VIAGEM = :NEW.ID
                      AND DATA_GASTO NOT BETWEEN :NEW.DATA_INICIO AND :NEW.DATA_FIM);

    IF V_FORA > 0 THEN
        RAISE_APPLICATION_ERROR(-20004, 'As novas datas deixariam atividades ou gastos fora do periodo da viagem.');
    END IF;
END TRG_VIAGEM_VALIDAR_DATAS;
/
