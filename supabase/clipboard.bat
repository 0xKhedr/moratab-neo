@echo off
cd /d "%~dp0schemas"

(
    type "public\index.sql"
    type "public\profiles.sql"
) | clip
