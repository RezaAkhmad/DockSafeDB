# DockSafe DB

Generator satu halaman untuk membuat, mem-backup, dan me-restore database PostgreSQL dan SQL Server di Docker pada Windows.

## Fitur

- Tampilan dan file hasil generator dalam Bahasa Indonesia atau English
- Membuat container lewat file `.bat` atau `docker-compose.yml`
- Backup database dan Docker volume, dengan jadwal Task Scheduler
- Restore dengan konfirmasi dan backup pengaman otomatis
- Backup lama hanya dihapus jika backup baru berhasil

## Kebutuhan

- Windows dengan Docker Desktop
- Browser untuk membuka `docksafe-db.html`

## Cara pakai

1. Unduh `docksafe-db.html` dan buka di browser.
2. Isi form, lalu unduh `docksafe-backup.bat` dan `docksafe-backup.env`. Simpan keduanya di folder yang sama.
3. Klik dua kali `docksafe-backup.bat` untuk mencoba backup.
4. Pasang jadwal dari CMD yang dibuka dengan **Run as administrator**:

   ```bat
   docksafe-backup.bat install
   ```

Panduan restore ada di [docksafe-readme-restore.txt](docksafe-readme-restore.txt).

## Keamanan

Password backup disimpan di `docksafe-backup.env`, terpisah dari script. File `create-*.bat` dan `docker-compose.yml` hasil generator masih memuat password. Semuanya teks biasa, jadi jangan unggah file-file itu ke repositori atau folder yang tersinkron ke cloud.
