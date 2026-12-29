import { Router } from 'express';
import { z } from 'zod';
import { requireAuth, type AuthenticatedRequest } from '../middleware/auth.js';
import {
  clearConversationHistory,
  listConversationHistory,
  sendAssistantMessage,
} from '../services/assistantService.js';

export const assistantRouter = Router();
assistantRouter.use(requireAuth);

const messageSchema = z.object({
  message: z.string().min(1, 'يرجى كتابة سؤالك').max(2000),
});

assistantRouter.get('/messages', async (req: AuthenticatedRequest, res, next) => {
  try {
    const limit = req.query.limit ? parseInt(String(req.query.limit), 10) : 50;
    const messages = await listConversationHistory(req.userId!, Number.isNaN(limit) ? 50 : limit);
    res.json({ items: messages });
  } catch (err) {
    next(err);
  }
});

assistantRouter.post('/messages', async (req: AuthenticatedRequest, res, next) => {
  try {
    const body = messageSchema.parse(req.body);
    const result = await sendAssistantMessage(req.userId!, body.message);
    res.status(201).json(result);
  } catch (err) {
    next(err);
  }
});

assistantRouter.delete('/messages', async (req: AuthenticatedRequest, res, next) => {
  try {
    await clearConversationHistory(req.userId!);
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
});
