USE oficina_mecanica;

CREATE TABLE IF NOT EXISTS funcionarios (
  id            INT          NOT NULL AUTO_INCREMENT,
  usuario_id    INT          NOT NULL,
  cargo         VARCHAR(80)  NULL,
  cpf           VARCHAR(14)  NULL,
  rg            VARCHAR(20)  NULL,
  email         VARCHAR(150) NULL,
  telefone      VARCHAR(20)  NULL,
  celular       VARCHAR(20)  NULL,
  cep           VARCHAR(9)   NULL,
  logradouro    VARCHAR(150) NULL,
  numero        VARCHAR(10)  NULL,
  complemento   VARCHAR(60)  NULL,
  bairro        VARCHAR(80)  NULL,
  cidade        VARCHAR(80)  NULL,
  uf            CHAR(2)      NULL,
  observacao    TEXT         NULL,
  criado_em     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
                             ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_func_usuario (usuario_id),
  UNIQUE KEY uq_func_cpf     (cpf),
  KEY idx_func_cargo         (cargo),
  KEY idx_func_cidade        (cidade, uf),
  CONSTRAINT fk_func_usuario
    FOREIGN KEY (usuario_id) REFERENCES usuarios(id)
      ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Dados complementares de funcionarios vinculados aos usuarios do sistema';