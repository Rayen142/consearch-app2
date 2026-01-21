@echo off
REM ============================================
REM Consearch App - Deployment Helper (Windows)
REM ============================================

setlocal enabledelayedexpansion

REM Colors (requires Windows 10+ or enabling ANSI)
set "GREEN=[32m"
set "RED=[31m"
set "YELLOW=[33m"
set "NC=[0m"

REM Check if Docker is installed
docker --version >nul 2>&1
if errorlevel 1 (
    echo Docker is not installed. Please install Docker Desktop.
    exit /b 1
)

REM Check command
set "command=%1"
if "%command%"=="" set "command=help"

goto %command%

:compose-build
echo.
echo === Building Docker Images ===
docker-compose build
if errorlevel 1 (
    echo Build failed
    exit /b 1
)
echo.
echo Build complete
goto end

:compose-up
echo.
echo === Starting Services (Docker Compose) ===
docker-compose build
if errorlevel 1 exit /b 1
docker-compose up -d
if errorlevel 1 exit /b 1
echo.
echo Services started. Waiting for health checks...
timeout /t 10 /nobreak
echo.
docker-compose ps
goto end

:compose-down
echo.
echo === Stopping Services ===
docker-compose down
echo.
echo Services stopped
goto end

:compose-logs
echo.
echo === Viewing Logs ===
if "%2"=="" (
    docker-compose logs -f
) else (
    docker-compose logs -f %2
)
goto end

:compose-ps
echo.
echo === Service Status ===
docker-compose ps
goto end

:db-migrate
echo.
echo === Running Database Migrations ===
docker-compose exec backend npm run migrate
if errorlevel 1 (
    echo Migration failed
    exit /b 1
)
echo.
echo Migration complete
goto end

:db-backup
echo.
echo === Creating Database Backup ===
for /f "tokens=2-4 delims=/ " %%a in ('date /t') do (set mydate=%%c%%a%%b)
for /f "tokens=1-2 delims=/:" %%a in ('time /t') do (set mytime=%%a%%b)
set "backup_file=backup_!mydate!_!mytime!.sql"
docker-compose exec -T postgres pg_dump -U consearch consearch_db > "!backup_file!"
if errorlevel 1 (
    echo Backup failed
    exit /b 1
)
echo.
echo Backup created: !backup_file!
goto end

:db-restore
if "%2"=="" (
    echo Usage: deploy.bat db-restore ^<backup_file^>
    exit /b 1
)
if not exist "%2" (
    echo Backup file not found: %2
    exit /b 1
)
echo.
echo === Restoring Database ===
docker-compose exec -T postgres psql -U consearch consearch_db ^< "%2"
if errorlevel 1 (
    echo Restore failed
    exit /b 1
)
echo.
echo Database restored
goto end

:health-check
echo.
echo === Health Checks ===
echo Checking Backend...
powershell -Command "try { $response = Invoke-WebRequest -Uri 'http://localhost:3000/health' -UseBasicParsing -TimeoutSec 5; if ($response.StatusCode -eq 200) { Write-Host 'Backend is healthy' } } catch { Write-Host 'Backend health check failed' }"

echo Checking Frontend...
powershell -Command "try { $response = Invoke-WebRequest -Uri 'http://localhost/health' -UseBasicParsing -TimeoutSec 5; if ($response.StatusCode -eq 200) { Write-Host 'Frontend is healthy' } } catch { Write-Host 'Frontend health check failed' }"

echo Checking Prometheus...
powershell -Command "try { $response = Invoke-WebRequest -Uri 'http://localhost:9090/-/ready' -UseBasicParsing -TimeoutSec 5; if ($response.StatusCode -eq 200) { Write-Host 'Prometheus is healthy' } } catch { Write-Host 'Prometheus health check failed' }"
goto end

:load-test
echo.
echo === Running Load Test ===
where k6 >nul 2>&1
if errorlevel 1 (
    echo k6 is not installed. Install from https://k6.io/
    exit /b 1
)
k6 run loadtest.js
goto end

:cleanup
echo.
echo === Cleaning Up ===
set /p answer="Remove volumes and data? (y/N) "
if /i "%answer%"=="y" (
    docker-compose down -v
    echo Cleanup complete
) else (
    echo Cleanup cancelled
)
goto end

:check-reqs
echo.
echo === Checking Requirements ===
docker --version
if errorlevel 1 (
    echo Docker not found
    exit /b 1
)
docker-compose --version
if errorlevel 1 (
    echo Docker Compose not found
    exit /b 1
)
echo All requirements met
goto end

:help
echo.
echo Consearch App - Deployment Helper (Windows)
echo.
echo Usage: deploy.bat [COMMAND]
echo.
echo Docker Compose Commands:
echo   compose-build        Build Docker images
echo   compose-up           Start all services
echo   compose-down         Stop all services
echo   compose-logs [svc]   View logs (optional service name)
echo   compose-ps           Show service status
echo.
echo Database Commands:
echo   db-migrate           Run database migrations
echo   db-backup            Create database backup
echo   db-restore ^<file^>    Restore from backup
echo.
echo Testing:
echo   health-check         Run health checks
echo   load-test            Run k6 load test
echo.
echo Other:
echo   check-reqs           Check system requirements
echo   cleanup              Remove containers ^& volumes
echo   help                 Show this help message
echo.
echo Examples:
echo   deploy.bat compose-up
echo   deploy.bat compose-logs backend
echo   deploy.bat db-backup
echo   deploy.bat health-check
goto end

:end
exit /b 0
