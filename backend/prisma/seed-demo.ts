import 'dotenv/config';
import { execSync } from 'child_process';
import {
  AccionAuditoria,
  CalidadCosecha,
  EstadoCiclo,
  EstadoParcela,
  EstadoSuscripcion,
  EstadoVenta,
  EtapaMerma,
  MetodoPago,
  PrismaClient,
  TipoCliente,
} from '@prisma/client';
import { PrismaMariaDb } from '@prisma/adapter-mariadb';
import { construirConfiguracionMariaDb } from '../src/config/database-security.config';
import { PasswordService } from '../src/common/services/password.service';

const DEMO_PASSWORD = 'CultivaDemo123!';

function createPrismaClient(): PrismaClient {
  const databaseUrl = process.env.DATABASE_URL;
  if (!databaseUrl) {
    throw new Error('DATABASE_URL no está definida en backend/.env');
  }
  const adapter = new PrismaMariaDb(construirConfiguracionMariaDb(databaseUrl));
  return new PrismaClient({ adapter });
}

function daysAgo(days: number): Date {
  const now = new Date();
  return new Date(
    Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() - days),
  );
}

function daysFromNow(days: number): Date {
  return daysAgo(-days);
}

async function cleanOperationalTables(prisma: PrismaClient): Promise<void> {
  // Orden estricto para respetar llaves foráneas ON DELETE RESTRICT
  await prisma.adjunto.deleteMany();
  await prisma.bitacoraAuditoria.deleteMany();
  await prisma.passwordResetToken.deleteMany();
  await prisma.refreshToken.deleteMany();
  await prisma.cobroVenta.deleteMany();
  await prisma.detalleVenta.deleteMany();
  await prisma.venta.deleteMany();
  await prisma.merma.deleteMany();
  await prisma.cosecha.deleteMany();
  await prisma.gasto.deleteMany();
  await prisma.actividad.deleteMany();
  await prisma.cicloProduccion.deleteMany();

  // Categorías propias de empresa (hijas antes que padres)
  await prisma.categoriaGasto.deleteMany({
    where: { empresaId: { not: null }, categoriaPadreId: { not: null } },
  });
  await prisma.categoriaGasto.deleteMany({
    where: { empresaId: { not: null } },
  });

  await prisma.cliente.deleteMany();
  await prisma.proveedor.deleteMany();
  await prisma.parcela.deleteMany();
  await prisma.predio.deleteMany();
  await prisma.usuario.deleteMany();
  await prisma.empresa.deleteMany();

  const tablesToReset = [
    'adjunto',
    'bitacora_auditoria',
    'password_reset_token',
    'refresh_token',
    'cobro_venta',
    'detalle_venta',
    'venta',
    'merma',
    'cosecha',
    'gasto',
    'actividad',
    'ciclo_produccion',
    'cliente',
    'proveedor',
    'parcela',
    'predio',
    'usuario',
    'empresa',
  ];
  for (const table of tablesToReset) {
    await prisma.$executeRawUnsafe(`ALTER TABLE \`${table}\` AUTO_INCREMENT = 1`);
  }
}

async function ensureGlobalCropAndVariety(
  prisma: PrismaClient,
  crop: { nombre: string; nombreCientifico: string; descripcion: string },
  variety: { nombre: string; descripcion: string; duracionCicloDias: number },
) {
  let c = await prisma.cultivo.findFirst({
    where: { nombre: crop.nombre, empresaId: null },
  });
  if (c) {
    c = await prisma.cultivo.update({
      where: { id: c.id },
      data: { activo: true },
    });
  } else {
    c = await prisma.cultivo.create({
      data: {
        empresaId: null,
        nombre: crop.nombre,
        nombreCientifico: crop.nombreCientifico,
        descripcion: crop.descripcion,
        activo: true,
      },
    });
  }

  let v = await prisma.variedad.findFirst({
    where: { cultivoId: c.id, nombre: variety.nombre, empresaId: null },
  });
  if (v) {
    v = await prisma.variedad.update({
      where: { id: v.id },
      data: { activo: true },
    });
  } else {
    v = await prisma.variedad.create({
      data: {
        empresaId: null,
        cultivoId: c.id,
        nombre: variety.nombre,
        descripcion: variety.descripcion,
        duracionCicloDias: variety.duracionCicloDias,
        activo: true,
      },
    });
  }
  return v;
}

async function upsertExtraCrops(prisma: PrismaClient) {
  const saladette = await prisma.variedad.findFirstOrThrow({
    where: { nombre: 'Saladette', empresaId: null },
  });

  const donBenito = await ensureGlobalCropAndVariety(
    prisma,
    {
      nombre: 'Chile Jalapeño',
      nombreCientifico: 'Capsicum annuum',
      descripcion: 'Hortaliza de alta demanda en mercado nacional e industria',
    },
    {
      nombre: 'Don Benito',
      descripcion: 'Variedad vigorosa de fruto grande y pared gruesa',
      duracionCicloDias: 95,
    },
  );

  const criollo = await ensureGlobalCropAndVariety(
    prisma,
    {
      nombre: 'Maíz Blanco',
      nombreCientifico: 'Zea mays',
      descripcion: 'Grano básico para consumo regional y forraje',
    },
    {
      nombre: 'Criollo Valles Centrales',
      descripcion: 'Variedad adaptada a valles altos de temporal y riego auxiliar',
      duracionCicloDias: 135,
    },
  );

  const hass = await ensureGlobalCropAndVariety(
    prisma,
    {
      nombre: 'Aguacate',
      nombreCientifico: 'Persea americana',
      descripcion: 'Frutal perenne orientado a mercado nacional y exportación',
    },
    {
      nombre: 'Hass',
      descripcion: 'Variedad estándar de exportación por contenido de aceite',
      duracionCicloDias: 240,
    },
  );

  return { saladette, donBenito, criollo, hass };
}

async function main(): Promise<void> {
  console.log('1. Asegurando catálogos base del sistema (prisma/seed.ts)...');
  execSync('npx ts-node --transpile-only prisma/seed.ts', {
    stdio: 'inherit',
  });

  const prisma = createPrismaClient();
  const passwordService = new PasswordService();

  try {
    console.log('2. Limpiando datos previos de prueba (DELETE controlado)...');
    await cleanOperationalTables(prisma);

    console.log('3. Agregando cultivos y variedades adicionales para demo...');
    const { saladette, donBenito, criollo, hass } =
      await upsertExtraCrops(prisma);

    const passwordHash = await passwordService.hash(DEMO_PASSWORD);

    const [
      planProfesional,
      planProductor,
      rolAdmin,
      rolCapturista,
      rolContador,
      sueloFrancoArcilloso,
      sueloFranco,
      sueloFrancoArenoso,
      sueloArcilloso,
      unidadKg,
      unidadCaja20,
      unidadCostal50,
      unidadPieza,
      unidadJornal,
      unidadLitro,
      actPreparacion,
      actSiembra,
      actRiego,
      actFertilizacion,
      actFitosanitaria,
      catSemillas,
      catFertilizantes,
      catFertNpk,
      catAgroquimicos,
      catRiego,
      catManoObraMantenimiento,
      motivoPlaga,
      motivoGolpe,
    ] = await Promise.all([
      prisma.planSuscripcion.findUniqueOrThrow({ where: { codigo: 'PROFESIONAL' } }),
      prisma.planSuscripcion.findUniqueOrThrow({ where: { codigo: 'PRODUCTOR' } }),
      prisma.rol.findUniqueOrThrow({ where: { codigo: 'ADMIN' } }),
      prisma.rol.findUniqueOrThrow({ where: { codigo: 'CAPTURISTA' } }),
      prisma.rol.findUniqueOrThrow({ where: { codigo: 'CONTADOR' } }),
      prisma.tipoSuelo.findUniqueOrThrow({ where: { nombre: 'Franco-arcilloso' } }),
      prisma.tipoSuelo.findUniqueOrThrow({ where: { nombre: 'Franco' } }),
      prisma.tipoSuelo.findUniqueOrThrow({ where: { nombre: 'Franco-arenoso' } }),
      prisma.tipoSuelo.findUniqueOrThrow({ where: { nombre: 'Arcilloso' } }),
      prisma.unidadMedida.findUniqueOrThrow({ where: { codigo: 'KG' } }),
      prisma.unidadMedida.findUniqueOrThrow({ where: { codigo: 'CAJA_20KG' } }),
      prisma.unidadMedida.findUniqueOrThrow({ where: { codigo: 'COSTAL_50KG' } }),
      prisma.unidadMedida.findUniqueOrThrow({ where: { codigo: 'PIEZA' } }),
      prisma.unidadMedida.findUniqueOrThrow({ where: { codigo: 'JORNAL' } }),
      prisma.unidadMedida.findUniqueOrThrow({ where: { codigo: 'L' } }),
      prisma.tipoActividad.findUniqueOrThrow({ where: { nombre: 'Preparación de suelo' } }),
      prisma.tipoActividad.findUniqueOrThrow({ where: { nombre: 'Siembra' } }),
      prisma.tipoActividad.findUniqueOrThrow({ where: { nombre: 'Riego' } }),
      prisma.tipoActividad.findUniqueOrThrow({ where: { nombre: 'Fertilización' } }),
      prisma.tipoActividad.findUniqueOrThrow({ where: { nombre: 'Aplicación fitosanitaria' } }),
      prisma.categoriaGasto.findUniqueOrThrow({ where: { claveNombre: '0:0:Semillas' } }),
      prisma.categoriaGasto.findUniqueOrThrow({ where: { claveNombre: '0:0:Fertilizantes' } }),
      prisma.categoriaGasto.findFirstOrThrow({
        where: { empresaId: null, nombre: 'NPK' },
      }),
      prisma.categoriaGasto.findUniqueOrThrow({ where: { claveNombre: '0:0:Agroquímicos' } }),
      prisma.categoriaGasto.findUniqueOrThrow({ where: { claveNombre: '0:0:Riego' } }),
      prisma.categoriaGasto.findFirstOrThrow({
        where: { empresaId: null, nombre: 'Mantenimiento' },
      }),
      prisma.motivoMerma.findUniqueOrThrow({ where: { nombre: 'Plaga' } }),
      prisma.motivoMerma.findUniqueOrThrow({ where: { nombre: 'Golpe/Manejo' } }),
    ]);

    // =========================================================================
    // EMPRESA PRINCIPAL DE PRUEBAS (PLAN PROFESIONAL - ACTIVA)
    // =========================================================================
    console.log('4. Creando Empresa 1 (Agrícola Valle Verde) y sus 4 usuarios...');
    const empresa1 = await prisma.empresa.create({
      data: {
        planId: planProfesional.id,
        nombre: 'Agrícola Valle Verde',
        razonSocial: 'Agrícola Valle Verde S.P.R. de R.L.',
        rfc: 'AVV240510KL9',
        correo: 'contacto@valleverde.mx',
        telefono: '9512408810',
        direccion: 'Carretera Oaxaca-Tule Km 8.5, Santa María del Tule, Oaxaca',
        moneda: 'MXN',
        estadoSuscripcion: EstadoSuscripcion.ACTIVA,
        fechaInicioPlan: daysAgo(60),
        activo: true,
      },
    });

    const carlosAdmin = await prisma.usuario.create({
      data: {
        empresaId: empresa1.id,
        rolId: rolAdmin.id,
        nombre: 'Carlos',
        apellido: 'Mendoza',
        correo: 'carlos.admin@valleverde.mx',
        contrasenaHash: passwordHash,
        telefono: '9511110001',
        activo: true,
        ultimoAcceso: new Date(),
      },
    });

    const luisCapturista = await prisma.usuario.create({
      data: {
        empresaId: empresa1.id,
        rolId: rolCapturista.id,
        nombre: 'Luis',
        apellido: 'Hernández',
        correo: 'luis.campo@valleverde.mx',
        contrasenaHash: passwordHash,
        telefono: '9511110002',
        activo: true,
        ultimoAcceso: new Date(),
      },
    });

    const martaContador = await prisma.usuario.create({
      data: {
        empresaId: empresa1.id,
        rolId: rolContador.id,
        nombre: 'Marta',
        apellido: 'Rangel',
        correo: 'marta.finanzas@valleverde.mx',
        contrasenaHash: passwordHash,
        telefono: '9511110003',
        activo: true,
        ultimoAcceso: new Date(),
      },
    });

    await prisma.usuario.create({
      data: {
        empresaId: empresa1.id,
        rolId: rolCapturista.id,
        nombre: 'Pedro',
        apellido: 'Juárez',
        correo: 'pedro.inactivo@valleverde.mx',
        contrasenaHash: passwordHash,
        telefono: '9511110004',
        activo: false,
      },
    });

    // Categoría propia de la empresa + subcategoría
    const catEmpaque = await prisma.categoriaGasto.create({
      data: {
        empresaId: empresa1.id,
        nombre: 'Empaque y Embalaje',
        descripcion: 'Cajas, tarimas, etiquetas y fleje de cosecha',
        activo: true,
      },
    });
    const catCajasCarton = await prisma.categoriaGasto.create({
      data: {
        empresaId: empresa1.id,
        categoriaPadreId: catEmpaque.id,
        nombre: 'Cajas Cartón 20 kg',
        descripcion: 'Caja ventilada para tomate y chile de primera calidad',
        activo: true,
      },
    });

    // Predios y Parcelas
    console.log('5. Creando predios y parcelas con coordenadas y polígono...');
    const predioEncino = await prisma.predio.create({
      data: {
        empresaId: empresa1.id,
        nombre: 'Rancho El Encino',
        ubicacion: 'Santa María del Tule, Oaxaca',
        municipio: 'Santa María del Tule',
        entidadFederativa: 'Oaxaca',
        superficieTotal: 15.0,
        latitud: 17.0466,
        longitud: -96.636,
      },
    });

    const parcelaNorte = await prisma.parcela.create({
      data: {
        predioId: predioEncino.id,
        tipoSueloId: sueloFrancoArcilloso.id,
        nombre: 'Parcela Norte - Invernadero 1',
        superficie: 4.5,
        latitud: 17.0471,
        longitud: -96.6358,
        poligono: [
          { lat: 17.0474, lng: -96.6362 },
          { lat: 17.0474, lng: -96.6354 },
          { lat: 17.0468, lng: -96.6354 },
          { lat: 17.0468, lng: -96.6362 },
        ],
        estado: EstadoParcela.EN_USO,
      },
    });

    const parcelaSur = await prisma.parcela.create({
      data: {
        predioId: predioEncino.id,
        tipoSueloId: sueloFranco.id,
        nombre: 'Parcela Sur - Cielo Abierto',
        superficie: 6.0,
        latitud: 17.0461,
        longitud: -96.6364,
        poligono: [
          { lat: 17.0465, lng: -96.6369 },
          { lat: 17.0465, lng: -96.6359 },
          { lat: 17.0457, lng: -96.6359 },
          { lat: 17.0457, lng: -96.6369 },
        ],
        estado: EstadoParcela.EN_USO,
      },
    });

    const predioLoma = await prisma.predio.create({
      data: {
        empresaId: empresa1.id,
        nombre: 'Finca La Loma',
        ubicacion: 'Tlacolula de Matamoros, Oaxaca',
        municipio: 'Tlacolula de Matamoros',
        entidadFederativa: 'Oaxaca',
        superficieTotal: 10.0,
        latitud: 16.9542,
        longitud: -96.4758,
      },
    });

    const parcelaPoniente = await prisma.parcela.create({
      data: {
        predioId: predioLoma.id,
        tipoSueloId: sueloFrancoArenoso.id,
        nombre: 'Lote Poniente - Riego Goteo',
        superficie: 5.0,
        latitud: 16.9545,
        longitud: -96.4762,
        estado: EstadoParcela.EN_USO,
      },
    });

    await prisma.parcela.create({
      data: {
        predioId: predioLoma.id,
        tipoSueloId: sueloArcilloso.id,
        nombre: 'Lote Oriente - Libre para Siembra',
        superficie: 3.5,
        latitud: 16.9539,
        longitud: -96.4751,
        estado: EstadoParcela.DISPONIBLE,
      },
    });

    // Proveedores y Clientes
    console.log('6. Creando proveedores y clientes...');
    const provAgro = await prisma.proveedor.create({
      data: {
        empresaId: empresa1.id,
        nombre: 'Agroquímicos del Valle S.A.',
        rfc: 'ADV190312TT1',
        telefono: '9515021100',
        correo: 'ventas@agrovalle.mx',
        direccion: 'Av. Ferrocarril 412, Oaxaca de Juárez, Oaxaca',
        activo: true,
      },
    });

    const provSemillas = await prisma.proveedor.create({
      data: {
        empresaId: empresa1.id,
        nombre: 'Semillas y Plántulas Oaxaca',
        rfc: 'SPO210804MN2',
        telefono: '9515032200',
        correo: 'pedidos@semillasoax.mx',
        direccion: 'Central de Abastos Bodega 14, Oaxaca de Juárez',
        activo: true,
      },
    });

    const provRiego = await prisma.proveedor.create({
      data: {
        empresaId: empresa1.id,
        nombre: 'Riego y Maquinaria del Sur',
        rfc: 'RMS181120GH8',
        telefono: '9515043300',
        correo: 'soporte@riegosur.mx',
        direccion: 'Blvd. Guadalupe Hinojosa 88, Santa Cruz Xoxocotlán',
        activo: true,
      },
    });

    const cliCentral = await prisma.cliente.create({
      data: {
        empresaId: empresa1.id,
        nombre: 'Central de Abastos Mayorista Pérez',
        rfc: 'AMP170515AA4',
        telefono: '9516011001',
        correo: 'compras@abastosperez.mx',
        tipo: TipoCliente.MERCADO_MAYOREO,
        activo: true,
      },
    });

    const cliSuper = await prisma.cliente.create({
      data: {
        empresaId: empresa1.id,
        nombre: 'Supermercados Fresco Campo',
        rfc: 'SFC200920BB7',
        telefono: '9516022002',
        correo: 'proveedores@frescocampo.mx',
        tipo: TipoCliente.SUPERMERCADO,
        activo: true,
      },
    });

    await prisma.cliente.create({
      data: {
        empresaId: empresa1.id,
        nombre: 'Exportadora Pacífico Verde',
        rfc: 'EPV220110CC3',
        telefono: '5541003003',
        correo: 'logistica@pacificoverde.mx',
        tipo: TipoCliente.EXPORTADOR,
        activo: true,
      },
    });

    const cliRestaurante = await prisma.cliente.create({
      data: {
        empresaId: empresa1.id,
        nombre: 'Restaurante Tierra Oaxaqueña',
        rfc: 'RTO230601DD9',
        telefono: '9516044004',
        correo: 'cocina@tierraoax.mx',
        tipo: TipoCliente.RESTAURANTE,
        activo: true,
      },
    });

    // =========================================================================
    // CICLOS Y MOVIMIENTOS COMPLETOS
    // =========================================================================
    console.log('7. Creando ciclos (Finalizado, Activos y Suspendido) con labores, gastos, cosechas, mermas, ventas y cobros...');

    // 7A. Ciclo 1: FINALIZADO (Parcela Norte — histórico para comparativo)
    const cicloHistorico = await prisma.cicloProduccion.create({
      data: {
        empresaId: empresa1.id,
        parcelaId: parcelaNorte.id,
        variedadId: saladette.id,
        nombre: 'Tomate Saladette · Verano Anterior',
        fechaInicio: daysAgo(190),
        fechaFin: daysAgo(75),
        superficieSembrada: 4.5,
        metaProduccionKg: 18000,
        estado: EstadoCiclo.FINALIZADO,
        observaciones: 'Ciclo cerrado con buena rentabilidad y sin saldo pendiente',
        cerradoEn: daysAgo(75),
        cerradoPorId: carlosAdmin.id,
        creadoPorId: carlosAdmin.id,
      },
    });

    await prisma.actividad.create({
      data: {
        cicloId: cicloHistorico.id,
        tipoActividadId: actSiembra.id,
        responsableId: luisCapturista.id,
        creadoPorId: carlosAdmin.id,
        fecha: daysAgo(188),
        descripcion: 'Trasplante completo de plántula en invernadero 1',
        horasTrabajadas: 16.0,
      },
    });

    await prisma.gasto.create({
      data: {
        cicloId: cicloHistorico.id,
        categoriaId: catSemillas.id,
        proveedorId: provSemillas.id,
        unidadId: unidadPieza.id,
        creadoPorId: carlosAdmin.id,
        fecha: daysAgo(189),
        descripcion: 'Plántula de tomate ciclo verano + fertilización base',
        cantidad: 1,
        costoUnitario: 42000,
        impuesto: 0,
        total: 42000,
        numeroComprobante: 'FAC-HIST-001',
      },
    });

    const cosechaHist = await prisma.cosecha.create({
      data: {
        cicloId: cicloHistorico.id,
        unidadId: unidadKg.id,
        creadoPorId: luisCapturista.id,
        fecha: daysAgo(90),
        cantidad: 19000,
        calidad: CalidadCosecha.PRIMERA,
        observaciones: 'Corte acumulado de temporada verano',
      },
    });

    await prisma.merma.create({
      data: {
        cicloId: cicloHistorico.id,
        motivoId: motivoGolpe.id,
        cosechaId: cosechaHist.id,
        unidadId: unidadKg.id,
        creadoPorId: luisCapturista.id,
        fecha: daysAgo(88),
        cantidad: 500,
        etapa: EtapaMerma.POSCOSECHA,
        observaciones: 'Descarte por clasificación en empaque',
      },
    });

    const ventaHist = await prisma.venta.create({
      data: {
        cicloId: cicloHistorico.id,
        clienteId: cliCentral.id,
        creadoPorId: martaContador.id,
        fecha: daysAgo(85),
        numeroFactura: 'FAC-V-0901',
        descuento: 0,
        impuesto: 0,
        total: 115000,
        fechaLimitePago: daysAgo(70),
        estado: EstadoVenta.REGISTRADA,
        notas: 'Venta total liquidada del ciclo anterior',
        detalles: {
          create: {
            cosechaId: cosechaHist.id,
            unidadId: unidadKg.id,
            calidad: CalidadCosecha.PRIMERA,
            cantidad: 10000,
            precioUnitario: 11.5,
          },
        },
      },
    });

    await prisma.cobroVenta.create({
      data: {
        ventaId: ventaHist.id,
        registradoPorId: martaContador.id,
        fecha: daysAgo(80),
        monto: 115000,
        metodo: MetodoPago.TRANSFERENCIA,
        referencia: 'SPEI-HIST-901',
      },
    });

    // 7B. Ciclo 2: ACTIVO principal (Parcela Norte — Tomate Saladette Actual)
    const cicloTomate = await prisma.cicloProduccion.create({
      data: {
        empresaId: empresa1.id,
        parcelaId: parcelaNorte.id,
        variedadId: saladette.id,
        nombre: 'Tomate Saladette · Ciclo Actual 2026',
        fechaInicio: daysAgo(55),
        superficieSembrada: 4.5,
        metaProduccionKg: 22000,
        estado: EstadoCiclo.ACTIVO,
        observaciones: 'Ciclo principal en cosecha activa con fertirriego programado',
        creadoPorId: carlosAdmin.id,
      },
    });

    await prisma.actividad.createMany({
      data: [
        {
          cicloId: cicloTomate.id,
          tipoActividadId: actPreparacion.id,
          responsableId: luisCapturista.id,
          creadoPorId: carlosAdmin.id,
          fecha: daysAgo(54),
          descripcion: 'Barbecho, rastra y acolchado plástico en camas de cultivo',
          horasTrabajadas: 10.0,
        },
        {
          cicloId: cicloTomate.id,
          tipoActividadId: actSiembra.id,
          responsableId: luisCapturista.id,
          creadoPorId: carlosAdmin.id,
          fecha: daysAgo(50),
          descripcion: 'Trasplante de 45,000 plántulas de tomate Saladette',
          horasTrabajadas: 14.5,
        },
        {
          cicloId: cicloTomate.id,
          tipoActividadId: actRiego.id,
          responsableId: luisCapturista.id,
          creadoPorId: luisCapturista.id,
          fecha: daysAgo(5),
          descripcion: 'Riego por goteo 3 horas con revisión de presión en líneas',
          horasTrabajadas: 3.0,
        },
      ],
    });

    const actFertHoy = await prisma.actividad.create({
      data: {
        cicloId: cicloTomate.id,
        tipoActividadId: actFertilizacion.id,
        responsableId: luisCapturista.id,
        creadoPorId: luisCapturista.id,
        fecha: daysAgo(0),
        descripcion: 'Aplicación de fertilizante NPK foliar (editable dentro de 48h por Luis)',
        horasTrabajadas: 4.0,
      },
    });

    await prisma.gasto.createMany({
      data: [
        {
          cicloId: cicloTomate.id,
          categoriaId: catSemillas.id,
          proveedorId: provSemillas.id,
          unidadId: unidadPieza.id,
          creadoPorId: carlosAdmin.id,
          fecha: daysAgo(51),
          descripcion: 'Plántula certificada Tomate Saladette en charola',
          cantidad: 45000,
          costoUnitario: 0.85,
          impuesto: 0,
          total: 38250,
          numeroComprobante: 'FAC-SEM-101',
        },
        {
          cicloId: cicloTomate.id,
          categoriaId: catFertNpk.id,
          proveedorId: provAgro.id,
          actividadId: actFertHoy.id,
          unidadId: unidadCostal50.id,
          creadoPorId: martaContador.id,
          fecha: daysAgo(20),
          descripcion: 'Fertilizante soluble NPK 20-20-20 con micronutrientes',
          cantidad: 25,
          costoUnitario: 680,
          impuesto: 2720,
          total: 19720,
          numeroComprobante: 'FAC-NPK-204',
        },
        {
          cicloId: cicloTomate.id,
          categoriaId: catCajasCarton.id,
          proveedorId: provRiego.id,
          unidadId: unidadPieza.id,
          creadoPorId: martaContador.id,
          fecha: daysAgo(14),
          descripcion: 'Cajas de empaque ventiladas capacidad 20 kg',
          cantidad: 400,
          costoUnitario: 28,
          impuesto: 1792,
          total: 12992,
          numeroComprobante: 'FAC-EMP-309',
        },
        {
          cicloId: cicloTomate.id,
          categoriaId: catManoObraMantenimiento.id,
          actividadId: actFertHoy.id,
          unidadId: unidadJornal.id,
          creadoPorId: luisCapturista.id,
          fecha: daysAgo(0),
          descripcion: 'Jornales de poda, tutoreo y aplicación foliar (hoy)',
          cantidad: 12,
          costoUnitario: 350,
          impuesto: 0,
          total: 4200,
          numeroComprobante: 'REC-MO-015',
        },
      ],
    });

    const cosechaExtra = await prisma.cosecha.create({
      data: {
        cicloId: cicloTomate.id,
        unidadId: unidadCaja20.id,
        creadoPorId: luisCapturista.id,
        fecha: daysAgo(12),
        cantidad: 500, // 500 cajas x 20 kg = 10,000 kg
        calidad: CalidadCosecha.EXTRA,
        observaciones: 'Primer corte selecto de invernadero en cajas de 20 kg',
      },
    });

    const cosechaPrimera = await prisma.cosecha.create({
      data: {
        cicloId: cicloTomate.id,
        unidadId: unidadKg.id,
        creadoPorId: luisCapturista.id,
        fecha: daysAgo(3),
        cantidad: 4500, // 4,500 kg -> total cosechado = 14,500 kg
        calidad: CalidadCosecha.PRIMERA,
        observaciones: 'Segundo corte en báscula a granel',
      },
    });

    await prisma.merma.createMany({
      data: [
        {
          cicloId: cicloTomate.id,
          motivoId: motivoPlaga.id,
          unidadId: unidadKg.id,
          creadoPorId: luisCapturista.id,
          fecha: daysAgo(15),
          cantidad: 300,
          etapa: EtapaMerma.CAMPO,
          observaciones: 'Fruto dañado en surco por mosquita blanca (no resta stock cosechado)',
        },
        {
          cicloId: cicloTomate.id,
          motivoId: motivoGolpe.id,
          cosechaId: cosechaPrimera.id,
          unidadId: unidadKg.id,
          creadoPorId: luisCapturista.id,
          fecha: daysAgo(2),
          cantidad: 250,
          etapa: EtapaMerma.POSCOSECHA,
          observaciones: 'Fruto magullado en selección (sí resta del stock vendible)',
        },
      ],
    });

    // Ventas sobre Ciclo 2 (Stock neto = 14,500 - 250 = 14,250 kg)
    // Venta 1: PAGADA 100% (4,000 kg)
    const ventaPagada = await prisma.venta.create({
      data: {
        cicloId: cicloTomate.id,
        clienteId: cliCentral.id,
        creadoPorId: martaContador.id,
        fecha: daysAgo(10),
        numeroFactura: 'FAC-V-1001',
        descuento: 0,
        impuesto: 0,
        total: 76000,
        fechaLimitePago: daysFromNow(5),
        estado: EstadoVenta.REGISTRADA,
        notas: 'Entrega en andén 4 de Central de Abastos (liquidada)',
        detalles: {
          create: {
            cosechaId: cosechaExtra.id,
            unidadId: unidadCaja20.id,
            calidad: CalidadCosecha.EXTRA,
            cantidad: 200, // 4,000 kg
            precioUnitario: 380,
          },
        },
      },
    });
    await prisma.cobroVenta.create({
      data: {
        ventaId: ventaPagada.id,
        registradoPorId: martaContador.id,
        fecha: daysAgo(9),
        monto: 76000,
        metodo: MetodoPago.TRANSFERENCIA,
        referencia: 'SPEI-889120',
      },
    });

    // Venta 2: COBRO PARCIAL (3,000 kg — queda saldo pendiente para probar cobros y anulación)
    const ventaParcial = await prisma.venta.create({
      data: {
        cicloId: cicloTomate.id,
        clienteId: cliSuper.id,
        creadoPorId: martaContador.id,
        fecha: daysAgo(5),
        numeroFactura: 'FAC-V-1002',
        descuento: 0,
        impuesto: 0,
        total: 64500,
        fechaLimitePago: daysFromNow(10),
        estado: EstadoVenta.REGISTRADA,
        notas: 'Pedido semanal de cadena comercial con anticipo de $30,000',
        detalles: {
          create: {
            cosechaId: cosechaPrimera.id,
            unidadId: unidadKg.id,
            calidad: CalidadCosecha.PRIMERA,
            cantidad: 3000,
            precioUnitario: 21.5,
          },
        },
      },
    });
    await prisma.cobroVenta.create({
      data: {
        ventaId: ventaParcial.id,
        registradoPorId: martaContador.id,
        fecha: daysAgo(4),
        monto: 30000,
        metodo: MetodoPago.CHEQUE,
        referencia: 'CHQ-4501',
      },
    });

    // Venta 3: VENCIDA sin cobros (1,200 kg — genera alerta de cuenta vencida!)
    await prisma.venta.create({
      data: {
        cicloId: cicloTomate.id,
        clienteId: cliRestaurante.id,
        creadoPorId: carlosAdmin.id,
        fecha: daysAgo(24),
        numeroFactura: 'FAC-V-1003',
        descuento: 0,
        impuesto: 0,
        total: 26400,
        fechaLimitePago: daysAgo(9),
        estado: EstadoVenta.REGISTRADA,
        notas: 'Factura vencida pendiente de cobranza para probar alertas',
        detalles: {
          create: {
            unidadId: unidadKg.id,
            calidad: CalidadCosecha.PRIMERA,
            cantidad: 1200,
            precioUnitario: 22.0,
          },
        },
      },
    });

    // 7C. Ciclo 3: ACTIVO secundario (Parcela Sur — Chile Jalapeño con venta CANCELADA + venta PENDIENTE)
    const cicloChile = await prisma.cicloProduccion.create({
      data: {
        empresaId: empresa1.id,
        parcelaId: parcelaSur.id,
        variedadId: donBenito.id,
        nombre: 'Chile Jalapeño · Otoño 2026',
        fechaInicio: daysAgo(40),
        superficieSembrada: 6.0,
        metaProduccionKg: 15000,
        estado: EstadoCiclo.ACTIVO,
        observaciones: 'Lote a cielo abierto con riego por aspersión',
        creadoPorId: carlosAdmin.id,
      },
    });

    await prisma.actividad.createMany({
      data: [
        {
          cicloId: cicloChile.id,
          tipoActividadId: actSiembra.id,
          responsableId: luisCapturista.id,
          creadoPorId: carlosAdmin.id,
          fecha: daysAgo(39),
          descripcion: 'Siembra directa de Chile Jalapeño Don Benito',
          horasTrabajadas: 11.0,
        },
        {
          cicloId: cicloChile.id,
          tipoActividadId: actFitosanitaria.id,
          responsableId: luisCapturista.id,
          creadoPorId: luisCapturista.id,
          fecha: daysAgo(1),
          descripcion: 'Control preventivo contra pulgón con extracto orgánico',
          horasTrabajadas: 3.5,
        },
      ],
    });

    await prisma.gasto.createMany({
      data: [
        {
          cicloId: cicloChile.id,
          categoriaId: catAgroquimicos.id,
          proveedorId: provAgro.id,
          unidadId: unidadLitro.id,
          creadoPorId: martaContador.id,
          fecha: daysAgo(18),
          descripcion: 'Insumo orgánico preventivo para plagas foliares',
          cantidad: 20,
          costoUnitario: 450,
          impuesto: 0,
          total: 9000,
          numeroComprobante: 'FAC-AG-771',
        },
        {
          cicloId: cicloChile.id,
          categoriaId: catRiego.id,
          proveedorId: provRiego.id,
          unidadId: unidadPieza.id,
          creadoPorId: carlosAdmin.id,
          fecha: daysAgo(25),
          descripcion: 'Refacciones de válvulas y conectores de riego',
          cantidad: 10,
          costoUnitario: 950,
          impuesto: 0,
          total: 9500,
          numeroComprobante: 'FAC-RG-112',
        },
      ],
    });

    const cosechaChile = await prisma.cosecha.create({
      data: {
        cicloId: cicloChile.id,
        unidadId: unidadKg.id,
        creadoPorId: luisCapturista.id,
        fecha: daysAgo(6),
        cantidad: 2500,
        calidad: CalidadCosecha.PRIMERA,
        observaciones: 'Primer corte comercial de Chile Jalapeño',
      },
    });

    await prisma.venta.create({
      data: {
        cicloId: cicloChile.id,
        clienteId: cliCentral.id,
        creadoPorId: martaContador.id,
        fecha: daysAgo(4),
        numeroFactura: 'FAC-V-2001-CANC',
        descuento: 0,
        impuesto: 0,
        total: 12000,
        fechaLimitePago: daysFromNow(10),
        estado: EstadoVenta.CANCELADA,
        notas: 'Venta de muestra cancelada por cambio de pedido del cliente',
        detalles: {
          create: {
            cosechaId: cosechaChile.id,
            unidadId: unidadKg.id,
            calidad: CalidadCosecha.PRIMERA,
            cantidad: 500,
            precioUnitario: 24,
          },
        },
      },
    });

    await prisma.venta.create({
      data: {
        cicloId: cicloChile.id,
        clienteId: cliSuper.id,
        creadoPorId: martaContador.id,
        fecha: daysAgo(2),
        numeroFactura: 'FAC-V-2002',
        descuento: 0,
        impuesto: 0,
        total: 24000,
        fechaLimitePago: daysFromNow(14),
        estado: EstadoVenta.REGISTRADA,
        notas: 'Venta vigente pendiente de cobro',
        detalles: {
          create: {
            cosechaId: cosechaChile.id,
            unidadId: unidadKg.id,
            calidad: CalidadCosecha.PRIMERA,
            cantidad: 1000,
            precioUnitario: 24,
          },
        },
      },
    });

    // 7D. Ciclo 4: SUSPENDIDO (Lote Poniente — Maíz Blanco)
    const cicloMaiz = await prisma.cicloProduccion.create({
      data: {
        empresaId: empresa1.id,
        parcelaId: parcelaPoniente.id,
        variedadId: criollo.id,
        nombre: 'Maíz Blanco Criollo · Temporal 2026',
        fechaInicio: daysAgo(30),
        superficieSembrada: 5.0,
        metaProduccionKg: 12000,
        estado: EstadoCiclo.SUSPENDIDO,
        observaciones: 'Suspendido temporalmente por mantenimiento en equipo de bombeo',
        creadoPorId: carlosAdmin.id,
      },
    });

    await prisma.gasto.create({
      data: {
        cicloId: cicloMaiz.id,
        categoriaId: catSemillas.id,
        proveedorId: provSemillas.id,
        unidadId: unidadCostal50.id,
        creadoPorId: carlosAdmin.id,
        fecha: daysAgo(29),
        descripcion: 'Semilla seleccionada de maíz blanco criollo',
        cantidad: 8,
        costoUnitario: 800,
        impuesto: 0,
        total: 6400,
        numeroComprobante: 'FAC-MZ-044',
      },
    });

    // Auditoría inicial
    await prisma.bitacoraAuditoria.createMany({
      data: [
        {
          empresaId: empresa1.id,
          usuarioId: carlosAdmin.id,
          entidad: 'CicloProduccion',
          entidadId: cicloHistorico.id,
          accion: AccionAuditoria.CERRAR_CICLO,
          valoresAnteriores: { estado: 'ACTIVO' },
          valoresNuevos: { estado: 'FINALIZADO' },
          direccionIp: '127.0.0.1',
        },
        {
          empresaId: empresa1.id,
          usuarioId: carlosAdmin.id,
          entidad: 'CicloProduccion',
          entidadId: cicloTomate.id,
          accion: AccionAuditoria.CREAR,
          valoresNuevos: { nombre: cicloTomate.nombre, estado: 'ACTIVO' },
          direccionIp: '127.0.0.1',
        },
        {
          empresaId: empresa1.id,
          usuarioId: martaContador.id,
          entidad: 'Venta',
          entidadId: ventaPagada.id,
          accion: AccionAuditoria.CREAR,
          valoresNuevos: { numeroFactura: 'FAC-V-1001', total: 76000 },
          direccionIp: '127.0.0.1',
        },
      ],
    });

    // =========================================================================
    // EMPRESA SECUNDARIA (AISLAMIENTO MULTI-TENANT)
    // =========================================================================
    console.log('8. Creando Empresa 2 (Huerta Los Naranjos) para pruebas multi-tenant...');
    const empresa2 = await prisma.empresa.create({
      data: {
        planId: planProductor.id,
        nombre: 'Huerta Los Naranjos',
        razonSocial: 'Huerta Los Naranjos S.A. de C.V.',
        rfc: 'HLN250115QR2',
        correo: 'admin@losnaranjos.mx',
        telefono: '9513009900',
        direccion: 'Camino Real a Mitla Km 3, San Pablo Villa de Mitla, Oaxaca',
        moneda: 'MXN',
        estadoSuscripcion: EstadoSuscripcion.PRUEBA,
        fechaInicioPlan: daysAgo(10),
        activo: true,
      },
    });

    const sofiaAdmin = await prisma.usuario.create({
      data: {
        empresaId: empresa2.id,
        rolId: rolAdmin.id,
        nombre: 'Sofía',
        apellido: 'Morales',
        correo: 'sofia.admin@losnaranjos.mx',
        contrasenaHash: passwordHash,
        telefono: '9513009901',
        activo: true,
      },
    });

    const predioNaranjos = await prisma.predio.create({
      data: {
        empresaId: empresa2.id,
        nombre: 'Huerta San Pablo',
        ubicacion: 'Mitla, Oaxaca',
        municipio: 'San Pablo Villa de Mitla',
        entidadFederativa: 'Oaxaca',
        superficieTotal: 8.0,
        latitud: 16.9244,
        longitud: -96.3601,
      },
    });

    const parcelaHass = await prisma.parcela.create({
      data: {
        predioId: predioNaranjos.id,
        tipoSueloId: sueloFranco.id,
        nombre: 'Sector Aguacate Hass',
        superficie: 6.0,
        latitud: 16.9246,
        longitud: -96.3604,
        estado: EstadoParcela.EN_USO,
      },
    });

    await prisma.cicloProduccion.create({
      data: {
        empresaId: empresa2.id,
        parcelaId: parcelaHass.id,
        variedadId: hass.id,
        nombre: 'Aguacate Hass · Exportación 2026',
        fechaInicio: daysAgo(20),
        superficieSembrada: 6.0,
        metaProduccionKg: 14000,
        estado: EstadoCiclo.ACTIVO,
        observaciones: 'Empresa independiente para verificar aislamiento multi-tenant',
        creadoPorId: sofiaAdmin.id,
      },
    });

    console.log('✅ Seed demo completado con éxito.');
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((err) => {
  console.error('❌ Error al ejecutar seed-demo:', err);
  process.exit(1);
});
