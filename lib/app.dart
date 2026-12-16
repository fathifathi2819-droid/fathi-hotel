import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import 'app_state.dart';
import 'database.dart';

const _pink = Color(0xFFE91E63);
const _lightPink = Color(0xFFFCE4EC);
const _background = Color(0xFFFFF7FA);
const _dark = Color(0xFF29212A);

class FathiHotelApp extends StatelessWidget {
  const FathiHotelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppState(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'FATHI HOTEL',
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: _background,
          colorScheme: ColorScheme.fromSeed(
            seedColor: _pink,
            surface: _background,
          ),
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: _dark,
            elevation: 0,
          ),
          cardTheme: const CardThemeData(
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(18)),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 18,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.grey.shade400, width: 1.2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: _pink, width: 1.5),
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: Colors.grey.shade400),
            ),
          ),
        ),
        home: const _AuthGate(),
      ),
    );
  }
}

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  List<Map<String, Object?>> payments = [];
  List<Map<String, Object?>> bookings = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    payments = await AppDatabase.instance.query(
      'payments',
      orderBy: 'paid_at DESC',
    );
    bookings = await AppDatabase.instance.bookingDetails();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final total = payments.fold<double>(
      0,
      (sum, p) => sum + (p['amount'] as num).toDouble(),
    );
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Card(
                  child: ListTile(
                    title: const Text('Total recorded payments'),
                    subtitle: Text(
                      '\$${total.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: _pink,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _record,
                icon: const Icon(Icons.add_card),
                label: const Text('Record payment'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: payments.isEmpty
                ? const Center(child: Text('No payments recorded'))
                : ListView.separated(
                    itemCount: payments.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final p = payments[i];
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: _lightPink,
                            child: Icon(Icons.payments, color: _pink),
                          ),
                          title: Text(
                            '\$${(p['amount'] as num).toStringAsFixed(2)} • ${p['payment_method']}',
                          ),
                          subtitle: Text(p['paid_at'].toString()),
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) async {
                              if (v == 'delete')
                                await AppDatabase.instance.delete(
                                  'payments',
                                  p['id'] as int,
                                );
                              if (v == 'refund')
                                await AppDatabase.instance.insert('payments', {
                                  'booking_id': p['booking_id'],
                                  'guest_id': p['guest_id'],
                                  'amount': -(p['amount'] as num).toDouble(),
                                  'payment_method': p['payment_method'],
                                  'transaction_type': 'Refund',
                                  'reference': 'Refund',
                                  'paid_at': DateTime.now().toIso8601String(),
                                });
                              await _load();
                              await context.read<AppState>().refresh();
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'refund',
                                child: Text('Record refund'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _record() async {
    if (bookings.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Create a booking before recording a payment.'),
        ),
      );
      return;
    }
    int bookingId = bookings.first['id'] as int;
    final amount = TextEditingController();
    String method = 'Cash';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: const Text('Record payment'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  value: bookingId,
                  items: bookings
                      .map(
                        (b) => DropdownMenuItem(
                          value: b['id'] as int,
                          child: Text(
                            '${b['guest_name']} • Room ${b['room_number']}',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setDialogState(() => bookingId = v!),
                  decoration: const InputDecoration(labelText: 'Booking'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amount,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: method,
                  items:
                      [
                            'Cash',
                            'EVC Plus',
                            'Zaad',
                            'Sahal',
                            'Bank transfer',
                            'Other',
                          ]
                          .map(
                            (v) => DropdownMenuItem(value: v, child: Text(v)),
                          )
                          .toList(),
                  onChanged: (v) => setDialogState(() => method = v!),
                  decoration: const InputDecoration(
                    labelText: 'Payment method',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final value = double.tryParse(amount.text);
                if (value == null || value <= 0) return;
                final booking = bookings.firstWhere(
                  (b) => b['id'] == bookingId,
                );
                await AppDatabase.instance.insert('payments', {
                  'booking_id': bookingId,
                  'guest_id': booking['guest_id'],
                  'amount': value,
                  'payment_method': method,
                  'transaction_type': 'Payment',
                  'paid_at': DateTime.now().toIso8601String(),
                });
                await AppDatabase.instance.update('bookings', {
                  'payment_status': 'Paid',
                }, bookingId);
                await _load();
                await context.read<AppState>().refresh();
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class CheckInOutScreen extends StatefulWidget {
  const CheckInOutScreen({super.key});

  @override
  State<CheckInOutScreen> createState() => _CheckInOutScreenState();
}

class _CheckInOutScreenState extends State<CheckInOutScreen> {
  List<Map<String, Object?>> bookings = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    bookings = await AppDatabase.instance.bookingDetails();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final active = bookings.where((b) => b['status'] != 'Cancelled').toList();
    return Padding(
      padding: const EdgeInsets.all(20),
      child: active.isEmpty
          ? const Center(child: Text('No reservations available'))
          : ListView.separated(
              itemCount: active.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final b = active[i];
                final status = b['status'].toString();
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: status == 'Checked-in'
                          ? Colors.green.shade100
                          : _lightPink,
                      child: Icon(
                        status == 'Checked-in'
                            ? Icons.key
                            : Icons.calendar_month,
                        color: status == 'Checked-in' ? Colors.green : _pink,
                      ),
                    ),
                    title: Text(
                      '${b['guest_name']} • Room ${b['room_number']}',
                    ),
                    subtitle: Text(
                      '$status • ${b['check_in'].toString().substring(0, 10)} to ${b['check_out'].toString().substring(0, 10)}',
                    ),
                    trailing: FilledButton(
                      onPressed: () =>
                          status == 'Checked-in' ? _checkOut(b) : _checkIn(b),
                      child: Text(
                        status == 'Checked-in' ? 'Check-out' : 'Check-in',
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _checkIn(Map<String, Object?> b) async {
    await AppDatabase.instance.update('bookings', {
      'status': 'Checked-in',
    }, b['id'] as int);
    await AppDatabase.instance.update('rooms', {
      'status': 'Occupied',
    }, b['room_id'] as int);
    await AppDatabase.instance.insert('notifications', {
      'title': 'Guest checked in',
      'message': '${b['guest_name']} checked into room ${b['room_number']}.',
      'type': 'checkin',
      'is_read': 0,
      'created_at': DateTime.now().toIso8601String(),
    });
    await _load();
    await context.read<AppState>().refresh();
  }

  Future<void> _checkOut(Map<String, Object?> b) async {
    final charge = TextEditingController(text: '0');
    String paymentMethod = 'Cash';
    final paymentAmount = TextEditingController(text: '0');
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Check-out and final bill'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Booking total: \$${(b['total_amount'] as num).toStringAsFixed(2)}',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: charge,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Additional charges',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: paymentAmount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Payment received',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: paymentMethod,
                items:
                    const [
                          'Cash',
                          'EVC Plus',
                          'Zaad',
                          'Sahal',
                          'Bank transfer',
                          'Other',
                        ]
                        .map(
                          (method) => DropdownMenuItem(
                            value: method,
                            child: Text(method),
                          ),
                        )
                        .toList(),
                onChanged: (value) =>
                    setDialogState(() => paymentMethod = value ?? 'Cash'),
                decoration: const InputDecoration(labelText: 'Payment method'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final extra = double.tryParse(charge.text) ?? 0;
                final total = (b['total_amount'] as num).toDouble() + extra;
                await AppDatabase.instance.update('bookings', {
                  'status': 'Checked-out',
                  'total_amount': total,
                  'payment_status':
                      ((double.tryParse(paymentAmount.text) ?? 0) >= total)
                      ? 'Paid'
                      : 'Partial',
                }, b['id'] as int);
                final received = double.tryParse(paymentAmount.text) ?? 0;
                if (received > 0) {
                  await AppDatabase.instance.insert('payments', {
                    'booking_id': b['id'],
                    'guest_id': b['guest_id'],
                    'amount': received,
                    'payment_method': paymentMethod,
                    'transaction_type': 'Payment',
                    'paid_at': DateTime.now().toIso8601String(),
                  });
                }
                await AppDatabase.instance.update('rooms', {
                  'status': 'Available',
                }, b['room_id'] as int);
                await AppDatabase.instance.insert('notifications', {
                  'title': 'Guest checked out',
                  'message':
                      '${b['guest_name']} checked out of room ${b['room_number']}.',
                  'type': 'checkout',
                  'is_read': 0,
                  'created_at': DateTime.now().toIso8601String(),
                });
                await _load();
                await context.read<AppState>().refresh();
                if (dialogContext.mounted) Navigator.pop(dialogContext);
              },
              child: const Text('Complete check-out'),
            ),
          ],
        ),
      ),
    );
  }
}

class RoomsScreen extends StatefulWidget {
  const RoomsScreen({super.key});

  @override
  State<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends State<RoomsScreen> {
  List<Map<String, Object?>> rooms = [];
  String search = '';
  String type = 'All';
  String status = 'All';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    rooms = await AppDatabase.instance.query('rooms', orderBy: 'room_number');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    var filtered = rooms.where((room) {
      final matchesSearch = '${room['room_number']} ${room['room_name']}'
          .toLowerCase()
          .contains(search.toLowerCase());
      final matchesType = type == 'All' || room['room_type'] == type;
      final matchesStatus = status == 'All' || room['status'] == status;
      return matchesSearch && matchesType && matchesStatus;
    }).toList();

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 260,
                child: TextField(
                  onChanged: (v) => setState(() => search = v),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search rooms',
                  ),
                ),
              ),
              DropdownButton<String>(
                value: type,
                items: ['All', 'VIP', 'Normal']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) => setState(() => type = v!),
              ),
              DropdownButton<String>(
                value: status,
                items:
                    ['All', 'Available', 'Occupied', 'Reserved', 'Maintenance']
                        .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                        .toList(),
                onChanged: (v) => setState(() => status = v!),
              ),
              FilledButton.icon(
                onPressed: () => _roomDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Add room'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('No rooms match your filters'))
                : GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 340,
                          mainAxisExtent: 330,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                        ),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) => _RoomCard(
                      room: filtered[i],
                      onChanged: _load,
                      onEdit: () => _roomDialog(filtered[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _roomDialog([Map<String, Object?>? room]) async {
    final form = GlobalKey<FormState>();
    final number = TextEditingController(
      text: room?['room_number']?.toString(),
    );
    final name = TextEditingController(text: room?['room_name']?.toString());
    final price = TextEditingController(text: room?['price']?.toString());
    final description = TextEditingController(
      text: room?['description']?.toString(),
    );
    final bed = TextEditingController(text: room?['bed_type']?.toString());
    final capacity = TextEditingController(
      text: room?['capacity']?.toString() ?? '1',
    );
    final facilities = TextEditingController(
      text: room?['facilities']?.toString(),
    );
    String typeValue = room?['room_type']?.toString() ?? 'Normal';
    String statusValue = room?['status']?.toString() ?? 'Available';
    String? imagePath = room?['image_path']?.toString();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: Text(room == null ? 'Add room' : 'Edit room'),
          content: SizedBox(
            width: 520,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: number,
                            validator: (v) =>
                                v!.trim().isEmpty ? 'Required' : null,
                            decoration: const InputDecoration(
                              labelText: 'Room number',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: name,
                            validator: (v) =>
                                v!.trim().isEmpty ? 'Required' : null,
                            decoration: const InputDecoration(
                              labelText: 'Room name',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: typeValue,
                            items: ['VIP', 'Normal']
                                .map(
                                  (v) => DropdownMenuItem(
                                    value: v,
                                    child: Text(v),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) =>
                                setDialogState(() => typeValue = v!),
                            decoration: const InputDecoration(
                              labelText: 'Room type',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: statusValue,
                            items:
                                [
                                      'Available',
                                      'Occupied',
                                      'Reserved',
                                      'Maintenance',
                                    ]
                                    .map(
                                      (v) => DropdownMenuItem(
                                        value: v,
                                        child: Text(v),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (v) =>
                                setDialogState(() => statusValue = v!),
                            decoration: const InputDecoration(
                              labelText: 'Status',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: price,
                            validator: (v) => (double.tryParse(v!) ?? -1) < 0
                                ? 'Invalid price'
                                : null,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Price per night',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: capacity,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Capacity',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: bed,
                      decoration: const InputDecoration(labelText: 'Bed type'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: facilities,
                      decoration: const InputDecoration(
                        labelText: 'Facilities',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: description,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final file = await ImagePicker().pickImage(
                          source: ImageSource.gallery,
                        );
                        if (file != null)
                          setDialogState(() => imagePath = file.path);
                      },
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(
                        imagePath == null
                            ? 'Select room photograph'
                            : 'Change photograph',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                if (!form.currentState!.validate()) return;
                final values = {
                  'room_number': number.text.trim(),
                  'room_name': name.text.trim(),
                  'room_type': typeValue,
                  'price': double.parse(price.text),
                  'description': description.text.trim(),
                  'bed_type': bed.text.trim(),
                  'capacity': int.tryParse(capacity.text) ?? 1,
                  'facilities': facilities.text.trim(),
                  'status': statusValue,
                  'image_path': imagePath,
                };
                try {
                  if (room == null) {
                    await AppDatabase.instance.insert('rooms', values);
                  } else {
                    await AppDatabase.instance.update(
                      'rooms',
                      values,
                      room['id'] as int,
                    );
                  }
                  await context.read<AppState>().refresh();
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  await _load();
                } catch (_) {
                  if (!dialogContext.mounted) return;
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Room number already exists or the record is invalid.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({
    required this.room,
    required this.onChanged,
    required this.onEdit,
  });

  final Map<String, Object?> room;
  final Future<void> Function() onChanged;
  final Future<void> Function() onEdit;

  Widget _image() {
    final path = room['image_path']?.toString();
    if (path != null && path.isNotEmpty && File(path).existsSync()) {
      return Image.file(File(path), fit: BoxFit.cover);
    }
    return Image.asset(
      room['room_type'] == 'VIP'
          ? 'assets/images/vip_room.jpg'
          : 'assets/images/normal_room.jpg',
      fit: BoxFit.cover,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vip = room['room_type'] == 'VIP';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 170,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _image(),
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: vip ? _pink : Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      vip ? 'VIP' : 'NORMAL',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Room ${room['room_number']} • ${room['room_name']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (value) async {
                          if (value == 'delete') {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (_) => AlertDialog(
                                title: const Text('Delete room?'),
                                content: const Text(
                                  'This action cannot be undone.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('Cancel'),
                                  ),
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text('Delete'),
                                  ),
                                ],
                              ),
                            );
                            if (confirm == true) {
                              try {
                                await AppDatabase.instance.delete(
                                  'rooms',
                                  room['id'] as int,
                                );
                                await onChanged();
                              } catch (_) {
                                if (context.mounted)
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Room cannot be deleted because it has bookings.',
                                      ),
                                    ),
                                  );
                              }
                            }
                          } else {
                            if (value == 'edit') {
                              await onEdit();
                              return;
                            }
                            await AppDatabase.instance.update('rooms', {
                              'status': value,
                            }, room['id'] as int);
                            await onChanged();
                            if (context.mounted)
                              context.read<AppState>().refresh();
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit room'),
                          ),
                          const PopupMenuItem(
                            value: 'Available',
                            child: Text('Set Available'),
                          ),
                          const PopupMenuItem(
                            value: 'Occupied',
                            child: Text('Set Occupied'),
                          ),
                          const PopupMenuItem(
                            value: 'Reserved',
                            child: Text('Set Reserved'),
                          ),
                          const PopupMenuItem(
                            value: 'Maintenance',
                            child: Text('Set Maintenance'),
                          ),
                          const PopupMenuDivider(),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${room['status']} • ${room['capacity']} guests',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                  const Spacer(),
                  Text(
                    '\$${(room['price'] as num).toStringAsFixed(2)} / night',
                    style: const TextStyle(
                      color: _pink,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  List<Map<String, Object?>> bookings = [];
  List<Map<String, Object?>> payments = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await context.read<AppState>().refresh();
    if (!mounted) return;
    bookings = await AppDatabase.instance.bookingDetails();
    payments = await AppDatabase.instance.recentPayments();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppState>().dashboard;
    final currency =
        context.watch<AppState>().settings['currency']?.toString() ?? 'USD';
    final cards = [
      (
        'Total Rooms',
        data['totalRooms'],
        Icons.bed,
        _pink,
        'assets/images/total.jpg',
      ),
      (
        'Available',
        data['available'],
        Icons.check_circle_outline,
        Colors.green,
        'assets/images/available.jpg',
      ),
      (
        'Occupied',
        data['occupied'],
        Icons.key_outlined,
        Colors.orange,
        'assets/images/occupied.jpg',
      ),
      (
        'Reserved',
        data['reserved'],
        Icons.bookmark_outline,
        Colors.indigo,
        'assets/images/reserved.jpg',
      ),
      (
        'VIP Rooms',
        data['vip'],
        Icons.diamond_outlined,
        Colors.purple,
        'assets/images/vip.jpg',
      ),
      (
        'Total Guests',
        data['guests'],
        Icons.people_outline,
        Colors.teal,
        'assets/images/guests.jpg',
      ),
      (
        "Today's Check-ins",
        data['checkIns'],
        Icons.login,
        Colors.blue,
        'assets/images/checkin.jpg',
      ),
      (
        "Today's Check-outs",
        data['checkOuts'],
        Icons.logout,
        Colors.red,
        'assets/images/checkout.jpg',
      ),
    ];

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          LayoutBuilder(
            builder: (_, constraints) {
              final count = constraints.maxWidth > 1100
                  ? 4
                  : (constraints.maxWidth > 650 ? 3 : 2);
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: count,
                childAspectRatio: 1.55,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                children: cards
                    .map(
                      (card) => _StatCard(
                        title: card.$1,
                        value: card.$3 == Icons.bed
                            ? '${card.$2}'
                            : '${card.$2}',
                        icon: card.$3,
                        color: card.$4,
                        imageAsset: card.$5,
                      ),
                    )
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (_, constraints) => Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: constraints.maxWidth > 900
                      ? constraints.maxWidth * .62
                      : constraints.maxWidth,
                  height: 300,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Occupancy Overview',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: PieChart(
                              PieChartData(
                                sectionsSpace: 3,
                                centerSpaceRadius: 48,
                                sections: [
                                  PieChartSectionData(
                                    value: (data['available'] as int? ?? 0)
                                        .toDouble(),
                                    color: Colors.green,
                                    title: 'Available',
                                    radius: 52,
                                  ),
                                  PieChartSectionData(
                                    value: (data['occupied'] as int? ?? 0)
                                        .toDouble(),
                                    color: Colors.orange,
                                    title: 'Occupied',
                                    radius: 52,
                                  ),
                                  PieChartSectionData(
                                    value: (data['reserved'] as int? ?? 0)
                                        .toDouble(),
                                    color: Colors.indigo,
                                    title: 'Reserved',
                                    radius: 52,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: constraints.maxWidth > 900
                      ? constraints.maxWidth * .35
                      : constraints.maxWidth,
                  height: 300,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Financial Summary',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const Spacer(),
                          Text(
                            '$currency ${NumberFormat('#,##0.00').format(data['revenue'] ?? 0)}',
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: _pink,
                            ),
                          ),
                          const Text('Total revenue'),
                          const SizedBox(height: 18),
                          Text(
                            '$currency ${NumberFormat('#,##0.00').format(data['monthly'] ?? 0)}',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text('Monthly revenue'),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Recent Bookings',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  const SizedBox(height: 10),
                  if (bookings.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('No bookings yet')),
                    )
                  else
                    ...bookings
                        .take(5)
                        .map(
                          (b) => ListTile(
                            leading: const CircleAvatar(
                              backgroundColor: _lightPink,
                              child: Icon(Icons.hotel, color: _pink),
                            ),
                            title: Text(
                              '${b['guest_name']} • Room ${b['room_number']}',
                            ),
                            subtitle: Text(
                              '${b['check_in'].toString().substring(0, 10)} → ${b['check_out'].toString().substring(0, 10)}',
                            ),
                            trailing: Text(
                              b['status'].toString(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.imageAsset,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String imageAsset;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 4,
      shadowColor: Colors.pink.withValues(alpha: .12),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(imageAsset, fit: BoxFit.cover),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.white.withValues(alpha: .82),
                  Colors.white.withValues(alpha: .92),
                  Colors.white,
                ],
                stops: const [0, .72, 1],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .92),
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: [
                          BoxShadow(
                            color: color.withValues(alpha: .16),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: Icon(icon, color: color, size: 20),
                    ),
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: color,
                      ),
                    ),
                  ],
                ),
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF6B6268),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return app.currentUser == null ? const LoginScreen() : const HotelShell();
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  bool remember = true;
  bool obscure = true;
  bool registerMode = false;
  bool isSetup = false;
  bool checking = true;

  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _username = TextEditingController();
  final _confirmPassword = TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkUsers();
  }

  Future<void> _checkUsers() async {
    try {
      final users = await AppDatabase.instance.query('users');
      if (!mounted) return;
      setState(() {
        isSetup = users.isEmpty;
        registerMode = users.isEmpty;
        checking = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        isSetup = true;
        registerMode = true;
        checking = false;
      });
    }
  }

  Future<void> _forgotPassword() async {
    final login = TextEditingController();
    final newPassword = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset password'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: login,
                decoration: const InputDecoration(
                  labelText: 'Email or username',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'New password',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final error = await context.read<AppState>().resetPassword(
                login.text,
                newPassword.text,
              );
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(error ?? 'Password reset successfully')),
              );
            },
            child: const Text('Reset password'),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    setState(() => checking = true);
    final app = context.read<AppState>();
    String? error;
    if (registerMode) {
      if (_confirmPassword.text != _password.text) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Passwords do not match.')),
          );
        }
        setState(() => checking = false);
        return;
      }
      if (isSetup) {
        error = await app.createInitialAdmin(
          fullName: _fullName.text,
          username: _username.text,
          email: _email.text,
          password: _password.text,
        );
      } else {
        error = await app.register(
          fullName: _fullName.text,
          email: _email.text,
          phone: _phone.text,
          username: _username.text,
          password: _password.text,
        );
      }
    } else {
      error = await app.login(_login.text, _password.text, remember: remember);
    }
    if (!mounted) return;
    setState(() => checking = false);
    if (error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 850;
    final form = _form();
    return Scaffold(
      body: Row(
        children: [
          if (!compact)
            Expanded(
              flex: 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset('assets/images/hotel.jpg', fit: BoxFit.cover),
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Color(0xCC29131E), Color(0x00000000)],
                      ),
                    ),
                  ),
                  const Positioned(
                    left: 48,
                    bottom: 48,
                    child: Text(
                      'FATHI HOTEL\nLuxury in every stay',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        height: 1.12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            flex: compact ? 1 : 4,
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 28),
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: form,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _form() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.bed_outlined, color: _pink, size: 62),
        const SizedBox(height: 18),
        const Text(
          'FATHI HOTEL',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w900,
            color: _dark,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          registerMode
              ? (isSetup
                    ? 'Create the administrator account'
                    : 'Create your account')
              : 'Welcome back',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: Colors.grey),
        ),
        const SizedBox(height: 28),
        if (registerMode) ...[
          TextField(
            controller: _fullName,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.person_outline),
              labelText: 'Full name',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.email_outlined),
              labelText: 'Email',
            ),
          ),
          if (!isSetup) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.phone_outlined),
                labelText: 'Phone number',
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _username,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.account_circle_outlined),
              labelText: 'Username',
            ),
          ),
        ] else
          TextField(
            controller: _login,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.person_outline),
              labelText: 'Email or username',
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          obscureText: obscure,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.lock_outline),
            labelText: 'Password',
            suffixIcon: IconButton(
              onPressed: () => setState(() => obscure = !obscure),
              icon: Icon(
                obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          onSubmitted: (_) => _submit(),
        ),
        if (registerMode) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _confirmPassword,
            obscureText: obscure,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.lock_outline),
              labelText: 'Confirm password',
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
        if (!registerMode)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _forgotPassword,
              style: TextButton.styleFrom(foregroundColor: _pink),
              child: const Text('Forgot password?'),
            ),
          ),
        if (!registerMode)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: remember,
            onChanged: (value) => setState(() => remember = value ?? true),
            title: const Text('Remember me'),
            activeColor: _pink,
            controlAffinity: ListTileControlAffinity.leading,
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: checking ? null : _submit,
          style: FilledButton.styleFrom(
            backgroundColor: _pink,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(56),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          child: checking
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  registerMode
                      ? (isSetup ? 'Create administrator' : 'Create account')
                      : 'Login',
                ),
        ),
        if (!isSetup)
          TextButton(
            onPressed: () => setState(() => registerMode = !registerMode),
            child: Text(
              registerMode
                  ? 'Already have an account? Login'
                  : 'Create account',
            ),
          ),
      ],
    );
  }
}

class HotelShell extends StatefulWidget {
  const HotelShell({super.key});

  @override
  State<HotelShell> createState() => _HotelShellState();
}

class _HotelShellState extends State<HotelShell> {
  int index = 0;

  final titles = const [
    'Dashboard',
    'Rooms',
    'Bookings',
    'Guests',
    'Check-in / Check-out',
    'Payments',
    'Expenses',
    'Staff',
    'Services',
    'Reports',
    'Notifications',
    'Settings',
  ];

  Widget _page(int i) => switch (i) {
    0 => const DashboardScreen(),
    1 => const RoomsScreen(),
    2 => const BookingsScreen(),
    3 => const GenericCrudScreen(
      table: 'guests',
      title: 'Guests',
      fields: [
        {'key': 'full_name', 'label': 'Full name'},
        {'key': 'phone', 'label': 'Phone'},
        {'key': 'email', 'label': 'Email'},
        {'key': 'address', 'label': 'Address'},
        {'key': 'nationality', 'label': 'Nationality'},
        {'key': 'identification', 'label': 'Identification number'},
      ],
    ),
    4 => const CheckInOutScreen(),
    5 => const PaymentsScreen(),
    6 => const GenericCrudScreen(
      table: 'expenses',
      title: 'Expenses',
      fields: [
        {
          'key': 'category',
          'label': 'Category',
          'options': [
            'Food',
            'Staff salaries',
            'Electricity',
            'Water',
            'Maintenance',
            'Cleaning',
            'Supplies',
            'Other',
          ],
        },
        {'key': 'description', 'label': 'Description'},
        {'key': 'amount', 'label': 'Amount', 'number': true},
        {
          'key': 'payment_method',
          'label': 'Payment method',
          'options': [
            'Cash',
            'EVC Plus',
            'Zaad',
            'Sahal',
            'Bank transfer',
            'Other',
          ],
        },
        {'key': 'expense_date', 'label': 'Expense date', 'date': true},
      ],
    ),
    7 => const GenericCrudScreen(
      table: 'staff',
      title: 'Staff',
      fields: [
        {'key': 'full_name', 'label': 'Full name'},
        {'key': 'phone', 'label': 'Phone'},
        {'key': 'email', 'label': 'Email'},
        {'key': 'position', 'label': 'Position'},
        {'key': 'salary', 'label': 'Salary', 'number': true},
        {'key': 'joining_date', 'label': 'Joining date', 'date': true},
        {
          'key': 'status',
          'label': 'Status',
          'options': ['Active', 'On leave', 'Inactive'],
        },
      ],
    ),
    8 => const ServicesScreen(),
    9 => const ReportsScreen(),
    10 => const NotificationsScreen(),
    11 => const SettingsScreen(),
    _ => const DashboardScreen(),
  };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final menu = _SideMenu(
      selected: index,
      onSelected: (value) => setState(() => index = value),
    );
    return Scaffold(
      drawer: wide ? null : Drawer(child: menu),
      appBar: AppBar(
        automaticallyImplyLeading: !wide,
        title: Text(
          titles[index],
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            onPressed: () => context.read<AppState>().refresh(),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: () => setState(() => index = 10),
            icon: const Icon(Icons.notifications_none),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Row(
        children: [
          if (wide) SizedBox(width: 248, child: menu),
          Expanded(
            child: Container(color: _background, child: _page(index)),
          ),
        ],
      ),
    );
  }
}

class _SideMenu extends StatelessWidget {
  const _SideMenu({required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = const [
      ('Dashboard', Icons.dashboard_outlined),
      ('Rooms', Icons.bed_outlined),
      ('Bookings', Icons.calendar_month_outlined),
      ('Guests', Icons.people_outline),
      ('Check-in / Check-out', Icons.login_outlined),
      ('Payments', Icons.payments_outlined),
      ('Expenses', Icons.receipt_long_outlined),
      ('Staff', Icons.badge_outlined),
      ('Services', Icons.room_service_outlined),
      ('Reports', Icons.bar_chart_outlined),
      ('Notifications', Icons.notifications_none),
      ('Settings', Icons.settings_outlined),
    ];
    return Container(
      color: Colors.white,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 18),
            const Text(
              'FATHI HOTEL',
              style: TextStyle(
                color: _pink,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final active = i == selected;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Material(
                      color: active ? _lightPink : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: Icon(
                          items[i].$2,
                          color: active ? _pink : Colors.grey.shade600,
                          size: 21,
                        ),
                        title: Text(
                          items[i].$1,
                          style: TextStyle(
                            color: active ? _pink : _dark,
                            fontWeight: active
                                ? FontWeight.w800
                                : FontWeight.w500,
                            fontSize: 13,
                          ),
                        ),
                        onTap: () => onSelected(i),
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: _lightPink,
                child: Icon(Icons.person, color: _pink),
              ),
              title: Text(
                app.currentUser?['full_name']?.toString() ?? 'User',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(app.currentUser?['role']?.toString() ?? ''),
              trailing: IconButton(
                tooltip: 'Logout',
                icon: const Icon(Icons.logout),
                onPressed: () => app.logout(),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  List<Map<String, Object?>> services = [];
  List<Map<String, Object?>> orders = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await AppDatabase.instance.database;
    services = await db.query('services', orderBy: 'category, name');
    orders = await db.rawQuery('''
      SELECT so.*, s.name AS service_name, b.id AS booking_id
      FROM service_orders so
      JOIN services s ON s.id = so.service_id
      LEFT JOIN bookings b ON b.id = so.booking_id
      ORDER BY so.ordered_at DESC
    ''');
    if (mounted) setState(() {});
  }

  Future<void> _saveService([Map<String, Object?>? existing]) async {
    final name = TextEditingController(text: existing?['name']?.toString());
    final price = TextEditingController(text: existing?['price']?.toString());
    final description = TextEditingController(
      text: existing?['description']?.toString(),
    );
    String category = existing?['category']?.toString() ?? 'Restaurant';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Add service' : 'Edit service'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Service name'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  items:
                      const [
                            'Restaurant',
                            'Room service',
                            'Laundry',
                            'Transportation',
                            'Cleaning',
                            'Other',
                          ]
                          .map(
                            (value) => DropdownMenuItem(
                              value: value,
                              child: Text(value),
                            ),
                          )
                          .toList(),
                  onChanged: (value) =>
                      setDialogState(() => category = value ?? category),
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: price,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Price'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: description,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final amount = double.tryParse(price.text) ?? -1;
                if (name.text.trim().isEmpty || amount < 0) return;
                final values = <String, Object?>{
                  'name': name.text.trim(),
                  'category': category,
                  'price': amount,
                  'description': description.text.trim(),
                };
                if (existing == null) {
                  await AppDatabase.instance.insert('services', values);
                } else {
                  await AppDatabase.instance.update(
                    'services',
                    values,
                    existing['id'] as int,
                  );
                }
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                await _load();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addCharge() async {
    final bookings = await AppDatabase.instance.bookingDetails();
    if (!mounted) return;
    if (bookings.isEmpty || services.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add a booking and at least one service first.'),
        ),
      );
      return;
    }
    int bookingId = bookings.first['id'] as int;
    int serviceId = services.first['id'] as int;
    int quantity = 1;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add service charge'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: bookingId,
                  items: bookings
                      .map(
                        (booking) => DropdownMenuItem(
                          value: booking['id'] as int,
                          child: Text(
                            '${booking['guest_name']} • Room ${booking['room_number']}',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setDialogState(() => bookingId = value ?? bookingId),
                  decoration: const InputDecoration(labelText: 'Booking'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: serviceId,
                  items: services
                      .map(
                        (service) => DropdownMenuItem(
                          value: service['id'] as int,
                          child: Text(
                            '${service['name']} - \$${(service['price'] as num).toStringAsFixed(2)}',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setDialogState(() => serviceId = value ?? serviceId),
                  decoration: const InputDecoration(labelText: 'Service'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: quantity,
                  items: List.generate(
                    10,
                    (index) => DropdownMenuItem(
                      value: index + 1,
                      child: Text('${index + 1}'),
                    ),
                  ),
                  onChanged: (value) =>
                      setDialogState(() => quantity = value ?? 1),
                  decoration: const InputDecoration(labelText: 'Quantity'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final service = services.firstWhere(
                  (item) => item['id'] == serviceId,
                );
                final amount = (service['price'] as num).toDouble() * quantity;
                await AppDatabase.instance.insert('service_orders', {
                  'booking_id': bookingId,
                  'service_id': serviceId,
                  'quantity': quantity,
                  'amount': amount,
                  'ordered_at': DateTime.now().toIso8601String(),
                });
                final db = await AppDatabase.instance.database;
                final booking = (await db.query(
                  'bookings',
                  where: 'id = ?',
                  whereArgs: [bookingId],
                  limit: 1,
                )).first;
                await db.update(
                  'bookings',
                  {
                    'total_amount':
                        (booking['total_amount'] as num).toDouble() + amount,
                  },
                  where: 'id = ?',
                  whereArgs: [bookingId],
                );
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                await _load();
                await context.read<AppState>().refresh();
              },
              child: const Text('Add charge'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Service catalog',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _addCharge,
                icon: const Icon(Icons.add_card),
                label: const Text('Add charge'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => _saveService(),
                icon: const Icon(Icons.add),
                label: const Text('Add service'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: services.isEmpty
                ? const Center(child: Text('No services configured'))
                : ListView.separated(
                    itemCount: services.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final service = services[i];
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: _lightPink,
                            child: Icon(
                              Icons.room_service_outlined,
                              color: _pink,
                            ),
                          ),
                          title: Text(service['name'].toString()),
                          subtitle: Text(
                            '${service['category']} • ${service['description']}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '\$${(service['price'] as num).toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: _pink,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (value) async {
                                  if (value == 'edit') {
                                    await _saveService(service);
                                  } else {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (_) => AlertDialog(
                                        title: const Text('Delete service?'),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context, false),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(context, true),
                                            child: const Text('Delete'),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (confirm == true) {
                                      await AppDatabase.instance.delete(
                                        'services',
                                        service['id'] as int,
                                      );
                                      await _load();
                                    }
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Edit'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Delete'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (orders.isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Recent service charges',
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 140,
              child: ListView.separated(
                itemCount: orders.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (_, i) {
                  final order = orders[i];
                  return Card(
                    child: ListTile(
                      dense: true,
                      title: Text(order['service_name'].toString()),
                      subtitle: Text(
                        'Quantity: ${order['quantity']} • ${order['ordered_at'].toString().substring(0, 10)}',
                      ),
                      trailing: Text(
                        '\$${(order['amount'] as num).toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: _pink,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class GenericCrudScreen extends StatefulWidget {
  const GenericCrudScreen({
    super.key,
    required this.table,
    required this.title,
    required this.fields,
  });
  final String table;
  final String title;
  final List<Map<String, Object?>> fields;

  @override
  State<GenericCrudScreen> createState() => _GenericCrudScreenState();
}

class _GenericCrudScreenState extends State<GenericCrudScreen> {
  List<Map<String, Object?>> rows = [];
  String search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    rows = await AppDatabase.instance.query(widget.table, orderBy: 'id DESC');
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final matches = rows.where((row) {
      return row.values.join(' ').toLowerCase().contains(search.toLowerCase());
    }).toList();
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => search = v),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: () => _edit(),
                icon: const Icon(Icons.add),
                label: Text(
                  'Add ${widget.title.toLowerCase().replaceAll('s', '')}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: matches.isEmpty
                ? Center(child: Text('No ${widget.title.toLowerCase()} found'))
                : ListView.separated(
                    itemCount: matches.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final row = matches[i];
                      final primary = row.values
                          .where((value) => value != null)
                          .skip(1)
                          .take(2)
                          .join(' • ');
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: _lightPink,
                            child: Icon(_icon(), color: _pink),
                          ),
                          title: Text(primary),
                          subtitle: Text(
                            row.entries
                                .where((e) => e.key != 'id' && e.value != null)
                                .take(4)
                                .map((e) => '${e.key}: ${e.value}')
                                .join('  •  '),
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) async {
                              if (value == 'edit') {
                                await _edit(row);
                              } else {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: const Text('Confirm delete'),
                                    content: const Text('Delete this record?'),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Delete'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true) {
                                  await AppDatabase.instance.delete(
                                    widget.table,
                                    row['id'] as int,
                                  );
                                  await _load();
                                  await context.read<AppState>().refresh();
                                }
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  IconData _icon() => switch (widget.table) {
    'guests' => Icons.person_outline,
    'expenses' => Icons.receipt_long_outlined,
    'staff' => Icons.badge_outlined,
    'services' => Icons.room_service_outlined,
    _ => Icons.apps,
  };

  Future<void> _edit([Map<String, Object?>? row]) async {
    final form = GlobalKey<FormState>();
    final controllers = <String, TextEditingController>{};
    for (final field in widget.fields) {
      controllers[field['key'] as String] = TextEditingController(
        text: row?[field['key']]?.toString(),
      );
    }
    final values = <String, String>{};
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          row == null ? 'Add ${widget.title}' : 'Edit ${widget.title}',
        ),
        content: SizedBox(
          width: 480,
          child: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: widget.fields.map((field) {
                  final key = field['key'] as String;
                  final options = field['options'] as List<String>?;
                  if (options != null) {
                    values[key] = row?[key]?.toString() ?? options.first;
                    return StatefulBuilder(
                      builder: (_, setInner) => DropdownButtonFormField<String>(
                        value: values[key],
                        items: options
                            .map(
                              (v) => DropdownMenuItem(value: v, child: Text(v)),
                            )
                            .toList(),
                        onChanged: (v) => setInner(() => values[key] = v!),
                        decoration: InputDecoration(
                          labelText: field['label'] as String,
                        ),
                      ),
                    );
                  }
                  if (field['date'] == true) {
                    final initial =
                        row?[key]?.toString() ??
                        DateTime.now().toIso8601String().substring(0, 10);
                    controllers[key]!.text = initial;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextFormField(
                        controller: controllers[key],
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: field['label'] as String,
                          suffixIcon: const Icon(Icons.calendar_month),
                        ),
                        onTap: () async {
                          final date = await showDatePicker(
                            context: dialogContext,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2100),
                            initialDate:
                                DateTime.tryParse(initial) ?? DateTime.now(),
                          );
                          if (date != null)
                            controllers[key]!.text = date
                                .toIso8601String()
                                .substring(0, 10);
                        },
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: TextFormField(
                      controller: controllers[key],
                      keyboardType: field['number'] == true
                          ? TextInputType.number
                          : null,
                      validator: (value) {
                        if (key == 'full_name' ||
                            key == 'name' ||
                            key == 'position')
                          return value?.trim().isEmpty == true
                              ? 'Required'
                              : null;
                        if (field['number'] == true &&
                            (double.tryParse(value ?? '') ?? -1) < 0)
                          return 'Enter a valid amount';
                        return null;
                      },
                      decoration: InputDecoration(
                        labelText: field['label'] as String,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (!form.currentState!.validate()) return;
              final saved = <String, Object?>{};
              for (final field in widget.fields) {
                final key = field['key'] as String;
                final options = field['options'] as List<String>?;
                if (options != null) {
                  saved[key] = values[key];
                } else if (field['number'] == true) {
                  saved[key] = double.parse(controllers[key]!.text);
                } else {
                  saved[key] = controllers[key]!.text.trim();
                }
              }
              if (widget.table == 'guests')
                saved['registered_at'] =
                    row?['registered_at'] ?? DateTime.now().toIso8601String();
              if (row == null) {
                await AppDatabase.instance.insert(widget.table, saved);
              } else {
                await AppDatabase.instance.update(
                  widget.table,
                  saved,
                  row['id'] as int,
                );
              }
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              await _load();
              await context.read<AppState>().refresh();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  List<Map<String, Object?>> bookings = [];
  String search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    bookings = await AppDatabase.instance.bookingDetails();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final filtered = bookings
        .where(
          (b) => '${b['guest_name']} ${b['room_number']} ${b['status']}'
              .toLowerCase()
              .contains(search.toLowerCase()),
        )
        .toList();
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => search = v),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search bookings',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add),
                label: const Text('New booking'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('No bookings found'))
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final b = filtered[i];
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: _lightPink,
                            child: Icon(Icons.calendar_month, color: _pink),
                          ),
                          title: Text(
                            '${b['guest_name']} • Room ${b['room_number']}',
                          ),
                          subtitle: Text(
                            '${b['check_in'].toString().substring(0, 10)} → ${b['check_out'].toString().substring(0, 10)} • \$${(b['total_amount'] as num).toStringAsFixed(2)}',
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) async {
                              if (value == 'cancel') {
                                await AppDatabase.instance.update('bookings', {
                                  'status': 'Cancelled',
                                }, b['id'] as int);
                                await AppDatabase.instance.update('rooms', {
                                  'status': 'Available',
                                }, b['room_id'] as int);
                              } else if (value == 'delete') {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (_) => AlertDialog(
                                    title: const Text('Delete booking?'),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Delete'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm == true)
                                  await AppDatabase.instance.delete(
                                    'bookings',
                                    b['id'] as int,
                                  );
                              } else {
                                await _create(b);
                              }
                              await _load();
                              await context.read<AppState>().refresh();
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(
                                value: 'cancel',
                                child: Text('Cancel booking'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _create([Map<String, Object?>? existing]) async {
    final guests = await AppDatabase.instance.query(
      'guests',
      orderBy: 'full_name',
    );
    final rooms = await AppDatabase.instance.query(
      'rooms',
      where: "status != 'Maintenance'",
      orderBy: 'room_number',
    );
    if (!mounted) return;
    if (guests.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a guest before creating a booking.')),
      );
      return;
    }
    int guestId = existing?['guest_id'] as int? ?? guests.first['id'] as int;
    int roomId = existing?['room_id'] as int? ?? rooms.first['id'] as int;
    DateTime checkIn =
        DateTime.tryParse(existing?['check_in']?.toString() ?? '') ??
        DateTime.now();
    DateTime checkOut =
        DateTime.tryParse(existing?['check_out']?.toString() ?? '') ??
        DateTime.now().add(const Duration(days: 1));
    final discount = TextEditingController(
      text: existing?['discount']?.toString() ?? '0',
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) {
          final room = rooms.firstWhere((r) => r['id'] == roomId);
          final nights = checkOut.difference(checkIn).inDays < 1
              ? 1
              : checkOut.difference(checkIn).inDays;
          final total =
              ((room['price'] as num) * nights) -
              (double.tryParse(discount.text) ?? 0);
          return AlertDialog(
            title: Text(existing == null ? 'Create booking' : 'Edit booking'),
            content: SizedBox(
              width: 480,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<int>(
                      value: guestId,
                      items: guests
                          .map(
                            (g) => DropdownMenuItem(
                              value: g['id'] as int,
                              child: Text(g['full_name'].toString()),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setDialogState(() => guestId = v!),
                      decoration: const InputDecoration(labelText: 'Guest'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      value: roomId,
                      items: rooms
                          .map(
                            (r) => DropdownMenuItem(
                              value: r['id'] as int,
                              child: Text(
                                'Room ${r['room_number']} - ${r['room_name']}',
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) => setDialogState(() => roomId = v!),
                      decoration: const InputDecoration(labelText: 'Room'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              final d = await showDatePicker(
                                context: dialogContext,
                                firstDate: DateTime.now().subtract(
                                  const Duration(days: 365),
                                ),
                                lastDate: DateTime(2100),
                                initialDate: checkIn,
                              );
                              if (d != null) setDialogState(() => checkIn = d);
                            },
                            child: Text(
                              DateFormat('yyyy-MM-dd').format(checkIn),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              final d = await showDatePicker(
                                context: dialogContext,
                                firstDate: checkIn.add(const Duration(days: 1)),
                                lastDate: DateTime(2100),
                                initialDate: checkOut,
                              );
                              if (d != null) setDialogState(() => checkOut = d);
                            },
                            child: Text(
                              DateFormat('yyyy-MM-dd').format(checkOut),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: discount,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: const InputDecoration(labelText: 'Discount'),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '$nights night(s) • Total \$${total.clamp(0, double.infinity).toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: _pink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  final checkInIso = checkIn.toIso8601String();
                  final checkOutIso = checkOut.toIso8601String();
                  final available = await AppDatabase.instance.roomIsAvailable(
                    roomId,
                    checkInIso,
                    checkOutIso,
                    ignoreBookingId: existing?['id'] as int?,
                  );
                  if (!available) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'This room is already booked for those dates.',
                        ),
                      ),
                    );
                    return;
                  }
                  final room = rooms.firstWhere((r) => r['id'] == roomId);
                  final discountValue = double.tryParse(discount.text) ?? 0;
                  final values = {
                    'guest_id': guestId,
                    'room_id': roomId,
                    'check_in': checkInIso,
                    'check_out': checkOutIso,
                    'guests_count': 1,
                    'price_per_night': room['price'],
                    'discount': discountValue,
                    'total_amount':
                        (((room['price'] as num) * nights) - discountValue)
                            .clamp(0, double.infinity),
                    'payment_status': existing?['payment_status'] ?? 'Unpaid',
                    'status': existing?['status'] ?? 'Reserved',
                    'created_at':
                        existing?['created_at'] ??
                        DateTime.now().toIso8601String(),
                  };
                  if (existing == null) {
                    await AppDatabase.instance.insert('bookings', values);
                    await AppDatabase.instance.insert('notifications', {
                      'title': 'New booking',
                      'message': 'A room booking was created.',
                      'type': 'booking',
                      'is_read': 0,
                      'created_at': DateTime.now().toIso8601String(),
                    });
                  } else {
                    await AppDatabase.instance.update(
                      'bookings',
                      values,
                      existing['id'] as int,
                    );
                  }
                  await AppDatabase.instance.update('rooms', {
                    'status': 'Reserved',
                  }, roomId);
                  await _load();
                  await context.read<AppState>().refresh();
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                },
                child: const Text('Save booking'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  DateTime start = DateTime.now().subtract(const Duration(days: 30));
  DateTime end = DateTime.now();
  double revenue = 0;
  double expenses = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await AppDatabase.instance.database;
    final startIso = start.toIso8601String();
    final endIso = end.add(const Duration(days: 1)).toIso8601String();
    final revenueRows = await db.rawQuery(
      "SELECT COALESCE(SUM(amount),0) AS total FROM payments WHERE paid_at >= ? AND paid_at < ? AND amount > 0",
      [startIso, endIso],
    );
    final expenseRows = await db.rawQuery(
      "SELECT COALESCE(SUM(amount),0) AS total FROM expenses WHERE expense_date >= ? AND expense_date <= ?",
      [
        start.toIso8601String().substring(0, 10),
        end.toIso8601String().substring(0, 10),
      ],
    );
    revenue = (revenueRows.first['total'] as num).toDouble();
    expenses = (expenseRows.first['total'] as num).toDouble();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                      initialDate: start,
                    );
                    if (d != null) {
                      start = d;
                      await _load();
                    }
                  },
                  icon: const Icon(Icons.calendar_month),
                  label: Text('From ${DateFormat('yyyy-MM-dd').format(start)}'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      firstDate: start,
                      lastDate: DateTime(2100),
                      initialDate: end,
                    );
                    if (d != null) {
                      end = d;
                      await _load();
                    }
                  },
                  icon: const Icon(Icons.calendar_month),
                  label: Text('To ${DateFormat('yyyy-MM-dd').format(end)}'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (_, c) => Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: c.maxWidth > 700 ? c.maxWidth / 3 - 10 : c.maxWidth,
                child: _ReportCard(
                  title: 'Revenue',
                  value: revenue,
                  color: Colors.green,
                ),
              ),
              SizedBox(
                width: c.maxWidth > 700 ? c.maxWidth / 3 - 10 : c.maxWidth,
                child: _ReportCard(
                  title: 'Expenses',
                  value: expenses,
                  color: Colors.orange,
                ),
              ),
              SizedBox(
                width: c.maxWidth > 700 ? c.maxWidth / 3 - 10 : c.maxWidth,
                child: _ReportCard(
                  title: 'Net Profit',
                  value: revenue - expenses,
                  color: _pink,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                const Text(
                  'Financial Performance',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 220,
                  child: BarChart(
                    BarChartData(
                      barGroups: [
                        BarChartGroupData(
                          x: 0,
                          barRods: [
                            BarChartRodData(
                              toY: revenue,
                              color: Colors.green,
                              width: 38,
                            ),
                          ],
                        ),
                        BarChartGroupData(
                          x: 1,
                          barRods: [
                            BarChartRodData(
                              toY: expenses,
                              color: Colors.orange,
                              width: 38,
                            ),
                          ],
                        ),
                        BarChartGroupData(
                          x: 2,
                          barRods: [
                            BarChartRodData(
                              toY: revenue - expenses,
                              color: _pink,
                              width: 38,
                            ),
                          ],
                        ),
                      ],
                      titlesData: FlTitlesData(
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            getTitlesWidget: (v, _) => Text(switch (v.toInt()) {
                              0 => 'Revenue',
                              1 => 'Expenses',
                              _ => 'Profit',
                            }),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          children: [
            OutlinedButton.icon(
              onPressed: _exportCsv,
              icon: const Icon(Icons.table_view),
              label: const Text('Export CSV'),
            ),
            OutlinedButton.icon(
              onPressed: _exportPdf,
              icon: const Icon(Icons.picture_as_pdf),
              label: const Text('Export PDF'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _exportCsv() async {
    final rows = [
      ['Metric', 'Amount'],
      ['Revenue', revenue],
      ['Expenses', expenses],
      ['Net Profit', revenue - expenses],
    ];
    final csv = rows.map((row) => row.join(',')).join('\n');
    final doc = await getApplicationDocumentsDirectory();
    final file = File(
      '${doc.path}${Platform.pathSeparator}FathiHotel_report.csv',
    );
    await file.writeAsString(csv);
    if (mounted)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Report saved to ${file.path}')));
  }

  Future<void> _exportPdf() async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        build: (pw.Context context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'FATHI HOTEL - Financial Report',
              style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 20),
            pw.Text('Revenue: \$${revenue.toStringAsFixed(2)}'),
            pw.Text('Expenses: \$${expenses.toStringAsFixed(2)}'),
            pw.Text('Net Profit: \$${(revenue - expenses).toStringAsFixed(2)}'),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => pdf.save());
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.title,
    required this.value,
    required this.color,
  });
  final String title;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '\$${value.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w900,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, Object?>> notifications = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = await AppDatabase.instance.database;
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final tomorrowIso = tomorrow.toIso8601String().substring(0, 10);
    final unpaid = await db.rawQuery(
      "SELECT COUNT(*) AS count FROM bookings WHERE payment_status != 'Paid' AND status != 'Cancelled'",
    );
    if ((unpaid.first['count'] as int) > 0) {
      final existing = await db.query(
        'notifications',
        where: "type = 'unpaid' AND is_read = 0",
        limit: 1,
      );
      if (existing.isEmpty) {
        await db.insert('notifications', {
          'title': 'Unpaid balances',
          'message': 'There are unpaid or partially paid bookings.',
          'type': 'unpaid',
          'is_read': 0,
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    }
    final maintenance = await db.query(
      'rooms',
      where: "status = 'Maintenance'",
      limit: 1,
    );
    if (maintenance.isNotEmpty) {
      final existing = await db.query(
        'notifications',
        where: "type = 'maintenance' AND is_read = 0",
        limit: 1,
      );
      if (existing.isEmpty) {
        await db.insert('notifications', {
          'title': 'Room maintenance',
          'message': 'One or more rooms are currently under maintenance.',
          'type': 'maintenance',
          'is_read': 0,
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    }
    final upcoming = await db.rawQuery(
      "SELECT COUNT(*) AS count FROM bookings WHERE substr(check_in,1,10) = ? AND status = 'Reserved'",
      [tomorrowIso],
    );
    if ((upcoming.first['count'] as int) > 0) {
      final existing = await db.query(
        'notifications',
        where: "type = 'reservation' AND is_read = 0",
        limit: 1,
      );
      if (existing.isEmpty) {
        await db.insert('notifications', {
          'title': 'Upcoming reservations',
          'message': 'One or more reservations are arriving tomorrow.',
          'type': 'reservation',
          'is_read': 0,
          'created_at': DateTime.now().toIso8601String(),
        });
      }
    }
    notifications = await AppDatabase.instance.query(
      'notifications',
      orderBy: 'created_at DESC',
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: notifications.isEmpty
          ? const Center(child: Text('No notifications'))
          : ListView.separated(
              itemCount: notifications.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final n = notifications[i];
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: n['is_read'] == 1
                          ? Colors.grey.shade200
                          : _lightPink,
                      child: Icon(
                        Icons.notifications,
                        color: n['is_read'] == 1 ? Colors.grey : _pink,
                      ),
                    ),
                    title: Text(n['title'].toString()),
                    subtitle: Text(n['message'].toString()),
                    trailing: IconButton(
                      tooltip: 'Mark as read',
                      icon: const Icon(Icons.done),
                      onPressed: () async {
                        await AppDatabase.instance.update('notifications', {
                          'is_read': 1,
                        }, n['id'] as int);
                        await _load();
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final name = TextEditingController();
  final address = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final currency = TextEditingController();
  final currentPassword = TextEditingController();
  final nextPassword = TextEditingController();
  String? logoPath;

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    name.text = app.settings['hotel_name']?.toString() ?? 'FATHI HOTEL';
    address.text = app.settings['address']?.toString() ?? '';
    phone.text = app.settings['phone']?.toString() ?? '';
    email.text = app.settings['email']?.toString() ?? '';
    currency.text = app.settings['currency']?.toString() ?? 'USD';
    logoPath = app.settings['logo_path']?.toString();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Hotel information',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Hotel name'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: address,
                  decoration: const InputDecoration(labelText: 'Address'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: phone,
                        decoration: const InputDecoration(labelText: 'Phone'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: email,
                        decoration: const InputDecoration(labelText: 'Email'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: currency,
                  decoration: const InputDecoration(labelText: 'Currency'),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () async {
                    final file = await ImagePicker().pickImage(
                      source: ImageSource.gallery,
                    );
                    if (file != null) {
                      setState(() => logoPath = file.path);
                    }
                  },
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(
                    logoPath == null
                        ? 'Select hotel logo'
                        : 'Change hotel logo',
                  ),
                ),
                if (logoPath != null && File(logoPath!).existsSync()) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      File(logoPath!),
                      width: 160,
                      height: 90,
                      fit: BoxFit.cover,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () async {
                    await context.read<AppState>().saveSettings({
                      'hotel_name': name.text.trim(),
                      'address': address.text.trim(),
                      'phone': phone.text.trim(),
                      'email': email.text.trim(),
                      'currency': currency.text.trim().toUpperCase(),
                      'logo_path': logoPath,
                    });
                    if (context.mounted)
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Settings saved')),
                      );
                  },
                  icon: const Icon(Icons.save),
                  label: const Text('Save settings'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Security',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: currentPassword,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Current password',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nextPassword,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'New password'),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () async {
                    final error = await context.read<AppState>().changePassword(
                      currentPassword.text,
                      nextPassword.text,
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(error ?? 'Password changed')),
                    );
                  },
                  icon: const Icon(Icons.lock_reset),
                  label: const Text('Change password'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: const Text('Backup database'),
            subtitle: const Text('Create a copy of the local SQLite database'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _backup,
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.restore_outlined),
            title: const Text('Restore database'),
            subtitle: const Text('Restore the latest FathiHotel backup'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _restore,
          ),
        ),
      ],
    );
  }

  Future<void> _backup() async {
    try {
      await AppDatabase.instance.database;
      final directory = await getApplicationDocumentsDirectory();
      final source = File(
        '${directory.path}${Platform.pathSeparator}FathiHotel${Platform.pathSeparator}fathi_hotel.db',
      );
      final backup = File(
        '${directory.path}${Platform.pathSeparator}FathiHotel${Platform.pathSeparator}fathi_hotel_backup.db',
      );
      if (!await source.exists()) throw Exception('Database file not found');
      await source.copy(backup.path);
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup saved to ${backup.path}')),
        );
    } catch (error) {
      if (context.mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Backup failed: $error')));
    }
  }

  Future<void> _restore() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Restore latest backup?'),
        content: const Text(
          'The current database will be replaced by the latest local backup.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      final directory = await getApplicationDocumentsDirectory();
      final source = File(
        '${directory.path}${Platform.pathSeparator}FathiHotel${Platform.pathSeparator}fathi_hotel.db',
      );
      final backup = File(
        '${directory.path}${Platform.pathSeparator}FathiHotel${Platform.pathSeparator}fathi_hotel_backup.db',
      );
      if (!await backup.exists()) {
        throw Exception('No backup found');
      }
      await AppDatabase.instance.close();
      await backup.copy(source.path);
      await AppDatabase.instance.database;
      await context.read<AppState>().refresh();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Database restored successfully')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Restore failed: $error')));
      }
    }
  }
}
