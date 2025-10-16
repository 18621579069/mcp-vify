#!/bin/bash

# Redis 安装脚本 for Linux
# 支持 Ubuntu/Debian 和 CentOS/RHEL 系统

set -e

echo "========================================"
echo "        Redis 安装脚本                  "
echo "========================================"

# 检查系统类型和版本
if [ -f /etc/os-release ]; then
    . /etc/os-release
    OS_NAME=$ID
    OS_VERSION=$VERSION_ID
else
    echo "警告：无法确定系统类型，将尝试通用安装方法"
    OS_NAME="unknown"
fi

echo "检测到系统：$OS_NAME $OS_VERSION"

# 定义变量
REDIS_VERSION="7.2.4"  # 可修改为最新版本
REDIS_INSTALL_DIR="/usr/local/redis"
REDIS_CONF_DIR="/etc/redis"
REDIS_LOG_DIR="/var/log/redis"
REDIS_DATA_DIR="/var/lib/redis"
REDIS_PORT="6379"
REDIS_PASSWORD=""  # 留空表示无密码，建议设置强密码

# 获取root权限
if [ "$(id -u)" != "0" ]; then
    echo "错误：请使用root权限运行此脚本"
    exit 1
fi

# 安装依赖
echo "安装必要的依赖..."
case "$OS_NAME" in
    ubuntu|debian)
        apt update
        apt install -y build-essential tcl wget curl make gcc
        ;;
    centos|rhel|almalinux|rocky)
        yum update -y
        yum install -y gcc gcc-c++ make tcl wget curl
        ;;
    *)
        echo "警告：未知系统，尝试安装通用依赖"
        # 尝试使用pkg命令（FreeBSD）或其他包管理器
        ;;
esac

# 创建必要的目录和用户
echo "创建目录和用户..."
mkdir -p $REDIS_INSTALL_DIR
mkdir -p $REDIS_CONF_DIR
mkdir -p $REDIS_LOG_DIR
mkdir -p $REDIS_DATA_DIR

# 创建redis用户和组
if ! id -u redis >/dev/null 2>&1; then
    useradd -r -d /var/lib/redis -s /bin/false redis
fi

chown -R redis:redis $REDIS_LOG_DIR
chown -R redis:redis $REDIS_DATA_DIR

# 下载并编译Redis
echo "下载并编译Redis $REDIS_VERSION..."
cd /tmp
wget https://download.redis.io/releases/redis-$REDIS_VERSION.tar.gz

tar xzf redis-$REDIS_VERSION.tar.gz
cd redis-$REDIS_VERSION

make
make test || echo "警告：部分测试失败，但将继续安装"
make install PREFIX=$REDIS_INSTALL_DIR

# 创建符号链接
ln -sf $REDIS_INSTALL_DIR/bin/redis-server /usr/local/bin/
ln -sf $REDIS_INSTALL_DIR/bin/redis-cli /usr/local/bin/
ln -sf $REDIS_INSTALL_DIR/bin/redis-benchmark /usr/local/bin/

# 配置Redis
echo "配置Redis..."
cp redis.conf $REDIS_CONF_DIR/

# 修改配置文件
sed -i "s|^bind 127.0.0.1|bind 0.0.0.0|g" $REDIS_CONF_DIR/redis.conf
sed -i "s|^daemonize no|daemonize yes|g" $REDIS_CONF_DIR/redis.conf
sed -i "s|^pidfile /var/run/redis_6379.pid|pidfile /var/run/redis.pid|g" $REDIS_CONF_DIR/redis.conf
sed -i "s|^logfile \"\"|logfile \"$REDIS_LOG_DIR/redis-server.log\"|g" $REDIS_CONF_DIR/redis.conf
sed -i "s|^dir ./|dir $REDIS_DATA_DIR|g" $REDIS_CONF_DIR/redis.conf

# 设置密码（如果提供）
if [ -n "$REDIS_PASSWORD" ]; then
    sed -i "s|^# requirepass foobared|requirepass $REDIS_PASSWORD|g" $REDIS_CONF_DIR/redis.conf
fi

# 设置最大内存（可选）
sed -i "s|^# maxmemory <bytes>|maxmemory 1gb|g" $REDIS_CONF_DIR/redis.conf
sed -i "s|^# maxmemory-policy noeviction|maxmemory-policy allkeys-lru|g" $REDIS_CONF_DIR/redis.conf

# 创建systemd服务文件
echo "创建systemd服务..."
cat > /etc/systemd/system/redis.service << EOF
[Unit]
Description=Redis In-Memory Data Store
After=network.target

[Service]
User=redis
Group=redis
Type=forking
ExecStart=$REDIS_INSTALL_DIR/bin/redis-server $REDIS_CONF_DIR/redis.conf
ExecStop=/usr/local/bin/redis-cli shutdown
Restart=always
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
EOF

# 重新加载systemd配置
systemctl daemon-reload

# 启动Redis并设置开机自启
echo "启动Redis服务..."
systemctl enable redis
systemctl start redis

# 等待Redis启动
sleep 3

# 检查Redis状态
echo "检查Redis状态..."
systemctl status redis --no-pager

# 测试Redis连接
echo "测试Redis连接..."
if [ -n "$REDIS_PASSWORD" ]; then
    redis-cli -a "$REDIS_PASSWORD" ping || echo "警告：Redis连接测试失败，请检查密码是否正确"
else
    redis-cli ping || echo "警告：Redis连接测试失败"
fi

echo "========================================"
echo "        Redis 安装完成！                 "
echo "========================================"
echo "Redis 版本: $REDIS_VERSION"
echo "安装目录: $REDIS_INSTALL_DIR"
echo "配置文件: $REDIS_CONF_DIR/redis.conf"
echo "数据目录: $REDIS_DATA_DIR"
echo "日志目录: $REDIS_LOG_DIR"
echo "端口: $REDIS_PORT"

if [ -n "$REDIS_PASSWORD" ]; then
    echo "密码已设置，请妥善保管"
else
    echo "警告：未设置密码，建议在生产环境中设置强密码"
fi

echo ""
echo "常用命令:"
echo "  启动Redis: systemctl start redis"
echo "  停止Redis: systemctl stop redis"
echo "  重启Redis: systemctl restart redis"
echo "  查看状态: systemctl status redis"
echo "  连接Redis: redis-cli"
if [ -n "$REDIS_PASSWORD" ]; then
    echo "  使用密码连接: redis-cli -a '你的密码'"
fi
echo "========================================"

# 清理临时文件
rm -rf /tmp/redis-$REDIS_VERSION /tmp/redis-$REDIS_VERSION.tar.gz