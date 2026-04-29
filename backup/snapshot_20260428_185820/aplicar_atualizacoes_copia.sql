USE oficina_mecanica;

-- ============================================================
-- Roteiro unico para aplicar as atualizacoes do banco da copia
-- Projeto: sigo_gtp
--
-- Este script aplica, nesta ordem:
-- 1. Reset do usuario admin
-- 2. Tabela complementar de funcionarios
-- 3. Tabela patrimonial de almoxarifado
-- 4. Tabela de referencia fipe_veiculos
--
-- Observacao importante:
-- A carga de dados da FIPE por CSV continua separada no arquivo
-- Database/import_fipe_veiculos_csv.sql, pois depende do caminho
-- real do arquivo CSV na maquina.
-- ============================================================

-- ------------------------------------------------------------
-- 1. Reset do usuario administrador
-- ------------------------------------------------------------
INSERT INTO usuarios (nome, login, senha, perfil, ativo)
VALUES ('Administrador', 'admin', SHA2('admin123', 256), 'admin', 1)
ON DUPLICATE KEY UPDATE
  nome = VALUES(nome),
  senha = VALUES(senha),
  perfil = VALUES(perfil),
  ativo = VALUES(ativo);

-- ------------------------------------------------------------
-- 2. Dados complementares de funcionarios
-- ------------------------------------------------------------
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

-- ------------------------------------------------------------
-- 3. Almoxarifado patrimonial
-- ------------------------------------------------------------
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

-- ------------------------------------------------------------
-- 4. Referencia FIPE para veiculos
-- ------------------------------------------------------------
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

-- ------------------------------------------------------------
-- 5. Resumo rapido de conferência
-- ------------------------------------------------------------
SELECT 'usuarios.admin' AS item, COUNT(*) AS total
FROM usuarios
WHERE login = 'admin'

UNION ALL

SELECT 'tabela.funcionarios' AS item, COUNT(*) AS total
FROM information_schema.tables
WHERE table_schema = DATABASE()
  AND table_name = 'funcionarios'

UNION ALL

SELECT 'tabela.almoxarifado_itens' AS item, COUNT(*) AS total
FROM information_schema.tables
WHERE table_schema = DATABASE()
  AND table_name = 'almoxarifado_itens'

UNION ALL

SELECT 'tabela.fipe_veiculos' AS item, COUNT(*) AS total
FROM information_schema.tables
WHERE table_schema = DATABASE()
  AND table_name = 'fipe_veiculos';

-- Proximo passo opcional para FIPE:
-- Executar Database/import_fipe_veiculos_csv.sql depois de ajustar
-- o caminho do CSV real.