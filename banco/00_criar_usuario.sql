-- =============================================================================
-- 00_criar_usuario.sql
-- Cria o usuário (schema) do projeto com privilégio mínimo.
--
-- RODAR COMO SYSTEM, conectado na PDB (não no CDB$ROOT):
--   sql system@localhost:1521/FREEPDB1 @00_criar_usuario.sql
--
-- A senha é pedida interativamente (ACCEPT ... HIDE) e não fica gravada
-- no script nem no histórico do git.
-- =============================================================================

WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET VERIFY OFF
SET SERVEROUTPUT ON

-- Garante que estamos numa PDB: no CDB$ROOT só é possível criar usuários comuns (C##).
BEGIN
    IF SYS_CONTEXT('USERENV', 'CON_NAME') = 'CDB$ROOT' THEN
        RAISE_APPLICATION_ERROR(-20900, 'Conecte na PDB (ex.: FREEPDB1), não no CDB$ROOT.');
    END IF;
END;
/

DEFINE usuario_app = PLANEJADOR

ACCEPT senha_app CHAR PROMPT 'Senha para o usuario &usuario_app: ' HIDE

CREATE USER &usuario_app IDENTIFIED BY "&senha_app"
    DEFAULT TABLESPACE USERS
    TEMPORARY TABLESPACE TEMP
    QUOTA 500M ON USERS;

-- Privilégio mínimo: só o necessário para criar e usar os próprios objetos.
GRANT CREATE SESSION   TO &usuario_app;
GRANT CREATE TABLE     TO &usuario_app;
GRANT CREATE SEQUENCE  TO &usuario_app;  -- também exigido pelo índice espacial
GRANT CREATE VIEW      TO &usuario_app;
GRANT CREATE PROCEDURE TO &usuario_app;
GRANT CREATE TRIGGER   TO &usuario_app;

UNDEFINE senha_app

BEGIN
    DBMS_OUTPUT.PUT_LINE('Usuario &usuario_app criado com sucesso.');
END;
/

EXIT
