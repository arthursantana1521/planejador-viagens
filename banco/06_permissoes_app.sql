-- =============================================================================
-- 06_permissoes_app.sql
-- Permissões do PLANEJADOR_APP (usuário da aplicação) sobre os objetos do
-- schema PLANEJADOR. Rodar como PLANEJADOR (normalmente via instalar.sql).
-- Exige que 00_criar_usuario.sql já tenha criado o PLANEJADOR_APP.
--
-- Princípio: a aplicação só faz o que precisa.
--   - GASTO e DIVISAO_GASTO: só leitura. Gravar/alterar/excluir gasto é
--     obrigatoriamente pelo PKG_GASTOS, que valida soma das partes = valor.
--   - AUDITORIA: só leitura. Quem grava são os triggers; a aplicação não
--     consegue apagar nem forjar histórico.
--   - CATEGORIA_GASTO: só leitura (cadastro mantido pelos scripts).
--   - Nenhum privilégio de estrutura (CREATE/ALTER/DROP).
--
-- Os packages usam "definer rights" (padrão do Oracle): rodam com as
-- permissões do dono (PLANEJADOR), por isso conseguem gravar em GASTO mesmo
-- quando chamados pelo PLANEJADOR_APP.
--
-- No Spring Boot, as tabelas são acessadas como PLANEJADOR.TABELA; configurar
-- o schema padrão da sessão (ALTER SESSION SET CURRENT_SCHEMA = PLANEJADOR).
-- =============================================================================

GRANT SELECT, INSERT, UPDATE         ON USUARIO               TO PLANEJADOR_APP;
GRANT SELECT, INSERT, UPDATE, DELETE ON VIAGEM                TO PLANEJADOR_APP;
GRANT SELECT, INSERT, UPDATE, DELETE ON PARTICIPANTE          TO PLANEJADOR_APP;
GRANT SELECT, INSERT, UPDATE         ON PONTO_INTERESSE       TO PLANEJADOR_APP;
GRANT SELECT, INSERT, UPDATE, DELETE ON ATIVIDADE             TO PLANEJADOR_APP;
GRANT SELECT                         ON CATEGORIA_GASTO       TO PLANEJADOR_APP;
GRANT SELECT                         ON GASTO                 TO PLANEJADOR_APP;
GRANT SELECT                         ON DIVISAO_GASTO         TO PLANEJADOR_APP;
GRANT SELECT                         ON AUDITORIA             TO PLANEJADOR_APP;
GRANT SELECT                         ON VW_SALDO_PARTICIPANTE TO PLANEJADOR_APP;

GRANT EXECUTE ON PKG_GASTOS    TO PLANEJADOR_APP;
GRANT EXECUTE ON PKG_AUDITORIA TO PLANEJADOR_APP;
