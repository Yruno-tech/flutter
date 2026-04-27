import 'dart:io' show Platform;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('pokedex.db');
    print('BD inicializada: ${_database != null}');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      print('Usando sqflite_common_ffi para escritorio');
    }

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    print('DB path: $path');

    return await openDatabase(
      path,
      version: 5,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      print('Actualizando BD a versión 2: agregando columna rareza');
      await db.execute('ALTER TABLE pokedex ADD COLUMN rareza TEXT');
      await db.update('pokedex', {'rareza': 'desconocida'});
      oldVersion = 2;
    }
    if (oldVersion < 3) {
      print('Actualizando BD a versión 3: agregando columnas velocidad e imagePath');
      await db.execute('ALTER TABLE pokedex ADD COLUMN velocidad INTEGER');
      await db.execute('ALTER TABLE pokedex ADD COLUMN imagePath TEXT');
      await db.update('pokedex', {'velocidad': 0, 'imagePath': null});
    }
    if (oldVersion < 4) {
      print('Actualizando BD a versión 4: agregando columna spriteUrl');
      await db.execute('ALTER TABLE pokedex ADD COLUMN spriteUrl TEXT');
      await db.update('pokedex', {'spriteUrl': null});
      oldVersion = 4;
    }
    if (oldVersion < 5) {
      print('Actualizando BD a versión 5: agregando columnas vida y ataque');
      await db.execute('ALTER TABLE pokedex ADD COLUMN vida INTEGER');
      await db.execute('ALTER TABLE pokedex ADD COLUMN ataque INTEGER');
      await db.update('pokedex', {'vida': 0, 'ataque': 0});
    }
  }

  Future _createDB(Database db, int version) async {
    print('Creando tabla pokedex...');
    await db.execute('''
      CREATE TABLE pokedex (
        id INTEGER PRIMARY KEY,
        name TEXT,
        type TEXT,
        rareza TEXT,
        velocidad INTEGER,
        vida INTEGER,
        ataque INTEGER,
        imagePath TEXT,
        spriteUrl TEXT,
        captured INTEGER
      )
    ''');

    print('Insertando 1025 pokémon por defecto...');
    for (int i = 1; i <= 1025; i++) {
      await db.insert('pokedex', {
        'id': i,
        'name': '???',
        'type': 'unknown',
        'rareza': 'desconocida',
        'velocidad': 0,
        'imagePath': null,
        'captured': 0
      });
    }
    print('BD inicializada con ${1025} pokémon');
  }

  // ✅ CAPTURAR
  Future capturePokemon(int id, String name, String type, String rareza, int velocidad, int vida, int ataque, String? imagePath) async {
    final db = await database;
    print('Capturando Pokémon: ID=$id, Name=$name, Type=$type, Rareza=$rareza, Velocidad=$velocidad, Vida=$vida, Ataque=$ataque, Image=$imagePath');

    final existing = await db.query('pokedex', where: 'id = ?', whereArgs: [id]);
    print('Pokémon existente con ID $id: ${existing.length}');

    final result = await db.update(
      'pokedex',
      {
        'name': name,
        'type': type,
        'rareza': rareza,
        'velocidad': velocidad,
        'vida': vida,
        'ataque': ataque,
        'imagePath': imagePath,
        'captured': 1
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    print('Resultado de captura: $result filas afectadas');
    return result;
  }

  // ✅ CAPTURAR CON SPRITE
  Future capturePokemonConSprite(int id, String name, String type, String rareza, int velocidad, int vida, int ataque, String? imagePath, String? spriteUrl) async {
    final db = await database;
    print('Capturando Pokémon con sprite: ID=$id, Name=$name, Type=$type, Rareza=$rareza, Velocidad=$velocidad, Vida=$vida, Ataque=$ataque, SpriteUrl=$spriteUrl');

    final result = await db.update(
      'pokedex',
      {
        'name': name,
        'type': type,
        'rareza': rareza,
        'velocidad': velocidad,
        'vida': vida,
        'ataque': ataque,
        'imagePath': imagePath,
        'spriteUrl': spriteUrl,
        'captured': 1
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    print('Resultado de captura con sprite: $result filas afectadas');
    return result;
  }

  // ✅ RESETEAR BD (para debug)
  Future resetDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'pokedex.db');
    await deleteDatabase(path);
    _database = null;
    print('BD reseteada');
  }

  // ✅ OBTENER POKEDEX
  Future<List<Map<String, dynamic>>> getPokedex() async {
    final db = await database;
    final result = await db.query('pokedex');
    final capturados = result.where((p) => p['captured'] == 1).length;
    print('BD: ${capturados} pokémon capturados de ${result.length} total');
    if (result.isNotEmpty) {
      print('Primer pokémon en BD: ${result[0]}');
    }
    return result;
  }

  // ✅ OBTENER POKÉMON POR NOMBRE
  Future<Map<String, dynamic>?> getPokemonByName(String name) async {
    final db = await database;
    final result = await db.query(
      'pokedex',
      where: 'name = ? AND captured = ?',
      whereArgs: [name, 1],
      limit: 1,
    );
    return result.isNotEmpty ? result[0] : null;
  }
}