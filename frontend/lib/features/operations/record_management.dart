import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../core/validation.dart';
import '../../core/widgets.dart';
import '../../data/api_client.dart';
import '../../data/models.dart';
import '../../data/store.dart';

class ExpenseCategoryNode {
  const ExpenseCategoryNode({
    required this.id,
    required this.name,
    required this.children,
  });

  final int id;
  final String name;
  final List<ExpenseCategoryNode> children;
}

List<ExpenseCategoryNode> buildExpenseCategoryTree(AppStore store) {
  final nodes = <ExpenseCategoryNode>[];
  final seenParentIds = <int>{};
  for (final cat in store.catalogs['expenseCategories'] ?? const []) {
    final id = int.tryParse('${cat['id'] ?? ''}');
    if (id == null || !seenParentIds.add(id)) continue;
    final children = <ExpenseCategoryNode>[];
    final seenChildIds = <int>{};
    final rawChildren = cat['subcategorias'];
    if (rawChildren is List) {
      for (final sub in rawChildren.whereType<Map>()) {
        final subId = int.tryParse('${sub['id'] ?? ''}');
        if (subId != null && seenChildIds.add(subId)) {
          children.add(
            ExpenseCategoryNode(
              id: subId,
              name: '${sub['nombre'] ?? 'Subcategoría #$subId'}',
              children: const [],
            ),
          );
        }
      }
    }
    nodes.add(
      ExpenseCategoryNode(
        id: id,
        name: '${cat['nombre'] ?? 'Categoría #$id'}',
        children: children,
      ),
    );
  }
  return nodes;
}

({int? parentId, int? subcategoryId}) splitExpenseCategoryId(
  List<ExpenseCategoryNode> tree,
  int? rawCategoryId,
) {
  if (rawCategoryId == null) return (parentId: null, subcategoryId: null);
  for (final parent in tree) {
    if (parent.id == rawCategoryId) {
      return (parentId: parent.id, subcategoryId: null);
    }
    for (final child in parent.children) {
      if (child.id == rawCategoryId) {
        return (parentId: parent.id, subcategoryId: child.id);
      }
    }
  }
  return (parentId: null, subcategoryId: null);
}

String resolveExpenseCategoryName(AppStore store, Object? rawCategoryId) {
  final id = rawCategoryId?.toString();
  if (id == null || id.isEmpty) return 'Sin categoría';
  for (final category in store.catalogs['expenseCategories'] ?? const []) {
    if (category['id']?.toString() == id) {
      return '${category['nombre'] ?? 'Categoría'}';
    }
    final children = category['subcategorias'];
    if (children is List) {
      for (final child in children.whereType<Map>()) {
        if (child['id']?.toString() == id) {
          return '${category['nombre']} · ${child['nombre']}';
        }
      }
    }
  }
  return 'Categoría #$id';
}

String resolveUnitLabel(AppStore store, Object? rawUnitId) {
  final id = rawUnitId?.toString();
  if (id == null || id.isEmpty) return 'unidades';
  for (final unit in store.catalogs['units'] ?? const []) {
    if (unit['id']?.toString() == id) {
      return '${unit['nombre'] ?? unit['codigo'] ?? 'unidades'}';
    }
  }
  return 'unidades';
}

double resolveUnitFactor(AppStore store, Object? rawUnitId) {
  final id = rawUnitId?.toString();
  if (id == null || id.isEmpty) return 1;
  for (final unit in store.catalogs['units'] ?? const []) {
    if (unit['id']?.toString() == id) {
      return parseDecimal('${unit['factorABase'] ?? ''}') ?? 1;
    }
  }
  return 1;
}

String formatHarvestRecordLabel(ActivityRecord record) {
  final qtyText =
      record.value == null
          ? ''
          : ' · ${quantity.format(record.value)} ${record.unit ?? 'kg'}';
  final dateText = DateFormat('dd/MM', 'es_MX').format(record.date);
  return '${record.title}$qtyText ($dateText)';
}

String resolveCycleLabel(AppStore store, String? cycleId) {
  if (cycleId == null || cycleId.isEmpty) return 'Sin ciclo asignado';
  for (final cycle in store.cycles) {
    if (cycle.id == cycleId) {
      return '${cycle.crop} · ${cycle.parcel}';
    }
  }
  return 'Ciclo #$cycleId';
}

String humanizeHarvestQuality(String? raw) => switch (raw?.toUpperCase()) {
  'EXTRA' => 'Extra (calidad exportación)',
  'PRIMERA' => 'Primera calidad',
  'SEGUNDA' => 'Segunda calidad',
  'TERCERA' => 'Tercera calidad',
  'INDUSTRIAL' => 'Uso industrial',
  _ => (raw == null || raw.isEmpty) ? 'Sin especificar' : raw,
};

String humanizeLossStage(String? raw) => switch (raw?.toUpperCase()) {
  'CAMPO' => 'En campo (no resta inventario cosechado)',
  'POSCOSECHA' => 'Poscosecha (resta inventario cosechado)',
  'TRANSPORTE' => 'En transporte (resta inventario cosechado)',
  'ALMACEN' => 'En almacén (resta inventario cosechado)',
  _ => (raw == null || raw.isEmpty) ? 'Sin especificar' : raw,
};

String resolveLossReasonName(
  AppStore store,
  Object? rawReasonId, [
  Object? rawReasonName,
]) {
  final direct = rawReasonName?.toString().trim() ?? '';
  if (direct.isNotEmpty) return direct;
  final id = rawReasonId?.toString();
  if (id == null || id.isEmpty) return 'Motivo no especificado';
  for (final item in store.catalogs['lossReasons'] ?? const []) {
    if (item['id']?.toString() == id) {
      return '${item['nombre'] ?? 'Motivo #$id'}';
    }
  }
  return 'Motivo #$id';
}

String resolveResponsibleName(
  AppStore store,
  Object? rawUserId, [
  Object? rawUserName,
]) {
  final direct = rawUserName?.toString().trim() ?? '';
  if (direct.isNotEmpty) return direct;
  final id = rawUserId?.toString();
  if (id == null || id.isEmpty) return 'Sin responsable asignado';
  for (final user in store.users) {
    if (user.id == id) return user.name;
  }
  if (store.currentUser.id == id && store.currentUser.name.trim().isNotEmpty) {
    return store.currentUser.name;
  }
  return 'Colaborador #$id';
}

Future<void> showRecordDetailSheet(
  BuildContext context,
  AppStore store,
  ActivityRecord record, {
  VoidCallback? onEdit,
  VoidCallback? onDelete,
}) async {
  final source = record.sourceData;
  final isExpense = record.kind == 'Gasto';
  final hideMoney = isExpense && store.role == UserRole.capturista;
  final canEdit = store.canEditRecord(record);
  final canDelete = store.canDeleteRecord(record) && onDelete != null;
  final hasAttachments = record.attachmentEntityPath != null && record.id != null;

  final details = <(String, String)>[
    ('Tipo de registro', record.kind),
    ('Ciclo y parcela', resolveCycleLabel(store, record.cycleId)),
    ('Fecha', DateFormat('dd/MM/yyyy', 'es_MX').format(record.date)),
  ];

  if (isExpense) {
    details.add((
      'Categoría',
      resolveExpenseCategoryName(store, source['categoriaId']),
    ));
    final supplierId = source['proveedorId']?.toString();
    if (supplierId != null && supplierId.isNotEmpty) {
      final supplier = store.suppliers.where((s) => s.id == supplierId);
      details.add((
        'Proveedor',
        supplier.isNotEmpty ? supplier.first.name : 'Proveedor #$supplierId',
      ));
    }
    final receipt = source['numeroComprobante']?.toString().trim() ?? '';
    if (receipt.isNotEmpty) {
      details.add(('Comprobante / factura', receipt));
    }
    final linkedActivityId = source['actividadId']?.toString();
    if (linkedActivityId != null && linkedActivityId.isNotEmpty) {
      final linked = store.records.where(
        (r) => r.kind == 'Actividad' && r.id == linkedActivityId,
      );
      details.add((
        'Actividad vinculada',
        linked.isNotEmpty
            ? '${linked.first.title} (${DateFormat('dd/MM/yyyy', 'es_MX').format(linked.first.date)})'
            : 'Actividad #$linkedActivityId',
      ));
    }
    if (!hideMoney) {
      final qty = parseDecimal('${source['cantidad'] ?? ''}');
      final unitCost = parseDecimal('${source['costoUnitario'] ?? ''}');
      final tax = parseDecimal('${source['impuesto'] ?? ''}') ?? 0;
      final unitLabel = resolveUnitLabel(store, source['unidadId']);
      if (qty != null && unitCost != null) {
        details.add(('Cantidad', '${quantity.format(qty)} $unitLabel'));
        details.add(('Costo unitario', moneyExact.format(unitCost)));
        details.add(('Impuesto', moneyExact.format(tax)));
      }
      details.add(('Total del gasto', moneyExact.format(record.value ?? 0)));
    } else {
      details.add(('Importe', 'Restringido para tu rol'));
    }
  } else if (record.kind == 'Actividad') {
    details.add(('Tipo de actividad', record.title));
    details.add((
      'Responsable',
      resolveResponsibleName(
        store,
        source['responsableId'],
        source['responsableNombre'],
      ),
    ));
    if (record.value != null && record.value! > 0) {
      details.add(('Horas trabajadas', '${quantity.format(record.value)} h'));
    } else {
      details.add(('Horas trabajadas', 'No especificadas'));
    }
  } else if (record.kind == 'Cosecha') {
    final unitLabel = resolveUnitLabel(store, source['unidadId']);
    if (record.value != null) {
      details.add((
        'Cantidad cosechada',
        '${quantity.format(record.value)} $unitLabel',
      ));
    }
    final rawEqKg = parseDecimal('${source['cantidadKgEquivalente'] ?? ''}');
    final factor = resolveUnitFactor(store, source['unidadId']);
    final eqKg =
        rawEqKg ??
        (record.value != null && factor != 1 ? record.value! * factor : null);
    if (eqKg != null && eqKg > 0 && unitLabel.toLowerCase() != 'kilogramo') {
      details.add(('Equivalente en kg', '${quantity.format(eqKg)} kg'));
    }
    final quality = source['calidad']?.toString() ?? '';
    if (quality.isNotEmpty) {
      details.add(('Calidad', humanizeHarvestQuality(quality)));
    }
  } else if (record.kind == 'Merma') {
    details.add((
      'Causa / motivo',
      resolveLossReasonName(
        store,
        source['motivoId'],
        source['motivoNombre'],
      ),
    ));
    final unitLabel = resolveUnitLabel(store, source['unidadId']);
    if (record.value != null) {
      details.add((
        'Cantidad mermada',
        '${quantity.format(record.value)} $unitLabel',
      ));
    }
    final rawEqKg = parseDecimal('${source['cantidadKgEquivalente'] ?? ''}');
    final factor = resolveUnitFactor(store, source['unidadId']);
    final eqKg =
        rawEqKg ??
        (record.value != null && factor != 1 ? record.value! * factor : null);
    if (eqKg != null && eqKg > 0 && unitLabel.toLowerCase() != 'kilogramo') {
      details.add(('Equivalente en kg', '${quantity.format(eqKg)} kg'));
    }
    final stage = source['etapa']?.toString() ?? '';
    if (stage.isNotEmpty) {
      details.add(('Etapa', humanizeLossStage(stage)));
    }
    final linkedHarvestId = source['cosechaId']?.toString();
    if (linkedHarvestId != null && linkedHarvestId.isNotEmpty) {
      final linked = store.records.where(
        (r) => r.kind == 'Cosecha' && r.id == linkedHarvestId,
      );
      details.add((
        'Cosecha vinculada',
        linked.isNotEmpty
            ? formatHarvestRecordLabel(linked.first)
            : 'Cosecha #$linkedHarvestId',
      ));
    }
  }

  details.add((
    isExpense || record.kind == 'Actividad'
        ? 'Descripción / concepto'
        : 'Observaciones',
    record.detail.trim().isEmpty ? 'Sin descripción registrada' : record.detail,
  ));

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) {
      final bottomInset = math.max(
        MediaQuery.viewInsetsOf(sheetContext).bottom,
        MediaQuery.viewPaddingOf(sheetContext).bottom,
      );
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 8, 24, bottomInset + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isExpense ? 'Detalle del gasto' : 'Detalle del registro',
                style: Theme.of(sheetContext).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                isExpense
                    ? resolveExpenseCategoryName(store, source['categoriaId'])
                    : record.title,
                style: Theme.of(
                  sheetContext,
                ).textTheme.titleMedium?.copyWith(color: AppColors.green),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < details.length; i++) ...[
                        Text(
                          details[i].$1.toUpperCase(),
                          style: Theme.of(sheetContext).textTheme.labelSmall,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          details[i].$2,
                          style: Theme.of(sheetContext).textTheme.bodyLarge
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        if (i < details.length - 1) const Divider(height: 18),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (hasAttachments) ...[
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    showRecordAttachmentsSheet(context, store, record);
                  },
                  icon: const Icon(Icons.attach_file_rounded),
                  label: const Text('Ver o agregar archivos adjuntos'),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  if (canDelete) ...[
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.red,
                          side: const BorderSide(color: AppColors.red),
                        ),
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          onDelete();
                        },
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Eliminar'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  if (canEdit)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          if (onEdit != null) {
                            onEdit();
                          } else {
                            showRecordEditSheet(context, store, record);
                          }
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Editar'),
                      ),
                    )
                  else
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(sheetContext),
                        child: const Text('Cerrar'),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showRecordEditSheet(
  BuildContext context,
  AppStore store,
  ActivityRecord record,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _RecordEditSheet(store: store, record: record),
  );
}

class _RecordEditSheet extends StatefulWidget {
  const _RecordEditSheet({required this.store, required this.record});

  final AppStore store;
  final ActivityRecord record;

  @override
  State<_RecordEditSheet> createState() => _RecordEditSheetState();
}

class _RecordEditSheetState extends State<_RecordEditSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _descriptionController;
  late final TextEditingController _amountController;
  late final TextEditingController _quantityController;
  late final TextEditingController _unitCostController;
  late final TextEditingController _taxController;
  late final TextEditingController _receiptController;
  late DateTime _date;
  int? _activityTypeId;
  int? _responsibleId;
  int? _categoryId;
  int? _supplierId;
  int? _linkedActivityId;
  int? _unitId;
  String? _quality;
  int? _lossReasonId;
  String? _lossStage;
  int? _linkedHarvestId;
  bool _isSaving = false;

  Map<String, dynamic> get _source => widget.record.sourceData;
  bool get _isExpense => widget.record.kind == 'Gasto';
  bool get _isDirectExpense => _isExpense && _source['unidadId'] == null;
  bool get _isActivity => widget.record.kind == 'Actividad';
  bool get _hasAmount =>
      _isActivity ||
      _isExpense ||
      widget.record.kind == 'Cosecha' ||
      widget.record.kind == 'Merma';

  @override
  void initState() {
    super.initState();
    _descriptionController = TextEditingController(text: widget.record.detail);
    _amountController = TextEditingController(
      text: _valueText(
        _isActivity
            ? _source['horasTrabajadas']
            : _isExpense
            ? _source['total']
            : _source['cantidad'],
      ),
    );
    _quantityController = TextEditingController(
      text: _valueText(_source['cantidad']),
    );
    _unitCostController = TextEditingController(
      text: _valueText(_source['costoUnitario']),
    );
    _taxController = TextEditingController(
      text: _nonZeroValueText(_source['impuesto']),
    );
    _receiptController = TextEditingController(
      text: _valueText(_source['numeroComprobante']),
    );
    _date = widget.record.date;
    _activityTypeId = int.tryParse('${_source['tipoActividadId'] ?? ''}');
    _responsibleId = int.tryParse('${_source['responsableId'] ?? ''}');
    _categoryId = int.tryParse('${_source['categoriaId'] ?? ''}');
    _supplierId = int.tryParse('${_source['proveedorId'] ?? ''}');
    _linkedActivityId = int.tryParse('${_source['actividadId'] ?? ''}');
    _unitId = int.tryParse('${_source['unidadId'] ?? ''}');
    final rawQuality = _source['calidad']?.toString().trim() ?? '';
    _quality = rawQuality.isEmpty ? null : rawQuality;
    _lossReasonId = int.tryParse('${_source['motivoId'] ?? ''}');
    final rawStage = _source['etapa']?.toString().trim() ?? '';
    _lossStage = rawStage.isEmpty ? null : rawStage;
    _linkedHarvestId = int.tryParse('${_source['cosechaId'] ?? ''}');
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _amountController.dispose();
    _quantityController.dispose();
    _unitCostController.dispose();
    _taxController.dispose();
    _receiptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.record.kind) {
      'Actividad' => 'Editar actividad',
      'Gasto' => 'Editar gasto',
      'Cosecha' => 'Editar cosecha',
      'Merma' => 'Editar merma',
      _ => 'Editar registro',
    };
    final subtitle =
        _isExpense
            ? '${resolveExpenseCategoryName(widget.store, _source['categoriaId'])} · ${resolveCycleLabel(widget.store, widget.record.cycleId)}'
            : '${widget.record.title} · ${resolveCycleLabel(widget.store, widget.record.cycleId)}';
    final bottomInset = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return SafeArea(
      top: false,
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(24, 8, 24, bottomInset + 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(color: AppColors.green),
              ),
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: _isSaving ? null : _selectDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  'Fecha: ${DateFormat('dd/MM/yyyy', 'es_MX').format(_date)}',
                ),
              ),
              ..._classificationFields(),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                maxLength: 500,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText:
                      _isActivity
                          ? 'Descripción de la actividad'
                          : _isExpense
                          ? 'Concepto o descripción del gasto'
                          : 'Observaciones',
                  hintText:
                      _isActivity
                          ? 'Ej. Aplicación foliar en bloque norte'
                          : _isExpense
                          ? 'Ej. Pago de jornales o compra de insumos'
                          : 'Agrega observaciones adicionales',
                ),
              ),
              if (_hasAmount) ...[
                const SizedBox(height: 8),
                ..._amountFields(),
              ],
              if (_isExpense) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _receiptController,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Número de comprobante o factura (opcional)',
                    hintText: 'Ej. FAC-001',
                  ),
                ),
              ],
              if (widget.record.attachmentEntityPath != null &&
                  widget.record.id != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed:
                      _isSaving
                          ? null
                          : () => showRecordAttachmentsSheet(
                            context,
                            widget.store,
                            widget.record,
                          ),
                  icon: const Icon(Icons.attach_file_rounded),
                  label: const Text('Ver o agregar archivos adjuntos'),
                ),
              ],
              const SizedBox(height: 16),
              const InfoBanner(
                title: 'Confirma tus cambios',
                text:
                    'Revisa que la fecha, la descripción y las cantidades sean correctas, y presiona «Guardar cambios».',
                tone: AppColors.green,
                icon: Icons.check_circle_outline_rounded,
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _isSaving ? null : () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _isSaving ? null : _save,
                      icon:
                          _isSaving
                              ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                              : const Icon(Icons.save_outlined),
                      label: Text(_isSaving ? 'Guardando…' : 'Guardar cambios'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _classificationFields() {
    if (_isActivity) {
      final types = <DropdownMenuItem<int>>[];
      final seenTypeIds = <int>{};
      for (final item in widget.store.catalogs['activityTypes'] ?? const []) {
        final id = int.tryParse('${item['id'] ?? ''}');
        if (id != null && seenTypeIds.add(id)) {
          types.add(
            DropdownMenuItem<int>(
              value: id,
              child: Text('${item['nombre'] ?? 'Tipo #$id'}'),
            ),
          );
        }
      }
      final users = <DropdownMenuItem<int?>>[
        const DropdownMenuItem<int?>(
          value: null,
          child: Text('Sin responsable asignado'),
        ),
      ];
      final seenUserIds = <int>{};
      for (final user in widget.store.users) {
        final id = int.tryParse(user.id ?? '');
        if (id != null && seenUserIds.add(id)) {
          users.add(
            DropdownMenuItem<int?>(
              value: id,
              child: Text(user.name),
            ),
          );
        }
      }
      return [
        if (types.isNotEmpty) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: seenTypeIds.contains(_activityTypeId)
                ? _activityTypeId
                : null,
            decoration: const InputDecoration(
              labelText: 'Tipo de actividad',
            ),
            items: types,
            onChanged: _isSaving
                ? null
                : (value) => setState(() => _activityTypeId = value),
          ),
        ],
        if (users.length > 1) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: seenUserIds.contains(_responsibleId)
                ? _responsibleId
                : null,
            decoration: const InputDecoration(
              labelText: 'Responsable (opcional)',
            ),
            items: users,
            onChanged: _isSaving
                ? null
                : (value) => setState(() => _responsibleId = value),
          ),
        ],
      ];
    }

    if (_isExpense) {
      final categoryTree = buildExpenseCategoryTree(widget.store);
      final split = splitExpenseCategoryId(categoryTree, _categoryId);
      ExpenseCategoryNode? selectedParent;
      for (final node in categoryTree) {
        if (node.id == split.parentId) {
          selectedParent = node;
          break;
        }
      }
      final subcategories = selectedParent?.children ?? const [];
      final suppliers = <DropdownMenuItem<int?>>[
        const DropdownMenuItem<int?>(
          value: null,
          child: Text('Sin proveedor asignado'),
        ),
      ];
      final seenSupplierIds = <int>{};
      for (final supplier in widget.store.suppliers) {
        final id = int.tryParse(supplier.id);
        if (id != null && seenSupplierIds.add(id)) {
          suppliers.add(
            DropdownMenuItem<int?>(
              value: id,
              child: Text(supplier.name),
            ),
          );
        }
      }
      final activities = <DropdownMenuItem<int?>>[
        const DropdownMenuItem<int?>(
          value: null,
          child: Text('Sin actividad vinculada'),
        ),
      ];
      final seenActivityIds = <int>{};
      for (final rec in widget.store.records) {
        if (rec.kind == 'Actividad' &&
            (widget.record.cycleId == null ||
                rec.cycleId == widget.record.cycleId)) {
          final id = int.tryParse(rec.id ?? '');
          if (id != null && seenActivityIds.add(id)) {
            activities.add(
              DropdownMenuItem<int?>(
                value: id,
                child: Text(
                  '${rec.title} (${DateFormat('dd/MM/yyyy', 'es_MX').format(rec.date)})',
                ),
              ),
            );
          }
        }
      }
      return [
        if (categoryTree.isNotEmpty) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: selectedParent?.id,
            decoration: const InputDecoration(
              labelText: 'Categoría de gasto',
            ),
            items: [
              for (final node in categoryTree)
                DropdownMenuItem<int>(
                  value: node.id,
                  child: Text(
                    node.children.isEmpty
                        ? node.name
                        : '${node.name} (${node.children.length} ${node.children.length == 1 ? 'subcategoría' : 'subcategorías'})',
                  ),
                ),
            ],
            onChanged:
                _isSaving
                    ? null
                    : (value) => setState(() => _categoryId = value),
          ),
        ],
        if (subcategories.isNotEmpty && selectedParent != null) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            key: ValueKey('edit-expense-sub-${selectedParent.id}'),
            isExpanded: true,
            initialValue:
                subcategories.any((sub) => sub.id == split.subcategoryId)
                    ? split.subcategoryId
                    : null,
            decoration: const InputDecoration(
              labelText: 'Subcategoría (opcional)',
            ),
            items: [
              DropdownMenuItem<int?>(
                value: null,
                child: Text('General · ${selectedParent.name}'),
              ),
              for (final sub in subcategories)
                DropdownMenuItem<int?>(value: sub.id, child: Text(sub.name)),
            ],
            onChanged:
                _isSaving
                    ? null
                    : (value) =>
                        setState(() => _categoryId = value ?? split.parentId),
          ),
        ],
        const SizedBox(height: 12),
        DropdownButtonFormField<int?>(
          initialValue: seenSupplierIds.contains(_supplierId)
              ? _supplierId
              : null,
          decoration: const InputDecoration(
            labelText: 'Proveedor (opcional)',
          ),
          items: suppliers,
          onChanged: _isSaving
              ? null
              : (value) => setState(() => _supplierId = value),
        ),
        if (activities.length > 1) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: seenActivityIds.contains(_linkedActivityId)
                ? _linkedActivityId
                : null,
            decoration: const InputDecoration(
              labelText: 'Actividad vinculada (opcional)',
            ),
            items: activities,
            onChanged: _isSaving
                ? null
                : (value) => setState(() => _linkedActivityId = value),
          ),
        ],
      ];
    }

    final weightUnits = <DropdownMenuItem<int>>[];
    final seenUnitIds = <int>{};
    for (final unit in widget.store.catalogs['units'] ?? const []) {
      final tipo = '${unit['tipo'] ?? ''}'.toUpperCase();
      if (tipo.isEmpty || tipo == 'PESO') {
        final id = int.tryParse('${unit['id'] ?? ''}');
        if (id != null && seenUnitIds.add(id)) {
          final code = '${unit['codigo'] ?? ''}';
          final name = '${unit['nombre'] ?? code}';
          weightUnits.add(
            DropdownMenuItem<int>(
              value: id,
              child: Text(code.isEmpty ? name : '$name ($code)'),
            ),
          );
        }
      }
    }

    if (widget.record.kind == 'Cosecha') {
      const qualities = [
        ('EXTRA', 'Extra (calidad exportación)'),
        ('PRIMERA', 'Primera calidad'),
        ('SEGUNDA', 'Segunda calidad'),
        ('TERCERA', 'Tercera calidad'),
        ('INDUSTRIAL', 'Uso industrial'),
      ];
      return [
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: qualities.any((q) => q.$1 == _quality)
              ? _quality
              : 'PRIMERA',
          decoration: const InputDecoration(
            labelText: 'Calidad de la cosecha',
          ),
          items: [
            for (final q in qualities)
              DropdownMenuItem<String>(value: q.$1, child: Text(q.$2)),
          ],
          onChanged: _isSaving
              ? null
              : (value) => setState(() => _quality = value),
        ),
        if (weightUnits.isNotEmpty) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: seenUnitIds.contains(_unitId) ? _unitId : null,
            decoration: const InputDecoration(
              labelText: 'Unidad de peso',
            ),
            items: weightUnits,
            onChanged: _isSaving
                ? null
                : (value) => setState(() => _unitId = value),
          ),
        ],
      ];
    }

    if (widget.record.kind == 'Merma') {
      final reasons = <DropdownMenuItem<int>>[];
      final seenReasonIds = <int>{};
      for (final item in widget.store.catalogs['lossReasons'] ?? const []) {
        final id = int.tryParse('${item['id'] ?? ''}');
        if (id != null && seenReasonIds.add(id)) {
          reasons.add(
            DropdownMenuItem<int>(
              value: id,
              child: Text('${item['nombre'] ?? 'Motivo #$id'}'),
            ),
          );
        }
      }
      const stages = [
        ('CAMPO', 'En campo (no resta inventario cosechado)'),
        ('POSCOSECHA', 'Poscosecha (resta inventario cosechado)'),
        ('TRANSPORTE', 'En transporte (resta inventario cosechado)'),
        ('ALMACEN', 'En almacén (resta inventario cosechado)'),
      ];
      final harvests = <DropdownMenuItem<int?>>[
        const DropdownMenuItem<int?>(
          value: null,
          child: Text('Sin cosecha específica vinculada'),
        ),
      ];
      final seenHarvestIds = <int>{};
      for (final rec in widget.store.records) {
        if (rec.kind == 'Cosecha' &&
            (widget.record.cycleId == null ||
                rec.cycleId == widget.record.cycleId)) {
          final id = int.tryParse(rec.id ?? '');
          if (id != null && seenHarvestIds.add(id)) {
            harvests.add(
              DropdownMenuItem<int?>(
                value: id,
                child: Text(formatHarvestRecordLabel(rec)),
              ),
            );
          }
        }
      }
      return [
        if (reasons.isNotEmpty) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: seenReasonIds.contains(_lossReasonId)
                ? _lossReasonId
                : null,
            decoration: const InputDecoration(
              labelText: 'Causa o motivo de la merma',
            ),
            items: reasons,
            onChanged: _isSaving
                ? null
                : (value) => setState(() => _lossReasonId = value),
          ),
        ],
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: stages.any((s) => s.$1 == _lossStage)
              ? _lossStage
              : 'CAMPO',
          decoration: const InputDecoration(
            labelText: 'Etapa donde ocurrió la pérdida',
          ),
          items: [
            for (final s in stages)
              DropdownMenuItem<String>(value: s.$1, child: Text(s.$2)),
          ],
          onChanged: _isSaving
              ? null
              : (value) => setState(() {
                  _lossStage = value;
                  if (value == 'CAMPO') _linkedHarvestId = null;
                }),
        ),
        if (_lossStage != 'CAMPO' && harvests.length > 1) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: seenHarvestIds.contains(_linkedHarvestId)
                ? _linkedHarvestId
                : null,
            decoration: const InputDecoration(
              labelText: 'Cosecha de origen vinculada (opcional)',
            ),
            items: harvests,
            onChanged: _isSaving
                ? null
                : (value) => setState(() => _linkedHarvestId = value),
          ),
        ],
        if (weightUnits.isNotEmpty) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            initialValue: seenUnitIds.contains(_unitId) ? _unitId : null,
            decoration: const InputDecoration(
              labelText: 'Unidad de peso',
            ),
            items: weightUnits,
            onChanged: _isSaving
                ? null
                : (value) => setState(() => _unitId = value),
          ),
        ],
      ];
    }

    return const [];
  }

  List<Widget> _amountFields() {
    if (_isActivity) {
      return [
        TextFormField(
          controller: _amountController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Horas trabajadas (opcional)',
            hintText: 'Ej. 4.5',
            suffixText: 'h',
          ),
          validator: (value) => _validateOptionalNumber(value, positive: true),
        ),
      ];
    }
    if (_isExpense && !_isDirectExpense) {
      return [
        TextFormField(
          controller: _quantityController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Cantidad ($_unitLabel)',
            hintText: 'Ej. 10',
          ),
          validator: (value) => _validateNumber(value, positive: true),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _unitCostController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Costo unitario',
            prefixText: '\$ ',
            hintText: '0.00',
          ),
          validator: (value) => _validateNumber(value, positive: true),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _taxController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Impuestos (opcional)',
            prefixText: '\$ ',
            hintText: '0.00',
          ),
          validator: (value) => _validateOptionalNumber(value),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.greenSurface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total calculado',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                moneyExact.format(_expenseTotal),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.darkGreen,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ];
    }
    final label =
        _isExpense
            ? 'Total del gasto'
            : widget.record.kind == 'Cosecha'
            ? 'Cantidad cosechada'
            : 'Cantidad mermada';
    return [
      TextFormField(
        controller: _amountController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          prefixText: _isExpense ? '\$ ' : null,
          suffixText: _isExpense ? null : _unitLabel,
        ),
        validator: (value) => _validateNumber(value, positive: true),
      ),
    ];
  }

  double get _expenseTotal =>
      (_number(_quantityController) * _number(_unitCostController) +
          _number(_taxController));

  String get _unitLabel =>
      resolveUnitLabel(widget.store, _unitId ?? _source['unidadId']);

  Future<void> _selectDate() async {
    final value = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (value != null && mounted) setState(() => _date = value);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Revisa los campos marcados en rojo antes de guardar los cambios.',
          ),
        ),
      );
      return;
    }
    final path = widget.record.resourcePath;
    final id = widget.record.id;
    if (path == null || id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo identificar el registro.')),
      );
      return;
    }
    final body = <String, Object?>{
      'fecha': DateFormat('yyyy-MM-dd').format(_date),
    };
    final description = _descriptionController.text.trim();
    if (_isActivity) {
      if (_activityTypeId != null) body['tipoActividadId'] = _activityTypeId;
      body['responsableId'] = _responsibleId;
      body['descripcion'] = description.isEmpty ? null : description;
      body['horasTrabajadas'] =
          _amountController.text.trim().isEmpty
              ? null
              : _number(_amountController);
    } else if (_isExpense) {
      if (_categoryId != null) body['categoriaId'] = _categoryId;
      body['proveedorId'] = _supplierId;
      body['actividadId'] = _linkedActivityId;
      body['descripcion'] = description.isEmpty ? null : description;
      final receipt = _receiptController.text.trim();
      body['numeroComprobante'] = receipt.isEmpty ? null : receipt;
      if (_isDirectExpense) {
        body['total'] = _number(_amountController).toStringAsFixed(2);
      } else {
        final total = _expenseTotal;
        if (total <= 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('El total del gasto debe ser mayor que cero.'),
            ),
          );
          return;
        }
        body
          ..['cantidad'] = _number(_quantityController).toString()
          ..['costoUnitario'] = _number(_unitCostController).toStringAsFixed(2)
          ..['impuesto'] = _number(_taxController).toStringAsFixed(2)
          ..['total'] = total.toStringAsFixed(2);
      }
    } else if (widget.record.kind == 'Cosecha') {
      if (_quality != null && _quality!.isNotEmpty) {
        body['calidad'] = _quality;
      }
      if (_unitId != null) body['unidadId'] = _unitId;
      body
        ..['observaciones'] = description.isEmpty ? null : description
        ..['cantidad'] = _number(_amountController).toString();
    } else if (widget.record.kind == 'Merma') {
      if (_lossReasonId != null) body['motivoId'] = _lossReasonId;
      if (_lossStage != null && _lossStage!.isNotEmpty) {
        body['etapa'] = _lossStage;
      }
      if (_unitId != null) body['unidadId'] = _unitId;
      body['cosechaId'] = _lossStage == 'CAMPO' ? null : _linkedHarvestId;
      body
        ..['observaciones'] = description.isEmpty ? null : description
        ..['cantidad'] = _number(_amountController).toString();
    } else {
      throw const ApiException(
        'Este tipo de registro no se puede editar aquí.',
      );
    }

    setState(() => _isSaving = true);
    try {
      await widget.store.updateResource('$path/$id', body: body);
      if (!mounted) return;
      final message =
          widget.store.dataError == null
              ? 'Cambios guardados correctamente.'
              : 'Se guardó, pero no se pudo actualizar la información: ${widget.store.dataError}';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String? _validateNumber(String? value, {bool positive = false}) {
    final parsed = parseDecimal(value ?? '');
    if (parsed == null || !parsed.isFinite || (positive && parsed <= 0)) {
      return positive
          ? 'Ingresa una cantidad mayor que cero.'
          : 'Ingresa un número válido.';
    }
    if (!positive && parsed < 0) return 'El valor no puede ser negativo.';
    return null;
  }

  String? _validateOptionalNumber(String? value, {bool positive = false}) {
    if (value == null || value.trim().isEmpty) return null;
    return _validateNumber(value, positive: positive);
  }

  double _number(TextEditingController controller) =>
      parseDecimal(controller.text) ?? 0;

  String _valueText(Object? value) => value?.toString() ?? '';

  String _nonZeroValueText(Object? value) {
    final text = _valueText(value);
    return (parseDecimal(text) ?? 0) == 0 ? '' : text;
  }
}

Future<void> showRecordAttachmentsSheet(
  BuildContext context,
  AppStore store,
  ActivityRecord record,
) async {
  final path = record.attachmentEntityPath;
  final id = record.id;
  if (path == null || id == null) return;
  await showAttachmentsSheet(
    context,
    store,
    path: '$path/$id/adjuntos',
    title: record.title,
  );
}

Future<void> showAttachmentsSheet(
  BuildContext context,
  AppStore store, {
  required String path,
  required String title,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _AttachmentsSheet(store: store, path: path, title: title),
  );
}

class _AttachmentsSheet extends StatefulWidget {
  const _AttachmentsSheet({
    required this.store,
    required this.path,
    required this.title,
  });

  final AppStore store;
  final String path;
  final String title;

  @override
  State<_AttachmentsSheet> createState() => _AttachmentsSheetState();
}

class _AttachmentsSheetState extends State<_AttachmentsSheet> {
  late Future<List<Map<String, dynamic>>> _attachments;
  String? _busyId;
  bool _isUploading = false;

  String get _path => widget.path;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _attachments = widget.store.listResource(_path);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 8, 20, bottomInset + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Archivos adjuntos',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(widget.title),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _isUploading ? null : _pickAndUpload,
              icon:
                  _isUploading
                      ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : const Icon(Icons.attach_file_rounded),
              label: Text(_isUploading ? 'Subiendo…' : 'Agregar archivo'),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _attachments,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _AttachmentError(
                      error: snapshot.error,
                      onRetry: () => setState(_load),
                    );
                  }
                  final files = snapshot.data ?? const [];
                  if (files.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Este registro aún no tiene archivos.'),
                      ),
                    );
                  }
                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: files.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final file = files[index];
                      final id = file['id']?.toString() ?? '';
                      final filename =
                          file['nombreArchivo']?.toString() ??
                          'Archivo adjunto';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.description_outlined),
                        title: Text(
                          filename,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(_sizeLabel(file['tamanoBytes'])),
                        trailing: Wrap(
                          spacing: 0,
                          children: [
                            IconButton(
                              tooltip: 'Descargar',
                              onPressed:
                                  id.isEmpty || _busyId != null
                                      ? null
                                      : () => _download(id),
                              icon:
                                  _busyId == id
                                      ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                      : const Icon(Icons.download_rounded),
                            ),
                            if (widget.store.role == UserRole.admin)
                              IconButton(
                                tooltip: 'Eliminar archivo',
                                onPressed:
                                    id.isEmpty || _busyId != null
                                        ? null
                                        : () => _delete(id, filename),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppColors.red,
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndUpload() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png', 'webp'],
      );
      if (result.isEmpty) return;
      final file = result.first;
      final size = await file.length();
      if (size == null || size > 10 * 1024 * 1024) {
        throw const ApiException('El archivo debe pesar como máximo 10 MB.');
      }
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => _isUploading = true);
      await widget.store.uploadAttachment(
        _path,
        filename: file.name,
        bytes: bytes,
      );
      if (!mounted) return;
      setState(() {
        _isUploading = false;
        _load();
      });
    } on ApiException catch (error) {
      _showError(error.message);
    } on PlatformException catch (error) {
      _showError(error.message ?? 'No se pudo seleccionar el archivo.');
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _download(String id) async {
    setState(() => _busyId = id);
    try {
      final file = await widget.store.downloadAttachment(id);
      if (!mounted) return;
      final filename = file.filename.split(RegExp(r'[/\\]')).last;
      final dot = filename.lastIndexOf('.');
      final extension = dot > 0 ? filename.substring(dot + 1) : 'bin';
      final name = dot > 0 ? filename.substring(0, dot) : filename;
      try {
        await FileSaver.instance.saveToDownloads(
          name: name,
          bytes: file.bytes,
          fileExtension: extension,
          mimeType: MimeType.other,
        );
      } on UnsupportedError {
        await FileSaver.instance.saveFile(
          name: name,
          bytes: file.bytes,
          fileExtension: extension,
          mimeType: MimeType.other,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Archivo guardado en Descargas ($name.$extension).'),
          ),
        );
      }
    } on ApiException catch (error) {
      _showError(error.message);
    } on PlatformException catch (error) {
      _showError(error.message ?? 'No se pudo guardar el archivo.');
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _delete(String id, String filename) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('¿Eliminar archivo?'),
            content: Text('Se eliminará "$filename" de forma permanente.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                child: const Text('Eliminar'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busyId = id);
    try {
      await widget.store.deleteAttachment(id);
      if (!mounted) return;
      setState(_load);
    } on ApiException catch (error) {
      _showError(error.message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _sizeLabel(Object? value) {
    final bytes = int.tryParse(value?.toString() ?? '');
    if (bytes == null || bytes <= 0) return 'Tamaño desconocido';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class _AttachmentError extends StatelessWidget {
  const _AttachmentError({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final message =
        error is ApiException
            ? (error as ApiException).message
            : 'No se pudieron cargar los archivos adjuntos.';
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}
