-- =============================================================================
-- 02_indices.sql
-- Índices: chaves estrangeiras, regra de um dono por viagem e índice espacial.
-- Rodar como PLANEJADOR (normalmente via instalar.sql).
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Um único DONO por viagem (índice único baseado em função).
-- Para papéis diferentes de DONO a expressão dá NULL, e linhas com chave
-- totalmente NULL não entram no índice; logo, só os donos competem pela unicidade.
-- -----------------------------------------------------------------------------
CREATE UNIQUE INDEX UX_PARTICIPANTE_UM_DONO
    ON PARTICIPANTE (CASE WHEN PAPEL = 'DONO' THEN ID_VIAGEM END);

-- -----------------------------------------------------------------------------
-- Índices em chaves estrangeiras (evitam full scan e locks de tabela
-- inteira ao excluir/alterar o registro pai) e nas consultas mais comuns.
-- -----------------------------------------------------------------------------
CREATE INDEX IX_PARTICIPANTE_USUARIO   ON PARTICIPANTE (ID_USUARIO);
CREATE INDEX IX_ATIVIDADE_VIAGEM_INICIO ON ATIVIDADE (ID_VIAGEM, INICIO);
CREATE INDEX IX_ATIVIDADE_PONTO        ON ATIVIDADE (ID_PONTO_INTERESSE);
CREATE INDEX IX_GASTO_VIAGEM_DATA      ON GASTO (ID_VIAGEM, DATA_GASTO);
CREATE INDEX IX_GASTO_VIAGEM_PAGADOR   ON GASTO (ID_VIAGEM, ID_PAGADOR);
CREATE INDEX IX_GASTO_CATEGORIA        ON GASTO (ID_CATEGORIA);
CREATE INDEX IX_DIVISAO_GASTO_USUARIO  ON DIVISAO_GASTO (ID_USUARIO);
CREATE INDEX IX_AUDITORIA_REGISTRO     ON AUDITORIA (TABELA, ID_REGISTRO);

-- -----------------------------------------------------------------------------
-- Oracle Spatial: metadados + índice espacial de PONTO_INTERESSE.LOCALIZACAO.
-- SRID 4326 = WGS84 (o mesmo do GPS e do OpenStreetMap).
-- Em coordenadas geodésicas a tolerância é em metros (0.05 = 5 cm).
-- -----------------------------------------------------------------------------
INSERT INTO USER_SDO_GEOM_METADATA (TABLE_NAME, COLUMN_NAME, DIMINFO, SRID)
VALUES (
    'PONTO_INTERESSE',
    'LOCALIZACAO',
    SDO_DIM_ARRAY(
        SDO_DIM_ELEMENT('LONGITUDE', -180, 180, 0.05),
        SDO_DIM_ELEMENT('LATITUDE',   -90,  90, 0.05)
    ),
    4326
);
COMMIT;

CREATE INDEX IX_PONTO_INTERESSE_LOCALIZACAO
    ON PONTO_INTERESSE (LOCALIZACAO)
    INDEXTYPE IS MDSYS.SPATIAL_INDEX_V2
    PARAMETERS ('layer_gtype=POINT');
