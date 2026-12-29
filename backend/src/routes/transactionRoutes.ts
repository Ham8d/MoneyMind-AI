import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, type AuthenticatedRequest } from '../middleware/auth.js';
import {
  createTransaction,
  deleteTransaction,
  getTransactionById,
  listTransactions,
  updateTransaction,
} from '../services/transactionService.js';

export const transactionRouter = Router();
transactionRouter.use(requireAuth);

const createSchema = z.object({
  type: z.enum(['expense', 'income']),
  amount: z.number().positive('يجب أن يكون المبلغ أكبر من صفر'),
  currency: z.string().min(3).max(10).default('IQD'),
  categoryId: z.string().uuid().nullable().optional(),
  description: z.string().min(1, 'الوصف مطلوب').max(400),
  merchantName: z.string().max(160).nullable().optional(),
  transactionDate: z.string().datetime({ offset: true }).optional(),
  notes: z.string().max(1000).nullable().optional(),
});

const updateSchema = z.object({
  type: z.enum(['expense', 'income']).optional(),
  amount: z.number().positive('يجب أن يكون المبلغ أكبر من صفر').optional(),
  currency: z.string().min(3).max(10).optional(),
  categoryId: z.string().uuid().nullable().optional(),
  description: z.string().min(1).max(400).optional(),
  merchantName: z.string().max(160).nullable().optional(),
  transactionDate: z.string().datetime({ offset: true }).optional(),
  notes: z.string().max(1000).nullable().optional(),
});

transactionRouter.get('/', async (req: AuthenticatedRequest, res, next) => {
  try {
    const type = req.query.type === 'expense' || req.query.type === 'income' ? req.query.type : undefined;
    const categoryId = typeof req.query.categoryId === 'string' && req.query.categoryId ? req.query.categoryId : undefined;
    const search = typeof req.query.search === 'string' ? req.query.search : undefined;
    const fromDate = typeof req.query.fromDate === 'string' && req.query.fromDate ? req.query.fromDate : undefined;
    const toDate = typeof req.query.toDate === 'string' && req.query.toDate ? req.query.toDate : undefined;
    const limit = req.query.limit ? parseInt(String(req.query.limit), 10) : 50;
    const offset = req.query.offset ? parseInt(String(req.query.offset), 10) : 0;

    const result = await listTransactions(req.userId!, {
      type,
      categoryId,
      search,
      fromDate,
      toDate,
      limit: Number.isNaN(limit) ? 50 : limit,
      offset: Number.isNaN(offset) ? 0 : offset,
    });
    res.json(result);
  } catch (err) {
    next(err);
  }
});

transactionRouter.get('/:id', async (req: AuthenticatedRequest, res, next) => {
  try {
    const transaction = await getTransactionById(req.userId!, String(req.params.id));
    res.json({ transaction });
  } catch (err) {
    next(err);
  }
});

transactionRouter.post('/', async (req: AuthenticatedRequest, res, next) => {
  try {
    const body = createSchema.parse(req.body);
    const transaction = await createTransaction(req.userId!, {
      ...body,
      source: 'manual',
    });
    res.status(201).json({ transaction });
  } catch (err) {
    next(err);
  }
});

transactionRouter.patch('/:id', async (req: AuthenticatedRequest, res, next) => {
  try {
    const body = updateSchema.parse(req.body);
    const transaction = await updateTransaction(req.userId!, String(req.params.id), body);
    res.json({ transaction });
  } catch (err) {
    next(err);
  }
});

transactionRouter.delete('/:id', async (req: AuthenticatedRequest, res, next) => {
  try {
    await deleteTransaction(req.userId!, String(req.params.id));
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
});
