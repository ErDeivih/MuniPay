const fs = require('node:fs');
const path = require('node:path');

const SCHEMA = [
  `CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    email TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    nombre TEXT NOT NULL DEFAULT '',
    apellido TEXT NOT NULL DEFAULT '',
    usuario TEXT,
    photo_url TEXT,
    auth_provider TEXT NOT NULL DEFAULT 'password',
    created_at TEXT NOT NULL
  )`,
  `CREATE TABLE IF NOT EXISTS sessions (
    token_hash TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    created_at TEXT NOT NULL,
    expires_at TEXT NOT NULL
  )`,
  `CREATE TABLE IF NOT EXISTS teams (
    id TEXT PRIMARY KEY,
    nombre TEXT NOT NULL,
    creado_por TEXT NOT NULL,
    created_at TEXT NOT NULL,
    invitation_code TEXT UNIQUE,
    invitation_active INTEGER NOT NULL DEFAULT 1,
    accepting_members INTEGER NOT NULL DEFAULT 1,
    photo_url TEXT,
    photo_path TEXT
  )`,
  `CREATE TABLE IF NOT EXISTS team_members (
    id TEXT PRIMARY KEY,
    team_id TEXT NOT NULL,
    user_id TEXT NOT NULL,
    rol TEXT NOT NULL DEFAULT 'jugador',
    estado TEXT NOT NULL DEFAULT 'activo',
    joined_at TEXT NOT NULL,
    user_name TEXT NOT NULL DEFAULT '',
    user_email TEXT NOT NULL DEFAULT '',
    user_photo_url TEXT,
    invite_code TEXT,
    UNIQUE (team_id, user_id)
  )`,
  `CREATE TABLE IF NOT EXISTS invites (
    code TEXT PRIMARY KEY,
    team_id TEXT NOT NULL
  )`,
  `CREATE TABLE IF NOT EXISTS sanctions (
    id TEXT PRIMARY KEY,
    team_id TEXT NOT NULL,
    nombre TEXT NOT NULL,
    monto REAL NOT NULL DEFAULT 0,
    descripcion_incremento TEXT,
    created_at TEXT NOT NULL,
    tiene_multiplicador INTEGER NOT NULL DEFAULT 0,
    unidad_multiplicador TEXT,
    valor_multiplicador REAL
  )`,
  `CREATE TABLE IF NOT EXISTS temp_players (
    id TEXT PRIMARY KEY,
    team_id TEXT NOT NULL,
    nombre TEXT NOT NULL DEFAULT '',
    apellido TEXT NOT NULL DEFAULT '',
    original_user_id TEXT,
    created_at TEXT NOT NULL,
    created_by TEXT
  )`,
  `CREATE TABLE IF NOT EXISTS fines (
    id TEXT PRIMARY KEY,
    team_id TEXT NOT NULL,
    jugador_id TEXT,
    temp_player_id TEXT,
    sancion_id TEXT,
    monto REAL NOT NULL DEFAULT 0,
    monto_pagado REAL NOT NULL DEFAULT 0,
    monto_pendiente REAL NOT NULL DEFAULT 0,
    estado TEXT NOT NULL DEFAULT 'pendiente',
    notas TEXT,
    created_at TEXT NOT NULL,
    creado_por TEXT NOT NULL,
    jugador_name TEXT NOT NULL DEFAULT '',
    sancion_name TEXT NOT NULL DEFAULT '',
    cantidad_multiplicador REAL,
    detalle_calculo TEXT
  )`,
  `CREATE TABLE IF NOT EXISTS payments (
    id TEXT PRIMARY KEY,
    fine_id TEXT NOT NULL,
    team_id TEXT NOT NULL,
    jugador_id TEXT,
    temp_player_id TEXT,
    monto_pagado REAL NOT NULL DEFAULT 0,
    fecha_pago TEXT NOT NULL,
    registrado_por TEXT NOT NULL,
    notas TEXT,
    jugador_name TEXT NOT NULL DEFAULT ''
  )`,
  `CREATE TABLE IF NOT EXISTS expenses (
    id TEXT PRIMARY KEY,
    team_id TEXT NOT NULL,
    monto REAL NOT NULL DEFAULT 0,
    concepto TEXT NOT NULL,
    descripcion TEXT,
    fecha TEXT NOT NULL,
    registrado_por TEXT NOT NULL,
    registrado_por_nombre TEXT NOT NULL DEFAULT ''
  )`,
  `CREATE INDEX IF NOT EXISTS idx_team_members_user ON team_members(user_id, estado)`,
  `CREATE INDEX IF NOT EXISTS idx_fines_team ON fines(team_id, created_at)`,
  `CREATE INDEX IF NOT EXISTS idx_payments_team ON payments(team_id, fecha_pago)`,
  `CREATE INDEX IF NOT EXISTS idx_expenses_team ON expenses(team_id, fecha)`,
  `CREATE INDEX IF NOT EXISTS idx_sanctions_team ON sanctions(team_id, nombre)`,
];

function normalizeValue(value) {
  if (value === undefined) return null;
  if (typeof value === 'boolean') return value ? 1 : 0;
  return value;
}

function normalizeParams(params) {
  return (params || []).map(normalizeValue);
}

function makeSqliteAdapter(filePath) {
  const { DatabaseSync } = require('node:sqlite');
  const resolved = path.resolve(filePath);
  fs.mkdirSync(path.dirname(resolved), { recursive: true });
  const raw = new DatabaseSync(resolved);
  raw.exec('PRAGMA journal_mode = WAL;');
  raw.exec('PRAGMA foreign_keys = ON;');
  let queue = Promise.resolve();

  function enqueue(fn) {
    const next = queue.then(fn, fn);
    queue = next.catch(() => {});
    return next;
  }

  function allSync(sql, params) {
    return raw.prepare(sql).all(...normalizeParams(params));
  }
  function getSync(sql, params) {
    return raw.prepare(sql).get(...normalizeParams(params));
  }
  function runSync(sql, params) {
    const result = raw.prepare(sql).run(...normalizeParams(params));
    return { changes: Number(result.changes), lastInsertRowid: result.lastInsertRowid };
  }

  const adapter = {
    kind: 'sqlite',
    async init() {
      for (const statement of SCHEMA) raw.exec(statement);
    },
    all(sql, params) {
      return enqueue(async () => allSync(sql, params));
    },
    get(sql, params) {
      return enqueue(async () => getSync(sql, params));
    },
    run(sql, params) {
      return enqueue(async () => runSync(sql, params));
    },
    tx(fn) {
      return enqueue(async () => {
        raw.exec('BEGIN IMMEDIATE');
        const tx = {
          all: async (sql, params) => allSync(sql, params),
          get: async (sql, params) => getSync(sql, params),
          run: async (sql, params) => runSync(sql, params),
        };
        try {
          const result = await fn(tx);
          raw.exec('COMMIT');
          return result;
        } catch (error) {
          try { raw.exec('ROLLBACK'); } catch (_) {}
          throw error;
        }
      });
    },
    async close() {
      await queue.catch(() => {});
      raw.close();
    },
  };
  return adapter;
}

function translatePlaceholders(sql) {
  let index = 0;
  return sql.replace(/\?/g, () => `$${++index}`);
}

function makePostgresAdapter(connectionString) {
  const { Pool } = require('pg');
  const pool = new Pool({ connectionString });

  function wrap(client) {
    return {
      async all(sql, params) {
        const result = await client.query(translatePlaceholders(sql), normalizeParams(params));
        return result.rows;
      },
      async get(sql, params) {
        const result = await client.query(translatePlaceholders(sql), normalizeParams(params));
        return result.rows[0];
      },
      async run(sql, params) {
        const result = await client.query(translatePlaceholders(sql), normalizeParams(params));
        return { changes: result.rowCount };
      },
    };
  }

  const base = wrap(pool);
  return {
    kind: 'postgres',
    async init() {
      for (const statement of SCHEMA) {
        // SQLite y PostgreSQL comparten este esquema (TEXT/INTEGER/REAL y IF NOT EXISTS).
        await pool.query(statement);
      }
    },
    all: base.all,
    get: base.get,
    run: base.run,
    async tx(fn) {
      const client = await pool.connect();
      const tx = wrap(client);
      try {
        await client.query('BEGIN');
        const result = await fn(tx);
        await client.query('COMMIT');
        return result;
      } catch (error) {
        try { await client.query('ROLLBACK'); } catch (_) {}
        throw error;
      } finally {
        client.release();
      }
    },
    async close() {
      await pool.end();
    },
  };
}

function createDb({ databaseUrl, databasePath } = {}) {
  if (databaseUrl && /^postgres(ql)?:\/\//i.test(databaseUrl)) {
    return makePostgresAdapter(databaseUrl);
  }
  const file = databasePath || path.join(process.cwd(), 'data', 'munipay.db');
  return makeSqliteAdapter(file);
}

module.exports = { createDb, SCHEMA };
