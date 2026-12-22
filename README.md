# DockSafe DB

Generator satu halaman untuk membuat, mem-backup, dan me-restore database PostgreSQL dan SQL Server di Docker pada Windows.

## Fitur

- Membuat container lewat file `.bat` atau `docker-compose.yml`
- Backup database dan Docker volume, dengan jadwal Task Scheduler
- Restore dengan konfirmasi dan backup pengaman otomatis
- Backup lama hanya dihapus jika backup baru berhasil

## Kebutuhan

- Windows dengan Docker Desktop
- Browser untuk membuka `docksafe-db.html`

## Cara pakai

1. Unduh `docksafe-db.html` dan buka di browser.
2. Isi form, lalu unduh `docksafe-backup.bat`.
3. Klik dua kali file itu untuk mencoba backup.
4. Pasang jadwal dari CMD yang dibuka dengan **Run as administrator**:

   ```bat
   docksafe-backup.bat install
   ```

Panduan restore ada di [docksafe-readme-restore.txt](docksafe-readme-restore.txt).

## Keamanan

File `.bat` dan `docker-compose.yml` hasil generator berisi password database sebagai teks biasa. Jangan unggah ke repositori atau folder yang tersinkron ke cloud.
