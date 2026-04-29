-- ============================================================
--  SISTEMA DE GERENCIAMENTO DE OFICINA MECÂNICA
--  Script SQL Único e Completo — Versão 1.0.0
--  Banco de Dados: MySQL 8.0+ / MariaDB 10.6+
--
--  Conteúdo:
--    1.  Criação do banco e configurações
--    2.  Tabelas principais (14 tabelas)
--    3.  Tabelas auxiliares (auditoria, status log)
--    4.  Índices de performance
--    5.  Views
--    6.  Stored Procedures
--    7.  Functions
--    8.  Triggers
--    9.  Dados iniciais (seed data)
--    10. Dados de exemplo (comentados)
--
--  Execução:
--    mysql -u root -p < oficina_completo.sql
--    ou copiar e executar no MySQL Workbench / HeidiSQL
-- ============================================================

SET @OLD_UNIQUE_CHECKS    = @@UNIQUE_CHECKS,    UNIQUE_CHECKS    = 0;
SET @OLD_FOREIGN_KEY_CHECKS = @@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS = 0;
SET @OLD_SQL_MODE         = @@SQL_MODE,         SQL_MODE         = 'ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';
SET NAMES utf8mb4;

-- ============================================================
-- SEÇÃO 1: BANCO DE DADOS
-- ============================================================

CREATE DATABASE IF NOT EXISTS oficina_mecanica
  CHARACTER SET  utf8mb4
  COLLATE        utf8mb4_unicode_ci;

USE oficina_mecanica;

-- ============================================================
-- SEÇÃO 2: TABELAS
-- ============================================================

-- ------------------------------------------------------------
-- 2.1 USUÁRIOS
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS usuarios (
  id            INT          NOT NULL AUTO_INCREMENT,
  nome          VARCHAR(100) NOT NULL,
  login         VARCHAR(50)  NOT NULL,
  senha         VARCHAR(255) NOT NULL   COMMENT 'SHA-256 hash',
  perfil        ENUM('admin','gerente','mecanico','atendente')
                             NOT NULL DEFAULT 'atendente',
  ativo         TINYINT(1)   NOT NULL DEFAULT 1,
  criado_em     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
                             ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_usuario_login (login)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Usuários do sistema com controle de acesso por perfil';

-- ------------------------------------------------------------
-- 2.2 CLIENTES
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS clientes (
  id            INT          NOT NULL AUTO_INCREMENT,
  tipo_pessoa   ENUM('F','J') NOT NULL DEFAULT 'F'
                             COMMENT 'F=Física, J=Jurídica',
  nome          VARCHAR(150) NOT NULL,
  cpf_cnpj      VARCHAR(18)  NULL,
  rg_ie         VARCHAR(20)  NULL,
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
  ativo         TINYINT(1)   NOT NULL DEFAULT 1,
  criado_em     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
                             ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_cli_nome     (nome(80)),
  KEY idx_cli_cpfcnpj  (cpf_cnpj),
  KEY idx_cli_cidade   (cidade, uf)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Clientes pessoas física e jurídica';

-- ------------------------------------------------------------
-- 2.3 VEÍCULOS
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS veiculos (
  id            INT          NOT NULL AUTO_INCREMENT,
  cliente_id    INT          NOT NULL,
  placa         VARCHAR(8)   NOT NULL,
  marca         VARCHAR(50)  NOT NULL,
  modelo        VARCHAR(80)  NOT NULL,
  ano_fab       SMALLINT     NULL,
  ano_mod       SMALLINT     NULL,
  cor           VARCHAR(30)  NULL,
  combustivel   ENUM('GASOLINA','ETANOL','FLEX','DIESEL',
                     'GNV','ELETRICO','HIBRIDO')
                             NULL DEFAULT 'FLEX',
  chassi        VARCHAR(17)  NULL,
  renavam       VARCHAR(11)  NULL,
  km_atual      INT          NOT NULL DEFAULT 0,
  observacao    TEXT         NULL,
  ativo         TINYINT(1)   NOT NULL DEFAULT 1,
  criado_em     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
                             ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_vei_placa      (placa),
  KEY idx_vei_cliente    (cliente_id),
  KEY idx_vei_marca_mod  (marca, modelo),
  CONSTRAINT fk_vei_cliente
    FOREIGN KEY (cliente_id) REFERENCES clientes(id)
    ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Veículos vinculados a clientes';

-- ------------------------------------------------------------
-- 2.4 FORNECEDORES
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS fornecedores (
  id            INT          NOT NULL AUTO_INCREMENT,
  tipo_pessoa   ENUM('F','J') NOT NULL DEFAULT 'J',
  razao_social  VARCHAR(150) NOT NULL,
  nome_fantasia VARCHAR(150) NULL,
  cpf_cnpj      VARCHAR(18)  NULL,
  ie            VARCHAR(20)  NULL,
  email         VARCHAR(150) NULL,
  telefone      VARCHAR(20)  NULL,
  celular       VARCHAR(20)  NULL,
  cep           VARCHAR(9)   NULL,
  logradouro    VARCHAR(150) NULL,
  numero        VARCHAR(10)  NULL,
  bairro        VARCHAR(80)  NULL,
  cidade        VARCHAR(80)  NULL,
  uf            CHAR(2)      NULL,
  contato       VARCHAR(80)  NULL,
  observacao    TEXT         NULL,
  ativo         TINYINT(1)   NOT NULL DEFAULT 1,
  criado_em     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP
                             ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_forn_razao  (razao_social(80)),
  KEY idx_forn_cnpj   (cpf_cnpj)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Fornecedores de peças e materiais';

-- ------------------------------------------------------------
-- 2.5 CATEGORIAS DE PEÇAS
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS categorias_pecas (
  id        INT         NOT NULL AUTO_INCREMENT,
  descricao VARCHAR(80) NOT NULL,
  ativo     TINYINT(1)  NOT NULL DEFAULT 1,
  PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Categorias para organização do estoque de peças';

-- ------------------------------------------------------------
-- 2.6 PEÇAS / ESTOQUE
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS pecas (
  id             INT            NOT NULL AUTO_INCREMENT,
  categoria_id   INT            NULL,
  codigo         VARCHAR(30)    NOT NULL,
  descricao      VARCHAR(150)   NOT NULL,
  unidade        VARCHAR(10)    NOT NULL DEFAULT 'UN',
  estoque_atual  DECIMAL(10,3)  NOT NULL DEFAULT 0,
  estoque_minimo DECIMAL(10,3)  NOT NULL DEFAULT 0,
  preco_custo    DECIMAL(12,2)  NOT NULL DEFAULT 0,
  preco_venda    DECIMAL(12,2)  NOT NULL DEFAULT 0,
  localizacao    VARCHAR(30)    NULL     COMMENT 'Ex: A3-P2',
  observacao     TEXT           NULL,
  ativo          TINYINT(1)     NOT NULL DEFAULT 1,
  criado_em      DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em  DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP
                                ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_peca_codigo (codigo),
  KEY idx_peca_desc       (descricao(100)),
  KEY idx_peca_categoria  (categoria_id),
  KEY idx_peca_estoque    (estoque_atual, estoque_minimo),
  CONSTRAINT fk_peca_categoria
    FOREIGN KEY (categoria_id) REFERENCES categorias_pecas(id)
    ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Peças e materiais do estoque com controle de quantidade';

-- ------------------------------------------------------------
-- 2.7 SERVIÇOS (tabela de preços de mão de obra)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS servicos (
  id             INT           NOT NULL AUTO_INCREMENT,
  codigo         VARCHAR(20)   NOT NULL,
  descricao      VARCHAR(150)  NOT NULL,
  tempo_estimado DECIMAL(5,2)  NOT NULL DEFAULT 1.00
                               COMMENT 'Tempo em horas',
  preco_base     DECIMAL(12,2) NOT NULL DEFAULT 0,
  observacao     TEXT          NULL,
  ativo          TINYINT(1)    NOT NULL DEFAULT 1,
  criado_em      DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em  DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP
                               ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_serv_codigo (codigo),
  KEY idx_serv_desc (descricao(80))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Tabela de serviços e preços de mão de obra';

-- ------------------------------------------------------------
-- 2.8 ORDENS DE SERVIÇO
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS ordens_servico (
  id                 INT            NOT NULL AUTO_INCREMENT,
  numero             VARCHAR(20)    NOT NULL,
  cliente_id         INT            NOT NULL,
  veiculo_id         INT            NOT NULL,
  mecanico_id        INT            NULL,
  atendente_id       INT            NULL,
  status             ENUM('ORCAMENTO','AGUARDANDO','EM_ANDAMENTO',
                          'AGUARDANDO_PECA','CONCLUIDO','ENTREGUE',
                          'CANCELADO')
                                    NOT NULL DEFAULT 'ORCAMENTO',
  km_entrada         INT            NOT NULL DEFAULT 0,
  km_saida           INT            NOT NULL DEFAULT 0,
  data_entrada       DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
  data_previsao      DATETIME       NULL,
  data_conclusao     DATETIME       NULL,
  data_entrega       DATETIME       NULL,
  problema_relatado  TEXT           NULL,
  diagnostico        TEXT           NULL,
  observacao_interna TEXT           NULL
                                    COMMENT 'Não aparece na OS impressa',
  observacao_cliente TEXT           NULL,
  desconto_peca      DECIMAL(5,2)   NOT NULL DEFAULT 0
                                    COMMENT 'Percentual de desconto em peças',
  desconto_servico   DECIMAL(5,2)   NOT NULL DEFAULT 0
                                    COMMENT 'Percentual de desconto em serviços',
  total_pecas        DECIMAL(12,2)  NOT NULL DEFAULT 0,
  total_servicos     DECIMAL(12,2)  NOT NULL DEFAULT 0,
  total_desconto     DECIMAL(12,2)  NOT NULL DEFAULT 0,
  total_geral        DECIMAL(12,2)  NOT NULL DEFAULT 0,
  forma_pagamento    VARCHAR(50)    NULL,
  criado_em          DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em      DATETIME       NOT NULL DEFAULT CURRENT_TIMESTAMP
                                    ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_os_numero    (numero),
  KEY idx_os_cliente         (cliente_id),
  KEY idx_os_veiculo         (veiculo_id),
  KEY idx_os_mecanico        (mecanico_id),
  KEY idx_os_status          (status),
  KEY idx_os_data_status     (data_entrada, status),
  KEY idx_os_entrega         (data_entrega, status),
  CONSTRAINT fk_os_cliente
    FOREIGN KEY (cliente_id)   REFERENCES clientes(id)   ON UPDATE CASCADE,
  CONSTRAINT fk_os_veiculo
    FOREIGN KEY (veiculo_id)   REFERENCES veiculos(id)   ON UPDATE CASCADE,
  CONSTRAINT fk_os_mecanico
    FOREIGN KEY (mecanico_id)  REFERENCES usuarios(id)   ON UPDATE CASCADE,
  CONSTRAINT fk_os_atendente
    FOREIGN KEY (atendente_id) REFERENCES usuarios(id)   ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Ordens de Serviço — núcleo do sistema';

-- ------------------------------------------------------------
-- 2.9 ITENS DE PEÇAS DA OS
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS os_pecas (
  id         INT           NOT NULL AUTO_INCREMENT,
  os_id      INT           NOT NULL,
  peca_id    INT           NOT NULL,
  quantidade DECIMAL(10,3) NOT NULL DEFAULT 1,
  preco_unit DECIMAL(12,2) NOT NULL DEFAULT 0,
  desconto   DECIMAL(5,2)  NOT NULL DEFAULT 0,
  total      DECIMAL(12,2) NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  KEY idx_ospeca_os   (os_id),
  KEY idx_ospeca_peca (peca_id),
  CONSTRAINT fk_ospeca_os
    FOREIGN KEY (os_id)   REFERENCES ordens_servico(id) ON DELETE CASCADE,
  CONSTRAINT fk_ospeca_peca
    FOREIGN KEY (peca_id) REFERENCES pecas(id)          ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Peças utilizadas em cada Ordem de Serviço';

-- ------------------------------------------------------------
-- 2.10 ITENS DE SERVIÇOS DA OS
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS os_servicos (
  id          INT           NOT NULL AUTO_INCREMENT,
  os_id       INT           NOT NULL,
  servico_id  INT           NOT NULL,
  descricao   VARCHAR(200)  NULL     COMMENT 'Descrição personalizada (sobrescreve a padrão)',
  tempo_real  DECIMAL(5,2)  NOT NULL DEFAULT 1.00,
  preco_unit  DECIMAL(12,2) NOT NULL DEFAULT 0,
  desconto    DECIMAL(5,2)  NOT NULL DEFAULT 0,
  total       DECIMAL(12,2) NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  KEY idx_osserv_os      (os_id),
  KEY idx_osserv_servico (servico_id),
  CONSTRAINT fk_osserv_os
    FOREIGN KEY (os_id)      REFERENCES ordens_servico(id) ON DELETE CASCADE,
  CONSTRAINT fk_osserv_servico
    FOREIGN KEY (servico_id) REFERENCES servicos(id)       ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Serviços executados em cada Ordem de Serviço';

-- ------------------------------------------------------------
-- 2.11 MOVIMENTAÇÕES DE ESTOQUE
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS movimentos_estoque (
  id            INT           NOT NULL AUTO_INCREMENT,
  peca_id       INT           NOT NULL,
  tipo          ENUM('ENTRADA','SAIDA','AJUSTE')
                              NOT NULL,
  quantidade    DECIMAL(10,3) NOT NULL,
  preco_unit    DECIMAL(12,2) NOT NULL DEFAULT 0,
  os_id         INT           NULL,
  fornecedor_id INT           NULL,
  documento     VARCHAR(50)   NULL     COMMENT 'Número NF / documento',
  observacao    TEXT          NULL,
  usuario_id    INT           NULL,
  criado_em     DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_mov_peca_data  (peca_id, criado_em),
  KEY idx_mov_os         (os_id),
  KEY idx_mov_tipo_data  (tipo, criado_em),
  CONSTRAINT fk_mov_peca
    FOREIGN KEY (peca_id)       REFERENCES pecas(id)           ON UPDATE CASCADE,
  CONSTRAINT fk_mov_os
    FOREIGN KEY (os_id)         REFERENCES ordens_servico(id)  ON UPDATE CASCADE,
  CONSTRAINT fk_mov_fornecedor
    FOREIGN KEY (fornecedor_id) REFERENCES fornecedores(id)    ON UPDATE CASCADE,
  CONSTRAINT fk_mov_usuario
    FOREIGN KEY (usuario_id)    REFERENCES usuarios(id)        ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Histórico de todas as movimentações de estoque';

-- ------------------------------------------------------------
-- 2.12 AGENDAMENTOS
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS agendamentos (
  id           INT          NOT NULL AUTO_INCREMENT,
  cliente_id   INT          NOT NULL,
  veiculo_id   INT          NOT NULL,
  mecanico_id  INT          NULL,
  data_hora    DATETIME     NOT NULL,
  duracao_min  INT          NOT NULL DEFAULT 60,
  status       ENUM('AGENDADO','CONFIRMADO','REALIZADO','CANCELADO')
                            NOT NULL DEFAULT 'AGENDADO',
  servico_desc TEXT         NULL,
  observacao   TEXT         NULL,
  os_id        INT          NULL     COMMENT 'OS gerada a partir deste agendamento',
  criado_em    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_agend_data     (data_hora, status),
  KEY idx_agend_cliente  (cliente_id),
  KEY idx_agend_mecanico (mecanico_id),
  CONSTRAINT fk_agend_cliente
    FOREIGN KEY (cliente_id)  REFERENCES clientes(id)        ON UPDATE CASCADE,
  CONSTRAINT fk_agend_veiculo
    FOREIGN KEY (veiculo_id)  REFERENCES veiculos(id)        ON UPDATE CASCADE,
  CONSTRAINT fk_agend_mecanico
    FOREIGN KEY (mecanico_id) REFERENCES usuarios(id)        ON UPDATE CASCADE,
  CONSTRAINT fk_agend_os
    FOREIGN KEY (os_id)       REFERENCES ordens_servico(id)  ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Agendamentos de serviços — podem gerar OS automaticamente';

-- ------------------------------------------------------------
-- 2.13 FINANCEIRO (contas a receber e a pagar)
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS financeiro (
  id              INT           NOT NULL AUTO_INCREMENT,
  os_id           INT           NULL,
  tipo            ENUM('RECEBER','PAGAR')
                                NOT NULL DEFAULT 'RECEBER',
  descricao       VARCHAR(200)  NOT NULL,
  valor           DECIMAL(12,2) NOT NULL,
  valor_pago      DECIMAL(12,2) NOT NULL DEFAULT 0,
  data_vencimento DATE          NOT NULL,
  data_pagamento  DATE          NULL,
  forma_pagamento VARCHAR(50)   NULL,
  status          ENUM('ABERTO','PAGO_PARCIAL','PAGO','CANCELADO')
                                NOT NULL DEFAULT 'ABERTO',
  observacao      TEXT          NULL,
  criado_em       DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_fin_venc_status (data_vencimento, status, tipo),
  KEY idx_fin_os          (os_id),
  KEY idx_fin_status      (status),
  CONSTRAINT fk_fin_os
    FOREIGN KEY (os_id) REFERENCES ordens_servico(id) ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Lançamentos financeiros — contas a receber e a pagar';

-- ------------------------------------------------------------
-- 2.14 CONFIGURAÇÕES DO SISTEMA
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS configuracoes (
  chave     VARCHAR(50)  NOT NULL,
  valor     TEXT         NULL,
  descricao VARCHAR(200) NULL,
  PRIMARY KEY (chave)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Parâmetros e configurações do sistema';

-- ============================================================
-- SEÇÃO 3: TABELAS AUXILIARES
-- ============================================================

-- ------------------------------------------------------------
-- 3.1 LOG DE AUDITORIA
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS audit_log (
  id           INT          NOT NULL AUTO_INCREMENT,
  usuario_id   INT          NULL,
  usuario_nome VARCHAR(100) NULL,
  tabela       VARCHAR(50)  NOT NULL,
  acao         VARCHAR(20)  NOT NULL
               COMMENT 'INSERT, UPDATE, DELETE, LOGIN, BACKUP...',
  registro_id  INT          NULL,
  descricao    TEXT         NULL,
  ip           VARCHAR(45)  NULL,
  criado_em    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_al_usuario (usuario_id),
  KEY idx_al_data    (criado_em),
  KEY idx_al_tabela  (tabela, acao)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Log de auditoria de todas as ações críticas do sistema';

-- ------------------------------------------------------------
-- 3.2 LOG DE STATUS DA OS
-- ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS os_status_log (
  id          INT         NOT NULL AUTO_INCREMENT,
  os_id       INT         NOT NULL,
  status_de   VARCHAR(20) NULL,
  status_para VARCHAR(20) NOT NULL,
  alterado_em DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_sl_os   (os_id),
  KEY idx_sl_data (alterado_em),
  CONSTRAINT fk_statuslog_os
    FOREIGN KEY (os_id) REFERENCES ordens_servico(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Histórico de todas as mudanças de status das OS';

-- ============================================================
-- SEÇÃO 4: VIEWS
-- ============================================================

-- ------------------------------------------------------------
-- 4.1 OS resumida com dados relacionados
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_os_resumo AS
SELECT
  o.id,
  o.numero,
  o.status,
  o.data_entrada,
  o.data_previsao,
  o.data_conclusao,
  o.data_entrega,
  c.id            AS cliente_id,
  c.nome          AS cliente_nome,
  c.cpf_cnpj      AS cliente_cpf_cnpj,
  c.celular       AS cliente_celular,
  v.id            AS veiculo_id,
  v.placa,
  v.marca,
  v.modelo,
  v.ano_fab,
  CONCAT(v.marca, ' ', v.modelo, ' (', v.placa, ')') AS veiculo_desc,
  u.id            AS mecanico_id,
  u.nome          AS mecanico_nome,
  o.km_entrada,
  o.km_saida,
  o.total_pecas,
  o.total_servicos,
  o.total_desconto,
  o.total_geral,
  o.forma_pagamento,
  TIMESTAMPDIFF(HOUR, o.data_entrada, IFNULL(o.data_conclusao, NOW()))
                  AS horas_atendimento
FROM ordens_servico o
JOIN  clientes c  ON c.id = o.cliente_id
JOIN  veiculos v  ON v.id = o.veiculo_id
LEFT JOIN usuarios u ON u.id = o.mecanico_id;

-- ------------------------------------------------------------
-- 4.2 Estoque crítico
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_estoque_critico AS
SELECT
  p.id,
  p.codigo,
  p.descricao,
  p.unidade,
  p.estoque_atual,
  p.estoque_minimo,
  (p.estoque_minimo - p.estoque_atual) AS quantidade_repor,
  p.preco_custo,
  (p.estoque_minimo - p.estoque_atual) * p.preco_custo AS custo_reposicao,
  cp.descricao AS categoria
FROM  pecas p
LEFT JOIN categorias_pecas cp ON cp.id = p.categoria_id
WHERE p.estoque_atual <= p.estoque_minimo
  AND p.ativo = 1
ORDER BY quantidade_repor DESC;

-- ------------------------------------------------------------
-- 4.3 Financeiro em aberto
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_financeiro_aberto AS
SELECT
  f.id,
  f.tipo,
  f.descricao,
  f.valor,
  f.valor_pago,
  (f.valor - f.valor_pago) AS saldo,
  f.data_vencimento,
  DATEDIFF(CURDATE(), f.data_vencimento) AS dias_atraso,
  f.forma_pagamento,
  f.status,
  o.numero  AS os_numero,
  c.nome    AS cliente_nome,
  c.celular AS cliente_celular
FROM financeiro f
LEFT JOIN ordens_servico o ON o.id = f.os_id
LEFT JOIN clientes       c ON c.id = o.cliente_id
WHERE f.status IN ('ABERTO', 'PAGO_PARCIAL')
ORDER BY f.data_vencimento;

-- ------------------------------------------------------------
-- 4.4 Agenda da semana
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_agenda_semana AS
SELECT
  a.id,
  a.data_hora,
  DAYOFWEEK(a.data_hora) AS dia_semana,
  TIME(a.data_hora)      AS hora,
  a.duracao_min,
  a.status,
  a.servico_desc,
  c.id     AS cliente_id,
  c.nome   AS cliente,
  c.celular,
  CONCAT(v.marca, ' ', v.modelo, ' (', v.placa, ')') AS veiculo,
  u.nome   AS mecanico,
  a.os_id
FROM agendamentos a
JOIN  clientes c  ON c.id = a.cliente_id
JOIN  veiculos v  ON v.id = a.veiculo_id
LEFT JOIN usuarios u ON u.id = a.mecanico_id
WHERE a.data_hora BETWEEN NOW()
  AND DATE_ADD(NOW(), INTERVAL 7 DAY)
  AND a.status NOT IN ('CANCELADO','REALIZADO')
ORDER BY a.data_hora;

-- ------------------------------------------------------------
-- 4.5 Faturamento diário do mês corrente
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_faturamento_diario_mes AS
SELECT
  DATE(data_entrega)     AS data,
  COUNT(*)               AS qtd_os,
  SUM(total_pecas)       AS fat_pecas,
  SUM(total_servicos)    AS fat_servicos,
  SUM(total_desconto)    AS descontos,
  SUM(total_geral)       AS fat_total,
  AVG(total_geral)       AS ticket_medio
FROM ordens_servico
WHERE status = 'ENTREGUE'
  AND MONTH(data_entrega) = MONTH(NOW())
  AND YEAR(data_entrega)  = YEAR(NOW())
GROUP BY DATE(data_entrega)
ORDER BY data;

-- ------------------------------------------------------------
-- 4.6 OS dentro do prazo de garantia (90 dias)
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_os_em_garantia AS
SELECT
  o.numero,
  o.data_entrega,
  DATE_ADD(DATE(o.data_entrega), INTERVAL 90 DAY) AS garantia_ate,
  DATEDIFF(DATE_ADD(DATE(o.data_entrega), INTERVAL 90 DAY), CURDATE())
                                                   AS dias_restantes,
  c.nome   AS cliente,
  c.celular,
  v.placa,
  CONCAT(v.marca, ' ', v.modelo) AS veiculo,
  o.total_geral
FROM ordens_servico o
JOIN clientes c ON c.id = o.cliente_id
JOIN veiculos v ON v.id = o.veiculo_id
WHERE o.status = 'ENTREGUE'
  AND DATE_ADD(DATE(o.data_entrega), INTERVAL 90 DAY) >= CURDATE()
ORDER BY garantia_ate;

-- ------------------------------------------------------------
-- 4.7 Sugestão de reposição de peças (consumo médio 90 dias)
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW vw_pecas_reposicao AS
SELECT
  p.codigo,
  p.descricao,
  p.unidade,
  p.estoque_atual,
  p.estoque_minimo,
  IFNULL(c90.qtd_total, 0)            AS consumo_90_dias,
  IFNULL(ROUND(c90.qtd_total/3, 2), 0) AS media_mensal,
  GREATEST(p.estoque_minimo - p.estoque_atual, 0) AS repor_imediato,
  cp.descricao AS categoria,
  p.preco_custo,
  GREATEST(p.estoque_minimo - p.estoque_atual, 0)
    * p.preco_custo AS custo_reposicao
FROM pecas p
LEFT JOIN categorias_pecas cp ON cp.id = p.categoria_id
LEFT JOIN (
  SELECT peca_id, SUM(quantidade) AS qtd_total
  FROM movimentos_estoque
  WHERE tipo = 'SAIDA'
    AND criado_em >= DATE_SUB(NOW(), INTERVAL 90 DAY)
  GROUP BY peca_id
) c90 ON c90.peca_id = p.id
WHERE p.ativo = 1
  AND p.estoque_atual <= p.estoque_minimo
ORDER BY repor_imediato DESC;

-- ============================================================
-- SEÇÃO 5: STORED PROCEDURES
-- ============================================================

DELIMITER $$

-- ------------------------------------------------------------
-- 5.1 Gerar número sequencial da OS
-- ------------------------------------------------------------
CREATE PROCEDURE IF NOT EXISTS sp_gerar_numero_os(OUT p_numero VARCHAR(20))
BEGIN
  DECLARE v_prefixo    VARCHAR(10);
  DECLARE v_sequencial INT;

  -- Bloquear linha para evitar concorrência
  SELECT valor INTO v_prefixo
  FROM configuracoes
  WHERE chave = 'os_prefixo'
  FOR UPDATE;

  UPDATE configuracoes
  SET valor = CAST(CAST(valor AS UNSIGNED) + 1 AS CHAR)
  WHERE chave = 'os_proximo_numero';

  SELECT CAST(valor AS UNSIGNED) - 1 INTO v_sequencial
  FROM configuracoes
  WHERE chave = 'os_proximo_numero';

  SET p_numero = CONCAT(v_prefixo, LPAD(v_sequencial, 6, '0'));
END$$

-- ------------------------------------------------------------
-- 5.2 Dashboard — todos os KPIs em uma chamada
-- ------------------------------------------------------------
CREATE PROCEDURE IF NOT EXISTS sp_dashboard_resumo()
BEGIN
  -- OS em aberto hoje
  SELECT COUNT(*) AS os_abertas_hoje
  FROM ordens_servico
  WHERE DATE(data_entrada) = CURDATE()
    AND status NOT IN ('CANCELADO','ENTREGUE');

  -- Faturamento do mês atual
  SELECT IFNULL(SUM(total_geral), 0) AS faturamento_mes
  FROM ordens_servico
  WHERE status = 'ENTREGUE'
    AND MONTH(data_entrega) = MONTH(NOW())
    AND YEAR(data_entrega)  = YEAR(NOW());

  -- Peças com estoque crítico
  SELECT COUNT(*) AS pecas_criticas
  FROM pecas
  WHERE estoque_atual <= estoque_minimo AND ativo = 1;

  -- Total a receber
  SELECT IFNULL(SUM(valor - valor_pago), 0) AS total_receber
  FROM financeiro
  WHERE tipo = 'RECEBER'
    AND status IN ('ABERTO','PAGO_PARCIAL');

  -- Contagem de OS por status
  SELECT status, COUNT(*) AS qtd
  FROM ordens_servico
  WHERE status NOT IN ('ENTREGUE','CANCELADO')
  GROUP BY status;

  -- Agendamentos de hoje (não cancelados)
  SELECT
    a.id,
    TIME(a.data_hora) AS hora,
    c.nome            AS cliente,
    c.celular,
    CONCAT(v.marca,' ',v.modelo,' (',v.placa,')') AS veiculo,
    a.servico_desc,
    a.status
  FROM agendamentos a
  JOIN clientes c ON c.id = a.cliente_id
  JOIN veiculos v ON v.id = a.veiculo_id
  WHERE DATE(a.data_hora) = CURDATE()
    AND a.status NOT IN ('CANCELADO','REALIZADO')
  ORDER BY a.data_hora;
END$$

-- ------------------------------------------------------------
-- 5.3 Fechar/entregar OS em uma transação atômica
-- ------------------------------------------------------------
CREATE PROCEDURE IF NOT EXISTS sp_fechar_os(
  IN p_os_id          INT,
  IN p_km_saida       INT,
  IN p_forma_pagamento VARCHAR(50)
)
BEGIN
  DECLARE v_total      DECIMAL(12,2);
  DECLARE v_veiculo_id INT;
  DECLARE v_numero     VARCHAR(20);
  DECLARE v_status     VARCHAR(20);
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;

  SELECT total_geral, veiculo_id, numero, status
  INTO   v_total, v_veiculo_id, v_numero, v_status
  FROM   ordens_servico
  WHERE  id = p_os_id
  FOR UPDATE;

  IF v_status != 'CONCLUIDO' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'OS deve estar com status CONCLUIDO para entrega.';
  END IF;

  IF p_km_saida > 0 AND p_km_saida < (
    SELECT km_entrada FROM ordens_servico WHERE id = p_os_id
  ) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'KM de saida nao pode ser menor que KM de entrada.';
  END IF;

  -- Atualizar OS
  UPDATE ordens_servico
  SET status          = 'ENTREGUE',
      km_saida        = p_km_saida,
      forma_pagamento = p_forma_pagamento,
      data_entrega    = NOW()
  WHERE id = p_os_id;

  -- Atualizar KM do veículo
  UPDATE veiculos
  SET km_atual = p_km_saida
  WHERE id = v_veiculo_id;

  -- Criar lançamento financeiro (já marcado como pago)
  INSERT INTO financeiro
    (os_id, tipo, descricao, valor, valor_pago,
     data_vencimento, data_pagamento, forma_pagamento, status)
  VALUES
    (p_os_id, 'RECEBER', CONCAT('OS ', v_numero),
     v_total, v_total,
     CURDATE(), CURDATE(), p_forma_pagamento, 'PAGO');

  COMMIT;
END$$

-- ------------------------------------------------------------
-- 5.4 Relatório completo de OS com filtros
-- ------------------------------------------------------------
CREATE PROCEDURE IF NOT EXISTS sp_relatorio_os(
  IN p_inicio  DATETIME,
  IN p_fim     DATETIME,
  IN p_status  VARCHAR(20),
  IN p_mec_id  INT
)
BEGIN
  SELECT
    o.numero,
    o.status,
    DATE_FORMAT(o.data_entrada,   '%d/%m/%Y %H:%i') AS entrada,
    DATE_FORMAT(o.data_previsao,  '%d/%m/%Y')        AS previsao,
    DATE_FORMAT(o.data_conclusao, '%d/%m/%Y %H:%i') AS conclusao,
    DATE_FORMAT(o.data_entrega,   '%d/%m/%Y %H:%i') AS entrega,
    c.nome          AS cliente,
    c.cpf_cnpj,
    c.celular,
    v.placa,
    CONCAT(v.marca,' ',v.modelo,' ',v.ano_fab,'/',v.ano_mod) AS veiculo,
    u.nome          AS mecanico,
    o.km_entrada,
    o.km_saida,
    o.total_pecas,
    o.total_servicos,
    o.total_desconto,
    o.total_geral,
    o.forma_pagamento,
    TIMESTAMPDIFF(HOUR, o.data_entrada,
      IFNULL(o.data_conclusao, NOW()))                AS horas_atend
  FROM  ordens_servico o
  JOIN  clientes c  ON c.id = o.cliente_id
  JOIN  veiculos v  ON v.id = o.veiculo_id
  LEFT JOIN usuarios u ON u.id = o.mecanico_id
  WHERE o.data_entrada BETWEEN p_inicio AND p_fim
    AND (p_status  = '' OR o.status      = p_status)
    AND (p_mec_id  = 0  OR o.mecanico_id = p_mec_id)
  ORDER BY o.data_entrada DESC;
END$$

-- ------------------------------------------------------------
-- 5.5 Alertas do sistema (estoque, OS atrasadas, inadimplência)
-- ------------------------------------------------------------
CREATE PROCEDURE IF NOT EXISTS sp_alertas_sistema()
BEGIN
  -- Peças com estoque crítico
  SELECT 'ESTOQUE_CRITICO' AS tipo,
    CONCAT(codigo, ' - ', descricao)                AS mensagem,
    CONCAT('Estoque: ', estoque_atual,
           ' | Mínimo: ', estoque_minimo)            AS detalhe,
    'warning' AS severidade
  FROM pecas
  WHERE estoque_atual <= estoque_minimo AND ativo = 1
  LIMIT 20;

  -- OS com previsão de entrega vencida
  SELECT 'OS_ATRASADA' AS tipo,
    CONCAT('OS ', o.numero, ' — ', c.nome) AS mensagem,
    CONCAT('Previsão: ',
           DATE_FORMAT(o.data_previsao,'%d/%m/%Y'))  AS detalhe,
    'danger' AS severidade
  FROM  ordens_servico o
  JOIN  clientes c ON c.id = o.cliente_id
  WHERE o.data_previsao < NOW()
    AND o.status NOT IN ('CONCLUIDO','ENTREGUE','CANCELADO')
  ORDER BY o.data_previsao
  LIMIT 10;

  -- Contas a receber vencidas
  SELECT 'INADIMPLENCIA' AS tipo,
    CONCAT('Vencido há ', DATEDIFF(NOW(), f.data_vencimento), ' dias') AS mensagem,
    CONCAT('R$ ', FORMAT(f.valor - f.valor_pago, 2))                   AS detalhe,
    'danger' AS severidade
  FROM  financeiro f
  WHERE f.tipo   = 'RECEBER'
    AND f.status IN ('ABERTO','PAGO_PARCIAL')
    AND f.data_vencimento < CURDATE()
  ORDER BY f.data_vencimento
  LIMIT 10;

  -- Agendamentos do dia não confirmados
  SELECT 'AGENDAMENTO_PENDENTE' AS tipo,
    CONCAT(c.nome, ' — ', TIME_FORMAT(a.data_hora, '%H:%i')) AS mensagem,
    IFNULL(a.servico_desc, 'Sem descrição')                   AS detalhe,
    'info' AS severidade
  FROM  agendamentos a
  JOIN  clientes c ON c.id = a.cliente_id
  WHERE DATE(a.data_hora) = CURDATE()
    AND a.status = 'AGENDADO'
  ORDER BY a.data_hora
  LIMIT 10;
END$$

-- ------------------------------------------------------------
-- 5.6 Manutenção — otimizar tabelas e exibir resumo
-- ------------------------------------------------------------
CREATE PROCEDURE IF NOT EXISTS sp_manutencao_banco()
BEGIN
  ANALYZE TABLE ordens_servico, os_pecas, os_servicos,
                movimentos_estoque, financeiro, agendamentos,
                clientes, veiculos, pecas;

  SELECT
    'Manutenção concluída'                                   AS resultado,
    NOW()                                                    AS executado_em,
    (SELECT COUNT(*) FROM ordens_servico)                    AS total_os,
    (SELECT COUNT(*) FROM clientes WHERE ativo = 1)          AS total_clientes,
    (SELECT COUNT(*) FROM veiculos WHERE ativo = 1)          AS total_veiculos,
    (SELECT COUNT(*) FROM pecas WHERE ativo = 1)             AS total_pecas,
    (SELECT COUNT(*) FROM pecas
     WHERE estoque_atual <= estoque_minimo AND ativo = 1)    AS pecas_criticas,
    (SELECT IFNULL(SUM(valor - valor_pago), 0)
     FROM financeiro
     WHERE tipo = 'RECEBER'
       AND status IN ('ABERTO','PAGO_PARCIAL'))               AS total_receber;
END$$

DELIMITER ;

-- ============================================================
-- SEÇÃO 6: FUNCTIONS
-- ============================================================

DELIMITER $$

-- ------------------------------------------------------------
-- 6.1 Calcular data de vencimento da garantia
-- ------------------------------------------------------------
CREATE FUNCTION IF NOT EXISTS fn_calcular_garantia(
  p_data_entrega  DATETIME,
  p_dias_garantia INT
)
RETURNS DATE
DETERMINISTIC
BEGIN
  RETURN DATE_ADD(DATE(p_data_entrega), INTERVAL p_dias_garantia DAY);
END$$

-- ------------------------------------------------------------
-- 6.2 Idade do veículo em anos
-- ------------------------------------------------------------
CREATE FUNCTION IF NOT EXISTS fn_idade_veiculo(p_ano_fab SMALLINT)
RETURNS INT
DETERMINISTIC
BEGIN
  RETURN YEAR(NOW()) - p_ano_fab;
END$$

-- ------------------------------------------------------------
-- 6.3 Descrição amigável do status da OS
-- ------------------------------------------------------------
CREATE FUNCTION IF NOT EXISTS fn_status_os_desc(p_status VARCHAR(20))
RETURNS VARCHAR(50)
DETERMINISTIC
BEGIN
  RETURN CASE p_status
    WHEN 'ORCAMENTO'      THEN 'Orçamento'
    WHEN 'AGUARDANDO'     THEN 'Aguardando Aprovação'
    WHEN 'EM_ANDAMENTO'   THEN 'Em Andamento'
    WHEN 'AGUARDANDO_PECA' THEN 'Aguardando Peça'
    WHEN 'CONCLUIDO'      THEN 'Concluído'
    WHEN 'ENTREGUE'       THEN 'Entregue'
    WHEN 'CANCELADO'      THEN 'Cancelado'
    ELSE p_status
  END;
END$$

DELIMITER ;

-- ============================================================
-- SEÇÃO 7: TRIGGERS
-- ============================================================

DELIMITER $$

-- ------------------------------------------------------------
-- 7.1 Validar estoque antes de salvar item de peça na OS
-- ------------------------------------------------------------
CREATE TRIGGER IF NOT EXISTS tgr_ospeca_before_insert
BEFORE INSERT ON os_pecas
FOR EACH ROW
BEGIN
  DECLARE v_estoque DECIMAL(10,3);
  SELECT estoque_atual INTO v_estoque
  FROM   pecas WHERE id = NEW.peca_id;
  IF v_estoque < NEW.quantidade THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Estoque insuficiente para a peça selecionada.';
  END IF;
END$$

-- ------------------------------------------------------------
-- 7.2 Baixar estoque ao inserir item de peça na OS
-- ------------------------------------------------------------
CREATE TRIGGER IF NOT EXISTS tgr_ospeca_after_insert
AFTER INSERT ON os_pecas
FOR EACH ROW
BEGIN
  UPDATE pecas
  SET estoque_atual = estoque_atual - NEW.quantidade
  WHERE id = NEW.peca_id;

  INSERT INTO movimentos_estoque
    (peca_id, tipo, quantidade, preco_unit, os_id)
  VALUES
    (NEW.peca_id, 'SAIDA', NEW.quantidade, NEW.preco_unit, NEW.os_id);
END$$

-- ------------------------------------------------------------
-- 7.3 Devolver estoque ao remover item de peça da OS
-- ------------------------------------------------------------
CREATE TRIGGER IF NOT EXISTS tgr_ospeca_after_delete
AFTER DELETE ON os_pecas
FOR EACH ROW
BEGIN
  UPDATE pecas
  SET estoque_atual = estoque_atual + OLD.quantidade
  WHERE id = OLD.peca_id;

  INSERT INTO movimentos_estoque
    (peca_id, tipo, quantidade, preco_unit, os_id, observacao)
  VALUES
    (OLD.peca_id, 'ENTRADA', OLD.quantidade, OLD.preco_unit,
     OLD.os_id, 'Devolução — item removido da OS');
END$$

-- ------------------------------------------------------------
-- 7.4 Validar KM de saída
-- ------------------------------------------------------------
CREATE TRIGGER IF NOT EXISTS tgr_os_before_update_km
BEFORE UPDATE ON ordens_servico
FOR EACH ROW
BEGIN
  IF NEW.km_saida > 0 AND NEW.km_saida < NEW.km_entrada THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'KM de saida nao pode ser menor que KM de entrada.';
  END IF;
END$$

-- ------------------------------------------------------------
-- 7.5 Registrar mudança de status da OS
-- ------------------------------------------------------------
CREATE TRIGGER IF NOT EXISTS tgr_os_status_log
AFTER UPDATE ON ordens_servico
FOR EACH ROW
BEGIN
  IF OLD.status != NEW.status THEN
    INSERT INTO os_status_log (os_id, status_de, status_para)
    VALUES (NEW.id, OLD.status, NEW.status);
  END IF;
END$$

DELIMITER ;

-- ============================================================
-- SEÇÃO 8: DADOS INICIAIS (SEED)
-- ============================================================

-- Usuário administrador padrão (senha: admin123)
INSERT INTO usuarios (nome, login, senha, perfil) VALUES
('Administrador', 'admin',
 SHA2('admin123', 256),
 'admin')
ON DUPLICATE KEY UPDATE nome = VALUES(nome);

-- Configurações do sistema
INSERT INTO configuracoes (chave, valor, descricao) VALUES
('empresa_nome',       'Oficina Mecânica',  'Nome da empresa'),
('empresa_cnpj',       '',                  'CNPJ da empresa'),
('empresa_telefone',   '',                  'Telefone principal'),
('empresa_endereco',   '',                  'Endereço completo'),
('empresa_email',      '',                  'E-mail da empresa'),
('empresa_site',       '',                  'Site da empresa'),
('os_prefixo',         'OS',                'Prefixo do número da OS'),
('os_proximo_numero',  '1',                 'Próximo número sequencial da OS'),
('os_garantia_dias',   '90',                'Dias de garantia padrão'),
('versao_sistema',     '1.0.0',             'Versão do sistema'),
('data_instalacao',    NOW(),               'Data de instalação')
ON DUPLICATE KEY UPDATE descricao = VALUES(descricao);

-- Categorias de peças
INSERT INTO categorias_pecas (descricao) VALUES
('Filtros'),
('Freios'),
('Suspensão'),
('Motor'),
('Elétrica'),
('Transmissão'),
('Arrefecimento'),
('Escapamento'),
('Pneus'),
('Lubrificantes'),
('Embreagem'),
('Direção'),
('Carroceria'),
('Outros')
ON DUPLICATE KEY UPDATE descricao = VALUES(descricao);

-- Tabela de serviços padrão
INSERT INTO servicos (codigo, descricao, tempo_estimado, preco_base) VALUES
('MO001', 'Troca de Óleo e Filtro',            0.50,  50.00),
('MO002', 'Revisão de Freios Dianteiros',       1.50, 120.00),
('MO003', 'Revisão de Freios Traseiros',        1.50, 120.00),
('MO004', 'Alinhamento e Balanceamento',        1.00,  80.00),
('MO005', 'Troca de Correia Dentada',           3.00, 250.00),
('MO006', 'Troca de Correia Auxiliar',          1.00,  90.00),
('MO007', 'Revisão Completa',                   4.00, 350.00),
('MO008', 'Troca de Pastilhas de Freio (par)',  1.00,  90.00),
('MO009', 'Troca de Disco de Freio (par)',      1.50, 140.00),
('MO010', 'Troca de Amortecedores (par)',       2.00, 180.00),
('MO011', 'Higienização do Ar Condicionado',   1.00, 120.00),
('MO012', 'Recarga do Ar Condicionado',        0.50,  60.00),
('MO013', 'Diagnóstico Eletrônico (Scanner)',  0.50,  60.00),
('MO014', 'Troca de Bateria',                  0.30,  30.00),
('MO015', 'Troca de Velas de Ignição',         0.75,  80.00),
('MO016', 'Troca de Fluido de Freio',          0.50,  50.00),
('MO017', 'Troca de Fluido de Câmbio',         0.75,  80.00),
('MO018', 'Troca de Fluido de Arrefecimento',  0.50,  60.00),
('MO019', 'Troca de Velas Aquecedoras (Diesel)',1.50, 150.00),
('MO020', 'Troca de Filtro de Cabine',         0.25,  30.00),
('MO021', 'Troca de Embreagem',                4.00, 380.00),
('MO022', 'Troca de Junta do Cabeçote',        8.00, 700.00),
('MO023', 'Regulagem de Motor',                2.00, 180.00),
('MO024', 'Troca de Silencioso/Escapamento',   1.50, 130.00),
('MO025', 'Serviço de Injeção Eletrônica',     1.00, 120.00)
ON DUPLICATE KEY UPDATE descricao = VALUES(descricao), preco_base = VALUES(preco_base);

-- ============================================================
-- SEÇÃO 9: DADOS DE EXEMPLO
-- (Descomente para popular o banco em ambiente de desenvolvimento)
-- ============================================================

/*
-- Clientes de exemplo
INSERT INTO clientes (tipo_pessoa, nome, cpf_cnpj, celular, email, cidade, uf) VALUES
('F', 'João da Silva',       '123.456.789-09', '(31) 99999-0001', 'joao@email.com',    'Belo Horizonte', 'MG'),
('F', 'Maria Oliveira',      '987.654.321-00', '(31) 99999-0002', 'maria@email.com',   'Contagem',       'MG'),
('F', 'Carlos Santos',       '111.222.333-44', '(31) 99999-0003', 'carlos@email.com',  'Betim',          'MG'),
('J', 'Transportes BH Ltda', '12.345.678/0001-95', '(31) 3333-0001', 'contato@tbh.com', 'Belo Horizonte', 'MG');

-- Veículos de exemplo
INSERT INTO veiculos (cliente_id, placa, marca, modelo, ano_fab, ano_mod, cor, combustivel, km_atual) VALUES
(1, 'ABC1D23', 'Chevrolet',    'Onix',     2021, 2022, 'Prata',  'FLEX',    48500),
(1, 'DEF5678', 'Ford',         'Ka',       2019, 2019, 'Branco', 'FLEX',    72000),
(2, 'GHI9J01', 'Volkswagen',   'Gol',      2018, 2018, 'Preto',  'FLEX',    98000),
(3, 'JKL2M34', 'Fiat',         'Argo',     2022, 2023, 'Vermelho','FLEX',   22000),
(4, 'MNO5678', 'Mercedes-Benz','Sprinter', 2022, 2022, 'Branco', 'DIESEL', 145000);

-- Peças de exemplo
INSERT INTO pecas (categoria_id, codigo, descricao, unidade, estoque_atual, estoque_minimo, preco_custo, preco_venda) VALUES
(1,  'FIL-001', 'Filtro de Óleo Bosch 3345',       'UN',   18, 5,  22.00,  45.00),
(1,  'FIL-002', 'Filtro de Ar Mann C25114',         'UN',   12, 3,  38.00,  75.00),
(1,  'FIL-003', 'Filtro de Combustível WIX 33117',  'UN',    4, 5,  32.00,  64.00),
(1,  'FIL-004', 'Filtro de Cabine Mahle LA45',      'UN',   15, 5,  25.00,  50.00),
(2,  'FRE-001', 'Pastilha Freio Diant. Bosch Onix', 'JG',   8, 2,  85.00, 165.00),
(2,  'FRE-002', 'Disco de Freio Diant. Hipper Gol', 'UN',   6, 2, 125.00, 240.00),
(2,  'FRE-003', 'Fluido de Freio DOT4 500ml',       'FR',  20, 8,  18.00,  38.00),
(4,  'MOT-001', 'Óleo Motor 5W30 Sintético 1L',     'LT',  80,20,  22.00,  42.00),
(4,  'MOT-002', 'Óleo Motor 15W40 Mineral 1L',      'LT',  60,15,  14.00,  28.00),
(4,  'MOT-003', 'Vela Ignição NGK BKR5E',           'UN',  32, 8,  18.00,  35.00),
(5,  'ELE-001', 'Bateria Moura 60Ah',               'UN',   4, 1, 380.00, 620.00),
(5,  'ELE-002', 'Bateria Heliar 45Ah',              'UN',   3, 1, 280.00, 460.00),
(7,  'ARR-001', 'Fluido Arrefecimento 1L',          'LT',  25, 8,  12.00,  24.00),
(7,  'ARR-002', 'Termostato Wahler 87ºC',           'UN',   8, 2,  45.00,  90.00),
(10, 'LUB-001', 'Graxa Lithium 500g',               'UN',  10, 3,  18.00,  35.00);

-- Usuários de exemplo
INSERT INTO usuarios (nome, login, senha, perfil) VALUES
('Pedro Mecânico',   'pedro',     SHA2('pedro123', 256),   'mecanico'),
('Ana Atendente',    'ana',       SHA2('ana123',   256),   'atendente'),
('Lucas Gerente',    'lucas',     SHA2('lucas123', 256),   'gerente')
ON DUPLICATE KEY UPDATE nome = VALUES(nome);
*/

-- ============================================================
-- SEÇÃO 10: VERIFICAÇÃO FINAL
-- ============================================================

SELECT
  'Script executado com sucesso!' AS status,
  NOW()                           AS executado_em,
  (SELECT COUNT(*) FROM information_schema.tables
   WHERE table_schema = 'oficina_mecanica'
     AND table_type   = 'BASE TABLE')  AS total_tabelas,
  (SELECT COUNT(*) FROM information_schema.views
   WHERE table_schema = 'oficina_mecanica')    AS total_views,
  (SELECT COUNT(*) FROM information_schema.routines
   WHERE routine_schema = 'oficina_mecanica'
     AND routine_type   = 'PROCEDURE')  AS total_procedures,
  (SELECT COUNT(*) FROM information_schema.routines
   WHERE routine_schema = 'oficina_mecanica'
     AND routine_type   = 'FUNCTION')   AS total_functions,
  (SELECT COUNT(*) FROM information_schema.triggers
   WHERE trigger_schema = 'oficina_mecanica')  AS total_triggers;

-- ============================================================
-- Restaurar configurações originais do MySQL
-- ============================================================
SET SQL_MODE         = @OLD_SQL_MODE;
SET FOREIGN_KEY_CHECKS = @OLD_FOREIGN_KEY_CHECKS;
SET UNIQUE_CHECKS    = @OLD_UNIQUE_CHECKS;

-- ============================================================
-- FIM DO SCRIPT
-- Sistema de Gerenciamento de Oficina Mecânica v1.0.0
-- Delphi 11 + MySQL 8.0 + Padrão MVC
-- ============================================================
