# Bloco 04 — Frequência e check-in

**Estado atual (2026-12-07):** Bloco 04 integrado à `main` pela PR #31 (squash commit `811fae052bd7b5685db43ecc659f5d2e051ea9fa`). CI Foundation pós-merge #2046 (12/12 jobs) e Playwright E2E #92 (Chromium, Firefox e WebKit) concluídos com sucesso.  
**Branch de origem:** `feat/bloco-04-frequencia-main`  
**Commit homologado manualmente na VM:** `d8416a4548708c057874068a8ffd9db2e0e8cf3c`  
**Base integrada:** `main` no commit `811fae052bd7b5685db43ecc659f5d2e051ea9fa`.  
**Objetivo:** recuperar o módulo de frequência da PR histórica #1 de forma isolada, preservando a linha de base integrada dos Blocos 01–03.

## Escopo incluído nesta branch

- Migration 009: tabela `checkins`, FKs para aluno/matrícula/usuário, índices de consulta e chave única por aluno/data civil.
- Serviço `AttendanceCheckinService`: elegibilidade de aluno ativo, exatamente uma matrícula vigente, data civil `America/Sao_Paulo`, instante UTC, bloqueio transacional e auditoria SHA-256 na mesma transação.
- Endpoint POST protegido por autenticação, RBAC `attendance.register` e CSRF.
- Página `checkins.php`: indicadores de hoje/mês, registro manual, filtros de período/aluno e histórico.
- CSS isolado em `attendance.css`; o `style.css` existente não é substituído.
- Link condicional para frequência na navegação atual, conforme `attendance.view`.
- Testes automatizados de banco, domínio, concorrência e integração HTTP em ambientes descartáveis.

## Segurança e integridade

- O horário vem do servidor; o cliente não fornece data/hora de presença.
- A elegibilidade é reavaliada dentro da transação.
- A trava do aluno serializa check-ins concorrentes para o mesmo aluno.
- A chave única no banco é a última barreira contra duplicidade diária.
- O evento `checkin_registrado` e o check-in participam da mesma transação; falha na auditoria deve reverter a presença.
- Os testes e a homologação na VM usam somente banco descartável e dados fictícios.
- Nenhuma alteração foi feita no XAMPP ou em banco pessoal do Joseph.

## Preparação da suíte automatizada

O script `tests/prepare-attendance-test-database.sh` prepara um schema limpo e aplica a sequência de migrations 001–008, 015, 016 e 009, incluindo carga legada e inicialização da cadeia. Ele **não é script de atualização** e não deve ser executado sobre banco persistente.

A execução de homologação manual na VM Muse **não usou esse script**. Foi feita instalação limpa no banco descartável, com `banco.sql`, migrations 001–008, 015 e 009. A migration 016 **não foi aplicada** nesse banco.

## CI automatizada — HEAD `c25fe2cd69b6ed22d7515f47a986d9ee4e90b4dd`

Verificação atualizada em 2026-12-07:

- **FitControl Block 04 — Attendance**, execução #37: sucesso, 3/3 jobs. Inclui banco MariaDB 10.11, banco MySQL 8.0 e integração HTTP autenticada.
- **CI - Foundation authentication and security**, execução #2043: sucesso.
- **Playwright E2E**, execução #88: sucesso em Chromium, Firefox e WebKit; os cenários novos percorrem diretamente `checkins.php`, registro, histórico, indicadores, layout desktop/mobile e navegação por teclado no histórico.
- Artefato de capturas `fitcontrol-attendance-browser-evidence` gerado no run #88.

**Limite da evidência Playwright:** as capturas automatizadas foram revisadas quanto à estrutura, empilhamento mobile e ausência aparente de sobreposição. Isso não substitui inspeção humana detalhada de legibilidade, hierarquia visual e uso interativo em navegador real.

## Homologação na VM Muse — 2026-12-07

**Ambiente:** Ubuntu 24.04.5 LTS, PHP 8.2.36, MariaDB 10.11.14 e Apache 2.4.58. O código da aplicação foi servido pelo servidor embutido do PHP em `127.0.0.1:8080`; o Apache estava no ar, mas servia o docroot padrão, não a árvore do projeto. Nenhuma porta pública ou túnel foi usado.

**Banco:** `academia_alunos`, descartável, criado na VM e com isolamento validado. A instalação foi feita com `banco.sql`, migrations 001–008, 015 e 009. A 009 foi inspecionada antes da aplicação. A migration 016 não foi aplicada. O schema terminou com 13 tabelas, todas InnoDB; a tabela `checkins` tinha a UNIQUE `uq_checkins_aluno_data_local`, três índices e três FKs. A cadeia de auditoria permaneceu íntegra.

**Método:** fluxos HTTP foram percorridos com `curl`, preservando cookies de sessão e tokens CSRF e seguindo redirects. Isso valida respostas, rotas e persistência; não equivale a renderização visual por navegador.

### Resultado da homologação HTTP/manual

| Métrica | Resultado |
|---|---:|
| Itens do checklist | 26 |
| Aprovados | 20 |
| Reprovados | 0 |
| Pendentes | 6 |
| Requisições HTTP | 80 |
| Respostas 500 | 0 |
| Links internos verificados | 7/7 com HTTP 200 |
| Eventos de auditoria ao final | 19, cadeia íntegra |

**Cenários aprovados:**

- Tela `checkins.php` retorna HTTP 200 para administrador e operador; usuário anônimo é redirecionado ao login.
- Registro de check-in pelo administrador e pelo operador, com persistência e evento de auditoria.
- Aluno inexistente e aluno inativo são rejeitados; ausência de matrícula vigente impede a elegibilidade.
- Duplicidade é rejeitada na aplicação com mensagem clara e diretamente no banco pela UNIQUE `uq_checkins_aluno_data_local`.
- Histórico confere com as linhas do banco; conversão de UTC para `America/Sao_Paulo` foi verificada.
- Filtros por período e aluno funcionam; entradas inválidas retornam HTTP 400.
- POST anônimo redireciona para login; GET no endpoint POST retorna 405; CSRF ausente ou inválido retorna 403.
- Nenhum erro PHP visível nas respostas, nenhum HTTP 500 e nenhum erro inesperado nos logs durante os testes.
- A cadeia de auditoria terminou íntegra, com 19 eventos.

### Pendências e limites da homologação manual

1. **Inspeção visual desktop:** pendente. O teste usou `curl`; não houve navegador renderizando pixels/layout.
2. **Inspeção visual mobile:** pendente. O User-Agent mobile e os assets/viewport foram conferidos por HTTP, mas não houve renderização real em dispositivo/navegador.
3. **Legibilidade e hierarquia visual:** pendente pela mesma limitação.
4. **Erros JavaScript em execução:** pendente; não houve navegador executando o JavaScript da página.
5. **Usuário sem `attendance.view` e usuário sem `attendance.register`:** dois casos pendentes, pois a matriz RBAC atual concede ambas as permissões a ADMINISTRADOR, GESTOR e OPERADOR. Não existe perfil legítimo atual sem essas permissões; é uma limitação do desenho atual, não defeito funcional demonstrado.
6. **Perfil GESTOR via HTTP:** pendente. A matriz concede as mesmas permissões de frequência que ao OPERADOR, mas não houve login HTTP como GESTOR nesta rodada.

A homologação manual na VM confirma os fluxos HTTP e persistência verificados naquele ambiente. A integração HTTP automatizada posterior também validou o perfil GESTOR em banco descartável de CI. Isso não permite declarar a interface visual completamente homologada.

## Inspeção das capturas Playwright — run #88

As seis capturas desktop/mobile dos três engines foram abertas e inspecionadas. A estrutura dos cartões, o empilhamento mobile e a ausência aparente de sobreposição estão adequados. Foi observado que o botão “Aplicar filtros” quebra o texto em duas linhas no desktop; é um detalhe de acabamento, sem evidência de bloqueio funcional. A tabela mantém rolagem horizontal interna em telas estreitas. Esta revisão de capturas não equivale à inspeção manual em navegador real/dispositivo.

## Atualização — correção visual e validação pré-merge (2026-12-07)

- Commit `20a6842833795988e5fc326f7343ea64d9f4e575` (`fix: manter botão de filtros em uma linha no desktop`).
- Em `attendance.css`, `.attendance-filter-actions` passou a ocupar todas as colunas do grid (`grid-column: 1 / -1`) e o botão recebeu `white-space: nowrap`.
- A correção não altera PHP, filtros, persistência, permissões ou migrations.
- CI do Bloco 04 #39 (push) e #40 (pull request): sucesso, 3/3 jobs cada.
- CI Foundation #2044: sucesso, 12/12 jobs.
- Playwright E2E #90: sucesso em Chromium, Firefox e WebKit.
- As seis capturas do run #90 foram geradas e inspecionadas. Em desktop, o botão “Aplicar filtros” aparece em uma linha nos três engines; em mobile permanece legível e em uma linha. A tabela mantém rolagem interna em telas estreitas.
- Artefato atualizado: [fitcontrol-attendance-browser-evidence — run #90](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47914637028/artifacts/16101353068).

### Pendências antes do aceite final

- [x] Inspeção visual desktop/mobile em navegador real via Playwright, incluindo legibilidade, responsividade e console JavaScript sem erros.
- [x] Testar os perfis ADMINISTRADOR e GESTOR por HTTP em banco descartável no CI.
- Manter documentado que testes negativos de permissões não são alcançáveis com a matriz de perfis atual; qualquer novo perfil ou mudança de autorização é decisão de produto.
- Fazer revisão final do diff e dos checks após as atualizações documentais.
- Não aplicar migration 009 em banco persistente sem backup verificável, inventário de schema/engine/índices e autorização explícita.
- [x] PR #31 integrada após autorização explícita; squash merge confirmado em `811fae0`.

## Limites

Este incremento é check-in manual; não inclui leitor biométrico, QR code, catraca, geolocalização, controle de acesso físico ou sincronização offline. A integração do Bloco 04 nesta PR não declara os Blocos 05–07 integrados. A PR histórica #1 permanece sem merge.

A homologação na VM não prova compatibilidade com o XAMPP do Joseph nem com MariaDB 10.4.32. O estado do banco local dele continua desconhecido e deve ser inspecionado na própria máquina, com backup verificável antes de qualquer alteração.


## Registro histórico da inspeção visual anterior

A inspeção da seção 14 identificou quebra do texto do botão “Aplicar filtros” no desktop. O defeito foi corrigido no commit `20a6842` e revalidado no Playwright E2E #90, com capturas desktop dos três engines confirmando o texto em uma linha. O registro original foi mantido para rastreabilidade.


## Pós-merge — 2026-12-07

- PR #31 integrada à `main` por squash no commit `811fae052bd7b5685db43ecc659f5d2e051ea9fa`.
- CI Foundation pós-merge #2046: sucesso, 12/12 jobs.
- Playwright E2E pós-merge #92: sucesso em Chromium, Firefox e WebKit; etapa de execução E2E e publicação das capturas concluídas.
- Evidências: [Foundation #2046](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47918026770) · [Playwright #92](https://github.com/Alex5762/academia-alunos-crud/actions/runs/47918026465).
- O Bloco 04 está integrado e validado automaticamente. A integração não aplica migration 009 ao banco pessoal nem substitui a homologação operacional do ambiente de destino.
