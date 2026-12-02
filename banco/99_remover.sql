-- =============================================================================
-- 99_remover.sql
-- APAGA todos os objetos do schema (uso em desenvolvimento, para recriar do zero).
-- Rodar como PLANEJADOR:
--   sql planejador@localhost:1521/FREEPDB1 @99_remover.sql
-- Triggers e índices são removidos junto com as tabelas.
-- =============================================================================

SET SERVEROUTPUT ON

BEGIN
    FOR T IN (
        SELECT TABLE_NAME
          FROM USER_TABLES
         WHERE TABLE_NAME IN ('DIVISAO_GASTO', 'GASTO', 'CATEGORIA_GASTO', 'ATIVIDADE',
                              'PONTO_INTERESSE', 'PARTICIPANTE', 'VIAGEM', 'USUARIO', 'AUDITORIA')
    ) LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || T.TABLE_NAME || ' CASCADE CONSTRAINTS PURGE';
        DBMS_OUTPUT.PUT_LINE('Removida: ' || T.TABLE_NAME);
    END LOOP;

    DELETE FROM USER_SDO_GEOM_METADATA WHERE TABLE_NAME = 'PONTO_INTERESSE';
    COMMIT;
END;
/

EXIT
