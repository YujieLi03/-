@echo off
setlocal

rem 切换到包含 package.json 的子目录
cd /d "%~dp0数织游戏"

rem 安装依赖（已安装会很快跳过）
call npm install

rem 启动开发服务器
call npm run dev

endlocal

