import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, type AuthenticatedRequest } from '../middleware/auth.js';
import { getUserSettings, updateUserSettings } from '../services/settingsService.js';

export const settingsRouter = Router();
settingsRouter.use(requireAuth);

const updateSettingsSchema = z.object({
  defaultCurrency: z.string().min(3).max(10).optional(),
  language: z.enum(['ar', 'en']).optional(),
  dialect: z.enum(['ar-IQ', 'ar-MSA']).optional(),
  numberFormat: z.enum(['western', 'arabic']).optional(),
  faceIdEnabled: z.boolean().optional(),
});

settingsRouter.get('/', async (req: AuthenticatedRequest, res, next) => {
  try {
    const settings = await getUserSettings(req.userId!);
    res.json({ settings });
  } catch (err) {
    next(err);
  }
});

settingsRouter.patch('/', async (req: AuthenticatedRequest, res, next) => {
  try {
    const body = updateSettingsSchema.parse(req.body);
    const settings = await updateUserSettings(req.userId!, body);
    res.json({ settings });
  } catch (err) {
    next(err);
  }
});
