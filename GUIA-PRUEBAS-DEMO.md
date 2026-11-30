# Guía de Pruebas y Datos Demo — Cultiva+ (CultivaMas)

Documento de referencia con todos los accesos, datos precargados en la base de datos de **Railway (`cultiva`, MySQL 8.4.13)** y en tu base local (`backend`), flujo operativo en la nube y lista de verificación funcional para pruebas desde el APK Android (y cliente Web PWA).

---

## 1. Conexión definitiva en la nube (Railway + APK)

- **Backend API en la nube (Railway, HTTPS fijo 24/7):**
  `https://backend-production-6794d9bc.up.railway.app/api/v1`
- **APK compilado (Android Release, 56.54 MB):**
  `frontend/build/app/outputs/flutter-apk/app-release.apk`
- **URL de API embebida en este APK:**
  `https://backend-production-6794d9bc.up.railway.app/api/v1`
- **Cliente Web PWA en vivo (Cloudflare Pages, HTTPS fijo gratuito, ideal para iOS Safari y navegador):**
  `https://cultiva-plus.pages.dev` (último deploy: `https://4bd69a96.cultiva-plus.pages.dev`)
  *(En iPhone/iPad: abrir en **Safari** -> botón **Compartir** -> **Agregar a la pantalla de inicio** para usarla como app en pantalla completa).*

> **Ya NO necesitás tener tu laptop encendida ni usar `trycloudflare.com` para probar el APK.** El backend y la base MySQL `8.4.13` corren directamente en Railway.

### Cómo ver en HeidiSQL los datos que guarda la app en Railway

HeidiSQL es solo un visor SQL (no se sincroniza automáticamente con tu MySQL local `localhost:3306`). Para ver en vivo lo que registre tu compañero en la nube, creá una **segunda sesión** en HeidiSQL:

- **Host / IP:** `tokaido.proxy.rlwy.net`
- **Puerto:** `46666`
- **Usuario:** `root`
- **Contraseña:** `MYSQL_ROOT_PASSWORD` (consultala en el panel de Railway -> servicio `MySQL` -> pestaña `Variables`)
- **Base de datos:** `cultiva`

*(Nota de seguridad: el backend en Railway se conecta a MySQL por red interna privada `mysql.railway.internal:3306`; el puerto `46666` es únicamente para acceso externo como HeidiSQL o migraciones. Cuando pasen a producción real, conviene cerrarlo).*

### Comandos útiles (solo si querés recompilar o resetear datos)

1. **Para recargar desde cero estos mismos datos demo en tu MySQL local:**
   ```powershell
   cd C:\Uni_Ar\DGS-1002\Integradora-2026\Cultiva+_Repo_Alexis\backend
   npm run db:seed:demo
   ```

2. **Para compilar de nuevo el APK apuntando a Railway:**
   ```powershell
   cd C:\Uni_Ar\DGS-1002\Integradora-2026\Cultiva+_Repo_Alexis\frontend
   flutter build apk --release --android-skip-build-dependency-validation --dart-define=API_BASE_URL=https://backend-production-6794d9bc.up.railway.app/api/v1
   ```

3. **Para recompilar y republicar la Web PWA en Cloudflare Pages:**
   ```powershell
   cd C:\Uni_Ar\DGS-1002\Integradora-2026\Cultiva+_Repo_Alexis\frontend
   flutter build web --release --dart-define=API_BASE_URL=https://backend-production-6794d9bc.up.railway.app/api/v1
   npx --yes wrangler pages deploy build/web --project-name=cultiva-plus --branch=main --commit-dirty=true
   ```

---

## 2. Cuentas de Prueba y Roles (RBAC + Multi-Tenant)

**Contraseña universal para las 5 cuentas:** `CultivaDemo123!`

| ID | Nombre | Correo | Rol | Empresa | Teléfono | Estado | Qué probar con esta cuenta |
|---:|---|---|---|---|---|---|---|
| `1` | **Carlos Mendoza** | `carlos.admin@valleverde.mx` | `ADMIN` | Agrícola Valle Verde (`ID 1`) | `9511110001` | **Activo** | Acceso total (19 permisos): empresa, usuarios, predios, parcelas, ciclos (crear/cerrar/reabrir), operaciones, ventas, cobros, reportes, exportaciones y auditoría. |
| `2` | **Luis Hernández** | `luis.campo@valleverde.mx` | `CAPTURISTA` | Agrícola Valle Verde (`ID 1`) | `9511110002` | **Activo** | Operación en campo: registrar actividades, gastos, cosechas y mermas. Puede editar sus registros recientes (dentro de 48h). **No** debe ver ventas, cobros, reportes financieros ni auditoría (`403 Forbidden`). |
| `3` | **Marta Rangel** | `marta.finanzas@valleverde.mx` | `CONTADOR` | Agrícola Valle Verde (`ID 1`) | `9511110003` | **Activo** | Finanzas y comercialización: proveedores, clientes, gastos (todos), ventas, cancelar ventas, registrar/anular cobros, reportes y exportaciones CSV/XLSX/PDF. **No** administra empresa/usuarios/ciclos ni ve auditoría (`403 Forbidden`). |
| `4` | **Pedro Juárez** | `pedro.inactivo@valleverde.mx` | `CAPTURISTA` | Agrícola Valle Verde (`ID 1`) | `9511110004` | **Inactivo** (`activo=0`) | Prueba negativa de login: debe rechazar acceso (`401`: *"La cuenta de usuario está desactivada"*). |
| `5` | **Sofía Morales** | `sofia.admin@losnaranjos.mx` | `ADMIN` | Huerta Los Naranjos (`ID 2`) | `9513009901` | **Activo** | Prueba multi-tenant: al entrar solo ve `1` predio, `1` parcela y `1` ciclo de *Huerta Los Naranjos*, y `0` ventas/clientes/gastos de *Agrícola Valle Verde*. |

---

## 3. Empresas y Planes de Suscripción

| ID | Empresa | Razón Social | RFC | Correo / Teléfono | Plan (`planId`) | Estado | Límites del Plan |
|---:|---|---|---|---|---|---|---|
| `1` | **Agrícola Valle Verde** | Agrícola Valle Verde S.P.R. de R.L. | `AVV240510KL9` | `contacto@valleverde.mx` · `9512408810` | **Profesional** (`ID 3`, \$1,299/mes) | `ACTIVA` | Hasta `30` parcelas, `10` usuarios, **incluye reportes** (`1`). |
| `2` | **Huerta Los Naranjos** | Huerta Los Naranjos S.A. de C.V. | `HLN250115QR2` | `admin@losnaranjos.mx` · `9513009900` | **Productor** (`ID 2`, \$699/mes) | `PRUEBA` | Hasta `10` parcelas, `3` usuarios, `incluyeReportes = 0`. |

*(También existe el plan `ID 1`: **Básico** — \$299/mes, hasta `3` parcelas, `1` usuario).*

---

## 4. Estructura Geográfica: Predios y Parcelas

| Predio | Empresa | Ubicación / Coordenadas | Sup. Total | Parcela | Sup. Parcela | Tipo de Suelo | Coordenadas / Polígono | Estado |
|---|---|---|---|---|---:|---|---|---|
| **1. Rancho El Encino** | Valle Verde (`1`) | Santa María del Tule, Oaxaca (`17.0466, -96.636`) | `15 ha` | **1. Parcela Norte - Invernadero 1** | `4.5 ha` | Franco-arcilloso | `17.0471, -96.6358` + polígono 4 puntos | `EN_USO` |
| **1. Rancho El Encino** | Valle Verde (`1`) | Santa María del Tule, Oaxaca (`17.0466, -96.636`) | `15 ha` | **2. Parcela Sur - Cielo Abierto** | `6.0 ha` | Franco | `17.0461, -96.6364` + polígono 4 puntos | `EN_USO` |
| **2. Finca La Loma** | Valle Verde (`1`) | Tlacolula de Matamoros, Oaxaca (`16.9542, -96.4758`) | `10 ha` | **3. Lote Poniente - Riego Goteo** | `5.0 ha` | Franco-arenoso | `16.9545, -96.4762` (sin polígono) | `EN_USO` |
| **2. Finca La Loma** | Valle Verde (`1`) | Tlacolula de Matamoros, Oaxaca (`16.9542, -96.4758`) | `10 ha` | **4. Lote Oriente - Libre para Siembra** | `3.5 ha` | Arcilloso | `16.9539, -96.4751` (sin polígono) | **`DISPONIBLE`** |
| **3. Huerta San Pablo** | Los Naranjos (`2`) | San Pablo Villa de Mitla, Oaxaca (`16.9244, -96.3601`) | `8 ha` | **5. Sector Aguacate Hass** | `6.0 ha` | Franco | `16.9246, -96.3604` (sin polígono) | `EN_USO` |

> **Espacio libre para crear parcelas en pruebas:**
> - *Rancho El Encino*: `15.0 - 10.5 = 4.5 ha` disponibles.
> - *Finca La Loma*: `10.0 - 8.5 = 1.5 ha` disponibles.
> - *Lote Oriente (Parcela 4)* está `DISPONIBLE` para crear un **nuevo ciclo de producción** desde la app.

---

## 5. Catálogos Disponibles

- **Cultivos y Variedades:**
  - `1` **Tomate** (*Solanum lycopersicum*) -> `Saladette` (120 días)
  - `2` **Chile Jalapeño** (*Capsicum annuum*) -> `Don Benito` (95 días)
  - `3` **Maíz Blanco** (*Zea mays*) -> `Criollo Valles Centrales` (135 días)
  - `4` **Aguacate** (*Persea americana*) -> `Hass` (240 días)
- **Tipos de Suelo:** Arcilloso, Arenoso, Franco, Franco-arcilloso, Franco-arenoso, Limoso.
- **Unidades de Medida:** `KG` (1 kg), `TON` (1000 kg), `G` (0.001 kg), `CAJA_20KG` (20 kg), `COSTAL_50KG` (50 kg), `L`, `ML`, `HA`, `HR`, `JORNAL`, `PIEZA`.
- **Tipos de Actividad:** Preparación de suelo, Siembra, Riego, Fertilización, Aplicación fitosanitaria, Deshierbe, Poda, Tutoreo, Cosecha, Empaque.
- **Motivos de Merma:** Plaga, Enfermedad, Lluvia/Granizo, Sequía, Golpe/Manejo, Sobremaduración, Robo, Rechazo del comprador.
- **Categorías de Gasto (16 del sistema + 2 personalizadas de Valle Verde):**
  - Sistema: Mano de obra (`Siembra`, `Mantenimiento`, `Cosecha`), Semillas, Fertilizantes (`NPK`, `Orgánicos`), Agroquímicos, Riego, Combustible, Maquinaria, Transporte, Servicios, Herramientas, Otros.
  - Personalizadas (`Agrícola Valle Verde`): **Empaque y Embalaje** (`ID 17`) -> subcategoría **Cajas Cartón 20 kg** (`ID 18`).

---

## 6. Proveedores y Clientes (Agrícola Valle Verde)

### Proveedores (`proveedor`)
| ID | Nombre | RFC | Teléfono | Correo | Dirección |
|---:|---|---|---|---|---|
| `1` | Agroquímicos del Valle S.A. | `ADV190312TT1` | `9515021100` | `ventas@agrovalle.mx` | Av. Ferrocarril 412, Oaxaca de Juárez, Oaxaca |
| `2` | Semillas y Plántulas Oaxaca | `SPO210804MN2` | `9515032200` | `pedidos@semillasoax.mx` | Central de Abastos Bodega 14, Oaxaca de Juárez |
| `3` | Riego y Maquinaria del Sur | `RMS181120GH8` | `9515043300` | `soporte@riegosur.mx` | Blvd. Guadalupe Hinojosa 88, Santa Cruz Xoxocotlán |

### Clientes (`cliente`)
| ID | Nombre | Tipo | RFC | Teléfono | Correo | Uso en demo |
|---:|---|---|---|---|---|---|
| `1` | Central de Abastos Mayorista Pérez | `MERCADO_MAYOREO` | `AMP170515AA4` | `9516011001` | `compras@abastosperez.mx` | Ventas liquidadas y venta cancelada |
| `2` | Supermercados Fresco Campo | `SUPERMERCADO` | `SFC200920BB7` | `9516022002` | `proveedores@frescocampo.mx` | Venta parcial y venta pendiente |
| `3` | Exportadora Pacífico Verde | `EXPORTADOR` | `EPV220110CC3` | `5541003003` | `logistica@pacificoverde.mx` | **Sin ventas aún** (ideal para crear venta nueva) |
| `4` | Restaurante Tierra Oaxaqueña | `RESTAURANTE` | `RTO230601DD9` | `9516044004` | `cocina@tierraoax.mx` | Venta vencida (dispara alerta de cobranza) |

---

## 7. Ciclos de Producción e Indicadores Reales (Vistas SQL)

| Ciclo | Empresa | Parcela | Cultivo / Variedad | Estado | Fechas / Meta | Costo Total | Cosechado | Merma Poscosecha / Campo | Vendido | Disponible | Ingresos | Cobrado | Por Cobrar | Ganancia | Margen / ROI |
|---:|---|---|---|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| **`1`** | Valle Verde (`1`) | Parcela 1 (`4.5 ha`) | Tomate · Saladette | **`FINALIZADO`** | `2026-05-20` -> `2026-09-12` (Meta `18,000 kg`) | `$42,000` | `19,000 kg` | `500 kg` / `0 kg` | `10,000 kg` | `8,500 kg` | `$115,000` | `$115,000` | `$0` | `$73,000` | `63.48%` / `173.81%` |
| **`2`** | Valle Verde (`1`) | Parcela 1 (`4.5 ha`) | Tomate · Saladette | **`ACTIVO`** | `2026-10-02` (Meta `22,000 kg`) | `$75,162` | `14,500 kg` | `250 kg` / `300 kg` | `8,200 kg` | `6,050 kg` | `$166,900` | `$106,000` | `$60,900` | `$91,738` | `54.97%` (`-8.51 pp` vs Ciclo 1) / `122.05%` |
| **`3`** | Valle Verde (`1`) | Parcela 2 (`6 ha`) | Chile Jalapeño · Don Benito | **`ACTIVO`** | `2026-10-17` (Meta `15,000 kg`) | `$18,500` | `2,500 kg` | `0 kg` / `0 kg` | `1,000 kg` | `1,500 kg` | `$24,000` | `$0` | `$24,000` | `$5,500` | `22.92%` / `29.73%` |
| **`4`** | Valle Verde (`1`) | Parcela 3 (`5 ha`) | Maíz Blanco · Criollo | **`SUSPENDIDO`** | `2026-10-27` (Meta `12,000 kg`) | `$6,400` | `0 kg` | `0 kg` / `0 kg` | `0 kg` | `0 kg` | `$0` | `$0` | `$0` | `-$6,400` | `N/A` / `-100%` |
| **`5`** | Los Naranjos (`2`) | Parcela 5 (`6 ha`) | Aguacate · Hass | **`ACTIVO`** | `2026-11-06` (Meta `14,000 kg`) | `$0` | `0 kg` | `0 kg` / `0 kg` | `0 kg` | `0 kg` | `$0` | `$0` | `$0` | `$0` | `N/A` / `N/A` |

---

## 8. Detalle de Movimientos Cargados

### Actividades (`actividad` — 7 registros)
1. **ID 1** (Ciclo 1, `2026-05-22`, Siembra, `16 h`): Trasplante completo de plántula en invernadero 1.
2. **ID 2** (Ciclo 2, `2026-10-03`, Preparación de suelo, `10 h`): Barbecho, rastra y acolchado plástico en camas de cultivo.
3. **ID 3** (Ciclo 2, `2026-10-07`, Siembra, `14.5 h`): Trasplante de 45,000 plántulas de tomate Saladette.
4. **ID 4** (Ciclo 2, `2026-11-21`, Riego, `3 h`): Riego por goteo 3 horas con revisión de presión en líneas.
5. **ID 5** (Ciclo 2, `2026-11-26`, Fertilización, `4 h`): *Aplicación de fertilizante NPK foliar (editable dentro de 48h por Luis)* (creada por Luis hoy — tiene **2 gastos vinculados**).
6. **ID 6** (Ciclo 3, `2026-10-18`, Siembra, `11 h`): Siembra directa de Chile Jalapeño Don Benito.
7. **ID 7** (Ciclo 3, `2026-11-25`, Aplicación fitosanitaria, `3.5 h`): Control preventivo contra pulgón con extracto orgánico.

### Gastos (`gasto` — 8 registros)
| ID | Ciclo | Fecha | Comprobante | Categoría | Cantidad × Costo Unit. (+ IVA) | Total | Creado por | Vínculo Actividad |
|---:|---:|---|---|---|---|---:|---|---|
| `1` | `1` | `2026-05-21` | `FAC-HIST-001` | Semillas | `1 PIEZA × $42,000` | `$42,000` | Carlos (`1`) | — |
| `2` | `2` | `2026-10-06` | `FAC-SEM-101` | Semillas | `45,000 PIEZA × $0.85` | `$38,250` | Carlos (`1`) | — |
| `3` | `2` | `2026-11-06` | `FAC-NPK-204` | Fertilizantes / NPK | `25 COSTAL_50KG × $680` (+ `$2,720` IVA) | `$19,720` | Marta (`3`) | **Actividad 5** |
| `4` | `2` | `2026-11-12` | `FAC-EMP-309` | Empaque / Cajas Cartón 20 kg | `400 PIEZA × $28` (+ `$1,792` IVA) | `$12,992` | Marta (`3`) | — |
| `5` | `2` | `2026-11-26` | `REC-MO-015` | Mano de obra / Mantenimiento | `12 JORNAL × $350` | `$4,200` | Luis (`2`) | **Actividad 5** |
| `6` | `3` | `2026-11-08` | `FAC-AG-771` | Agroquímicos | `20 L × $450` | `$9,000` | Marta (`3`) | — |
| `7` | `3` | `2026-11-01` | `FAC-RG-112` | Riego | `10 PIEZA × $950` | `$9,500` | Carlos (`1`) | — |
| `8` | `4` | `2026-10-28` | `FAC-MZ-044` | Semillas | `8 COSTAL_50KG × $800` | `$6,400` | Carlos (`1`) | — |

### Cosechas (`cosecha` — 4 registros) y Mermas (`merma` — 3 registros)
- **Cosecha 1** (Ciclo 1, `2026-08-28`): `19,000 KG`, `PRIMERA`.
- **Cosecha 2** (Ciclo 2, `2026-11-14`): `500 CAJA_20KG` (`10,000 kg` equivalentes), `EXTRA`.
- **Cosecha 3** (Ciclo 2, `2026-11-23`): `4,500 KG`, `PRIMERA`.
- **Cosecha 4** (Ciclo 3, `2026-11-20`): `2,500 KG`, `PRIMERA`.
- **Merma 1** (Ciclo 1, `2026-08-30`): `500 KG`, `POSCOSECHA`, *Golpe/Manejo*, ligada a Cosecha 1.
- **Merma 2** (Ciclo 2, `2026-11-11`): `300 KG`, `CAMPO`, *Plaga*, sin `cosechaId` (demuestra que merma en campo **no resta** stock cosechado vendible).
- **Merma 3** (Ciclo 2, `2026-11-24`): `250 KG`, `POSCOSECHA`, *Golpe/Manejo*, ligada a Cosecha 3 (demuestra que merma poscosecha **sí resta** inventario vendible).

### Ventas (`venta` — 6 registros) y Cobros (`cobro_venta` — 3 registros)
| Venta | Factura | Ciclo | Cliente | Fecha / Límite | Detalle | Total | Cobrado | Saldo | Estado Pago / Venta |
|---:|---|---:|---|---|---|---|---:|---:|---|
| `1` | `FAC-V-0901` | `1` | Mayorista Pérez (`1`) | `2026-09-02` / `2026-09-17` | `10,000 KG` PRIMERA × `$11.50` (Cosecha 1) | `$115,000` | `$115,000` (`SPEI-HIST-901`) | `$0` | **PAGADA** (`REGISTRADA`) |
| `2` | `FAC-V-1001` | `2` | Mayorista Pérez (`1`) | `2026-11-16` / `2026-12-01` | `200 CAJA_20KG` EXTRA × `$380` (Cosecha 2) | `$76,000` | `$76,000` (`SPEI-889120`) | `$0` | **PAGADA** (`REGISTRADA`) |
| `3` | `FAC-V-1002` | `2` | Fresco Campo (`2`) | `2026-11-21` / `2026-12-06` | `3,000 KG` PRIMERA × `$21.50` (Cosecha 3) | `$64,500` | `$30,000` (`CHQ-4501`, Cheque) | `$34,500` | **PARCIAL** (`REGISTRADA`) |
| `4` | `FAC-V-1003` | `2` | Restaurante Tierra Oax. (`4`) | `2026-11-02` / **`2026-11-17`** | `1,200 KG` PRIMERA × `$22.00` (sin cosecha) | `$26,400` | `$0` | `$26,400` | **VENCIDA** (`REGISTRADA`) |
| `5` | `FAC-V-2001-CANC` | `3` | Mayorista Pérez (`1`) | `2026-11-22` / `2026-12-06` | `500 KG` PRIMERA × `$24.00` (Cosecha 4) | `$12,000` | `$0` | `$0` | **CANCELADA** |
| `6` | `FAC-V-2002` | `3` | Fresco Campo (`2`) | `2026-11-24` / `2026-12-10` | `1,000 KG` PRIMERA × `$24.00` (Cosecha 4) | `$24,000` | `$0` | `$24,000` | **PENDIENTE** (`REGISTRADA`) |

### Adjuntos (`adjunto`) y Auditoría (`bitacora_auditoria`)
- **`adjunto`:** `0` registros precargados intencionalmente, para que al probar subida/descarga de fotos o PDFs desde la app se creen y consulten objetos reales en **Cloudflare R2** sin errores `404`.
- **`bitacora_auditoria`:** `3` eventos iniciales (`CERRAR_CICLO` Ciclo 1, `CREAR` Ciclo 2, `CREAR` Venta 2), más los que se vayan generando durante sus pruebas.

---

## 9. Checklist de Pruebas para el Compañero (QA)

1. **Autenticación y Seguridad:**
   - Iniciar sesión con `pedro.inactivo@valleverde.mx` / `CultivaDemo123!` -> confirmar rechazo por cuenta desactivada.
   - Iniciar sesión con `carlos.admin@valleverde.mx` -> verificar menú completo, dashboard e indicadores.
   - Probar **"Olvidé mi contraseña"** si quieren validar el flujo de correo con Brevo (ajustando correo real si hace falta).
2. **Permisos por Rol (RBAC) y Multi-Tenant:**
   - Entrar como **Luis (`CAPTURISTA`)**: crear una actividad/cosecha, editar la actividad `ID 5` o gasto `ID 5` de hoy (dentro de 48h), intentar editar registros antiguos y comprobar que no tenga acceso a Ventas/Cobros/Reportes/Auditoría.
   - Entrar como **Marta (`CONTADOR`)**: entrar a Ventas/Cobros, registrar un abono parcial a `FAC-V-1002` o `FAC-V-2002`, **anular** ese cobro de prueba (verifica que el fix de `cobros/:id/anular` funciona), y revisar cuentas por cobrar vencidas (`FAC-V-1003`).
   - Entrar como **Sofía (`sofia.admin@losnaranjos.mx`)**: confirmar aislamiento total de datos respecto a *Agrícola Valle Verde*.
3. **Ciclos y Catálogos (como Carlos `ADMIN`):**
   - Crear un ciclo nuevo en `Parcela 4 (Lote Oriente - Libre para Siembra)`, probando cultivo/variedad, temporada, fecha estimada de cierre, descripción y la opción de iniciar al guardar o dejar como Planificado.
   - Reanudar el **Ciclo 4 (`SUSPENDIDO`)** de Maíz Blanco, editar los datos del ciclo desde el menú superior y revisar pestañas *Resumen* / *Campo* / *Dinero* / *Historial*.
   - Editar una parcela/predio verificando su estado operativo (`DISPONIBLE` / `DESCANSO` / `INACTIVA`) y la validación de superficie disponible del predio en servidor y app.
   - Crear una categoría o subcategoría de gasto nueva (`categoriaPadreId`) o usar `Cajas Cartón 20 kg`.
4. **Ventas Multi-Renglón y Registros Operativos:**
   - Capturar una venta con 2 o más renglones (`+ Agregar otro renglón de venta`) combinando calidades/unidades (`kg`, `caja 20 kg`, `costal 50 kg`), descuento/impuesto y número de factura; luego verificar el desglose completo en `SaleDetailScreen`, el filtro **Vigentes / Canceladas / Todas** y que las ventas canceladas queden excluidas de **Cuentas por cobrar**.
   - Abrir cualquier actividad, gasto, cosecha o merma en la bitácora y probar la ficha de detalle + edición completa (tipo de actividad, responsable, categoría, proveedor, actividad vinculada, calidad, motivo, etapa y cosecha vinculada).
5. **Adjuntos (Cloudflare R2):**
   - Subir una foto o PDF en el Gasto `5` o en la Actividad `5` (o en una Venta/Cobro) y abrir el enlace de descarga desde el teléfono.
6. **Reportes, Comparativo y Exportaciones (como Carlos o Marta):**
   - Revisar **Comparativo de ciclos** filtrando por parcela y eligiendo dos ciclos (por ejemplo Ciclo 1 vs Ciclo 2 en `Parcela 1`).
   - Revisar en **Reportes** la opción `Todos los ciclos` y el desglose expandible (`Ver desglose`) con **Costos por categoría**, **Costos y horas por actividad** y **Desglose de mermas**.
   - Descargar reportes en **PDF / XLSX / CSV** desde la app y confirmar que se guardan en **Descargas** con confirmación en pantalla.

---

## 10. Pendiente para Fase Posterior (Producción Completa)

- Cerrar el proxy TCP público de MySQL (`tokaido.proxy.rlwy.net:46666`) y evaluar plan fijo/pago según tráfico real cuando terminen las pruebas en capa gratuita.
- Configurar publicación móvil definitiva en tiendas:
  - **Android:** firma Release con keystore propio (`.aab` para Google Play o `.apk` firmado con keystore fijo).
  - **iOS:** compilación nativa en macOS con Xcode y Apple Developer Program (TestFlight / App Store), complementando la PWA Web.
