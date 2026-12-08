// @vitest-environment node
// Production /agenda in Chrome with a synthetic authenticated HTTP fixture.
// Physical persistence and contract isolation are covered by the real API/DB test.
import { createHash } from 'node:crypto';
import { createRequire } from 'node:module';
import { accessSync, constants, mkdirSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';

const puppeteer = createRequire(resolve('../api/package.json'))('puppeteer');
const host = '127.0.0.1', port = 19597, origin = `http://${host}:${port}`;
const token = 'agenda-597-synthetic-browser';
const professor = { id: 'professor-597', user: { profile: { name: 'Professor sintético' } } };
const aluno = { id: 'aluno-597', professor, schedulePlan: 'free', user: { profile: { name: 'Aluno sintético' } } };
const user = {
  id: 'user-597', email: 'professor@example.test', type: 'professor',
  professor: { id: professor.id, role: 'master', contract: { id: 'contract-597', name: 'Contrato sintético' } },
  accessControl: { isMaster: true, permissions: [] },
};
const selector = '#agenda-booking-time-zone';
const savedButStale = 'Agendamento salvo, mas não foi possível atualizar a lista.';
const cases = [
  { label: 'desktop', width: 1440, height: 900 },
  { label: 'mobile', width: 390, height: 844, isMobile: true, hasTouch: true },
];
const fingerprint = (bytes) => createHash('sha256').update(bytes).digest('hex');

function chromePath() {
  for (const path of [process.env.CHROME_BIN, '/usr/bin/google-chrome', '/usr/bin/chromium'].filter(Boolean)) {
    try { accessSync(path, constants.X_OK); return path; } catch { /* bundled Chrome fallback */ }
  }
  return puppeteer.executablePath();
}

function fixture(page) {
  let unblock;
  const posted = [];
  const rows = [];
  const firstReply = new Promise((resolveReply) => { unblock = resolveReply; });
  page.on('request', async (req) => {
    const path = new URL(req.url()).pathname;
    if (!path.startsWith('/api/v1/')) return req.continue();
    const send = (status, data) => req.respond({ status, contentType: 'application/json', body: JSON.stringify(data) });
    const ok = (data) => send(200, { success: true, data });
    if (req.headers().authorization !== `Bearer ${token}`) return send(401, { error: 'token ausente' });
    if (path === '/api/v1/auth/me') return ok(user);
    if (path === '/api/v1/agenda/metadata') return ok({ professores: [professor], alunos: [aluno], spaces: [] });
    if (['availabilities', 'fixed-slots', 'spaces'].some((part) => path === `/api/v1/agenda/${part}`)) return ok([]);
    if (path === '/api/v1/agenda/bookings' && req.method() === 'POST') {
      const input = JSON.parse(req.postData());
      posted.push(input);
      if (posted.length === 1) await firstReply;
      const item = { ...input, id: `booking-${posted.length}`, aluno, professor, status: 'scheduled',
        bookingDate: `${input.bookingDate}T03:00:00.000Z`,
        bookingCivilDate: `${input.bookingDate}T00:00:00.000Z`, bookingTimeZone: input.bookingTimeZone ?? null };
      rows.push(item);
      return send(201, { success: true, data: item });
    }
    if (path === '/api/v1/agenda/bookings') {
      return rows.length === 1 ? send(503, { error: 'refresh sintético indisponível' }) : ok(rows);
    }
    return ok([]);
  });
  return { posted, unblock };
}

async function submit(page) {
  await page.evaluate(() => Array.from(document.querySelectorAll('button'))
    .find((button) => button.textContent.trim() === 'Criar Agendamento')?.click());
}

const describeCapture = process.env.AGENDA_597_BROWSER_EVIDENCE === '1' ? describe : describe.skip;

describeCapture('Agenda: produção web em Chrome com fixture autenticada', () => {
  it('captures desktop/mobile and separates saved booking from a failed refresh', async () => {
    const previous = process.env.VITE_API_URL;
    process.env.VITE_API_URL = origin;
    const reports = [];
    const dir = resolve('../../artifacts/agenda-booking-time-zone');
    mkdirSync(dir, { recursive: true });
    let browser, vite;
    try {
      const { createServer } = await import('vite');
      vite = await createServer({ root: process.cwd(), logLevel: 'error', server: { host, port, strictPort: true } });
      await vite.listen();
      browser = await puppeteer.launch({ executablePath: chromePath(), headless: true,
        args: ['--no-sandbox', '--disable-dev-shm-usage'] });
      for (const { label, ...viewport } of cases) {
        const context = await browser.createBrowserContext();
        const page = await context.newPage();
        await page.setViewport(viewport);
        await page.setRequestInterception(true);
        const control = fixture(page);
        await page.evaluateOnNewDocument((fixtureToken, fixtureUser) => {
          localStorage.setItem('token', fixtureToken);
          localStorage.setItem('user', JSON.stringify(fixtureUser));
        }, token, user);
        await page.goto(`${origin}/agenda`, { waitUntil: 'domcontentloaded' });
        await page.waitForSelector(selector, { visible: true });
        const alunoSelect = await page.evaluate(() =>
          Array.from(document.querySelectorAll('select')).findIndex((s) =>
            Array.from(s.options).some((option) => option.value === 'aluno-597')));
        expect(alunoSelect).toBeGreaterThanOrEqual(0);
        await (await page.$$('select'))[alunoSelect].select(aluno.id);
        await page.type(selector, 'America/Manaus');
        await submit(page);
        await page.waitForFunction((input) => document.querySelector(input).disabled, {}, selector);
        control.unblock();
        await page.waitForFunction((message) => document.body.innerText.includes(message), {}, savedButStale);
        const shutdown = await page.$eval(selector, (input) => ({ value: input.value, disabled: input.disabled }));
        expect(shutdown).toEqual({ value: '', disabled: false });
        expect(control.posted.map((item) => item.bookingTimeZone)).toEqual(['America/Manaus']);
        const warning = await page.screenshot({ fullPage: true });
        writeFileSync(resolve(dir, `${label}-saved-refresh-failed.png`), warning);
        await submit(page);
        await page.waitForFunction(() => document.body.innerText.includes('(America/Manaus)'));
        expect(control.posted.map((item) => item.bookingTimeZone)).toEqual(['America/Manaus', undefined]);
        const geometry = await page.$eval(selector, (input) => ({
          labeled: Boolean(input.labels?.length), described: Boolean(document.getElementById(input.getAttribute('aria-describedby'))),
          fitsViewport: input.getBoundingClientRect().left >= 0 && input.getBoundingClientRect().right <= window.innerWidth + 1,
        }));
        expect(geometry).toEqual({ labeled: true, described: true, fitsViewport: true });
        const display = await page.screenshot({ fullPage: true });
        writeFileSync(resolve(dir, `${label}-bookings.png`), display);
        reports.push({ label, viewport, geometry, warningSha256: fingerprint(warning), displaySha256: fingerprint(display) });
        await context.close();
      }
      writeFileSync(resolve(dir, 'browser-evidence.json'), JSON.stringify({
        sourceSha: process.env.VERIFICATION_HEAD_SHA ?? null, fixture: 'synthetic authenticated HTTP',
        browser: await browser.version(), reports,
      }, null, 2));
    } finally {
      await browser?.close();
      await vite?.close();
      if (previous === undefined) delete process.env.VITE_API_URL;
      else process.env.VITE_API_URL = previous;
    }
  }, 45_000);
});
