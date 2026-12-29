import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, type AuthenticatedRequest } from '../middleware/auth.js';
import {
  clearUserFinancialData,
  deleteUserAccount,
  getUserProfile,
  loginUser,
  logoutSession,
  refreshSession,
  registerUser,
} from '../services/authService.js';

export const authRouter = Router();

const registerSchema = z.object({
  fullName: z.string().min(2, 'الاسم مطلوب (حرفين على الأقل)').max(120),
  email: z.string().email('البريد الإلكتروني غير صالح'),
  password: z.string().min(8, 'كلمة المرور يجب أن تكون 8 أحرف على الأقل').max(128),
  defaultCurrency: z.string().min(3).max(10).optional(),
  deviceName: z.string().max(120).optional(),
});

const loginSchema = z.object({
  email: z.string().email('البريد الإلكتروني غير صالح'),
  password: z.string().min(1, 'كلمة المرور مطلوبة'),
  deviceName: z.string().max(120).optional(),
});

const refreshSchema = z.object({
  refreshToken: z.string().min(10),
  deviceName: z.string().max(120).optional(),
});

authRouter.post('/auth/register', async (req, res, next) => {
  try {
    const body = registerSchema.parse(req.body);
    const result = await registerUser(body);
    res.status(201).json(result);
  } catch (err) {
    next(err);
  }
});

authRouter.post('/auth/login', async (req, res, next) => {
  try {
    const body = loginSchema.parse(req.body);
    const result = await loginUser(body);
    res.json(result);
  } catch (err) {
    next(err);
  }
});

authRouter.post('/auth/refresh', async (req, res, next) => {
  try {
    const body = refreshSchema.parse(req.body);
    const result = await refreshSession(body.refreshToken, body.deviceName);
    res.json(result);
  } catch (err) {
    next(err);
  }
});

authRouter.post('/auth/logout', requireAuth, async (req: AuthenticatedRequest, res, next) => {
  try {
    const refreshToken = typeof req.body?.refreshToken === 'string' ? req.body.refreshToken : undefined;
    await logoutSession(req.userId!, refreshToken);
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
});

authRouter.get('/auth/me', requireAuth, async (req: AuthenticatedRequest, res, next) => {
  try {
    const user = await getUserProfile(req.userId!);
    res.json({ user });
  } catch (err) {
    next(err);
  }
});

authRouter.delete('/account/data', requireAuth, async (req: AuthenticatedRequest, res, next) => {
  try {
    await clearUserFinancialData(req.userId!);
    res.json({ success: true, message: 'تم حذف جميع بياناتك المالية بنجاح' });
  } catch (err) {
    next(err);
  }
});

authRouter.delete('/account', requireAuth, async (req: AuthenticatedRequest, res, next) => {
  try {
    await deleteUserAccount(req.userId!);
    res.json({ success: true, message: 'تم حذف الحساب وجميع البيانات المرتبطة به نهائياً' });
  } catch (err) {
    next(err);
  }
});
