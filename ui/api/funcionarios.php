<?php
declare(strict_types=1);

header('Content-Type: application/json; charset=utf-8');

function out_json(int $status, array $data): void
{
    http_response_code($status);
    echo json_encode($data, JSON_UNESCAPED_UNICODE);
    exit;
}

function db_conn(): mysqli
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

function s(mixed $value): string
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

function valid_cpf(string $cpf): bool
{
    $cpf = digits($cpf);
    if (strlen($cpf) !== 11 || preg_match('/^(\d)\1{10}$/', $cpf)) {
        return false;
    }

    for ($t = 9; $t < 11; $t++) {
        $sum = 0;
        for ($i = 0; $i < $t; $i++) {
            $sum += (int)$cpf[$i] * (($t + 1) - $i);
        }
        $digit = ((10 * $sum) % 11) % 10;
        if ((int)$cpf[$t] !== $digit) {
            return false;
        }
    }

    return true;
}

function slug_login(string $name): string
{
    $ascii = iconv('UTF-8', 'ASCII//TRANSLIT//IGNORE', $name);
    $ascii = strtolower($ascii ?: $name);
    $ascii = preg_replace('/[^a-z0-9]+/', '.', $ascii) ?? 'user';
    $ascii = trim($ascii, '.');
    if ($ascii === '') {
        $ascii = 'user';
    }

    return substr($ascii, 0, 30);
}

function resolve_unique_login(mysqli $db, string $base): string
{
    $login = $base;
    $suffix = 1;

    while (true) {
        $stmt = $db->prepare('SELECT id FROM usuarios WHERE login = ? LIMIT 1');
        $stmt->bind_param('s', $login);
        $stmt->execute();
        $res = $stmt->get_result();
        $exists = $res->fetch_assoc();
        $stmt->close();

        if (!$exists) {
            return $login;
        }

        $login = substr($base, 0, 25) . '.' . $suffix;
        $suffix++;
    }
}

function ensure_usuario_for_insert(mysqli $db, string $nome, string $cargo, string $cpf): int
{
    $perfil = str_contains(strtolower($cargo), 'mecan') ? 'mecanico' : 'atendente';

    $baseLogin = digits($cpf);
    if ($baseLogin === '') {
        $baseLogin = slug_login($nome);
    }

    $login = resolve_unique_login($db, $baseLogin);

    $senhaHash = hash('sha256', '123456');
    $stmt = $db->prepare('INSERT INTO usuarios (nome, login, senha, perfil, ativo) VALUES (?, ?, ?, ?, 1)');
    $stmt->bind_param('ssss', $nome, $login, $senhaHash, $perfil);
    $stmt->execute();
    $id = (int)$db->insert_id;
    $stmt->close();

    return $id;
}

function list_employees(mysqli $db): array
{
    $sql = "SELECT f.id, f.usuario_id, u.nome, u.login, f.cargo, f.cpf, f.email, f.telefone, f.celular, f.cep, f.logradouro, f.numero, f.complemento, f.bairro, f.cidade, f.uf, f.observacao, f.criado_em FROM funcionarios f JOIN usuarios u ON u.id=f.usuario_id ORDER BY f.id DESC LIMIT 200";
    $res = $db->query($sql);

    $items = [];
    while ($row = $res->fetch_assoc()) {
        $items[] = $row;
    }

    return ['ok' => true, 'items' => $items];
}

function save_employee(mysqli $db, array $payload): array
{
    $id = (int)($payload['id'] ?? 0);
    $nome = s($payload['nome'] ?? '');
    $cargo = s($payload['cargo'] ?? '');
    $cpf = s($payload['cpf'] ?? '');
    $email = s($payload['email'] ?? '');
    $telefone = s($payload['telefone'] ?? '');
    $celular = s($payload['celular'] ?? '');
    $cep = s($payload['cep'] ?? '');
    $logradouro = s($payload['logradouro'] ?? '');
    $numero = s($payload['numero'] ?? '');
    $complemento = s($payload['complemento'] ?? '');
    $bairro = s($payload['bairro'] ?? '');
    $cidade = s($payload['cidade'] ?? '');
    $uf = strtoupper(substr(s($payload['uf'] ?? ''), 0, 2));
    $observacao = s($payload['observacao'] ?? '');

    if ($nome === '') {
        return ['ok' => false, 'message' => 'Nome do funcionário é obrigatório.'];
    }

    if ($cpf !== '' && !valid_cpf($cpf)) {
        return ['ok' => false, 'message' => 'CPF inválido.'];
    }

    $db->begin_transaction();
    try {
        if ($id > 0) {
            $stmtGet = $db->prepare('SELECT usuario_id FROM funcionarios WHERE id = ? LIMIT 1');
            $stmtGet->bind_param('i', $id);
            $stmtGet->execute();
            $res = $stmtGet->get_result();
            $row = $res->fetch_assoc();
            $stmtGet->close();

            if (!$row) {
                $db->rollback();
                return ['ok' => false, 'message' => 'Funcionário não encontrado.'];
            }

            $usuarioId = (int)$row['usuario_id'];

            $stmtUser = $db->prepare('UPDATE usuarios SET nome = ? WHERE id = ?');
            $stmtUser->bind_param('si', $nome, $usuarioId);
            $stmtUser->execute();
            $stmtUser->close();

            $stmt = $db->prepare('UPDATE funcionarios SET cargo=?, cpf=?, email=?, telefone=?, celular=?, cep=?, logradouro=?, numero=?, complemento=?, bairro=?, cidade=?, uf=?, observacao=? WHERE id=?');
            $stmt->bind_param('sssssssssssssi', $cargo, $cpf, $email, $telefone, $celular, $cep, $logradouro, $numero, $complemento, $bairro, $cidade, $uf, $observacao, $id);
            $stmt->execute();
            $stmt->close();

            $db->commit();
            return ['ok' => true, 'message' => 'Funcionário atualizado com sucesso.', 'id' => $id];
        }

        $usuarioId = ensure_usuario_for_insert($db, $nome, $cargo, $cpf);

        $stmt = $db->prepare('INSERT INTO funcionarios (usuario_id, cargo, cpf, email, telefone, celular, cep, logradouro, numero, complemento, bairro, cidade, uf, observacao) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)');
        $stmt->bind_param('isssssssssssss', $usuarioId, $cargo, $cpf, $email, $telefone, $celular, $cep, $logradouro, $numero, $complemento, $bairro, $cidade, $uf, $observacao);
        $stmt->execute();
        $newId = (int)$db->insert_id;
        $stmt->close();

        $db->commit();
        return ['ok' => true, 'message' => 'Funcionário cadastrado com sucesso.', 'id' => $newId];
    } catch (Throwable $e) {
        $db->rollback();
        return ['ok' => false, 'message' => 'Falha ao salvar funcionário.', 'error' => $e->getMessage()];
    }
}

function delete_employee(mysqli $db, int $id): array
{
    if ($id <= 0) {
        return ['ok' => false, 'message' => 'ID inválido.'];
    }

    $db->begin_transaction();
    try {
        $stmtGet = $db->prepare('SELECT usuario_id FROM funcionarios WHERE id = ? LIMIT 1');
        $stmtGet->bind_param('i', $id);
        $stmtGet->execute();
        $res = $stmtGet->get_result();
        $row = $res->fetch_assoc();
        $stmtGet->close();

        if (!$row) {
            $db->rollback();
            return ['ok' => false, 'message' => 'Funcionário não encontrado.'];
        }

        $usuarioId = (int)$row['usuario_id'];

        $stmtDelFunc = $db->prepare('DELETE FROM funcionarios WHERE id = ?');
        $stmtDelFunc->bind_param('i', $id);
        $stmtDelFunc->execute();
        $stmtDelFunc->close();

        $stmtDelUser = $db->prepare('DELETE FROM usuarios WHERE id = ?');
        $stmtDelUser->bind_param('i', $usuarioId);
        $stmtDelUser->execute();
        $stmtDelUser->close();

        $db->commit();
        return ['ok' => true, 'message' => 'Funcionário removido com sucesso.'];
    } catch (Throwable $e) {
        $db->rollback();
        return ['ok' => false, 'message' => 'Falha ao remover funcionário.', 'error' => $e->getMessage()];
    }
}

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
$action = s($_GET['action'] ?? '');
$db = db_conn();

if ($method === 'GET') {
    if ($action === 'ping') {
        out_json(200, ['ok' => true, 'message' => 'API funcionários online']);
    }

    out_json(200, list_employees($db));
}

if ($method === 'POST') {
    $payload = body();
    $actionBody = s($payload['action'] ?? 'save');

    if ($actionBody === 'delete') {
        $result = delete_employee($db, (int)($payload['id'] ?? 0));
        out_json($result['ok'] ? 200 : 400, $result);
    }

    $result = save_employee($db, $payload);
    out_json($result['ok'] ? 200 : 400, $result);
}

out_json(405, ['ok' => false, 'message' => 'Método não suportado.']);
