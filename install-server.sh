#!/bin/bash
# 약속의 RPG 서버 + 조종 사이트 설치 (우분투). 다시 실행하면 조종 사이트를 최신 버전으로 바꿉니다.
set -euo pipefail
JAR_URL=https://github.com/qkrquddbs/RPGMOD-dist/releases/download/latest/rpgmod-server-panel.jar
DIR=/opt/rpgmod

[ "$(id -u)" = 0 ] || { echo "관리자 권한이 필요합니다: sudo bash install-server.sh"; exit 1; }
command -v apt-get > /dev/null || { echo "우분투에서만 설치할 수 있습니다."; exit 1; }

echo "[1/3] 자바 21 설치"
apt-get update -q
DEBIAN_FRONTEND=noninteractive apt-get install -y -q openjdk-21-jre-headless curl

echo "[2/3] 조종 사이트 받기"
id rpgmod > /dev/null 2>&1 || useradd --system --home-dir "$DIR" --shell /usr/sbin/nologin rpgmod
install -d -o rpgmod -g rpgmod -m 750 "$DIR"
curl -fsSL "$JAR_URL" -o "$DIR/panel.jar.new"
mv "$DIR/panel.jar.new" "$DIR/panel.jar"

cat > /etc/systemd/system/rpgmod.service <<UNIT
[Unit]
Description=PROMISERPG Minecraft server panel
After=network-online.target
Wants=network-online.target

[Service]
User=rpgmod
WorkingDirectory=$DIR
ExecStart=/usr/lib/jvm/java-21-openjdk-$(dpkg --print-architecture)/bin/java -Xmx256m -Dfile.encoding=UTF-8 -Dstdout.encoding=UTF-8 -jar $DIR/panel.jar $DIR
Restart=always
RestartSec=5
# 끌 때 마크 서버가 월드를 저장할 시간을 줍니다
KillMode=mixed
TimeoutStopSec=150
SuccessExitStatus=143
NoNewPrivileges=yes
ProtectSystem=full
PrivateTmp=yes

[Install]
WantedBy=multi-user.target
UNIT

echo "[3/3] 켜기"
systemctl daemon-reload
systemctl enable -q rpgmod
systemctl restart rpgmod
if command -v ufw > /dev/null && ufw status | grep -q "Status: active"; then
  ufw allow 25565/tcp > /dev/null
  ufw allow 8443/tcp > /dev/null
fi
for _ in $(seq 20); do
  curl -ksf https://127.0.0.1:8443/ > /dev/null && break
  sleep 1
done
systemctl is-active -q rpgmod || { journalctl -u rpgmod -n 20 --no-pager; exit 1; }

echo
echo "설치 끝! 폰이나 PC 브라우저에서 여세요:"
echo "  https://$(hostname -I | awk '{print $1}'):8443   (이 주소가 안 되면 업체 화면에 나온 공인 IP를 쓰세요)"
if [ -f "$DIR/setup-code.txt" ]; then echo "  설정 코드: $(cat "$DIR/setup-code.txt")"; fi
echo "  '연결이 비공개로 설정되어 있지 않습니다' 경고는 이 서버가 직접 만든 인증서라서 나옵니다."
echo "  업체 방화벽에서 TCP 25565(마크)와 8443(조종 사이트)을 열어 주세요."
