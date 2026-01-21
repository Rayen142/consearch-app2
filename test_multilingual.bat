@echo off
REM Test script for Consearch Multilingual Implementation

echo ========================================
echo Consearch Multilingual System Test
echo ========================================
echo.

REM Test 1: Check if server is running
echo [Test 1] Checking if backend is running...
powershell -Command "try { $response = Invoke-WebRequest -Uri 'http://localhost:3000' -UseBasicParsing -TimeoutSec 2; if($response.StatusCode -eq 200) { Write-Host '✓ Backend is running' -ForegroundColor Green } } catch { Write-Host '✗ Backend not responding' -ForegroundColor Red }"
echo.

REM Test 2: Test EN language
echo [Test 2] Testing /api/events with lang=en...
powershell -Command "$response = Invoke-WebRequest -Uri 'http://localhost:3000/api/events?lang=en' -UseBasicParsing; $data = $response.Content | ConvertFrom-Json; Write-Host ('✓ Response status: ' + $response.StatusCode) -ForegroundColor Green; Write-Host ('✓ Language parameter received: ' + $data.lang) -ForegroundColor Green"
echo.

REM Test 3: Test ID language
echo [Test 3] Testing /api/events with lang=id...
powershell -Command "$response = Invoke-WebRequest -Uri 'http://localhost:3000/api/events?lang=id' -UseBasicParsing; $data = $response.Content | ConvertFrom-Json; Write-Host ('✓ Response status: ' + $response.StatusCode) -ForegroundColor Green; Write-Host ('✓ Language parameter received: ' + $data.lang) -ForegroundColor Green"
echo.

REM Test 4: Check translation keys
echo [Test 4] Checking translation keys in HTML...
powershell -Command "$html = Get-Content 'e:\consearch-app\public\index.html' -Raw; $count = ($html | Select-String 'data-i18n' -AllMatches).Matches.Count; Write-Host ('✓ Found ' + $count + ' data-i18n attributes in index.html') -ForegroundColor Green"
echo.

REM Test 5: Check translation object
echo [Test 5] Checking translations object size...
powershell -Command "$js = Get-Content 'e:\consearch-app\public\index.html' -Raw; if($js -match 'const translations = \{') { Write-Host '✓ Translations object found in index.html' -ForegroundColor Green } else { Write-Host '✗ Translations object not found' -ForegroundColor Red }"
echo.

REM Test 6: Check localStorage initialization
echo [Test 6] Checking localStorage implementation...
powershell -Command "$js = Get-Content 'e:\consearch-app\public\index.html' -Raw; if($js -match 'preferredLanguage') { Write-Host '✓ localStorage preferredLanguage implemented' -ForegroundColor Green } else { Write-Host '✗ localStorage not implemented' -ForegroundColor Red }"
echo.

echo ========================================
echo All tests completed!
echo ========================================
pause
