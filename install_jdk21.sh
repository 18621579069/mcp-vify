#!/bin/bash

# JDK 21安装脚本
echo "===== JDK 21 安装脚本 ====="

# 定义变量
JDK_VERSION="21.0.3"
JDK_BUILD="09"
JDK_FILE="jdk-21_linux-x64_bin.tar.gz"
INSTALL_DIR="/usr/local/java"
TMP_DIR="/tmp"

# 检查是否以root用户运行
if [ "$EUID" -ne 0 ]; then
  echo "错误: 请以root用户运行此脚本 (使用 sudo)"
  exit 1
fi

# 检测Linux发行版
detect_os() {
  if [ -f /etc/os-release ]; then
    . /etc/os-release
    OS=$ID
    OS_VERSION=$VERSION_ID
    echo "检测到操作系统: $OS $OS_VERSION"
  else
    echo "无法检测操作系统类型，继续使用通用安装方法..."
    OS="unknown"
  fi
}

# 安装必要的依赖\m
install_dependencies() {
  echo "正在安装必要的依赖..."
  
  case "$OS" in
    ubuntu|debian)
      apt-get update && apt-get install -y wget tar
      ;;
    centos|rhel|fedora|almalinux|rocky)
      yum install -y wget tar || dnf install -y wget tar
      ;;
    *)
      echo "警告: 未知操作系统，跳过自动依赖安装"
      ;;
  esac
}

# 下载JDK
download_jdk() {
  echo "正在下载JDK 21..."
  cd $TMP_DIR
  
  # 定义多个下载源，按优先级尝试
  declare -a download_urls=(
    "wget https://download.oracle.com/java/21/latest/jdk-21_linux-x64_bin.tar.gz"
  )

  # 尝试所有下载源
  download_success=false
  for url in "${download_urls[@]}"; do
    echo "尝试从 $url 下载..."
    if wget -O "$JDK_FILE" "$url"; then
      echo "下载成功!"
      download_success=true
      break
    else
      echo "从 $url 下载失败，尝试下一个源..."
    fi
  done
  
  if [ "$download_success" = false ]; then
    echo "错误: 所有下载源均失败，请手动下载JDK 21并放置在/tmp目录下"
    echo "推荐下载链接:"
    echo "  https://adoptium.net/temurin/releases/?version=21"
    echo "下载后重命名为 $JDK_FILE 并放在/tmp目录"
    exit 1
  fi
}

# 安装JDK
install_jdk() {
  echo "正在安装JDK 21..."
  
  # 创建安装目录
  mkdir -p $INSTALL_DIR
  
  # 解压JDK
  tar -xzf "$TMP_DIR/$JDK_FILE" -C $INSTALL_DIR
  
  # 获取解压后的目录名
  JDK_DIR=$(ls -d $INSTALL_DIR/* | head -n 1)
  
  # 创建软链接方便版本管理
  ln -sf $JDK_DIR $INSTALL_DIR/jdk21
  
  echo "JDK安装路径: $INSTALL_DIR/jdk21"
}

# 配置环境变量
configure_environment() {
  echo "正在配置环境变量..."
  
  # 创建环境变量配置文件
  cat > /etc/profile.d/jdk21.sh << EOF
# JDK 21 Environment Variables
export JAVA_HOME=$INSTALL_DIR/jdk21
export JRE_HOME=\$JAVA_HOME/jre
export PATH=\$JAVA_HOME/bin:\$PATH
export CLASSPATH=.:\$JAVA_HOME/lib:\$JRE_HOME/lib
EOF
  
  # 使配置文件生效
  chmod +x /etc/profile.d/jdk21.sh
  
  # 立即应用环境变量
  source /etc/profile.d/jdk21.sh
  
  echo "环境变量已配置"
}

# 验证安装
verify_installation() {
  echo "正在验证JDK安装..."
  
  if command -v java &> /dev/null; then
    echo "Java 版本信息:"
    java -version
    echo "JDK 21 安装成功!"
    return 0
  else
    echo "错误: Java 命令未找到，安装可能失败"
    return 1
  fi
}

# 清理临时文件
cleanup() {
  echo "正在清理临时文件..."
  rm -f "$TMP_DIR/$JDK_FILE"
  echo "清理完成"
}

# 主函数
main() {
  detect_os
  install_dependencies
  download_jdk
  install_jdk
  configure_environment
  
  if verify_installation; then
    cleanup
    echo ""
    echo "JDK 21 安装完成!"
    echo "使用方法:"
    echo "1. 对于当前会话: 执行 'source /etc/profile.d/jdk21.sh'"
    echo "2. 对于新会话: 直接使用 java 命令"
    echo ""
    echo "Java 安装路径: $INSTALL_DIR/jdk21"
  else
    echo "安装过程中出现问题，请检查错误信息"
  fi
}

# 执行主函数
main