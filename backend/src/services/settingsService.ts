import { getPool } from '../database/pool.js';

export interface UserSettingsDTO {
  defaultCurrency: string;
  language: string;
  dialect: string;
  numberFormat: 'western' | 'arabic';
  faceIdEnabled: boolean;
}

export async function getUserSettings(userId: string): Promise<UserSettingsDTO> {
  const res = await getPool().query<{
    default_currency: string;
    language: string;
    dialect: string;
    number_format: string;
    face_id_enabled: boolean;
  }>(
    `SELECT default_currency, language, dialect, number_format, face_id_enabled
     FROM user_settings
     WHERE user_id = $1`,
    [userId]
  );

  if (res.rows.length === 0) {
    const inserted = await getPool().query<{
      default_currency: string;
      language: string;
      dialect: string;
      number_format: string;
      face_id_enabled: boolean;
    }>(
      `INSERT INTO user_settings (user_id) VALUES ($1)
       RETURNING default_currency, language, dialect, number_format, face_id_enabled`,
      [userId]
    );
    const row = inserted.rows[0];
    return {
      defaultCurrency: row.default_currency,
      language: row.language,
      dialect: row.dialect,
      numberFormat: row.number_format === 'arabic' ? 'arabic' : 'western',
      faceIdEnabled: row.face_id_enabled,
    };
  }

  const row = res.rows[0];
  return {
    defaultCurrency: row.default_currency,
    language: row.language,
    dialect: row.dialect,
    numberFormat: row.number_format === 'arabic' ? 'arabic' : 'western',
    faceIdEnabled: row.face_id_enabled,
  };
}

export async function updateUserSettings(
  userId: string,
  input: Partial<UserSettingsDTO>
): Promise<UserSettingsDTO> {
  await getUserSettings(userId); // ensure row exists

  const res = await getPool().query<{
    default_currency: string;
    language: string;
    dialect: string;
    number_format: string;
    face_id_enabled: boolean;
  }>(
    `UPDATE user_settings
     SET default_currency = COALESCE($2, default_currency),
         language = COALESCE($3, language),
         dialect = COALESCE($4, dialect),
         number_format = COALESCE($5, number_format),
         face_id_enabled = COALESCE($6, face_id_enabled)
     WHERE user_id = $1
     RETURNING default_currency, language, dialect, number_format, face_id_enabled`,
    [
      userId,
      input.defaultCurrency?.toUpperCase() ?? null,
      input.language ?? null,
      input.dialect ?? null,
      input.numberFormat ?? null,
      input.faceIdEnabled ?? null,
    ]
  );

  const row = res.rows[0];
  return {
    defaultCurrency: row.default_currency,
    language: row.language,
    dialect: row.dialect,
    numberFormat: row.number_format === 'arabic' ? 'arabic' : 'western',
    faceIdEnabled: row.face_id_enabled,
  };
}
