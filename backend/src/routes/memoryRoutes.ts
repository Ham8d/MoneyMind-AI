import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, type AuthenticatedRequest } from '../middleware/auth.js';
import {
  deleteFinancialMemory,
  listFinancialMemories,
  upsertFinancialMemory,
} from '../services/memoryService.js';

export const memoryRouter = Router();
memoryRouter.use(requireAuth);

const upsertMemorySchema = z.object({
  memoryType: z.enum([
    'merchant_category',
    'category_preference',
    'correction',
    'amount_style',
    'recording_preference',
  ]),
  keyPhrase: z.string().min(2).max(200),
  valueJson: z.record(z.unknown()),
  confidence: z.number().min(0).max(1).optional(),
});

memoryRouter.get('/', async (req: AuthenticatedRequest, res, next) => {
  try {
    const items = await listFinancialMemories(req.userId!);
    res.json({ items });
  } catch (err) {
    next(err);
  }
});

memoryRouter.post('/', async (req: AuthenticatedRequest, res, next) => {
  try {
    const body = upsertMemorySchema.parse(req.body);
    const memory = await upsertFinancialMemory(req.userId!, body);
    res.status(201).json({ memory });
  } catch (err) {
    next(err);
  }
});

memoryRouter.delete('/:id', async (req: AuthenticatedRequest, res, next) => {
  try {
    await deleteFinancialMemory(req.userId!, String(req.params.id));
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
});
