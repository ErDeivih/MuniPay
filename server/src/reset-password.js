const bcrypt = require('bcryptjs');
const { createDb } = require('./db');
const { loadConfig } = require('./config');

function usage() {
  console.log('Uso: npm run reset-password -- <correo> <nueva-contraseña>');
  console.log('Mínimo 6 caracteres. No hay recuperación por correo en el modo autoalojado.');
}

async function main() {
  const [emailArg, password] = process.argv.slice(2);
  if (!emailArg || !password) {
    usage();
    process.exitCode = 1;
    return;
  }
  if (password.length < 6) {
    console.error('La contraseña debe tener al menos 6 caracteres.');
    process.exitCode = 1;
    return;
  }
  const config = loadConfig();
  const db = createDb({ databaseUrl: config.databaseUrl, databasePath: config.databasePath });
  await db.init();
  const email = emailArg.trim().toLowerCase();
  const user = await db.get('SELECT id FROM users WHERE email = ?', [email]);
  if (!user) {
    console.error(`No existe ninguna cuenta con el correo ${email}.`);
    process.exitCode = 1;
    await db.close();
    return;
  }
  const hash = await bcrypt.hash(password, config.bcryptRounds);
  await db.run('UPDATE users SET password_hash = ? WHERE id = ?', [hash, user.id]);
  await db.run('DELETE FROM sessions WHERE user_id = ?', [user.id]);
  console.log(`Contraseña actualizada para ${email}. Se han cerrado sus sesiones abiertas.`);
  await db.close();
}

main().catch((error) => {
  console.error('Error:', error);
  process.exit(1);
});
