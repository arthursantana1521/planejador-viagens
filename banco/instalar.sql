-- =============================================================================
-- instalar.sql
-- Cria todos os objetos do schema, na ordem. Rodar como PLANEJADOR,
-- de dentro da pasta banco/:
--   sql planejador@localhost:1521/FREEPDB1 @instalar.sql
-- =============================================================================

WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET ECHO OFF
SET FEEDBACK ON
SET SERVEROUTPUT ON

PROMPT === 01 - Tabelas ===
@@01_tabelas.sql

PROMPT === 02 - Indices ===
@@02_indices.sql

PROMPT === 03 - Triggers ===
@@03_triggers.sql

PROMPT === 04 - Package de gastos ===
@@04_pkg_gastos.sql

PROMPT === 05 - Auditoria ===
@@05_auditoria.sql

PROMPT === 06 - Permissoes do usuario da aplicacao ===
@@06_permissoes_app.sql

-- Trigger/procedure com erro de compilação não dispara WHENEVER SQLERROR
-- (é só um aviso). Esta checagem transforma isso em falha.
PROMPT === Verificando objetos invalidos ===
DECLARE
    V_INVALIDOS PLS_INTEGER;
BEGIN
    SELECT COUNT(*) INTO V_INVALIDOS FROM USER_OBJECTS WHERE STATUS = 'INVALID';
    IF V_INVALIDOS > 0 THEN
        RAISE_APPLICATION_ERROR(-20999, V_INVALIDOS || ' objeto(s) invalido(s). Consulte USER_ERRORS.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Instalacao concluida sem erros.');
END;
/

EXIT
