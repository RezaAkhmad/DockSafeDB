DockSafe DB - Panduan Restore

Cara pakai (dari CMD, di folder script):

bat
docksafe-backup.bat restore
docksafe-backup.bat restore postgres_express_db_20261106_020000.dump
docksafe-backup.bat restore postgres_express_db_20261106_020000.dump express_db_test
Tanpa nama file, script menampilkan daftar file backup, yang terbaru di atas.
Dengan nama file saja, script me-restore ke database asal. Nama database diambil dari nama file.
Kalau nama tujuan ditulis di belakang, isi backup di-restore ke database tersebut. Cara ini cocok untuk mengecek isi backup tanpa menyentuh database asli.

Nama file cukup ditulis kalau file-nya ada di folder backup. Kalau di tempat lain, pakai path lengkap.

Jenis file dikenali dari ekstensinya:

File	Proses restore
.dump	Database PostgreSQL dihapus, dibuat ulang, lalu diisi lewat pg_restore
.sql	Semua database PostgreSQL dijalankan ulang lewat psql
.bak	SQL Server: koneksi aktif diputus, lalu RESTORE ... WITH REPLACE dijalankan. Lokasi file data dan log otomatis disesuaikan dengan database tujuan, jadi restore ke nama database lain juga bisa.
.tar.gz	Container yang memakai volume di-stop, volume dikosongkan lalu diisi dari backup, kemudian container dijalankan lagi

Pengaman:

Sebelum apa pun ditimpa, script meminta Anda mengetik YA.
Data yang ada sekarang otomatis dibackup dulu ke file berawalan prerestore_. Kalau backup pengaman ini gagal, restore dibatalkan dan data lama tidak diubah.
Kalau hasil restore ternyata salah, kembalikan kondisi sebelumnya dengan docksafe-backup.bat restore prerestore_....
Ekstensi file harus cocok dengan DB_TYPE. Misalnya file .bak ditolak kalau konfigurasinya postgres.
Semua langkah tercatat di backup.log.

Tanpa Docker (docksafe-backup-windows.bat):

Perintahnya sama, tetapi hanya untuk file .dump dan .bak. Hentikan dulu aplikasi yang memakai database itu.
User dan hak akses database tidak ikut di dalam file backup.
