import { expect, test } from '@playwright/test';

test('seed: visitante anônimo é redirecionado para o login ao abrir o painel', async ({ page }) => {
  const response = await page.goto('/index.php');

  expect(response?.status()).toBe(200);
  await expect(page).toHaveURL(/\/login\.php(?:\?.*)?$/);
  await expect(page.getByRole('heading', { name: 'Bem-vindo de volta' })).toBeVisible();
  await expect(page.getByLabel('E-mail')).toBeVisible();
  await expect(page.getByLabel('Senha')).toBeVisible();
});
