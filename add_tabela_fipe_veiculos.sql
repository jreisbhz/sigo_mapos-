USE oficina_mecanica;

-- ============================================================
-- Tabela de referencia FIPE - somente dados de veiculos
-- Objetivo:
--   armazenar dados de marcas, modelos, anos e combustivel para apoiar
--   o cadastro de veiculos de clientes.
-- Observacao:
--   esta estrutura nao inclui valores FIPE, motos, caminhoes ou onibus.
-- ============================================================

CREATE TABLE IF NOT EXISTS fipe_veiculos (
  id                INT           NOT NULL AUTO_INCREMENT,
  codigo_fipe       VARCHAR(20)   NOT NULL,
  tipo_veiculo      VARCHAR(20)   NOT NULL DEFAULT 'VEICULO'
                                 COMMENT 'Somente registros de veiculos',
  codigo_marca      VARCHAR(20)   NULL,
  marca             VARCHAR(80)   NOT NULL,
  codigo_modelo     VARCHAR(30)   NULL,
  modelo            VARCHAR(150)  NOT NULL,
  ano_modelo        SMALLINT      NOT NULL,
  combustivel       VARCHAR(20)   NOT NULL,
  sigla_combustivel VARCHAR(5)    NULL,
  ativo             TINYINT(1)    NOT NULL DEFAULT 1,
  observacao        VARCHAR(255)  NULL,
  criado_em         DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP
                                 ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_fipe_veiculo_ref (codigo_fipe, ano_modelo, combustivel),
  KEY idx_fipe_marca_modelo (marca, modelo),
  KEY idx_fipe_codigo (codigo_fipe),
  KEY idx_fipe_ano_combustivel (ano_modelo, combustivel)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Tabela de referencia FIPE apenas para dados de veiculos';