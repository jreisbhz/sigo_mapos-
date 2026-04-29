USE oficina_mecanica;

CREATE TABLE IF NOT EXISTS almoxarifado_itens (
  id               INT          NOT NULL AUTO_INCREMENT,
  tipo_item        ENUM('FERRAMENTA','EQUIPAMENTO') NOT NULL DEFAULT 'FERRAMENTA',
  nome             VARCHAR(150) NOT NULL,
  patrimonio       VARCHAR(30)  NOT NULL,
  marca            VARCHAR(80)  NULL,
  modelo           VARCHAR(80)  NULL,
  numero_serie     VARCHAR(60)  NULL,
  fornecedor_id    INT          NULL,
  localizacao      VARCHAR(60)  NULL,
  data_aquisicao   DATE         NULL,
  valor_aquisicao  DECIMAL(12,2) NULL,
  status_item      ENUM('DISPONIVEL','EM_USO','MANUTENCAO','BAIXADO')
                                NOT NULL DEFAULT 'DISPONIVEL',
  observacao       TEXT         NULL,
  ativo            TINYINT(1)   NOT NULL DEFAULT 1,
  criado_em        DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
                                  ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_almox_patrimonio (patrimonio),
  UNIQUE KEY uq_almox_serie      (numero_serie),
  KEY idx_almox_nome             (nome(80)),
  KEY idx_almox_tipo_status      (tipo_item, status_item),
  KEY idx_almox_local            (localizacao),
  CONSTRAINT fk_almox_fornecedor
    FOREIGN KEY (fornecedor_id) REFERENCES fornecedores(id)
      ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Ferramentas e equipamentos patrimoniais do almoxarifado';