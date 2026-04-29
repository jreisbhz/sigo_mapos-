# Database

Indice rapido dos scripts SQL e utilitarios da pasta `Database`.

## Script base

- `oficina_COMPLETO.sql`
  Cria a estrutura principal completa do banco `oficina_mecanica`.
  Deve ser usado como ponto de partida em ambientes novos.

## Atualizacoes incrementais da copia atual

- `add_tabela_funcionarios.sql`
  Cria a tabela complementar de funcionarios.

- `add_tabela_almoxarifado.sql`
  Cria a tabela patrimonial de almoxarifado.

- `add_tabela_fipe_veiculos.sql`
  Cria a tabela de referencia FIPE para apoio ao cadastro de veiculos.

- `aplicar_atualizacoes_copia.sql`
  Consolida as atualizacoes incrementais mais relevantes em um roteiro unico.

## Seed e utilitarios de banco

- `seed_dados_ficticios_copia.sql`
  Popula dados ficticios para testes locais.

- `reset_admin_login.sql`
  Reaplica o usuario administrador padrao (`admin` / `admin123`).

## FIPE

- `import_fipe_veiculos_csv.sql`
  Importa uma carga maior da FIPE a partir de CSV, apos ajuste do caminho.

- `fipe_veiculos_template.csv`
  Modelo de cabecalho para importacao.

## Automacao PowerShell

- `aplicar_scripts_copia.ps1`
  Automatiza a execucao dos scripts principais usando configuracao local do sistema.

## Ordem recomendada em ambiente novo

1. `oficina_COMPLETO.sql` ou a base ja existente do projeto
2. `aplicar_atualizacoes_copia.sql`
3. `seed_dados_ficticios_copia.sql`
4. `import_fipe_veiculos_csv.sql` se houver carga FIPE maior

## Referencias

- `../README.md`
- `../docs/GUIA_IMPLANTACAO_SCRIPTS.md`
- `../docs/ROTEIRO_BANCO_COPIA.md`