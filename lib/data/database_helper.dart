import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();
  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final base = await getDatabasesPath();
    _db = await openDatabase(
      join(base, 'padma_pawukon.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE calculation_history (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            input_date TEXT NOT NULL,
            method_id TEXT NOT NULL,
            raw_total INTEGER,
            pawukon_index INTEGER,
            result_json TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE source_registry (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            source_title TEXT NOT NULL,
            author TEXT,
            year TEXT,
            page_reference TEXT,
            pakem_id TEXT NOT NULL,
            verification_status TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE pawukon_210 (
            position INTEGER PRIMARY KEY CHECK(position BETWEEN 1 AND 210),
            wuku TEXT NOT NULL,
            weekday TEXT NOT NULL,
            pasaran TEXT NOT NULL,
            pakem_id TEXT NOT NULL,
            source_id INTEGER,
            verified INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE neptu_month (
            month_number INTEGER NOT NULL,
            pakem_id TEXT NOT NULL,
            value INTEGER NOT NULL,
            note TEXT,
            source_id INTEGER,
            verified INTEGER NOT NULL DEFAULT 0,
            PRIMARY KEY(month_number, pakem_id)
          )
        ''');
      },
    );
    return _db!;
  }

  Future<int> saveCalculation({
    required String inputDate, required String methodId,
    required int? rawTotal, required int? pawukonIndex,
    required String resultJson,
  }) async {
    final db = await database;
    return db.insert('calculation_history', {
      'input_date': inputDate, 'method_id': methodId,
      'raw_total': rawTotal, 'pawukon_index': pawukonIndex,
      'result_json': resultJson, 'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> history() async {
    final db = await database;
    return db.query('calculation_history', orderBy: 'id DESC');
  }

  Future<int> clearHistory() async {
    final db = await database;
    return db.delete('calculation_history');
  }
}
