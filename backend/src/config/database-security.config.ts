export interface MariaDbPoolSettings {
  host: string;
  port: number;
  user: string;
  password?: string;
  database: string;
  allowPublicKeyRetrieval: boolean;
  connectTimeout: number;
  acquireTimeout: number;
  keepAliveDelay: number;
  idleTimeout: number;
  ssl?: { rejectUnauthorized: boolean };
  connectionLimit?: number;
  minimumIdle?: number;
}

/**
 * Determina si se permite la recuperación de clave pública RSA en MySQL/MariaDB (caching_sha2_password).
 * Solo se permite cuando la variable de entorno DB_ALLOW_PUBLIC_KEY_RETRIEVAL es 'true'
 * y el entorno NO es 'production'. En producción siempre devuelve false.
 */
export function permitirRecuperacionClavePublica(
  env: NodeJS.ProcessEnv = process.env,
): boolean {
  return (
    env.DB_ALLOW_PUBLIC_KEY_RETRIEVAL === 'true' &&
    env.NODE_ENV !== 'production'
  );
}

/**
 * Construye la configuración del pool MariaDB/MySQL desde DATABASE_URL y variables de entorno,
 * soportando TLS/SSL y límite de conexiones para bases gestionadas en la nube.
 */
export function construirConfiguracionMariaDb(
  databaseUrl: string,
  env: NodeJS.ProcessEnv = process.env,
): MariaDbPoolSettings {
  const dbUrl = new URL(databaseUrl);
  const config: MariaDbPoolSettings = {
    host: dbUrl.hostname,
    port: dbUrl.port ? Number(dbUrl.port) : 3306,
    user: decodeURIComponent(dbUrl.username),
    password: dbUrl.password ? decodeURIComponent(dbUrl.password) : undefined,
    database: dbUrl.pathname.substring(1),
    allowPublicKeyRetrieval: permitirRecuperacionClavePublica(env),
    connectTimeout: 10000,
    acquireTimeout: 20000,
    keepAliveDelay: 30000,
    idleTimeout: 600,
  };

  const sslSetting = resolverSslMariaDb(dbUrl, env);
  if (sslSetting !== undefined) {
    config.ssl = sslSetting;
  }

  const connectionLimitRaw =
    env.DB_CONNECTION_LIMIT ?? dbUrl.searchParams.get('connection_limit');
  if (connectionLimitRaw) {
    const parsedLimit = Number(connectionLimitRaw);
    if (Number.isInteger(parsedLimit) && parsedLimit >= 1) {
      config.connectionLimit = parsedLimit;
      config.minimumIdle = Math.min(4, parsedLimit);
    }
  } else if (env.NODE_ENV === 'production') {
    config.connectionLimit = 20;
    config.minimumIdle = 4;
  }

  return config;
}

function resolverSslMariaDb(
  dbUrl: URL,
  env: NodeJS.ProcessEnv,
): { rejectUnauthorized: boolean } | undefined {
  const dbSslEnv = env.DB_SSL?.trim().toLowerCase();
  const sslParam = dbUrl.searchParams.get('ssl')?.trim().toLowerCase();
  const sslAccept = dbUrl.searchParams.get('sslaccept')?.trim().toLowerCase();
  const sslMode = dbUrl.searchParams.get('ssl-mode')?.trim().toUpperCase();

  if (
    dbSslEnv === 'no-verify' ||
    sslParam === 'no-verify' ||
    sslAccept === 'accept_invalid_certs'
  ) {
    return { rejectUnauthorized: false };
  }

  const sslEnabled =
    dbSslEnv === 'true' ||
    sslParam === 'true' ||
    sslParam === '1' ||
    sslParam === 'required' ||
    sslAccept === 'strict' ||
    sslMode === 'REQUIRED' ||
    sslMode === 'VERIFY_CA' ||
    sslMode === 'VERIFY_IDENTITY';

  if (!sslEnabled) {
    return undefined;
  }

  return {
    rejectUnauthorized:
      env.DB_SSL_REJECT_UNAUTHORIZED?.trim().toLowerCase() !== 'false',
  };
}
