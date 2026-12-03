-- =============================================================================
-- 01_tabelas.sql
-- Tabelas e constraints declarativas (modelagem v1).
-- Rodar como PLANEJADOR (normalmente via instalar.sql).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- USUARIO
-- -----------------------------------------------------------------------------
CREATE TABLE USUARIO (
    ID          NUMBER GENERATED ALWAYS AS IDENTITY,
    NOME        VARCHAR2(100)  NOT NULL,
    EMAIL       VARCHAR2(254)  NOT NULL,
    SENHA_HASH  VARCHAR2(100),
    GOOGLE_ID   VARCHAR2(255),
    CRIADO_EM   TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT PK_USUARIO PRIMARY KEY (ID),
    CONSTRAINT UK_USUARIO_EMAIL UNIQUE (EMAIL),
    CONSTRAINT UK_USUARIO_GOOGLE_ID UNIQUE (GOOGLE_ID),
    -- e-mail sempre gravado em minúsculas: o UNIQUE vira case-insensitive na prática
    CONSTRAINT CK_USUARIO_EMAIL_MINUSCULO CHECK (EMAIL = LOWER(EMAIL)),
    CONSTRAINT CK_USUARIO_EMAIL_FORMATO CHECK (REGEXP_LIKE(EMAIL, '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$')),
    -- todo usuário precisa de ao menos uma forma de login
    CONSTRAINT CK_USUARIO_FORMA_LOGIN CHECK (SENHA_HASH IS NOT NULL OR GOOGLE_ID IS NOT NULL)
);

COMMENT ON TABLE  USUARIO            IS 'Usuarios do sistema.';
COMMENT ON COLUMN USUARIO.SENHA_HASH IS 'Hash BCrypt da senha (nunca a senha em texto). NULL para quem so entra pelo Google.';
COMMENT ON COLUMN USUARIO.GOOGLE_ID  IS 'Identificador da conta Google (claim "sub" do ID token). NULL para quem so usa senha.';

-- -----------------------------------------------------------------------------
-- VIAGEM
-- -----------------------------------------------------------------------------
CREATE TABLE VIAGEM (
    ID           NUMBER GENERATED ALWAYS AS IDENTITY,
    TITULO       VARCHAR2(120)  NOT NULL,
    DESCRICAO    VARCHAR2(1000),
    DATA_INICIO  DATE           NOT NULL,
    DATA_FIM     DATE           NOT NULL,
    ORCAMENTO    NUMBER(12,2),
    STATUS       VARCHAR2(20)   DEFAULT 'PLANEJADA' NOT NULL,
    CRIADO_EM    TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT PK_VIAGEM PRIMARY KEY (ID),
    CONSTRAINT CK_VIAGEM_PERIODO     CHECK (DATA_FIM >= DATA_INICIO),
    CONSTRAINT CK_VIAGEM_DATAS_SEM_HORA CHECK (DATA_INICIO = TRUNC(DATA_INICIO) AND DATA_FIM = TRUNC(DATA_FIM)),
    CONSTRAINT CK_VIAGEM_ORCAMENTO   CHECK (ORCAMENTO IS NULL OR ORCAMENTO >= 0),
    CONSTRAINT CK_VIAGEM_STATUS      CHECK (STATUS IN ('PLANEJADA', 'EM_ANDAMENTO', 'CONCLUIDA', 'CANCELADA'))
);

COMMENT ON TABLE  VIAGEM           IS 'Viagem em grupo. O dono fica em PARTICIPANTE (papel DONO).';
COMMENT ON COLUMN VIAGEM.ORCAMENTO IS 'Orcamento total em BRL (opcional).';

-- -----------------------------------------------------------------------------
-- PARTICIPANTE
-- -----------------------------------------------------------------------------
CREATE TABLE PARTICIPANTE (
    ID_VIAGEM   NUMBER        NOT NULL,
    ID_USUARIO  NUMBER        NOT NULL,
    PAPEL       VARCHAR2(10)  NOT NULL,
    ENTROU_EM   TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT PK_PARTICIPANTE PRIMARY KEY (ID_VIAGEM, ID_USUARIO),
    CONSTRAINT FK_PARTICIPANTE_VIAGEM  FOREIGN KEY (ID_VIAGEM)  REFERENCES VIAGEM (ID) ON DELETE CASCADE,
    CONSTRAINT FK_PARTICIPANTE_USUARIO FOREIGN KEY (ID_USUARIO) REFERENCES USUARIO (ID),
    CONSTRAINT CK_PARTICIPANTE_PAPEL CHECK (PAPEL IN ('DONO', 'EDITOR', 'CONVIDADO'))
);

COMMENT ON TABLE PARTICIPANTE IS 'Usuarios de cada viagem e seus papeis. Um unico DONO por viagem (ver 02_indices.sql).';

-- -----------------------------------------------------------------------------
-- PONTO_INTERESSE (antes LOCAL, que é palavra-chave do Oracle)
-- -----------------------------------------------------------------------------
CREATE TABLE PONTO_INTERESSE (
    ID           NUMBER GENERATED ALWAYS AS IDENTITY,
    NOME         VARCHAR2(150)  NOT NULL,
    CATEGORIA    VARCHAR2(50),
    ENDERECO     VARCHAR2(300),
    CIDADE       VARCHAR2(100),
    PAIS         VARCHAR2(100),
    LOCALIZACAO  SDO_GEOMETRY   NOT NULL,
    CONSTRAINT PK_PONTO_INTERESSE PRIMARY KEY (ID)
);

COMMENT ON TABLE  PONTO_INTERESSE             IS 'Atracoes, restaurantes, hoteis etc. com coordenadas geograficas.';
COMMENT ON COLUMN PONTO_INTERESSE.LOCALIZACAO IS 'Ponto (longitude, latitude) em WGS84, SRID 4326.';

-- -----------------------------------------------------------------------------
-- ATIVIDADE
-- -----------------------------------------------------------------------------
CREATE TABLE ATIVIDADE (
    ID                  NUMBER GENERATED ALWAYS AS IDENTITY,
    ID_VIAGEM           NUMBER         NOT NULL,
    ID_PONTO_INTERESSE  NUMBER,
    TITULO              VARCHAR2(150)  NOT NULL,
    INICIO              TIMESTAMP      NOT NULL,
    FIM                 TIMESTAMP      NOT NULL,
    OBSERVACAO          VARCHAR2(1000),
    CONSTRAINT PK_ATIVIDADE PRIMARY KEY (ID),
    CONSTRAINT FK_ATIVIDADE_VIAGEM          FOREIGN KEY (ID_VIAGEM)          REFERENCES VIAGEM (ID) ON DELETE CASCADE,
    CONSTRAINT FK_ATIVIDADE_PONTO_INTERESSE FOREIGN KEY (ID_PONTO_INTERESSE) REFERENCES PONTO_INTERESSE (ID) ON DELETE SET NULL,
    CONSTRAINT CK_ATIVIDADE_PERIODO CHECK (FIM > INICIO)
);

COMMENT ON TABLE ATIVIDADE IS 'Itens do roteiro. Sem sobreposicao na mesma viagem e dentro das datas da viagem (ver 03_triggers.sql).';

-- -----------------------------------------------------------------------------
-- CATEGORIA_GASTO
-- -----------------------------------------------------------------------------
CREATE TABLE CATEGORIA_GASTO (
    ID    NUMBER GENERATED ALWAYS AS IDENTITY,
    NOME  VARCHAR2(50)  NOT NULL,
    CONSTRAINT PK_CATEGORIA_GASTO PRIMARY KEY (ID),
    CONSTRAINT UK_CATEGORIA_GASTO_NOME UNIQUE (NOME)
);

-- -----------------------------------------------------------------------------
-- GASTO
-- -----------------------------------------------------------------------------
CREATE TABLE GASTO (
    ID            NUMBER GENERATED ALWAYS AS IDENTITY,
    ID_VIAGEM     NUMBER         NOT NULL,
    ID_PAGADOR    NUMBER         NOT NULL,
    ID_CATEGORIA  NUMBER         NOT NULL,
    DESCRICAO     VARCHAR2(200)  NOT NULL,
    VALOR         NUMBER(12,2)   NOT NULL,
    DATA_GASTO    DATE           NOT NULL,
    CONSTRAINT PK_GASTO PRIMARY KEY (ID),
    CONSTRAINT FK_GASTO_VIAGEM    FOREIGN KEY (ID_VIAGEM) REFERENCES VIAGEM (ID) ON DELETE CASCADE,
    -- FK composta: o pagador precisa ser participante DESTA viagem
    CONSTRAINT FK_GASTO_PAGADOR   FOREIGN KEY (ID_VIAGEM, ID_PAGADOR) REFERENCES PARTICIPANTE (ID_VIAGEM, ID_USUARIO),
    CONSTRAINT FK_GASTO_CATEGORIA FOREIGN KEY (ID_CATEGORIA) REFERENCES CATEGORIA_GASTO (ID),
    CONSTRAINT CK_GASTO_VALOR     CHECK (VALOR > 0),
    CONSTRAINT CK_GASTO_DATA_SEM_HORA CHECK (DATA_GASTO = TRUNC(DATA_GASTO))
);

COMMENT ON TABLE  GASTO       IS 'Gastos da viagem. DATA_GASTO dentro das datas da viagem (ver 03_triggers.sql).';
COMMENT ON COLUMN GASTO.VALOR IS 'Valor em BRL.';

-- -----------------------------------------------------------------------------
-- DIVISAO_GASTO
-- -----------------------------------------------------------------------------
CREATE TABLE DIVISAO_GASTO (
    ID_GASTO     NUMBER        NOT NULL,
    ID_USUARIO   NUMBER        NOT NULL,
    VALOR_PARTE  NUMBER(12,2)  NOT NULL,
    CONSTRAINT PK_DIVISAO_GASTO PRIMARY KEY (ID_GASTO, ID_USUARIO),
    CONSTRAINT FK_DIVISAO_GASTO_GASTO   FOREIGN KEY (ID_GASTO)   REFERENCES GASTO (ID) ON DELETE CASCADE,
    CONSTRAINT FK_DIVISAO_GASTO_USUARIO FOREIGN KEY (ID_USUARIO) REFERENCES USUARIO (ID),
    CONSTRAINT CK_DIVISAO_GASTO_VALOR   CHECK (VALOR_PARTE > 0)
);

COMMENT ON TABLE DIVISAO_GASTO IS 'Parte de cada participante em um gasto. Soma das partes = valor do gasto (validado no package de gastos).';

-- -----------------------------------------------------------------------------
-- AUDITORIA
-- -----------------------------------------------------------------------------
CREATE TABLE AUDITORIA (
    ID                NUMBER GENERATED ALWAYS AS IDENTITY,
    TABELA            VARCHAR2(128)  NOT NULL,
    ID_REGISTRO       VARCHAR2(100)  NOT NULL,
    OPERACAO          CHAR(1)        NOT NULL,
    ID_USUARIO        NUMBER,
    DATA_HORA         TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL,
    DADOS_ANTERIORES  JSON,
    CONSTRAINT PK_AUDITORIA PRIMARY KEY (ID),
    CONSTRAINT CK_AUDITORIA_OPERACAO CHECK (OPERACAO IN ('I', 'U', 'D'))
);

COMMENT ON TABLE  AUDITORIA                  IS 'Historico de alteracoes. Sem FKs de proposito: o registro precisa sobreviver a exclusao do original.';
COMMENT ON COLUMN AUDITORIA.ID_REGISTRO      IS 'Chave do registro alterado; chaves compostas no formato "id1:id2".';
COMMENT ON COLUMN AUDITORIA.ID_USUARIO       IS 'Usuario da aplicacao que fez a alteracao (quando conhecido).';
COMMENT ON COLUMN AUDITORIA.DADOS_ANTERIORES IS 'Estado do registro antes da alteracao (NULL em insercoes).';
