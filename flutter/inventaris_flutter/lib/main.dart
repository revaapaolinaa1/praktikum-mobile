
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

void main() {
  runApp(const InventarisApp());
}

// ============================================================
// KONFIGURASI API
// ============================================================

const apiUrl = 'http://127.0.0.1:8000/barang.php';
const mahasiswaApiUrl = 'http://127.0.0.1:8000/mahasiswa.php';
const serverUrl = 'http://127.0.0.1:8000/';

// ============================================================
// APLIKASI UTAMA
// ============================================================

class InventarisApp extends StatelessWidget {
  const InventarisApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Inventaris dan Data Mahasiswa',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue,
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black87,
          elevation: 0,
        ),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int halamanAktif = 0;

  final List<Widget> halaman = const [
    BarangPage(),
    MahasiswaPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: halamanAktif,
        children: halaman,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: halamanAktif,
        onDestinationSelected: (index) {
          setState(() {
            halamanAktif = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: 'Inventaris',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Mahasiswa',
          ),
        ],
      ),
    );
  }
}

// ============================================================
// MODEL BARANG
// ============================================================

class Barang {
  final int id;
  final String kode;
  final String nama;
  final int stok;

  const Barang({
    required this.id,
    required this.kode,
    required this.nama,
    required this.stok,
  });

  factory Barang.fromJson(Map<String, dynamic> json) {
    return Barang(
      id: (json['id'] as num).toInt(),
      kode: json['kode'] as String,
      nama: json['nama'] as String,
      stok: (json['stok'] as num).toInt(),
    );
  }
}

// ============================================================
// API BARANG
// ============================================================

class BarangApi {
  final http.Client client;

  BarangApi(this.client);

  Future<dynamic> request(
    String method, {
    int? id,
    Map<String, dynamic>? body,
  }) async {
    final uri = Uri.parse(apiUrl).replace(
      queryParameters: id == null ? null : {'id': '$id'},
    );

    late http.Response response;

    try {
      final request = http.Request(method, uri)
        ..headers['Content-Type'] = 'application/json'
        ..body = body == null ? '' : jsonEncode(body);

      response = await client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      throw Exception('Tidak dapat menghubungi server: $e');
    }

    dynamic data;

    if (response.body.isNotEmpty) {
      try {
        data = jsonDecode(response.body);
      } catch (_) {
        throw Exception('Respons server bukan JSON yang valid');
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final pesan = data is Map ? data['error']?.toString() : null;
      throw Exception(
        'HTTP ${response.statusCode}: ${pesan ?? 'Permintaan gagal'}',
      );
    }

    return data;
  }

  Future<List<Barang>> semua() async {
    final data = await request('GET');

    if (data is! List) {
      throw Exception('Format daftar barang tidak sesuai');
    }

    return data
        .map((item) => Barang.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> tambah(String kode, String nama, int stok) async {
    await request(
      'POST',
      body: {
        'kode': kode,
        'nama': nama,
        'stok': stok,
      },
    );
  }

  Future<void> ubah(
    Barang barang,
    String kode,
    String nama,
    int stok,
  ) async {
    await request(
      'PUT',
      id: barang.id,
      body: {
        'kode': kode,
        'nama': nama,
        'stok': stok,
      },
    );
  }

  Future<void> ubahStok(Barang barang, int stok) async {
    await request(
      'PATCH',
      id: barang.id,
      body: {'stok': stok},
    );
  }

  Future<void> hapus(Barang barang) async {
    await request('DELETE', id: barang.id);
  }
}

// ============================================================
// HALAMAN INVENTARIS BARANG
// ============================================================

class BarangPage extends StatefulWidget {
  const BarangPage({super.key});

  @override
  State<BarangPage> createState() => _BarangPageState();
}

class _BarangPageState extends State<BarangPage> {
  late final BarangApi api;

  List<Barang> daftar = [];
  bool loading = false;
  String? pesanError;

  @override
  void initState() {
    super.initState();
    api = BarangApi(http.Client());
    muat();
  }

  @override
  void dispose() {
    api.client.close();
    super.dispose();
  }

  Future<void> muat() async {
    setState(() {
      loading = true;
      pesanError = null;
    });

    try {
      final hasil = await api.semua();

      if (!mounted) return;

      setState(() {
        daftar = hasil;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        pesanError = '$e';
      });
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<void> aksi(Future<void> Function() fungsi) async {
    try {
      await fungsi();

      if (!mounted) return;

      await muat();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Berhasil'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Future<void> bukaForm({Barang? barang}) async {
    final hasil = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => BarangFormPage(barang: barang),
      ),
    );

    if (hasil == null || !mounted) return;

    await aksi(
      () => barang == null
          ? api.tambah(
              hasil['kode'] as String,
              hasil['nama'] as String,
              hasil['stok'] as int,
            )
          : api.ubah(
              barang,
              hasil['kode'] as String,
              hasil['nama'] as String,
              hasil['stok'] as int,
            ),
    );
  }

  Future<void> tambahSatuStok(Barang barang) async {
    await aksi(() => api.ubahStok(barang, barang.stok + 1));
  }

  Future<void> konfirmasiHapus(Barang barang) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus barang?'),
        content: Text('Hapus ${barang.nama}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (setuju == true) {
      await aksi(() => api.hapus(barang));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventaris Laboratorium'),
        actions: [
          IconButton(
            onPressed: loading ? null : muat,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.inventory_2_outlined),
                SizedBox(width: 8),
                Text('Data dari PHP + MySQL'),
              ],
            ),
          ),
          if (loading) const LinearProgressIndicator(),
          if (pesanError != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                pesanError!,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          Expanded(
            child: daftar.isEmpty
                ? Center(
                    child: Text(
                      loading
                          ? 'Memuat data...'
                          : 'Belum ada data barang',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: daftar.length,
                    itemBuilder: (context, index) {
                      final b = daftar[index];

                      return Card(
                        child: ListTile(
                          title: Text(
                            b.nama,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '${b.kode} | Stok: ${b.stok}',
                          ),
                          trailing: Wrap(
                            spacing: 1,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit),
                                onPressed: () => bukaForm(barang: b),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () => tambahSatuStok(b),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => konfirmasiHapus(b),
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
      floatingActionButton: FloatingActionButton(
        onPressed: () => bukaForm(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

// ============================================================
// FORM BARANG
// ============================================================

class BarangFormPage extends StatefulWidget {
  final Barang? barang;

  const BarangFormPage({super.key, this.barang});

  @override
  State<BarangFormPage> createState() => _BarangFormPageState();
}

class _BarangFormPageState extends State<BarangFormPage> {
  final formKey = GlobalKey<FormState>();

  late final TextEditingController kode;
  late final TextEditingController nama;
  late final TextEditingController stok;

  @override
  void initState() {
    super.initState();

    kode = TextEditingController(text: widget.barang?.kode ?? '');
    nama = TextEditingController(text: widget.barang?.nama ?? '');
    stok = TextEditingController(
      text: widget.barang?.stok.toString() ?? '0',
    );
  }

  @override
  void dispose() {
    kode.dispose();
    nama.dispose();
    stok.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.barang == null ? 'Tambah Barang' : 'Edit Barang',
        ),
      ),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: kode,
              decoration: const InputDecoration(labelText: 'Kode'),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Kode wajib diisi'
                  : null,
            ),
            TextFormField(
              controller: nama,
              decoration: const InputDecoration(labelText: 'Nama'),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Nama wajib diisi'
                  : null,
            ),
            TextFormField(
              controller: stok,
              decoration: const InputDecoration(labelText: 'Stok'),
              keyboardType: TextInputType.number,
              validator: (v) {
                final nilai = int.tryParse(v ?? '');
                return nilai == null || nilai < 0
                    ? 'Stok harus bilangan bulat >= 0'
                    : null;
              },
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;

                Navigator.pop(
                  context,
                  {
                    'kode': kode.text.trim(),
                    'nama': nama.text.trim(),
                    'stok': int.parse(stok.text),
                  },
                );
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// MODEL MAHASISWA
// ============================================================

class Mahasiswa {
  final int id;
  final String nim;
  final String nama;
  final String prodi;
  final String fakultas;
  final int angkatan;
  final String? foto;

  const Mahasiswa({
    required this.id,
    required this.nim,
    required this.nama,
    required this.prodi,
    required this.fakultas,
    required this.angkatan,
    this.foto,
  });

  factory Mahasiswa.fromJson(Map<String, dynamic> json) {
    return Mahasiswa(
      id: (json['id'] as num).toInt(),
      nim: json['nim'].toString(),
      nama: json['nama'].toString(),
      prodi: json['prodi'].toString(),
      fakultas: json['fakultas'].toString(),
      angkatan: int.parse(json['angkatan'].toString()),
      foto: json['foto']?.toString(),
    );
  }

  String? get fotoUrl {
    if (foto == null || foto!.isEmpty) return null;
    return '$serverUrl$foto';
  }
}

// ============================================================
// API MAHASISWA - CRUD DAN UPLOAD FOTO
// ============================================================

class MahasiswaApi {
  final http.Client client;

  MahasiswaApi(this.client);

  Future<List<Mahasiswa>> semua() async {
    final response = await client
        .get(Uri.parse(mahasiswaApiUrl))
        .timeout(const Duration(seconds: 10));

    final data = _bacaRespons(response);

    if (data is! List) {
      throw Exception('Format data mahasiswa tidak sesuai');
    }

    return data
        .map((item) => Mahasiswa.fromJson(
              item as Map<String, dynamic>,
            ))
        .toList();
  }

  Future<void> simpan({
    Mahasiswa? mahasiswa,
    required String nim,
    required String nama,
    required String prodi,
    required String fakultas,
    required String angkatan,
    XFile? foto,
  }) async {
    final uri = Uri.parse(mahasiswaApiUrl).replace(
      queryParameters: mahasiswa == null
          ? null
          : {'id': mahasiswa.id.toString()},
    );

    final request = http.MultipartRequest('POST', uri);

    if (mahasiswa != null) {
      request.fields['_method'] = 'PUT';
    }

    request.fields.addAll({
      'nim': nim,
      'nama': nama,
      'prodi': prodi,
      'fakultas': fakultas,
      'angkatan': angkatan,
    });

    if (foto != null) {
      final bytes = await foto.readAsBytes();

      request.files.add(
        http.MultipartFile.fromBytes(
          'foto',
          bytes,
          filename: foto.name,
        ),
      );
    }

    final streamedResponse = await client
        .send(request)
        .timeout(const Duration(seconds: 30));

    final response = await http.Response.fromStream(streamedResponse);

    _bacaRespons(response);
  }

  Future<void> hapus(Mahasiswa mahasiswa) async {
    final uri = Uri.parse(mahasiswaApiUrl).replace(
      queryParameters: {'id': mahasiswa.id.toString()},
    );

    final response = await client
        .delete(uri)
        .timeout(const Duration(seconds: 15));

    _bacaRespons(response);
  }

  dynamic _bacaRespons(http.Response response) {
    dynamic data;

    if (response.body.isNotEmpty) {
      try {
        data = jsonDecode(response.body);
      } catch (_) {
        throw Exception('Respons server bukan JSON yang valid');
      }
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final pesan = data is Map
          ? data['error']?.toString()
          : null;

      throw Exception(
        'HTTP ${response.statusCode}: ${pesan ?? 'Permintaan gagal'}',
      );
    }

    return data;
  }
}

// ============================================================
// HALAMAN DAFTAR MAHASISWA
// ============================================================

class MahasiswaPage extends StatefulWidget {
  const MahasiswaPage({super.key});

  @override
  State<MahasiswaPage> createState() => _MahasiswaPageState();
}

class _MahasiswaPageState extends State<MahasiswaPage> {
  late final MahasiswaApi api;

  List<Mahasiswa> daftar = [];
  bool loading = false;
  String? pesanError;

  @override
  void initState() {
    super.initState();
    api = MahasiswaApi(http.Client());
    muatMahasiswa();
  }

  @override
  void dispose() {
    api.client.close();
    super.dispose();
  }

  Future<void> muatMahasiswa() async {
    setState(() {
      loading = true;
      pesanError = null;
    });

    try {
      final hasil = await api.semua();

      if (!mounted) return;

      setState(() {
        daftar = hasil;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        pesanError = '$e';
      });
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  Future<void> bukaForm({Mahasiswa? mahasiswa}) async {
    final berhasil = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => MahasiswaFormPage(
          mahasiswa: mahasiswa,
        ),
      ),
    );

    if (berhasil == true && mounted) {
      await muatMahasiswa();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mahasiswa == null
                ? 'Mahasiswa berhasil ditambahkan'
                : 'Data mahasiswa berhasil diperbarui',
          ),
        ),
      );
    }
  }

  Future<void> konfirmasiHapus(Mahasiswa mahasiswa) async {
    final setuju = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus mahasiswa?'),
        content: Text(
          'Apakah kamu yakin ingin menghapus ${mahasiswa.nama}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (setuju != true) return;

    try {
      await api.hapus(mahasiswa);
      await muatMahasiswa();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mahasiswa berhasil dihapus'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  Widget fotoMahasiswa(Mahasiswa mahasiswa) {
    final url = mahasiswa.fotoUrl;

    return CircleAvatar(
      radius: 30,
      backgroundColor: Colors.blue.shade100,
      backgroundImage: url == null ? null : NetworkImage(url),
      child: url == null
          ? const Icon(Icons.person, size: 32, color: Colors.blue)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Data Mahasiswa'),
        actions: [
          IconButton(
            onPressed: loading ? null : muatMahasiswa,
            icon: const Icon(Icons.refresh),
            tooltip: 'Muat ulang',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.people, color: Colors.blue),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Daftar Mahasiswa',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${daftar.length} Mahasiswa',
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
          if (loading) const LinearProgressIndicator(),
          if (pesanError != null)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                pesanError!,
                style: const TextStyle(color: Colors.red),
              ),
            ),
          Expanded(
            child: daftar.isEmpty
                ? Center(
                    child: Text(
                      loading
                          ? 'Memuat data mahasiswa...'
                          : 'Belum ada data mahasiswa',
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    itemCount: daftar.length,
                    itemBuilder: (context, index) {
                      final mahasiswa = daftar[index];

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(8),
                            leading: fotoMahasiswa(mahasiswa),
                            title: Text(
                              mahasiswa.nama,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                'NIM: ${mahasiswa.nim}\n'
                                'Prodi: ${mahasiswa.prodi}\n'
                                'Fakultas: ${mahasiswa.fakultas}\n'
                                'Angkatan: ${mahasiswa.angkatan}',
                              ),
                            ),
                            isThreeLine: true,
                            trailing: PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'edit') {
                                  bukaForm(mahasiswa: mahasiswa);
                                } else if (value == 'hapus') {
                                  konfirmasiHapus(mahasiswa);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Row(
                                    children: [
                                      Icon(Icons.edit_outlined),
                                      SizedBox(width: 8),
                                      Text('Edit'),
                                    ],
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'hapus',
                                  child: Row(
                                    children: [
                                      Icon(Icons.delete_outline),
                                      SizedBox(width: 8),
                                      Text('Hapus'),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => bukaForm(),
        icon: const Icon(Icons.person_add),
        label: const Text('Tambah Mahasiswa'),
      ),
    );
  }
}

// ============================================================
// FORM TAMBAH DAN EDIT MAHASISWA + UPLOAD FOTO
// ============================================================

class MahasiswaFormPage extends StatefulWidget {
  final Mahasiswa? mahasiswa;

  const MahasiswaFormPage({
    super.key,
    this.mahasiswa,
  });

  @override
  State<MahasiswaFormPage> createState() => _MahasiswaFormPageState();
}

class _MahasiswaFormPageState extends State<MahasiswaFormPage> {
  final formKey = GlobalKey<FormState>();
  final ImagePicker picker = ImagePicker();

  late final TextEditingController nim;
  late final TextEditingController nama;
  late final TextEditingController prodi;
  late final TextEditingController fakultas;
  late final TextEditingController angkatan;

  XFile? fotoBaru;
  Uint8List? fotoBytes;

  bool menyimpan = false;

  @override
  void initState() {
    super.initState();

    final m = widget.mahasiswa;

    nim = TextEditingController(text: m?.nim ?? '');
    nama = TextEditingController(text: m?.nama ?? '');
    prodi = TextEditingController(text: m?.prodi ?? '');
    fakultas = TextEditingController(text: m?.fakultas ?? '');
    angkatan = TextEditingController(
      text: m?.angkatan.toString() ?? DateTime.now().year.toString(),
    );
  }

  @override
  void dispose() {
    nim.dispose();
    nama.dispose();
    prodi.dispose();
    fakultas.dispose();
    angkatan.dispose();
    super.dispose();
  }

  Future<void> pilihFoto() async {
    try {
      final XFile? hasil = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );

      if (hasil == null) return;

      final bytes = await hasil.readAsBytes();

      if (!mounted) return;

      if (bytes.length > 5 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ukuran foto maksimal 5 MB'),
          ),
        );
        return;
      }

      setState(() {
        fotoBaru = hasil;
        fotoBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memilih foto: $e')),
      );
    }
  }

  Future<void> simpanData() async {
    if (!formKey.currentState!.validate()) return;

    setState(() {
      menyimpan = true;
    });

    final client = http.Client();

    try {
      final api = MahasiswaApi(client);

      await api.simpan(
        mahasiswa: widget.mahasiswa,
        nim: nim.text.trim(),
        nama: nama.text.trim(),
        prodi: prodi.text.trim(),
        fakultas: fakultas.text.trim(),
        angkatan: angkatan.text.trim(),
        foto: fotoBaru,
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      client.close();

      if (mounted) {
        setState(() {
          menyimpan = false;
        });
      }
    }
  }

  Widget tampilanFoto() {
    if (fotoBytes != null) {
      return CircleAvatar(
        radius: 55,
        backgroundImage: MemoryImage(fotoBytes!),
      );
    }

    final fotoLama = widget.mahasiswa?.fotoUrl;

    if (fotoLama != null) {
      return CircleAvatar(
        radius: 55,
        backgroundImage: NetworkImage(fotoLama),
      );
    }

    return const CircleAvatar(
      radius: 55,
      backgroundColor: Color(0xFFE3EDFA),
      child: Icon(
        Icons.person,
        size: 55,
        color: Colors.blue,
      ),
    );
  }

  Widget field({
    required String label,
    required TextEditingController controller,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          filled: true,
          fillColor: Colors.white,
        ),
        validator: validator ??
            (value) => value == null || value.trim().isEmpty
                ? '$label wajib diisi'
                : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sedangEdit = widget.mahasiswa != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          sedangEdit ? 'Edit Mahasiswa' : 'Tambah Mahasiswa',
        ),
      ),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: Column(
                children: [
                  tampilanFoto(),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: menyimpan ? null : pilihFoto,
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Pilih Foto Profil'),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Format JPG, PNG, atau WEBP. Maksimal 5 MB.',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            const Text(
              'Informasi Mahasiswa',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 16),

            field(
              label: 'NIM',
              controller: nim,
              keyboardType: TextInputType.text,
            ),

            field(
              label: 'Nama Lengkap',
              controller: nama,
            ),

            field(
              label: 'Program Studi',
              controller: prodi,
            ),

            field(
              label: 'Fakultas',
              controller: fakultas,
            ),

            field(
              label: 'Angkatan',
              controller: angkatan,
              keyboardType: TextInputType.number,
              validator: (value) {
                final tahun = int.tryParse(value ?? '');

                if (tahun == null ||
                    tahun < 1901 ||
                    tahun > DateTime.now().year + 1) {
                  return 'Angkatan tidak valid';
                }

                return null;
              },
            ),

            const SizedBox(height: 12),

            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: menyimpan ? null : simpanData,
                icon: menyimpan
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(
                  menyimpan ? 'Menyimpan...' : 'Simpan Data Mahasiswa',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
