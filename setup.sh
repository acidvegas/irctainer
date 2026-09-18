#!/bin/sh
# IRCtainer - Developed by acidvegas in Python (https://git.supernets.org/acidvegas/irctainer)
# setup.sh

set -e

IMAGE="irctainer"
CONTAINER="irctainer"
BOT_PID="/tmp/ircdocker_bot.pid"

case "${1:-help}" in
	init)
		# give docker its own xfs filesystem with project quotas (run once)
		DOCKER_IMG="/docker.img"
		DOCKER_DIR="/var/lib/docker"

		systemctl stop docker docker.socket
		rm -rf "$DOCKER_DIR"

		apt-get install -y xfsprogs
		truncate -s 200G "$DOCKER_IMG"
		mkfs.xfs "$DOCKER_IMG"
		mkdir -p "$DOCKER_DIR"
		mount -o loop,pquota "$DOCKER_IMG" "$DOCKER_DIR"

		grep -q "$DOCKER_IMG" /etc/fstab || \
			echo "$DOCKER_IMG $DOCKER_DIR xfs loop,pquota 0 0" >> /etc/fstab

		tee /etc/docker/daemon.json >/dev/null <<'CONF'
{
	"storage-driver": "overlay2"
}
CONF
		systemctl start docker
		echo "docker configured with xfs quota support. now run: $0 build"
		;;
	build)
		docker build --network host -t "$IMAGE" .
		echo "image '$IMAGE' built. run with: $0 run"
		;;
	run)
		if [ -f "$BOT_PID" ] && kill -0 "$(cat "$BOT_PID")" 2>/dev/null; then
			echo "bot already running (pid $(cat "$BOT_PID"))"
		else
			python3 irctainer.py &
			echo $! > "$BOT_PID"
			echo "bot started (pid $!)"
		fi
		;;
	stop)
		if [ -f "$BOT_PID" ]; then
			kill "$(cat "$BOT_PID")" 2>/dev/null || true
			rm -f "$BOT_PID"
			echo "bot stopped"
		else
			echo "bot not running"
		fi
		;;
	nuke)
		if [ -f "$BOT_PID" ]; then
			kill "$(cat "$BOT_PID")" 2>/dev/null || true
			rm -f "$BOT_PID"
		fi
		docker rm -f "$CONTAINER" 2>/dev/null || true
		echo "bot and container destroyed"
		;;
	*)
		echo "usage: $0 {init|build|run|stop|nuke}"
		exit 1
		;;
esac