import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    late String path;
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
      path = 'fathi_hotel.db';
    } else {
      if (Platform.isWindows || Platform.isLinux) {
        sqfliteFfiInit();
        databaseFactory = databaseFactoryFfi;
      }
      final Directory directory = await getApplicationDocumentsDirectory();
      path = p.join(directory.path, 'FathiHotel', 'fathi_hotel.db');
      await Directory(p.dirname(path)).create(recursive: true);
    }
    _database = await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDatabase,
    );
    await _seedIfEmpty();
    return _database!;
  }

  Future<void> _createDatabase(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        phone TEXT,
        username TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'Administrator',
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE rooms (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        room_number TEXT NOT NULL UNIQUE,
        room_name TEXT NOT NULL,
        room_type TEXT NOT NULL,
        price REAL NOT NULL CHECK(price >= 0),
        description TEXT,
        bed_type TEXT,
        capacity INTEGER NOT NULL DEFAULT 1,
        facilities TEXT,
        status TEXT NOT NULL DEFAULT 'Available',
        image_path TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE guests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        address TEXT,
        nationality TEXT,
        identification TEXT,
        registered_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE bookings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        guest_id INTEGER NOT NULL,
        room_id INTEGER NOT NULL,
        check_in TEXT NOT NULL,
        check_out TEXT NOT NULL,
        guests_count INTEGER NOT NULL DEFAULT 1,
        price_per_night REAL NOT NULL,
        discount REAL NOT NULL DEFAULT 0,
        total_amount REAL NOT NULL,
        payment_status TEXT NOT NULL DEFAULT 'Unpaid',
        status TEXT NOT NULL DEFAULT 'Reserved',
        created_at TEXT NOT NULL,
        FOREIGN KEY (guest_id) REFERENCES guests(id) ON DELETE RESTRICT,
        FOREIGN KEY (room_id) REFERENCES rooms(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        booking_id INTEGER,
        guest_id INTEGER,
        amount REAL NOT NULL,
        payment_method TEXT NOT NULL,
        transaction_type TEXT NOT NULL DEFAULT 'Payment',
        reference TEXT,
        paid_at TEXT NOT NULL,
        FOREIGN KEY (booking_id) REFERENCES bookings(id) ON DELETE SET NULL,
        FOREIGN KEY (guest_id) REFERENCES guests(id) ON DELETE SET NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT NOT NULL,
        description TEXT,
        amount REAL NOT NULL CHECK(amount >= 0),
        payment_method TEXT NOT NULL,
        expense_date TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE staff (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        position TEXT NOT NULL,
        salary REAL NOT NULL DEFAULT 0,
        joining_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'Active'
      )
    ''');
    await db.execute('''
      CREATE TABLE services (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        price REAL NOT NULL,
        description TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE service_orders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        booking_id INTEGER,
        service_id INTEGER NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        amount REAL NOT NULL,
        ordered_at TEXT NOT NULL,
        FOREIGN KEY (booking_id) REFERENCES bookings(id) ON DELETE SET NULL,
        FOREIGN KEY (service_id) REFERENCES services(id) ON DELETE RESTRICT
      )
    ''');
    await db.execute('''
      CREATE TABLE notifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        message TEXT NOT NULL,
        type TEXT NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE hotel_settings (
        id INTEGER PRIMARY KEY,
        hotel_name TEXT NOT NULL,
        address TEXT,
        phone TEXT,
        email TEXT,
        currency TEXT NOT NULL DEFAULT 'USD',
        logo_path TEXT,
        theme_mode TEXT NOT NULL DEFAULT 'light'
      )
    ''');
  }

  Future<void> _seedIfEmpty() async {
    final db = _database!;
    final settings = await db.query('hotel_settings');
    if (settings.isEmpty) {
      await db.insert('hotel_settings', {
        'id': 1,
        'hotel_name': 'FATHI HOTEL',
        'address': 'Mogadishu, Somalia',
        'phone': '+252 61 000 0000',
        'email': 'info@fathihotel.com',
        'currency': 'USD',
        'theme_mode': 'light',
      });
    }

    final rooms = await db.query('rooms');
    if (rooms.isEmpty) {
      final defaults = <Map<String, Object?>>[
        {
          'room_number': '101',
          'room_name': 'Royal Ocean Suite',
          'room_type': 'VIP',
          'price': 180.0,
          'description': 'Luxury suite with a king bed and panoramic lounge.',
          'bed_type': 'King',
          'capacity': 2,
          'facilities': 'Wi-Fi, Jacuzzi, Breakfast, Smart TV',
          'status': 'Available',
        },
        {
          'room_number': '102',
          'room_name': 'Presidential VIP',
          'room_type': 'VIP',
          'price': 220.0,
          'description': 'Private premium suite with elegant furnishings.',
          'bed_type': 'King',
          'capacity': 3,
          'facilities': 'Wi-Fi, Spa, Minibar, Airport pickup',
          'status': 'Available',
        },
        {
          'room_number': '201',
          'room_name': 'Classic Comfort',
          'room_type': 'Normal',
          'price': 85.0,
          'description': 'Bright and comfortable room for a relaxing stay.',
          'bed_type': 'Queen',
          'capacity': 2,
          'facilities': 'Wi-Fi, TV, Breakfast',
          'status': 'Available',
        },
        {
          'room_number': '202',
          'room_name': 'Family Room',
          'room_type': 'Normal',
          'price': 110.0,
          'description': 'Spacious room for families and longer stays.',
          'bed_type': 'Two Queens',
          'capacity': 4,
          'facilities': 'Wi-Fi, TV, Air conditioning',
          'status': 'Available',
        },
      ];
      for (final room in defaults) {
        await db.insert('rooms', room);
      }
    }

    final services = await db.query('services');
    if (services.isEmpty) {
      for (final service in [
        {
          'name': 'Breakfast',
          'category': 'Restaurant',
          'price': 12.0,
          'description': 'Hotel breakfast',
        },
        {
          'name': 'Laundry',
          'category': 'Laundry',
          'price': 8.0,
          'description': 'Standard laundry service',
        },
        {
          'name': 'Airport Pickup',
          'category': 'Transportation',
          'price': 25.0,
          'description': 'Private airport transfer',
        },
      ]) {
        await db.insert('services', service);
      }
    }
  }

  Future<Map<String, dynamic>> userByLogin(String login) async {
    final db = await database;
    final rows = await db.query(
      'users',
      where: 'username = ? OR email = ?',
      whereArgs: [login, login],
      limit: 1,
    );
    return rows.isEmpty ? {} : rows.first;
  }

  Future<int> insert(String table, Map<String, Object?> values) async {
    return (await database).insert(table, values);
  }

  Future<int> update(String table, Map<String, Object?> values, int id) async {
    return (await database).update(
      table,
      values,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> delete(String table, int id) async {
    return (await database).delete(table, where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, Object?>>> query(
    String table, {
    String? where,
    List<Object?>? whereArgs,
    String? orderBy,
  }) async {
    return (await database).query(
      table,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
    );
  }

  Future<List<Map<String, Object?>>> bookingDetails() async {
    final db = await database;
    return db.rawQuery('''
      SELECT b.*, g.full_name AS guest_name, g.phone AS guest_phone,
             r.room_number, r.room_name, r.room_type
      FROM bookings b
      JOIN guests g ON g.id = b.guest_id
      JOIN rooms r ON r.id = b.room_id
      ORDER BY b.created_at DESC
    ''');
  }

  Future<bool> roomIsAvailable(
    int roomId,
    String checkIn,
    String checkOut, {
    int? ignoreBookingId,
  }) async {
    final db = await database;
    final args = <Object?>[roomId, checkOut, checkIn];
    String sql = '''
      SELECT COUNT(*) AS count FROM bookings
      WHERE room_id = ? AND status != 'Cancelled'
      AND check_in < ? AND check_out > ?
    ''';
    if (ignoreBookingId != null) {
      sql += ' AND id != ?';
      args.add(ignoreBookingId);
    }
    final result = await db.rawQuery(sql, args);
    return ((result.first['count'] as int?) ?? 0) == 0;
  }

  Future<Map<String, Object?>> dashboard() async {
    final db = await database;
    final today = DateTime.now();
    final todayIso =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final monthPrefix = todayIso.substring(0, 7);

    Future<int> count(String sql, [List<Object?>? args]) async {
      final row = (await db.rawQuery(sql, args)).first;
      return (row.values.first as num).toInt();
    }

    Future<double> sum(String sql, [List<Object?>? args]) async {
      final row = (await db.rawQuery(sql, args)).first;
      return ((row.values.first as num?) ?? 0).toDouble();
    }

    final totalRooms = await count('SELECT COUNT(*) FROM rooms');
    final available = await count(
      "SELECT COUNT(*) FROM rooms WHERE status = 'Available'",
    );
    final occupied = await count(
      "SELECT COUNT(*) FROM rooms WHERE status = 'Occupied'",
    );
    final reserved = await count(
      "SELECT COUNT(*) FROM rooms WHERE status = 'Reserved'",
    );
    final vip = await count(
      "SELECT COUNT(*) FROM rooms WHERE room_type = 'VIP'",
    );
    final normal = await count(
      "SELECT COUNT(*) FROM rooms WHERE room_type = 'Normal'",
    );
    final guests = await count('SELECT COUNT(*) FROM guests');
    final checkIns = await count(
      'SELECT COUNT(*) FROM bookings WHERE substr(check_in,1,10) = ?',
      [todayIso],
    );
    final checkOuts = await count(
      'SELECT COUNT(*) FROM bookings WHERE substr(check_out,1,10) = ?',
      [todayIso],
    );
    final revenue = await sum('SELECT COALESCE(SUM(amount),0) FROM payments');
    final monthly = await sum(
      "SELECT COALESCE(SUM(amount),0) FROM payments WHERE substr(paid_at,1,7) = ?",
      [monthPrefix],
    );

    return {
      'totalRooms': totalRooms,
      'available': available,
      'occupied': occupied,
      'reserved': reserved,
      'vip': vip,
      'normal': normal,
      'guests': guests,
      'checkIns': checkIns,
      'checkOuts': checkOuts,
      'revenue': revenue,
      'monthly': monthly,
    };
  }

  Future<List<Map<String, Object?>>> recentPayments() async {
    final db = await database;
    return db.query('payments', orderBy: 'paid_at DESC', limit: 8);
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
