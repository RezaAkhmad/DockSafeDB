@echo off
setlocal EnableExtensions DisableDelayedExpansion

REM ==========================================================
REM  BACKUP + RESTORE OTOMATIS DOCKER (PostgreSQL / SQL Server + Volume)
REM
REM  Pemakaian:
REM    backup-docker.bat                         -> backup sekarang
REM    backup-docker.bat install                 -> daftarkan ke Task Scheduler
REM    backup-docker.bat uninstall               -> hapus dari Task Scheduler
REM    backup-docker.bat restore                 -> tampilkan daftar file backup
REM    backup-docker.bat restore FILE [TUJUAN]   -> restore file backup
REM    backup-docker.bat version                 -> tampilkan versi script
REM
REM  Restore mengenali jenis file dari ekstensinya:
REM    .dump   -> PostgreSQL per database (pg_restore)
REM    .sql    -> PostgreSQL semua database (psql)
REM    .bak    -> SQL Server
REM    .tar.gz -> Docker volume
REM  TUJUAN = nama database / volume. Jika kosong, diambil dari nama file.
REM  Sebelum menimpa, data yang ada dibackup dulu dengan awalan prerestore_
REM
REM  Generator : Backup dan Restore Docker v1.6.0
REM  Dibuat    : 2026-11-06 22:44:39 UTC+07:00
REM ==========================================================

REM ======================= KONFIGURASI ======================
REM Jenis database: postgres atau mssql
set "DB_TYPE=postgres"

REM Nama container (cek dengan: docker ps)
set "CONTAINER=postgres"

REM User dan password database
set "DB_USER=postgres"
set "DB_PASS=postgres"

REM Daftar database, pisahkan dengan spasi.
REM Kosongkan untuk backup SEMUA database:
REM   postgres : satu file .sql via pg_dumpall
REM   mssql    : satu file .bak per database user
set "DB_NAMES=express_db"

REM Khusus SQL Server: kompresi 1 = ya, 0 = tidak (Express wajib 0)
set "MSSQL_COMPRESSION=0"
REM Khusus SQL Server: lokasi sqlcmd di container, kosong = deteksi otomatis
set "MSSQL_SQLCMD="

REM Docker volume yang ikut di-backup, pisahkan spasi. Kosong = tidak ada.
set "VOLUMES="

REM Folder tujuan backup
set "BACKUP_DIR=D:\Backup\Docker"

REM Simpan backup berapa hari, yang lebih lama dihapus
set "RETENTION_DAYS=14"

REM Jadwal Task Scheduler (format HH:mm)
set "TASK_NAME=DockerAutoBackup"
set "TASK_TIME=02:00"
REM ==========================================================

set "SCRIPT_VERSION=1.6.0"
set "SCRIPT_CREATED=2026-11-06 22:44:39 UTC+07:00"
set "MSSQL_DIR=/var/opt/mssql/backup"
set "MSSQL_DATA_DIR=/var/opt/mssql/data"

for %%K in (CONTAINER DB_USER BACKUP_DIR RETENTION_DAYS TASK_NAME TASK_TIME) do (
    if not defined %%K (
        echo ERROR: %%K belum diisi di bagian KONFIGURASI.
        exit /b 1
    )
)

if /i not "%DB_TYPE%"=="postgres" if /i not "%DB_TYPE%"=="mssql" (
    echo ERROR: DB_TYPE harus postgres atau mssql, sekarang: %DB_TYPE%
    exit /b 1
)

if /i "%~1"=="version"   goto :version
if /i "%~1"=="install"   goto :install
if /i "%~1"=="uninstall" goto :uninstall
if /i "%~1"=="restore"   goto :restore


REM ========================= BACKUP =========================

:backup
call :init || exit /b 1
call :log "===== Mulai backup %TS% - %DB_TYPE% - container %CONTAINER% - script v%SCRIPT_VERSION% ====="
call :check_container || exit /b 1

if /i "%DB_TYPE%"=="mssql" (
    call :mssql_main
) else (
    call :pg_main
)

if not "%VOLUMES%"=="" (
    for %%V in (%VOLUMES%) do call :backup_volume %%V
)

call :log "Menghapus backup lebih lama dari %RETENTION_DAYS% hari..."
for %%P in (*.dump *.sql *.bak *.tar.gz) do (
    forfiles /p "%BACKUP_DIR%" /m %%P /d -%RETENTION_DAYS% /c "cmd /c del /q @path" >nul 2>&1
)

if "%ERR%"=="0" (
    call :log "===== Backup SELESAI tanpa error ====="
) else (
    call :log "===== Backup selesai DENGAN ERROR, cek log di atas ====="
)
exit /b %ERR%


REM ========================= RESTORE ========================

:restore
call :init || exit /b 1
if "%~2"=="" goto :restore_usage

set "RFILE="
if exist "%~2" set "RFILE=%~f2"
if not defined RFILE if exist "%BACKUP_DIR%\%~2" set "RFILE=%BACKUP_DIR%\%~2"
if defined RFILE goto :restore_found
call :log "ERROR: File backup tidak ditemukan: %~2"
exit /b 1

:restore_found
for %%F in ("%RFILE%") do (
    set "RDIR=%%~dpF"
    set "RNAME=%%~nxF"
    set "RBASE=%%~nF"
    set "REXT=%%~xF"
)
call :log "===== Mulai restore %TS% - file %RNAME% - script v%SCRIPT_VERSION% ====="

if /i "%REXT%"==".dump" goto :restore_pg_dump
if /i "%REXT%"==".sql"  goto :restore_pg_all
if /i "%REXT%"==".bak"  goto :restore_mssql
if /i "%REXT%"==".gz"   goto :restore_volume
call :log "ERROR: Jenis file tidak dikenali. Gunakan .dump, .sql, .bak, atau .tar.gz"
exit /b 1

:restore_usage
echo.
echo Pemakaian: %~nx0 restore FILE [TUJUAN]
echo   FILE   = nama file di %BACKUP_DIR% atau path lengkap
echo   TUJUAN = nama database / volume, jika kosong diambil dari nama file
echo.
echo File backup tersedia, terbaru di atas:
echo ----------------------------------------
dir /b /o-d "%BACKUP_DIR%\*.dump" "%BACKUP_DIR%\*.sql" "%BACKUP_DIR%\*.bak" "%BACKUP_DIR%\*.tar.gz" 2>nul
echo.
exit /b 1


REM ---------- Restore PostgreSQL .dump ----------
:restore_pg_dump
if /i not "%DB_TYPE%"=="postgres" goto :err_type
call :check_container || exit /b 1

call :derive_name "%RBASE%" "%CONTAINER%_"
set "TDB=%DN%"
if not "%~3"=="" set "TDB=%~3"
if not defined TDB goto :err_target

call :confirm "Database %TDB% di container %CONTAINER% akan DITIMPA dengan isi %RNAME%." || exit /b 1

call :pg_exists "%TDB%"
if not "%EXISTS%"=="1" goto :rpd_restore
call :log "Backup pengaman database %TDB% sebelum ditimpa..."
set "PREFIX=prerestore_"
call :pg_dump_db %TDB%
set "PREFIX="
if "%ERR%"=="1" goto :err_safety

:rpd_restore
call :log "Restore %RNAME% ke database %TDB% ..."
docker cp "%RFILE%" %CONTAINER%:/tmp/restore.dump >nul
if errorlevel 1 goto :err_copy_in

docker exec -e "PGPASSWORD=%DB_PASS%" %CONTAINER% dropdb -U %DB_USER% --if-exists --force %TDB% >>"%LOG%" 2>&1
if errorlevel 1 docker exec -e "PGPASSWORD=%DB_PASS%" %CONTAINER% dropdb -U %DB_USER% --if-exists %TDB% >>"%LOG%" 2>&1
if errorlevel 1 (
    call :log "ERROR: Gagal menghapus database lama. Masih ada aplikasi yang terkoneksi?"
    docker exec %CONTAINER% rm -f /tmp/restore.dump >nul 2>&1
    exit /b 1
)

docker exec -e "PGPASSWORD=%DB_PASS%" %CONTAINER% createdb -U %DB_USER% %TDB% >>"%LOG%" 2>&1
if errorlevel 1 (
    call :log "ERROR: Gagal membuat database %TDB%."
    docker exec %CONTAINER% rm -f /tmp/restore.dump >nul 2>&1
    exit /b 1
)

docker exec -e "PGPASSWORD=%DB_PASS%" %CONTAINER% pg_restore -U %DB_USER% -d %TDB% --no-owner /tmp/restore.dump >>"%LOG%" 2>&1
if errorlevel 1 (
    call :log "PERINGATAN: pg_restore melaporkan error. Cek detail di backup.log"
    set "ERR=1"
)
docker exec %CONTAINER% rm -f /tmp/restore.dump >nul 2>&1
goto :restore_done


REM ---------- Restore PostgreSQL .sql (pg_dumpall) ----------
:restore_pg_all
if /i not "%DB_TYPE%"=="postgres" goto :err_type
call :check_container || exit /b 1

call :confirm "SEMUA database di file %RNAME% akan dijalankan ke container %CONTAINER%. Sebaiknya dilakukan di container yang masih kosong." || exit /b 1

call :log "Backup pengaman semua database sebelum restore..."
set "PREFIX=prerestore_"
call :pg_dump_all
set "PREFIX="
if "%ERR%"=="1" goto :err_safety

call :log "Restore %RNAME% ..."
docker cp "%RFILE%" %CONTAINER%:/tmp/restore_all.sql >nul
if errorlevel 1 goto :err_copy_in
docker exec -e "PGPASSWORD=%DB_PASS%" %CONTAINER% psql -U %DB_USER% -d postgres -f /tmp/restore_all.sql >>"%LOG%" 2>&1
if errorlevel 1 set "ERR=1"
docker exec %CONTAINER% rm -f /tmp/restore_all.sql >nul 2>&1
call :log "Catatan: pesan seperti 'already exists' di log adalah wajar."
goto :restore_done


REM ---------- Restore SQL Server .bak ----------
:restore_mssql
if /i not "%DB_TYPE%"=="mssql" goto :err_type
call :check_container || exit /b 1
call :mssql_detect || exit /b 1

call :derive_name "%RBASE%" "%CONTAINER%_"
set "TDB=%DN%"
if not "%~3"=="" set "TDB=%~3"
if not defined TDB goto :err_target

call :confirm "Database %TDB% di container %CONTAINER% akan DITIMPA dengan isi %RNAME%." || exit /b 1

docker exec %CONTAINER% mkdir -p %MSSQL_DIR% >nul 2>&1

set "EXISTS=0"
for /f "usebackq" %%X in (`docker exec -e "SQLCMDPASSWORD=%DB_PASS%" %CONTAINER% %SQLCMD% -S localhost -U %DB_USER% -h -1 -W -Q "SET NOCOUNT ON; SELECT COUNT(*) FROM sys.databases WHERE name = N'%TDB%'"`) do set "EXISTS=%%X"
if not "%EXISTS%"=="1" goto :rms_restore
call :log "Backup pengaman database %TDB% sebelum ditimpa..."
set "PREFIX=prerestore_"
call :mssql_backup_db "%TDB%"
set "PREFIX="
if "%ERR%"=="1" goto :err_safety

:rms_restore
set "RPATH=%MSSQL_DIR%/restore.bak"
call :log "Restore %RNAME% ke database %TDB% ..."
docker cp "%RFILE%" %CONTAINER%:%RPATH% >nul
if errorlevel 1 goto :err_copy_in
docker exec -u root %CONTAINER% chown mssql %RPATH% >nul 2>&1

REM Baca nama logical file di dalam .bak, lalu arahkan ke file milik database tujuan
set "MOVES="
set "NDATA=0"
set "NLOG=0"
for /f "usebackq tokens=1,3 delims=|" %%A in (`docker exec -e "SQLCMDPASSWORD=%DB_PASS%" %CONTAINER% %SQLCMD% -S localhost -U %DB_USER% -h -1 -W -s "|" -b -Q "RESTORE FILELISTONLY FROM DISK = N'%RPATH%'"`) do call :mssql_add_move "%%A" "%%B"
if defined MOVES goto :rms_run
call :log "ERROR: Gagal membaca isi file backup. File rusak atau bukan backup SQL Server?"
docker exec %CONTAINER% rm -f %RPATH% >nul 2>&1
exit /b 1

:rms_run
docker exec -e "SQLCMDPASSWORD=%DB_PASS%" %CONTAINER% %SQLCMD% -S localhost -U %DB_USER% -b -Q "IF DB_ID(N'%TDB%') IS NOT NULL ALTER DATABASE [%TDB%] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; RESTORE DATABASE [%TDB%] FROM DISK = N'%RPATH%' WITH REPLACE, %MOVES%;" >>"%LOG%" 2>&1
if errorlevel 1 set "ERR=1"
docker exec -e "SQLCMDPASSWORD=%DB_PASS%" %CONTAINER% %SQLCMD% -S localhost -U %DB_USER% -Q "IF DB_ID(N'%TDB%') IS NOT NULL ALTER DATABASE [%TDB%] SET MULTI_USER;" >>"%LOG%" 2>&1
docker exec %CONTAINER% rm -f %RPATH% >nul 2>&1
goto :restore_done


REM ---------- Restore Docker volume .tar.gz ----------
:restore_volume
set "VBASE=%RBASE%"
if /i "%VBASE:~-4%"==".tar" set "VBASE=%VBASE:~0,-4%"
call :derive_name "%VBASE%" "volume_"
set "VOL=%DN%"
if not "%~3"=="" set "VOL=%~3"
if not defined VOL goto :err_target

call :confirm "Volume %VOL% akan DIKOSONGKAN lalu diisi dari %RNAME%. Container yang memakai volume ini di-stop sementara." || exit /b 1

set "STOPPED="
for /f %%C in ('docker ps -q --filter "volume=%VOL%"') do call :stop_container %%C

docker volume inspect %VOL% >nul 2>&1
if errorlevel 1 goto :rv_restore
call :log "Backup pengaman volume %VOL% sebelum ditimpa..."
set "PREFIX=prerestore_"
call :backup_volume %VOL%
set "PREFIX="
if "%ERR%"=="1" (
    call :start_stopped
    goto :err_safety
)

:rv_restore
set "RDIR2=%RDIR:~0,-1%"
if "%RDIR2:~-1%"==":" set "RDIR2=%RDIR2%\"
call :log "Restore %RNAME% ke volume %VOL% ..."
docker run --rm -v %VOL%:/data -v "%RDIR2%:/restore:ro" alpine sh -c "find /data -mindepth 1 -delete && tar xzf '/restore/%RNAME%' -C /data" >>"%LOG%" 2>&1
if errorlevel 1 set "ERR=1"
call :start_stopped
goto :restore_done


:restore_done
if "%ERR%"=="0" (
    call :log "===== Restore SELESAI tanpa error ====="
) else (
    call :log "===== Restore selesai DENGAN ERROR, cek backup.log ====="
)
exit /b %ERR%

:err_type
call :log "ERROR: File %RNAME% tidak cocok dengan DB_TYPE=%DB_TYPE% di konfigurasi."
exit /b 1

:err_target
call :log "ERROR: Nama tujuan tidak bisa ditebak dari nama file. Sebutkan manual: %~nx0 restore FILE TUJUAN"
exit /b 1

:err_safety
call :log "ERROR: Backup pengaman gagal, restore DIBATALKAN. Data lama tidak diubah."
exit /b 1

:err_copy_in
call :log "ERROR: Gagal menyalin file backup ke container."
exit /b 1


REM ======================= POSTGRESQL =======================

:pg_main
if "%DB_NAMES%"=="" (
    call :pg_dump_all
) else (
    for %%D in (%DB_NAMES%) do call :pg_dump_db %%D
)
exit /b

:pg_dump_db
set "DB=%~1"
set "OUTFILE=%PREFIX%%CONTAINER%_%DB%_%TS%.dump"
call :log "Dump database %DB% ..."
docker exec -e "PGPASSWORD=%DB_PASS%" %CONTAINER% pg_dump -U %DB_USER% -d %DB% -F c -f /tmp/%OUTFILE% >>"%LOG%" 2>&1
if errorlevel 1 (
    call :log "ERROR: pg_dump %DB% gagal."
    set "ERR=1"
    exit /b
)
call :copy_out "/tmp/%OUTFILE%" "%OUTFILE%"
exit /b

:pg_dump_all
set "OUTFILE=%PREFIX%%CONTAINER%_all_%TS%.sql"
call :log "Dump SEMUA database dengan pg_dumpall ..."
docker exec -e "PGPASSWORD=%DB_PASS%" %CONTAINER% pg_dumpall -U %DB_USER% -f /tmp/%OUTFILE% >>"%LOG%" 2>&1
if errorlevel 1 (
    call :log "ERROR: pg_dumpall gagal."
    set "ERR=1"
    exit /b
)
call :copy_out "/tmp/%OUTFILE%" "%OUTFILE%"
exit /b

:pg_exists
set "EXISTS=0"
for /f "usebackq" %%X in (`docker exec -e "PGPASSWORD=%DB_PASS%" %CONTAINER% psql -U %DB_USER% -d postgres -tAc "SELECT 1 FROM pg_database WHERE datname = '%~1'"`) do set "EXISTS=%%X"
exit /b


REM ======================= SQL SERVER =======================

:mssql_detect
if defined SQLCMD exit /b 0
set "SQLCMD=%MSSQL_SQLCMD%"
if not defined SQLCMD (
    docker exec %CONTAINER% test -x /opt/mssql-tools18/bin/sqlcmd >nul 2>&1 && set "SQLCMD=/opt/mssql-tools18/bin/sqlcmd -C"
)
if not defined SQLCMD (
    docker exec %CONTAINER% test -x /opt/mssql-tools/bin/sqlcmd >nul 2>&1 && set "SQLCMD=/opt/mssql-tools/bin/sqlcmd"
)
if defined SQLCMD exit /b 0
call :log "ERROR: sqlcmd tidak ditemukan di container. Isi MSSQL_SQLCMD."
set "ERR=1"
exit /b 1

:mssql_main
call :mssql_detect || exit /b
docker exec %CONTAINER% mkdir -p %MSSQL_DIR% >nul 2>&1

if "%DB_NAMES%"=="" (
    call :log "Mengambil daftar semua database user ..."
    for /f "usebackq delims=" %%D in (`docker exec -e "SQLCMDPASSWORD=%DB_PASS%" %CONTAINER% %SQLCMD% -S localhost -U %DB_USER% -h -1 -W -b -Q "SET NOCOUNT ON; SELECT name FROM sys.databases WHERE database_id > 4 AND state_desc = 'ONLINE'"`) do (
        call :mssql_backup_db "%%D"
    )
) else (
    for %%D in (%DB_NAMES%) do call :mssql_backup_db "%%~D"
)
exit /b

:mssql_backup_db
set "DB=%~1"
if "%DB%"=="" exit /b
set "OUTFILE=%PREFIX%%CONTAINER%_%DB%_%TS%.bak"
set "WITHOPT=INIT, CHECKSUM"
if "%MSSQL_COMPRESSION%"=="1" set "WITHOPT=INIT, CHECKSUM, COMPRESSION"
call :log "Backup database %DB% ..."
docker exec -e "SQLCMDPASSWORD=%DB_PASS%" %CONTAINER% %SQLCMD% -S localhost -U %DB_USER% -b -Q "BACKUP DATABASE [%DB%] TO DISK = N'%MSSQL_DIR%/%OUTFILE%' WITH %WITHOPT%" >>"%LOG%" 2>&1
if errorlevel 1 (
    call :log "ERROR: BACKUP DATABASE %DB% gagal."
    set "ERR=1"
    exit /b
)
call :copy_out "%MSSQL_DIR%/%OUTFILE%" "%OUTFILE%"
exit /b

:mssql_add_move
REM %1 = LogicalName, %2 = Type (D = data, L = log)
set "LN=%~1"
set "FT=%~2"
if /i "%FT%"=="D" goto :mam_data
if /i "%FT%"=="L" goto :mam_log
exit /b
:mam_data
set /a NDATA+=1
set "PF=%MSSQL_DATA_DIR%/%TDB%.mdf"
if not "%NDATA%"=="1" set "PF=%MSSQL_DATA_DIR%/%TDB%_%NDATA%.ndf"
goto :mam_add
:mam_log
set /a NLOG+=1
set "PF=%MSSQL_DATA_DIR%/%TDB%_log.ldf"
if not "%NLOG%"=="1" set "PF=%MSSQL_DATA_DIR%/%TDB%_log%NLOG%.ldf"
:mam_add
if defined MOVES (
    set "MOVES=%MOVES%, MOVE N'%LN%' TO N'%PF%'"
) else (
    set "MOVES=MOVE N'%LN%' TO N'%PF%'"
)
exit /b


REM ======================== UMUM ============================

:init
for /f %%i in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd_HHmmss"') do set "TS=%%i"
if not exist "%BACKUP_DIR%" mkdir "%BACKUP_DIR%"
set "LOG=%BACKUP_DIR%\backup.log"
set "ERR=0"
set "PREFIX="
docker info >nul 2>&1
if errorlevel 1 (
    call :log "ERROR: Docker tidak berjalan."
    exit /b 1
)
exit /b 0

:check_container
set "RUNNING="
for /f "delims=" %%R in ('docker inspect -f "{{.State.Running}}" %CONTAINER% 2^>nul') do set "RUNNING=%%R"
if "%RUNNING%"=="true" exit /b 0
if defined RUNNING (
    call :log "ERROR: Container %CONTAINER% ada tetapi tidak running. Jalankan dengan: docker start %CONTAINER%"
) else (
    call :log "ERROR: Container %CONTAINER% tidak ditemukan. Container yang ada di Docker:"
    docker ps -a --format "    {{.Names}}   [{{.Status}}]" >>"%LOG%" 2>&1
    docker ps -a --format "    {{.Names}}   [{{.Status}}]"
)
exit /b 1

:copy_out
REM %1 = path di container, %2 = nama file tujuan
docker cp "%CONTAINER%:%~1" "%BACKUP_DIR%\%~2" >nul
if errorlevel 1 (
    call :log "ERROR: gagal menyalin %~2 dari container."
    set "ERR=1"
) else (
    call :log "OK: %~2"
)
docker exec %CONTAINER% rm -f "%~1" >nul 2>&1
exit /b

:backup_volume
set "VOLB=%~1"
set "OUTFILE=%PREFIX%volume_%VOLB%_%TS%.tar.gz"
call :log "Backup volume %VOLB% ..."
docker run --rm -v %VOLB%:/data:ro -v "%BACKUP_DIR%:/backup" alpine tar czf /backup/%OUTFILE% -C /data . >>"%LOG%" 2>&1
if errorlevel 1 (
    call :log "ERROR: backup volume %VOLB% gagal."
    set "ERR=1"
    exit /b
)
call :log "OK: %OUTFILE%"
exit /b

:derive_name
REM Ambil nama database/volume dari nama file: [prerestore_]AWALAN_NAMA_yyyyMMdd_HHmmss
set "DN=%~1"
if "%DN:~16%"=="" (
    set "DN="
    exit /b
)
set "DN=%DN:~0,-16%"
if /i "%DN:~0,11%"=="prerestore_" set "DN=%DN:~11%"
call set "DN=%%DN:*%~2=%%"
exit /b

:confirm
echo.
echo  PERHATIAN: %~1
echo.
set "ANS="
set /p "ANS=Ketik YA untuk melanjutkan: "
if /i "%ANS%"=="YA" exit /b 0
call :log "Restore dibatalkan oleh user."
exit /b 1

:stop_container
call :log "Stop container %~1 ..."
docker stop %~1 >nul
set "STOPPED=%STOPPED% %~1"
exit /b

:start_stopped
for %%C in (%STOPPED%) do (
    call :log "Start container %%C ..."
    docker start %%C >nul
)
exit /b

:log
echo [%date% %time%] %~1
>>"%LOG%" echo [%date% %time%] %~1
exit /b


REM ========================= VERSI ==========================

:version
echo Backup ^& Restore Docker v%SCRIPT_VERSION%
echo Dibuat %SCRIPT_CREATED%
exit /b 0


REM ==================== TASK SCHEDULER =====================

:install
echo Mendaftarkan task "%TASK_NAME%" setiap hari jam %TASK_TIME% ...
schtasks /create /tn "%TASK_NAME%" /tr "\"%~f0\"" /sc daily /st %TASK_TIME% /rl highest /f
if errorlevel 1 (
    echo GAGAL. Jalankan file ini dengan "Run as administrator".
    pause
    exit /b 1
)
echo Berhasil. Tes sekarang dengan:
echo     schtasks /run /tn "%TASK_NAME%"
pause
exit /b 0

:uninstall
schtasks /delete /tn "%TASK_NAME%" /f
pause
exit /b 0