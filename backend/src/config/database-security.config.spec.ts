import {
  construirConfiguracionMariaDb,
  permitirRecuperacionClavePublica,
} from './database-security.config';

describe('permitirRecuperacionClavePublica', () => {
  const envOriginal = process.env;

  beforeEach(() => {
    process.env = { ...envOriginal };
  });

  afterAll(() => {
    process.env = envOriginal;
  });

  it('devuelve false en produccion aunque la variable este en true (fail-closed)', () => {
    process.env.NODE_ENV = 'production';
    process.env.DB_ALLOW_PUBLIC_KEY_RETRIEVAL = 'true';
    expect(permitirRecuperacionClavePublica()).toBe(false);
  });

  it('devuelve true en development cuando la variable esta en true', () => {
    process.env.NODE_ENV = 'development';
    process.env.DB_ALLOW_PUBLIC_KEY_RETRIEVAL = 'true';
    expect(permitirRecuperacionClavePublica()).toBe(true);
  });

  it('devuelve true en test cuando la variable esta en true', () => {
    process.env.NODE_ENV = 'test';
    process.env.DB_ALLOW_PUBLIC_KEY_RETRIEVAL = 'true';
    expect(permitirRecuperacionClavePublica()).toBe(true);
  });

  it('devuelve false cuando la variable no esta definida o esta en false', () => {
    process.env.NODE_ENV = 'development';
    delete process.env.DB_ALLOW_PUBLIC_KEY_RETRIEVAL;
    expect(permitirRecuperacionClavePublica()).toBe(false);

    process.env.DB_ALLOW_PUBLIC_KEY_RETRIEVAL = 'false';
    expect(permitirRecuperacionClavePublica()).toBe(false);
  });
});

describe('construirConfiguracionMariaDb', () => {
  it('parsea credenciales, puerto y base sin SSL por defecto en local', () => {
    const config = construirConfiguracionMariaDb(
      'mysql://usuario%2B1:clave%23123@localhost:3307/cultiva',
      { NODE_ENV: 'development', DB_ALLOW_PUBLIC_KEY_RETRIEVAL: 'true' },
    );

    expect(config).toEqual({
      host: 'localhost',
      port: 3307,
      user: 'usuario+1',
      password: 'clave#123',
      database: 'cultiva',
      allowPublicKeyRetrieval: true,
      connectTimeout: 10000,
      acquireTimeout: 20000,
      keepAliveDelay: 30000,
      idleTimeout: 600,
    });
  });

  it('habilita SSL estricto y connectionLimit desde query params o variables de entorno', () => {
    const desdeUrl = construirConfiguracionMariaDb(
      'mysql://app:secret@db.cloud.test:4000/cultiva?sslaccept=strict&connection_limit=4',
      { NODE_ENV: 'production' },
    );
    expect(desdeUrl).toEqual({
      host: 'db.cloud.test',
      port: 4000,
      user: 'app',
      password: 'secret',
      database: 'cultiva',
      allowPublicKeyRetrieval: false,
      connectTimeout: 10000,
      acquireTimeout: 20000,
      keepAliveDelay: 30000,
      idleTimeout: 600,
      ssl: { rejectUnauthorized: true },
      connectionLimit: 4,
      minimumIdle: 4,
    });

    const desdeEnvNoVerify = construirConfiguracionMariaDb(
      'mysql://app:secret@db.cloud.test:3306/cultiva',
      {
        NODE_ENV: 'production',
        DB_SSL: 'no-verify',
        DB_CONNECTION_LIMIT: '5',
      },
    );
    expect(desdeEnvNoVerify.ssl).toEqual({ rejectUnauthorized: false });
    expect(desdeEnvNoVerify.connectionLimit).toBe(5);
    expect(desdeEnvNoVerify.minimumIdle).toBe(4);

    const produccionDefecto = construirConfiguracionMariaDb(
      'mysql://app:secret@db.cloud.test:3306/cultiva',
      { NODE_ENV: 'production' },
    );
    expect(produccionDefecto.connectionLimit).toBe(20);
    expect(produccionDefecto.minimumIdle).toBe(4);
  });
});
