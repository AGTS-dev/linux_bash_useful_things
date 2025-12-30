#!/bin/bash
# Скрипт для создания SSH ключей

echo "Создание SSH ключей..."
echo ""

# Создание ключа Ed25519 (рекомендуется)
ssh-keygen -t ed25519 -C "your_email@example.com"

# Или создание RSA ключа (если нужна совместимость)
# ssh-keygen -t rsa -b 4096 -C "your_email@example.com"

echo ""
echo "Публичный ключ для копирования на сервер:"
cat ~/.ssh/id_ed25519.pub

echo ""
echo "Чтобы скопировать ключ на сервер:"
echo "ssh-copy-id -i ~/.ssh/id_ed25519.pub username@server_ip"