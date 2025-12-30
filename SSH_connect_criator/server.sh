#!/bin/bash

# Скрипт установки и настройки SSH сервера для Ubuntu
# Требует прав суперпользователя

set -e  # Прекратить выполнение при ошибке

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Функция для вывода сообщений
print_message() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Проверка прав администратора
if [ "$EUID" -ne 0 ]; then 
    print_error "Этот скрипт должен запускаться с правами root (sudo)"
    exit 1
fi

# Обновление пакетов
print_message "Обновление списка пакетов..."
apt-get update

# Установка SSH сервера
print_message "Установка SSH сервера..."
apt-get install -y openssh-server

# Включение автозапуска SSH
print_message "Настройка автозапуска SSH..."
systemctl enable ssh

# Создание резервной копии конфигурации
print_message "Создание резервной копии конфигурации SSH..."
cp /etc/ssh/sshd_config /etc/ssh/sshd_config.backup.$(date +%Y%m%d_%H%M%S)

# Настройка параметров SSH
print_message "Настройка параметров SSH сервера..."

# Основные параметры безопасности
CONFIG_FILE="/etc/ssh/sshd_config"

# Создаем временный файл конфигурации
cat > /tmp/sshd_config.tmp << 'EOF'
# Порт SSH
Port 22

# Адрес прослушивания (0.0.0.0 для всех интерфейсов)
ListenAddress 0.0.0.0

# Протокол SSH
Protocol 2

# Разрешить/запретить вход root
PermitRootLogin no

# Разрешить аутентификацию по паролю
PasswordAuthentication yes

# Разрешить пустые пароли
PermitEmptyPasswords no

# Время бездействия в секундах
ClientAliveInterval 300
ClientAliveCountMax 2

# Максимальное количество попыток аутентификации
MaxAuthTries 3

# Максимальное количество сессий на пользователя
MaxSessions 10

# Использовать PAM
UsePAM yes

# Разрешить/запретить проброс X11
X11Forwarding yes

# Разрешить/запретить проброс TCP
AllowTcpForwarding yes

# Путь к файлу host ключей
HostKey /etc/ssh/ssh_host_rsa_key
HostKey /etc/ssh/ssh_host_ecdsa_key
HostKey /etc/ssh/ssh_host_ed25519_key

# Уровень логирования
LogLevel VERBOSE

# Разрешить пользователям
AllowUsers %ALLOWED_USERS%

# Разрешить группы
AllowGroups %ALLOWED_GROUPS%

# Отключить аутентификацию по rhost
IgnoreRhosts yes

# Отключить аутентификацию host-based
HostbasedAuthentication no

# Использовать только надежные алгоритмы
KexAlgorithms curve25519-sha256@libssh.org,ecdh-sha2-nistp521,ecdh-sha2-nistp384,ecdh-sha2-nistp256,diffie-hellman-group-exchange-sha256
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com,aes256-ctr,aes192-ctr,aes128-ctr
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com,umac-128-etm@openssh.com,hmac-sha2-512,hmac-sha2-256

# Настройки для повышения производительности
Compression delayed
TCPKeepAlive yes
EOF

# Запрос настройки дополнительных параметров
echo ""
print_message "Дополнительные настройки безопасности:"
echo "----------------------------------------"

# Запрос на изменение порта SSH
read -p "Изменить порт SSH (по умолчанию 22)? [y/N]: " change_port
if [[ $change_port =~ ^[Yy]$ ]]; then
    read -p "Введите новый порт SSH: " ssh_port
    sed -i "s/Port 22/Port $ssh_port/" /tmp/sshd_config.tmp
    print_message "Порт SSH изменен на $ssh_port"
fi

# Настройка доступа для пользователей
read -p "Ограничить доступ конкретным пользователям? [y/N]: " restrict_users
if [[ $restrict_users =~ ^[Yy]$ ]]; then
    read -p "Введите имена пользователей через пробел: " allowed_users
    sed -i "s/%ALLOWED_USERS%/$allowed_users/" /tmp/sshd_config.tmp
else
    sed -i "s/AllowUsers %ALLOWED_USERS%/#AllowUsers/" /tmp/sshd_config.tmp
fi

# Настройка доступа для групп
read -p "Ограничить доступ конкретным группам? [y/N]: " restrict_groups
if [[ $restrict_groups =~ ^[Yy]$ ]]; then
    read -p "Введите имена групп через пробел: " allowed_groups
    sed -i "s/%ALLOWED_GROUPS%/$allowed_groups/" /tmp/sshd_config.tmp
else
    sed -i "s/AllowGroups %ALLOWED_GROUPS%/#AllowGroups/" /tmp/sshd_config.tmp
fi

# Отключение аутентификации по паролю
read -p "Отключить аутентификацию по паролю (только ключи)? [y/N]: " disable_password
if [[ $disable_password =~ ^[Yy]$ ]]; then
    sed -i "s/PasswordAuthentication yes/PasswordAuthentication no/" /tmp/sshd_config.tmp
    print_message "Аутентификация по паролю отключена"
fi

# Разрешить вход root
read -p "Разрешить вход пользователю root? [y/N]: " allow_root
if [[ $allow_root =~ ^[Yy]$ ]]; then
    sed -i "s/PermitRootLogin no/PermitRootLogin yes/" /tmp/sshd_config.tmp
    print_message "Вход root разрешен"
fi

# Копирование новой конфигурации
cp /tmp/sshd_config.tmp $CONFIG_FILE
rm /tmp/sshd_config.tmp

# Перезагрузка SSH сервера
print_message "Перезагрузка SSH сервера..."
systemctl restart ssh

# Проверка статуса SSH
print_message "Проверка статуса SSH сервера..."
if systemctl is-active --quiet ssh; then
    print_message "✓ SSH сервер работает"
else
    print_error "✗ SSH сервер не запущен"
    exit 1
fi

# Настройка фаервола (если установлен ufw)
if command -v ufw &> /dev/null; then
    print_message "Настройка фаервола UFW..."
    
    # Получаем порт из конфигурации
    ssh_port=$(grep -E "^Port\s+" $CONFIG_FILE | awk '{print $2}')
    
    if [ -z "$ssh_port" ]; then
        ssh_port=22
    fi
    
    # Разрешаем SSH порт
    ufw allow $ssh_port/tcp
    print_message "Порт $ssh_port открыт в UFW"
fi

# Генерация SSH ключей (если их нет)
print_message "Проверка SSH ключей хоста..."
if [ ! -f /etc/ssh/ssh_host_ed25519_key ]; then
    print_message "Генерация Ed25519 ключа..."
    ssh-keygen -t ed25519 -f /etc/ssh/ssh_host_ed25519_key -N ""
fi

if [ ! -f /etc/ssh/ssh_host_rsa_key ]; then
    print_message "Генерация RSA ключа..."
    ssh-keygen -t rsa -b 4096 -f /etc/ssh/ssh_host_rsa_key -N ""
fi

# Вывод информации для подключения
echo ""
echo "========================================"
print_message "НАСТРОЙКА SSH ЗАВЕРШЕНА"
echo "========================================"
echo ""
echo "Информация для подключения:"
echo "---------------------------"
echo "IP адрес сервера:"
hostname -I | awk '{print $1}'
echo ""
echo "Порт SSH: $(grep -E "^Port\s+" $CONFIG_FILE | awk '{print $2}')"
echo ""
echo "Проверить подключение:"
echo "  ssh username@$(hostname -I | awk '{print $1}') -p $(grep -E "^Port\s+" $CONFIG_FILE | awk '{print $2}')"
echo ""
echo "Дополнительные команды:"
echo "  sudo systemctl status ssh  # Статус SSH"
echo "  sudo systemctl restart ssh # Перезапуск SSH"
echo "  sudo systemctl stop ssh    # Остановка SSH"
echo "  sudo systemctl start ssh   # Запуск SSH"
echo ""
print_warning "Не забудьте настроить фаервол на сервере и клиенте!"
print_warning "Рекомендуется использовать SSH ключи вместо паролей!"
echo ""
print_message "Бэкап оригинальной конфигурации: /etc/ssh/sshd_config.backup.*"