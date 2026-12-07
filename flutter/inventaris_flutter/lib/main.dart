import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const MaterialApp(
  debugShowCheckedModeBanner: false,
  home: BarangPage(),
));

const apiUrl = 'http://127.0.0.1:8000/barang.php';

class Barang {
  final int id;
  final String kode;
  final String nama;
  final int stok;

  const Barang({required this.id, required this.kode, required this.nama, required this.stok});

  factory Barang.fromJson(Map<String, dynamic> json) => Barang(
    id: (json['id'] as num).toInt(),
    kode: json['kode'] as String,
    nama: json['nama'] as String,
    stok: (json['stok'] as num).toInt(),
  );
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override String toString() => message;
}

class BarangApi {
  final http.Client client;
  BarangApi(this.client);

  Future<dynamic> request(String method, {int? id, Map<String, dynamic>? body}) async {
    final uri = Uri.parse(apiUrl).replace(queryParameters: id == null ? null : {'id': '$id'});
    late http.Response response;
    try {
      response = await client.send(http.Request(method, uri)
        ..headers['Content-Type'] = 'application/json'
        ..body = body == null ? '' : jsonEncode(body)
      ).then(http.Response.fromStream).timeout(const Duration(seconds: 10));
    } catch (e) {
      throw ApiException('Tidak dapat menghubungi server: $e');
    }
    dynamic data;
    if (response.body.isNotEmpty) {
      try { data = jsonDecode(response.body); }
      catch (_) { throw ApiException('Respons server bukan JSON yang valid'); }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final pesan = data is Map ? data['error']?.toString() : null;
      throw ApiException('HTTP ${response.statusCode}: ${pesan ?? 'Permintaan gagal'}');
    }
    return data;
  }

  Future<List<Barang>> semua() async {
    final data = await request('GET');
    if (data is! List) throw ApiException('Format daftar tidak sesuai');
    return data.map((x) => Barang.fromJson(x as Map<String, dynamic>)).toList();
  }

  Future<void> tambah(String kode, String nama, int stok) async {
    await request('POST', body: {'kode': kode, 'nama': nama, 'stok': stok});
  }
  Future<void> ubah(Barang barang, String kode, String nama, int stok) async {
    await request('PUT', id: barang.id, body: {'kode': kode, 'nama': nama, 'stok': stok});
  }
  Future<void> ubahStok(Barang barang, int stok) async {
    await request('PATCH', id: barang.id, body: {'stok': stok});
  }
  Future<void> hapus(Barang barang) async {
    await request('DELETE', id: barang.id);
  }
}

class BarangPage extends StatefulWidget {
  const BarangPage({super.key});
  @override State<BarangPage> createState() => _BarangPageState();
}

class _BarangPageState extends State<BarangPage> {
  final BarangApi api = BarangApi(http.Client());
  List<Barang> daftar = [];
  bool loading = false;
  String? pesanError;

  @override void initState() { super.initState(); muat(); }
  @override void dispose() { api.client.close(); super.dispose(); }

  Future<void> muat() async {
    setState(() { loading = true; pesanError = null; });
    try {
      final hasil = await api.semua();
      if (!mounted) return;
      setState(() => daftar = hasil);
    } catch (e) {
      if (!mounted) return;
      setState(() => pesanError = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> aksi(Future<void> Function() fn) async {
    try {
      await fn();
      if (!mounted) return;
      await muat();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> bukaForm({Barang? barang}) async {
    final hasil = await Navigator.push<Map<String, dynamic>>(context,
      MaterialPageRoute(builder: (_) => BarangFormPage(barang: barang)));
    if (hasil == null || !mounted) return;
    await aksi(() => barang == null
      ? api.tambah(hasil['kode'] as String, hasil['nama'] as String, hasil['stok'] as int)
      : api.ubah(barang, hasil['kode'] as String, hasil['nama'] as String, hasil['stok'] as int));
  }
  Future<void> tambahSatuStok(Barang barang) async {
    await aksi(() => api.ubahStok(barang, barang.stok + 1));
  }
  Future<void> konfirmasiHapus(Barang barang) async {
    final setuju = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('Hapus barang?'),
      content: Text('Hapus ${barang.nama}?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
      ],
    ));
    if (setuju == true) await aksi(() => api.hapus(barang));
  }

  @override Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Inventaris Laboratorium')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(12), child: Row(children: [
          const Expanded(child: Text('Data dari PHP + MySQL')),
          IconButton(onPressed: loading ? null : muat, icon: const Icon(Icons.refresh)),
        ])),
        if (loading) const LinearProgressIndicator(),
        if (pesanError != null) Padding(padding: const EdgeInsets.all(12), child: Text(pesanError!, style: const TextStyle(color: Colors.red))),
        Expanded(child: daftar.isEmpty
          ? Center(child: Text(loading ? 'Memuat...' : 'Belum ada data atau gagal dimuat'))
          : ListView.builder(
              itemCount: daftar.length,
              itemBuilder: (context, i) {
                final b = daftar[i];
                return Card(child: ListTile(
                  title: Text(b.nama),
                  subtitle: Text('${b.kode} | Stok: ${b.stok}'),
                  trailing: Wrap(spacing: 1, children: [
                    IconButton(icon: const Icon(Icons.edit), tooltip: "Edit", onPressed: () => bukaForm(barang: b)),
                    IconButton(icon: const Icon(Icons.add_circle_outline), tooltip: "Tambah stok", onPressed: () => tambahSatuStok(b)),
                    IconButton(icon: const Icon(Icons.delete_outline), tooltip: "Hapus", onPressed: () => konfirmasiHapus(b)),
                  ]),
                ));
              },
            )),
      ]),
      floatingActionButton: FloatingActionButton(onPressed: () => bukaForm(), child: const Icon(Icons.add)),
    );
  }
}

class BarangFormPage extends StatefulWidget {
  final Barang? barang;
  const BarangFormPage({super.key, this.barang});
  @override State<BarangFormPage> createState() => _BarangFormPageState();
}
class _BarangFormPageState extends State<BarangFormPage> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController kode;
  late final TextEditingController nama;
  late final TextEditingController stok;
  @override void initState() {
    super.initState();
    kode = TextEditingController(text: widget.barang?.kode ?? '');
    nama = TextEditingController(text: widget.barang?.nama ?? '');
    stok = TextEditingController(text: widget.barang?.stok.toString() ?? '0');
  }
  @override void dispose() { kode.dispose(); nama.dispose(); stok.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.barang == null ? 'Tambah Barang' : 'Edit Barang')),
    body: Form(key: formKey, child: ListView(padding: const EdgeInsets.all(16), children: [
      TextFormField(controller: kode, decoration: const InputDecoration(labelText: 'Kode'),
        validator: (v) => v == null || v.trim().isEmpty ? 'Kode wajib diisi' : null),
      TextFormField(controller: nama, decoration: const InputDecoration(labelText: 'Nama'),
        validator: (v) => v == null || v.trim().isEmpty ? 'Nama wajib diisi' : null),
      TextFormField(controller: stok, decoration: const InputDecoration(labelText: 'Stok'),
        keyboardType: TextInputType.number,
        validator: (v) => int.tryParse(v ?? '') == null || int.parse(v!) < 0 ? 'Stok harus bilangan bulat >= 0' : null),
      const SizedBox(height: 20),
      FilledButton(onPressed: () {
        if (!formKey.currentState!.validate()) return;
        Navigator.pop(context, {'kode': kode.text.trim(), 'nama': nama.text.trim(), 'stok': int.parse(stok.text)});
      }, child: const Text('Simpan')),
    ])),
  );
}
