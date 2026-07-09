import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'main.dart'; // Untuk navigasi balik ke LoginScreen saat logout

class DashboardScreen extends StatefulWidget {
  final String token;

  const DashboardScreen({super.key, required this.token});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _formKey = GlobalKey<FormState>();

  // Kontroler Form Barang
  final TextEditingController _kodeController = TextEditingController();
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _hargaBeliController = TextEditingController();
  final TextEditingController _hargaJualController = TextEditingController();
  final TextEditingController _stokController = TextEditingController();

  // Variabel untuk menampung pilihan dropdown kategori
  String? _kategoriTerpilih;

  // Daftar Kategori yang diminta
  final List<String> _daftarKategori = [
    'Smartphone / HP',
    'Laptop & Komputer',
    'Aksesoris (Charger, casing, earphone, mouse)',
    'Komponen PC (RAM, Storage/SSD, VGA)',
    'Elektronik Rumah Tangga (Kipas angin, dispenser, rice cooker)',
  ];

  bool _isLoading = false;

  // Variabel profil user
  String _userName = "Loading...";
  String _userEmail = "Loading...";

  // Variabel Ringkasan Dashboard (Statistik)
  int _totalJenisBarang = 0;
  int _totalStokKeseluruhan = 0;
  double _totalNilaiAset = 0.0;
  bool _isSummaryLoading = true;

  // Variabel untuk menampung List Data Barang
  List<dynamic> _listBarang = [];
  bool _isBarangLoading = true;

  // Index halaman: 0 = Dashboard, 1 = Data Barang, 2 = Tambah Data Barang, 3 = Profil
  int _halamanAktif = 0;

  @override
  void initState() {
    super.initState();
    _ambilProfil();
    _ambilRingkasanDashboard();
    _ambilSemuaBarang();
  }

  // FUNGSI BANTU: ubah data dari API (bisa String atau num) jadi double dengan aman.
  // Laravel sering mengirim kolom "decimal" sebagai String (mis. "2500000.00"),
  // jadi kita tidak bisa langsung panggil .toDouble() pada data itu.
  double _keDouble(dynamic nilai) {
    if (nilai == null) return 0.0;
    if (nilai is num) return nilai.toDouble();
    return double.tryParse(nilai.toString()) ?? 0.0;
  }

  // FUNGSI BANTU: ubah data dari API (bisa String atau num) jadi int dengan aman.
  int _keInt(dynamic nilai) {
    if (nilai == null) return 0;
    if (nilai is int) return nilai;
    if (nilai is num) return nilai.toInt();
    return int.tryParse(nilai.toString()) ?? 0;
  }

  // 1. API AMBIL PROFIL USER (/me)
  Future<void> _ambilProfil() async {
    final String url = 'http://127.0.0.1:8000/api/me';
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _userName = data['name'];
          _userEmail = data['email'];
        });
      }
    } catch (e) {
      setState(() {
        _userName = "Gagal memuat";
      });
    }
  }

  // 2. API AMBIL DATA RINGKASAN DASHBOARD (/dashboard-summary)
  Future<void> _ambilRingkasanDashboard() async {
    setState(() {
      _isSummaryLoading = true;
    });
    final String url = 'http://127.0.0.1:8000/api/dashboard-summary';
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _totalJenisBarang = _keInt(data['total_jenis']);
          _totalStokKeseluruhan = _keInt(data['total_stok']);
          _totalNilaiAset = _keDouble(data['total_aset']);
        });
      }
    } catch (e) {
      debugPrint("Gagal mengambil ringkasan: $e");
    } finally {
      setState(() {
        _isSummaryLoading = false;
      });
    }
  }

  // 3. API AMBIL SEMUA DATA BARANG (GET /barang)
  Future<void> _ambilSemuaBarang() async {
    setState(() {
      _isBarangLoading = true;
    });
    final String url = 'http://127.0.0.1:8000/api/barang';
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
      );

      if (response.statusCode == 200) {
        setState(() {
          _listBarang = jsonDecode(response.body);
        });
      }
    } catch (e) {
      debugPrint("Gagal mengambil data barang: $e");
    } finally {
      setState(() {
        _isBarangLoading = false;
      });
    }
  }

  // 4. API SIMPAN DATA BARANG (POST /barang)
  Future<void> _simpanBarang() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });
    final String url = 'http://127.0.0.1:8000/api/barang';

    try {
      // Bersihkan titik ribuan sebelum di-parse ke double,
      // supaya "2.500.000" tidak error saat double.parse()
      final String hargaBeliBersih =
          _hargaBeliController.text.replaceAll('.', '');
      final String hargaJualBersih =
          _hargaJualController.text.replaceAll('.', '');

      final response = await http.post(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
        body: jsonEncode({
          'kode_barang': _kodeController.text,
          'nama_barang': _namaController.text,
          'harga_beli': double.parse(hargaBeliBersih),
          'harga_jual': double.parse(hargaJualBersih),
          'kategori':
              _kategoriTerpilih, // Menggunakan isi dari dropdown kategori terpilih
          'stok': int.parse(_stokController.text),
        }),
      );

      if (response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data Barang Berhasil Disimpan!')),
        );

        // Reset isi form inputan dan dropdown
        _formKey.currentState!.reset();
        _kodeController.clear();
        _namaController.clear();
        _hargaBeliController.clear();
        _hargaJualController.clear();
        _stokController.clear();
        setState(() {
          _kategoriTerpilih = null;
        });

        await _ambilSemuaBarang();
        await _ambilRingkasanDashboard();

        // Pindahkan halaman langsung ke tabel 'Data Barang'
        setState(() {
          _halamanAktif = 1;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal menyimpan data barang!')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 5. API LOGOUT (/logout)
  Future<void> _logout() async {
    final String url = 'http://127.0.0.1:8000/api/logout';
    try {
      await http.post(
        Uri.parse(url),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer ${widget.token}',
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Logout Berhasil!')));
        Navigator.pushReplacement(context,
            MaterialPageRoute(builder: (context) => const LoginScreen()));
      }
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Logout Error: $e')));
    }
  }

  // Format ke mata uang Rupiah ringkas
  String _formatRupiah(double nilai) {
    return 'Rp ${nilai.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}';
  }

  // Widget Kartu Statistik
  Widget _buatKartuStatistik(
      {required String judul,
      required String nilai,
      required IconData ikon,
      required Color warna}) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: warna.withOpacity(0.15),
              child: Icon(ikon, size: 30, color: warna),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(judul,
                      style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black54,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(nilai,
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // FUNGSI UNTUK MEMILIH TAMPILAN KONTEN UTAMA DI LAYAR
  Widget _tampilkanKonten() {
    if (_halamanAktif == 0) {
      // 0. TAMPILAN DASHBOARD UTAMA
      return _isSummaryLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Selamat Datang, $_userName!',
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.deepPurple)),
                  const SizedBox(height: 5),
                  const Text('Berikut adalah ringkasan data barang saat ini:',
                      style: TextStyle(color: Colors.grey, fontSize: 14)),
                  const SizedBox(height: 20),
                  _buatKartuStatistik(
                      judul: 'Total Jenis Barang',
                      nilai: '$_totalJenisBarang Barang',
                      ikon: Icons.category,
                      warna: Colors.blue),
                  const SizedBox(height: 12),
                  _buatKartuStatistik(
                      judul: 'Total Stok Keseluruhan',
                      nilai: '$_totalStokKeseluruhan Pcs',
                      ikon: Icons.inventory_2,
                      warna: Colors.orange),
                  const SizedBox(height: 12),
                  _buatKartuStatistik(
                      judul: 'Total Nilai Aset / Modal',
                      nilai: _formatRupiah(_totalNilaiAset),
                      ikon: Icons.monetization_on,
                      warna: Colors.green),
                ],
              ),
            );
    } else if (_halamanAktif == 1) {
      // 1. TAMPILAN HALAMAN DATA BARANG (TABEL DAFTAR BARANG)
      return _isBarangLoading
          ? const Center(child: CircularProgressIndicator())
          : _listBarang.isEmpty
              ? const Center(
                  child: Text('Belum ada data barang di database.',
                      style: TextStyle(color: Colors.grey)))
              : SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Theme(
                      data: Theme.of(context)
                          .copyWith(dividerColor: Colors.grey.shade300),
                      child: DataTable(
                        headingRowColor:
                            WidgetStateProperty.all(Colors.deepPurple.shade50),
                        columns: const [
                          DataColumn(
                              label: Text('Kode',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.deepPurple))),
                          DataColumn(
                              label: Text('Nama Barang',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.deepPurple))),
                          DataColumn(
                              label: Text('Kategori',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.deepPurple))),
                          DataColumn(
                              label: Text('Stok',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.deepPurple))),
                          DataColumn(
                              label: Text('Harga Beli',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.deepPurple))),
                          DataColumn(
                              label: Text('Harga Jual',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.deepPurple))),
                        ],
                        rows: _listBarang.map((barang) {
                          return DataRow(cells: [
                            DataCell(
                                Text(barang['kode_barang']?.toString() ?? '-')),
                            DataCell(
                                Text(barang['nama_barang']?.toString() ?? '-')),
                            DataCell(
                                Text(barang['kategori']?.toString() ?? '-')),
                            DataCell(Text('${_keInt(barang['stok'])} pcs')),
                            DataCell(Text(_formatRupiah(
                                _keDouble(barang['harga_beli'])))),
                            DataCell(Text(_formatRupiah(
                                _keDouble(barang['harga_jual'])))),
                          ]);
                        }).toList(),
                      ),
                    ),
                  ),
                );
    } else if (_halamanAktif == 2) {
      // 2. TAMPILAN FORM TAMBAH BARANG
      return Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Form Tambah Data Barang',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.deepPurple)),
              const SizedBox(height: 15),
              TextFormField(
                  controller: _kodeController,
                  decoration: const InputDecoration(
                      labelText: 'Kode Barang', border: OutlineInputBorder()),
                  validator: (v) => v!.isEmpty ? 'Wajib diisi' : null),
              const SizedBox(height: 10),
              TextFormField(
                  controller: _namaController,
                  decoration: const InputDecoration(
                      labelText: 'Nama Barang', border: OutlineInputBorder()),
                  validator: (v) => v!.isEmpty ? 'Wajib diisi' : null),
              const SizedBox(height: 10),
              TextFormField(
                  controller: _hargaBeliController,
                  decoration: const InputDecoration(
                      labelText: 'Harga Beli (contoh: 2500000)',
                      border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => v!.isEmpty ? 'Wajib diisi' : null),
              const SizedBox(height: 10),
              TextFormField(
                  controller: _hargaJualController,
                  decoration: const InputDecoration(
                      labelText: 'Harga Jual (contoh: 2800000)',
                      border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => v!.isEmpty ? 'Wajib diisi' : null),
              const SizedBox(height: 10),

              // DIUBAH JADI DROPDOWN BUTTON FORM FIELD
              DropdownButtonFormField<String>(
                value: _kategoriTerpilih,
                decoration: const InputDecoration(
                  labelText: 'Kategori',
                  border: OutlineInputBorder(),
                ),
                items: _daftarKategori.map((String kategori) {
                  return DropdownMenuItem<String>(
                    value: kategori,
                    child: Text(kategori, style: const TextStyle(fontSize: 14)),
                  );
                }).toList(),
                onChanged: (String? nilaiBaru) {
                  setState(() {
                    _kategoriTerpilih = nilaiBaru;
                  });
                },
                validator: (v) =>
                    v == null ? 'Silakan pilih kategori barang' : null,
              ),

              const SizedBox(height: 10),
              TextFormField(
                  controller: _stokController,
                  decoration: const InputDecoration(
                      labelText: 'Stok', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  validator: (v) => v!.isEmpty ? 'Wajib diisi' : null),
              const SizedBox(height: 25),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _simpanBarang,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepPurple,
                      foregroundColor: Colors.white),
                  child: _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('SIMPAN DATA',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              )
            ],
          ),
        ),
      );
    } else {
      // 3. TAMPILAN HALAMAN PROFIL DETAIL
      return Center(
        child: SizedBox(
          width: 320,
          child: Card(
            elevation: 6,
            clipBehavior: Clip.antiAlias,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                        height: 100,
                        width: double.infinity,
                        color: Colors.deepPurple),
                    Positioned(
                      top: 45,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withOpacity(0.15),
                                blurRadius: 6)
                          ],
                        ),
                        child: const CircleAvatar(
                          radius: 45,
                          backgroundColor: Color(0xFFE0E0E0),
                          child:
                              Icon(Icons.person, size: 55, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 60),
                Container(
                  width: double.infinity,
                  color: const Color(0xFFF5F5F5),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text('Nama : ',
                              style: TextStyle(
                                  fontSize: 16, color: Colors.black54)),
                          Text(_userName,
                              style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Text('Email  : ',
                              style: TextStyle(
                                  fontSize: 16, color: Colors.black54)),
                          Text(_userEmail,
                              style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
  }

  String _ambilJudulAppBar() {
    if (_halamanAktif == 0) return 'Dashboard';
    if (_halamanAktif == 1) return 'Data Barang';
    if (_halamanAktif == 2) return 'Tambah Data Barang';
    return 'Profil Pengguna';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_ambilJudulAppBar()),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      drawer: Drawer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            UserAccountsDrawerHeader(
              decoration: const BoxDecoration(color: Colors.deepPurple),
              currentAccountPicture: const CircleAvatar(
                backgroundColor: Colors.white,
                child: Icon(Icons.person, size: 50, color: Colors.deepPurple),
              ),
              accountName: Text(_userName,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              accountEmail: Text(_userEmail),
            ),
            ListTile(
              selected: _halamanAktif == 0,
              leading: const Icon(Icons.dashboard),
              title: const Text('Dashboard'),
              onTap: () {
                setState(() {
                  _halamanAktif = 0;
                });
                _ambilRingkasanDashboard();
                Navigator.pop(context);
              },
            ),
            const Divider(),
            const Padding(
              padding: EdgeInsets.only(left: 16.0, top: 10.0, bottom: 5.0),
              child: Text(
                'DAFTAR MENU',
                style: TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2),
              ),
            ),
            ListTile(
              selected: _halamanAktif == 1,
              leading: const Icon(Icons.view_list),
              title: const Text('Data Barang'),
              onTap: () {
                setState(() {
                  _halamanAktif = 1;
                });
                _ambilSemuaBarang();
                Navigator.pop(context);
              },
            ),
            ListTile(
              selected: _halamanAktif == 2,
              leading: const Icon(Icons.add_box),
              title: const Text('Tambah Data Barang'),
              onTap: () {
                setState(() {
                  _halamanAktif = 2;
                });
                Navigator.pop(context);
              },
            ),
            ListTile(
              selected: _halamanAktif == 3,
              leading: const Icon(Icons.account_circle),
              title: const Text('Profil'),
              onTap: () {
                setState(() {
                  _halamanAktif = 3;
                });
                Navigator.pop(context);
              },
            ),
            const Spacer(),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Logout',
                  style: TextStyle(
                      color: Colors.red, fontWeight: FontWeight.bold)),
              onTap: _logout,
            ),
            const SizedBox(height: 15),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: _tampilkanKonten(),
      ),
    );
  }
}
