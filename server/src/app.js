const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const express = require('express');
const bcrypt = require('bcryptjs');

class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

const wrap = (fn) => (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
const nowIso = () => new Date().toISOString();
const newId = () => crypto.randomUUID();
const sha256 = (value) => crypto.createHash('sha256').update(value).digest('hex');

function normalizeEmail(value) {
  return String(value || '').trim().toLowerCase();
}

function isValidEmail(value) {
  return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(value);
}

function splitName(fullName) {
  const parts = String(fullName || '').trim().split(/\s+/).filter(Boolean);
  return {
    nombre: parts[0] || String(fullName || '').trim(),
    apellido: parts.length > 1 ? parts.slice(1).join(' ') : '',
  };
}

function generateInvitationCode() {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  let code = '';
  for (let i = 0; i < 8; i++) code += chars[crypto.randomInt(chars.length)];
  return code;
}

function serializeAppUser(user) {
  const displayName = `${user.nombre || ''} ${user.apellido || ''}`.trim();
  return {
    uid: user.id,
    email: user.email,
    emailVerified: true,
    displayName,
    photoURL: user.photo_url || null,
    providerData: [{ providerId: 'password' }],
  };
}

function serializeProfile(user) {
  return {
    id: user.id,
    nombre: user.nombre || '',
    apellido: user.apellido || '',
    email: user.email || '',
    usuario: user.usuario || null,
    photoURL: user.photo_url || null,
    createdAt: user.created_at,
  };
}

function serializeTeam(row) {
  return {
    id: row.id,
    nombre: row.nombre,
    creadoPor: row.creado_por,
    createdAt: row.created_at,
    invitationCode: row.invitation_code || null,
    invitationActive: Boolean(row.invitation_active),
    acceptingMembers: Boolean(row.accepting_members),
    photoUrl: row.photo_url || null,
    photoPath: row.photo_path || null,
  };
}

function serializeMember(row) {
  return {
    id: row.id,
    teamId: row.team_id,
    userId: row.user_id,
    rol: row.rol,
    estado: row.estado,
    joinedAt: row.joined_at,
    userName: row.user_name || '',
    userEmail: row.user_email || '',
    userPhotoURL: row.user_photo_url || null,
  };
}

function serializeSanction(row) {
  return {
    id: row.id,
    teamId: row.team_id,
    nombre: row.nombre,
    monto: Number(row.monto || 0),
    descripcionIncremento: row.descripcion_incremento || null,
    createdAt: row.created_at,
    tieneMultiplicador: Boolean(row.tiene_multiplicador),
    unidadMultiplicador: row.unidad_multiplicador || null,
    valorMultiplicador: row.valor_multiplicador === null || row.valor_multiplicador === undefined
      ? null
      : Number(row.valor_multiplicador),
  };
}

function serializeTempPlayer(row) {
  return {
    id: row.id,
    teamId: row.team_id,
    nombre: row.nombre || '',
    apellido: row.apellido || '',
    originalUserId: row.original_user_id || null,
    createdAt: row.created_at,
  };
}

function serializeFine(row) {
  return {
    id: row.id,
    teamId: row.team_id,
    jugadorId: row.jugador_id || null,
    tempPlayerId: row.temp_player_id || null,
    sancionId: row.sancion_id || null,
    monto: Number(row.monto || 0),
    montoPagado: Number(row.monto_pagado || 0),
    montoPendiente: Number(row.monto_pendiente || 0),
    estado: row.estado,
    notas: row.notas || null,
    createdAt: row.created_at,
    creadoPor: row.creado_por,
    jugadorName: row.jugador_name || '',
    sancionName: row.sancion_name || '',
    cantidadMultiplicador: row.cantidad_multiplicador === null || row.cantidad_multiplicador === undefined
      ? null
      : Number(row.cantidad_multiplicador),
    detalleCalculo: row.detalle_calculo || null,
  };
}

function serializePayment(row) {
  return {
    id: row.id,
    fineId: row.fine_id,
    teamId: row.team_id,
    jugadorId: row.jugador_id || row.temp_player_id || '',
    tempPlayerId: row.temp_player_id || null,
    montoPagado: Number(row.monto_pagado || 0),
    fechaPago: row.fecha_pago,
    registradoPor: row.registrado_por,
    notas: row.notas || null,
    jugadorName: row.jugador_name || '',
  };
}

function serializeExpense(row) {
  return {
    id: row.id,
    teamId: row.team_id,
    monto: Number(row.monto || 0),
    concepto: row.concepto,
    descripcion: row.descripcion || null,
    fecha: row.fecha,
    registradoPor: row.registrado_por,
    registradoPorNombre: row.registrado_por_nombre || '',
  };
}

function removeUploadFile(dataDir, relativePath) {
  if (!relativePath) return;
  const uploadsRoot = path.resolve(dataDir, 'uploads');
  const target = path.resolve(uploadsRoot, relativePath);
  if (!target.startsWith(uploadsRoot + path.sep)) return;
  try { fs.unlinkSync(target); } catch (_) {}
}

function detectImageType(buffer, contentType) {
  if (!Buffer.isBuffer(buffer) || buffer.length < 4) return null;
  const isJpeg = buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff;
  const isPng = buffer[0] === 0x89 && buffer[1] === 0x50 && buffer[2] === 0x4e && buffer[3] === 0x47;
  const isWebp = buffer.slice(0, 4).toString('ascii') === 'RIFF'
    && buffer.length >= 12 && buffer.slice(8, 12).toString('ascii') === 'WEBP';
  if (isJpeg) return { ext: 'jpg', contentType: 'image/jpeg' };
  if (isPng) return { ext: 'png', contentType: 'image/png' };
  if (isWebp) return { ext: 'webp', contentType: 'image/webp' };
  return null;
}

function round2(value) {
  return Math.round((Number(value || 0) + Number.EPSILON) * 100) / 100;
}

function createApp({ db, dataDir, webDir, publicUrl, corsOrigin = '*', sessionDays = 30, bcryptRounds = 10 }) {
  const app = express();
  app.set('trust proxy', true);
  app.disable('x-powered-by');

  app.use((req, res, next) => {
    res.setHeader('Access-Control-Allow-Origin', corsOrigin);
    res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
    res.setHeader('Access-Control-Allow-Methods', 'GET,POST,PATCH,PUT,DELETE,OPTIONS');
    if (req.method === 'OPTIONS') return res.status(204).end();
    next();
  });
  app.use(express.json({ limit: '2mb' }));

  const uploadsDir = path.resolve(dataDir, 'uploads');
  fs.mkdirSync(path.join(uploadsDir, 'team-photos'), { recursive: true });
  app.use('/uploads', express.static(uploadsDir, { dotfiles: 'deny', fallthrough: false }));

  const baseUrl = (req) => {
    if (publicUrl) return publicUrl.replace(/\/+$/, '');
    return `${req.protocol}://${req.get('host')}`;
  };

  async function createSession(userId) {
    const token = crypto.randomBytes(32).toString('hex');
    const createdAt = new Date();
    const expiresAt = new Date(createdAt.getTime() + sessionDays * 24 * 60 * 60 * 1000);
    await db.run(
      'INSERT INTO sessions (token_hash, user_id, created_at, expires_at) VALUES (?, ?, ?, ?)',
      [sha256(token), userId, createdAt.toISOString(), expiresAt.toISOString()]
    );
    return token;
  }

  async function authMiddleware(req, res, next) {
    try {
      const header = req.headers.authorization || '';
      const match = /^Bearer\s+(.+)$/i.exec(header);
      if (!match) throw new HttpError(401, 'Debes iniciar sesión para continuar');
      const tokenHash = sha256(match[1].trim());
      const row = await db.get(
        `SELECT s.token_hash, s.expires_at, u.*
         FROM sessions s JOIN users u ON u.id = s.user_id
         WHERE s.token_hash = ?`,
        [tokenHash]
      );
      if (!row) throw new HttpError(401, 'Sesión no válida o caducada');
      if (new Date(row.expires_at).getTime() <= Date.now()) {
        await db.run('DELETE FROM sessions WHERE token_hash = ?', [tokenHash]);
        throw new HttpError(401, 'Sesión caducada. Inicia sesión de nuevo');
      }
      req.user = row;
      req.tokenHash = tokenHash;
      next();
    } catch (error) {
      next(error);
    }
  }

  async function requireMembership(teamId, userId, { admin = false, tx = db } = {}) {
    const member = await tx.get(
      'SELECT * FROM team_members WHERE team_id = ? AND user_id = ? AND estado = ?',
      [teamId, userId, 'activo']
    );
    if (!member) throw new HttpError(403, 'No perteneces a este equipo');
    if (admin && member.rol !== 'admin') {
      throw new HttpError(403, 'Solo un administrador del equipo puede hacer esto');
    }
    return member;
  }

  async function getTeamOrThrow(teamId, tx = db) {
    const team = await tx.get('SELECT * FROM teams WHERE id = ?', [teamId]);
    if (!team) throw new HttpError(404, 'Equipo no encontrado');
    return team;
  }

  async function deleteTeamRows(tx, teamId) {
    await tx.run('DELETE FROM payments WHERE team_id = ?', [teamId]);
    await tx.run('DELETE FROM fines WHERE team_id = ?', [teamId]);
    await tx.run('DELETE FROM expenses WHERE team_id = ?', [teamId]);
    await tx.run('DELETE FROM sanctions WHERE team_id = ?', [teamId]);
    await tx.run('DELETE FROM temp_players WHERE team_id = ?', [teamId]);
    await tx.run('DELETE FROM team_members WHERE team_id = ?', [teamId]);
    await tx.run('DELETE FROM invites WHERE team_id = ?', [teamId]);
    await tx.run('DELETE FROM teams WHERE id = ?', [teamId]);
  }

  async function transferPlayerToTemp(tx, teamId, userId, fullName, createdBy) {
    const { nombre, apellido } = splitName(fullName);
    let temp = await tx.get(
      'SELECT * FROM temp_players WHERE team_id = ? AND original_user_id = ?',
      [teamId, userId]
    );
    if (!temp) {
      temp = await tx.get(
        'SELECT * FROM temp_players WHERE team_id = ? AND nombre = ? AND apellido = ?',
        [teamId, nombre, apellido]
      );
    }
    if (temp) {
      if (!temp.original_user_id) {
        await tx.run('UPDATE temp_players SET original_user_id = ? WHERE id = ?', [userId, temp.id]);
      }
    } else {
      temp = {
        id: newId(),
        team_id: teamId,
        nombre,
        apellido,
        original_user_id: userId,
        created_at: nowIso(),
        created_by: createdBy,
      };
      await tx.run(
        `INSERT INTO temp_players (id, team_id, nombre, apellido, original_user_id, created_at, created_by)
         VALUES (?, ?, ?, ?, ?, ?, ?)`,
        [temp.id, temp.team_id, temp.nombre, temp.apellido, temp.original_user_id, temp.created_at, temp.created_by]
      );
    }
    const finesResult = await tx.run(
      'UPDATE fines SET temp_player_id = ?, jugador_name = ?, jugador_id = NULL WHERE team_id = ? AND jugador_id = ?',
      [temp.id, fullName, teamId, userId]
    );
    const paymentsResult = await tx.run(
      'UPDATE payments SET temp_player_id = ?, jugador_name = ?, jugador_id = NULL WHERE team_id = ? AND jugador_id = ?',
      [temp.id, fullName, teamId, userId]
    );
    return { tempPlayerId: temp.id, fines: finesResult.changes, payments: paymentsResult.changes };
  }

  async function computeStats(tx, teamId, userId = null) {
    const params = [teamId];
    let sql = 'SELECT monto, monto_pagado, monto_pendiente FROM fines WHERE team_id = ?';
    if (userId) {
      sql += ' AND jugador_id = ?';
      params.push(userId);
    }
    const rows = await tx.all(sql, params);
    let deuda = 0;
    let pagado = 0;
    let pendiente = 0;
    for (const row of rows) {
      deuda += Number(row.monto || 0);
      pagado += Number(row.monto_pagado || 0);
      pendiente += Number(row.monto_pendiente || 0);
    }
    return {
      totalDeuda: round2(deuda),
      totalPagado: round2(pagado),
      totalPendiente: round2(pendiente),
    };
  }

  app.get('/api/health', wrap(async (req, res) => {
    res.json({ ok: true, database: db.kind, time: nowIso() });
  }));

  // ==================== AUTH ====================

  app.post('/api/auth/register', wrap(async (req, res) => {
    const email = normalizeEmail(req.body?.email);
    const password = String(req.body?.password || '');
    const nombre = String(req.body?.nombre || '').trim();
    const apellido = String(req.body?.apellido || '').trim();
    const usuarioRaw = req.body?.usuario;
    const usuario = usuarioRaw === null || usuarioRaw === undefined || String(usuarioRaw).trim() === ''
      ? null
      : String(usuarioRaw).trim();

    if (!isValidEmail(email)) throw new HttpError(400, 'El correo electrónico no es válido');
    if (password.length < 6) throw new HttpError(400, 'La contraseña debe tener al menos 6 caracteres');
    if (!nombre || !apellido) throw new HttpError(400, 'El nombre y los apellidos son obligatorios');

    const existing = await db.get('SELECT id FROM users WHERE email = ?', [email]);
    if (existing) throw new HttpError(409, 'Este correo electrónico ya está registrado');

    const id = newId();
    const hash = await bcrypt.hash(password, bcryptRounds);
    try {
      await db.run(
        `INSERT INTO users (id, email, password_hash, nombre, apellido, usuario, auth_provider, created_at)
         VALUES (?, ?, ?, ?, ?, ?, 'password', ?)`,
        [id, email, hash, nombre, apellido, usuario, nowIso()]
      );
    } catch (error) {
      if (String(error?.message || '').toLowerCase().includes('unique')) {
        throw new HttpError(409, 'Este correo electrónico ya está registrado');
      }
      throw error;
    }
    const user = await db.get('SELECT * FROM users WHERE id = ?', [id]);
    const token = await createSession(id);
    res.status(201).json({ token, user: serializeAppUser(user), profile: serializeProfile(user) });
  }));

  app.post('/api/auth/login', wrap(async (req, res) => {
    const email = normalizeEmail(req.body?.email);
    const password = String(req.body?.password || '');
    const user = await db.get('SELECT * FROM users WHERE email = ?', [email]);
    if (!user) throw new HttpError(401, 'Correo o contraseña incorrectos');
    const ok = await bcrypt.compare(password, user.password_hash);
    if (!ok) throw new HttpError(401, 'Correo o contraseña incorrectos');
    const token = await createSession(user.id);
    res.json({ token, user: serializeAppUser(user), profile: serializeProfile(user) });
  }));

  app.post('/api/auth/forgot-password', wrap(async (req, res) => {
    res.json({
      message: 'Esta instalación no envía correos. Pide a quien administra el servidor que restablezca tu contraseña.',
    });
  }));

  app.use('/api', authMiddleware);

  app.post('/api/auth/logout', wrap(async (req, res) => {
    await db.run('DELETE FROM sessions WHERE token_hash = ?', [req.tokenHash]);
    res.status(204).end();
  }));

  app.get('/api/auth/me', wrap(async (req, res) => {
    res.json({ user: serializeAppUser(req.user), profile: serializeProfile(req.user) });
  }));

  app.patch('/api/auth/profile', wrap(async (req, res) => {
    const nombre = String(req.body?.nombre ?? req.user.nombre).trim();
    const apellido = String(req.body?.apellido ?? req.user.apellido).trim();
    const usuarioRaw = req.body?.usuario;
    const usuario = usuarioRaw === null || usuarioRaw === undefined || String(usuarioRaw).trim() === ''
      ? null
      : String(usuarioRaw).trim();
    if (!nombre || !apellido) throw new HttpError(400, 'El nombre y los apellidos son obligatorios');
    await db.run(
      'UPDATE users SET nombre = ?, apellido = ?, usuario = ? WHERE id = ?',
      [nombre, apellido, usuario, req.user.id]
    );
    const fullName = `${nombre} ${apellido}`.trim();
    await db.run('UPDATE team_members SET user_name = ? WHERE user_id = ?', [fullName, req.user.id]);
    const user = await db.get('SELECT * FROM users WHERE id = ?', [req.user.id]);
    res.json({ user: serializeAppUser(user), profile: serializeProfile(user) });
  }));

  // ==================== TEAMS ====================

  app.post('/api/teams', wrap(async (req, res) => {
    const nombre = String(req.body?.nombre || '').trim();
    if (!nombre) throw new HttpError(400, 'El nombre del equipo no puede estar vacío');
    const userId = req.user.id;
    const userName = `${req.user.nombre} ${req.user.apellido}`.trim();
    const teamId = newId();
    const now = nowIso();
    let code = generateInvitationCode();
    for (let i = 0; i < 5; i++) {
      const used = await db.get('SELECT code FROM invites WHERE code = ?', [code]);
      if (!used) break;
      code = generateInvitationCode();
    }
    await db.tx(async (tx) => {
      await tx.run(
        `INSERT INTO teams (id, nombre, creado_por, created_at, invitation_code, invitation_active, accepting_members)
         VALUES (?, ?, ?, ?, ?, 1, 1)`,
        [teamId, nombre, userId, now, code]
      );
      await tx.run(
        `INSERT INTO team_members (id, team_id, user_id, rol, estado, joined_at, user_name, user_email, user_photo_url, invite_code)
         VALUES (?, ?, ?, 'admin', 'activo', ?, ?, ?, ?, ?)`,
        [`${teamId}_${userId}`, teamId, userId, now, userName, req.user.email, req.user.photo_url || null, code]
      );
      await tx.run('INSERT INTO invites (code, team_id) VALUES (?, ?)', [code, teamId]);
    });
    const team = await db.get('SELECT * FROM teams WHERE id = ?', [teamId]);
    res.status(201).json(serializeTeam(team));
  }));

  app.get('/api/teams', wrap(async (req, res) => {
    const rows = await db.all(
      `SELECT t.* FROM teams t
       JOIN team_members m ON m.team_id = t.id
       WHERE m.user_id = ? AND m.estado = 'activo'
       ORDER BY m.joined_at ASC`,
      [req.user.id]
    );
    res.json(rows.map(serializeTeam));
  }));

  app.get('/api/teams/:id', wrap(async (req, res) => {
    await requireMembership(req.params.id, req.user.id);
    res.json(serializeTeam(await getTeamOrThrow(req.params.id)));
  }));

  app.post('/api/teams/join', wrap(async (req, res) => {
    const code = String(req.body?.code || '').trim().toUpperCase();
    if (!/^[A-Z0-9]{6,8}$/.test(code)) {
      throw new HttpError(400, 'Código de invitación inválido o inactivo');
    }
    const userId = req.user.id;
    const userName = `${req.user.nombre} ${req.user.apellido}`.trim();
    const result = await db.tx(async (tx) => {
      const invite = await tx.get('SELECT * FROM invites WHERE code = ?', [code]);
      if (!invite) throw new HttpError(400, 'Código de invitación inválido o inactivo');
      const team = await tx.get('SELECT * FROM teams WHERE id = ?', [invite.team_id]);
      if (!team || !team.accepting_members || !team.invitation_active) {
        throw new HttpError(403, 'El equipo no acepta nuevos miembros o el código ya no es válido');
      }
      const existing = await tx.get(
        'SELECT id FROM team_members WHERE team_id = ? AND user_id = ?',
        [team.id, userId]
      );
      if (existing) throw new HttpError(409, 'Ya eres miembro de este equipo');
      await tx.run(
        `INSERT INTO team_members (id, team_id, user_id, rol, estado, joined_at, user_name, user_email, user_photo_url, invite_code)
         VALUES (?, ?, ?, 'jugador', 'activo', ?, ?, ?, ?, ?)`,
        [`${team.id}_${userId}`, team.id, userId, nowIso(), userName, req.user.email, req.user.photo_url || null, code]
      );
      return team;
    });
    res.status(201).json(serializeTeam(result));
  }));

  app.post('/api/teams/:id/new-invite', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id, { admin: true });
    const team = await getTeamOrThrow(teamId);
    let code = generateInvitationCode();
    for (let i = 0; i < 5; i++) {
      const used = await db.get('SELECT code FROM invites WHERE code = ?', [code]);
      if (!used) break;
      code = generateInvitationCode();
    }
    await db.tx(async (tx) => {
      await tx.run('UPDATE teams SET invitation_code = ?, invitation_active = 1 WHERE id = ?', [code, teamId]);
      if (team.invitation_code) {
        await tx.run('DELETE FROM invites WHERE code = ?', [team.invitation_code]);
      }
      await tx.run('INSERT INTO invites (code, team_id) VALUES (?, ?)', [code, teamId]);
    });
    res.json({ code, team: serializeTeam(await getTeamOrThrow(teamId)) });
  }));

  app.post('/api/teams/:id/accepting-members', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id, { admin: true });
    const accepting = req.body?.accepting === true || req.body?.accepting === 1;
    await db.run('UPDATE teams SET accepting_members = ? WHERE id = ?', [accepting ? 1 : 0, teamId]);
    res.json(serializeTeam(await getTeamOrThrow(teamId)));
  }));

  app.get('/api/teams/:id/members', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    const rows = await db.all(
      "SELECT * FROM team_members WHERE team_id = ? AND estado = 'activo' ORDER BY joined_at ASC",
      [teamId]
    );
    res.json(rows.map(serializeMember));
  }));

  app.get('/api/teams/:id/members/:userId/role', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    const member = await db.get(
      'SELECT rol FROM team_members WHERE team_id = ? AND user_id = ? AND estado = ?',
      [teamId, req.params.userId, 'activo']
    );
    res.json({ rol: member?.rol || 'jugador' });
  }));

  app.patch('/api/teams/:id/members/:userId', wrap(async (req, res) => {
    const teamId = req.params.id;
    const targetUserId = req.params.userId;
    const newRole = String(req.body?.rol || '');
    if (!['admin', 'jugador'].includes(newRole)) throw new HttpError(400, 'Rol no válido');
    await requireMembership(teamId, req.user.id, { admin: true });
    const target = await db.get(
      'SELECT * FROM team_members WHERE team_id = ? AND user_id = ? AND estado = ?',
      [teamId, targetUserId, 'activo']
    );
    if (!target) throw new HttpError(404, 'Miembro no encontrado');
    if (target.rol === 'admin' && newRole !== 'admin') {
      const admins = await db.all(
        "SELECT user_id FROM team_members WHERE team_id = ? AND estado = 'activo' AND rol = 'admin'",
        [teamId]
      );
      if (admins.length <= 1) throw new HttpError(400, 'El equipo necesita al menos un administrador');
    }
    await db.run(
      'UPDATE team_members SET rol = ? WHERE team_id = ? AND user_id = ?',
      [newRole, teamId, targetUserId]
    );
    const updated = await db.get(
      'SELECT * FROM team_members WHERE team_id = ? AND user_id = ?',
      [teamId, targetUserId]
    );
    res.json(serializeMember(updated));
  }));

  app.post('/api/teams/:id/leave', wrap(async (req, res) => {
    const teamId = req.params.id;
    const userId = req.user.id;
    const teamBefore = await getTeamOrThrow(teamId);
    let photoPathToDelete = null;
    const result = await db.tx(async (tx) => {
      const member = await requireMembership(teamId, userId, { tx });
      const fullName = member.user_name || `${req.user.nombre} ${req.user.apellido}`.trim();
      await transferPlayerToTemp(tx, teamId, userId, fullName, userId);
      const active = await tx.all(
        "SELECT * FROM team_members WHERE team_id = ? AND estado = 'activo'",
        [teamId]
      );
      const isLastMember = active.length <= 1;
      const isAdmin = member.rol === 'admin';
      const otherAdmins = active.filter((m) => m.user_id !== userId && m.rol === 'admin');
      const shouldDeleteTeam = isLastMember || (isAdmin && otherAdmins.length === 0);
      if (shouldDeleteTeam) {
        photoPathToDelete = teamBefore.photo_path || null;
        await deleteTeamRows(tx, teamId);
        return { deletedTeam: true };
      }
      await tx.run('DELETE FROM team_members WHERE team_id = ? AND user_id = ?', [teamId, userId]);
      return { deletedTeam: false };
    });
    if (result.deletedTeam && photoPathToDelete) removeUploadFile(dataDir, photoPathToDelete);
    res.json(result);
  }));

  app.post('/api/teams/:id/kick', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id, { admin: true });
    const targetUserId = String(req.body?.userId || '');
    if (!targetUserId) throw new HttpError(400, 'Falta el usuario a expulsar');
    if (targetUserId === req.user.id) throw new HttpError(400, 'No puedes expulsarte a ti mismo; usa abandonar equipo');
    await db.tx(async (tx) => {
      const target = await tx.get(
        'SELECT * FROM team_members WHERE team_id = ? AND user_id = ? AND estado = ?',
        [teamId, targetUserId, 'activo']
      );
      if (!target) throw new HttpError(404, 'Miembro no encontrado');
      const fullName = target.user_name || '';
      await transferPlayerToTemp(tx, teamId, targetUserId, fullName, 'admin_kick');
      await tx.run('DELETE FROM team_members WHERE team_id = ? AND user_id = ?', [teamId, targetUserId]);
    });
    res.json({ ok: true });
  }));

  app.post('/api/teams/:id/photo', express.raw({ type: ['image/jpeg', 'image/png', 'image/webp'], limit: '2mb' }), wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id, { admin: true });
    const team = await getTeamOrThrow(teamId);
    if (!Buffer.isBuffer(req.body) || req.body.length === 0) {
      throw new HttpError(400, 'Envía la imagen como cuerpo binario (image/jpeg, image/png o image/webp)');
    }
    if (req.body.length > 2 * 1024 * 1024) throw new HttpError(413, 'La imagen supera los 2 MB');
    const detected = detectImageType(req.body, req.headers['content-type']);
    if (!detected) throw new HttpError(400, 'Solo se permiten imágenes JPG, PNG o WEBP');
    const filename = `${teamId}_${crypto.randomBytes(6).toString('hex')}.${detected.ext}`;
    const relativePath = `team-photos/${filename}`;
    const absolutePath = path.join(uploadsDir, relativePath);
    fs.mkdirSync(path.dirname(absolutePath), { recursive: true });
    fs.writeFileSync(absolutePath, req.body);
    const url = `${baseUrl(req)}/uploads/${relativePath}`;
    const oldPath = team.photo_path;
    await db.run('UPDATE teams SET photo_url = ?, photo_path = ? WHERE id = ?', [url, relativePath, teamId]);
    if (oldPath) removeUploadFile(dataDir, oldPath);
    res.status(201).json({ url, path: relativePath, team: serializeTeam(await getTeamOrThrow(teamId)) });
  }));

  app.delete('/api/teams/:id/photo', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id, { admin: true });
    const team = await getTeamOrThrow(teamId);
    await db.run('UPDATE teams SET photo_url = NULL, photo_path = NULL WHERE id = ?', [teamId]);
    if (team.photo_path) removeUploadFile(dataDir, team.photo_path);
    res.json(serializeTeam(await getTeamOrThrow(teamId)));
  }));

  // ==================== SANCTIONS ====================

  app.get('/api/teams/:id/sanctions', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    const rows = await db.all('SELECT * FROM sanctions WHERE team_id = ? ORDER BY nombre ASC', [teamId]);
    res.json(rows.map(serializeSanction));
  }));

  app.post('/api/teams/:id/sanctions', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id, { admin: true });
    const nombre = String(req.body?.nombre || '').trim();
    const monto = Number(req.body?.monto);
    if (!nombre) throw new HttpError(400, 'El nombre de la sanción es obligatorio');
    if (!Number.isFinite(monto) || monto < 0) throw new HttpError(400, 'Monto no válido');
    const id = newId();
    const tieneMultiplicador = Boolean(req.body?.tieneMultiplicador);
    const valorRaw = req.body?.valorMultiplicador;
    const valorMultiplicador = valorRaw === null || valorRaw === undefined || valorRaw === ''
      ? null
      : Number(valorRaw);
    await db.run(
      `INSERT INTO sanctions (id, team_id, nombre, monto, descripcion_incremento, created_at, tiene_multiplicador, unidad_multiplicador, valor_multiplicador)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        id, teamId, nombre, monto, req.body?.descripcionIncremento ?? null, nowIso(),
        tieneMultiplicador ? 1 : 0, req.body?.unidadMultiplicador ?? null,
        valorMultiplicador === null || Number.isFinite(valorMultiplicador) ? valorMultiplicador : null,
      ]
    );
    res.status(201).json(serializeSanction(await db.get('SELECT * FROM sanctions WHERE id = ?', [id])));
  }));

  app.patch('/api/sanctions/:id', wrap(async (req, res) => {
    const sanction = await db.get('SELECT * FROM sanctions WHERE id = ?', [req.params.id]);
    if (!sanction) throw new HttpError(404, 'Sanción no encontrada');
    await requireMembership(sanction.team_id, req.user.id, { admin: true });
    const nombre = String(req.body?.nombre ?? sanction.nombre).trim();
    const monto = Number(req.body?.monto ?? sanction.monto);
    if (!nombre) throw new HttpError(400, 'El nombre de la sanción es obligatorio');
    if (!Number.isFinite(monto) || monto < 0) throw new HttpError(400, 'Monto no válido');
    const descripcion = req.body?.descripcionIncremento !== undefined
      ? req.body.descripcionIncremento
      : sanction.descripcion_incremento;
    const tieneMultiplicador = req.body?.tieneMultiplicador !== undefined
      ? (req.body.tieneMultiplicador ? 1 : 0)
      : sanction.tiene_multiplicador;
    const unidad = req.body?.unidadMultiplicador !== undefined
      ? req.body.unidadMultiplicador
      : sanction.unidad_multiplicador;
    const valorRaw = req.body?.valorMultiplicador !== undefined
      ? req.body.valorMultiplicador
      : sanction.valor_multiplicador;
    const valor = valorRaw === null || valorRaw === undefined || valorRaw === '' ? null : Number(valorRaw);
    await db.run(
      `UPDATE sanctions SET nombre = ?, monto = ?, descripcion_incremento = ?, tiene_multiplicador = ?, unidad_multiplicador = ?, valor_multiplicador = ?
       WHERE id = ?`,
      [nombre, monto, descripcion, tieneMultiplicador, unidad, valor, sanction.id]
    );
    res.json(serializeSanction(await db.get('SELECT * FROM sanctions WHERE id = ?', [sanction.id])));
  }));

  app.delete('/api/sanctions/:id', wrap(async (req, res) => {
    const sanction = await db.get('SELECT * FROM sanctions WHERE id = ?', [req.params.id]);
    if (!sanction) throw new HttpError(404, 'Sanción no encontrada');
    await requireMembership(sanction.team_id, req.user.id, { admin: true });
    await db.run('DELETE FROM sanctions WHERE id = ?', [sanction.id]);
    res.status(204).end();
  }));

  // ==================== TEMP PLAYERS ====================

  app.get('/api/teams/:id/temp-players', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    const rows = await db.all('SELECT * FROM temp_players WHERE team_id = ? ORDER BY created_at ASC', [teamId]);
    res.json(rows.map(serializeTempPlayer));
  }));

  app.post('/api/teams/:id/temp-players', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id, { admin: true });
    const nombre = String(req.body?.nombre || '').trim();
    const apellido = String(req.body?.apellido || '').trim();
    if (!nombre || !apellido) throw new HttpError(400, 'Nombre y apellido son obligatorios');
    const id = newId();
    await db.run(
      `INSERT INTO temp_players (id, team_id, nombre, apellido, original_user_id, created_at, created_by)
       VALUES (?, ?, ?, ?, NULL, ?, ?)`,
      [id, teamId, nombre, apellido, nowIso(), req.user.id]
    );
    res.status(201).json(serializeTempPlayer(await db.get('SELECT * FROM temp_players WHERE id = ?', [id])));
  }));

  app.delete('/api/temp-players/:id', wrap(async (req, res) => {
    const temp = await db.get('SELECT * FROM temp_players WHERE id = ?', [req.params.id]);
    if (!temp) throw new HttpError(404, 'Jugador temporal no encontrado');
    await requireMembership(temp.team_id, req.user.id, { admin: true });
    await db.tx(async (tx) => {
      await tx.run(
        `DELETE FROM payments WHERE team_id = ? AND (temp_player_id = ? OR jugador_id = ? OR fine_id IN (SELECT id FROM fines WHERE temp_player_id = ?))`,
        [temp.team_id, temp.id, temp.id, temp.id]
      );
      await tx.run('DELETE FROM fines WHERE team_id = ? AND (temp_player_id = ? OR jugador_id = ?)', [temp.team_id, temp.id, temp.id]);
      await tx.run('DELETE FROM temp_players WHERE id = ?', [temp.id]);
    });
    res.status(204).end();
  }));

  app.post('/api/temp-players/:id/link', wrap(async (req, res) => {
    const temp = await db.get('SELECT * FROM temp_players WHERE id = ?', [req.params.id]);
    if (!temp) throw new HttpError(404, 'Jugador temporal no encontrado');
    await requireMembership(temp.team_id, req.user.id, { admin: true });
    const userId = String(req.body?.userId || '');
    if (!userId) throw new HttpError(400, 'Falta el usuario de destino');
    const target = await db.get(
      'SELECT * FROM team_members WHERE team_id = ? AND user_id = ? AND estado = ?',
      [temp.team_id, userId, 'activo']
    );
    if (!target) throw new HttpError(404, 'El usuario de destino no es miembro activo del equipo');
    const userName = String(req.body?.userName || target.user_name || '').trim();
    const result = await db.tx(async (tx) => {
      const fines = await tx.run(
        'UPDATE fines SET jugador_id = ?, jugador_name = ?, temp_player_id = NULL WHERE team_id = ? AND temp_player_id = ?',
        [userId, userName, temp.team_id, temp.id]
      );
      const payments = await tx.run(
        'UPDATE payments SET jugador_id = ?, jugador_name = ?, temp_player_id = NULL WHERE team_id = ? AND (temp_player_id = ? OR jugador_id = ?)',
        [userId, userName, temp.team_id, temp.id, temp.id]
      );
      await tx.run('DELETE FROM temp_players WHERE id = ?', [temp.id]);
      return { fines: fines.changes, payments: payments.changes };
    });
    res.json(result);
  }));

  // ==================== FINES ====================

  app.get('/api/teams/:id/fines', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    let sql = 'SELECT * FROM fines WHERE team_id = ?';
    const params = [teamId];
    if (req.query.estado) {
      sql += ' AND estado = ?';
      params.push(String(req.query.estado));
    }
    sql += ' ORDER BY created_at DESC';
    const rows = await db.all(sql, params);
    res.json(rows.map(serializeFine));
  }));

  app.post('/api/teams/:id/fines', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id, { admin: true });
    const monto = Number(req.body?.monto);
    if (!Number.isFinite(monto) || monto <= 0) throw new HttpError(400, 'El monto de la multa debe ser mayor que cero');
    const jugadorId = req.body?.jugadorId || null;
    const tempPlayerId = req.body?.tempPlayerId || null;
    if (!jugadorId && !tempPlayerId) throw new HttpError(400, 'Selecciona un jugador');
    const id = newId();
    const cantidadRaw = req.body?.cantidadMultiplicador;
    const cantidad = cantidadRaw === null || cantidadRaw === undefined || cantidadRaw === ''
      ? null
      : Number(cantidadRaw);
    await db.run(
      `INSERT INTO fines (id, team_id, jugador_id, temp_player_id, sancion_id, monto, monto_pagado, monto_pendiente, estado, notas, created_at, creado_por, jugador_name, sancion_name, cantidad_multiplicador, detalle_calculo)
       VALUES (?, ?, ?, ?, ?, ?, 0, ?, 'pendiente', ?, ?, ?, ?, ?, ?, ?)`,
      [
        id, teamId, jugadorId, tempPlayerId, req.body?.sancionId || null, monto, monto,
        req.body?.notas ?? null, nowIso(), req.user.id,
        String(req.body?.jugadorName || ''), String(req.body?.sancionName || ''),
        cantidad === null || Number.isFinite(cantidad) ? cantidad : null,
        req.body?.detalleCalculo ?? null,
      ]
    );
    res.status(201).json(serializeFine(await db.get('SELECT * FROM fines WHERE id = ?', [id])));
  }));

  app.get('/api/fines/:id', wrap(async (req, res) => {
    const fine = await db.get('SELECT * FROM fines WHERE id = ?', [req.params.id]);
    if (!fine) throw new HttpError(404, 'Multa no encontrada');
    await requireMembership(fine.team_id, req.user.id);
    res.json(serializeFine(fine));
  }));

  app.delete('/api/fines/:id', wrap(async (req, res) => {
    const fine = await db.get('SELECT * FROM fines WHERE id = ?', [req.params.id]);
    if (!fine) throw new HttpError(404, 'Multa no encontrada');
    await requireMembership(fine.team_id, req.user.id, { admin: true });
    await db.tx(async (tx) => {
      await tx.run('DELETE FROM payments WHERE team_id = ? AND fine_id = ?', [fine.team_id, fine.id]);
      await tx.run('DELETE FROM fines WHERE id = ?', [fine.id]);
    });
    res.status(204).end();
  }));

  app.get('/api/teams/:id/players/:userId/fines', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    const rows = await db.all(
      'SELECT * FROM fines WHERE team_id = ? AND jugador_id = ? ORDER BY created_at DESC',
      [teamId, req.params.userId]
    );
    res.json(rows.map(serializeFine));
  }));

  app.get('/api/teams/:id/stats', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    res.json(await computeStats(db, teamId));
  }));

  app.get('/api/teams/:id/players/:userId/stats', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    res.json(await computeStats(db, teamId, req.params.userId));
  }));

  app.get('/api/teams/:id/financial-stats', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    const payments = await db.all('SELECT monto_pagado FROM payments WHERE team_id = ?', [teamId]);
    const expenses = await db.all('SELECT monto FROM expenses WHERE team_id = ?', [teamId]);
    const recaudado = round2(payments.reduce((sum, row) => sum + Number(row.monto_pagado || 0), 0));
    const gastado = round2(expenses.reduce((sum, row) => sum + Number(row.monto || 0), 0));
    res.json({ recaudado, gastado, disponible: round2(recaudado - gastado) });
  }));

  // ==================== PAYMENTS ====================

  app.get('/api/teams/:id/payments', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    const rows = await db.all(
      'SELECT * FROM payments WHERE team_id = ? ORDER BY fecha_pago DESC',
      [teamId]
    );
    res.json(rows.map(serializePayment));
  }));

  app.get('/api/teams/:id/fines/:fineId/payments', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    const rows = await db.all(
      'SELECT * FROM payments WHERE team_id = ? AND fine_id = ? ORDER BY fecha_pago DESC',
      [teamId, req.params.fineId]
    );
    res.json(rows.map(serializePayment));
  }));

  app.post('/api/fines/:id/payments', wrap(async (req, res) => {
    const fine = await db.get('SELECT * FROM fines WHERE id = ?', [req.params.id]);
    if (!fine) throw new HttpError(404, 'Multa no encontrada');
    await requireMembership(fine.team_id, req.user.id, { admin: true });
    const montoPagado = Number(req.body?.montoPagado);
    if (!Number.isFinite(montoPagado) || montoPagado <= 0) {
      throw new HttpError(400, 'El monto del pago debe ser mayor que cero');
    }
    const paymentId = newId();
    const now = nowIso();
    const result = await db.tx(async (tx) => {
      const current = await tx.get('SELECT * FROM fines WHERE id = ?', [fine.id]);
      const nuevoPagado = round2(Number(current.monto_pagado || 0) + montoPagado);
      let nuevoPendiente = round2(Number(current.monto || 0) - nuevoPagado);
      let nuevoEstado = 'pendiente';
      if (nuevoPendiente <= 0) {
        nuevoEstado = 'pagada';
        nuevoPendiente = 0;
      } else if (nuevoPagado > 0) {
        nuevoEstado = 'parcial';
      }
      const jugadorName = req.body?.jugadorName || current.jugador_name || '';
      await tx.run(
        `INSERT INTO payments (id, fine_id, team_id, jugador_id, temp_player_id, monto_pagado, fecha_pago, registrado_por, notas, jugador_name)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
        [
          paymentId, current.id, current.team_id, current.jugador_id || null,
          current.temp_player_id || null, montoPagado, now, req.user.id,
          req.body?.notas ?? null, jugadorName,
        ]
      );
      await tx.run(
        'UPDATE fines SET monto_pagado = ?, monto_pendiente = ?, estado = ? WHERE id = ?',
        [nuevoPagado, nuevoPendiente, nuevoEstado, current.id]
      );
      return {
        payment: await tx.get('SELECT * FROM payments WHERE id = ?', [paymentId]),
        fine: await tx.get('SELECT * FROM fines WHERE id = ?', [current.id]),
      };
    });
    res.status(201).json({ payment: serializePayment(result.payment), fine: serializeFine(result.fine) });
  }));

  app.delete('/api/payments/:id', wrap(async (req, res) => {
    const payment = await db.get('SELECT * FROM payments WHERE id = ?', [req.params.id]);
    if (!payment) throw new HttpError(404, 'Pago no encontrado');
    await requireMembership(payment.team_id, req.user.id, { admin: true });
    await db.tx(async (tx) => {
      const fine = await tx.get('SELECT * FROM fines WHERE id = ?', [payment.fine_id]);
      if (!fine) throw new HttpError(404, 'Multa asociada no encontrada');
      let nuevoPagado = round2(Number(fine.monto_pagado || 0) - Number(payment.monto_pagado || 0));
      if (nuevoPagado < 0) nuevoPagado = 0;
      const montoTotal = Number(fine.monto || 0);
      const nuevoPendiente = round2(montoTotal - nuevoPagado);
      let nuevoEstado = 'pendiente';
      if (nuevoPagado <= 0) nuevoEstado = 'pendiente';
      else if (nuevoPagado >= montoTotal) nuevoEstado = 'pagada';
      else nuevoEstado = 'parcial';
      await tx.run(
        'UPDATE fines SET monto_pagado = ?, monto_pendiente = ?, estado = ? WHERE id = ?',
        [nuevoPagado, nuevoPendiente, nuevoEstado, fine.id]
      );
      await tx.run('DELETE FROM payments WHERE id = ?', [payment.id]);
    });
    res.status(204).end();
  }));

  // ==================== EXPENSES ====================

  app.get('/api/teams/:id/expenses', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id);
    const rows = await db.all('SELECT * FROM expenses WHERE team_id = ? ORDER BY fecha DESC', [teamId]);
    res.json(rows.map(serializeExpense));
  }));

  app.post('/api/teams/:id/expenses', wrap(async (req, res) => {
    const teamId = req.params.id;
    await requireMembership(teamId, req.user.id, { admin: true });
    const monto = Number(req.body?.monto);
    const concepto = String(req.body?.concepto || '').trim();
    if (!Number.isFinite(monto) || monto <= 0) throw new HttpError(400, 'El monto del gasto debe ser mayor que cero');
    if (!concepto) throw new HttpError(400, 'El concepto es obligatorio');
    const id = newId();
    const registradoPor = String(req.body?.registradoPor || req.user.id);
    const registradoPorNombre = String(
      req.body?.registradoPorNombre || `${req.user.nombre} ${req.user.apellido}`.trim()
    );
    await db.run(
      `INSERT INTO expenses (id, team_id, monto, concepto, descripcion, fecha, registrado_por, registrado_por_nombre)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      [id, teamId, monto, concepto, req.body?.descripcion ?? null, nowIso(), registradoPor, registradoPorNombre]
    );
    res.status(201).json(serializeExpense(await db.get('SELECT * FROM expenses WHERE id = ?', [id])));
  }));

  app.patch('/api/expenses/:id', wrap(async (req, res) => {
    const expense = await db.get('SELECT * FROM expenses WHERE id = ?', [req.params.id]);
    if (!expense) throw new HttpError(404, 'Gasto no encontrado');
    await requireMembership(expense.team_id, req.user.id, { admin: true });
    const monto = Number(req.body?.monto ?? expense.monto);
    const concepto = String(req.body?.concepto ?? expense.concepto).trim();
    if (!Number.isFinite(monto) || monto <= 0) throw new HttpError(400, 'El monto del gasto debe ser mayor que cero');
    if (!concepto) throw new HttpError(400, 'El concepto es obligatorio');
    const descripcion = req.body?.descripcion !== undefined ? req.body.descripcion : expense.descripcion;
    await db.run(
      'UPDATE expenses SET monto = ?, concepto = ?, descripcion = ? WHERE id = ?',
      [monto, concepto, descripcion, expense.id]
    );
    res.json(serializeExpense(await db.get('SELECT * FROM expenses WHERE id = ?', [expense.id])));
  }));

  app.delete('/api/expenses/:id', wrap(async (req, res) => {
    const expense = await db.get('SELECT * FROM expenses WHERE id = ?', [req.params.id]);
    if (!expense) throw new HttpError(404, 'Gasto no encontrado');
    await requireMembership(expense.team_id, req.user.id, { admin: true });
    await db.run('DELETE FROM expenses WHERE id = ?', [expense.id]);
    res.status(204).end();
  }));

  // ==================== API 404 y web compilada ====================

  app.use('/api', (req, res, next) => next(new HttpError(404, 'Ruta no encontrada')));

  if (webDir && fs.existsSync(path.join(webDir, 'index.html'))) {
    app.use(express.static(webDir, { index: 'index.html' }));
    app.get('*', (req, res, next) => {
      if (req.path.startsWith('/uploads/')) return next();
      res.sendFile(path.join(webDir, 'index.html'));
    });
  } else {
    app.get('/', (req, res) => {
      res.type('text/plain; charset=utf-8').send(
        'MuniPay API funcionando.\n' +
        'La interfaz web no está compilada en build/web. Compílala con "flutter build web --release" ' +
        'o arranca con docker compose, que la compila por ti.\n' +
        'Prueba de salud: GET /api/health\n'
      );
    });
  }

  app.use((err, req, res, next) => {
    if (res.headersSent) return next(err);
    if (err instanceof HttpError) {
      return res.status(err.status).json({ error: err.message });
    }
    if (err?.type === 'entity.too.large') {
      return res.status(413).json({ error: 'El cuerpo de la petición es demasiado grande' });
    }
    if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
      return res.status(400).json({ error: 'JSON no válido' });
    }
    if (err?.status === 404) {
      return res.status(404).json({ error: 'No encontrado' });
    }
    console.error('[ERROR]', err);
    return res.status(500).json({ error: 'Error interno del servidor' });
  });

  return app;
}

module.exports = { createApp, HttpError, serializeProfile, serializeAppUser };
