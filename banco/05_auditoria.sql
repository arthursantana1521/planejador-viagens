-- =============================================================================
-- 05_auditoria.sql
-- Package PKG_AUDITORIA + triggers que gravam o histórico em AUDITORIA.
-- Rodar como PLANEJADOR (normalmente via instalar.sql).
--
-- Tabelas auditadas: VIAGEM, PARTICIPANTE, ATIVIDADE, GASTO, DIVISAO_GASTO.
-- Fora da auditoria: USUARIO (tem SENHA_HASH, que não deve ser copiado),
-- PONTO_INTERESSE e CATEGORIA_GASTO (cadastros compartilhados, não pertencem a uma viagem).
--
-- Quem fez a alteração: a aplicação informa o ID do usuário logado com
--   PKG_AUDITORIA.DEFINIR_USUARIO(id)   no início da requisição e
--   PKG_AUDITORIA.LIMPAR_USUARIO        no fim (o pool reaproveita conexões).
-- Isso grava o ID no CLIENT_IDENTIFIER da sessão, que os triggers leem.
--
-- A auditoria roda na mesma transação da alteração: se a alteração for
-- desfeita (ROLLBACK), o registro de auditoria também é.
-- =============================================================================

CREATE OR REPLACE PACKAGE PKG_AUDITORIA AS
    PROCEDURE DEFINIR_USUARIO (P_ID_USUARIO IN USUARIO.ID%TYPE);
    PROCEDURE LIMPAR_USUARIO;
    -- ID do usuário da aplicação na sessão atual (NULL se não informado).
    FUNCTION USUARIO_ATUAL RETURN NUMBER;
END PKG_AUDITORIA;
/

CREATE OR REPLACE PACKAGE BODY PKG_AUDITORIA AS

    PROCEDURE DEFINIR_USUARIO (P_ID_USUARIO IN USUARIO.ID%TYPE) IS
    BEGIN
        DBMS_SESSION.SET_IDENTIFIER(TO_CHAR(P_ID_USUARIO));
    END DEFINIR_USUARIO;

    PROCEDURE LIMPAR_USUARIO IS
    BEGIN
        DBMS_SESSION.CLEAR_IDENTIFIER;
    END LIMPAR_USUARIO;

    FUNCTION USUARIO_ATUAL RETURN NUMBER IS
    BEGIN
        RETURN TO_NUMBER(SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER'));
    EXCEPTION
        WHEN VALUE_ERROR OR INVALID_NUMBER THEN
            RETURN NULL; -- identificador que não é número: ignora
    END USUARIO_ATUAL;

END PKG_AUDITORIA;
/

-- -----------------------------------------------------------------------------
-- Um trigger por tabela. DADOS_ANTERIORES = estado antes da alteração
-- (NULL em inserções). INSERTING/UPDATING dizem qual operação disparou.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER TRG_AUD_VIAGEM
AFTER INSERT OR UPDATE OR DELETE ON VIAGEM
FOR EACH ROW
DECLARE
    V_OPERACAO CHAR(1) := CASE WHEN INSERTING THEN 'I' WHEN UPDATING THEN 'U' ELSE 'D' END;
BEGIN
    INSERT INTO AUDITORIA (TABELA, ID_REGISTRO, OPERACAO, ID_USUARIO, DADOS_ANTERIORES)
    VALUES ('VIAGEM', TO_CHAR(COALESCE(:NEW.ID, :OLD.ID)), V_OPERACAO, PKG_AUDITORIA.USUARIO_ATUAL,
            CASE WHEN V_OPERACAO <> 'I' THEN
                JSON_OBJECT('ID'          VALUE :OLD.ID,
                            'TITULO'      VALUE :OLD.TITULO,
                            'DESCRICAO'   VALUE :OLD.DESCRICAO,
                            'DATA_INICIO' VALUE :OLD.DATA_INICIO,
                            'DATA_FIM'    VALUE :OLD.DATA_FIM,
                            'ORCAMENTO'   VALUE :OLD.ORCAMENTO,
                            'STATUS'      VALUE :OLD.STATUS)
            END);
END TRG_AUD_VIAGEM;
/

CREATE OR REPLACE TRIGGER TRG_AUD_PARTICIPANTE
AFTER INSERT OR UPDATE OR DELETE ON PARTICIPANTE
FOR EACH ROW
DECLARE
    V_OPERACAO CHAR(1) := CASE WHEN INSERTING THEN 'I' WHEN UPDATING THEN 'U' ELSE 'D' END;
BEGIN
    INSERT INTO AUDITORIA (TABELA, ID_REGISTRO, OPERACAO, ID_USUARIO, DADOS_ANTERIORES)
    VALUES ('PARTICIPANTE',
            COALESCE(:NEW.ID_VIAGEM, :OLD.ID_VIAGEM) || ':' || COALESCE(:NEW.ID_USUARIO, :OLD.ID_USUARIO),
            V_OPERACAO, PKG_AUDITORIA.USUARIO_ATUAL,
            CASE WHEN V_OPERACAO <> 'I' THEN
                JSON_OBJECT('ID_VIAGEM'  VALUE :OLD.ID_VIAGEM,
                            'ID_USUARIO' VALUE :OLD.ID_USUARIO,
                            'PAPEL'      VALUE :OLD.PAPEL)
            END);
END TRG_AUD_PARTICIPANTE;
/

CREATE OR REPLACE TRIGGER TRG_AUD_ATIVIDADE
AFTER INSERT OR UPDATE OR DELETE ON ATIVIDADE
FOR EACH ROW
DECLARE
    V_OPERACAO CHAR(1) := CASE WHEN INSERTING THEN 'I' WHEN UPDATING THEN 'U' ELSE 'D' END;
BEGIN
    INSERT INTO AUDITORIA (TABELA, ID_REGISTRO, OPERACAO, ID_USUARIO, DADOS_ANTERIORES)
    VALUES ('ATIVIDADE', TO_CHAR(COALESCE(:NEW.ID, :OLD.ID)), V_OPERACAO, PKG_AUDITORIA.USUARIO_ATUAL,
            CASE WHEN V_OPERACAO <> 'I' THEN
                JSON_OBJECT('ID'                 VALUE :OLD.ID,
                            'ID_VIAGEM'          VALUE :OLD.ID_VIAGEM,
                            'ID_PONTO_INTERESSE' VALUE :OLD.ID_PONTO_INTERESSE,
                            'TITULO'             VALUE :OLD.TITULO,
                            'INICIO'             VALUE :OLD.INICIO,
                            'FIM'                VALUE :OLD.FIM,
                            'OBSERVACAO'         VALUE :OLD.OBSERVACAO)
            END);
END TRG_AUD_ATIVIDADE;
/

CREATE OR REPLACE TRIGGER TRG_AUD_GASTO
AFTER INSERT OR UPDATE OR DELETE ON GASTO
FOR EACH ROW
DECLARE
    V_OPERACAO CHAR(1) := CASE WHEN INSERTING THEN 'I' WHEN UPDATING THEN 'U' ELSE 'D' END;
BEGIN
    INSERT INTO AUDITORIA (TABELA, ID_REGISTRO, OPERACAO, ID_USUARIO, DADOS_ANTERIORES)
    VALUES ('GASTO', TO_CHAR(COALESCE(:NEW.ID, :OLD.ID)), V_OPERACAO, PKG_AUDITORIA.USUARIO_ATUAL,
            CASE WHEN V_OPERACAO <> 'I' THEN
                JSON_OBJECT('ID'           VALUE :OLD.ID,
                            'ID_VIAGEM'    VALUE :OLD.ID_VIAGEM,
                            'ID_PAGADOR'   VALUE :OLD.ID_PAGADOR,
                            'ID_CATEGORIA' VALUE :OLD.ID_CATEGORIA,
                            'DESCRICAO'    VALUE :OLD.DESCRICAO,
                            'VALOR'        VALUE :OLD.VALOR,
                            'DATA_GASTO'   VALUE :OLD.DATA_GASTO)
            END);
END TRG_AUD_GASTO;
/

CREATE OR REPLACE TRIGGER TRG_AUD_DIVISAO_GASTO
AFTER INSERT OR UPDATE OR DELETE ON DIVISAO_GASTO
FOR EACH ROW
DECLARE
    V_OPERACAO CHAR(1) := CASE WHEN INSERTING THEN 'I' WHEN UPDATING THEN 'U' ELSE 'D' END;
BEGIN
    INSERT INTO AUDITORIA (TABELA, ID_REGISTRO, OPERACAO, ID_USUARIO, DADOS_ANTERIORES)
    VALUES ('DIVISAO_GASTO',
            COALESCE(:NEW.ID_GASTO, :OLD.ID_GASTO) || ':' || COALESCE(:NEW.ID_USUARIO, :OLD.ID_USUARIO),
            V_OPERACAO, PKG_AUDITORIA.USUARIO_ATUAL,
            CASE WHEN V_OPERACAO <> 'I' THEN
                JSON_OBJECT('ID_GASTO'    VALUE :OLD.ID_GASTO,
                            'ID_USUARIO'  VALUE :OLD.ID_USUARIO,
                            'VALOR_PARTE' VALUE :OLD.VALOR_PARTE)
            END);
END TRG_AUD_DIVISAO_GASTO;
/
