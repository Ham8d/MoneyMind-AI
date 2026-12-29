import { Router } from 'express';
import multer from 'multer';
import { z } from 'zod';
import { getEnv } from '../config/env.js';
import { requireAuth, type AuthenticatedRequest } from '../middleware/auth.js';
import { AppError } from '../middleware/errorHandler.js';
import {
  cancelVoiceSession,
  clarifyVoiceSession,
  confirmVoiceSession,
  createVoiceSessionFromTranscript,
  listRecentVoiceSessions,
  processVoiceAudioSession,
} from '../services/voiceService.js';

export const voiceRouter = Router();
voiceRouter.use(requireAuth);

const ALLOWED_AUDIO_MIMES = new Set([
  'audio/mp4',
  'audio/m4a',
  'audio/x-m4a',
  'audio/mpeg',
  'audio/mp3',
  'audio/wav',
  'audio/x-wav',
  'audio/webm',
  'audio/ogg',
  'audio/aac',
  'application/octet-stream',
]);

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: getEnv().MAX_AUDIO_FILE_SIZE_MB * 1024 * 1024,
  },
  fileFilter: (_req, file, cb) => {
    if (ALLOWED_AUDIO_MIMES.has(file.mimetype)) {
      cb(null, true);
    } else {
      cb(new AppError(400, 'INVALID_AUDIO_TYPE', 'صيغة الملف الصوتي غير مدعومة'));
    }
  },
});

const parseTextSchema = z.object({
  transcript: z.string().min(2, 'النص قصير جداً').max(2000),
  durationSeconds: z.number().nonnegative().optional(),
});

const clarifySchema = z.object({
  clarification: z.string().min(1, 'يرجى إدخال التوضيح').max(500),
});

const confirmSchema = z.object({
  items: z
    .array(
      z.object({
        type: z.enum(['expense', 'income']),
        amount: z.number().positive('يجب أن يكون المبلغ أكبر من صفر'),
        currency: z.string().min(3).max(10).default('IQD'),
        categoryId: z.string().uuid().nullable().optional(),
        categoryName: z.string().max(80).optional(),
        description: z.string().min(1).max(400),
        merchantName: z.string().max(160).nullable().optional(),
        transactionDate: z.string().datetime({ offset: true }).optional(),
        notes: z.string().max(1000).nullable().optional(),
        rememberMerchant: z.boolean().optional(),
      })
    )
    .min(1, 'يجب تأكيد عملية واحدة على الأقل'),
});

voiceRouter.post('/transcribe', upload.single('audio'), async (req: AuthenticatedRequest, res, next) => {
  try {
    if (!req.file) {
      throw new AppError(400, 'AUDIO_REQUIRED', 'يرجى إرسال الملف الصوتي');
    }
    const duration = req.body?.durationSeconds ? parseFloat(String(req.body.durationSeconds)) : undefined;
    const session = await processVoiceAudioSession(req.userId!, {
      audioBuffer: req.file.buffer,
      filename: req.file.originalname || 'recording.m4a',
      mimeType: req.file.mimetype || 'audio/mp4',
      durationSeconds: duration && !Number.isNaN(duration) ? duration : undefined,
    });
    res.status(201).json({ session });
  } catch (err) {
    next(err);
  }
});

voiceRouter.post('/parse-text', async (req: AuthenticatedRequest, res, next) => {
  try {
    const body = parseTextSchema.parse(req.body);
    const session = await createVoiceSessionFromTranscript(
      req.userId!,
      body.transcript,
      'ar',
      body.durationSeconds
    );
    res.status(201).json({ session });
  } catch (err) {
    next(err);
  }
});

voiceRouter.post('/sessions/:id/clarify', async (req: AuthenticatedRequest, res, next) => {
  try {
    const body = clarifySchema.parse(req.body);
    const session = await clarifyVoiceSession(req.userId!, String(req.params.id), body.clarification);
    res.json({ session });
  } catch (err) {
    next(err);
  }
});

voiceRouter.post('/sessions/:id/confirm', async (req: AuthenticatedRequest, res, next) => {
  try {
    const body = confirmSchema.parse(req.body);
    const result = await confirmVoiceSession(req.userId!, String(req.params.id), body.items);
    res.json(result);
  } catch (err) {
    next(err);
  }
});

voiceRouter.delete('/sessions/:id', async (req: AuthenticatedRequest, res, next) => {
  try {
    await cancelVoiceSession(req.userId!, String(req.params.id));
    res.json({ success: true });
  } catch (err) {
    next(err);
  }
});

voiceRouter.get('/sessions', async (req: AuthenticatedRequest, res, next) => {
  try {
    const limit = req.query.limit ? parseInt(String(req.query.limit), 10) : 15;
    const sessions = await listRecentVoiceSessions(req.userId!, Number.isNaN(limit) ? 15 : limit);
    res.json({ items: sessions });
  } catch (err) {
    next(err);
  }
});
