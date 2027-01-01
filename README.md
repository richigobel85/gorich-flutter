# gorich-flutter
GoRich - Catat bersama (Flutter + SQLite Lokal Tanpa Server)

## Pengamanan data lokal

Sebelum memperbarui aplikasi, buat backup terenkripsi dan simpan sandinya. Tutup versi lama di semua tab atau perangkat. Perbarui kedua perangkat sebelum bergabung ke ruang baru.

1. Buat PIN atau sandi aplikasi minimal 8 karakter pada perangkat ini. Gunakan sandi panjang dan unik. Sandi lokal berbeda dari kode ruang dan sandi backup.
2. Simpan sandi di tempat aman. Tidak ada server untuk memulihkan sandi. Jangan menghapus data aplikasi jika terjadi kegagalan migrasi.
3. Hubungkan pasangan dengan kode lengkap melalui saluran pribadi. Kode ini berlaku terus, termasuk kode lama yang lebih pendek. Jangan memublikasikan tangkapan layar atau meninggalkan kode di papan klip. Kode baru menggunakan 16 byte acak dalam bentuk 32 digit heksadesimal.
4. Memasukkan kode hanya menyimpan pengaturan ruang. Periksa keberhasilan sinkronisasi setelah bertukar data. Jangan pilih hapus data lokal jika perangkat sudah memiliki transaksi yang diperlukan.

### Flutter

AccessGate membuka kunci database yang disimpan terenkripsi melalui flutter_secure_storage. Database SQLCipher memakai kunci acak. Saat aplikasi masuk ke status paused, layar dikunci dan layanan LAN dihentikan. Penguncian layar tidak menghapus seluruh memori proses.

Migrasi menyalin lima tabel dari gorich_v1.db ke database sementara. Aplikasi memeriksa integritas, profil dan jumlah baris sebelum mengganti nama salinan serta menghapus database lama. Jika proses terputus setelah penggantian nama, salinan lama mungkin masih ada. Jangan memasang versi lama di atas database baru.

Siaran undangan yang memuat PIN sudah dihapus. Penemuan perangkat masih memakai UDP dengan ID ruang dan metadata. POST /sync menggunakan HTTP dengan isi terenkripsi AES-GCM. Gunakan jaringan tepercaya. Kode ruang merupakan rahasia bersama, tanpa autentikasi perangkat terpisah.

Jalankan `flutter analyze` dan `flutter test`. Sebelum rilis, uji pembaruan dari versi lama dengan data contoh di perangkat Android, bandingkan seluruh tabel, coba sandi salah dan uji kembali sinkronisasi dua perangkat serta impor file setelah aplikasi kembali dari latar belakang.
