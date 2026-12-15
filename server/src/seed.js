const bcrypt = require('bcryptjs');
const { createDb } = require('./db');
const { loadConfig } = require('./config');

const DEMO_USERS = [
  {
    id: 'u_demo_admin',
    email: 'demo@munipay.local',
    password: 'DemoLocal2026!',
    nombre: 'Alba',
    apellido: 'Responsable',
    usuario: 'alba',
  },
  {
    id: 'u_demo_jugador',
    email: 'jugador@munipay.local',
    password: 'JugadorLocal2026!',
    nombre: 'Jugador',
    apellido: 'Demo',
    usuario: 'jugador',
  },
  {
    id: 'u_demo_maria',
    email: 'maria@munipay.local',
    password: 'MariaLocal2026!',
    nombre: 'María',
    apellido: 'López',
    usuario: 'maria',
  },
];

function daysAgo(days, hours = 0) {
  const date = new Date(Date.now() - ((days * 24 + hours) * 60 * 60 * 1000));
  return date.toISOString();
}

async function seedDemo(db, { bcryptRounds = 10 } = {}) {
  const existing = await db.get('SELECT id FROM users WHERE email = ?', ['demo@munipay.local']);
  if (existing) {
    return { skipped: true, users: 0, teams: 0 };
  }

  for (const user of DEMO_USERS) {
    const hash = await bcrypt.hash(user.password, bcryptRounds);
    await db.run(
      `INSERT INTO users (id, email, password_hash, nombre, apellido, usuario, auth_provider, created_at)
       VALUES (?, ?, ?, ?, ?, ?, 'password', ?)`,
      [user.id, user.email, hash, user.nombre, user.apellido, user.usuario, daysAgo(30)]
    );
  }

  const teamId = 't_demo';
  await db.run(
    `INSERT INTO teams (id, nombre, creado_por, created_at, invitation_code, invitation_active, accepting_members)
     VALUES (?, ?, ?, ?, ?, 1, 1)`,
    [teamId, 'Atlético Demo', 'u_demo_admin', daysAgo(25), 'DEMO2026']
  );
  await db.run('INSERT INTO invites (code, team_id) VALUES (?, ?)', ['DEMO2026', teamId]);

  const members = [
    ['u_demo_admin', 'admin', 'Alba Responsable', 'demo@munipay.local', 25],
    ['u_demo_jugador', 'jugador', 'Jugador Demo', 'jugador@munipay.local', 22],
    ['u_demo_maria', 'jugador', 'María López', 'maria@munipay.local', 18],
  ];
  for (const [userId, rol, userName, email, days] of members) {
    await db.run(
      `INSERT INTO team_members (id, team_id, user_id, rol, estado, joined_at, user_name, user_email, invite_code)
       VALUES (?, ?, ?, ?, 'activo', ?, ?, ?, ?)`,
      [`${teamId}_${userId}`, teamId, userId, rol, daysAgo(days), userName, email, 'DEMO2026']
    );
  }

  const sanctions = [
    ['s_demo_amarilla', 'Tarjeta amarilla', 2.0, null, 0, null, null],
    ['s_demo_roja', 'Tarjeta roja', 5.0, null, 0, null, null],
    ['s_demo_tarde', 'Llegar tarde', 1.0, null, 1, 'minutos', 0.1],
    ['s_demo_material', 'Olvidar material', 1.5, null, 0, null, null],
    ['s_demo_falta', 'Falta a entrenamiento', 3.0, null, 0, null, null],
  ];
  for (const [id, nombre, monto, desc, tieneMult, unidad, valor] of sanctions) {
    await db.run(
      `INSERT INTO sanctions (id, team_id, nombre, monto, descripcion_incremento, created_at, tiene_multiplicador, unidad_multiplicador, valor_multiplicador)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [id, teamId, nombre, monto, desc, daysAgo(20), tieneMult, unidad, valor]
    );
  }

  await db.run(
    `INSERT INTO temp_players (id, team_id, nombre, apellido, original_user_id, created_at, created_by)
     VALUES (?, ?, ?, ?, NULL, ?, ?)`,
    ['tp_demo_ivan', teamId, 'Iván', 'Temporal', daysAgo(9), 'u_demo_admin']
  );

  const fines = [
    ['f_demo_1', 'u_demo_jugador', null, 's_demo_amarilla', 2.0, 2.0, 0, 'pagada', 'Jugador Demo', 'Tarjeta amarilla', null, null, 15],
    ['f_demo_2', 'u_demo_jugador', null, 's_demo_roja', 5.0, 3.0, 2.0, 'parcial', 'Jugador Demo', 'Tarjeta roja', null, null, 11],
    ['f_demo_3', 'u_demo_jugador', null, 's_demo_tarde', 2.5, 0, 2.5, 'pendiente', 'Jugador Demo', 'Llegar tarde', 15, 'Base: $1.00 + 15 minutos × $0.10 = $2.50', 6],
    ['f_demo_4', null, 'tp_demo_ivan', 's_demo_material', 1.5, 0.5, 1.0, 'parcial', 'Iván Temporal', 'Olvidar material', null, null, 4],
    ['f_demo_5', 'u_demo_maria', null, 's_demo_falta', 3.0, 0, 3.0, 'pendiente', 'María López', 'Falta a entrenamiento', null, null, 2],
    ['f_demo_6', 'u_demo_jugador', null, 's_demo_material', 1.5, 1.5, 0, 'pagada', 'Jugador Demo', 'Olvidar material', null, null, 8],
    ['f_demo_7', 'u_demo_maria', null, 's_demo_roja', 5.0, 5.0, 0, 'pagada', 'María López', 'Tarjeta roja', null, null, 13],
    ['f_demo_8', 'u_demo_maria', null, 's_demo_amarilla', 2.0, 2.0, 0, 'pagada', 'María López', 'Tarjeta amarilla', null, null, 7],
    ['f_demo_9', 'u_demo_jugador', null, 's_demo_falta', 3.0, 3.0, 0, 'pagada', 'Jugador Demo', 'Falta a entrenamiento', null, null, 5],
  ];
  for (const [id, jugadorId, tempPlayerId, sancionId, monto, pagado, pendiente, estado, jugadorName, sancionName, cantidad, detalle, days] of fines) {
    await db.run(
      `INSERT INTO fines (id, team_id, jugador_id, temp_player_id, sancion_id, monto, monto_pagado, monto_pendiente, estado, notas, created_at, creado_por, jugador_name, sancion_name, cantidad_multiplicador, detalle_calculo)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?, ?, ?, ?, ?)`,
      [id, teamId, jugadorId, tempPlayerId, sancionId, monto, pagado, pendiente, estado, daysAgo(days), 'u_demo_admin', jugadorName, sancionName, cantidad, detalle]
    );
  }

  const payments = [
    ['p_demo_1', 'f_demo_1', 'u_demo_jugador', null, 2.0, 14, 'Jugador Demo'],
    ['p_demo_2', 'f_demo_2', 'u_demo_jugador', null, 3.0, 10, 'Jugador Demo'],
    ['p_demo_3', 'f_demo_4', null, 'tp_demo_ivan', 0.5, 3, 'Iván Temporal'],
    ['p_demo_4', 'f_demo_6', 'u_demo_jugador', null, 1.5, 7, 'Jugador Demo'],
    ['p_demo_5', 'f_demo_7', 'u_demo_maria', null, 5.0, 12, 'María López'],
    ['p_demo_6', 'f_demo_8', 'u_demo_maria', null, 2.0, 6, 'María López'],
    ['p_demo_7', 'f_demo_9', 'u_demo_jugador', null, 3.0, 4, 'Jugador Demo'],
  ];
  for (const [id, fineId, jugadorId, tempPlayerId, monto, days, nombre] of payments) {
    await db.run(
      `INSERT INTO payments (id, fine_id, team_id, jugador_id, temp_player_id, monto_pagado, fecha_pago, registrado_por, notas, jugador_name)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, NULL, ?)`,
      [id, fineId, teamId, jugadorId, tempPlayerId, monto, daysAgo(days), 'u_demo_admin', nombre]
    );
  }

  const expenses = [
    ['e_demo_1', 'Agua para el equipo', 'Botellas para el partido', 8.4, 6],
    ['e_demo_2', 'Gastos de arbitraje', 'Arbitraje de la jornada', 6.5, 3],
  ];
  for (const [id, concepto, descripcion, monto, days] of expenses) {
    await db.run(
      `INSERT INTO expenses (id, team_id, monto, concepto, descripcion, fecha, registrado_por, registrado_por_nombre)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
      [id, teamId, monto, concepto, descripcion, daysAgo(days), 'u_demo_admin', 'Alba Responsable']
    );
  }

  return { skipped: false, users: DEMO_USERS.length, teams: 1, demoEmail: 'demo@munipay.local' };
}

if (require.main === module) {
  (async () => {
    const config = loadConfig();
    const db = createDb({ databaseUrl: config.databaseUrl, databasePath: config.databasePath });
    await db.init();
    const result = await seedDemo(db, { bcryptRounds: config.bcryptRounds });
    if (result.skipped) {
      console.log('La semilla demo ya existía; no se ha modificado la base.');
    } else {
      console.log('Semilla demo creada:');
      console.log('  Usuario admin:  demo@munipay.local / DemoLocal2026!');
      console.log('  Usuario jugador: jugador@munipay.local / JugadorLocal2026!');
      console.log('  Usuario jugador: maria@munipay.local / MariaLocal2026!');
      console.log('  Equipo: Atlético Demo (código de invitación DEMO2026)');
    }
    await db.close();
  })().catch((error) => {
    console.error('Error creando la semilla:', error);
    process.exit(1);
  });
}

module.exports = { seedDemo, DEMO_USERS };
