USE oficina_mecanica;

ALTER TABLE veiculos
  ADD COLUMN IF NOT EXISTS id_referencia VARCHAR(20) NULL AFTER cliente_id;

UPDATE veiculos
SET id_referencia = COALESCE(NULLIF(id_referencia, ''), NULLIF(placa, ''))
WHERE (id_referencia IS NULL OR id_referencia = '');
