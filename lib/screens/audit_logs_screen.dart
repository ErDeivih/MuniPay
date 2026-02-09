import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/audit_log_service.dart';
import '../providers/team_provider.dart';

class AuditLogsScreen extends StatefulWidget {
  final String teamId;

  const AuditLogsScreen({Key? key, required this.teamId}) : super(key: key);

  @override
  State<AuditLogsScreen> createState() => _AuditLogsScreenState();
}

class _AuditLogsScreenState extends State<AuditLogsScreen> {
  final AuditLogService _auditService = AuditLogService();
  String? _filterEntityType;
  String? _filterActionType;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial de Acciones'),
        actions: [
          // Filtro por tipo de entidad
          PopupMenuButton<String?>(
            icon: const Icon(Icons.filter_list),
            tooltip: 'Filtrar por tipo',
            onSelected: (value) {
              setState(() {
                _filterEntityType = value;
              });
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: null,
                child: Text('Todas las acciones'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'fine',
                child: Text('Multas'),
              ),
              const PopupMenuItem(
                value: 'payment',
                child: Text('Pagos'),
              ),
              const PopupMenuItem(
                value: 'expense',
                child: Text('Gastos'),
              ),
              const PopupMenuItem(
                value: 'member',
                child: Text('Miembros'),
              ),
              const PopupMenuItem(
                value: 'team',
                child: Text('Configuración'),
              ),
            ],
          ),
          // Filtro por tipo de acción
          PopupMenuButton<String?>(
            icon: const Icon(Icons.swap_vert),
            tooltip: 'Filtrar por acción',
            onSelected: (value) {
              setState(() {
                _filterActionType = value;
              });
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: null,
                child: Text('Todas'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'create',
                child: Text('➕ Creadas'),
              ),
              const PopupMenuItem(
                value: 'update',
                child: Text('✏️ Editadas'),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Text('🗑️ Eliminadas'),
              ),
            ],
          ),
        ],
      ),
      body: StreamBuilder<List<AuditLog>>(
        stream: _auditService.getTeamLogs(
          teamId: widget.teamId,
          limit: 100,
          filterEntityType: _filterEntityType,
          filterActionType: _filterActionType,
        ),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 64, color: Colors.red),
                  const SizedBox(height: 16),
                  Text('Error: ${snapshot.error}'),
                ],
              ),
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final logs = snapshot.data ?? [];

          if (logs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.history,
                    size: 80,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _filterEntityType != null || _filterActionType != null
                        ? 'No hay registros con estos filtros'
                        : 'No hay historial de acciones',
                    style: TextStyle(
                      fontSize: 18,
                      color: Colors.grey[600],
                    ),
                  ),
                  if (_filterEntityType != null || _filterActionType != null)
                    TextButton.icon(
                      onPressed: () {
                        setState(() {
                          _filterEntityType = null;
                          _filterActionType = null;
                        });
                      },
                      icon: const Icon(Icons.clear),
                      label: const Text('Quitar filtros'),
                    ),
                ],
              ),
            );
          }

          return Column(
            children: [
              // Resumen de filtros activos
              if (_filterEntityType != null || _filterActionType != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  color: Theme.of(context).primaryColor.withOpacity(0.1),
                  child: Row(
                    children: [
                      const Icon(Icons.filter_alt, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Filtros: ${_getFilterLabel()}',
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _filterEntityType = null;
                            _filterActionType = null;
                          });
                        },
                        child: const Text('Quitar'),
                      ),
                    ],
                  ),
                ),
              // Lista de logs
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(8),
                  itemCount: logs.length,
                  separatorBuilder: (context, index) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final log = logs[index];
                    return _buildLogItem(log);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildLogItem(AuditLog log) {
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    return ExpansionTile(
      leading: CircleAvatar(
        backgroundColor: _getActionColor(log.actionType).withOpacity(0.2),
        child: Text(
          log.actionIcon,
          style: const TextStyle(fontSize: 20),
        ),
      ),
      title: Text(
        log.description ?? '${log.actionLabel} ${log.entityLabel}',
        style: const TextStyle(fontWeight: FontWeight.w500),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.person, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  log.userName,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey[700],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              const Icon(Icons.access_time, size: 14, color: Colors.grey),
              const SizedBox(width: 4),
              Text(
                dateFormat.format(log.timestamp),
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ],
      ),
      children: [
        if (log.dataBefore != null || log.dataAfter != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (log.dataBefore != null) ...[
                  const Text(
                    'Antes:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.red.withOpacity(0.2)),
                    ),
                    child: Text(
                      _formatData(log.dataBefore!),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (log.dataAfter != null) ...[
                  const Text(
                    'Después:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.green.withOpacity(0.2)),
                    ),
                    child: Text(
                      _formatData(log.dataAfter!),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  String _formatData(Map<String, dynamic> data) {
    return data.entries
        .map((e) => '${e.key}: ${_formatValue(e.value)}')
        .join('\n');
  }

  String _formatValue(dynamic value) {
    if (value is double || value is int) {
      return '${value}€';
    }
    return value.toString();
  }

  Color _getActionColor(String actionType) {
    switch (actionType) {
      case 'create':
        return Colors.green;
      case 'update':
        return Colors.orange;
      case 'delete':
        return Colors.red;
      default:
        return Colors.blue;
    }
  }

  String _getFilterLabel() {
    final filters = <String>[];
    
    if (_filterEntityType != null) {
      final labels = {
        'fine': 'Multas',
        'payment': 'Pagos',
        'expense': 'Gastos',
        'member': 'Miembros',
        'team': 'Configuración',
      };
      filters.add(labels[_filterEntityType] ?? _filterEntityType!);
    }
    
    if (_filterActionType != null) {
      final labels = {
        'create': 'Creadas',
        'update': 'Editadas',
        'delete': 'Eliminadas',
      };
      filters.add(labels[_filterActionType] ?? _filterActionType!);
    }
    
    return filters.join(' - ');
  }
}
