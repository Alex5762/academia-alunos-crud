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
  await page.getByRole("button", { name: "Aplicar filtros" }).click();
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

console.log("Playwright E2E aprovado em Chromium, Firefox e WebKit.");
