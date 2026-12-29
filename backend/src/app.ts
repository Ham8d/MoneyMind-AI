import express from 'express';
import cors from 'cors';
import helmet from 'helmet';
import rateLimit from 'express-rate-limit';
import swaggerUi from 'swagger-ui-express';
import { getEnv } from './config/env.js';
import { getPool } from './database/pool.js';
import { isOpenAIConfigured } from './services/openaiService.js';
import { authRouter } from './routes/authRoutes.js';
import { categoryRouter } from './routes/categoryRoutes.js';
import { transactionRouter } from './routes/transactionRoutes.js';
import { analyticsRouter } from './routes/analyticsRoutes.js';
import { voiceRouter } from './routes/voiceRoutes.js';
import { assistantRouter } from './routes/assistantRoutes.js';
import { memoryRouter } from './routes/memoryRoutes.js';
import { settingsRouter } from './routes/settingsRoutes.js';
import { openApiSpec } from './docs/openapi.js';
import { errorHandler } from './middleware/errorHandler.js';

export function createApp(): express.Express {
  const env = getEnv();
  const app = express();

  app.set('trust proxy', 1);

  app.use(
    helmet({
      contentSecurityPolicy: false, // allow Swagger UI assets
    })
  );

  app.use(
    cors({
      origin: env.CORS_ORIGIN === '*' ? true : env.CORS_ORIGIN.split(',').map((s) => s.trim()),
      credentials: true,
    })
  );

  app.use(express.json({ limit: '2mb' }));
  app.use(express.urlencoded({ extended: true, limit: '2mb' }));

  // Rate limiting for public auth & general API protection
  if (env.NODE_ENV !== 'test') {
    app.use(
      '/api/v1/auth',
      rateLimit({
        windowMs: 15 * 60 * 1000,
        max: 60,
        standardHeaders: true,
        legacyHeaders: false,
      })
    );

    app.use(
      '/api/v1',
      rateLimit({
        windowMs: 60 * 1000,
        max: 180,
        standardHeaders: true,
        legacyHeaders: false,
      })
    );
  }

  // Health check
  app.get('/health', async (_req, res) => {
    try {
      await getPool().query('SELECT 1');
      res.json({
        status: 'ok',
        service: 'MoneyMind AI Backend',
        database: 'connected',
        openAIConfigured: isOpenAIConfigured(),
        timestamp: new Date().toISOString(),
      });
    } catch {
      res.status(503).json({
        status: 'degraded',
        service: 'MoneyMind AI Backend',
        database: 'disconnected',
      });
    }
  });

  // OpenAPI Docs
  app.get('/api/docs.json', (_req, res) => res.json(openApiSpec));
  app.use('/api/docs', swaggerUi.serve, swaggerUi.setup(openApiSpec));

  // API v1 routes
  app.use('/api/v1', authRouter);
  app.use('/api/v1/categories', categoryRouter);
  app.use('/api/v1/transactions', transactionRouter);
  app.use('/api/v1/analytics', analyticsRouter);
  app.use('/api/v1/voice', voiceRouter);
  app.use('/api/v1/assistant', assistantRouter);
  app.use('/api/v1/memories', memoryRouter);
  app.use('/api/v1/settings', settingsRouter);

  // 404 handler
  app.use((_req, res) => {
    res.status(404).json({
      error: {
        code: 'NOT_FOUND',
        message: 'المسار المطلوب غير موجود',
      },
    });
  });

  app.use(errorHandler);
  return app;
}
