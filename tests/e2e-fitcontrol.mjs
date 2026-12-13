import { chromium, firefox, webkit } from "playwright";
import { mkdir } from "node:fs/promises";
import { randomBytes } from "node:crypto";

const baseUrl = process.env.BASE_URL ?? "http://127.0.0.1:8080";
const temporaryPassword = process.env.FITCONTROL_TEST_PASSWORD;
const permanentPassword = randomBytes(32).toString("hex");

if (!temporaryPassword) {
  throw new Error("FITCONTROL_TEST_PASSWORD ausente: execute o provisionamento antes do E2E.");
}

const engines = [
  { name: "Chromium", type: chromium, slug: "chromium" },
  { name: "Firefox", type: firefox, slug: "firefox" },
  { name: "WebKit", type: webkit, slug: "webkit" },
];

function ensure(condition, message) {
  if (!condition) throw new Error(message);
}

async function login(page, password, engineName) {
  const response = await page.goto(baseUrl + "/login.php", { waitUntil: "domcontentloaded" });
  ensure(response?.ok(), engineName + ": a tela de login não abriu.");
  await page.getByLabel("E-mail").fill("provision-ci@example.test");
  await page.getByLabel("Senha").fill(password);
  await page.getByRole("button", { name: "Entrar no painel" }).click();
}

async function logout(page, engineName) {
  await page.getByRole("button", { name: "Sair" }).click();
  await page.getByRole("heading", { name: "Bem-vindo de volta" }).waitFor({ timeout: 10000 });
  ensure(new URL(page.url()).pathname.endsWith("/login.php"), engineName + ": logout não retornou ao login.");
}

async function filterStudents(page, search, status) {
  await page.locator("#busca").fill(search);
  await page.locator("#status").selectOption(status);

  const expected = new URLSearchParams({ busca: search, status }).toString();
  console.log(
    page.context().browser()?.browserType().name() +
      ": iniciando filtro " + JSON.stringify({ search, status, url: page.url() }),
  );

  // O filtro é server-side (GET). Aguarda a URL correspondente antes de
  // consultar a tabela, evitando ler o HTML anterior em engines mais lentos.
  try {
    await Promise.all([
      page.waitForURL((url) =>
        url.pathname.endsWith("/index.php") &&
        url.searchParams.get("busca") === search &&
        url.searchParams.get("status") === status,
        { waitUntil: "domcontentloaded", timeout: 10000 },
      ),
      page.getByRole("button", { name: "Aplicar filtros" }).click(),
    ]);
  } catch (error) {
    const diagnostics = await page.evaluate(() => {
      const form = document.querySelector('form[aria-label="Pesquisar e filtrar alunos"]');
      return {
        url: location.href,
        formAction: form?.getAttribute("action") ?? null,
        formMethod: form?.getAttribute("method") ?? null,
        search: document.querySelector("#busca")?.value ?? null,
        status: document.querySelector("#status")?.value ?? null,
        submitButtons: form?.querySelectorAll('button[type="submit"]').length ?? 0,
        readyState: document.readyState,
      };
    }).catch(() => ({ url: page.url(), evaluationFailed: true }));

    console.error(
      "Falha ao aplicar filtro " + JSON.stringify({ search, status, expected, diagnostics }),
    );
    throw error;
  }

  ensure(
    await page.locator("#busca").inputValue() === search &&
    await page.locator("#status").inputValue() === status,
    "O formulário não preservou os filtros após a navegação.",
  );
}

async function assertNoGlobalOverflow(page, engineName, widthLabel) {
  const dimensions = await page.evaluate(() => ({
    viewport: document.documentElement.clientWidth,
    content: document.documentElement.scrollWidth,
  }));
  ensure(
    dimensions.content <= dimensions.viewport,
    engineName + ": overflow horizontal global em " + widthLabel +
      " (" + dimensions.content + "px > " + dimensions.viewport + "px).",
  );
}

let activePassword = temporaryPassword;
let firstBrowser = true;

for (const engine of engines) {
  const browser = await engine.type.launch({ headless: true });
  const context = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const page = await context.newPage();
  const pageErrors = [];
  page.on("pageerror", (error) => pageErrors.push(error.message));

  try {
    // Acesso anônimo a rota protegida.

    await page.goto(baseUrl + "/index.php", { waitUntil: "domcontentloaded" });
    await page.getByRole("heading", { name: "Bem-vindo de volta" }).waitFor();
    ensure(new URL(page.url()).pathname.endsWith("/login.php"), engine.name + ": rota protegida não redirecionou.");

    await login(page, activePassword, engine.name);

    if (firstBrowser) {
      await page.getByRole("heading", { name: "Crie sua senha pessoal" }).waitFor({ timeout: 15000 });
      await page.getByLabel("Senha temporária").fill(temporaryPassword);
      await page.getByLabel("Nova senha", { exact: true }).fill(permanentPassword);
      await page.getByLabel("Confirme a nova senha").fill(permanentPassword);
      await page.getByRole("button", { name: "Salvar nova senha" }).click();
      activePassword = permanentPassword;
      firstBrowser = false;
    }

    await page.getByRole("heading", { name: "Cadastro de alunos" }).waitFor({ timeout: 15000 });
    await logout(page, engine.name);
    await login(page, activePassword, engine.name);
    await page.getByRole("heading", { name: "Cadastro de alunos" }).waitFor({ timeout: 15000 });

    const studentName = "Aluno Playwright " + engine.name;
    const editedName = studentName + " Editado";
    const studentEmail = "playwright-" + engine.slug + "@example.test";

    // Create.
    await page.getByRole("link", { name: "Cadastrar aluno" }).click();
    await page.getByRole("heading", { name: "Cadastrar aluno" }).waitFor();
    await page.locator("#nome").fill(studentName);
    await page.locator("#telefone").fill("21987654321");
    await page.locator("#email").fill(studentEmail);
    await page.locator("#plano").selectOption("Mensal");

    const nameRequired = await page.locator("#nome").evaluate((element) => {
      const previous = element.value;
      element.value = "";
      const invalidWhenEmpty = !element.checkValidity();
      element.value = previous;
      return element.required && invalidWhenEmpty;
    });
    ensure(nameRequired, engine.name + ": validação nativa do campo Nome não está ativa.");

    await page.getByRole("button", { name: "Salvar aluno" }).click();
    await page.getByRole("status").filter({ hasText: "Aluno cadastrado com sucesso!" }).waitFor();

    let row = page.locator("tbody tr").filter({ hasText: studentEmail });
    ensure(await row.count() === 1, engine.name + ": aluno cadastrado não apareceu exatamente uma vez.");

    // Search and empty state.
    await filterStudents(page, studentEmail, "ativos");
    row = page.locator("tbody tr").filter({ hasText: studentEmail });
    ensure(await row.count() === 1, engine.name + ": filtro não encontrou o aluno cadastrado.");

    await filterStudents(page, "playwright-sem-resultado-987654", "ativos");
    await page.getByRole("status").filter({
      hasText: "Nenhum aluno encontrado com os filtros atuais.",
    }).waitFor();

    // Edit.
    await filterStudents(page, studentEmail, "ativos");
    row = page.locator("tbody tr").filter({ hasText: studentEmail });
    await row.getByRole("link", { name: "Editar" }).click();
    await page.getByRole("heading", { name: "Editar aluno" }).waitFor();
    await page.locator("#nome").fill(editedName);
    await page.getByRole("button", { name: "Salvar aluno" }).click();
    await page.getByRole("status").filter({ hasText: "Aluno atualizado com sucesso!" }).waitFor();
    row = page.locator("tbody tr").filter({ hasText: studentEmail });
    ensure(await row.count() === 1, engine.name + ": aluno editado não foi encontrado.");
    await row.getByText(editedName, { exact: true }).waitFor();

    // Logical deactivate and reactivate.
    await row.getByRole("button", { name: "Inativar" }).click();
    await page.getByRole("status").filter({ hasText: "Aluno inativado com sucesso." }).waitFor();
    ensure(
      await page.locator("tbody tr").filter({ hasText: studentEmail }).count() === 0,
      engine.name + ": aluno inativo continuou na listagem ativa.",
    );

    await filterStudents(page, studentEmail, "inativos");
    row = page.locator("tbody tr").filter({ hasText: studentEmail });
    ensure(await row.count() === 1, engine.name + ": aluno inativo não apareceu no filtro.");
    await row.getByRole("button", { name: "Reativar" }).click();
    await page.getByRole("status").filter({ hasText: "Aluno reativado com sucesso." }).waitFor();

    await filterStudents(page, studentEmail, "ativos");
    row = page.locator("tbody tr").filter({ hasText: studentEmail });
    ensure(await row.count() === 1, engine.name + ": aluno reativado não voltou à lista de ativos.");


    // Bloco 03 — criar e ativar plano pela interface.
    const planName = "Plano Playwright " + engine.slug;
    await page.goto(baseUrl + "/planos.php", { waitUntil: "domcontentloaded" });
    await page.getByRole("heading", { name: "Planos", exact: true }).waitFor({ timeout: 15000 });
    const planForm = page.locator("form.plan-form");
    await planForm.locator('input[name="nome"]').fill(planName);
    await planForm.locator('input[name="descricao"]').fill("Fixture E2E descartável do Bloco 03");
    await planForm.locator('input[name="duracao_valor"]').fill("1");
    await planForm.locator('select[name="duracao_unidade"]').selectOption("MES");
    await planForm.locator('input[name="valor_atual"]').fill("149,90");
    await planForm.getByRole("button", { name: "Salvar rascunho" }).click();
    await page.getByRole("status").filter({ hasText: "Rascunho de plano criado com sucesso." }).waitFor();

    let planRow = page.locator("tbody tr").filter({ hasText: planName });
    ensure(await planRow.count() === 1, engine.name + ": plano criado não apareceu exatamente uma vez.");
    await planRow.getByRole("button", { name: "Ativar" }).click();
    await page.getByRole("status").filter({
      hasText: "Plano ativado e disponível para novas matrículas.",
    }).waitFor();
    planRow = page.locator("tbody tr").filter({ hasText: planName });
    await planRow.getByText("Ativo", { exact: true }).waitFor();

    // Bloco 03 — contratar e cancelar a matrícula pela interface.
    await page.goto(baseUrl + "/planos.php?nova_matricula=1", { waitUntil: "domcontentloaded" });
    await page.getByRole("heading", { name: "Nova matrícula" }).waitFor({ timeout: 15000 });
    const studentOption = page.locator("#matricula-aluno option").filter({ hasText: editedName });
    ensure(await studentOption.count() === 1, engine.name + ": aluno ativo não apareceu no seletor de matrícula.");
    const enrollmentStudentId = await studentOption.getAttribute("value");
    ensure(Boolean(enrollmentStudentId), engine.name + ": opção do aluno não possui identificador.");
    await page.locator("#matricula-aluno").selectOption(enrollmentStudentId);

    const planOption = page.locator("#matricula-plano option").filter({ hasText: planName });
    ensure(await planOption.count() === 1, engine.name + ": plano ativo não apareceu no seletor de matrícula.");
    const enrollmentPlanId = await planOption.getAttribute("value");
    ensure(Boolean(enrollmentPlanId), engine.name + ": opção do plano não possui identificador.");
    await page.locator("#matricula-plano").selectOption(enrollmentPlanId);

    const minimumStartDate = await page.locator("#matricula-data-inicio").getAttribute("min");
    ensure(Boolean(minimumStartDate), engine.name + ": data mínima da matrícula não foi informada.");
    const [minimumYear, minimumMonth, minimumDay] = minimumStartDate.split("-").map(Number);
    const futureStartDate = new Date(Date.UTC(minimumYear, minimumMonth - 1, minimumDay + 1))
      .toISOString().slice(0, 10);
    await page.locator("#matricula-data-inicio").fill(futureStartDate);
    await page.locator("#matricula-hora-inicio").fill("09:00");
    await page.getByRole("button", { name: "Confirmar matrícula" }).click();
    await page.getByRole("heading", { name: editedName, exact: true }).waitFor({ timeout: 15000 });
    await page.getByRole("status").filter({ hasText: "Matrícula #" }).waitFor();
    const cancellationForm = page.locator("form.enrollment-cancel-form");
    ensure(await cancellationForm.count() === 1, engine.name + ": formulário da matrícula agendada não apareceu.");
    await cancellationForm.locator('input[name="motivo_cancelamento"]').fill("Cancelamento E2E do Bloco 03");
    await cancellationForm.getByRole("button", { name: "Cancelar matrícula" }).click();
    await page.getByRole("status").filter({
      hasText: "Matrícula cancelada com sucesso. O histórico original foi preservado.",
    }).waitFor();
    await page.getByText(/Cancelada em/).waitFor();

    // Bloco 04 — criar uma matrícula vigente iniciando no instante atual.
    await page.goto(baseUrl + "/planos.php?nova_matricula=1", { waitUntil: "domcontentloaded" });
    await page.getByRole("heading", { name: "Nova matrícula" }).waitFor({ timeout: 15000 });
    await page.locator("#matricula-aluno").selectOption(enrollmentStudentId);
    await page.locator("#matricula-plano").selectOption(enrollmentPlanId);
    const todayStartDate = await page.locator("#matricula-data-inicio").getAttribute("min");
    ensure(Boolean(todayStartDate), engine.name + ": data mínima para matrícula vigente não foi informada.");
    await page.locator("#matricula-data-inicio").fill(todayStartDate);
    await page.locator("#matricula-hora-inicio").fill("");
    await page.getByRole("button", { name: "Confirmar matrícula" }).click();
    await page.getByRole("heading", { name: editedName, exact: true }).waitFor({ timeout: 15000 });
    await page.getByRole("status").filter({ hasText: "Matrícula #" }).waitFor();

    // Bloco 04 — validar a tela de frequência no navegador real.
    const attendanceResponse = await page.goto(baseUrl + "/checkins.php", { waitUntil: "domcontentloaded" });
    ensure(attendanceResponse?.ok(), engine.name + ": tela de frequência não abriu.");
    await page.getByRole("heading", { name: "Frequência", exact: true }).waitFor();
    await page.getByRole("heading", { name: "Registrar entrada" }).waitFor();
    await page.getByRole("heading", { name: "Histórico de presenças" }).waitFor();
    const attendanceOption = page.locator("#checkin-aluno option").filter({ hasText: editedName });
    ensure(await attendanceOption.count() === 1, engine.name + ": aluno com matrícula vigente não apareceu no seletor de frequência.");
    await page.locator("#checkin-aluno").selectOption(enrollmentStudentId);
    await page.getByRole("button", { name: "Confirmar check-in" }).click();
    await page.getByRole("status").filter({ hasText: "Check-in #" }).waitFor();
    const attendanceRow = page.locator(".attendance-table-wrap tbody tr").filter({ hasText: editedName });
    ensure(await attendanceRow.count() === 1, engine.name + ": check-in não apareceu exatamente uma vez no histórico.");
    const attendanceCounters = await page.locator(".attendance-stat strong").allTextContents();
    ensure(attendanceCounters.length === 2 && attendanceCounters.every((value) => Number(value) >= 1),
      engine.name + ": indicadores de hoje/mês não refletiram o check-in.");
    ensure(await page.locator('link[rel="stylesheet"][href="attendance.css"]').count() === 1,
      engine.name + ": CSS isolado de frequência não foi carregado.");
    const attendanceCss = await page.locator(".attendance-table-wrap").evaluate((element) => ({
      overflowX: getComputedStyle(element).overflowX,
      clientWidth: element.clientWidth,
      scrollWidth: element.scrollWidth,
    }));
    ensure(attendanceCss.overflowX === "auto" || attendanceCss.overflowX === "scroll",
      engine.name + ": histórico não possui rolagem horizontal interna.");
    await page.getByText("Em telas estreitas, deslize a tabela horizontalmente para consultar todas as colunas.").waitFor();
    const attendanceRegion = page.getByRole("region", {
      name: "Histórico de check-ins. Use as setas esquerda e direita para rolar horizontalmente.",
      exact: true,
    });
    ensure(await attendanceRegion.count() === 1, engine.name + ": região acessível do histórico ausente.");
    ensure(pageErrors.length === 0, engine.name + ": erros JavaScript na tela de frequência: " + pageErrors.join(" | "));

    await mkdir("test-results", { recursive: true });
    await page.screenshot({ path: "test-results/attendance-" + engine.slug + "-desktop.png", fullPage: true });
    await page.setViewportSize({ width: 390, height: 844 });
    await assertNoGlobalOverflow(page, engine.name, "frequência mobile 390px");
    const mobileAttendanceRegion = page.getByRole("region", {
      name: "Histórico de check-ins. Use as setas esquerda e direita para rolar horizontalmente.",
      exact: true,
    });
    const mobileAttendanceMetrics = await mobileAttendanceRegion.evaluate((element) => ({
      clientWidth: element.clientWidth,
      scrollWidth: element.scrollWidth,
    }));
    ensure(mobileAttendanceMetrics.scrollWidth > mobileAttendanceMetrics.clientWidth,
      engine.name + ": histórico mobile não tem conteúdo horizontal excedente para testar teclado.");
    const initialAttendanceScroll = await mobileAttendanceRegion.evaluate((element) => element.scrollLeft);
    await mobileAttendanceRegion.focus();
    await page.keyboard.press("ArrowRight");
    const rightAttendanceScroll = await mobileAttendanceRegion.evaluate((element) => element.scrollLeft);
    ensure(rightAttendanceScroll > initialAttendanceScroll,
      engine.name + ": seta direita não percorre as colunas do histórico em mobile.");
    await page.keyboard.press("ArrowLeft");
    ensure(await mobileAttendanceRegion.evaluate((element) => element.scrollLeft) === 0,
      engine.name + ": seta esquerda não retorna ao início do histórico mobile.");
    const mobileAttendanceWidth = await page.locator(".attendance-table-wrap").evaluate((element) => ({
      clientWidth: element.clientWidth,
      scrollWidth: element.scrollWidth,
      overflowX: getComputedStyle(element).overflowX,
    }));
    ensure(mobileAttendanceWidth.scrollWidth >= mobileAttendanceWidth.clientWidth,
      engine.name + ": histórico mobile não manteve área rolável.");
    await page.screenshot({ path: "test-results/attendance-" + engine.slug + "-mobile.png", fullPage: true });
    await page.setViewportSize({ width: 320, height: 780 });
    await assertNoGlobalOverflow(page, engine.name, "frequência mobile estreito 320px");
    console.log(engine.name + ": OK — Bloco 04: matrícula vigente, registro de check-in, histórico, indicadores e layout desktop/mobile.");

    // Bloco 05 — validar a interface financeira, os formulários disponíveis e o layout responsivo.
    const financeEndDate = new Date(Date.UTC(
      Number(todayStartDate.slice(0, 4)),
      Number(todayStartDate.slice(5, 7)) - 1,
      Number(todayStartDate.slice(8, 10)) + 300,
    )).toISOString().slice(0, 10);
    const financeResponse = await page.goto(
      baseUrl + "/financeiro.php?inicio=" + todayStartDate + "&fim=" + financeEndDate,
      { waitUntil: "domcontentloaded" },
    );
    ensure(financeResponse?.ok(), engine.name + ": tela financeira não abriu.");
    await page.getByRole("heading", { name: "Financeiro", exact: true }).waitFor();
    await page.getByText("Recebido no período", { exact: true }).waitFor();
    await page.getByText("Saldo cobrável total", { exact: true }).waitFor();
    await page.getByRole("heading", { name: "Cobranças", exact: true }).waitFor();
    ensure(await page.locator(".finance-charge").count() >= 1,
      engine.name + ": cobranças das matrículas E2E não apareceram.");
    ensure(await page.locator(".finance-action").filter({ hasText: "Registrar pagamento" }).count() >= 1,
      engine.name + ": formulário de pagamento não apareceu para matrícula ativa.");
    ensure(await page.locator(".finance-action").filter({ hasText: "Cancelar cobrança sem pagamentos" }).count() >= 1,
      engine.name + ": ação de cancelamento não apareceu para matrícula cancelada sem pagamentos.");

    // Executar o registro de pagamento pela interface, não apenas conferir o formulário.
    const paymentAction = page.locator(".finance-charge")
      .filter({ hasText: editedName })
      .locator(".finance-action")
      .filter({ hasText: "Registrar pagamento" })
      .first();
    ensure(await paymentAction.count() === 1,
      engine.name + ": cobrança ativa do aluno E2E não possui ação de pagamento única.");
    const paymentChargeLabel = await paymentAction.locator("xpath=ancestor::article[contains(@class,'finance-charge')]")
      .locator(".finance-charge-id").innerText();
    const paymentChargeMatch = paymentChargeLabel.match(/Cobrança #(\d+)/);
    ensure(Boolean(paymentChargeMatch), engine.name + ": identificador da cobrança de pagamento não foi encontrado.");
    const paymentChargeId = paymentChargeMatch[1];
    await paymentAction.locator("summary").click();
    const paymentForm = paymentAction.locator("form.finance-payment-form");
    await paymentForm.locator('input[name="valor"]').fill("1.00");
    await paymentForm.locator('select[name="forma_pagamento"]').selectOption("PIX");
    await paymentForm.locator('input[name="data_pagamento"]').fill(todayStartDate);
    await paymentForm.locator('input[name="observacao"]').fill("Pagamento E2E do Bloco 05");
    await paymentForm.getByRole("button", { name: "Confirmar pagamento" }).click();
    await page.getByRole("status").filter({ hasText: /Pagamento #\d+ registrado com sucesso/ }).waitFor();

    await page.goto(
      baseUrl + "/financeiro.php?inicio=" + todayStartDate + "&fim=" + financeEndDate,
      { waitUntil: "domcontentloaded" },
    );
    const paidCharge = page.locator(".finance-charge").filter({ hasText: "Cobrança #" + paymentChargeId });
    ensure(await paidCharge.count() === 1, engine.name + ": cobrança paga não foi encontrada após o envio pelo navegador.");
    const paymentHistory = paidCharge.locator(".finance-history");
    ensure(await paymentHistory.count() === 1, engine.name + ": histórico do pagamento não foi renderizado.");
    await paymentHistory.locator("summary").click();
    await paymentHistory.getByText("PIX", { exact: true }).waitFor();
    await paymentHistory.getByText("Pagamento E2E do Bloco 05", { exact: true }).waitFor();

    // Executar também o cancelamento de uma cobrança elegível sem pagamentos.
    const cancelAction = page.locator(".finance-charge")
      .filter({ hasText: editedName })
      .locator(".finance-action")
      .filter({ hasText: "Cancelar cobrança sem pagamentos" })
      .first();
    ensure(await cancelAction.count() === 1,
      engine.name + ": cobrança da matrícula cancelada não possui ação de cancelamento única.");
    const cancelChargeLabel = await cancelAction.locator("xpath=ancestor::article[contains(@class,'finance-charge')]")
      .locator(".finance-charge-id").innerText();
    const cancelChargeMatch = cancelChargeLabel.match(/Cobrança #(\d+)/);
    ensure(Boolean(cancelChargeMatch), engine.name + ": identificador da cobrança cancelável não foi encontrado.");
    const cancelChargeId = cancelChargeMatch[1];
    await cancelAction.locator("summary").click();
    const cancelForm = cancelAction.locator("form.finance-payment-form");
    await cancelForm.locator('input[name="motivo"]').fill("Cancelamento E2E do Bloco 05");
    await cancelForm.getByRole("button", { name: "Cancelar cobrança" }).click();
    await page.getByRole("status").filter({ hasText: "Cobrança cancelada com sucesso." }).waitFor();
    await page.goto(
      baseUrl + "/financeiro.php?inicio=" + todayStartDate + "&fim=" + financeEndDate,
      { waitUntil: "domcontentloaded" },
    );
    const cancelledCharge = page.locator(".finance-charge").filter({ hasText: "Cobrança #" + cancelChargeId });
    ensure(await cancelledCharge.count() === 1, engine.name + ": cobrança cancelada não foi encontrada após o envio pelo navegador.");
    ensure(await cancelledCharge.locator(".finance-action").filter({ hasText: "Cancelar cobrança sem pagamentos" }).count() === 0,
      engine.name + ": ação de cancelar permaneceu disponível após o cancelamento.");

    ensure(await page.locator('link[rel="stylesheet"][href="finance.css"]').count() === 1,
      engine.name + ": CSS financeiro não foi carregado.");
    await page.setViewportSize({ width: 390, height: 844 });
    await assertNoGlobalOverflow(page, engine.name, "financeiro mobile 390px");
    await page.setViewportSize({ width: 320, height: 780 });
    await assertNoGlobalOverflow(page, engine.name, "financeiro mobile estreito 320px");
    ensure(pageErrors.length === 0, engine.name + ": erros JavaScript na tela financeira: " + pageErrors.join(" | "));
    console.log(engine.name + ": OK — Bloco 05: resumo, cobranças, formulários de pagamento/cancelamento e responsividade.");

    // Retornar à listagem antes dos cenários de responsividade da tabela de alunos.
    await page.goto(baseUrl + "/index.php", { waitUntil: "domcontentloaded" });
    await page.getByRole("heading", { name: "Cadastro de alunos" }).waitFor({ timeout: 15000 });

    // Responsive table behavior.
    await page.setViewportSize({ width: 390, height: 844 });
    await assertNoGlobalOverflow(page, engine.name, "mobile 390px");
    const table = await page.locator(".tabela").evaluate((element) => ({
      viewport: element.clientWidth,
      content: element.scrollWidth,
    }));
    ensure(table.content > table.viewport, engine.name + ": tabela não oferece rolagem interna em mobile.");

    await page.setViewportSize({ width: 320, height: 780 });
    await assertNoGlobalOverflow(page, engine.name, "mobile estreito 320px");

    // A tabela de funcionários deve ser acessível por teclado e permitir rolagem horizontal.
    await page.setViewportSize({ width: 390, height: 844 });
    await page.goto(baseUrl + "/usuarios.php", { waitUntil: "domcontentloaded" });
    await page.getByRole("heading", { name: "Funcionários" }).waitFor({ timeout: 15000 });
    const accountsRegion = page.getByRole("region", {
      name: "Tabela de funcionários. Use as setas esquerda e direita para rolar horizontalmente.",
      exact: true,
    });
    ensure(await accountsRegion.count() === 1, engine.name + ": região nomeada da tabela de funcionários ausente.");

    const scrollMetrics = await accountsRegion.evaluate((element) => ({
      tabIndex: element.tabIndex,
      clientWidth: element.clientWidth,
      scrollWidth: element.scrollWidth,
      scrollLeft: element.scrollLeft,
    }));
    ensure(scrollMetrics.tabIndex === 0, engine.name + ": região da tabela não está na ordem de foco.");
    ensure(scrollMetrics.scrollWidth > scrollMetrics.clientWidth, engine.name + ": tabela não oferece rolagem horizontal interna.");

    await page.locator("form.account-create-form button[type='submit']").focus();
    await page.keyboard.press("Tab");
    const focusState = await accountsRegion.evaluate((element) => ({
      active: document.activeElement === element,
      outlineStyle: getComputedStyle(element).outlineStyle,
      outlineWidth: Number.parseFloat(getComputedStyle(element).outlineWidth),
    }));
    ensure(focusState.active, engine.name + ": Tab não moveu o foco para a região da tabela.");
    ensure(
      focusState.outlineStyle !== "none" && focusState.outlineWidth >= 2,
      engine.name + ": foco de teclado não tem indicador visual suficiente.",
    );

    await page.keyboard.press("ArrowRight");
    const horizontalScroll = await accountsRegion.evaluate((element) => element.scrollLeft);
    ensure(horizontalScroll > scrollMetrics.scrollLeft, engine.name + ": seta direita não rolou a tabela horizontalmente.");

    await page.keyboard.press("End");
    const endScroll = await accountsRegion.evaluate((element) => element.scrollLeft);
    ensure(endScroll >= horizontalScroll, engine.name + ": tecla End não avançou a rolagem horizontal.");

    await page.keyboard.press("Home");
    const homeScroll = await accountsRegion.evaluate((element) => element.scrollLeft);
    ensure(homeScroll === 0, engine.name + ": tecla Home não retornou a tabela ao início.");

    // A fixture legada é única no banco compartilhado: executá-la apenas no Chromium.
    if (engine.slug === "chromium") {
      const legacyResponse = await page.goto(baseUrl + "/revisoes-legado.php?filtro=pendentes", { waitUntil: "domcontentloaded" });
      const legacyHeading = page.getByRole("heading", { name: "Revisão de vínculos legados" });
      if (!(await legacyHeading.isVisible().catch(() => false))) {
        const pageText = await page.locator("body").innerText().catch(() => "<corpo indisponível>");
        throw new Error(
          "A revisão legada não abriu (HTTP " + (legacyResponse?.status() ?? "sem resposta") +
          ", URL " + page.url() + "): " + pageText.slice(0, 1200),
        );
      }
      const legacyRow = page.locator("tbody tr").filter({ hasText: "migration-legacy-b@example.test" });
      ensure(await legacyRow.count() === 1, "Chromium: fixture legada pendente não apareceu exatamente uma vez.");
      await legacyRow.getByRole("link", { name: "Analisar" }).click();
      await page.getByRole("heading", { name: "Analisar vínculo legado" }).waitFor();
      await page.locator('select[name="resultado"]').selectOption("VINCULO_CONFIRMADO");
      await page.locator('input[name="fonte_referencia"]').fill("Contrato físico Playwright, pasta 2025");
      await page.locator('textarea[name="observacoes"]').fill("Intervalo conferido na fixture legada automatizada.");
      await page.locator('input[name="inicio_em"]').fill("2025-12-01T09:00");
      await page.locator('input[name="fim_exclusivo_em"]').fill("2026-01-01T09:00");
      await page.getByRole("button", { name: "Registrar decisão auditada" }).click();
      await page.getByRole("status").filter({
        hasText: "Vínculo confirmado. O intervalo comprovado foi preservado no histórico.",
      }).waitFor({ timeout: 15000 });

      await page.getByRole("link", { name: "Retificar vigência comprovada" }).click();
      await page.getByRole("heading", { name: "Retificar vigência legada" }).waitFor();
      await page.locator('input[name="inicio_em"]').fill("2025-12-15T09:00:00");
      await page.locator('input[name="fim_exclusivo_em"]').fill("2026-03-01T09:00:00");
      await page.locator('input[name="fonte_referencia"]').fill("Contrato digital Playwright, retificação 2025-12");
      await page.locator('textarea[name="observacoes"]').fill("Correção de datas sustentada pela nova evidência automatizada.");
      await page.getByRole("button", { name: "Registrar retificação auditada" }).click();
      await page.getByRole("status").filter({
        hasText: "Retificação registrada com sucesso.",
      }).waitFor({ timeout: 15000 });
      const currentPeriod = page.locator(".legacy-rectification-current-period");
      await currentPeriod.getByText("15/12/2025 09:00:00", { exact: true }).waitFor();
      await currentPeriod.getByText("01/03/2026 09:00:00", { exact: true }).waitFor();
      console.log("Chromium: OK — decisão e retificação de vínculo legado.");
    }

    await page.goto(baseUrl + "/index.php", { waitUntil: "domcontentloaded" });
    await page.getByRole("heading", { name: "Cadastro de alunos" }).waitFor({ timeout: 15000 });

    ensure(pageErrors.length === 0, engine.name + ": erros JavaScript: " + pageErrors.join(" | "));
    console.log(engine.name + ": OK — autenticação, CRUD, pesquisa, status, responsividade e teclado.");
    await logout(page, engine.name);
  } catch (error) {
    await mkdir("test-results", { recursive: true });
    await page.screenshot({ path: "test-results/" + engine.slug + "-failure.png", fullPage: true }).catch(() => {});
    throw new Error(engine.name + ": " + error.message);
  } finally {
    await context.close();
    await browser.close();
  }
}

console.log("Playwright E2E aprovado em Chromium, Firefox e WebKit; Bloco 03 inclui catálogo, matrícula e cancelamento nos três engines e revisão/retificação legada no Chromium.");
