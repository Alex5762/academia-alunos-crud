<?php
require_once __DIR__ . '/funcoes.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    http_response_code(405);
    header('Allow: POST');
    exit('Use o formulário para salvar um aluno.');
}

validarToken();
require_once __DIR__ . '/conexao.php';
$usuario = exigirAutenticacao($pdo);
$idRecebidoParaPermissao = $_POST['id'] ?? '';
exigirPermissao(
    $usuario,
    $idRecebidoParaPermissao === '' ? 'students.create' : 'students.update'
);
$contextoLista = obterContextoListaAlunos($_POST);

// Aceita somente textos nos campos esperados.
$dados = [];
foreach (['id', 'nome', 'telefone', 'email', 'plano'] as $campo) {
    $valor = $_POST[$campo] ?? '';
    if (!is_string($valor)) {
        http_response_code(400);
        exit('Dados inválidos. Volte à lista.');
    }
    $dados[$campo] = trim($valor);
}

$id = $dados['id'] === '' ? null : validarId($dados['id']);
if ($id === false) {
    http_response_code(400);
    exit('ID inválido. Volte à lista.');
}

if ($id !== null) {
    buscarAluno($pdo, $id); // Confere se o aluno ainda existe.
}

$erros = [];
$tamanhoNome = preg_match_all('/./us', $dados['nome']);
if ($tamanhoNome === false || $tamanhoNome < 1 || $tamanhoNome > 100) {
    $erros[] = 'Informe um nome com 1 a 100 caracteres.';
}

// Aceita números brasileiros com DDD, com ou sem +55 e caracteres de formatação.
$telefoneTemFormatoValido = preg_match('/^\+?[0-9\s().-]+$/u', $dados['telefone']) === 1;
$digitosTelefone = preg_replace('/\D+/', '', $dados['telefone']);
$quantidadeDigitosTelefone = strlen($digitosTelefone);
if (
    !$telefoneTemFormatoValido ||
    $quantidadeDigitosTelefone < 10 ||
    $quantidadeDigitosTelefone > 13 ||
    strlen($dados['telefone']) > 20
) {
    $erros[] = 'Informe um telefone com DDD e 10 a 13 dígitos, usando apenas números e caracteres de formatação.';
}

if (!filter_var($dados['email'], FILTER_VALIDATE_EMAIL) || strlen($dados['email']) > 150) {
    $erros[] = 'Informe um e-mail válido com até 150 caracteres.';
} else {
    // A collation utf8mb4_unicode_ci torna a comparação insensível a caixa.
    // Na edição, excluímos o próprio aluno da busca por duplicidade.
    $sqlEmail = 'SELECT id FROM alunos WHERE email = :email';
    $parametrosEmail = ['email' => $dados['email']];
    if ($id !== null) {
        $sqlEmail .= ' AND id <> :id';
        $parametrosEmail['id'] = $id;
    }
    $sqlEmail .= ' LIMIT 1';
    $consultaEmail = $pdo->prepare($sqlEmail);
    $consultaEmail->execute($parametrosEmail);
    if ($consultaEmail->fetchColumn() !== false) {
        $erros[] = 'Este e-mail já está cadastrado para outro aluno.';
    }
}

$planosPermitidos = ['Mensal', 'Trimestral', 'Semestral', 'Anual'];
if (!in_array($dados['plano'], $planosPermitidos, true)) {
    $erros[] = 'Selecione um plano válido.';
}

if (count($erros) > 0) {
    $_SESSION['erros'] = $erros;
    $_SESSION['dados'] = $dados;
    $destino = urlCadastroAluno($id === null ? null : (int) $id, $contextoLista);
    redirecionar($destino);
}

try {
    $parametros = [
        'nome' => $dados['nome'],
        'telefone' => $dados['telefone'],
        'email' => $dados['email'],
        'plano' => $dados['plano']
    ];

    if ($id === null) {
        $sql = 'INSERT INTO alunos (nome, telefone, email, plano)
                VALUES (:nome, :telefone, :email, :plano)';
        $mensagem = 'Aluno cadastrado com sucesso!';
    } else {
        $sql = 'UPDATE alunos SET nome = :nome, telefone = :telefone,
                email = :email, plano = :plano WHERE id = :id';
        $parametros['id'] = $id;
        $mensagem = 'Aluno atualizado com sucesso!';
    }

    $pdo->beginTransaction();
    $comando = $pdo->prepare($sql);
    $comando->execute($parametros);

    $alunoIdAuditoria = $id === null ? (int) $pdo->lastInsertId() : (int) $id;
    registrarAuditoria(
        $pdo,
        (int) $usuario['id'],
        $id === null ? 'aluno_criado' : 'aluno_editado',
        'alunos',
        $alunoIdAuditoria
    );
    $pdo->commit();
} catch (Throwable $erro) {
    if ($pdo->inTransaction()) {
        $pdo->rollBack();
    }
    $detalheErro = $erro instanceof PDOException
        ? (string) ($erro->errorInfo[2] ?? $erro->getMessage())
        : '';
    $duplicidadeEmail = $erro instanceof PDOException
        && (int) ($erro->errorInfo[1] ?? 0) === 1062
        && str_contains($detalheErro, 'uq_alunos_email');
    if ($duplicidadeEmail) {
        $_SESSION['erros'] = ['Este e-mail já está cadastrado para outro aluno.'];
        $_SESSION['dados'] = $dados;
        redirecionar(urlCadastroAluno($id === null ? null : (int) $id, $contextoLista));
    }
    error_log($erro->getMessage());
    http_response_code(500);
    exit('Não foi possível salvar. Consulte o registro de erros do Apache.');
}

unset($_SESSION['erros'], $_SESSION['dados']);
$_SESSION['mensagem'] = $mensagem;
// Volta à mesma pesquisa e ao mesmo filtro sem repetir o INSERT/UPDATE.
redirecionar(urlListaAlunos($contextoLista));
