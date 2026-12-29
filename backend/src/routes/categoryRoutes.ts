import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, type AuthenticatedRequest } from '../middleware/auth.js';
import {
  createCategory,
  deleteCategory,
  listCategories,
  updateCategory,
} from '../services/categoryService.js';

export const categoryRouter = Router();
categoryRouter.use(requireAuth);

const createCategorySchema = z.object({
  nameAr: z.string().min(1).max(80),
  nameEn: z.string().min(1).max(80).optional(),
  type: z.enum(['expense', 'income']),
  icon: z.string().min(1).max(64).optional(),
  colorHex: z
    .string()
    .regex(/^#[0-9A-Fa-f]{6}$/)
    .optional(),
});

const updateCategorySchema = z.object({
  nameAr: z.string().min(1).max(80).optional(),
  nameEn: z.string().min(1).max(80).optional(),
  icon: z.string().min(1).max(64).optional(),
  colorHex: z
    .string()
    .regex(/^#[0-9A-Fa-f]{6}$/)
    .optional(),
});

categoryRouter.get('/', async (req: AuthenticatedRequest, res, next) => {
  try {
    const type = req.query.type === 'expense' || req.query.type === 'income' ? req.query.type : undefined;
    const categories = await listCategories(req.userId!, type);
    res.json({ items: categories });
  } catch (err) {
    next(err);
  }
});

categoryRouter.post('/', async (req: AuthenticatedRequest, res, next) => {
  try {
    const body = createCategorySchema.parse(req.body);
    const category = await createCategory(req.userId!, body);
    res.status(201).json({ category });
  } catch (err) {
    next(err);
  }
});

categoryRouter.patch('/:id', async (req: AuthenticatedRequest, res, next) => {
  try {
    const body = updateCategorySchema.parse(req.body);
    const category = await updateCategory(req.userId!, String(req.params.id), body);
    res.json({ category });
  } catch (err) {
    next(err);
  }
});

categoryRouter.delete('/:id', async (req: AuthenticatedRequest, res, next) => {
  try {
    await deleteCategory(req.userId!, String(req.params.id));
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
});
