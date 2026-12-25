# DockSafe DB

Generator satu halaman untuk membuat, mem-backup, dan me-restore database PostgreSQL dan SQL Server pada Windows, dengan atau tanpa Docker.

## Fitur

- Tampilan dan file hasil generator dalam Bahasa Indonesia atau English
- Mode terang dan gelap, mengikuti pengaturan Windows atau dipilih di halaman
- Membuat container lewat file `.bat` atau `docker-compose.yml`
- Menjalankan hasil publish aplikasi .NET (Kestrel) di Docker, atau langsung di Windows tanpa Docker
- Memasang domain untuk aplikasi .NET, dengan HTTPS otomatis (Caddy) atau Cloudflare Tunnel
- Memasang rilis aplikasi .NET dari GitHub Releases ke IIS, tanpa source code di server
- Backup database dan Docker volume, dengan jadwal Task Scheduler, bisa beberapa kali sehari
- Backup terjadwal tanpa Docker: PostgreSQL di Windows, server lain, atau cloud, dan SQL Server di PC yang sama
- Restore dengan konfirmasi dan backup pengaman otomatis
- Backup lama hanya dihapus jika backup baru berhasil

## Kebutuhan

- Windows dengan Docker Desktop
- Khusus backup tanpa Docker: PostgreSQL Command Line Tools (versi sama atau lebih baru dari server) atau `sqlcmd`, tanpa Docker
- Khusus menu Pasang Rilis: IIS dengan ASP.NET Core Hosting Bundle, tanpa Docker
- Khusus aplikasi .NET tanpa Docker: ASP.NET Core Runtime x64 sesuai versi aplikasi
- Browser untuk membuka `docksafe-db.html`

## Cara pakai

1. Unduh `docksafe-db.html` dan buka di browser.
2. Isi form, lalu unduh `docksafe-backup.bat` dan `docksafe-backup.env`. Simpan keduanya di folder yang sama.
3. Klik dua kali `docksafe-backup.bat` untuk mencoba backup.
4. Pasang jadwal dari CMD yang dibuka dengan **Run as administrator**:

   ```bat
   docksafe-backup.bat install
   ```

Untuk database yang tidak di Docker, pilih **Tanpa Docker** di bagian Lokasi database. Hasilnya `docksafe-backup-windows.bat` dan `docksafe-backup-windows.env`, dengan cara pakai yang sama. Jadwalnya jalan sebagai SYSTEM, jadi tetap jalan walau tidak ada yang login ke Windows.

Panduan restore ada di [docksafe-readme-restore.txt](docksafe-readme-restore.txt).

## Keamanan

Password aplikasi .NET disimpan di `app-*.env`. Password backup disimpan di `docksafe-backup.env`, terpisah dari script. File `create-*.bat` dan `docker-compose.yml` hasil generator masih memuat password. Semuanya teks biasa, jadi jangan unggah file-file itu ke repositori atau folder yang tersinkron ke cloud.
