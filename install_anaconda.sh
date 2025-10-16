#!/bin/bash

# Anaconda 安装脚本
echo "===== Anaconda 安装脚本 ====="

# 定义变量
ANACONDA_VERSION="2024.02-1"  # Anaconda3-2024.02-1-Linux-x86_64.sh
ANACONDA_FILE="Anaconda3-${ANACONDA_VERSION}-Linux-x86_64.sh"
INSTALL_DIR="/opt/anaconda3"
TMP_DIR="/tmp"

# 定义下载源
ANACONDA_OFFICIAL_URL="https://repo.anaconda.com/archive/${ANACONDA_FILE}"
ANACONDA_MIRROR_URL="https://mirrors.tuna.tsinghua.edu.cn/anaconda/archive/${ANACONDA_FILE}"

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

# 安装必要的依赖
install_dependencies() {
  echo "正在安装必要的依赖..."
  
  case "$OS" in
    ubuntu|debian)
      apt-get update && apt-get install -y wget bzip2
      ;;
    centos|rhel|fedora|almalinux|rocky)
      yum install -y wget bzip2 || dnf install -y wget bzip2
      ;;
    arch)
      pacman -Syu --noconfirm --needed wget bzip2
      ;;
    *)
      echo "警告: 未知操作系统，跳过自动依赖安装"
      echo "请确保系统已安装 wget 和 bzip2"
      ;;
  esac
}

# 下载Anaconda
download_anaconda() {
  echo "正在下载Anaconda..."
  cd $TMP_DIR
  
  # 首先尝试官方源
  if ! wget -O "$ANACONDA_FILE" "$ANACONDA_OFFICIAL_URL"; then
    echo "官方源下载失败，尝试使用镜像源..."
    # 尝试使用镜像源
    if wget -O "$ANACONDA_FILE" "$ANACONDA_MIRROR_URL"; then
      echo "从镜像源下载成功"
    else
      echo "错误: 所有下载尝试均失败，请手动下载Anaconda安装文件"
      echo "官方下载地址: $ANACONDA_OFFICIAL_URL"
      echo "镜像下载地址: $ANACONDA_MIRROR_URL"
      echo "下载后将文件放置在 $TMP_DIR 目录下并重命名为 $ANACONDA_FILE"
      exit 1
    fi
  fi
  
  # 为安装脚本添加执行权限
  chmod +x "$ANACONDA_FILE"
}

# 安装Anaconda
install_anaconda() {
  echo "正在安装Anaconda到 $INSTALL_DIR ..."
  
  # 创建安装目录
  mkdir -p "$INSTALL_DIR"
  
  # 运行安装脚本，使用静默安装模式
  echo "开始执行安装脚本..."
  "$TMP_DIR/$ANACONDA_FILE" -b -p "$INSTALL_DIR"
  
  if [ $? -eq 0 ]; then
    echo "Anaconda安装成功"
    return 0
  else
    echo "错误: Anaconda安装失败"
    return 1
  fi
}

# 配置环境变量
configure_environment() {
  echo "正在配置环境变量..."
  
  # 创建环境变量配置文件
  cat > /etc/profile.d/anaconda.sh << EOF
# Anaconda Environment Variables
export PATH="$INSTALL_DIR/bin:\$PATH"
export CONDA_PREFIX="$INSTALL_DIR"
EOF
  
  # 使配置文件生效
  chmod +x /etc/profile.d/anaconda.sh
  
  # 初始化conda（配置base环境是否自动激活）
  echo "正在初始化conda..."
  "$INSTALL_DIR/bin/conda" init
  
  echo "环境变量已配置"
}

# 配置conda镜像源\configure_conda_mirrors() {
  echo "正在配置conda镜像源..."
  
  # 创建.condarc文件
  cat > ~/.condarc << EOF
channels:
  - defaults
show_channel_urls: true
default_channels:
  - https://mirrors.tuna.tsinghua.edu.cn/anaconda/pkgs/main
  - https://mirrors.tuna.tsinghua.edu.cn/anaconda/pkgs/r
  - https://mirrors.tuna.tsinghua.edu.cn/anaconda/pkgs/msys2
custom_channels:
  conda-forge: https://mirrors.tuna.tsinghua.edu.cn/anaconda/cloud
  msys2: https://mirrors.tuna.tsinghua.edu.cn/anaconda/cloud
  bioconda: https://mirrors.tuna.tsinghua.edu.cn/anaconda/cloud
  menpo: https://mirrors.tuna.tsinghua.edu.cn/anaconda/cloud
  pytorch: https://mirrors.tuna.tsinghua.edu.cn/anaconda/cloud
  pytorch-lts: https://mirrors.tuna.tsinghua.edu.cn/anaconda/cloud
  simpleitk: https://mirrors.tuna.tsinghua.edu.cn/anaconda/cloud
EOF
  
  echo "Conda镜像源配置完成"
}

# 更新conda
update_conda() {
  echo "正在更新conda..."
  # 立即加载环境变量以使用conda命令
  source /etc/profile.d/anaconda.sh
  
  # 更新conda到最新版本
  conda update -n base -c defaults conda -y
  
  echo "Conda更新完成"
}

# 验证安装
verify_installation() {
  echo "正在验证Anaconda安装..."
  
  # 加载环境变量
  source /etc/profile.d/anaconda.sh
  
  if command -v conda &> /dev/null; then
    echo "Conda版本信息:"
    conda --version
    echo "Python版本信息:"
    python --version
    echo "Anaconda安装成功!"
    return 0
  else
    echo "错误: Conda命令未找到，安装可能失败"
    return 1
  fi
}

# 创建用户组和设置权限
setup_permissions() {
  echo "正在设置Anaconda权限..."
  
  # 创建anaconda用户组
  if ! getent group anaconda > /dev/null; then
    groupadd anaconda
  fi
  
  # 设置安装目录权限
  chown -R root:anaconda "$INSTALL_DIR"
  chmod -R 775 "$INSTALL_DIR"
  
  echo "权限设置完成，用户需要加入anaconda组才能使用"
  echo "使用命令: sudo usermod -aG anaconda 用户名"
}

# 清理临时文件
cleanup() {
  echo "正在清理临时文件..."
  rm -f "$TMP_DIR/$ANACONDA_FILE"
  echo "清理完成"
}

# 显示使用说明
display_usage() {
  echo ""
  echo "Anaconda安装完成! 使用说明:"
  echo "1. 对于当前会话，执行以下命令加载环境:"
  echo "   source /etc/profile.d/anaconda.sh"
  echo "2. 对于新用户会话，环境变量会自动加载"
  echo "3. 为用户添加Anaconda访问权限:"
  echo "   sudo usermod -aG anaconda 用户名"
  echo "4. 常用conda命令:"
  echo "   - 创建环境: conda create -n 环境名 python=x.x"
  echo "   - 激活环境: conda activate 环境名"
  echo "   - 退出环境: conda deactivate"
  echo "   - 列出环境: conda env list"
  echo ""
  echo "Anaconda安装路径: $INSTALL_DIR"
}

# 主函数
main() {
  detect_os
  install_dependencies
  download_anaconda
  
  if install_anaconda; then
    configure_environment
    configure_conda_mirrors
    update_conda
    setup_permissions
    cleanup
    
    if verify_installation; then
      display_usage
    else
      echo "警告: 安装过程完成但验证失败，请检查环境配置"
    fi
  else
    echo "错误: Anaconda安装失败，请检查错误信息"
  fi
}

# 执行主函数
main