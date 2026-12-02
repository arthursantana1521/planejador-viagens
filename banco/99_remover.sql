-- =============================================================================
-- 99_remover.sql
-- APAGA todos os objetos do schema (uso em desenvolvimento, para recriar do zero).
-- Rodar como PLANEJADOR:
--   sql planejador@localhost:1521/FREEPDB1 @99_remover.sql
-- Triggers e índices são removidos junto com as tabelas.
-- =============================================================================

SET SERVEROUTPUT ON

BEGIN
    FOR O IN (
        SELECT OBJECT_TYPE, OBJECT_NAME
          FROM USER_OBJECTS
         WHERE (OBJECT_TYPE = 'PACKAGE' AND OBJECT_NAME IN ('PKG_GASTOS', 'PKG_AUDITORIA'))
            OR (OBJECT_TYPE = 'VIEW'    AND OBJECT_NAME IN ('VW_SALDO_PARTICIPANTE'))
    ) LOOP
        EXECUTE IMMEDIATE 'DROP ' || O.OBJECT_TYPE || ' ' || O.OBJECT_NAME;
        DBMS_OUTPUT.PUT_LINE('Removido: ' || O.OBJECT_TYPE || ' ' || O.OBJECT_NAME);
    END LOOP;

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
