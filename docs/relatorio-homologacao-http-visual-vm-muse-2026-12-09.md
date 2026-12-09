# Relatório de reconstrução e homologação HTTP/visual — VM Muse

**Data:** 09/12/2026  
**Repositório:** `Alex5762/academia-alunos-crud`  
**Base avaliada:** `main` — `c1c277c1e16f50aa6d9a19a6fa1301470567bc42`  
**Ambiente:** VM Muse descartável  
**Natureza da validação:** reconstrução do ambiente, inspeção estrutural, testes HTTP GET e inspeção visual da tela pública de login.

> Este registro consolida o relatório da sessão de homologação informado pelo responsável. Os resultados da VM e os resultados do GitHub Actions são evidências distintas. A VM é volátil; este documento preserva o histórico, não afirma que o ambiente ou o banco continuam disponíveis.

## 1. Resultado executivo

A reconstrução do ambiente descartável e a validação HTTP/visual limitada foram concluídas na mesma sessão, sem perda do ambiente durante a execução.

- Os 12/12 hashes de arquivos de referência conferiram com a árvore da `main` no SHA indicado.
- O schema e as migrations autorizadas foram aplicados no banco descartável.
- A inspeção estrutural final encontrou 15 tabelas, todas InnoDB, 118 colunas, 76 entradas de índice, 18 chaves estrangeiras, 4 constraints CHECK, 6 constraints UNIQUE e 11 triggers.
- Os 7/7 checks HTTP GET retornaram os resultados esperados.
- A tela pública de login foi inspecionada em viewport desktop e móvel; não foram observados erros de recursos nem overflow horizontal na viewport móvel testada.
- A cadeia de auditoria permaneceu íntegra.
- As duas revisões de vínculo legado permaneceram `PENDENTE_REVISAO`; não foram alteradas.

**Conclusão limitada:** não foram observados defeitos nos caminhos GET, assets públicos, HTML da tela de login e viewports efetivamente inspecionados. Esta sessão não equivale à homologação funcional autenticada nem ao aceite operacional do FitControl.

## 2. Ambiente reconstruído

| Componente | Versão/estado reportado |
|---|---|
| Sistema operacional | Ubuntu 24.04.5 LTS |
| PHP | 8.2.36 |
| MariaDB | 10.11.14 |
| Apache | 2.4.58 |
| Banco | `academia_alunos`, descartável e exclusivo da VM |

O projeto foi preparado novamente na VM e os 12/12 hashes de arquivos conferiram com a referência `c1c277c1e16f50aa6d9a19a6fa1301470567bc42`.

A conexão PDO foi confirmada pelo usuário dedicado `fitcontrol@127.0.0.1`. As permissões finais reportadas foram `USAGE` em `*.*` e privilégios no schema `academia_alunos`, sem privilégio global `CREATE`. A configuração local permaneceu fora do versionamento; nenhum segredo é reproduzido neste relatório.

## 3. Banco descartável e migrations

A sequência executada foi:

1. Criação do schema descartável e importação de `banco.sql`.
2. Aplicação das migrations `001` a `008` e `015`.
3. Aplicação da migration `009`.
4. Aplicação individual das migrations `010` a `013`.

Cada comando SQL terminou com código de saída zero, conforme o relatório da sessão. A migration `016_student_email_unique.sql` **não foi aplicada** e permaneceu fora do escopo.

### Estado estrutural final

| Item | Resultado reportado |
|---|---:|
| Tabelas | 15 |
| Colunas | 118 |
| Entradas de índice | 76 |
| Foreign keys | 18 |
| CHECK constraints | 4 |
| UNIQUE constraints | 6 |
| Triggers | 11 |
| Tabelas InnoDB | 15 de 15 |

A cadeia de auditoria foi inicializada e verificada como íntegra. O marco e o último hash conferiram.

### Dados fictícios e limites

Foram utilizados dois alunos fictícios e duas revisões legadas. Ao final:

| Entidade | Quantidade |
|---|---:|
| Usuários | 0 |
| Matrículas | 0 |
| Cobranças | 0 |
| Pagamentos | 0 |
| Revisões legadas | 2 |
| Revisões em `PENDENTE_REVISAO` | 2 |

Nenhuma matrícula, conta de usuário, cobrança ou pagamento foi criado. Nenhuma decisão sobre os vínculos legados foi registrada. Os dois registros continuaram pendentes.

## 4. Verificações HTTP

Foram executados somente métodos GET para verificar disponibilidade e proteção dos endpoints:

| Recurso | Resultado esperado | Resultado reportado |
|---|---|---|
| `login.php` | 200 | 200 |
| `financeiro.php` sem autenticação | 303 para `login.php` | 303 |
| `registrar-pagamento.php` via GET | 405, `Allow: POST` | 405 |
| `cancelar-cobranca.php` via GET | 405, `Allow: POST` | 405 |
| `finance.css` | 200 | 200 |
| `style.css` | 200 | 200 |
| `auth.css` | 200 | 200 |

**Resultado:** 7/7 checks GET conforme esperado.

O HTML público de login apresentou título, campos de e-mail e senha, formulário POST, viewport móvel e campo oculto de CSRF. O valor do token não foi registrado.

## 5. Inspeção visual

A tela pública de login foi capturada e inspecionada nos seguintes tamanhos:

- Desktop: 1366 × 768.
- Móvel: 390 × 844.

O relatório da sessão não apontou erros de carregamento de recursos nem overflow horizontal na viewport móvel. O CSS financeiro também recebeu revisão estática, com observação de grids fluidos, `clamp()`, `overflow-x: auto` e breakpoint para telas estreitas.

### Limitações da inspeção visual

A tela financeira autenticada não pôde ser renderizada porque o banco estava sem usuários (`usuarios = 0`) e a rota exige a permissão `finance.view`. A inspeção autenticada da tela de frequência/check-in e a reavaliação visual do filtro “Aplicar filtros” também não foram concluídas.

O teste HTTP utilizou o servidor PHP embutido em `127.0.0.1:8080`. O VirtualHost padrão do Apache continuou servindo apenas `/var/www/html`; a árvore do projeto não foi instalada no DocumentRoot do Apache. Portanto, esta sessão não comprova a publicação do FitControl por Apache nem uma configuração de produção.

## 6. Operações não executadas

Para manter o escopo controlado:

- Não foram enviados POSTs.
- Não houve tentativa de login.
- Nenhuma conta de teste ou administrador foi criada.
- Nenhum pagamento foi registrado ou cobrança cancelada.
- As revisões legadas 1 e 2 não foram alteradas.
- Os testes identificados como T1–T5 permaneceram pausados e não foram executados.
- A migration 016 não foi aplicada.
- Não houve homologação HTTPS/proxy real.
- Nenhum banco pessoal do notebook Windows foi acessado.

A ausência de usuário explica por que a inspeção autenticada não foi possível; não deve ser convertida em aprovação desses fluxos.

## 7. CI pós-merge da mesma base

A validação automatizada da `main` no SHA `c1c277c1e16f50aa6d9a19a6fa1301470567bc42` terminou depois da integração documental da PR #46:

- CI Foundation — run [#48370277327](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48370277327): **14/14 jobs aprovados**.
- Playwright E2E — run [#48370277255](https://github.com/Alex5762/academia-alunos-crud/actions/runs/48370277255): aprovado em Chromium, Firefox e WebKit.

Essas execuções utilizam bancos e serviços descartáveis próprios dos workflows. Não são a mesma execução da VM Muse nem substituem os limites descritos acima.

## 8. Pendências preservadas e próximos passos

1. Manter as duas revisões legadas como `PENDENTE_REVISAO` até que exista evidência confiável específica para cada aluno. A classificação `LEGADO_SEM_VIGENCIA` exige evidência e a regra de domínio também verifica a inexistência de matrícula LEGADO efetivamente vigente no instante da decisão.
2. Planejar separadamente a criação de uma conta de teste descartável, caso seja necessário validar telas autenticadas. Isso exige autorização explícita antes de qualquer escrita no banco.
3. Executar os cenários autenticados de financeiro e frequência apenas depois de confirmar novamente a identidade e o estado do banco descartável e obter autorização para as operações previstas.
4. Homologar Apache/VirtualHost e HTTPS/proxy real em ambiente correspondente, quando disponível.
5. Manter T1–T5 pausados até que seus passos e critérios estejam identificados e autorizados; este relatório não atribui significado novo a esses rótulos.

**Estado final desta sessão:** reconstrução, inspeção estrutural, checks HTTP GET e inspeção visual da tela pública de login concluídos no escopo relatado. Homologação autenticada, validação financeira funcional completa, testes T1–T5 e aceite operacional geral permanecem pendentes.
