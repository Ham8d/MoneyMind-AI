import crypto from 'node:crypto';
import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { getPool, withTransaction } from '../database/pool.js';
import { DEFAULT_CATEGORIES } from '../database/defaultCategories.js';
import { getEnv } from '../config/env.js';
import { AppError } from '../middleware/errorHandler.js';

export interface AuthUserDTO {
  id: string;
  fullName: string;
  email: string;
  createdAt: string;
}

export interface AuthResponseDTO {
  user: AuthUserDTO;
  accessToken: string;
  refreshToken: string;
  settings: {
    defaultCurrency: string;
    language: string;
    dialect: string;
    numberFormat: string;
    faceIdEnabled: boolean;
  };
}

function hashToken(rawToken: string): string {
  return crypto.createHash('sha256').update(rawToken).digest('hex');
}

function signAccessToken(userId: string): string {
  const env = getEnv();
  return jwt.sign({ sub: userId, type: 'access' }, env.JWT_ACCESS_SECRET, {
    expiresIn: env.JWT_ACCESS_EXPIRES_IN as jwt.SignOptions['expiresIn'],
  });
}

async function issueRefreshToken(userId: string, deviceName?: string): Promise<string> {
  const env = getEnv();
  const rawToken = crypto.randomBytes(48).toString('base64url');
  const tokenHash = hashToken(rawToken);
  const expiresAt = new Date(Date.now() + env.JWT_REFRESH_EXPIRES_DAYS * 86_400_000);

  await getPool().query(
    `INSERT INTO refresh_tokens (user_id, token_hash, device_name, expires_at)
     VALUES ($1, $2, $3, $4)`,
    [userId, tokenHash, deviceName ?? 'iPhone', expiresAt]
  );

  return rawToken;
}

export async function registerUser(input: {
  fullName: string;
  email: string;
  password: string;
  defaultCurrency?: string;
  deviceName?: string;
}): Promise<AuthResponseDTO> {
  const normalizedEmail = input.email.trim().toLowerCase();
  const passwordHash = await bcrypt.hash(input.password, 12);
  const currency = input.defaultCurrency ?? 'IQD';

  const existing = await getPool().query('SELECT id FROM users WHERE LOWER(email) = $1', [normalizedEmail]);
  if (existing.rows.length > 0) {
    throw new AppError(409, 'EMAIL_EXISTS', 'البريد الإلكتروني مسجل مسبقاً');
  }

  const created = await withTransaction(async (client) => {
    const userRes = await client.query<{
      id: string;
      full_name: string;
      email: string;
      created_at: Date;
    }>(
      `INSERT INTO users (full_name, email, password_hash)
       VALUES ($1, $2, $3)
       RETURNING id, full_name, email, created_at`,
      [input.fullName.trim(), normalizedEmail, passwordHash]
    );
    const user = userRes.rows[0];

    const settingsRes = await client.query<{
      default_currency: string;
      language: string;
      dialect: string;
      number_format: string;
      face_id_enabled: boolean;
    }>(
      `INSERT INTO user_settings (user_id, default_currency, language, dialect, number_format, face_id_enabled)
       VALUES ($1, $2, 'ar', 'ar-IQ', 'western', false)
       RETURNING default_currency, language, dialect, number_format, face_id_enabled`,
      [user.id, currency]
    );

    for (const cat of DEFAULT_CATEGORIES) {
      await client.query(
        `INSERT INTO categories (user_id, name_ar, name_en, type, icon, color_hex, is_default)
         VALUES ($1, $2, $3, $4, $5, $6, true)`,
        [user.id, cat.nameAr, cat.nameEn, cat.type, cat.icon, cat.colorHex]
      );
    }

    return { user, settings: settingsRes.rows[0] };
  });

  const accessToken = signAccessToken(created.user.id);
  const refreshToken = await issueRefreshToken(created.user.id, input.deviceName);

  return {
    user: {
      id: created.user.id,
      fullName: created.user.full_name,
      email: created.user.email,
      createdAt: created.user.created_at.toISOString(),
    },
    accessToken,
    refreshToken,
    settings: {
      defaultCurrency: created.settings.default_currency,
      language: created.settings.language,
      dialect: created.settings.dialect,
      numberFormat: created.settings.number_format,
      faceIdEnabled: created.settings.face_id_enabled,
    },
  };
}

export async function loginUser(input: {
  email: string;
  password: string;
  deviceName?: string;
}): Promise<AuthResponseDTO> {
  const normalizedEmail = input.email.trim().toLowerCase();
  const pool = getPool();

  const res = await pool.query<{
    id: string;
    full_name: string;
    email: string;
    password_hash: string;
    created_at: Date;
  }>(
    'SELECT id, full_name, email, password_hash, created_at FROM users WHERE LOWER(email) = $1',
    [normalizedEmail]
  );

  if (res.rows.length === 0) {
    throw new AppError(401, 'INVALID_CREDENTIALS', 'البريد الإلكتروني أو كلمة المرور غير صحيحة');
  }

  const user = res.rows[0];
  const valid = await bcrypt.compare(input.password, user.password_hash);
  if (!valid) {
    throw new AppError(401, 'INVALID_CREDENTIALS', 'البريد الإلكتروني أو كلمة المرور غير صحيحة');
  }

  const settingsRes = await pool.query<{
    default_currency: string;
    language: string;
    dialect: string;
    number_format: string;
    face_id_enabled: boolean;
  }>(
    `SELECT default_currency, language, dialect, number_format, face_id_enabled
     FROM user_settings WHERE user_id = $1`,
    [user.id]
  );

  const settings = settingsRes.rows[0] ?? {
    default_currency: 'IQD',
    language: 'ar',
    dialect: 'ar-IQ',
    number_format: 'western',
    face_id_enabled: false,
  };

  const accessToken = signAccessToken(user.id);
  const refreshToken = await issueRefreshToken(user.id, input.deviceName);

  return {
    user: {
      id: user.id,
      fullName: user.full_name,
      email: user.email,
      createdAt: user.created_at.toISOString(),
    },
    accessToken,
    refreshToken,
    settings: {
      defaultCurrency: settings.default_currency,
      language: settings.language,
      dialect: settings.dialect,
      numberFormat: settings.number_format,
      faceIdEnabled: settings.face_id_enabled,
    },
  };
}

export async function refreshSession(rawRefreshToken: string, deviceName?: string): Promise<{
  accessToken: string;
  refreshToken: string;
}> {
  const tokenHash = hashToken(rawRefreshToken);
  const pool = getPool();

  const found = await pool.query<{
    id: string;
    user_id: string;
    expires_at: Date;
    revoked_at: Date | null;
  }>(
    `SELECT id, user_id, expires_at, revoked_at
     FROM refresh_tokens
     WHERE token_hash = $1`,
    [tokenHash]
  );

  if (found.rows.length === 0) {
    throw new AppError(401, 'INVALID_REFRESH_TOKEN', 'رمز تجديد الجلسة غير صالح');
  }

  const record = found.rows[0];
  if (record.revoked_at || record.expires_at.getTime() < Date.now()) {
    throw new AppError(401, 'EXPIRED_REFRESH_TOKEN', 'انتهت صلاحية الجلسة، يرجى تسجيل الدخول مجدداً');
  }

  // Rotate refresh token
  await pool.query('UPDATE refresh_tokens SET revoked_at = NOW() WHERE id = $1', [record.id]);

  const accessToken = signAccessToken(record.user_id);
  const refreshToken = await issueRefreshToken(record.user_id, deviceName);

  return { accessToken, refreshToken };
}

export async function logoutSession(userId: string, rawRefreshToken?: string): Promise<void> {
  const pool = getPool();
  if (rawRefreshToken) {
    await pool.query(
      'UPDATE refresh_tokens SET revoked_at = NOW() WHERE user_id = $1 AND token_hash = $2',
      [userId, hashToken(rawRefreshToken)]
    );
  } else {
    await pool.query('UPDATE refresh_tokens SET revoked_at = NOW() WHERE user_id = $1', [userId]);
  }
}

export async function getUserProfile(userId: string): Promise<AuthUserDTO> {
  const res = await getPool().query<{
    id: string;
    full_name: string;
    email: string;
    created_at: Date;
  }>('SELECT id, full_name, email, created_at FROM users WHERE id = $1', [userId]);

  if (res.rows.length === 0) {
    throw new AppError(404, 'USER_NOT_FOUND', 'المستخدم غير موجود');
  }

  const row = res.rows[0];
  return {
    id: row.id,
    fullName: row.full_name,
    email: row.email,
    createdAt: row.created_at.toISOString(),
  };
}

export async function clearUserFinancialData(userId: string): Promise<void> {
  await withTransaction(async (client) => {
    await client.query('DELETE FROM transactions WHERE user_id = $1', [userId]);
    await client.query('DELETE FROM voice_sessions WHERE user_id = $1', [userId]);
    await client.query('DELETE FROM ai_conversations WHERE user_id = $1', [userId]);
    await client.query('DELETE FROM financial_memories WHERE user_id = $1', [userId]);
  });
}

export async function deleteUserAccount(userId: string): Promise<void> {
  const res = await getPool().query('DELETE FROM users WHERE id = $1 RETURNING id', [userId]);
  if (res.rows.length === 0) {
    throw new AppError(404, 'USER_NOT_FOUND', 'الحساب غير موجود');
  }
}
