import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'auth_service.dart';
import 'backend_repository.dart';
import 'models.dart';

class AppStore extends ChangeNotifier {
  AppStore({
    AuthService? authService,
    BackendRepository? backendRepository,
    bool loadRemoteDataOnSignIn = true,
  }) : _authService = authService ?? BackendAuthService(),
       _backendRepository = backendRepository ?? BackendRepository(),
       _loadRemoteDataOnSignIn = loadRemoteDataOnSignIn;

  final AuthService _authService;
  final BackendRepository _backendRepository;
  final bool _loadRemoteDataOnSignIn;
  String? startupError;
  String? dataError;
  bool isLoadingData = false;
  bool _staticCatalogsLoaded = false;
  int _sessionEpoch = 0;
  int _requestSeq = 0;
  int _activeFetchCount = 0;
  final Map<String, int> _keyVersion = {};
  Map<String, dynamic>? companyProfile;
  final Map<String, List<Map<String, dynamic>>> catalogs = {};
  final Map<String, List<Map<String, dynamic>>> _workspaceRaw = {
    'cycles': const [],
    'activities': const [],
    'expenses': const [],
    'harvests': const [],
    'losses': const [],
    'sales': const [],
    'properties': const [],
    'parcels': const [],
    'clients': const [],
    'suppliers': const [],
    'expenseCategories': const [],
    'crops': const [],
    'activityTypes': const [],
    'soilTypes': const [],
    'units': const [],
    'lossReasons': const [],
    'varieties': const [],
    'users': const [],
    'audit': const [],
    'profitability': const [],
  };

  static const permissions = [
    'empresa:administrar',
    'usuario:administrar',
    'estructura:administrar',
    'catalogo:administrar',
    'tercero:administrar',
    'ciclo:crear',
    'ciclo:cerrar',
    'actividad:crear',
    'gasto:crear',
    'cosecha:crear',
    'merma:crear',
    'venta:ver',
    'venta:crear',
    'venta:cancelar',
    'cobro:ver',
    'cobro:crear',
    'reporte:ver',
    'reporte:exportar',
    'auditoria:ver',
  ];

  UserRole role = UserRole.admin;
  AppUser? _sessionUser;
  final List<FarmProperty> properties = [];
  final List<BusinessPartner> clients = [];
  final List<BusinessPartner> suppliers = [];
  final List<AppUser> users = [];
  final List<AuditEntry> auditEntries = [];
  final List<ProfitabilityAlert> alerts = [];
  final Set<String> _dismissedAlertKeys = {};
  final List<FarmCycle> cycles = [];
  final List<Sale> sales = [];
  final List<ActivityRecord> records = [];

  FarmCycle cycle(String id) => cycles.firstWhere((item) => item.id == id);
  AppUser get currentUser {
    final sessionUser = _sessionUser;
    if (sessionUser != null) return sessionUser;
    for (final user in users) {
      if (user.role == role) return user;
    }
    return AppUser(name: '', email: '', role: role);
  }

  bool get isAuthenticated => _sessionUser != null;
  bool notificationsEnabled = true;

  bool canEditRecord(ActivityRecord record) =>
      !isAuthenticated ||
      role == UserRole.admin ||
      record.createdById == _sessionUser?.id;

  bool canDeleteRecord(ActivityRecord record) =>
      !isAuthenticated || role == UserRole.admin;

  double availableKg(FarmCycle cycle) {
    final hasLoadedSales = role != UserRole.capturista && sales.isNotEmpty;
    final soldFromSales = sales
        .where((sale) => sale.cycleId == cycle.id && !sale.cancelled)
        .fold<double>(0, (sum, sale) => sum + sale.kg);
    final effectiveSold = hasLoadedSales ? soldFromSales : cycle.soldKg;
    return (cycle.harvestedKg - cycle.postHarvestLossKg - effectiveSold).clamp(
      0,
      double.infinity,
    );
  }

  Future<void> restoreSession() async {
    try {
      final user = await _authService.restoreSession();
      if (user != null) {
        _sessionUser = user;
        role = user.role;
        _clearWorkspace();
        await loadWorkspace();
      }
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        startupError = 'Tu sesión expiró. Inicia sesión de nuevo.';
      } else {
        startupError = error.message;
      }
    }
    notifyListeners();
  }

  Future<void> signIn({required String email, required String password}) async {
    final user = await _authService.signIn(email: email, password: password);
    _sessionUser = user;
    role = user.role;
    startupError = null;
    _clearWorkspace();
    notifyListeners();
    if (_loadRemoteDataOnSignIn) await loadWorkspace();
  }

  Future<void> signOut() async {
    try {
      await _authService.signOut();
    } finally {
      _sessionUser = null;
      role = UserRole.admin;
      _clearWorkspace();
      notifyListeners();
    }
  }

  Future<void> loadWorkspace({bool forceCatalogs = false}) async {
    if (!isAuthenticated) return;
    final includeStaticCatalogs = forceCatalogs || !_staticCatalogsLoaded;
    final keys = <String>{
      if (role == UserRole.admin) '__company__',
      if (role != UserRole.capturista) ...['__alerts__', 'profitability'],
      'cycles',
      'properties',
      'parcels',
      if (role != UserRole.contador) 'activities',
      'expenses',
      if (role == UserRole.capturista || role == UserRole.admin) ...[
        'harvests',
        'losses',
      ],
      if (role != UserRole.capturista) ...['sales', 'clients', 'suppliers'],
      if (role == UserRole.admin) ...['users', 'audit'],
      'expenseCategories',
      if (includeStaticCatalogs) ...[
        'crops',
        'activityTypes',
        'soilTypes',
        'units',
        'lossReasons',
      ],
    };
    await _fetchWorkspaceKeys(keys, loadVarieties: includeStaticCatalogs);
  }

  Future<void> _refreshForMutation(String path) async {
    if (!isAuthenticated) return;
    final cleanPath = path.split('?').first.replaceAll(RegExp(r'^/+'), '');
    final resource = cleanPath.split('/').first;
    final isAdmin = role == UserRole.admin;
    final isCapturista = role == UserRole.capturista;
    final canManagePartners = !isCapturista;
    final canViewSales = !isCapturista;
    final canViewActivities = role != UserRole.contador;

    final keys = switch (resource) {
      'clientes' => <String>{
        if (canManagePartners) 'clients',
        if (isAdmin) 'audit',
      },
      'proveedores' => <String>{
        if (canManagePartners) 'suppliers',
        if (isAdmin) 'audit',
      },
      'usuarios' => <String>{if (isAdmin) 'users', if (isAdmin) 'audit'},
      'empresas' => <String>{if (isAdmin) '__company__', if (isAdmin) 'audit'},
      'catalogos' => <String>{
        'expenseCategories',
        'crops',
        if (isAdmin) 'audit',
      },
      'predios' => <String>{
        'properties',
        'parcels',
        if (isAdmin) 'audit',
      },
      'parcelas' => <String>{'parcels', if (isAdmin) 'audit'},
      'actividades' => <String>{
        if (canViewActivities) 'activities',
        if (!isCapturista) '__alerts__',
        if (isAdmin) 'audit',
      },
      'gastos' => <String>{
        'expenses',
        if (!isCapturista) ...['__alerts__', 'profitability'],
        if (isAdmin) 'audit',
      },
      'cosechas' => <String>{
        if (isCapturista || isAdmin) 'harvests',
        if (!isCapturista) ...['__alerts__', 'profitability'],
        if (isAdmin) 'audit',
      },
      'mermas' => <String>{
        if (isCapturista || isAdmin) 'losses',
        if (!isCapturista) ...['__alerts__', 'profitability'],
        if (isAdmin) 'audit',
      },
      'ventas' || 'cobros' => <String>{
        if (canViewSales) 'sales',
        if (!isCapturista) ...['__alerts__', 'profitability'],
        if (isAdmin) 'audit',
      },
      'ciclos' => <String>{
        'cycles',
        'parcels',
        if (!isCapturista) ...['__alerts__', 'profitability'],
        if (isAdmin) 'audit',
      },
      _ => null,
    };

    if (keys == null) {
      await loadWorkspace();
      return;
    }
    await _fetchWorkspaceKeys(keys, loadVarieties: keys.contains('crops'));
  }

  Future<void> _fetchWorkspaceKeys(
    Set<String> keys, {
    required bool loadVarieties,
  }) async {
    if (!isAuthenticated || keys.isEmpty) return;
    final epoch = _sessionEpoch;
    final seq = ++_requestSeq;
    _activeFetchCount++;
    isLoadingData = true;
    dataError = null;
    notifyListeners();
    try {
      final companyFuture =
          keys.contains('__company__')
              ? _backendRepository.read('empresas/mi-empresa')
              : null;
      final alertsFuture =
          keys.contains('__alerts__')
              ? _backendRepository.read(
                'reportes/alertas',
                queryParameters: const {'page': 1, 'limit': 100},
              )
              : null;

      final listRequestFactories =
          <String, Future<List<Map<String, dynamic>>> Function()>{
            'cycles':
                () => _backendRepository.list(
                  'ciclos',
                  queryParameters: const {'page': 1, 'limit': 100},
                ),
            'activities':
                () => _backendRepository.list(
                  'actividades',
                  queryParameters: const {'page': 1, 'limit': 100},
                ),
            'expenses':
                () => _backendRepository.list(
                  'gastos',
                  queryParameters: const {'page': 1, 'limit': 100},
                ),
            'harvests':
                () => _backendRepository.list(
                  'cosechas',
                  queryParameters: const {'page': 1, 'limit': 100},
                ),
            'losses':
                () => _backendRepository.list(
                  'mermas',
                  queryParameters: const {'page': 1, 'limit': 100},
                ),
            'sales':
                () => _backendRepository.list(
                  'ventas',
                  queryParameters: const {'page': 1, 'limit': 100},
                ),
            'properties': () => _backendRepository.list('predios'),
            'parcels': () => _backendRepository.list('parcelas'),
            'clients':
                () => _backendRepository.list(
                  'clientes',
                  queryParameters: const {'page': 1, 'limit': 100},
                ),
            'suppliers':
                () => _backendRepository.list(
                  'proveedores',
                  queryParameters: const {'page': 1, 'limit': 100},
                ),
            'expenseCategories':
                () => _backendRepository.list('catalogos/categorias-gasto'),
            'crops': () => _backendRepository.list('catalogos/cultivos'),
            'activityTypes':
                () => _backendRepository.list('catalogos/tipos-actividad'),
            'soilTypes': () => _backendRepository.list('catalogos/tipos-suelo'),
            'units': () => _backendRepository.list('catalogos/unidades-medida'),
            'lossReasons':
                () => _backendRepository.list('catalogos/motivos-merma'),
            'users': () => _backendRepository.list('usuarios'),
            'audit':
                () => _backendRepository.list(
                  'auditoria',
                  queryParameters: const {'page': 1, 'limit': 100},
                ),
            'profitability':
                () async {
                  try {
                    return await _backendRepository.list(
                      'reportes/rentabilidad',
                      queryParameters: const {'page': 1, 'limit': 100},
                    );
                  } on ApiException {
                    return const <Map<String, dynamic>>[];
                  }
                },
          };

      List<Map<String, dynamic>>? fetchedVarieties;
      final activeListKeys = keys.where(listRequestFactories.containsKey);
      final results = await Future.wait(
        activeListKeys.map((key) async {
          final rows = await listRequestFactories[key]!();
          if (key == 'crops' && loadVarieties) {
            final varietyGroups = await Future.wait(
              rows.map(
                (crop) => _backendRepository.list(
                  'catalogos/cultivos/${_id(crop['id'])}/variedades',
                ),
              ),
            );
            fetchedVarieties =
                varietyGroups.expand((group) => group).toList();
          }
          return MapEntry(key, rows);
        }),
      );

      final companyResult =
          companyFuture != null ? await companyFuture : null;
      final alertsResult = alertsFuture != null ? await alertsFuture : null;

      if (_sessionEpoch != epoch || !isAuthenticated) return;

      final updatedKeys = <String>{};
      for (final entry in results) {
        final prevSeq = _keyVersion[entry.key] ?? 0;
        if (seq >= prevSeq) {
          _keyVersion[entry.key] = seq;
          _workspaceRaw[entry.key] = entry.value;
          updatedKeys.add(entry.key);
        }
      }

      if (fetchedVarieties != null) {
        final prevVarSeq = _keyVersion['varieties'] ?? 0;
        if (seq >= prevVarSeq) {
          _keyVersion['varieties'] = seq;
          _workspaceRaw['varieties'] = fetchedVarieties!;
          updatedKeys.add('varieties');
          _staticCatalogsLoaded = true;
        }
      }

      if (companyResult != null &&
          seq >= (_keyVersion['__company__'] ?? 0)) {
        _keyVersion['__company__'] = seq;
        companyProfile = companyResult;
      }
      if (alertsResult != null && seq >= (_keyVersion['__alerts__'] ?? 0)) {
        _keyVersion['__alerts__'] = seq;
        _loadAlerts(alertsResult);
      }

      const catalogKeys = [
        'expenseCategories',
        'crops',
        'activityTypes',
        'soilTypes',
        'units',
        'lossReasons',
        'varieties',
      ];
      if (catalogs.isEmpty || updatedKeys.any(catalogKeys.contains)) {
        catalogs
          ..clear()
          ..addEntries(
            catalogKeys.map((key) => MapEntry(key, _workspaceRaw[key]!)),
          );
      }

      if (updatedKeys.contains('properties') ||
          updatedKeys.contains('parcels')) {
        _loadProperties(
          _workspaceRaw['properties']!,
          _workspaceRaw['parcels']!,
        );
      }
      if (updatedKeys.contains('clients')) {
        _loadPartners(clients, _workspaceRaw['clients']!, 'Cliente');
      }
      if (updatedKeys.contains('suppliers')) {
        _loadPartners(suppliers, _workspaceRaw['suppliers']!, 'Proveedor');
      }
      if (updatedKeys.contains('users')) {
        _loadUsers(_workspaceRaw['users']!);
      }
      if (updatedKeys.any(
        const {
          'activities',
          'expenses',
          'harvests',
          'losses',
          'activityTypes',
          'units',
          'lossReasons',
        }.contains,
      )) {
        _loadRecords(_workspaceRaw);
      }
      if (updatedKeys.contains('sales') || updatedKeys.contains('units')) {
        _loadSales(_workspaceRaw['sales']!, _workspaceRaw['units']!);
      }
      if (updatedKeys.any(
        const {
          'cycles',
          'expenses',
          'sales',
          'harvests',
          'losses',
          'units',
          'crops',
          'varieties',
          'properties',
          'parcels',
          'profitability',
        }.contains,
      )) {
        _loadCycles(
          _workspaceRaw['cycles']!,
          _workspaceRaw['expenses']!,
          _workspaceRaw['sales']!,
          _workspaceRaw['harvests']!,
          _workspaceRaw['losses']!,
          _workspaceRaw['units']!,
          _workspaceRaw['crops']!,
          _workspaceRaw['varieties']!,
          _workspaceRaw['profitability']!,
        );
      }
      if (updatedKeys.contains('audit')) {
        _loadAudit(_workspaceRaw['audit']!);
      }
    } on ApiException catch (error) {
      if (_sessionEpoch == epoch) {
        dataError = error.message;
      }
    } finally {
      _activeFetchCount = (_activeFetchCount - 1).clamp(0, 999);
      isLoadingData = _activeFetchCount > 0;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> createResource(
    String path, {
    required Map<String, Object?> body,
  }) async {
    final result = await _backendRepository.create(path, body: body);
    await _refreshForMutation(path);
    return result;
  }

  Future<Map<String, dynamic>> updateResource(
    String path, {
    required Map<String, Object?> body,
  }) async {
    final result = await _backendRepository.update(path, body: body);
    await _refreshForMutation(path);
    return result;
  }

  Future<void> deleteResource(String path) async {
    await _backendRepository.delete(path);
    await _refreshForMutation(path);
  }

  Future<List<Map<String, dynamic>>> listResource(
    String path, {
    Map<String, Object?> queryParameters = const {},
  }) => _backendRepository.list(path, queryParameters: queryParameters);

  Future<Map<String, dynamic>> uploadAttachment(
    String path, {
    required String filename,
    required Uint8List bytes,
  }) => _backendRepository.uploadAttachment(
    path,
    filename: filename,
    bytes: bytes,
  );

  Future<DownloadedFile> downloadAttachment(String id) async {
    final link = await _backendRepository.read('adjuntos/$id/enlace-descarga');
    final token = link['token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException(
        'El servidor no devolvió un enlace válido para el archivo.',
      );
    }
    return _backendRepository.download(
      'adjuntos/descarga',
      queryParameters: {'token': token},
    );
  }

  Future<void> deleteAttachment(String id) =>
      _backendRepository.delete('adjuntos/$id');

  Future<void> cancelSale(Sale sale) async {
    await _backendRepository.patchAction('ventas/${sale.id}/cancelar');
    await _refreshForMutation('ventas/${sale.id}/cancelar');
  }

  Future<void> annulPayment(String id) async {
    await _backendRepository.patchAction('cobros/$id/anular');
    await _refreshForMutation('cobros/$id/anular');
  }

  Future<void> transitionCycle(String cycleId, String action) async {
    await _backendRepository.patchAction('ciclos/$cycleId/$action');
    await _refreshForMutation('ciclos/$cycleId/$action');
  }

  void _clearWorkspace() {
    _sessionEpoch++;
    _keyVersion.clear();
    properties.clear();
    clients.clear();
    suppliers.clear();
    users.clear();
    auditEntries.clear();
    alerts.clear();
    _dismissedAlertKeys.clear();
    cycles.clear();
    sales.clear();
    records.clear();
    catalogs.clear();
    _staticCatalogsLoaded = false;
    for (final key in _workspaceRaw.keys.toList()) {
      _workspaceRaw[key] = const [];
    }
    companyProfile = null;
    dataError = null;
  }

  void _loadProperties(
    List<Map<String, dynamic>> propertyRows,
    List<Map<String, dynamic>> parcelRows,
  ) {
    final parcelsByProperty = <String, List<Parcel>>{};
    for (final row in parcelRows) {
      final propertyId = _id(row['predioId']);
      final lat = '${row['latitud'] ?? ''}'.trim();
      final lng = '${row['longitud'] ?? ''}'.trim();
      parcelsByProperty
          .putIfAbsent(propertyId, () => [])
          .add(
            Parcel(
              id: _id(row['id']),
              name: _text(row['nombre'], fallback: 'Parcela'),
              area: _decimal(row['superficie']),
              soil: _text(
                row['tipoSueloNombre'],
                fallback: 'Sin tipo de suelo',
              ),
              coordinates:
                  lat.isNotEmpty && lng.isNotEmpty ? '$lat, $lng' : '',
              status: _text(row['estado'], fallback: 'DISPONIBLE'),
            ),
          );
    }
    properties
      ..clear()
      ..addAll(
        propertyRows.map(
          (row) => FarmProperty(
            id: _id(row['id']),
            name: _text(row['nombre'], fallback: 'Predio'),
            area: _decimal(row['superficieTotal']),
            location: _text(
              row['ubicacion'],
              fallback: [
                row['municipio'],
                row['entidadFederativa'],
              ].whereType<String>().where((part) => part.isNotEmpty).join(', '),
            ),
            parcels: parcelsByProperty[_id(row['id'])] ?? [],
          ),
        ),
      );
  }

  void _loadPartners(
    List<BusinessPartner> destination,
    List<Map<String, dynamic>> rows,
    String defaultKind,
  ) {
    destination
      ..clear()
      ..addAll(
        rows.map(
          (row) => BusinessPartner(
            id: _id(row['id']),
            companyId: _integer(row['empresaId'], fallback: 0),
            name: _text(row['nombre'], fallback: defaultKind),
            kind: _text(row['tipo'], fallback: defaultKind),
            detail: _text(row['correo']),
            rfc: _text(row['rfc']),
            phone: _text(row['telefono']),
            email: _text(row['correo']),
            address: _text(row['direccion']),
            active: row['activo'] != false,
          ),
        ),
      );
  }

  void _loadUsers(List<Map<String, dynamic>> rows) {
    users
      ..clear()
      ..addAll(
        rows.map(
          (row) => AppUser(
            id: _id(row['id']),
            name: [
              _text(row['nombre']),
              _text(row['apellido']),
            ].where((part) => part.isNotEmpty).join(' '),
            email: _text(row['correo']),
            phone: _text(row['telefono']),
            active: row['activo'] != false,
            role: _userRole(row['rol']),
          ),
        ),
      );
    final current = _sessionUser;
    if (current != null && users.every((user) => user.email != current.email)) {
      users.insert(0, current);
    }
  }

  void _loadRecords(Map<String, List<Map<String, dynamic>>> data) {
    final activityTypeNames = {
      for (final row in data['activityTypes'] ?? const [])
        _id(row['id']): _text(row['nombre']),
    };
    final lossReasonNames = {
      for (final row in data['lossReasons'] ?? const [])
        _id(row['id']): _text(row['nombre']),
    };
    final unitLabels = {
      for (final row in data['units'] ?? const [])
        _id(row['id']): _text(
          row['nombre'],
          fallback: _text(row['codigo'], fallback: 'kg'),
        ),
    };
    records
      ..clear()
      ..addAll(
        [
          for (final row in data['activities']!)
            ActivityRecord(
              id: _id(row['id']),
              title: _text(
                row['tipoActividadNombre'],
                fallback:
                    activityTypeNames[_id(row['tipoActividadId'])] ??
                    'Actividad',
              ),
              detail: _text(row['descripcion']),
              kind: 'Actividad',
              date: _date(row['fecha']),
              cycleId: _id(row['cicloId']),
              value: _decimal(row['horasTrabajadas']),
              unit: 'h',
              resourcePath: 'actividades',
              createdById: _id(row['creadoPorId']),
              sourceData: row,
              attachmentEntityPath: 'actividades',
            ),
          for (final row in data['expenses']!)
            ActivityRecord(
              id: _id(row['id']),
              title: 'Gasto registrado',
              detail: _text(row['descripcion']),
              kind: 'Gasto',
              date: _date(row['fecha']),
              cycleId: _id(row['cicloId']),
              value: _decimal(row['total']),
              unit: 'MXN',
              resourcePath: 'gastos',
              createdById: _id(row['creadoPorId']),
              sourceData: row,
              attachmentEntityPath: 'gastos',
            ),
          for (final row in data['harvests']!)
            ActivityRecord(
              id: _id(row['id']),
              title:
                  'Cosecha #${_id(row['id'])} · ${_humanizeHarvestQualityShort(_text(row['calidad']))}',
              detail: _text(row['observaciones']),
              kind: 'Cosecha',
              date: _date(row['fecha']),
              cycleId: _id(row['cicloId']),
              value: _decimal(row['cantidad']),
              unit: unitLabels[_id(row['unidadId'])] ?? 'kg',
              resourcePath: 'cosechas',
              createdById: _id(row['creadoPorId']),
              sourceData: row,
            ),
          for (final row in data['losses']!)
            ActivityRecord(
              id: _id(row['id']),
              title:
                  'Merma · ${lossReasonNames[_id(row['motivoId'])] ?? 'Registrada'}',
              detail: _text(row['observaciones']),
              kind: 'Merma',
              date: _date(row['fecha']),
              cycleId: _id(row['cicloId']),
              value: _decimal(row['cantidad']),
              unit: unitLabels[_id(row['unidadId'])] ?? 'kg',
              resourcePath: 'mermas',
              createdById: _id(row['creadoPorId']),
              sourceData: row,
            ),
        ]..sort((left, right) => right.date.compareTo(left.date)),
      );
  }

  void _loadSales(
    List<Map<String, dynamic>> rows,
    List<Map<String, dynamic>> units,
  ) {
    final unitFactors = {
      for (final unit in units) _id(unit['id']): _decimal(unit['factorABase']),
    };
    final unitLabels = {
      for (final unit in units)
        _id(unit['id']): _text(
          unit['nombre'],
          fallback: _text(unit['codigo'], fallback: 'kg'),
        ),
    };
    sales
      ..clear()
      ..addAll(
        rows.map((row) {
          final lineItems = row['renglones'];
          final parsedLines = <SaleLineItem>[];
          var kg = 0.0;
          if (lineItems is List) {
            for (final line in lineItems) {
              if (line is! Map) continue;
              final unitIdStr = _id(line['unidadId']);
              final factor = unitFactors[unitIdStr] ?? 1;
              final qty = _decimal(line['cantidad']);
              final eqKg = qty * factor;
              kg += eqKg;
              final lineUnitObj = line['unidad'];
              final lineUnitLabel =
                  lineUnitObj is Map
                      ? _text(
                        lineUnitObj['nombre'],
                        fallback: _text(
                          lineUnitObj['codigo'],
                          fallback: unitLabels[unitIdStr] ?? 'kg',
                        ),
                      )
                      : _text(
                        line['unidadNombre'],
                        fallback: unitLabels[unitIdStr] ?? 'kg',
                      );
              parsedLines.add(
                SaleLineItem(
                  quantity: qty,
                  unitId: unitIdStr,
                  unitLabel: lineUnitLabel,
                  unitPrice: _decimal(line['precioUnitario']),
                  quality: _text(line['calidad'], fallback: 'PRIMERA'),
                  equivalentKg: eqKg,
                  harvestId: line['cosechaId']?.toString(),
                ),
              );
            }
          }
          return Sale(
            id: _id(row['id']),
            client: _text(row['clienteNombre'], fallback: 'Cliente'),
            cycleId: _id(row['cicloId']),
            kg: kg,
            total: _decimal(row['total']),
            paid: _decimal(row['totalCobrado']),
            dueDate: _date(row['fechaLimitePago'] ?? row['fecha']),
            cancelled: row['estado'] == 'CANCELADA',
            date: _tryDate(row['fecha']),
            invoiceNumber: _text(row['numeroFactura']),
            discount: _decimal(row['descuento']),
            tax: _decimal(row['impuesto']),
            notes: _text(row['notas']),
            lines: parsedLines,
          );
        }),
      );
  }

  void _loadCycles(
    List<Map<String, dynamic>> cycleRows,
    List<Map<String, dynamic>> expenseRows,
    List<Map<String, dynamic>> saleRows,
    List<Map<String, dynamic>> harvestRows,
    List<Map<String, dynamic>> lossRows,
    List<Map<String, dynamic>> units,
    List<Map<String, dynamic>> crops,
    List<Map<String, dynamic>> varieties,
    List<Map<String, dynamic>> profitabilityRows,
  ) {
    final unitFactors = {
      for (final unit in units) _id(unit['id']): _decimal(unit['factorABase']),
    };
    final cropNames = {
      for (final crop in crops) _id(crop['id']): _text(crop['nombre']),
    };
    final varietyMap = {
      for (final variety in varieties) _id(variety['id']): variety,
    };
    final profitabilityByCycle = <String, Map<String, dynamic>>{};
    for (final row in profitabilityRows) {
      final cicloInfo = row['ciclo'];
      final indicadores = row['indicadores'];
      if (cicloInfo is Map && indicadores is Map) {
        final cid = cicloInfo['id']?.toString();
        if (cid != null && cid.isNotEmpty) {
          profitabilityByCycle[cid] = {
            'ciclo': Map<String, dynamic>.from(cicloInfo),
            'indicadores': Map<String, dynamic>.from(indicadores),
          };
        }
      }
    }
    final expenses = <String, double>{};
    for (final row in expenseRows) {
      final id = _id(row['cicloId']);
      expenses.update(
        id,
        (total) => total + _decimal(row['total']),
        ifAbsent: () => _decimal(row['total']),
      );
    }
    final incomes = <String, double>{};
    final soldByCycle = <String, double>{};
    for (final row in saleRows) {
      if (row['estado'] == 'CANCELADA') continue;
      final id = _id(row['cicloId']);
      incomes.update(
        id,
        (total) => total + _decimal(row['total']),
        ifAbsent: () => _decimal(row['total']),
      );
      final lineItems = row['renglones'];
      final saleKg =
          lineItems is List
              ? lineItems.fold<double>(0, (sum, line) {
                if (line is! Map) return sum;
                final factor = unitFactors[_id(line['unidadId'])] ?? 1;
                return sum + _decimal(line['cantidad']) * factor;
              })
              : 0.0;
      soldByCycle.update(
        id,
        (total) => total + saleKg,
        ifAbsent: () => saleKg,
      );
    }
    final harvests = <String, double>{};
    for (final row in harvestRows) {
      final id = _id(row['cicloId']);
      final factor = unitFactors[_id(row['unidadId'])] ?? 1;
      harvests.update(
        id,
        (total) => total + _decimal(row['cantidad']) * factor,
        ifAbsent: () => _decimal(row['cantidad']) * factor,
      );
    }
    final postHarvestLosses = <String, double>{};
    final fieldLosses = <String, double>{};
    for (final row in lossRows) {
      final id = _id(row['cicloId']);
      final factor = unitFactors[_id(row['unidadId'])] ?? 1;
      final kg = _decimal(row['cantidad']) * factor;
      final stage = _text(row['etapa']).toUpperCase();
      if (stage == 'CAMPO') {
        fieldLosses.update(id, (total) => total + kg, ifAbsent: () => kg);
      } else {
        postHarvestLosses.update(id, (total) => total + kg, ifAbsent: () => kg);
      }
    }
    final parcelNames = {
      for (final property in properties)
        for (final parcel in property.parcels) parcel.id: parcel.name,
    };
    cycles
      ..clear()
      ..addAll(
        cycleRows.map((row) {
          final id = _id(row['id']);
          final parcelId = _id(row['parcelaId']);
          final varietyId = _id(row['variedadId']);
          final variety = varietyMap[varietyId];
          final prof = profitabilityByCycle[id];
          final profCiclo = prof?['ciclo'] as Map<String, dynamic>?;
          final profInd = prof?['indicadores'] as Map<String, dynamic>?;

          final varietyName = _text(
            variety?['nombre'],
            fallback: _text(profCiclo?['variedad']),
          );
          final cropIdStr = variety?['cultivoId']?.toString() ?? '';
          final cropName = _text(
            cropNames[cropIdStr],
            fallback: _text(profCiclo?['cultivo']),
          );
          final durationDays =
              variety?['duracionCicloDias'] is int
                  ? variety!['duracionCicloDias'] as int
                  : int.tryParse('${variety?['duracionCicloDias'] ?? ''}');
          final cropLabel =
              cropName.isNotEmpty && varietyName.isNotEmpty
                  ? '$cropName · $varietyName'
                  : varietyName.isNotEmpty
                  ? varietyName
                  : cropName;

          final rawName = _text(row['nombre']);
          final resolvedParcel = _text(
            row['parcelaNombre'],
            fallback:
                parcelNames[parcelId] ??
                _text(profCiclo?['parcela'], fallback: 'Parcela $parcelId'),
          );
          final harvestedVal =
              harvests.containsKey(id)
                  ? harvests[id]!
                  : _decimal(profInd?['kgCosechados']);
          final postLossVal =
              postHarvestLosses.containsKey(id)
                  ? postHarvestLosses[id]!
                  : _decimal(profInd?['kgMermaPoscosecha']);
          final fieldLossVal =
              fieldLosses.containsKey(id)
                  ? fieldLosses[id]!
                  : _decimal(profInd?['kgMermaCampo']);
          final soldVal =
              soldByCycle.containsKey(id)
                  ? soldByCycle[id]!
                  : _decimal(profInd?['kgVendidos']);

          return FarmCycle(
            id: id,
            parcel: resolvedParcel,
            crop:
                cropLabel.isNotEmpty
                    ? cropLabel
                    : rawName.isNotEmpty
                    ? rawName
                    : 'Ciclo #$id',
            status: _cycleStatus(row['estado']),
            area: _decimal(row['superficieSembrada']),
            cost:
                expenses.containsKey(id)
                    ? expenses[id]!
                    : _decimal(profInd?['costoTotal']),
            income:
                incomes.containsKey(id)
                    ? incomes[id]!
                    : _decimal(profInd?['totalFacturado']),
            harvestedKg: harvestedVal,
            goalKg: _decimal(row['metaProduccionKg']),
            parcelId: parcelId,
            varietyId: varietyId,
            name: rawName,
            cropName: cropName,
            varietyName: varietyName,
            cycleDurationDays: durationDays,
            startDate: _tryDate(row['fechaInicio']),
            endDate: _tryDate(row['fechaFin']),
            closedAt: _tryDate(row['cerradoEn']),
            observations: _text(row['observaciones']),
            postHarvestLossKg: postLossVal,
            fieldLossKg: fieldLossVal,
            soldKg: soldVal,
          );
        }),
      );
  }

  void _loadAudit(List<Map<String, dynamic>> rows) {
    final userNamesById = {
      for (final u in users)
        if (u.id != null) u.id!: u.name,
    };
    auditEntries
      ..clear()
      ..addAll(
        rows.map((row) {
          final uid = row['usuarioId']?.toString() ?? '';
          final userObj = row['usuario'];
          final userName =
              userObj is Map
                  ? [
                    _text(userObj['nombre']),
                    _text(userObj['apellido']),
                  ].where((p) => p.isNotEmpty).join(' ')
                  : (userNamesById[uid] ?? '');
          final entityDetail =
              '${_humanizeEntityName(_text(row['entidad']))} #${_text(row['entidadId'])}';
          return AuditEntry(
            title: _humanizeAuditAction(_text(row['accion'])),
            detail:
                userName.isNotEmpty
                    ? '$entityDetail · Por $userName'
                    : entityDetail,
            ip: _text(row['direccionIp']),
            date: _date(row['createdAt']),
            before: _formatAuditSnapshot(row['valoresAnteriores']),
            after: _formatAuditSnapshot(row['valoresNuevos']),
          );
        }),
      );
  }

  void _loadAlerts(Map<String, dynamic>? response) {
    final rows = response?['data'];
    final loadedAlerts =
        rows is List
            ? rows.whereType<Map>().map(
              (row) => ProfitabilityAlert(
                severity: switch (row['severidad']) {
                  'ALTA' => 'Alta',
                  'MEDIA' => 'Media',
                  'BAJA' => 'Baja',
                  'INFORMATIVA' => 'Informativa',
                  _ => 'Informativa',
                },
                title: _humanizeCode(_text(row['codigo'], fallback: 'Alerta')),
                detail: _text(
                  row['mensaje'],
                  fallback: 'Revisa el registro relacionado.',
                ),
                observed: _text(row['observado']),
                threshold: _text(row['umbral']),
                referenceType: _humanizeEntityName(_text(row['referenciaTipo'])),
                referenceId:
                    row['referenciaId'] == null
                        ? null
                        : _text(row['referenciaId']),
              ),
            )
            : const <ProfitabilityAlert>[];
    alerts
      ..clear()
      ..addAll(
        loadedAlerts.where((alert) => !_dismissedAlertKeys.contains(alert.key)),
      );
  }

  void addRecord(
    String title,
    String detail,
    String kind, {
    String? cycleId,
    double? value,
    String? unit,
  }) {
    records.insert(
      0,
      ActivityRecord(
        title: title,
        detail: detail,
        kind: kind,
        date: DateTime.now(),
        cycleId: cycleId,
        value: value,
        unit: unit,
      ),
    );
    notifyListeners();
  }

  void editRecord(
    ActivityRecord record,
    String title,
    String detail, {
    String? kind,
    double? value,
  }) {
    final updatedKind = kind ?? record.kind;
    if (record.cycleId != null) {
      final cycle = this.cycle(record.cycleId!);
      if (record.value != null) {
        if (record.kind == 'Gasto') cycle.cost -= record.value!;
        if (record.kind == 'Cosecha') {
          cycle.harvestedKg -= record.value!;
        }
      }
      if (value != null) {
        if (updatedKind == 'Gasto') cycle.cost += value;
        if (updatedKind == 'Cosecha') cycle.harvestedKg += value;
      }
    }
    record.title = title;
    record.detail = detail;
    record.kind = updatedKind;
    record.value =
        updatedKind == 'Gasto' || updatedKind == 'Cosecha' ? value : null;
    record.unit = switch (updatedKind) {
      'Gasto' => 'MXN',
      'Cosecha' => 'kg',
      _ => null,
    };
    notifyListeners();
  }

  int deleteRecord(ActivityRecord record) {
    final index = records.indexOf(record);
    if (index < 0) return -1;
    _applyRecordMetric(record, -1);
    records.removeAt(index);
    notifyListeners();
    return index;
  }

  void restoreRecord(ActivityRecord record, int index) {
    _applyRecordMetric(record, 1);
    records.insert(index.clamp(0, records.length).toInt(), record);
    notifyListeners();
  }

  void _applyRecordMetric(ActivityRecord record, double direction) {
    if (record.cycleId == null || record.value == null) return;
    final linkedCycle = cycle(record.cycleId!);
    if (record.kind == 'Gasto') linkedCycle.cost += record.value! * direction;
    if (record.kind == 'Cosecha') {
      linkedCycle.harvestedKg += record.value! * direction;
    }
  }

  void addExpense(
    FarmCycle cycle,
    double total, {
    String? category,
    String? supplier,
    String? activity,
    String? unit,
  }) {
    cycle.cost += total;
    addRecord(
      'Gasto registrado',
      [
        cycle.parcel,
        if (category != null) category,
        '\$${total.toStringAsFixed(2)}',
        if (supplier != null) supplier,
        if (activity != null && activity != 'Sin actividad') activity,
        if (unit != null) unit,
      ].join(' · '),
      'Gasto',
      cycleId: cycle.id,
      value: total,
      unit: 'MXN',
    );
  }

  void addHarvest(FarmCycle cycle, double kg, {String? quality}) {
    cycle.harvestedKg += kg;
    addRecord(
      'Cosecha registrada',
      '${cycle.parcel} · ${kg.toStringAsFixed(2)} kg'
          '${quality == null ? '' : ' · $quality'}',
      'Cosecha',
      cycleId: cycle.id,
      value: kg,
      unit: 'kg',
    );
  }

  void addCycle(FarmCycle cycle) {
    cycles.add(cycle);
    addRecord('Ciclo creado', '${cycle.crop} · ${cycle.parcel}', 'Ciclo');
  }

  void addSale(
    FarmCycle cycle,
    double kg,
    double total, {
    String client = 'Cliente nuevo',
    String? detail,
  }) {
    sales.insert(
      0,
      Sale(
        id: 'V-${1043 + sales.length}',
        client: client,
        cycleId: cycle.id,
        kg: kg,
        total: total,
        paid: 0,
        dueDate: DateTime.now().add(const Duration(days: 15)),
      ),
    );
    cycle.income += total;
    addRecord(
      'Venta registrada',
      '${cycle.parcel} · ${kg.toStringAsFixed(0)} kg'
          '${detail == null ? '' : ' · $detail'}',
      'Venta',
    );
  }

  void addPayment(Sale sale, double amount, {String method = 'Efectivo'}) {
    sale.paid = (sale.paid + amount).clamp(0, sale.total);
    addRecord(
      'Cobro registrado',
      '${sale.id} · \$${amount.toStringAsFixed(2)} · $method',
      'Cobro',
    );
  }

  void addProperty(FarmProperty property) {
    properties.add(property);
    notifyListeners();
  }

  bool canAddParcel(FarmProperty property, double area) {
    return area > 0 && area <= property.availableArea;
  }

  void addParcel(FarmProperty property, Parcel parcel) {
    if (!canAddParcel(property, parcel.area)) return;
    property.parcels.add(parcel);
    notifyListeners();
  }

  void addUser(AppUser user) {
    if (users.length >= 5) return;
    users.add(user);
    notifyListeners();
  }

  void addClient(BusinessPartner client) {
    clients.add(client);
    notifyListeners();
  }

  void addSupplier(BusinessPartner supplier) {
    suppliers.add(supplier);
    notifyListeners();
  }

  void updateCurrentUser({
    required String name,
    required String email,
    required String phone,
  }) {
    final user = currentUser;
    user.name = name;
    user.email = email;
    user.phone = phone;
    notifyListeners();
  }

  Future<void> toggleUser(AppUser user) async {
    if (user == currentUser) return;
    if (isAuthenticated) {
      final userId = int.tryParse(user.id ?? '');
      if (userId == null) {
        throw const ApiException('No se pudo identificar al usuario.');
      }
      await updateResource('usuarios/$userId', body: {'activo': !user.active});
      return;
    }
    user.active = !user.active;
    notifyListeners();
  }

  void togglePartner(BusinessPartner partner) {
    partner.active = !partner.active;
    notifyListeners();
  }

  void setNotificationsEnabled(bool value) {
    notificationsEnabled = value;
    notifyListeners();
  }

  int deleteAlert(ProfitabilityAlert alert) {
    final index = alerts.indexOf(alert);
    if (index < 0) return -1;
    alerts.removeAt(index);
    _dismissedAlertKeys.add(alert.key);
    notifyListeners();
    return index;
  }

  void restoreAlert(ProfitabilityAlert alert, int index) {
    _dismissedAlertKeys.remove(alert.key);
    alerts.insert(index.clamp(0, alerts.length).toInt(), alert);
    notifyListeners();
  }

  bool canAccess(String module) {
    if (role == UserRole.admin) return true;
    if (role == UserRole.capturista) {
      return const {
        'predios',
        'categorias',
        'cultivos',
        'perfil',
        'ayuda',
      }.contains(module);
    }
    return !const {'usuarios', 'empresa', 'auditoria'}.contains(module);
  }
}

DateTime? _tryDate(Object? value) {
  final raw = value?.toString().trim() ?? '';
  if (raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toLocal();
}

String _id(Object? value) {
  if (value == null) {
    throw const ApiException('La API devolvió un identificador vacío.');
  }
  return value.toString();
}

String _text(Object? value, {String fallback = ''}) =>
    value is String ? value : fallback;

double _decimal(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

int _integer(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

DateTime _date(Object? value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  if (date == null) {
    throw const ApiException('La API devolvió una fecha con formato inválido.');
  }
  return date.toLocal();
}

UserRole _userRole(Object? value) => switch (value) {
  'ADMIN' => UserRole.admin,
  'CAPTURISTA' => UserRole.capturista,
  'CONTADOR' => UserRole.contador,
  _ => throw const ApiException('La API devolvió un rol desconocido.'),
};

CycleStatus _cycleStatus(Object? value) => switch (value) {
  'ACTIVO' => CycleStatus.activo,
  'SUSPENDIDO' => CycleStatus.suspendido,
  'PLANIFICADO' => CycleStatus.planificado,
  'FINALIZADO' => CycleStatus.finalizado,
  'CANCELADO' => CycleStatus.cancelado,
  _ =>
    throw const ApiException('La API devolvió un estado de ciclo desconocido.'),
};

String _humanizeAuditAction(String raw) => switch (raw.toUpperCase()) {
  'CREAR' => 'Registro creado',
  'ACTUALIZAR' => 'Registro actualizado',
  'ELIMINAR' => 'Registro dado de baja',
  'CERRAR_CICLO' => 'Ciclo cerrado',
  'FINALIZAR_CICLO' => 'Ciclo finalizado',
  'REABRIR_CICLO' => 'Ciclo reabierto',
  'SUSPENDER_CICLO' => 'Ciclo suspendido',
  'REANUDAR_CICLO' => 'Ciclo reanudado',
  'CANCELAR_VENTA' => 'Venta cancelada',
  'ANULAR_COBRO' => 'Cobro anulado',
  '' => 'Actividad auditada',
  _ => _humanizeCode(raw),
};

String _humanizeEntityName(String raw) => switch (raw.toLowerCase()) {
  'ciclo' || 'ciclo_produccion' => 'Ciclo',
  'venta' => 'Venta',
  'cobro' || 'cobro_venta' => 'Cobro',
  'gasto' => 'Gasto',
  'actividad' => 'Actividad',
  'cosecha' => 'Cosecha',
  'merma' => 'Merma',
  'parcela' => 'Parcela',
  'predio' => 'Predio',
  'cliente' => 'Cliente',
  'proveedor' => 'Proveedor',
  'usuario' => 'Usuario',
  'empresa' => 'Empresa',
  '' => '',
  _ => _humanizeCode(raw),
};

String _humanizeHarvestQualityShort(String raw) => switch (raw.toUpperCase()) {
  'EXTRA' => 'Extra',
  'PRIMERA' => 'Primera',
  'SEGUNDA' => 'Segunda',
  'TERCERA' => 'Tercera',
  'INDUSTRIAL' => 'Industrial',
  '' => 'Registrada',
  _ => raw,
};

String _humanizeCode(String raw) {
  final cleaned = raw.trim().replaceAll('_', ' ');
  if (cleaned.isEmpty) return 'Alerta';
  final lower = cleaned.toLowerCase();
  return '${lower[0].toUpperCase()}${lower.substring(1)}';
}

String? _formatAuditSnapshot(Object? raw) {
  if (raw == null) return null;
  if (raw is Map) {
    if (raw.isEmpty) return null;
    final lines = <String>[];
    for (final entry in raw.entries) {
      final key = '${entry.key}'.trim();
      final val = entry.value;
      if (val == null || '$val'.trim().isEmpty) continue;
      final label = switch (key) {
        'id' => 'ID',
        'nombre' => 'Nombre',
        'estado' => 'Estado',
        'superficie' || 'superficieSembrada' => 'Superficie (ha)',
        'superficieTotal' => 'Superficie total (ha)',
        'metaProduccionKg' => 'Meta (kg)',
        'fecha' => 'Fecha',
        'fechaInicio' => 'Inicio',
        'fechaFin' => 'Fin',
        'fechaLimitePago' => 'Vencimiento',
        'total' => 'Total (\$)',
        'monto' => 'Monto (\$)',
        'cantidad' => 'Cantidad',
        'costoUnitario' => 'Costo unitario (\$)',
        'precioUnitario' => 'Precio unitario (\$)',
        'impuesto' => 'Impuesto (\$)',
        'descuento' => 'Descuento (\$)',
        'calidad' => 'Calidad',
        'etapa' => 'Etapa',
        'numeroFactura' => 'Factura',
        'numeroComprobante' => 'Comprobante',
        'metodo' => 'Método',
        'referencia' => 'Referencia',
        'activo' => 'Activo',
        'accion' => 'Acción',
        'cerradoEn' => 'Cerrado en',
        _ => _humanizeCode(key),
      };
      final formattedValue =
          val is bool
              ? (val ? 'Sí' : 'No')
              : val is List
              ? '${val.length} elementos'
              : '$val';
      lines.add('$label: $formattedValue');
    }
    return lines.isEmpty ? null : lines.join('\n');
  }
  final text = raw.toString().trim();
  return text.isEmpty ? null : text;
}
