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

function only_digits(string $text): string
{
    return preg_replace('/\D+/', '', $text) ?? '';
}

function valid_cpf(string $cpf): bool
{
    $cpf = only_digits($cpf);
    if (strlen($cpf) !== 11) return false;
    if (preg_match('/^(\d)\1{10}$/', $cpf)) return false;

    for ($t = 9; $t < 11; $t++) {
        $sum = 0;
        for ($i = 0; $i < $t; $i++) {
            $sum += (int)$cpf[$i] * (($t + 1) - $i);
        }
        $digit = ((10 * $sum) % 11) % 10;
        if ((int)$cpf[$t] !== $digit) return false;
    }

    return true;
}

function valid_cnpj(string $cnpj): bool
{
    $cnpj = only_digits($cnpj);
    if (strlen($cnpj) !== 14) return false;
    if (preg_match('/^(\d)\1{13}$/', $cnpj)) return false;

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

function b(): array
{
    $raw = file_get_contents('php://input');
    if (!$raw) return [];
    $data = json_decode($raw, true);
    return is_array($data) ? $data : [];
}

function list_clients(mysqli $db): array
{
    $sql = "SELECT id, tipo_pessoa, nome, cpf_cnpj, telefone, celular, email, cep, logradouro, numero, complemento, bairro, cidade, uf, ativo, criado_em FROM clientes ORDER BY id DESC LIMIT 200";
    $result = $db->query($sql);

    $items = [];
    while ($row = $result->fetch_assoc()) {
        $items[] = $row;
    }

    return ['ok' => true, 'items' => $items];
}

function save_client(mysqli $db, array $payload): array
{
    $id = (int)($payload['id'] ?? 0);
    $nome = s($payload['nome'] ?? '');
    $tipo = s($payload['tipo_pessoa'] ?? 'F');
    $cpf = s($payload['cpf_cnpj'] ?? '');
    $telefone = s($payload['telefone'] ?? '');
    $celular = s($payload['celular'] ?? '');
    $email = s($payload['email'] ?? '');
    $cep = s($payload['cep'] ?? '');
    $logradouro = s($payload['logradouro'] ?? '');
    $numero = s($payload['numero'] ?? '');
    $complemento = s($payload['complemento'] ?? '');
    $bairro = s($payload['bairro'] ?? '');
    $cidade = s($payload['cidade'] ?? '');
    $uf = strtoupper(substr(s($payload['uf'] ?? ''), 0, 2));
    $ativo = ((int)($payload['ativo'] ?? 1)) === 1 ? 1 : 0;

    if ($nome === '') {
        return ['ok' => false, 'message' => 'Nome do cliente e obrigatorio.'];
    }

    if ($tipo !== 'F' && $tipo !== 'J') {
        $tipo = 'F';
    }

    if ($cpf !== '') {
        $digits = only_digits($cpf);
        $isCpf = strlen($digits) === 11;
        $isCnpj = strlen($digits) === 14;

        if (!$isCpf && !$isCnpj) {
            return ['ok' => false, 'message' => 'CPF/CNPJ deve ter 11 ou 14 digitos.'];
        }

        if ($isCpf && !valid_cpf($digits)) {
            return ['ok' => false, 'message' => 'CPF invalido.'];
        }

        if ($isCnpj && !valid_cnpj($digits)) {
            return ['ok' => false, 'message' => 'CNPJ invalido.'];
        }
    }

    if ($id > 0) {
        $stmt = $db->prepare('UPDATE clientes SET tipo_pessoa=?, nome=?, cpf_cnpj=?, telefone=?, celular=?, email=?, cep=?, logradouro=?, numero=?, complemento=?, bairro=?, cidade=?, uf=?, ativo=? WHERE id=?');
        $stmt->bind_param('sssssssssssssii', $tipo, $nome, $cpf, $telefone, $celular, $email, $cep, $logradouro, $numero, $complemento, $bairro, $cidade, $uf, $ativo, $id);
        $stmt->execute();
        $stmt->close();

        return ['ok' => true, 'message' => 'Cliente atualizado com sucesso.', 'id' => $id];
    }

    $stmt = $db->prepare('INSERT INTO clientes (tipo_pessoa, nome, cpf_cnpj, telefone, celular, email, cep, logradouro, numero, complemento, bairro, cidade, uf, ativo) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)');
    $stmt->bind_param('sssssssssssssi', $tipo, $nome, $cpf, $telefone, $celular, $email, $cep, $logradouro, $numero, $complemento, $bairro, $cidade, $uf, $ativo);
    $stmt->execute();
    $newId = (int)$db->insert_id;
    $stmt->close();

    return ['ok' => true, 'message' => 'Cliente cadastrado com sucesso.', 'id' => $newId];
}

function delete_client(mysqli $db, int $id): array
{
    if ($id <= 0) {
        return ['ok' => false, 'message' => 'ID invalido.'];
    }

    $stmt = $db->prepare('DELETE FROM clientes WHERE id = ?');
    $stmt->bind_param('i', $id);
    $stmt->execute();
    $affected = $stmt->affected_rows;
    $stmt->close();

    if ($affected < 1) {
        return ['ok' => false, 'message' => 'Cliente nao encontrado.'];
    }

    return ['ok' => true, 'message' => 'Cliente removido com sucesso.'];
}

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
$action = s($_GET['action'] ?? '');
$db = db_conn();

if ($method === 'GET') {
    if ($action === 'ping') {
        out(200, ['ok' => true, 'message' => 'API clientes online']);
    }

    out(200, list_clients($db));
}

if ($method === 'POST') {
    $payload = b();
    $actionBody = s($payload['action'] ?? 'save');

    if ($actionBody === 'delete') {
        $result = delete_client($db, (int)($payload['id'] ?? 0));
        out($result['ok'] ? 200 : 400, $result);
    }

    $result = save_client($db, $payload);
    out($result['ok'] ? 200 : 400, $result);
}

out(405, ['ok' => false, 'message' => 'Metodo nao suportado.']);
