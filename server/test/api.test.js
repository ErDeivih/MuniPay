const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const { createDb } = require('../src/db');
const { createApp } = require('../src/app');
const { seedDemo } = require('../src/seed');

async function startServer(db, dataDir, webDir) {
  const app = createApp({
    db,
    dataDir,
    webDir,
    corsOrigin: '*',
    sessionDays: 30,
    bcryptRounds: 4,
  });
  const server = await new Promise((resolve) => {
    const s = app.listen(0, '127.0.0.1', () => resolve(s));
  });
  const { port } = server.address();
  const base = `http://127.0.0.1:${port}`;
  async function request(method, route, { body, token, headers = {} } = {}) {
    const finalHeaders = { ...headers };
    if (body !== undefined && !Buffer.isBuffer(body)) finalHeaders['Content-Type'] = 'application/json';
    if (token) finalHeaders.Authorization = `Bearer ${token}`;
    const response = await fetch(base + route, {
      method,
      headers: finalHeaders,
      body: body === undefined ? undefined : (Buffer.isBuffer(body) ? body : JSON.stringify(body)),
    });
    const text = await response.text();
    let json = null;
    try { json = text ? JSON.parse(text) : null; } catch (_) {}
    return { status: response.status, json, text, headers: response.headers };
  }
  return { server, base, request };
}

test('API MuniPay: autenticación, equipos, multas, pagos, gastos, fotos y salida', async (t) => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'munipay-api-'));
  const db = createDb({ databasePath: path.join(tmp, 'munipay.db') });
  await db.init();
  const { server, request } = await startServer(db, tmp, path.join(tmp, 'sin-web'));
  let adminToken;
  let playerToken;
  let teamId;
  let inviteCode;
  let sanctionId;
  let fineId;
  let paymentId;
  let tempPlayerId;

  try {
    await t.test('salud y auth pública', async () => {
      const health = await request('GET', '/api/health');
      assert.equal(health.status, 200);
      assert.equal(health.json.ok, true);
      assert.equal(health.json.database, 'sqlite');

      const weak = await request('POST', '/api/auth/register', {
        body: { email: 'admin@test.local', password: '123', nombre: 'Ana', apellido: 'Admin' },
      });
      assert.equal(weak.status, 400);

      const badEmail = await request('POST', '/api/auth/register', {
        body: { email: 'no-es-correo', password: 'Secreta1', nombre: 'Ana', apellido: 'Admin' },
      });
      assert.equal(badEmail.status, 400);
    });

    await t.test('registro, login, sesión y perfil', async () => {
      const reg = await request('POST', '/api/auth/register', {
        body: { email: 'admin@test.local', password: 'Secreta1', nombre: 'Ana', apellido: 'Admin', usuario: 'ana' },
      });
      assert.equal(reg.status, 201);
      assert.ok(reg.json.token);
      assert.equal(reg.json.user.uid, reg.json.profile.id);
      assert.equal(reg.json.user.emailVerified, true);
      adminToken = reg.json.token;

      const dup = await request('POST', '/api/auth/register', {
        body: { email: 'ADMIN@test.local', password: 'Secreta1', nombre: 'Otra', apellido: 'Cuenta' },
      });
      assert.equal(dup.status, 409);

      const badPass = await request('POST', '/api/auth/login', {
        body: { email: 'admin@test.local', password: 'incorrecta' },
      });
      assert.equal(badPass.status, 401);

      const login = await request('POST', '/api/auth/login', {
        body: { email: 'admin@test.local', password: 'Secreta1' },
      });
      assert.equal(login.status, 200);
      adminToken = login.json.token;

      const me = await request('GET', '/api/auth/me', { token: adminToken });
      assert.equal(me.status, 200);
      assert.equal(me.json.profile.nombre, 'Ana');

      const noAuth = await request('GET', '/api/auth/me');
      assert.equal(noAuth.status, 401);

      const patch = await request('PATCH', '/api/auth/profile', {
        token: adminToken,
        body: { nombre: 'Ana María', apellido: 'Admin', usuario: 'anam' },
      });
      assert.equal(patch.status, 200);
      assert.equal(patch.json.profile.nombre, 'Ana María');
    });

    await t.test('equipo, invitación y permisos por rol', async () => {
      const created = await request('POST', '/api/teams', {
        token: adminToken,
        body: { nombre: 'Equipo de Prueba' },
      });
      assert.equal(created.status, 201);
      teamId = created.json.id;
      inviteCode = created.json.invitationCode;
      assert.match(inviteCode, /^[A-Z0-9]{8}$/);

      const player = await request('POST', '/api/auth/register', {
        body: { email: 'jugador@test.local', password: 'Secreta2', nombre: 'Jorge', apellido: 'Jugador' },
      });
      assert.equal(player.status, 201);
      playerToken = player.json.token;

      const wrongCode = await request('POST', '/api/teams/join', {
        token: playerToken,
        body: { code: 'ZZZZ9999' },
      });
      assert.equal(wrongCode.status, 400);

      const joined = await request('POST', '/api/teams/join', {
        token: playerToken,
        body: { code: inviteCode.toLowerCase() },
      });
      assert.equal(joined.status, 201);

      const again = await request('POST', '/api/teams/join', {
        token: playerToken,
        body: { code: inviteCode },
      });
      assert.equal(again.status, 409);

      const teams = await request('GET', '/api/teams', { token: playerToken });
      assert.equal(teams.status, 200);
      assert.equal(teams.json.length, 1);
      assert.equal(teams.json[0].id, teamId);

      const role = await request('GET', `/api/teams/${teamId}/members/${player.json.user.uid}/role`, { token: playerToken });
      assert.equal(role.json.rol, 'jugador');

      const forbidden = await request('POST', `/api/teams/${teamId}/sanctions`, {
        token: playerToken,
        body: { nombre: 'No permitida', monto: 1 },
      });
      assert.equal(forbidden.status, 403);

      const forbiddenFine = await request('POST', `/api/teams/${teamId}/fines`, {
        token: playerToken,
        body: { monto: 1, jugadorId: player.json.user.uid, jugadorName: 'Jorge Jugador' },
      });
      assert.equal(forbiddenFine.status, 403);

      const newInvite = await request('POST', `/api/teams/${teamId}/new-invite`, { token: adminToken });
      assert.equal(newInvite.status, 200);
      assert.notEqual(newInvite.json.code, inviteCode);
      const oldInvite = await request('POST', '/api/teams/join', {
        token: playerToken,
        body: { code: inviteCode },
      });
      assert.equal(oldInvite.status, 400);
      inviteCode = newInvite.json.code;
    });

    await t.test('sanciones, multas, pagos y estadísticas', async () => {
      const sanction = await request('POST', `/api/teams/${teamId}/sanctions`, {
        token: adminToken,
        body: { nombre: 'Llegar tarde', monto: 1, tieneMultiplicador: true, unidadMultiplicador: 'minutos', valorMultiplicador: 0.1 },
      });
      assert.equal(sanction.status, 201);
      sanctionId = sanction.json.id;
      assert.equal(sanction.json.tieneMultiplicador, true);

      const updatedSanction = await request('PATCH', `/api/sanctions/${sanctionId}`, {
        token: adminToken,
        body: { nombre: 'Llegar tarde al entreno', monto: 1.2 },
      });
      assert.equal(updatedSanction.status, 200);
      assert.equal(updatedSanction.json.monto, 1.2);

      const members = await request('GET', `/api/teams/${teamId}/members`, { token: adminToken });
      const playerId = members.json.find((m) => m.rol === 'jugador').userId;

      const fine = await request('POST', `/api/teams/${teamId}/fines`, {
        token: adminToken,
        body: {
          jugadorId: playerId,
          sancionId: sanctionId,
          monto: 2.5,
          jugadorName: 'Jorge Jugador',
          sancionName: 'Llegar tarde al entreno',
          cantidadMultiplicador: 15,
          detalleCalculo: 'Base: $1.00 + 15 minutos × $0.10 = $2.50',
        },
      });
      assert.equal(fine.status, 201);
      fineId = fine.json.id;
      assert.equal(fine.json.estado, 'pendiente');
      assert.equal(fine.json.montoPendiente, 2.5);

      const detail = await request('GET', `/api/fines/${fineId}`, { token: playerToken });
      assert.equal(detail.status, 200);
      assert.equal(detail.json.id, fineId);

      const partial = await request('POST', `/api/fines/${fineId}/payments`, {
        token: adminToken,
        body: { montoPagado: 1, jugadorName: 'Jorge Jugador' },
      });
      assert.equal(partial.status, 201);
      assert.equal(partial.json.fine.estado, 'parcial');
      assert.equal(partial.json.fine.montoPendiente, 1.5);
      paymentId = partial.json.payment.id;

      const payments = await request('GET', `/api/teams/${teamId}/payments`, { token: playerToken });
      assert.equal(payments.status, 200);
      assert.equal(payments.json.length, 1);

      const finePayments = await request('GET', `/api/teams/${teamId}/fines/${fineId}/payments`, { token: adminToken });
      assert.equal(finePayments.json.length, 1);

      let stats = await request('GET', `/api/teams/${teamId}/stats`, { token: adminToken });
      assert.equal(stats.json.totalDeuda, 2.5);
      assert.equal(stats.json.totalPagado, 1);
      assert.equal(stats.json.totalPendiente, 1.5);

      const revert = await request('DELETE', `/api/payments/${paymentId}`, { token: adminToken });
      assert.equal(revert.status, 204);

      const afterRevert = await request('GET', `/api/fines/${fineId}`, { token: adminToken });
      assert.equal(afterRevert.json.estado, 'pendiente');
      assert.equal(afterRevert.json.montoPagado, 0);

      const full = await request('POST', `/api/fines/${fineId}/payments`, {
        token: adminToken,
        body: { montoPagado: 2.5, jugadorName: 'Jorge Jugador' },
      });
      assert.equal(full.status, 201);
      assert.equal(full.json.fine.estado, 'pagada');
      assert.equal(full.json.fine.montoPendiente, 0);
    });

    await t.test('gastos y finanzas', async () => {
      const expense = await request('POST', `/api/teams/${teamId}/expenses`, {
        token: adminToken,
        body: { monto: 1, concepto: 'Agua', descripcion: 'Botellas', registradoPor: 'x', registradoPorNombre: 'Ana María Admin' },
      });
      assert.equal(expense.status, 201);
      const expenseId = expense.json.id;

      const patched = await request('PATCH', `/api/expenses/${expenseId}`, {
        token: adminToken,
        body: { monto: 1.5, concepto: 'Agua y hielo' },
      });
      assert.equal(patched.status, 200);
      assert.equal(patched.json.monto, 1.5);

      const expenses = await request('GET', `/api/teams/${teamId}/expenses`, { token: playerToken });
      assert.equal(expenses.json.length, 1);

      const financial = await request('GET', `/api/teams/${teamId}/financial-stats`, { token: adminToken });
      assert.equal(financial.json.recaudado, 2.5);
      assert.equal(financial.json.gastado, 1.5);
      assert.equal(financial.json.disponible, 1);

      const del = await request('DELETE', `/api/expenses/${expenseId}`, { token: adminToken });
      assert.equal(del.status, 204);
    });

    await t.test('jugadores temporales, expulsión y abandono con traspaso', async () => {
      const temp = await request('POST', `/api/teams/${teamId}/temp-players`, {
        token: adminToken,
        body: { nombre: 'Iván', apellido: 'Temporal' },
      });
      assert.equal(temp.status, 201);
      tempPlayerId = temp.json.id;

      const fineTemp = await request('POST', `/api/teams/${teamId}/fines`, {
        token: adminToken,
        body: { tempPlayerId, monto: 1.5, jugadorName: 'Iván Temporal', sancionName: 'Material' },
      });
      assert.equal(fineTemp.status, 201);

      const members = await request('GET', `/api/teams/${teamId}/members`, { token: adminToken });
      const playerId = members.json.find((m) => m.rol === 'jugador').userId;

      const unpaidFine = await request('POST', `/api/teams/${teamId}/fines`, {
        token: adminToken,
        body: { jugadorId: playerId, monto: 2, jugadorName: 'Jorge Jugador', sancionName: 'Manual' },
      });
      assert.equal(unpaidFine.status, 201);

      const kicked = await request('POST', `/api/teams/${teamId}/kick`, {
        token: adminToken,
        body: { userId: playerId },
      });
      assert.equal(kicked.status, 200);

      const temps = await request('GET', `/api/teams/${teamId}/temp-players`, { token: adminToken });
      assert.equal(temps.json.length, 2);
      const transferredTemp = temps.json.find((tp) => tp.originalUserId === playerId);
      assert.ok(transferredTemp);

      const allFines = await request('GET', `/api/teams/${teamId}/fines`, { token: adminToken });
      assert.equal(allFines.json.find((f) => f.id === unpaidFine.json.id).tempPlayerId, transferredTemp.id);

      const linked = await request('POST', `/api/temp-players/${tempPlayerId}/link`, {
        token: adminToken,
        body: { userId: 'u_demo_admin', userName: 'Alta Admin' },
      });
      assert.equal(linked.status, 404);

      const remainingMembers = await request('GET', `/api/teams/${teamId}/members`, { token: adminToken });
      assert.equal(remainingMembers.json.length, 1);

      const loneAdminLeave = await request('POST', `/api/teams/${teamId}/leave`, { token: adminToken });
      assert.equal(loneAdminLeave.status, 200);
      assert.equal(loneAdminLeave.json.deletedTeam, true);
      const teamsAfter = await request('GET', '/api/teams', { token: adminToken });
      assert.equal(teamsAfter.json.length, 0);
    });

    await t.test('foto de equipo en disco local y logout', async () => {
      const created = await request('POST', '/api/teams', {
        token: adminToken,
        body: { nombre: 'Equipo con foto' },
      });
      const photoTeamId = created.json.id;
      const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x00, 0x01, 0xff, 0xd9]);
      const upload = await request('POST', `/api/teams/${photoTeamId}/photo`, {
        token: adminToken,
        body: jpeg,
        headers: { 'Content-Type': 'image/jpeg' },
      });
      assert.equal(upload.status, 201);
      assert.match(upload.json.url, /\/uploads\/team-photos\//);
      const safePath = upload.json.path.split('/').map(encodeURIComponent).join('/');
      const downloaded = await fetch(`http://127.0.0.1:${new URL(upload.json.url).port}/uploads/${safePath}`);
      assert.equal(downloaded.status, 200);
      const bytes = Buffer.from(await downloaded.arrayBuffer());
      assert.deepEqual(bytes, jpeg);

      const bad = await request('POST', `/api/teams/${photoTeamId}/photo`, {
        token: adminToken,
        body: Buffer.from('esto no es una imagen'),
        headers: { 'Content-Type': 'image/jpeg' },
      });
      assert.equal(bad.status, 400);

      const removed = await request('DELETE', `/api/teams/${photoTeamId}/photo`, { token: adminToken });
      assert.equal(removed.status, 200);
      assert.equal(removed.json.photoUrl, null);
      assert.equal(fs.existsSync(path.join(tmp, 'uploads', upload.json.path)), false);

      const logout = await request('POST', '/api/auth/logout', { token: playerToken });
      assert.equal(logout.status, 204);
      const afterLogout = await request('GET', '/api/auth/me', { token: playerToken });
      assert.equal(afterLogout.status, 401);
    });
  } finally {
    await new Promise((resolve) => server.close(resolve));
    await db.close();
    fs.rmSync(tmp, { recursive: true, force: true });
  }
});

test('Semilla demo: usuario demo, equipo y cifras', async () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'munipay-seed-'));
  const db = createDb({ databasePath: path.join(tmp, 'munipay.db') });
  await db.init();
  const { server, request } = await startServer(db, tmp, path.join(tmp, 'sin-web'));
  try {
    const first = await seedDemo(db, { bcryptRounds: 4 });
    assert.equal(first.skipped, false);
    const second = await seedDemo(db, { bcryptRounds: 4 });
    assert.equal(second.skipped, true);

    const login = await request('POST', '/api/auth/login', {
      body: { email: 'demo@munipay.local', password: 'DemoLocal2026!' },
    });
    assert.equal(login.status, 200);
    const token = login.json.token;

    const teams = await request('GET', '/api/teams', { token });
    assert.equal(teams.status, 200);
    assert.equal(teams.json.length, 1);
    const team = teams.json[0];
    assert.equal(team.nombre, 'Atlético Demo');
    assert.equal(team.invitationCode, 'DEMO2026');

    const fines = await request('GET', `/api/teams/${team.id}/fines`, { token });
    assert.equal(fines.json.length, 9);
    const stats = await request('GET', `/api/teams/${team.id}/stats`, { token });
    assert.equal(stats.json.totalDeuda, 25.5);
    assert.equal(stats.json.totalPagado, 17);
    assert.equal(stats.json.totalPendiente, 8.5);
    const financial = await request('GET', `/api/teams/${team.id}/financial-stats`, { token });
    assert.equal(financial.json.recaudado, 17);
    assert.equal(financial.json.gastado, 14.9);
    assert.equal(financial.json.disponible, 2.1);
  } finally {
    await new Promise((resolve) => server.close(resolve));
    await db.close();
    fs.rmSync(tmp, { recursive: true, force: true });
  }
});
