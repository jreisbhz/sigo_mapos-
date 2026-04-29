<?php
declare(strict_types=1);

header('Content-Type: application/json; charset=utf-8');

function respond(int $statusCode, array $payload): void
{
    http_response_code($statusCode);
    echo json_encode($payload, JSON_UNESCAPED_UNICODE);
    exit;
}

function db(): mysqli
{
    $conn = @new mysqli('127.0.0.1', 'root', '', 'oficina_mecanica', 3306);
    if ($conn->connect_errno) {
        respond(500, [
            'ok' => false,
            'message' => 'Falha ao conectar no banco.',
            'error' => $conn->connect_error,
        ]);
    }

    $conn->set_charset('utf8mb4');
    return $conn;
}

function bodyJson(): array
{
    $raw = file_get_contents('php://input');
    if (!$raw) {
        return [];
    }

    $decoded = json_decode($raw, true);
    return is_array($decoded) ? $decoded : [];
}

function valueNumber(mixed $value): float
{
    if (is_numeric($value)) {
        return (float)$value;
    }

    $text = (string)$value;
    $text = str_replace('.', '', $text);
    $text = str_replace(',', '.', $text);
    $text = preg_replace('/[^0-9\-\.]/', '', $text) ?? '0';

    return is_numeric($text) ? (float)$text : 0.0;
}

function valueString(mixed $value): string
{
    return trim((string)($value ?? ''));
}

function money(float $value): float
{
    return round($value, 2);
}

function normalizePlate(string $plate): string
{
    $clean = strtoupper(preg_replace('/[^A-Za-z0-9]/', '', $plate) ?? '');
    return substr($clean, 0, 8);
}

function sqlDate(string $brDate): string
{
    $parts = explode('/', $brDate);
    if (count($parts) !== 3) {
        return date('Y-m-d H:i:s');
    }

    [$d, $m, $y] = $parts;
    if (!checkdate((int)$m, (int)$d, (int)$y)) {
        return date('Y-m-d H:i:s');
    }

    return sprintf('%04d-%02d-%02d 00:00:00', (int)$y, (int)$m, (int)$d);
}

function fetchOne(mysqli $db, string $sql, string $types = '', array $params = []): ?array
{
    $stmt = $db->prepare($sql);
    if (!$stmt) {
        throw new RuntimeException($db->error);
    }

    if ($types !== '' && $params) {
        $stmt->bind_param($types, ...$params);
    }

    $stmt->execute();
    $result = $stmt->get_result();
    $row = $result ? $result->fetch_assoc() : null;
    $stmt->close();

    return $row ?: null;
}

function executeStmt(mysqli $db, string $sql, string $types = '', array $params = []): void
{
    $stmt = $db->prepare($sql);
    if (!$stmt) {
        throw new RuntimeException($db->error);
    }

    if ($types !== '' && $params) {
        $stmt->bind_param($types, ...$params);
    }

    $stmt->execute();
    $stmt->close();
}

function ensureCategoriaOutros(mysqli $db): int
{
    $row = fetchOne($db, "SELECT id FROM categorias_pecas WHERE descricao = 'Outros' LIMIT 1");
    if ($row) {
        return (int)$row['id'];
    }

    executeStmt($db, "INSERT INTO categorias_pecas (descricao, ativo) VALUES ('Outros', 1)");
    return (int)$db->insert_id;
}

function ensureCliente(mysqli $db, string $nome): int
{
    $nome = $nome !== '' ? $nome : 'Cliente sem nome';

    $row = fetchOne($db, 'SELECT id FROM clientes WHERE nome = ? LIMIT 1', 's', [$nome]);
    if ($row) {
        return (int)$row['id'];
    }

    executeStmt($db, 'INSERT INTO clientes (tipo_pessoa, nome, ativo) VALUES (\'F\', ?, 1)', 's', [$nome]);
    return (int)$db->insert_id;
}

function ensureVeiculo(mysqli $db, int $clienteId, string $placa, string $modelo): int
{
    $placa = normalizePlate($placa);
    if ($placa === '') {
        $placa = 'SEM' . substr((string)time(), -5);
    }

    $modelo = $modelo !== '' ? $modelo : 'Modelo nao informado';

    $row = fetchOne($db, 'SELECT id FROM veiculos WHERE placa = ? AND cliente_id = ? LIMIT 1', 'si', [$placa, $clienteId]);
    if ($row) {
        return (int)$row['id'];
    }

    executeStmt(
        $db,
        'INSERT INTO veiculos (cliente_id, placa, marca, modelo, combustivel, km_atual, ativo) VALUES (?, ?, ?, ?, \'FLEX\', 0, 1)',
        'isss',
        [$clienteId, $placa, 'NAO INFORMADA', $modelo]
    );

    return (int)$db->insert_id;
}

function ensureServico(mysqli $db, string $descricao, float $valor): int
{
    $descricao = $descricao !== '' ? $descricao : 'Servico sem descricao';

    $row = fetchOne($db, 'SELECT id FROM servicos WHERE descricao = ? LIMIT 1', 's', [$descricao]);
    if ($row) {
        return (int)$row['id'];
    }

    $codigo = 'AUTO' . strtoupper(substr(bin2hex(random_bytes(4)), 0, 8));
    executeStmt(
        $db,
        'INSERT INTO servicos (codigo, descricao, tempo_estimado, preco_base, ativo) VALUES (?, ?, 1.00, ?, 1)',
        'ssd',
        [$codigo, $descricao, money($valor)]
    );

    return (int)$db->insert_id;
}

function ensurePeca(mysqli $db, string $descricao, float $valor): int
{
    $descricao = $descricao !== '' ? $descricao : 'Peca sem descricao';

    $row = fetchOne($db, 'SELECT id FROM pecas WHERE descricao = ? LIMIT 1', 's', [$descricao]);
    if ($row) {
        return (int)$row['id'];
    }

    $categoriaId = ensureCategoriaOutros($db);
    $codigo = 'AUTP' . strtoupper(substr(bin2hex(random_bytes(4)), 0, 8));

    executeStmt(
        $db,
        'INSERT INTO pecas (categoria_id, codigo, descricao, unidade, estoque_atual, estoque_minimo, preco_custo, preco_venda, ativo) VALUES (?, ?, ?, \'UN\', 9999, 0, ?, ?, 1)',
        'issdd',
        [$categoriaId, $codigo, $descricao, money($valor), money($valor)]
    );

    return (int)$db->insert_id;
}

function resolveMecanicoId(mysqli $db, string $nome): ?int
{
    if ($nome === '') {
        return null;
    }

    $like = '%' . $nome . '%';
    $row = fetchOne(
        $db,
        "SELECT id FROM usuarios WHERE perfil IN ('mecanico','admin','gerente') AND nome LIKE ? LIMIT 1",
        's',
        [$like]
    );

    return $row ? (int)$row['id'] : null;
}

function computeTotals(array $servicos, array $pecas): array
{
    $sumLines = static function (array $items): array {
        $total = 0.0;
        $discount = 0.0;

        foreach ($items as $item) {
            $qtd = max(0.0, valueNumber($item['quantidade'] ?? 0));
            $unit = max(0.0, valueNumber($item['valorUnitario'] ?? 0));
            $pct = max(0.0, valueNumber($item['descontoPct'] ?? 0));
            $gross = $qtd * $unit;
            $disc = $gross * ($pct / 100);
            $total += max(0.0, $gross - $disc);
            $discount += $disc;
        }

        return ['total' => money($total), 'discount' => money($discount)];
    };

    $s = $sumLines($servicos);
    $p = $sumLines($pecas);

    return [
        'total_servicos' => $s['total'],
        'total_pecas' => $p['total'],
        'total_desconto' => money($s['discount'] + $p['discount']),
        'total_geral' => money($s['total'] + $p['total']),
    ];
}

function saveBudget(mysqli $db, array $payload, bool $convertToOs = false): array
{
    $form = is_array($payload['form'] ?? null) ? $payload['form'] : [];
    $servicos = is_array($payload['servicos'] ?? null) ? $payload['servicos'] : [];
    $pecas = is_array($payload['pecas'] ?? null) ? $payload['pecas'] : [];

    $numero = valueString($form['numero'] ?? '');
    if ($numero === '') {
        $numero = 'ORC-' . date('YmdHis');
    }

    $clienteNome = valueString($form['cliente'] ?? '');
    $placa = valueString($form['placa'] ?? '');
    $modelo = valueString($form['modelo'] ?? '');
    $kmEntrada = (int)max(0, valueNumber($form['km'] ?? 0));
    $mecanicoNome = valueString($form['mecanico'] ?? '');
    $observacao = valueString($form['observacao'] ?? '');
    $status = $convertToOs ? 'EM_ANDAMENTO' : (valueString($form['status'] ?? 'ORCAMENTO') ?: 'ORCAMENTO');
    $dataEntrada = sqlDate(valueString($form['data'] ?? ''));

    $totals = computeTotals($servicos, $pecas);

    $db->begin_transaction();
    try {
        $clienteId = ensureCliente($db, $clienteNome);
        $veiculoId = ensureVeiculo($db, $clienteId, $placa, $modelo);
        $mecanicoId = resolveMecanicoId($db, $mecanicoNome);

        $existing = fetchOne($db, 'SELECT id FROM ordens_servico WHERE numero = ? LIMIT 1', 's', [$numero]);
        if ($existing) {
            $osId = (int)$existing['id'];
            executeStmt(
                $db,
                'UPDATE ordens_servico SET cliente_id=?, veiculo_id=?, mecanico_id=?, status=?, km_entrada=?, data_entrada=?, observacao_interna=?, total_pecas=?, total_servicos=?, total_desconto=?, total_geral=? WHERE id=?',
                'iiisissddddi',
                [
                    $clienteId,
                    $veiculoId,
                    $mecanicoId,
                    $status,
                    $kmEntrada,
                    $dataEntrada,
                    $observacao,
                    $totals['total_pecas'],
                    $totals['total_servicos'],
                    $totals['total_desconto'],
                    $totals['total_geral'],
                    $osId,
                ]
            );

            executeStmt($db, 'DELETE FROM os_servicos WHERE os_id = ?', 'i', [$osId]);
            executeStmt($db, 'DELETE FROM os_pecas WHERE os_id = ?', 'i', [$osId]);
        } else {
            executeStmt(
                $db,
                'INSERT INTO ordens_servico (numero, cliente_id, veiculo_id, mecanico_id, status, km_entrada, data_entrada, observacao_interna, total_pecas, total_servicos, total_desconto, total_geral) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
                'siiisissdddd',
                [
                    $numero,
                    $clienteId,
                    $veiculoId,
                    $mecanicoId,
                    $status,
                    $kmEntrada,
                    $dataEntrada,
                    $observacao,
                    $totals['total_pecas'],
                    $totals['total_servicos'],
                    $totals['total_desconto'],
                    $totals['total_geral'],
                ]
            );

            $osId = (int)$db->insert_id;
        }

        foreach ($servicos as $item) {
            $descricao = valueString($item['descricao'] ?? '');
            $qtd = max(0.01, valueNumber($item['quantidade'] ?? 1));
            $unit = max(0.0, valueNumber($item['valorUnitario'] ?? 0));
            $pct = max(0.0, valueNumber($item['descontoPct'] ?? 0));
            $gross = $qtd * $unit;
            $total = money($gross - ($gross * ($pct / 100)));
            $servicoId = ensureServico($db, $descricao, $unit);

            executeStmt(
                $db,
                'INSERT INTO os_servicos (os_id, servico_id, descricao, tempo_real, preco_unit, desconto, total) VALUES (?, ?, ?, ?, ?, ?, ?)',
                'iisdddd',
                [$osId, $servicoId, $descricao, $qtd, money($unit), money($pct), $total]
            );
        }

        foreach ($pecas as $item) {
            $descricao = valueString($item['descricao'] ?? '');
            $qtd = max(0.01, valueNumber($item['quantidade'] ?? 1));
            $unit = max(0.0, valueNumber($item['valorUnitario'] ?? 0));
            $pct = max(0.0, valueNumber($item['descontoPct'] ?? 0));
            $gross = $qtd * $unit;
            $total = money($gross - ($gross * ($pct / 100)));
            $pecaId = ensurePeca($db, $descricao, $unit);

            executeStmt(
                $db,
                'INSERT INTO os_pecas (os_id, peca_id, quantidade, preco_unit, desconto, total) VALUES (?, ?, ?, ?, ?, ?)',
                'iidddd',
                [$osId, $pecaId, $qtd, money($unit), money($pct), $total]
            );
        }

        $db->commit();

        return [
            'ok' => true,
            'message' => $convertToOs ? 'Orcamento convertido para OS com sucesso.' : 'Orcamento salvo com sucesso.',
            'os_id' => $osId,
            'numero' => $numero,
            'status' => $status,
            'totais' => $totals,
        ];
    } catch (Throwable $e) {
        $db->rollback();
        return [
            'ok' => false,
            'message' => 'Falha ao salvar orçamento.',
            'error' => $e->getMessage(),
        ];
    }
}

function getBudget(mysqli $db, string $numero): array
{
    if ($numero === '') {
        return ['ok' => false, 'message' => 'Numero do orcamento nao informado.'];
    }

    $os = fetchOne(
        $db,
        'SELECT os.id, os.numero, os.status, os.km_entrada, os.data_entrada, os.observacao_interna, c.nome AS cliente_nome, v.placa, v.modelo, u.nome AS mecanico_nome FROM ordens_servico os JOIN clientes c ON c.id=os.cliente_id JOIN veiculos v ON v.id=os.veiculo_id LEFT JOIN usuarios u ON u.id=os.mecanico_id WHERE os.numero=? LIMIT 1',
        's',
        [$numero]
    );

    if (!$os) {
        return ['ok' => false, 'message' => 'Orcamento nao encontrado.'];
    }

    $osId = (int)$os['id'];

    $servicos = [];
    $stmtS = $db->prepare('SELECT s.descricao AS desc_padrao, os.descricao, os.tempo_real, os.preco_unit, os.desconto FROM os_servicos os LEFT JOIN servicos s ON s.id=os.servico_id WHERE os.os_id=? ORDER BY os.id');
    $stmtS->bind_param('i', $osId);
    $stmtS->execute();
    $resS = $stmtS->get_result();
    while ($row = $resS->fetch_assoc()) {
        $servicos[] = [
            'descricao' => $row['descricao'] ?: $row['desc_padrao'],
            'quantidade' => (float)$row['tempo_real'],
            'valorUnitario' => (float)$row['preco_unit'],
            'descontoPct' => (float)$row['desconto'],
        ];
    }
    $stmtS->close();

    $pecas = [];
    $stmtP = $db->prepare('SELECT p.descricao, op.quantidade, op.preco_unit, op.desconto FROM os_pecas op JOIN pecas p ON p.id=op.peca_id WHERE op.os_id=? ORDER BY op.id');
    $stmtP->bind_param('i', $osId);
    $stmtP->execute();
    $resP = $stmtP->get_result();
    while ($row = $resP->fetch_assoc()) {
        $pecas[] = [
            'descricao' => $row['descricao'],
            'quantidade' => (float)$row['quantidade'],
            'valorUnitario' => (float)$row['preco_unit'],
            'descontoPct' => (float)$row['desconto'],
        ];
    }
    $stmtP->close();

    return [
        'ok' => true,
        'orcamento' => [
            'form' => [
                'numero' => $os['numero'],
                'data' => date('d/m/Y', strtotime((string)$os['data_entrada'])),
                'cliente' => $os['cliente_nome'],
                'placa' => $os['placa'],
                'modelo' => $os['modelo'],
                'km' => (string)$os['km_entrada'],
                'status' => $os['status'],
                'mecanico' => $os['mecanico_nome'] ?? '',
                'observacao' => $os['observacao_interna'] ?? '',
            ],
            'servicos' => $servicos,
            'pecas' => $pecas,
        ],
    ];
}

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
$action = valueString($_GET['action'] ?? '');
$db = db();

try {
    if ($method === 'GET') {
        if ($action === 'get') {
            $numero = valueString($_GET['numero'] ?? '');
            respond(200, getBudget($db, $numero));
        }

        respond(200, ['ok' => true, 'message' => 'API online']);
    }

    if ($method === 'POST') {
        $payload = bodyJson();
        $actionBody = valueString($payload['action'] ?? 'save');

        if ($actionBody === 'convert') {
            $result = saveBudget($db, $payload, true);
            respond($result['ok'] ? 200 : 400, $result);
        }

        $result = saveBudget($db, $payload, false);
        respond($result['ok'] ? 200 : 400, $result);
    }

    respond(405, ['ok' => false, 'message' => 'Metodo nao suportado.']);
} catch (Throwable $e) {
    respond(500, ['ok' => false, 'message' => 'Erro inesperado.', 'error' => $e->getMessage()]);
}
