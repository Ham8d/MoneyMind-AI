import { Router } from 'express';
import { requireAuth, type AuthenticatedRequest } from '../middleware/auth.js';
import { getAnalyticsData, getDashboardData } from '../services/analyticsService.js';

export const analyticsRouter = Router();
analyticsRouter.use(requireAuth);

analyticsRouter.get('/dashboard', async (req: AuthenticatedRequest, res, next) => {
  try {
    const dashboard = await getDashboardData(req.userId!);
    res.json(dashboard);
  } catch (err) {
    next(err);
  }
});

analyticsRouter.get('/summary', async (req: AuthenticatedRequest, res, next) => {
  try {
    const monthsRaw = req.query.months ? parseInt(String(req.query.months), 10) : 6;
    const months = Number.isNaN(monthsRaw) ? 6 : monthsRaw;
    const analytics = await getAnalyticsData(req.userId!, months);
    res.json(analytics);
  } catch (err) {
    next(err);
  }
});
