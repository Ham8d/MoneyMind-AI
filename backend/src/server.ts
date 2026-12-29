import { createApp } from './app.js';
import { getEnv } from './config/env.js';
import { runMigrations } from './database/migrate.js';
import { closePool } from './database/pool.js';
import { logger } from './utils/logger.js';

async function bootstrap(): Promise<void> {
  const env = getEnv();
  await runMigrations();

  const app = createApp();
  const server = app.listen(env.PORT, env.HOST, () => {
    logger.info('MoneyMind AI Backend listening', {
      host: env.HOST,
      port: env.PORT,
      env: env.NODE_ENV,
      docsPath: '/api/docs',
    });
  });

  const shutdown = async (signal: string) => {
    logger.info('Shutting down server', { signal });
    server.close(async () => {
      await closePool();
      process.exit(0);
    });
  };

  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('SIGTERM', () => shutdown('SIGTERM'));
}

bootstrap().catch((err) => {
  logger.error('Failed to start server', { error: err instanceof Error ? err.message : 'Unknown error' });
  process.exit(1);
});
