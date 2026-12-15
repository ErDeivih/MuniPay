const { createDb } = require('./db');
const { createApp } = require('./app');
const { loadConfig } = require('./config');
const { seedDemo } = require('./seed');

async function start() {
  const config = loadConfig();
  const db = createDb({ databaseUrl: config.databaseUrl, databasePath: config.databasePath });
  await db.init();
  if (config.autoSeed) {
    const result = await seedDemo(db, { bcryptRounds: config.bcryptRounds });
    if (!result.skipped) {
      console.log('Semilla demo creada automáticamente (AUTO_SEED). Usuario: demo@munipay.local / DemoLocal2026!');
    }
  }
  const app = createApp({
    db,
    dataDir: config.dataDir,
    webDir: config.webDir,
    publicUrl: config.publicUrl,
    corsOrigin: config.corsOrigin,
    sessionDays: config.sessionDays,
    bcryptRounds: config.bcryptRounds,
  });
  const server = app.listen(config.port, () => {
    console.log(`MuniPay autoalojado en http://localhost:${config.port}`);
    console.log(`Base de datos: ${db.kind}${db.kind === 'sqlite' ? ` (${config.databasePath})` : ''}`);
    console.log(`Web compilada: ${config.webDir}`);
    if (config.autoSeed) console.log('Semilla demo activada (AUTO_SEED).');
  });
  const shutdown = async () => {
    server.close(async () => {
      await db.close();
      process.exit(0);
    });
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

start().catch((error) => {
  console.error('No se pudo arrancar MuniPay:', error);
  process.exit(1);
});
