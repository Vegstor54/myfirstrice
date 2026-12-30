#!/bin/bash
# Batch 1: OpenSSH 10.5p1 on LFS 13.1 systemd (commands from BLFS r13.1)
# Run as root: bash s.sh
set -eo pipefail
[ "$EUID" = 0 ] || { echo "run as root"; exit 1; }

U=vegstor
V=10.5p1
TAR=openssh-$V.tar.gz
MD5=a95119f402dfa0166c9dd1237239085c
URL=https://ftp.openbsd.org/pub/OpenBSD/OpenSSH/portable/$TAR

mkdir -p /sources/logs
cd /sources
exec > >(tee /sources/logs/openssh.log) 2>&1

# No CA certificates on LFS yet, so TLS is not verified; md5 from the book is checked instead
if ! echo "$MD5  $TAR" | md5sum -c --status 2>/dev/null; then
  python3 - "$URL" "$TAR" <<'PY'
import ssl, sys, urllib.request
data = urllib.request.urlopen(sys.argv[1], context=ssl._create_unverified_context()).read()
open(sys.argv[2], "wb").write(data)
PY
fi
echo "$MD5  $TAR" | md5sum -c

rm -rf openssh-$V
tar -xf $TAR
cd openssh-$V

install -v -g sys -m700 -d /var/lib/sshd
getent group sshd >/dev/null || groupadd -g 50 sshd
getent passwd sshd >/dev/null || useradd -c 'sshd PrivSep' -d /var/lib/sshd -g sshd -s /bin/false -u 50 sshd

./configure --prefix=/usr                            \
            --sysconfdir=/etc/ssh                    \
            --with-privsep-path=/var/lib/sshd        \
            --with-default-path=/usr/bin             \
            --with-superuser-path=/usr/sbin:/usr/bin \
            --with-pid-dir=/run
make -j"$(nproc)"
make install
install -v -m755 contrib/ssh-copy-id /usr/bin
install -v -m644 contrib/ssh-copy-id.1 /usr/share/man/man1
install -v -m755 -d /usr/share/doc/openssh-$V
install -v -m644 INSTALL LICENCE OVERVIEW README* /usr/share/doc/openssh-$V
cd /sources
rm -rf openssh-$V

# Own unit instead of blfs-systemd-units (that tarball has no checksum in the book)
cat > /etc/systemd/system/sshd.service <<'UNIT'
[Unit]
Description=OpenSSH Daemon
After=network.target

[Service]
ExecStartPre=/usr/bin/ssh-keygen -A
ExecStart=/usr/sbin/sshd -D
ExecReload=/bin/kill -HUP $MAINPID
Restart=always

[Install]
WantedBy=multi-user.target
UNIT

grep -qx 'PermitRootLogin no' /etc/ssh/sshd_config || echo 'PermitRootLogin no' >> /etc/ssh/sshd_config
/usr/sbin/sshd -t
systemctl daemon-reload
systemctl enable sshd
systemctl restart sshd

getent passwd $U >/dev/null || useradd -m -G wheel -s /bin/bash $U
echo "=== password for user $U ==="
passwd $U < /dev/tty > /dev/tty 2>&1

systemctl is-active sshd
ip -4 -br addr
echo "DONE: ssh $U@<ip above>, then su -"
