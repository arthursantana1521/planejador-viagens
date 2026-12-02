-- =============================================================================
-- 00_criar_usuario.sql
-- Cria os dois usuários do projeto, com privilégio mínimo:
--   PLANEJADOR      dono do schema: cria tabelas, packages etc. Usado só pelos scripts.
--   PLANEJADOR_APP  usado pela aplicação (Spring Boot): só conecta. As permissões
--                   sobre os objetos são dadas em 06_permissoes_app.sql.
--
-- RODAR COMO SYSTEM, conectado na PDB (não no CDB$ROOT):
--   sql system@localhost:1521/FREEPDB1 @00_criar_usuario.sql
--
-- Pode rodar de novo: usuário que já existe é mantido (deixe a senha em branco).
-- As senhas são pedidas interativamente (ACCEPT ... HIDE) e não ficam gravadas
-- no script nem no histórico do git. Evite aspas (' ") na senha.
-- =============================================================================

WHENEVER SQLERROR EXIT FAILURE ROLLBACK
SET VERIFY OFF
SET SERVEROUTPUT ON

-- Garante que estamos numa PDB: no CDB$ROOT só é possível criar usuários comuns (C##).
BEGIN
    IF SYS_CONTEXT('USERENV', 'CON_NAME') = 'CDB$ROOT' THEN
        RAISE_APPLICATION_ERROR(-20900, 'Conecte na PDB (ex.: FREEPDB1), nao no CDB$ROOT.');
    END IF;
END;
/

ACCEPT senha_dono CHAR PROMPT 'Senha do PLANEJADOR (em branco se ja existe): ' HIDE
ACCEPT senha_app  CHAR PROMPT 'Senha do PLANEJADOR_APP (em branco se ja existe): ' HIDE

DECLARE
    PROCEDURE CRIAR_USUARIO(P_USUARIO VARCHAR2, P_SENHA VARCHAR2, P_QUOTA VARCHAR2) IS
        V_EXISTE PLS_INTEGER;
    BEGIN
        SELECT COUNT(*) INTO V_EXISTE FROM DBA_USERS WHERE USERNAME = P_USUARIO;

        IF V_EXISTE > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Usuario ' || P_USUARIO || ' ja existe: mantido.');
            RETURN;
        END IF;

        IF P_SENHA IS NULL THEN
            RAISE_APPLICATION_ERROR(-20901, 'Informe a senha do usuario ' || P_USUARIO || '.');
        END IF;
        IF INSTR(P_SENHA, '"') > 0 THEN
            RAISE_APPLICATION_ERROR(-20902, 'A senha nao pode conter aspas duplas.');
        END IF;

        EXECUTE IMMEDIATE 'CREATE USER ' || P_USUARIO
                       || ' IDENTIFIED BY "' || P_SENHA || '"'
                       || ' DEFAULT TABLESPACE USERS TEMPORARY TABLESPACE TEMP'
                       || CASE WHEN P_QUOTA IS NOT NULL THEN ' QUOTA ' || P_QUOTA || ' ON USERS' END;

        DBMS_OUTPUT.PUT_LINE('Usuario ' || P_USUARIO || ' criado.');
    END;
BEGIN
    -- Dono do schema: quota para guardar dados.
    CRIAR_USUARIO('PLANEJADOR', q'[&senha_dono]', '500M');
    -- Aplicação: sem quota (não é dona de nada; os dados ficam no schema PLANEJADOR).
    CRIAR_USUARIO('PLANEJADOR_APP', q'[&senha_app]', NULL);
END;
/

UNDEFINE senha_dono
UNDEFINE senha_app

-- Dono: só o necessário para criar e usar os próprios objetos.
GRANT CREATE SESSION   TO PLANEJADOR;
GRANT CREATE TABLE     TO PLANEJADOR;
GRANT CREATE SEQUENCE  TO PLANEJADOR;  -- também exigido pelo índice espacial
GRANT CREATE VIEW      TO PLANEJADOR;
GRANT CREATE PROCEDURE TO PLANEJADOR;
GRANT CREATE TRIGGER   TO PLANEJADOR;

-- Aplicação: só conectar. Não cria nem altera nenhuma estrutura.
GRANT CREATE SESSION   TO PLANEJADOR_APP;

EXIT
