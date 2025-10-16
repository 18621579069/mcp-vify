#!/bin/bash

# Python 3.13 安装脚本
echo "===== Python 3.13 安装脚本 ====="

# 定义变量
PYTHON_VERSION="3.13.0"
PYTHON_MAJOR_VERSION="3.13"
PYTHON_FILE="Python-${PYTHON_VERSION}.tar.xz"
PYTHON_DOWNLOAD_URL="https://www.python.org/ftp/python/${PYTHON_VERSION}/${PYTHON_FILE}"
INSTALL_DIR="/usr/local"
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
    echo "无法检测操作系统类型，使用通用编译依赖..."
    OS="unknown"
  fi
}

# 安装编译依赖
install_dependencies() {
  echo "正在安装编译依赖..."
  
  case "$OS" in
    ubuntu|debian)
      apt-get update && apt-get install -y \n        build-essential \n        zlib1g-dev \n        libncurses5-dev \n        libgdbm-dev \n        libnss3-dev \n        libssl-dev \n        libreadline-dev \n        libffi-dev \n        libsqlite3-dev \n        wget \n        curl \n        libbz2-dev \n        liblzma-dev \n        tk-dev
      ;;
    centos|rhel|fedora|almalinux|rocky)
      yum groupinstall -y "Development Tools" && \
      yum install -y \n        zlib-devel \n        ncurses-devel \n        gdbm-devel \n        openssl-devel \n        readline-devel \n        libffi-devel \n        sqlite-devel \n        wget \n        curl \n        bzip2-devel \n        xz-devel \n        tk-devel
      ;;
    arch)
      pacman -Syu --noconfirm --needed \n        base-devel \n        zlib \n        ncurses \n        gdbm \n        openssl \n        readline \n        libffi \n        sqlite \n        wget \n        curl \n        bzip2 \n        xz \n        tk
      ;;
    *)
      echo "警告: 未知操作系统，尝试安装基本编译工具"
      # 尝试通用命令
      if command -v apt-get &> /dev/null; then
        apt-get update && apt-get install -y build-essential wget curl
      elif command -v yum &> /dev/null; then
        yum groupinstall -y "Development Tools" && yum install -y wget curl
      else
        echo "请手动安装编译工具: gcc, make, wget, curl 等"
      fi
      ;;
  esac
}

# 下载Python源代码
download_python() {
  echo "正在下载Python ${PYTHON_VERSION}..."
  cd $TMP_DIR
  
  if wget -O "$PYTHON_FILE" "$PYTHON_DOWNLOAD_URL"; then
    echo "Python源代码下载成功"
  else
    echo "错误: Python源代码下载失败，尝试从镜像站点下载..."
    # 尝试从镜像站点下载
    MIRROR_URL="https://mirrors.tuna.tsinghua.edu.cn/python/${PYTHON_VERSION}/${PYTHON_FILE}"
    if wget -O "$PYTHON_FILE" "$MIRROR_URL"; then
      echo "从镜像站点下载成功"
    else
      echo "错误: 所有下载尝试均失败，请手动下载并放置在/tmp目录下"
      exit 1
    fi
  fi
}

# 解压并编译安装
build_install_python() {
  echo "正在解压Python源代码..."
  cd $TMP_DIR
  tar -xf "$PYTHON_FILE"
  cd "Python-${PYTHON_VERSION}"
  
  echo "正在配置Python..."
  ./configure --prefix=$INSTALL_DIR \n    --enable-optimizations \n    --with-lto \n    --enable-shared
  
  echo "正在编译Python..."
  # 使用多核心加速编译
  make -j$(nproc)
  
  echo "正在安装Python..."
  make altinstall
  
  # 修复共享库
  if [ -f "$INSTALL_DIR/lib/libpython${PYTHON_MAJOR_VERSION}.so" ]; then
    echo "正在配置共享库..."
    ldconfig
  fi
}

# 配置环境变量和符号链接
configure_environment() {
  echo "正在配置环境..."
  
  # 创建符号链接
  ln -sf "$INSTALL_DIR/bin/python${PYTHON_MAJOR_VERSION}" "$INSTALL_DIR/bin/python3"
  ln -sf "$INSTALL_DIR/bin/pip${PYTHON_MAJOR_VERSION}" "$INSTALL_DIR/bin/pip3"
  
  # 将安装目录添加到PATH（如果尚未添加）
  if ! grep -q "$INSTALL_DIR/bin" /etc/profile.d/python${PYTHON_MAJOR_VERSION}.sh 2>/dev/null; then
    cat > /etc/profile.d/python${PYTHON_MAJOR_VERSION}.sh << EOF
# Python ${PYTHON_VERSION} Environment Variables
export PATH="$INSTALL_DIR/bin:\$PATH"
EOF
    chmod +x /etc/profile.d/python${PYTHON_MAJOR_VERSION}.sh
  fi
  
  # 立即应用环境变量
  export PATH="$INSTALL_DIR/bin:$PATH"
  
  echo "环境配置完成"
}

# 升级pip和安装常用包
upgrade_pip_and_packages() {
  echo "正在升级pip..."
  python3 -m pip install --upgrade pip
  
  echo "正在安装常用Python包..."
  python3 -m pip install setuptools wheel virtualenv
}

# 验证安装
verify_installation() {
  echo "正在验证Python安装..."
  
  if command -v python${PYTHON_MAJOR_VERSION} &> /dev/null; then
    echo "Python 版本信息:"
    python${PYTHON_MAJOR_VERSION} --version
    echo "pip 版本信息:"
    pip${PYTHON_MAJOR_VERSION} --version
    echo "Python ${PYTHON_VERSION} 安装成功!"
    return 0
  else
    echo "错误: Python 命令未找到，安装可能失败"
    return 1
  fi
}

# 清理临时文件
cleanup() {
  echo "正在清理临时文件..."
  rm -rf "$TMP_DIR/Python-${PYTHON_VERSION}"
  rm -f "$TMP_DIR/$PYTHON_FILE"
  echo "清理完成"
}

# 主函数
main() {
  detect_os
  install_dependencies
  download_python
  build_install_python
  configure_environment
  upgrade_pip_and_packages
  
  if verify_installation; then
    cleanup
    echo ""
    echo "Python ${PYTHON_VERSION} 安装完成!"
    echo "使用方法:"
    echo "1. 对于当前会话: 执行 'source /etc/profile.d/python${PYTHON_MAJOR_VERSION}.sh'"
    echo "2. 对于新会话: 直接使用 python3 或 python${PYTHON_MAJOR_VERSION} 命令"
    echo ""
    echo "Python 安装路径: $INSTALL_DIR/bin/python${PYTHON_MAJOR_VERSION}"
  else
    echo "安装过程中出现问题，请检查错误信息"
  fi
}

# 执行主函数
main