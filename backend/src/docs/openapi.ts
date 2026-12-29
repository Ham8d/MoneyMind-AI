export const openApiSpec = {
  openapi: '3.0.3',
  info: {
    title: 'MoneyMind AI — Personal Finance Assistant API',
    version: '1.0.0',
    description:
      'Production REST API for MoneyMind AI iOS app. Supports Arabic & Iraqi dialect voice expense/income extraction, per-user financial memory, PostgreSQL analytics, and verified AI assistant conversations.',
  },
  servers: [{ url: '/api/v1', description: 'API v1' }],
  components: {
    securitySchemes: {
      bearerAuth: {
        type: 'http',
        scheme: 'bearer',
        bearerFormat: 'JWT',
      },
    },
  },
  security: [{ bearerAuth: [] }],
  paths: {
    '/auth/register': {
      post: {
        tags: ['Auth'],
        security: [],
        summary: 'Register a new user and seed default Arabic/English categories & settings',
        responses: { '201': { description: 'User registered with access & refresh tokens' } },
      },
    },
    '/auth/login': {
      post: {
        tags: ['Auth'],
        security: [],
        summary: 'Authenticate user and issue JWT tokens',
        responses: { '200': { description: 'Authenticated session' } },
      },
    },
    '/auth/refresh': {
      post: {
        tags: ['Auth'],
        security: [],
        summary: 'Rotate refresh token and issue new access token',
        responses: { '200': { description: 'Refreshed tokens' } },
      },
    },
    '/auth/logout': {
      post: {
        tags: ['Auth'],
        summary: 'Revoke refresh token(s)',
        responses: { '200': { description: 'Logged out' } },
      },
    },
    '/auth/me': {
      get: {
        tags: ['Auth'],
        summary: 'Get authenticated user profile',
        responses: { '200': { description: 'User profile' } },
      },
    },
    '/account/data': {
      delete: {
        tags: ['Account'],
        summary: 'Delete all financial records, voice sessions, conversations, and memories for user',
        responses: { '200': { description: 'Financial data cleared' } },
      },
    },
    '/account': {
      delete: {
        tags: ['Account'],
        summary: 'Permanently delete user account and cascade all user data',
        responses: { '200': { description: 'Account deleted' } },
      },
    },
    '/transactions': {
      get: {
        tags: ['Transactions'],
        summary: 'List transactions with search, type, category, and date range filters',
        responses: { '200': { description: 'Paginated transaction list' } },
      },
      post: {
        tags: ['Transactions'],
        summary: 'Create a manual transaction',
        responses: { '201': { description: 'Created transaction' } },
      },
    },
    '/transactions/{id}': {
      get: { tags: ['Transactions'], summary: 'Get transaction details', responses: { '200': { description: 'OK' } } },
      patch: { tags: ['Transactions'], summary: 'Update transaction', responses: { '200': { description: 'Updated' } } },
      delete: { tags: ['Transactions'], summary: 'Delete transaction', responses: { '200': { description: 'Deleted' } } },
    },
    '/categories': {
      get: { tags: ['Categories'], summary: 'List user categories', responses: { '200': { description: 'OK' } } },
      post: { tags: ['Categories'], summary: 'Create custom category', responses: { '201': { description: 'Created' } } },
    },
    '/analytics/dashboard': {
      get: {
        tags: ['Analytics'],
        summary: 'Programmatic totals, monthly summary, 14-day chart, and recent transactions',
        responses: { '200': { description: 'Dashboard data' } },
      },
    },
    '/analytics/summary': {
      get: {
        tags: ['Analytics'],
        summary: 'Monthly series, category breakdown, top spending categories, and month-over-month comparison',
        responses: { '200': { description: 'Analytics summary' } },
      },
    },
    '/voice/transcribe': {
      post: {
        tags: ['AI Voice'],
        summary: 'Upload audio recording -> OpenAI Speech-to-Text -> multi-transaction draft extraction (requires confirmation)',
        responses: { '201': { description: 'Voice session ready for user review' } },
      },
    },
    '/voice/parse-text': {
      post: {
        tags: ['AI Voice'],
        summary: 'Extract one or multiple draft transactions from Arabic/Iraqi transcript (requires confirmation)',
        responses: { '201': { description: 'Voice session ready for user review' } },
      },
    },
    '/voice/sessions/{id}/clarify': {
      post: {
        tags: ['AI Voice'],
        summary: 'Provide missing amount or clarification for a pending voice session',
        responses: { '200': { description: 'Updated voice session drafts' } },
      },
    },
    '/voice/sessions/{id}/confirm': {
      post: {
        tags: ['AI Voice'],
        summary: 'Explicitly confirm and persist reviewed transactions + update user financial memory',
        responses: { '200': { description: 'Saved transactions and memory learning count' } },
      },
    },
    '/assistant/messages': {
      get: { tags: ['AI Assistant'], summary: 'Get conversation history', responses: { '200': { description: 'OK' } } },
      post: {
        tags: ['AI Assistant'],
        summary: 'Ask financial questions answered strictly from real PostgreSQL calculations or teach financial memory',
        responses: { '201': { description: 'Assistant reply + verified computed metrics' } },
      },
      delete: { tags: ['AI Assistant'], summary: 'Clear chat history', responses: { '200': { description: 'Cleared' } } },
    },
    '/memories': {
      get: { tags: ['Financial Memory'], summary: 'List strictly isolated user financial memories', responses: { '200': { description: 'OK' } } },
      post: { tags: ['Financial Memory'], summary: 'Save or update a personal financial memory rule', responses: { '201': { description: 'Saved' } } },
    },
    '/settings': {
      get: { tags: ['Settings'], summary: 'Get user settings', responses: { '200': { description: 'OK' } } },
      patch: { tags: ['Settings'], summary: 'Update currency, language, dialect, numerals, or Face ID flag', responses: { '200': { description: 'Updated' } } },
    },
  },
};
