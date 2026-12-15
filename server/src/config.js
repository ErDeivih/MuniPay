const path = require('node:path');

function isTruthy(value, defaultValue) {
  if (value === undefined || value === null || value === '') return defaultValue;
  return !['0', 'false', 'no', 'off'].includes(String(value).toLowerCase());
}

function loadConfig(env = process.env) {
  const root = process.cwd();
  return {
    port: Number(env.PORT || 8080),
    databaseUrl: env.DATABASE_URL || null,
    databasePath: env.DATABASE_PATH || path.join(root, 'data', 'munipay.db'),
    dataDir: env.DATA_DIR || path.join(root, 'data'),
    webDir: env.WEB_DIR || path.join(root, 'build', 'web'),
    publicUrl: env.PUBLIC_URL || null,
    corsOrigin: env.CORS_ORIGIN || '*',
    sessionDays: Number(env.SESSION_DAYS || 30),
    bcryptRounds: Number(env.BCRYPT_ROUNDS || 10),
    autoSeed: isTruthy(env.AUTO_SEED, env.NODE_ENV !== 'production'),
  };
}

module.exports = { loadConfig };
