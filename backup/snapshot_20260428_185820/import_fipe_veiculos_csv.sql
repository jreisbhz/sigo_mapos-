USE oficina_mecanica;

-- ============================================================
-- Importacao inicial de dados para fipe_veiculos via CSV
--
-- Como usar:
-- 1. Execute antes o script add_tabela_fipe_veiculos.sql.
-- 2. Gere um CSV UTF-8 com cabecalho e estas colunas, nesta ordem:
--    codigo_fipe,tipo_veiculo,codigo_marca,marca,codigo_modelo,modelo,
--    ano_modelo,combustivel,sigla_combustivel,ativo,observacao
-- 3. Ajuste o caminho do arquivo no comando LOAD DATA LOCAL INFILE.
-- 4. Execute este script no banco da copia.
--
-- Observacao:
-- - Este script foi pensado apenas para veiculos.
-- - Registros duplicados pela chave unica da tabela serao atualizados.
-- ============================================================

DROP TEMPORARY TABLE IF EXISTS tmp_fipe_veiculos_import;

CREATE TEMPORARY TABLE tmp_fipe_veiculos_import (
  codigo_fipe       VARCHAR(20)  NOT NULL,
  tipo_veiculo      VARCHAR(20)  NULL,
  codigo_marca      VARCHAR(20)  NULL,
  marca             VARCHAR(80)  NOT NULL,
  codigo_modelo     VARCHAR(30)  NULL,
  modelo            VARCHAR(150) NOT NULL,
  ano_modelo_txt    VARCHAR(10)  NOT NULL,
  combustivel       VARCHAR(20)  NOT NULL,
  sigla_combustivel VARCHAR(5)   NULL,
  ativo_txt         VARCHAR(5)   NULL,
  observacao        VARCHAR(255) NULL
);

-- Se quiser recarregar tudo do zero, descomente a linha abaixo.
-- TRUNCATE TABLE fipe_veiculos;

LOAD DATA LOCAL INFILE 'C:/13/SIGO_CORRIGIDO/sigo_gtp/Database/fipe_veiculos.csv'
INTO TABLE tmp_fipe_veiculos_import
CHARACTER SET utf8mb4
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(
  codigo_fipe,
  tipo_veiculo,
  codigo_marca,
  marca,
  codigo_modelo,
  modelo,
  ano_modelo_txt,
  combustivel,
  sigla_combustivel,
  ativo_txt,
  observacao
);

INSERT INTO fipe_veiculos (
  codigo_fipe,
  tipo_veiculo,
  codigo_marca,
  marca,
  codigo_modelo,
  modelo,
  ano_modelo,
  combustivel,
  sigla_combustivel,
  ativo,
  observacao
)
SELECT
  TRIM(codigo_fipe) AS codigo_fipe,
  COALESCE(NULLIF(TRIM(tipo_veiculo), ''), 'VEICULO') AS tipo_veiculo,
  NULLIF(TRIM(codigo_marca), '') AS codigo_marca,
  TRIM(marca) AS marca,
  NULLIF(TRIM(codigo_modelo), '') AS codigo_modelo,
  TRIM(modelo) AS modelo,
  CAST(TRIM(ano_modelo_txt) AS UNSIGNED) AS ano_modelo,
  UPPER(TRIM(combustivel)) AS combustivel,
  NULLIF(UPPER(TRIM(sigla_combustivel)), '') AS sigla_combustivel,
  CASE
    WHEN UPPER(TRIM(COALESCE(ativo_txt, '1'))) IN ('0', 'N', 'NAO', 'FALSE') THEN 0
    ELSE 1
  END AS ativo,
  NULLIF(TRIM(observacao), '') AS observacao
FROM tmp_fipe_veiculos_import
WHERE TRIM(codigo_fipe) <> ''
  AND TRIM(marca) <> ''
  AND TRIM(modelo) <> ''
  AND TRIM(ano_modelo_txt) REGEXP '^[0-9]{4}$'
  AND UPPER(TRIM(COALESCE(tipo_veiculo, 'VEICULO'))) = 'VEICULO'
ON DUPLICATE KEY UPDATE
  tipo_veiculo = VALUES(tipo_veiculo),
  codigo_marca = VALUES(codigo_marca),
  marca = VALUES(marca),
  codigo_modelo = VALUES(codigo_modelo),
  modelo = VALUES(modelo),
  sigla_combustivel = VALUES(sigla_combustivel),
  ativo = VALUES(ativo),
  observacao = VALUES(observacao),
  atualizado_em = CURRENT_TIMESTAMP;

SELECT
  COUNT(*) AS total_importado_ou_atualizado,
  COUNT(DISTINCT marca) AS total_marcas,
  COUNT(DISTINCT CONCAT(marca, '|', modelo)) AS total_modelos
FROM fipe_veiculos
WHERE ativo = 1;

DROP TEMPORARY TABLE IF EXISTS tmp_fipe_veiculos_import;