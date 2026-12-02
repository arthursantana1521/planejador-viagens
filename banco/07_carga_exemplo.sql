-- =============================================================================
-- 07_carga_exemplo.sql
-- Dados de exemplo para a demonstração: usuários fictícios, duas viagens,
-- pontos de interesse reais (coordenadas aproximadas), roteiro e gastos.
-- Rodar como PLANEJADOR, DEPOIS do instalar.sql. Faz COMMIT no final.
--
-- Os gastos são gravados pelo PKG_GASTOS (nunca INSERT direto), então a
-- carga também exercita o package e a auditoria.
--
-- Usuários fictícios: e-mails no domínio example.com (reservado para exemplos).
-- SENHA_HASH é um marcador inválido: ninguém consegue logar com esses usuários
-- até a etapa do back-end definir como a demo terá senha.
-- =============================================================================

SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

DECLARE
    C_SEM_SENHA CONSTANT VARCHAR2(100) := 'SEM_SENHA_DEFINIDA';

    V_ANA     USUARIO.ID%TYPE;
    V_BRUNO   USUARIO.ID%TYPE;
    V_CARLA   USUARIO.ID%TYPE;
    V_DIEGO   USUARIO.ID%TYPE;
    V_RIO     VIAGEM.ID%TYPE;
    V_OURO    VIAGEM.ID%TYPE;
    V_GASTO   GASTO.ID%TYPE;
    V_EXISTE  PLS_INTEGER;

    -- -------------------------------------------------------------------------
    -- Funções/procedures locais: chamadas só em PL/SQL (não dentro de SQL,
    -- ver PLS-00231 em docs/estudar.md).
    -- -------------------------------------------------------------------------
    FUNCTION NOVO_USUARIO(P_NOME VARCHAR2, P_EMAIL VARCHAR2) RETURN USUARIO.ID%TYPE IS
        V_ID USUARIO.ID%TYPE;
    BEGIN
        INSERT INTO USUARIO (NOME, EMAIL, SENHA_HASH)
        VALUES (P_NOME, P_EMAIL, C_SEM_SENHA)
        RETURNING ID INTO V_ID;
        RETURN V_ID;
    END;

    PROCEDURE NOVO_PONTO(P_NOME VARCHAR2, P_CATEGORIA VARCHAR2, P_ENDERECO VARCHAR2,
                         P_CIDADE VARCHAR2, P_PAIS VARCHAR2,
                         P_LONGITUDE NUMBER, P_LATITUDE NUMBER) IS
        V_GEO SDO_GEOMETRY := SDO_GEOMETRY(2001, 4326,
                                  SDO_POINT_TYPE(P_LONGITUDE, P_LATITUDE, NULL), NULL, NULL);
    BEGIN
        INSERT INTO PONTO_INTERESSE (NOME, CATEGORIA, ENDERECO, CIDADE, PAIS, LOCALIZACAO)
        VALUES (P_NOME, P_CATEGORIA, P_ENDERECO, P_CIDADE, P_PAIS, V_GEO);
    END;

    FUNCTION ID_PONTO(P_NOME VARCHAR2) RETURN PONTO_INTERESSE.ID%TYPE IS
        V_ID PONTO_INTERESSE.ID%TYPE;
    BEGIN
        SELECT ID INTO V_ID FROM PONTO_INTERESSE WHERE NOME = P_NOME;
        RETURN V_ID;
    END;

    FUNCTION ID_CATEGORIA(P_NOME VARCHAR2) RETURN CATEGORIA_GASTO.ID%TYPE IS
        V_ID CATEGORIA_GASTO.ID%TYPE;
    BEGIN
        SELECT ID INTO V_ID FROM CATEGORIA_GASTO WHERE NOME = P_NOME;
        RETURN V_ID;
    END;

    PROCEDURE NOVA_ATIVIDADE(P_VIAGEM NUMBER, P_TITULO VARCHAR2, P_INICIO TIMESTAMP,
                             P_FIM TIMESTAMP, P_PONTO VARCHAR2 DEFAULT NULL,
                             P_OBSERVACAO VARCHAR2 DEFAULT NULL) IS
        V_ID_PONTO PONTO_INTERESSE.ID%TYPE;
    BEGIN
        IF P_PONTO IS NOT NULL THEN
            V_ID_PONTO := ID_PONTO(P_PONTO);
        END IF;
        INSERT INTO ATIVIDADE (ID_VIAGEM, ID_PONTO_INTERESSE, TITULO, INICIO, FIM, OBSERVACAO)
        VALUES (P_VIAGEM, V_ID_PONTO, P_TITULO, P_INICIO, P_FIM, P_OBSERVACAO);
    END;

    PROCEDURE NOVO_GASTO(P_VIAGEM NUMBER, P_PAGADOR NUMBER, P_CATEGORIA VARCHAR2,
                         P_DESCRICAO VARCHAR2, P_VALOR NUMBER, P_DATA DATE,
                         P_TIPO VARCHAR2, P_DIVISAO VARCHAR2 DEFAULT NULL) IS
    BEGIN
        PKG_GASTOS.REGISTRAR_GASTO(
            P_ID_VIAGEM    => P_VIAGEM,
            P_ID_PAGADOR   => P_PAGADOR,
            P_ID_CATEGORIA => ID_CATEGORIA(P_CATEGORIA),
            P_DESCRICAO    => P_DESCRICAO,
            P_VALOR        => P_VALOR,
            P_DATA_GASTO   => P_DATA,
            P_TIPO_DIVISAO => P_TIPO,
            P_DIVISAO      => P_DIVISAO,
            O_ID_GASTO     => V_GASTO);
    END;

    -- Monta '[{"idUsuario":1,"valor":100}, ...]' para divisão personalizada.
    -- Usa JSON_OBJECT_T para não depender do separador decimal da sessão.
    FUNCTION PARTE(P_ID_USUARIO NUMBER, P_VALOR NUMBER) RETURN VARCHAR2 IS
        V_OBJ JSON_OBJECT_T := JSON_OBJECT_T();
    BEGIN
        V_OBJ.PUT('idUsuario', P_ID_USUARIO);
        V_OBJ.PUT('valor', P_VALOR);
        RETURN V_OBJ.TO_STRING;
    END;

BEGIN
    SELECT COUNT(*) INTO V_EXISTE FROM USUARIO WHERE EMAIL = 'ana.souza@example.com';
    IF V_EXISTE > 0 THEN
        RAISE_APPLICATION_ERROR(-20901,
            'A carga de exemplo ja foi feita. Para refazer: 99_remover.sql, instalar.sql e esta carga.');
    END IF;

    -- -------------------------------------------------------------------------
    -- Categorias de gasto
    -- -------------------------------------------------------------------------
    INSERT INTO CATEGORIA_GASTO (NOME) VALUES ('Hospedagem');
    INSERT INTO CATEGORIA_GASTO (NOME) VALUES ('Transporte');
    INSERT INTO CATEGORIA_GASTO (NOME) VALUES ('Alimentação');
    INSERT INTO CATEGORIA_GASTO (NOME) VALUES ('Passeios');
    INSERT INTO CATEGORIA_GASTO (NOME) VALUES ('Compras');
    INSERT INTO CATEGORIA_GASTO (NOME) VALUES ('Outros');

    -- -------------------------------------------------------------------------
    -- Usuários (fictícios)
    -- -------------------------------------------------------------------------
    V_ANA   := NOVO_USUARIO('Ana Souza',    'ana.souza@example.com');
    V_BRUNO := NOVO_USUARIO('Bruno Lima',   'bruno.lima@example.com');
    V_CARLA := NOVO_USUARIO('Carla Mendes', 'carla.mendes@example.com');
    V_DIEGO := NOVO_USUARIO('Diego Rocha',  'diego.rocha@example.com');

    -- -------------------------------------------------------------------------
    -- Pontos de interesse (longitude, latitude aproximadas)
    -- -------------------------------------------------------------------------
    NOVO_PONTO('Cristo Redentor',      'ATRACAO', 'Parque Nacional da Tijuca - Alto da Boa Vista', 'Rio de Janeiro', 'Brasil', -43.2105, -22.9519);
    NOVO_PONTO('Pão de Açúcar',        'ATRACAO', 'Av. Pasteur, 520 - Urca',                       'Rio de Janeiro', 'Brasil', -43.1566, -22.9486);
    NOVO_PONTO('Praia de Copacabana',  'PRAIA',   'Av. Atlântica - Copacabana',                    'Rio de Janeiro', 'Brasil', -43.1822, -22.9711);
    NOVO_PONTO('Escadaria Selarón',    'ATRACAO', 'R. Manuel Carneiro - Santa Teresa',             'Rio de Janeiro', 'Brasil', -43.1795, -22.9153);
    NOVO_PONTO('Arcos da Lapa',        'ATRACAO', 'Lapa',                                          'Rio de Janeiro', 'Brasil', -43.1806, -22.9128);
    NOVO_PONTO('Museu do Amanhã',      'MUSEU',   'Praça Mauá, 1 - Centro',                        'Rio de Janeiro', 'Brasil', -43.1795, -22.8944);
    NOVO_PONTO('Jardim Botânico',      'PARQUE',  'R. Jardim Botânico, 1008',                      'Rio de Janeiro', 'Brasil', -43.2245, -22.9674);
    NOVO_PONTO('Parque Lage',          'PARQUE',  'R. Jardim Botânico, 414',                       'Rio de Janeiro', 'Brasil', -43.2117, -22.9600);
    NOVO_PONTO('Estádio do Maracanã',  'ATRACAO', 'Av. Pres. Castelo Branco - Maracanã',           'Rio de Janeiro', 'Brasil', -43.2302, -22.9122);
    NOVO_PONTO('Praça Tiradentes',     'ATRACAO', 'Centro Histórico',                              'Ouro Preto',     'Brasil', -43.5040, -20.3856);
    NOVO_PONTO('Igreja de São Francisco de Assis', 'ATRACAO', 'Largo de Coimbra',                  'Ouro Preto',     'Brasil', -43.5030, -20.3870);
    NOVO_PONTO('Mina da Passagem',     'ATRACAO', 'Passagem de Mariana',                           'Mariana',        'Brasil', -43.4497, -20.3836);

    -- -------------------------------------------------------------------------
    -- Viagem 1: Rio de Janeiro (Ana dona; Diego só visualiza)
    -- -------------------------------------------------------------------------
    INSERT INTO VIAGEM (TITULO, DESCRICAO, DATA_INICIO, DATA_FIM, ORCAMENTO)
    VALUES ('Rio de Janeiro com a galera', 'Cinco dias de praia, trilha e pontos turísticos.',
            DATE '2027-03-10', DATE '2027-03-14', 6000)
    RETURNING ID INTO V_RIO;

    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_RIO, V_ANA,   'DONO');
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_RIO, V_BRUNO, 'EDITOR');
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_RIO, V_CARLA, 'EDITOR');
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_RIO, V_DIEGO, 'CONVIDADO');

    -- Dia 1
    NOVA_ATIVIDADE(V_RIO, 'Check-in no hotel',           TIMESTAMP '2027-03-10 14:00:00', TIMESTAMP '2027-03-10 15:00:00');
    NOVA_ATIVIDADE(V_RIO, 'Fim de tarde em Copacabana',  TIMESTAMP '2027-03-10 16:00:00', TIMESTAMP '2027-03-10 18:30:00', 'Praia de Copacabana');
    NOVA_ATIVIDADE(V_RIO, 'Jantar de chegada',           TIMESTAMP '2027-03-10 20:00:00', TIMESTAMP '2027-03-10 22:00:00');
    -- Dia 2
    NOVA_ATIVIDADE(V_RIO, 'Cristo Redentor',             TIMESTAMP '2027-03-11 08:30:00', TIMESTAMP '2027-03-11 11:30:00', 'Cristo Redentor', 'Subir de trem do Corcovado; comprar ingresso antes.');
    NOVA_ATIVIDADE(V_RIO, 'Almoço no Cosme Velho',       TIMESTAMP '2027-03-11 12:00:00', TIMESTAMP '2027-03-11 13:30:00');
    NOVA_ATIVIDADE(V_RIO, 'Jardim Botânico',             TIMESTAMP '2027-03-11 14:00:00', TIMESTAMP '2027-03-11 16:00:00', 'Jardim Botânico');
    NOVA_ATIVIDADE(V_RIO, 'Café no Parque Lage',         TIMESTAMP '2027-03-11 16:30:00', TIMESTAMP '2027-03-11 18:00:00', 'Parque Lage');
    -- Dia 3
    NOVA_ATIVIDADE(V_RIO, 'Museu do Amanhã',             TIMESTAMP '2027-03-12 09:00:00', TIMESTAMP '2027-03-12 12:00:00', 'Museu do Amanhã');
    NOVA_ATIVIDADE(V_RIO, 'Escadaria Selarón',           TIMESTAMP '2027-03-12 15:00:00', TIMESTAMP '2027-03-12 16:00:00', 'Escadaria Selarón');
    NOVA_ATIVIDADE(V_RIO, 'Arcos da Lapa',               TIMESTAMP '2027-03-12 16:15:00', TIMESTAMP '2027-03-12 17:00:00', 'Arcos da Lapa');
    NOVA_ATIVIDADE(V_RIO, 'Noite na Lapa',               TIMESTAMP '2027-03-12 21:00:00', TIMESTAMP '2027-03-12 23:59:00', 'Arcos da Lapa');
    -- Dia 4
    NOVA_ATIVIDADE(V_RIO, 'Pôr do sol no Pão de Açúcar', TIMESTAMP '2027-03-13 15:00:00', TIMESTAMP '2027-03-13 19:00:00', 'Pão de Açúcar');
    -- Dia 5
    NOVA_ATIVIDADE(V_RIO, 'Tour no Maracanã',            TIMESTAMP '2027-03-14 10:00:00', TIMESTAMP '2027-03-14 12:00:00', 'Estádio do Maracanã');
    NOVA_ATIVIDADE(V_RIO, 'Voo de volta',                TIMESTAMP '2027-03-14 17:00:00', TIMESTAMP '2027-03-14 18:30:00');

    -- Gastos (igualitária sem lista = todos os participantes)
    NOVO_GASTO(V_RIO, V_ANA,   'Hospedagem',  'Hotel em Copacabana (4 noites)', 2400, DATE '2027-03-10', 'IGUALITARIA');
    NOVO_GASTO(V_RIO, V_BRUNO, 'Transporte',  'Uber do aeroporto',               120, DATE '2027-03-10', 'IGUALITARIA');
    NOVO_GASTO(V_RIO, V_CARLA, 'Alimentação', 'Jantar de chegada',               380, DATE '2027-03-10', 'PERSONALIZADA',
               '[' || PARTE(V_ANA, 100) || ',' || PARTE(V_BRUNO, 120) || ',' ||
                      PARTE(V_CARLA, 80) || ',' || PARTE(V_DIEGO, 80) || ']');
    -- 380 / 3 = 126,67 + 126,67 + 126,66 (Diego não foi)
    NOVO_GASTO(V_RIO, V_BRUNO, 'Passeios',    'Ingressos do Cristo',             380, DATE '2027-03-11', 'IGUALITARIA',
               '[' || V_ANA || ',' || V_BRUNO || ',' || V_CARLA || ']');
    NOVO_GASTO(V_RIO, V_DIEGO, 'Alimentação', 'Almoço no Cosme Velho',           210, DATE '2027-03-11', 'IGUALITARIA');
    NOVO_GASTO(V_RIO, V_ANA,   'Passeios',    'Bondinho do Pão de Açúcar',       640, DATE '2027-03-13', 'IGUALITARIA');
    NOVO_GASTO(V_RIO, V_CARLA, 'Compras',     'Lembrancinhas',                   150, DATE '2027-03-13', 'PERSONALIZADA',
               '[' || PARTE(V_CARLA, 150) || ']');
    NOVO_GASTO(V_RIO, V_DIEGO, 'Passeios',    'Tour no Maracanã',                300, DATE '2027-03-14', 'IGUALITARIA',
               '[' || V_BRUNO || ',' || V_DIEGO || ']');

    -- -------------------------------------------------------------------------
    -- Viagem 2: Ouro Preto (Bruno dono)
    -- -------------------------------------------------------------------------
    INSERT INTO VIAGEM (TITULO, DESCRICAO, DATA_INICIO, DATA_FIM, ORCAMENTO)
    VALUES ('Ouro Preto no inverno', 'Fim de semana em cidade histórica.',
            DATE '2027-07-16', DATE '2027-07-18', 1500)
    RETURNING ID INTO V_OURO;

    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_OURO, V_BRUNO, 'DONO');
    INSERT INTO PARTICIPANTE (ID_VIAGEM, ID_USUARIO, PAPEL) VALUES (V_OURO, V_CARLA, 'EDITOR');

    NOVA_ATIVIDADE(V_OURO, 'Passeio pela Praça Tiradentes', TIMESTAMP '2027-07-16 15:00:00', TIMESTAMP '2027-07-16 17:00:00', 'Praça Tiradentes');
    NOVA_ATIVIDADE(V_OURO, 'Igreja de São Francisco',       TIMESTAMP '2027-07-17 09:30:00', TIMESTAMP '2027-07-17 11:00:00', 'Igreja de São Francisco de Assis');
    NOVA_ATIVIDADE(V_OURO, 'Mina da Passagem',              TIMESTAMP '2027-07-17 14:00:00', TIMESTAMP '2027-07-17 16:30:00', 'Mina da Passagem');

    NOVO_GASTO(V_OURO, V_BRUNO, 'Hospedagem',  'Pousada (2 noites)', 560, DATE '2027-07-16', 'IGUALITARIA');
    NOVO_GASTO(V_OURO, V_CARLA, 'Alimentação', 'Comida mineira',     190, DATE '2027-07-17', 'IGUALITARIA');

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Carga de exemplo concluida.');
END;
/

EXIT
