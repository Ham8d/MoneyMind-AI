import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import request from 'supertest';
import type { Express } from 'express';
import { createApp } from '../src/app.js';
import { runMigrations } from '../src/database/migrate.js';
import { closePool, getPool } from '../src/database/pool.js';

let app: Express;
let userAToken = '';
let userARefresh = '';
let userBToken = '';

describe('MoneyMind AI Backend End-to-End API & PostgreSQL Tests', () => {
  beforeAll(async () => {
    await runMigrations();
    // Clean test DB tables before suite
    await getPool().query('TRUNCATE users CASCADE');
    app = createApp();
  });

  afterAll(async () => {
    await closePool();
  });

  it('returns healthy status with database connected', async () => {
    const res = await request(app).get('/health');
    expect(res.status).toBe(200);
    expect(res.body.status).toBe('ok');
    expect(res.body.database).toBe('connected');
  });

  it('registers User A and User B with seeded default categories & IQD settings', async () => {
    const resA = await request(app).post('/api/v1/auth/register').send({
      fullName: 'أحمد العراقي',
      email: 'ahmed@moneymind.test',
      password: 'SecurePassword123!',
    });
    expect(resA.status).toBe(201);
    expect(resA.body.accessToken).toBeTruthy();
    expect(resA.body.settings.defaultCurrency).toBe('IQD');
    userAToken = resA.body.accessToken;
    userARefresh = resA.body.refreshToken;

    const catsA = await request(app)
      .get('/api/v1/categories')
      .set('Authorization', `Bearer ${userAToken}`);
    expect(catsA.status).toBe(200);
    expect(catsA.body.items.length).toBeGreaterThanOrEqual(15);

    const resB = await request(app).post('/api/v1/auth/register').send({
      fullName: 'سارة علي',
      email: 'sara@moneymind.test',
      password: 'SecurePassword456!',
    });
    expect(resB.status).toBe(201);
    userBToken = resB.body.accessToken;
  });

  it('rotates refresh token cleanly', async () => {
    const refreshed = await request(app).post('/api/v1/auth/refresh').send({
      refreshToken: userARefresh,
    });
    expect(refreshed.status).toBe(200);
    expect(refreshed.body.accessToken).toBeTruthy();
    expect(refreshed.body.refreshToken).not.toBe(userARefresh);
    userAToken = refreshed.body.accessToken;
    userARefresh = refreshed.body.refreshToken;
  });

  it('extracts multiple voice transactions WITHOUT saving until explicitly confirmed', async () => {
    const parseRes = await request(app)
      .post('/api/v1/voice/parse-text')
      .set('Authorization', `Bearer ${userAToken}`)
      .send({
        transcript: 'اشتريت غداء بعشرة آلاف دينار ودفعت 25 ألف للبنزين واستلمت راتبي مليون ونصف',
      });

    expect(parseRes.status).toBe(201);
    const session = parseRes.body.session;
    expect(session.status).toBe('pending_review');
    expect(session.needsClarification).toBe(false);
    expect(session.drafts).toHaveLength(3);

    // Verify ZERO transactions exist before confirmation!
    const beforeConfirm = await request(app)
      .get('/api/v1/transactions')
      .set('Authorization', `Bearer ${userAToken}`);
    expect(beforeConfirm.body.total).toBe(0);

    // Explicitly confirm all 3 transactions
    const confirmRes = await request(app)
      .post(`/api/v1/voice/sessions/${session.id}/confirm`)
      .set('Authorization', `Bearer ${userAToken}`)
      .send({
        items: session.drafts.map((d: Record<string, unknown>) => ({
          type: d.type,
          amount: d.amount,
          currency: d.currency,
          categoryId: d.categoryId,
          description: d.description,
          transactionDate: d.transactionDate,
        })),
      });

    expect(confirmRes.status).toBe(200);
    expect(confirmRes.body.savedTransactions).toHaveLength(3);

    // Verify exact programmatic Dashboard math: Income 1,500,000 - Expense 35,000 = Balance 1,465,000
    const dash = await request(app)
      .get('/api/v1/analytics/dashboard')
      .set('Authorization', `Bearer ${userAToken}`);
    expect(dash.status).toBe(200);
    expect(dash.body.totals.totalIncome).toBe(1_500_000);
    expect(dash.body.totals.totalExpense).toBe(35_000);
    expect(dash.body.totals.balance).toBe(1_465_000);
  });

  it('asks for clarification when amount is unclear and completes after user clarifies', async () => {
    const parseRes = await request(app)
      .post('/api/v1/voice/parse-text')
      .set('Authorization', `Bearer ${userAToken}`)
      .send({ transcript: 'اشتريت ملابس جديدة' });

    expect(parseRes.status).toBe(201);
    expect(parseRes.body.session.needsClarification).toBe(true);
    expect(parseRes.body.session.status).toBe('needs_clarification');

    const clarified = await request(app)
      .post(`/api/v1/voice/sessions/${parseRes.body.session.id}/clarify`)
      .set('Authorization', `Bearer ${userAToken}`)
      .send({ clarification: 'بـ 75 ألف دينار' });

    expect(clarified.status).toBe(200);
    expect(clarified.body.session.needsClarification).toBe(false);
    expect(clarified.body.session.drafts[0].amount).toBe(75_000);
  });

  it('learns personal financial memory for User A and isolates it completely from User B', async () => {
    // Teach via AI Assistant
    const teachRes = await request(app)
      .post('/api/v1/assistant/messages')
      .set('Authorization', `Bearer ${userAToken}`)
      .send({ message: 'مطعم أبو علي يصنف ضمن المطاعم' });

    expect(teachRes.status).toBe(201);
    expect(teachRes.body.assistantMessage.content).toContain('مطعم أبو علي');

    // User A mentions "مطعم أبو علي" -> automatically classified as المطاعم والطعام
    const parseA = await request(app)
      .post('/api/v1/voice/parse-text')
      .set('Authorization', `Bearer ${userAToken}`)
      .send({ transcript: 'دفعت 20 ألف عند مطعم أبو علي' });

    expect(parseA.body.session.drafts[0].categoryName).toBe('المطاعم والطعام');
    expect(parseA.body.session.drafts[0].matchedMemoryId).toBeTruthy();

    // User B has ZERO memories from User A!
    const memsB = await request(app)
      .get('/api/v1/memories')
      .set('Authorization', `Bearer ${userBToken}`);
    expect(memsB.status).toBe(200);
    expect(memsB.body.items).toHaveLength(0);
  });

  it('enforces strict data isolation between User A and User B', async () => {
    const listA = await request(app)
      .get('/api/v1/transactions')
      .set('Authorization', `Bearer ${userAToken}`);
    const txIdA = listA.body.items[0].id;

    // User B tries to read User A's transaction -> 404
    const getByB = await request(app)
      .get(`/api/v1/transactions/${txIdA}`)
      .set('Authorization', `Bearer ${userBToken}`);
    expect(getByB.status).toBe(404);

    // User B tries to delete User A's transaction -> 404
    const delByB = await request(app)
      .delete(`/api/v1/transactions/${txIdA}`)
      .set('Authorization', `Bearer ${userBToken}`);
    expect(delByB.status).toBe(404);

    // User B sees 0 transactions on dashboard
    const dashB = await request(app)
      .get('/api/v1/analytics/dashboard')
      .set('Authorization', `Bearer ${userBToken}`);
    expect(dashB.body.totals.totalIncome).toBe(0);
    expect(dashB.body.totals.totalExpense).toBe(0);
  });

  it('answers AI Assistant questions strictly from real PostgreSQL data', async () => {
    const q1 = await request(app)
      .post('/api/v1/assistant/messages')
      .set('Authorization', `Bearer ${userAToken}`)
      .send({ message: 'شكد صرفت على المطاعم هذا الشهر؟' });

    expect(q1.status).toBe(201);
    expect(q1.body.assistantMessage.computedMetrics.matchedCategoryQuery.thisMonthExpense).toBe(10_000);
    expect(q1.body.assistantMessage.content).toContain('10,000');

    const q2 = await request(app)
      .post('/api/v1/assistant/messages')
      .set('Authorization', `Bearer ${userAToken}`)
      .send({ message: 'كم مجموع إيراداتي؟' });

    expect(q2.status).toBe(201);
    expect(q2.body.assistantMessage.computedMetrics.allTime.totalIncome).toBe(1_500_000);
    expect(q2.body.assistantMessage.content).toContain('1,500,000');
  });

  it('supports transaction filtering, editing, deleting, settings update, and account deletion', async () => {
    const searchRes = await request(app)
      .get('/api/v1/transactions?search=بنزين&type=expense')
      .set('Authorization', `Bearer ${userAToken}`);
    expect(searchRes.status).toBe(200);
    expect(searchRes.body.items).toHaveLength(1);
    const fuelTxId = searchRes.body.items[0].id;

    const patchRes = await request(app)
      .patch(`/api/v1/transactions/${fuelTxId}`)
      .set('Authorization', `Bearer ${userAToken}`)
      .send({ amount: 30_000, notes: 'تعبئة كاملة' });
    expect(patchRes.status).toBe(200);
    expect(patchRes.body.transaction.amount).toBe(30_000);

    const settingsRes = await request(app)
      .patch('/api/v1/settings')
      .set('Authorization', `Bearer ${userAToken}`)
      .send({ faceIdEnabled: true, numberFormat: 'arabic', defaultCurrency: 'IQD' });
    expect(settingsRes.status).toBe(200);
    expect(settingsRes.body.settings.faceIdEnabled).toBe(true);
    expect(settingsRes.body.settings.numberFormat).toBe('arabic');

    // Analytics summary endpoint
    const analyticsRes = await request(app)
      .get('/api/v1/analytics/summary?months=6')
      .set('Authorization', `Bearer ${userAToken}`);
    expect(analyticsRes.status).toBe(200);
    expect(analyticsRes.body.monthlySeries).toHaveLength(6);
    expect(analyticsRes.body.topSpendingCategories[0].totalAmount).toBe(30_000);

    // Delete User B account cleanly
    const delAccount = await request(app)
      .delete('/api/v1/account')
      .set('Authorization', `Bearer ${userBToken}`);
    expect(delAccount.status).toBe(200);
  });
});
