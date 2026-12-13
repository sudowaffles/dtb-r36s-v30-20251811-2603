#!/usr/bin/env bash
# Shared install helper. Source it from install*.sh; do not run directly.
#
# Callers must set SCRIPT_PATH and ORIG_ARGS before the first install_file call
# so require_root can re-exec the same script under sudo with the same args.

die() { echo "$*" >&2; exit 1; }

require_root() {
	[ "$(id -u)" -eq 0 ] && return 0

	local -a envs=(CONFIRM=yes)
	[ "${FORCE:-no}" = "yes" ] && envs+=(FORCE=yes)
	exec sudo -n env "${envs[@]}" "${SCRIPT_PATH}" "${ORIG_ARGS[@]}"
}

# install_file <src> <target> [success-hint] [require-target]
install_file() {
	local src="$1" target="$2" hint="${3:-}" require_target="${4:-yes}"
	local stamp

	[ -f "${src}" ] || die "missing: ${src}"
	if [ "${require_target}" = "yes" ] && [ ! -f "${target}" ]; then
		die "missing target: ${target}"
	fi

	stamp="$(date +%Y%m%d-%H%M%S)"

	if [ "${CONFIRM:-no}" != "yes" ]; then
		echo "dry run: not writing to ${target}"
		if [ -f "${target}" ]; then
			echo "would back up to ${target}.bak.${stamp}"
		fi
		echo "would copy $(md5sum "${src}" | cut -d' ' -f1)  ${src} -> ${target}"
		echo "re-run with CONFIRM=yes to install"
		return 0
	fi

	require_root

	if [ -f "${target}" ]; then
		cp "${target}" "${target}.bak.${stamp}"
	fi
	cp "${src}" "${target}"
	sync

	echo "installed ${target}"
	if [ -f "${target}.bak.${stamp}" ]; then
		echo "backup   ${target}.bak.${stamp}"
		md5sum "${target}" "${target}.bak.${stamp}"
	else
		md5sum "${target}"
	fi
	if [ -n "${hint}" ]; then
		echo "${hint}"
	fi
}
