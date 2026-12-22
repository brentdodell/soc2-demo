import { expect, test } from "@playwright/test";

test("unauthenticated visit to /audits redirects to /login", async ({ page }) => {
  await page.goto("/audits");
  await expect(page).toHaveURL(/\/login$/);
  await expect(page.getByRole("heading", { name: "Sign in" })).toBeVisible();
});

test('sign in with wrong password shows "Invalid email or password"', async ({ page }) => {
  await page.goto("/login");
  await page.getByLabel("Email").fill("alice@acme.test");
  await page.getByLabel("Password").fill("not-the-password");
  await page.getByRole("button", { name: "Sign in" }).click();
  await expect(page.locator("form").getByRole("alert")).toHaveText("Invalid email or password");
  await expect(page.getByLabel("Email")).toHaveValue("alice@acme.test");
});
