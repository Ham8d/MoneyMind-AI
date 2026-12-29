import type { Request, Response, NextFunction } from 'express';
import jwt from 'jsonwebtoken';
import { getEnv } from '../config/env.js';
import { AppError } from './errorHandler.js';

export interface AuthenticatedRequest extends Request {
  userId?: string;
}

interface AccessTokenPayload {
  sub: string;
  type: 'access';
}

export function requireAuth(req: AuthenticatedRequest, _res: Response, next: NextFunction): void {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return next(new AppError(401, 'UNAUTHORIZED', 'يرجى تسجيل الدخول للمتابعة'));
  }

  const token = authHeader.slice('Bearer '.length).trim();
  if (!token) {
    return next(new AppError(401, 'UNAUTHORIZED', 'رمز الجلسة غير صالح'));
  }

  try {
    const env = getEnv();
    const decoded = jwt.verify(token, env.JWT_ACCESS_SECRET) as AccessTokenPayload;
    if (decoded.type !== 'access' || !decoded.sub) {
      return next(new AppError(401, 'UNAUTHORIZED', 'رمز الجلسة غير صالح'));
    }
    req.userId = decoded.sub;
    return next();
  } catch {
    return next(new AppError(401, 'TOKEN_EXPIRED', 'انتهت صلاحية الجلسة، يرجى تجديد الدخول'));
  }
}
