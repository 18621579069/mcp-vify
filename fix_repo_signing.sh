#!/bin/bash

# 解决Ubuntu系统仓库签名问题的脚本
echo "开始修复仓库签名问题..."

# 检查是否以root用户运行
if [ "$EUID" -ne 0 ]; then
  echo "错误: 请以root用户运行此脚本 (使用 sudo)"
  exit 1
fi

# 更新软件包列表以确保信息最新
echo "正在更新软件包列表..."
apt-get update 2>/dev/null || echo "继续执行..."

# 修复Docker仓库的GPG密钥问题
echo "正在修复Docker仓库GPG密钥..."
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /usr/share/keyrings/docker-archive-keyring.gpg

# 更新Docker仓库源列表，使用signed-by选项
if [ -f "/etc/apt/sources.list.d/docker.list" ]; then
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" > /etc/apt/sources.list.d/docker.list
else
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/docker-archive-keyring.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" > /etc/apt/sources.list.d/docker.list
fi

# 修复MySQL仓库的GPG密钥问题
echo "正在修复MySQL仓库GPG密钥..."
curl -fsSL https://repo.mysql.com/RPM-GPG-KEY-mysql | gpg --dearmor -o /usr/share/keyrings/mysql-archive-keyring.gpg

# 更新MySQL仓库源列表，使用signed-by选项
if [ -f "/etc/apt/sources.list.d/mysql.list" ]; then
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/mysql-archive-keyring.gpg] http://repo.mysql.com/apt/ubuntu $(lsb_release -cs) mysql-8.0" > /etc/apt/sources.list.d/mysql.list
else
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/mysql-archive-keyring.gpg] http://repo.mysql.com/apt/ubuntu $(lsb_release -cs) mysql-8.0" > /etc/apt/sources.list.d/mysql.list
fi

# 更新软件包列表，验证修复是否成功
echo "正在验证修复结果..."
apt-get update

if [ $? -eq 0 ]; then
  echo "成功: 仓库签名问题已修复!"
else
  echo "警告: 修复过程中遇到问题，请检查错误信息。"
  echo "您可以尝试手动运行以下命令添加密钥:"
  echo "  sudo apt-key adv --keyserver keyserver.ubuntu.com --recv-keys 7EA0A9C3F273FCD8"
fi

echo "脚本执行完成。"