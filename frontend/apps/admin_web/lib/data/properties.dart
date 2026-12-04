import 'package:core/core.dart';

/// Reads come from the Supabase Data API under RLS (ADR-012); writes go to Spring.
class PropertySummary {
  PropertySummary.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        name = j['name'] as String,
        address = j['address'] as String?,
        city = j['city'] as String?,
        state = j['state'] as String?,
        pincode = j['pincode'] as String?,
        flatCount = (j['flats'] as List? ?? const []).length,
        occupied = (j['flats'] as List? ?? const []).where((f) => f['status'] == 'OCCUPIED').length;

  final String id;
  final String name;
  final String? address, city, state, pincode;
  final int flatCount, occupied;
}

class BlockRow {
  BlockRow.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        name = j['name'] as String;

  final String id;
  final String name;
}

class FlatRow {
  FlatRow.fromJson(Map<String, dynamic> j)
      : id = j['id'] as String,
        propertyName = (j['properties'] as Map?)?['name'] as String?,
        blockName = (j['blocks'] as Map?)?['name'] as String?,
        blockId = j['block_id'] as String?,
        number = j['number'] as String,
        floor = j['floor'] as int?,
        type = j['type'] as String,
        areaSqft = (j['area_sqft'] as num?)?.toDouble(),
        status = j['status'] as String;

  final String id;
  final String? propertyName, blockName; // only on the detail read
  final String? blockId;
  final String number;
  final int? floor;
  final String type;
  final double? areaSqft;
  final String status;

  /// From v_flat_balance on the property grid (P1-PROP-06); 0 elsewhere.
  double due = 0, overdue = 0;
}

class ImportResult {
  ImportResult.fromJson(Map<String, dynamic> j)
      : created = j['created'] as int,
        errors = [for (final e in j['errors'] as List) (row: e['row'] as int, number: e['number'] as String, message: e['message'] as String)];

  final int created;
  final List<({int row, String number, String message})> errors;
}

const flatTypes = ['1RK', '1BHK', '2BHK', '3BHK', '4BHK', 'SHOP', 'OFFICE', 'OTHER'];

double _num(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse('$v'));

class PropertyRepo {
  PropertyRepo(this.api);

  final ApiClient api;

  SupabaseClient get _db => Supabase.instance.client;

  Future<List<PropertySummary>> list() async {
    final rows = await _db.from('properties').select('id,name,address,city,state,pincode,flats(status)').order('name');
    return [for (final r in rows) PropertySummary.fromJson(r)];
  }

  Future<(PropertySummary, List<BlockRow>, List<FlatRow>)> detail(String id) async {
    final results = await Future.wait([
      _db.from('properties').select('id,name,address,city,state,pincode,flats(status)').eq('id', id).single(),
      _db.from('blocks').select('id,name').eq('property_id', id).order('name'),
      _db.from('flats').select('id,block_id,number,floor,type,area_sqft,status').eq('property_id', id).order('number'),
      _db.from('v_flat_balance').select('flat_id,due,overdue').eq('property_id', id),
    ]);
    final dues = {for (final b in results[3] as List) b['flat_id']: b};
    return (
      PropertySummary.fromJson(results[0] as Map<String, dynamic>),
      [for (final r in results[1] as List) BlockRow.fromJson(r as Map<String, dynamic>)],
      [
        for (final r in results[2] as List)
          FlatRow.fromJson(r as Map<String, dynamic>)
            ..due = _num(dues[r['id']]?['due'])
            ..overdue = _num(dues[r['id']]?['overdue']),
      ],
    );
  }

  Future<void> saveProperty(String? id, Map<String, dynamic> body) =>
      id == null ? api.post('/properties', body) : api.put('/properties/$id', body);

  Future<void> archiveProperty(String id) => api.delete('/properties/$id');

  Future<void> addBlock(String propertyId, String name) => api.post('/properties/$propertyId/blocks', {'name': name});

  Future<void> saveFlat(String? id, Map<String, dynamic> body) =>
      id == null ? api.post('/flats', body) : api.put('/flats/$id', body);

  Future<void> archiveFlat(String id) => api.delete('/flats/$id');

  /// One flat with its property and block names, plus the property's blocks for the edit dialog.
  Future<(FlatRow, String, List<BlockRow>)> flat(String id) async {
    final f = await _db
        .from('flats')
        .select('id,property_id,block_id,number,floor,type,area_sqft,status,properties(name),blocks(name)')
        .eq('id', id)
        .single();
    final blocks = await _db.from('blocks').select('id,name').eq('property_id', f['property_id']).order('name');
    return (FlatRow.fromJson(f), f['property_id'] as String, [for (final b in blocks) BlockRow.fromJson(b)]);
  }

  Future<ImportResult> importFlats(String propertyId, String filename, List<int> bytes) async =>
      ImportResult.fromJson(await api.postFile('/properties/$propertyId/flats/import', filename, bytes));
}
