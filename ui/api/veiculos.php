<?php
declare(strict_types=1);

header('Content-Type: application/json; charset=utf-8');

function out(int $status, array $data): void
{
    http_response_code($status);
    echo json_encode($data, JSON_UNESCAPED_UNICODE);
    exit;
}

function db_conn(): mysqli
{
    $db = @new mysqli('127.0.0.1', 'root', '', 'oficina_mecanica', 3306);
    if ($db->connect_errno) {
        out(500, [
            'ok' => false,
            'message' => 'Falha de conexao com banco.',
            'error' => $db->connect_error,
        ]);
    }

    $db->set_charset('utf8mb4');
    return $db;
}

function s(mixed $value): string
{
    return trim((string)($value ?? ''));
}

function b(): array
{
    $raw = file_get_contents('php://input');
    if (!$raw) return [];
    $data = json_decode($raw, true);
    return is_array($data) ? $data : [];
}

function normalize_plate(string $plate): string
{
    $plate = strtoupper(preg_replace('/[^A-Z0-9]/', '', $plate) ?? '');
    return substr($plate, 0, 8);
}

function http_get_json(string $url): ?array
{
    $raw = null;

    if (function_exists('curl_init')) {
        $ch = curl_init($url);
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_FOLLOWLOCATION => true,
            CURLOPT_TIMEOUT => 6,
            CURLOPT_CONNECTTIMEOUT => 4,
            CURLOPT_HTTPHEADER => ['Accept: application/json'],
            CURLOPT_USERAGENT => 'MAPOS-JReis/1.0',
        ]);
        $raw = curl_exec($ch);
        $httpCode = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);

        if ($raw === false || $httpCode < 200 || $httpCode >= 300) {
            return null;
        }
    } else {
        $ctx = stream_context_create([
            'http' => [
                'method' => 'GET',
                'timeout' => 6,
                'header' => "Accept: application/json\r\nUser-Agent: MAPOS-JReis/1.0\r\n",
            ],
        ]);
        $raw = @file_get_contents($url, false, $ctx);
        if ($raw === false) {
            return null;
        }
    }

    $data = json_decode($raw, true);
    return is_array($data) ? $data : null;
}

function find_fipe_local_match(mysqli $db, string $marca, string $modelo, int $ano): ?array
{
    if ($marca === '' || $modelo === '') {
        return null;
    }

    $sql = 'SELECT codigo_fipe, marca, modelo, ano_modelo, combustivel FROM fipe_veiculos WHERE UPPER(marca) LIKE UPPER(?) AND UPPER(modelo) LIKE UPPER(?)';
    if ($ano > 0) {
        $sql .= ' AND ano_modelo = ?';
    }
    $sql .= ' ORDER BY ano_modelo DESC LIMIT 1';

    $stmt = $db->prepare($sql);
    if ($ano > 0) {
        $m = '%' . $marca . '%';
        $mo = '%' . $modelo . '%';
        $stmt->bind_param('ssi', $m, $mo, $ano);
    } else {
        $m = '%' . $marca . '%';
        $mo = '%' . $modelo . '%';
        $stmt->bind_param('ss', $m, $mo);
    }
    $stmt->execute();
    $res = $stmt->get_result();
    $row = $res->fetch_assoc();
    $stmt->close();

    return $row ?: null;
}

function lookup_by_fipe_local(mysqli $db, string $marca, string $modelo, int $ano): array
{
    $marca = s($marca);
    $modelo = s($modelo);

    if ($marca === '' || $modelo === '') {
        return [
            'ok' => false,
            'message' => 'Informe marca e modelo para consulta FIPE local.',
        ];
    }

    $row = find_fipe_local_match($db, $marca, $modelo, $ano);
    if (!$row) {
        return [
            'ok' => false,
            'message' => 'Nenhuma referencia FIPE local encontrada para os dados informados.',
        ];
    }

    return [
        'ok' => true,
        'source' => 'fipe_local',
        'item' => [
            'marca' => s($row['marca'] ?? ''),
            'modelo' => s($row['modelo'] ?? ''),
            'ano_fab' => (int)($row['ano_modelo'] ?? 0) ?: null,
            'ano_mod' => (int)($row['ano_modelo'] ?? 0) ?: null,
            'combustivel' => strtoupper(s($row['combustivel'] ?? 'FLEX')),
            'codigo_fipe' => s($row['codigo_fipe'] ?? ''),
        ],
        'message' => 'Dados carregados pela tabela FIPE local.',
    ];
}

function list_fipe_local(mysqli $db, string $marca, string $modelo, int $ano, int $limit = 80): array
{
    $sql = 'SELECT codigo_fipe, codigo_marca, marca, codigo_modelo, modelo, ano_modelo, combustivel, sigla_combustivel FROM fipe_veiculos WHERE ativo = 1';
    $types = '';
    $params = [];

    if ($marca !== '') {
        $sql .= ' AND UPPER(marca) LIKE UPPER(?)';
        $types .= 's';
        $params[] = '%' . $marca . '%';
    }

    if ($modelo !== '') {
        $sql .= ' AND UPPER(modelo) LIKE UPPER(?)';
        $types .= 's';
        $params[] = '%' . $modelo . '%';
    }

    if ($ano > 0) {
        $sql .= ' AND ano_modelo = ?';
        $types .= 'i';
        $params[] = $ano;
    }

    $limit = max(10, min($limit, 200));
    $sql .= ' ORDER BY marca ASC, modelo ASC, ano_modelo DESC LIMIT ?';
    $types .= 'i';
    $params[] = $limit;

    $stmt = $db->prepare($sql);
    $stmt->bind_param($types, ...$params);
    $stmt->execute();
    $res = $stmt->get_result();

    $items = [];
    while ($row = $res->fetch_assoc()) {
        $items[] = $row;
    }
    $stmt->close();

    return ['ok' => true, 'items' => $items];
}

function lookup_by_plate_api_or_local(mysqli $db, string $plate): array
{
    $plate = normalize_plate($plate);
    if ($plate === '' || strlen($plate) < 7) {
        return ['ok' => false, 'message' => 'Placa invalida para consulta.'];
    }

    $apiData = http_get_json('https://brasilapi.com.br/api/placa/v1/' . urlencode($plate));
    if (is_array($apiData) && !isset($apiData['type'])) {
        $marca = s($apiData['marca'] ?? '');
        $modelo = s($apiData['modelo'] ?? '');
        $ano = (int)($apiData['ano'] ?? 0);
        $cor = s($apiData['cor'] ?? '');
        $fipe = find_fipe_local_match($db, $marca, $modelo, $ano);

        $combustivel = s($fipe['combustivel'] ?? 'FLEX');
        $item = [
            'placa' => $plate,
            'marca' => $marca,
            'modelo' => $modelo,
            'ano_fab' => $ano > 0 ? $ano : null,
            'ano_mod' => $ano > 0 ? $ano : null,
            'cor' => $cor,
            'combustivel' => strtoupper($combustivel !== '' ? $combustivel : 'FLEX'),
            'codigo_fipe' => $fipe['codigo_fipe'] ?? null,
        ];

        return [
            'ok' => true,
            'source' => 'api',
            'item' => $item,
            'message' => 'Dados carregados por API e complementados com FIPE local quando disponivel.',
        ];
    }

    $stmt = $db->prepare('SELECT placa, marca, modelo, ano_fab, ano_mod, cor, combustivel, km_atual FROM veiculos WHERE placa = ? ORDER BY id DESC LIMIT 1');
    $stmt->bind_param('s', $plate);
    $stmt->execute();
    $res = $stmt->get_result();
    $local = $res->fetch_assoc();
    $stmt->close();

    if (!$local) {
        return [
            'ok' => false,
            'source' => 'none',
            'message' => 'Nao foi possivel consultar API externa e nao existe referencia local para a placa.',
        ];
    }

    $fipe = find_fipe_local_match($db, s($local['marca'] ?? ''), s($local['modelo'] ?? ''), (int)($local['ano_mod'] ?? 0));
    $comb = strtoupper(s($local['combustivel'] ?? ''));
    if ($comb === '' && $fipe) {
        $comb = strtoupper(s($fipe['combustivel'] ?? 'FLEX'));
    }

    return [
        'ok' => true,
        'source' => 'local',
        'item' => [
            'placa' => $plate,
            'marca' => s($local['marca'] ?? ''),
            'modelo' => s($local['modelo'] ?? ''),
            'ano_fab' => (int)($local['ano_fab'] ?? 0) ?: null,
            'ano_mod' => (int)($local['ano_mod'] ?? 0) ?: null,
            'cor' => s($local['cor'] ?? ''),
            'combustivel' => $comb !== '' ? $comb : 'FLEX',
            'km_atual' => (int)($local['km_atual'] ?? 0),
            'codigo_fipe' => $fipe['codigo_fipe'] ?? null,
        ],
        'message' => 'API externa indisponivel. Dados carregados da base local.',
    ];
}

function lookup_by_reference_id(mysqli $db, int $id): array
{
    if ($id <= 0) {
        return ['ok' => false, 'message' => 'ID de referencia invalido.'];
    }

    $stmt = $db->prepare('SELECT id, tipo, marca, linha, modelo, ano_fab, ano_mod, combustivel, cor FROM veiculos WHERE id = ? ORDER BY id DESC LIMIT 1');
    $stmt->bind_param('i', $id);
    $stmt->execute();
    $res = $stmt->get_result();
    $row = $res->fetch_assoc();
    $stmt->close();

    if (!$row) {
        return ['ok' => false, 'message' => 'ID de referencia nao encontrado.'];
    }

    return [
        'ok' => true,
        'source' => 'veiculos_id',
        'item' => [
            'id' => (int)($row['id'] ?? 0),
            'tipo' => s($row['tipo'] ?? ''),
            'marca' => s($row['marca'] ?? ''),
            'linha' => s($row['linha'] ?? ''),
            'modelo' => s($row['modelo'] ?? ''),
            'ano_fab' => (int)($row['ano_fab'] ?? 0) ?: null,
            'ano_mod' => (int)($row['ano_mod'] ?? 0) ?: null,
            'combustivel' => strtoupper(s($row['combustivel'] ?? 'FLEX')),
            'cor' => s($row['cor'] ?? ''),
        ],
        'message' => 'Dados carregados pelo ID de referencia.',
    ];
}

function list_vehicles(mysqli $db, int $clientId): array
{
    if ($clientId <= 0) {
        return ['ok' => true, 'items' => []];
    }

    $stmt = $db->prepare('SELECT id, cliente_id, id_referencia, placa, tipo, marca, linha, modelo, motorizacao, cilindrada, qtd_cilindros, ano_fab, ano_mod, cor, combustivel, km_atual, ativo, criado_em FROM veiculos WHERE cliente_id = ? ORDER BY id DESC LIMIT 100');
    $stmt->bind_param('i', $clientId);
    $stmt->execute();
    $res = $stmt->get_result();

    $items = [];
    while ($row = $res->fetch_assoc()) {
        $items[] = $row;
    }
    $stmt->close();

    return ['ok' => true, 'items' => $items];
}

function list_client_vehicle_grid(mysqli $db, string $query): array
{
    $sql = "SELECT c.id AS cliente_id, c.nome AS cliente_nome, c.cpf_cnpj, c.telefone, c.celular, c.cidade, c.uf, c.ativo,
                     v.id AS veiculo_id, COALESCE(v.id_referencia, v.placa) AS placa, v.marca, v.modelo, v.ano_fab, v.ano_mod, v.km_atual
            FROM clientes c
            LEFT JOIN veiculos v ON v.cliente_id = c.id
            WHERE 1=1";

    $params = [];
    $types = '';
    if ($query !== '') {
        $like = '%' . $query . '%';
        $sql .= " AND (
            c.nome LIKE ? OR c.cpf_cnpj LIKE ? OR c.telefone LIKE ? OR c.cidade LIKE ? OR
            COALESCE(v.id_referencia, v.placa) LIKE ? OR v.marca LIKE ? OR v.modelo LIKE ?
        )";
        $params = [$like, $like, $like, $like, $like, $like, $like];
        $types = 'sssssss';
    }

    $sql .= ' ORDER BY c.nome ASC, v.id DESC LIMIT 500';

    $stmt = $db->prepare($sql);
    if ($types !== '') {
        $stmt->bind_param($types, ...$params);
    }
    $stmt->execute();
    $res = $stmt->get_result();

    $items = [];
    while ($row = $res->fetch_assoc()) {
        $items[] = $row;
    }
    $stmt->close();

    return ['ok' => true, 'items' => $items];
}

function list_all_vehicles(mysqli $db, string $query, int $limit = 300): array
{
    $sql = "SELECT v.id, v.cliente_id, c.nome AS cliente_nome, v.id_referencia, v.placa, v.tipo, v.marca, v.linha, v.modelo, v.motorizacao, v.cilindrada, v.qtd_cilindros, v.ano_fab, v.ano_mod, v.cor, v.combustivel, v.km_atual, v.ativo, v.criado_em
            FROM veiculos v
            LEFT JOIN clientes c ON c.id = v.cliente_id
            WHERE v.cliente_id IS NULL";

    $params = [];
    $types = '';
    if ($query !== '') {
        $like = '%' . $query . '%';
        $sql .= " AND (v.tipo LIKE ? OR v.marca LIKE ? OR v.linha LIKE ? OR v.modelo LIKE ? OR CAST(v.id AS CHAR) LIKE ?)";
        $params = [$like, $like, $like, $like, $like];
        $types = 'sssss';
    }

    $limit = max(50, min($limit, 1000));
    $sql .= ' ORDER BY v.id DESC LIMIT ?';
    $types .= 'i';
    $params[] = $limit;

    $stmt = $db->prepare($sql);
    $stmt->bind_param($types, ...$params);
    $stmt->execute();
    $res = $stmt->get_result();

    $items = [];
    while ($row = $res->fetch_assoc()) {
        $items[] = $row;
    }
    $stmt->close();

    return ['ok' => true, 'items' => $items];
}

function save_vehicle(mysqli $db, array $payload): array
{
    $id = (int)($payload['id'] ?? 0);
    $clienteIdRaw = (int)($payload['cliente_id'] ?? 0);
    $clienteId = $clienteIdRaw > 0 ? $clienteIdRaw : null;
    $idReferencia = preg_replace('/\D+/', '', s($payload['id_referencia'] ?? $payload['placa'] ?? ''));
    $idReferencia = $idReferencia !== '' ? substr($idReferencia, 0, 20) : null;
    $placa = normalize_plate(s($payload['placa'] ?? ''));
    $placa = $placa !== '' ? $placa : null;
    $tipo = strtoupper(s($payload['tipo'] ?? 'CARRO'));
    $marca = s($payload['marca'] ?? '');
    $linha = s($payload['linha'] ?? '');
    $modelo = s($payload['modelo'] ?? '');
    $motorizacao = s($payload['motorizacao'] ?? '');
    $cilindrada = s($payload['cilindrada'] ?? '');
    $qtdCilindros = (int)($payload['qtd_cilindros'] ?? 0);
    $anoFab = (int)($payload['ano_fab'] ?? 0);
    $anoMod = (int)($payload['ano_mod'] ?? 0);
    $cor = s($payload['cor'] ?? '');
    $combustivel = strtoupper(s($payload['combustivel'] ?? 'FLEX'));
    $kmAtual = (int)($payload['km_atual'] ?? 0);

    if ($placa !== null && strlen($placa) < 7) {
        return ['ok' => false, 'message' => 'Placa invalida (minimo 7 caracteres).'];
    }

    if ($clienteId !== null && $placa === null) {
        return ['ok' => false, 'message' => 'Informe a placa do veiculo do cliente.'];
    }

    if ($marca === '' || $modelo === '') {
        return ['ok' => false, 'message' => 'Informe marca e modelo do veiculo.'];
    }

    $allowedTipo = ['CARRO', 'CAMINHONETE', 'CAMINHAO', 'MOTOCICLETA'];
    if (!in_array($tipo, $allowedTipo, true)) {
        $tipo = 'CARRO';
    }

    if ($qtdCilindros < 0 || $qtdCilindros > 24) {
        $qtdCilindros = 0;
    }

    $allowed = ['GASOLINA', 'ETANOL', 'FLEX', 'DIESEL', 'GNV', 'ELETRICO', 'HIBRIDO'];
    if (!in_array($combustivel, $allowed, true)) {
        $combustivel = 'FLEX';
    }

    if ($anoFab < 1900 || $anoFab > 2100) {
        $anoFab = 0;
    }
    if ($anoMod < 1900 || $anoMod > 2100) {
        $anoMod = 0;
    }

    if ($kmAtual < 0) {
        $kmAtual = 0;
    }

    if ($placa !== null) {
        $dup = $db->prepare('SELECT id FROM veiculos WHERE placa = ? AND id <> ? LIMIT 1');
        $dup->bind_param('si', $placa, $id);
        $dup->execute();
        $dupRes = $dup->get_result();
        $dupRow = $dupRes->fetch_assoc();
        $dup->close();

        if ($dupRow) {
            return ['ok' => false, 'message' => 'Ja existe veiculo cadastrado com esta placa.'];
        }
    }

    $qtdCilindrosVal = $qtdCilindros > 0 ? $qtdCilindros : null;
    $anoFabVal = $anoFab > 0 ? $anoFab : null;
    $anoModVal = $anoMod > 0 ? $anoMod : null;

    if ($id <= 0 && $placa !== null) {
        $find = $db->prepare('SELECT id FROM veiculos WHERE placa = ? LIMIT 1');
        $find->bind_param('s', $placa);
        $find->execute();
        $findRes = $find->get_result();
        $found = $findRes->fetch_assoc();
        $find->close();

        if ($found) {
            $id = (int)($found['id'] ?? 0);
        }
    }

    if ($id > 0) {
        $stmt = $db->prepare('UPDATE veiculos SET cliente_id=?, id_referencia=?, placa=?, tipo=?, marca=?, linha=?, modelo=?, motorizacao=?, cilindrada=?, qtd_cilindros=?, ano_fab=?, ano_mod=?, cor=?, combustivel=?, km_atual=? WHERE id=?');
        $stmt->bind_param('issssssssiiissii', $clienteId, $idReferencia, $placa, $tipo, $marca, $linha, $modelo, $motorizacao, $cilindrada, $qtdCilindrosVal, $anoFabVal, $anoModVal, $cor, $combustivel, $kmAtual, $id);
        $stmt->execute();
        $stmt->close();

        return ['ok' => true, 'message' => 'Veiculo atualizado com sucesso.', 'id' => $id];
    }

    $stmt = $db->prepare('INSERT INTO veiculos (cliente_id, id_referencia, placa, tipo, marca, linha, modelo, motorizacao, cilindrada, qtd_cilindros, ano_fab, ano_mod, cor, combustivel, km_atual, ativo) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)');
    $stmt->bind_param('issssssssiiissi', $clienteId, $idReferencia, $placa, $tipo, $marca, $linha, $modelo, $motorizacao, $cilindrada, $qtdCilindrosVal, $anoFabVal, $anoModVal, $cor, $combustivel, $kmAtual);
    $stmt->execute();
    $newId = (int)$db->insert_id;
    $stmt->close();

    return ['ok' => true, 'message' => 'Veiculo cadastrado com sucesso.', 'id' => $newId];
}

function delete_vehicle(mysqli $db, int $id): array
{
    if ($id <= 0) {
        return ['ok' => false, 'message' => 'ID invalido.'];
    }

    $stmt = $db->prepare('DELETE FROM veiculos WHERE id = ?');
    $stmt->bind_param('i', $id);
    $stmt->execute();
    $affected = $stmt->affected_rows;
    $stmt->close();

    if ($affected < 1) {
        return ['ok' => false, 'message' => 'Veiculo nao encontrado.'];
    }

    return ['ok' => true, 'message' => 'Veiculo removido com sucesso.'];
}

function delete_vehicle_by_plate(mysqli $db, string $placa): array
{
    $placa = normalize_plate($placa);
    if ($placa === '' || strlen($placa) < 7) {
        return ['ok' => false, 'message' => 'Placa invalida para exclusao.'];
    }

    $stmt = $db->prepare('DELETE FROM veiculos WHERE placa = ?');
    $stmt->bind_param('s', $placa);
    $stmt->execute();
    $affected = $stmt->affected_rows;
    $stmt->close();

    if ($affected < 1) {
        return ['ok' => false, 'message' => 'Veiculo nao encontrado para a placa informada.'];
    }

    return ['ok' => true, 'message' => 'Veiculo removido com sucesso.'];
}

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
$action = s($_GET['action'] ?? '');
$db = db_conn();

if ($method === 'GET') {
    if ($action === 'ping') {
        out(200, ['ok' => true, 'message' => 'API veiculos online']);
    }

    if ($action === 'placa') {
        $placa = s($_GET['placa'] ?? '');
        $result = lookup_by_plate_api_or_local($db, $placa);
        out($result['ok'] ? 200 : 404, $result);
    }

    if ($action === 'ref') {
        $id = (int)($_GET['id'] ?? 0);
        $result = lookup_by_reference_id($db, $id);
        out($result['ok'] ? 200 : 404, $result);
    }

    if ($action === 'fipe') {
        $marca = s($_GET['marca'] ?? '');
        $modelo = s($_GET['modelo'] ?? '');
        $ano = (int)($_GET['ano'] ?? 0);
        $result = lookup_by_fipe_local($db, $marca, $modelo, $ano);
        out($result['ok'] ? 200 : 404, $result);
    }

    if ($action === 'fipe_list') {
        $marca = s($_GET['marca'] ?? '');
        $modelo = s($_GET['modelo'] ?? '');
        $ano = (int)($_GET['ano'] ?? 0);
        $limit = (int)($_GET['limit'] ?? 80);
        out(200, list_fipe_local($db, $marca, $modelo, $ano, $limit));
    }

    if ($action === 'grid') {
        $q = s($_GET['q'] ?? '');
        out(200, list_client_vehicle_grid($db, $q));
    }

    if ($action === 'list_all') {
        $q = s($_GET['q'] ?? '');
        $limit = (int)($_GET['limit'] ?? 300);
        out(200, list_all_vehicles($db, $q, $limit));
    }

    $clienteId = (int)($_GET['cliente_id'] ?? 0);
    out(200, list_vehicles($db, $clienteId));
}

if ($method === 'POST') {
    $payload = b();
    $actionBody = s($payload['action'] ?? 'save');

    if ($actionBody === 'delete') {
        $placaDel = s($payload['placa'] ?? '');
        if ($placaDel !== '') {
            $result = delete_vehicle_by_plate($db, $placaDel);
            out($result['ok'] ? 200 : 400, $result);
        }

        $result = delete_vehicle($db, (int)($payload['id'] ?? 0));
        out($result['ok'] ? 200 : 400, $result);
    }

    $result = save_vehicle($db, $payload);
    out($result['ok'] ? 200 : 400, $result);
}

out(405, ['ok' => false, 'message' => 'Metodo nao suportado.']);
