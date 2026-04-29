<?php
declare(strict_types=1);

header('Content-Type: application/json; charset=utf-8');

function out_json(int $status, array $data): void
{
    http_response_code($status);
    echo json_encode($data, JSON_UNESCAPED_UNICODE);
    exit;
}

function conn_db(): mysqli
{
    $db = @new mysqli('127.0.0.1', 'root', '', 'oficina_mecanica', 3306);
    if ($db->connect_errno) {
        out_json(500, [
            'ok' => false,
            'message' => 'Falha de conexão com banco.',
            'error' => $db->connect_error,
        ]);
    }

    $db->set_charset('utf8mb4');
    return $db;
}

function strv(mixed $value): string
{
    return trim((string)($value ?? ''));
}

function digits(string $text): string
{
    return preg_replace('/\D+/', '', $text) ?? '';
}

function body(): array
{
    $raw = file_get_contents('php://input');
    if (!$raw) return [];
    $data = json_decode($raw, true);
    return is_array($data) ? $data : [];
}

function valid_cnpj(string $cnpj): bool
{
    $cnpj = digits($cnpj);
    if (strlen($cnpj) !== 14 || preg_match('/^(\d)\1{13}$/', $cnpj)) {
        return false;
    }

    $w1 = [5,4,3,2,9,8,7,6,5,4,3,2];
    $w2 = [6,5,4,3,2,9,8,7,6,5,4,3,2];

    $sum = 0;
    for ($i = 0; $i < 12; $i++) {
        $sum += (int)$cnpj[$i] * $w1[$i];
    }
    $rest = $sum % 11;
    $d1 = $rest < 2 ? 0 : 11 - $rest;

    $sum = 0;
    for ($i = 0; $i < 13; $i++) {
        $sum += (int)$cnpj[$i] * $w2[$i];
    }
    $rest = $sum % 11;
    $d2 = $rest < 2 ? 0 : 11 - $rest;

    return (int)$cnpj[12] === $d1 && (int)$cnpj[13] === $d2;
}

function list_suppliers(mysqli $db): array
{
    $sql = "SELECT id, razao_social, nome_fantasia, cpf_cnpj, telefone, email, cidade, uf, ativo, criado_em FROM fornecedores ORDER BY id DESC LIMIT 200";
    $res = $db->query($sql);

    $items = [];
    while ($row = $res->fetch_assoc()) {
        $items[] = $row;
    }

    return ['ok' => true, 'items' => $items];
}

function save_supplier(mysqli $db, array $payload): array
{
    $id = (int)($payload['id'] ?? 0);
    $tipo = strv($payload['tipo_pessoa'] ?? 'J');
    $razao = strv($payload['razao_social'] ?? '');
    $fantasia = strv($payload['nome_fantasia'] ?? '');
    $cnpj = strv($payload['cpf_cnpj'] ?? '');
    $ie = strv($payload['ie'] ?? '');
    $email = strv($payload['email'] ?? '');
    $telefone = strv($payload['telefone'] ?? '');
    $celular = strv($payload['celular'] ?? '');
    $cep = strv($payload['cep'] ?? '');
    $logradouro = strv($payload['logradouro'] ?? '');
    $numero = strv($payload['numero'] ?? '');
    $bairro = strv($payload['bairro'] ?? '');
    $cidade = strv($payload['cidade'] ?? '');
    $uf = strtoupper(substr(strv($payload['uf'] ?? ''), 0, 2));
    $contato = strv($payload['contato'] ?? '');
    $ativo = ((int)($payload['ativo'] ?? 1)) === 1 ? 1 : 0;

    if ($razao === '') {
        return ['ok' => false, 'message' => 'Razão social é obrigatória.'];
    }

    if ($tipo !== 'F' && $tipo !== 'J') {
        $tipo = 'J';
    }

    if ($cnpj !== '' && !valid_cnpj($cnpj)) {
        return ['ok' => false, 'message' => 'CNPJ inválido.'];
    }

    if ($id > 0) {
        $stmt = $db->prepare('UPDATE fornecedores SET tipo_pessoa=?, razao_social=?, nome_fantasia=?, cpf_cnpj=?, ie=?, email=?, telefone=?, celular=?, cep=?, logradouro=?, numero=?, bairro=?, cidade=?, uf=?, contato=?, ativo=? WHERE id=?');
        $stmt->bind_param('sssssssssssssssii', $tipo, $razao, $fantasia, $cnpj, $ie, $email, $telefone, $celular, $cep, $logradouro, $numero, $bairro, $cidade, $uf, $contato, $ativo, $id);
        $stmt->execute();
        $stmt->close();

        return ['ok' => true, 'message' => 'Fornecedor atualizado com sucesso.', 'id' => $id];
    }

    $stmt = $db->prepare('INSERT INTO fornecedores (tipo_pessoa, razao_social, nome_fantasia, cpf_cnpj, ie, email, telefone, celular, cep, logradouro, numero, bairro, cidade, uf, contato, ativo) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)');
    $stmt->bind_param('sssssssssssssssi', $tipo, $razao, $fantasia, $cnpj, $ie, $email, $telefone, $celular, $cep, $logradouro, $numero, $bairro, $cidade, $uf, $contato, $ativo);
    $stmt->execute();
    $newId = (int)$db->insert_id;
    $stmt->close();

    return ['ok' => true, 'message' => 'Fornecedor cadastrado com sucesso.', 'id' => $newId];
}

function delete_supplier(mysqli $db, int $id): array
{
    if ($id <= 0) {
        return ['ok' => false, 'message' => 'ID inválido.'];
    }

    $stmt = $db->prepare('DELETE FROM fornecedores WHERE id = ?');
    $stmt->bind_param('i', $id);
    $stmt->execute();
    $affected = $stmt->affected_rows;
    $stmt->close();

    if ($affected < 1) {
        return ['ok' => false, 'message' => 'Fornecedor não encontrado.'];
    }

    return ['ok' => true, 'message' => 'Fornecedor removido com sucesso.'];
}

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
$action = strv($_GET['action'] ?? '');
$db = conn_db();

if ($method === 'GET') {
    if ($action === 'ping') {
        out_json(200, ['ok' => true, 'message' => 'API fornecedores online']);
    }

    out_json(200, list_suppliers($db));
}

if ($method === 'POST') {
    $payload = body();
    $actionBody = strv($payload['action'] ?? 'save');

    if ($actionBody === 'delete') {
        $result = delete_supplier($db, (int)($payload['id'] ?? 0));
        out_json($result['ok'] ? 200 : 400, $result);
    }

    $result = save_supplier($db, $payload);
    out_json($result['ok'] ? 200 : 400, $result);
}

out_json(405, ['ok' => false, 'message' => 'Método não suportado.']);
