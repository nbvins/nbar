#!/bin/sh
#
# nbar -- system status for NetBSD.
#

VERSION=1.2.1

PATH=/bin:/sbin:/usr/bin:/usr/sbin:/usr/X11R7/bin
PATH=${PATH}:/usr/pkg/bin:@PREFIX@/bin
LC_NUMERIC=C
export PATH LC_NUMERIC

usage()
{
	cat <<EOF
Usage: ${0##*/} [-b] [-c file] [-f font] [-h] [-i seconds] [-p fields] [-v]
Options:
  -b          Display bar at bottom.
  -c file     Configuration file.
  -f font     Set font.
  -h          Display this help.
  -i seconds  Set refresh interval.
  -p fields   Comma-separated list of fields.
  -v          Display version.
Fields:
  host        Machine name
  wm          Window manager
  desktop     Current desktop and focused window
  cpu         CPU utilisation and temperature
  mem         Physical memory usage
  net         Default-route IPv4 interface and address
  batt        Battery charge and state
  vol         Master volume
  disk        Filesystem usage
  clock       Date and time
EOF
}

version()
{
	printf '%s %s\n' "${0##*/}" "$VERSION"
}

is_uint()
{
	case "$1" in
	''|*[!0-9]*) return 1 ;;
	esac
	[ "${#1}" -le 5 ] &&
	    [ "$1" -ge 1 ] && [ "$1" -le "$2" ]
}

is_color()
{
	case "$1" in
	??????) ;;
	*) return 1 ;;
	esac
	case "$1" in
	*[!0123456789abcdefABCDEF]*) return 1 ;;
	esac
}

is_list()
{
	case "$1" in
	''|,*|*,|*,,*) return 1 ;;
	esac
}

while getopts 'bc:f:hi:p:v' opt
do
	case "$opt" in
	b) opt_bottom=1 ;;
	c) opt_config=$OPTARG ;;
	f) opt_font=$OPTARG ;;
	h) usage; exit 0 ;;
	i) opt_interval=$OPTARG ;;
	p) opt_fields=$OPTARG ;;
	v) version; exit 0 ;;
	\?) usage >&2; exit 1 ;;
	esac
done
shift $((OPTIND - 1))

if [ "$#" -ne 0 ]; then
	usage >&2
	exit 1
fi

if [ "${opt_config+x}" ]; then
	CONFIG=$opt_config
	if [ -z "$CONFIG" ] || [ ! -r "$CONFIG" ]; then
		printf '%s: cannot read configuration file: %s\n' \
		    "${0##*/}" "$CONFIG" >&2
		exit 1
	fi
elif [ -n "${HOME:-}" ] &&
    [ -r "$HOME/.config/nbar/bar.rc" ]; then
	CONFIG=$HOME/.config/nbar/bar.rc
elif [ -r @SYSCONFDIR@/nbar/bar.rc ]; then
	CONFIG=@SYSCONFDIR@/nbar/bar.rc
else
	CONFIG=
fi

if [ -n "$CONFIG" ]; then
	. "$CONFIG" || {
		printf '%s: cannot load configuration: %s\n' \
		    "${0##*/}" "$CONFIG" >&2
		exit 1
	}
fi

NAME=${NAME:-nbar}
FONT=${FONT:-fixed}
HEIGHT=${HEIGHT:-24}
WIDTH=${WIDTH:-1280}
INTERVAL=${INTERVAL:-2}
HOST_FIELDS=${HOST_FIELDS:-vendor,version}
TITLELEN=${TITLELEN:-40}
DISK=${DISK:-/}
BATTERIES=${BATTERIES:-bat0}
MIXER=${MIXER:-outputs.master}
DATEFMT=${DATEFMT:-'%a %H:%M'}
FIELDS=${FIELDS:-host,wm,desktop,cpu,mem,net,batt,vol,disk,clock}
BOTTOM=${BOTTOM:-0}
THEME=${THEME:-default}

BG=${BG:-1C1B19}
FG=${FG:-FCE8C3}
C1=${C1:-FCE8C3}
C2=${C2:-68A8E4}
C3=${C3:-FF5F00}

[ "${opt_bottom+x}" ] && BOTTOM=1
[ "${opt_font+x}" ] && FONT=$opt_font
[ "${opt_interval+x}" ] && INTERVAL=$opt_interval
[ "${opt_fields+x}" ] && FIELDS=$opt_fields

is_uint "$HEIGHT" 1000 || HEIGHT=24
is_uint "$WIDTH" 32768 || WIDTH=1280
is_uint "$INTERVAL" 3600 || INTERVAL=2
is_uint "$TITLELEN" 4096 && [ "$TITLELEN" -ge 4 ] || TITLELEN=40

case "$BOTTOM" in
0|1) ;;
*) BOTTOM=0 ;;
esac

is_color "$BG" || BG=1C1B19
is_color "$FG" || FG=FCE8C3
is_color "$C1" || C1=FCE8C3
is_color "$C2" || C2=68A8E4
is_color "$C3" || C3=FF5F00

if ! is_list "$HOST_FIELDS"; then
	printf '%s: invalid host field list: %s\n' \
	    "${0##*/}" "$HOST_FIELDS" >&2
	exit 1
fi

host_fields=$HOST_FIELDS,

while [ -n "$host_fields" ]
do
	field=${host_fields%%,*}
	host_fields=${host_fields#*,}
	case "$field" in
	vendor|product|version) ;;
	*)
		printf '%s: unknown host field: %s\n' \
		    "${0##*/}" "$field" >&2
		exit 1
		;;
	esac
done

if ! is_list "$BATTERIES"; then
	printf '%s: invalid battery list: %s\n' \
	    "${0##*/}" "$BATTERIES" >&2
	exit 1
fi

batteries=$BATTERIES,

while [ -n "$batteries" ]
do
	battery=${batteries%%,*}
	batteries=${batteries#*,}
	case "$battery" in
	all) ;;
	bat[0-9]*)
		case "${battery#bat}" in
		''|*[!0-9]*)
			printf '%s: invalid battery: %s\n' \
			    "${0##*/}" "$battery" >&2
			exit 1
			;;
		esac
		;;
	*)
		printf '%s: invalid battery: %s\n' \
		    "${0##*/}" "$battery" >&2
		exit 1
		;;
	esac
done

if ! is_list "$FIELDS"; then
	printf '%s: invalid field list: %s\n' \
	    "${0##*/}" "$FIELDS" >&2
	exit 1
fi

fields=$FIELDS,

while [ -n "$fields" ]
do
	field=${fields%%,*}
	fields=${fields#*,}
	case "$field" in
	host|wm|desktop|cpu|mem|net|batt|vol|disk|clock) ;;
	*)
		printf '%s: unknown field: %s\n' \
		    "${0##*/}" "$field" >&2
		exit 1
		;;
	esac
done

for command in lemonbar awk xprop xdpyinfo
do
	if ! command -v "$command" >/dev/null 2>&1; then
		printf '%s: required command not found: %s\n' \
		    "${0##*/}" "$command" >&2
		exit 2
	fi
done

a='#cc'
bg="${a}${BG}"
fg="${a}${FG}"
lb="${a}${C1}"
hi="${a}${C2}"
sp="${a}${C3}"

red="${a}EF2F27"
yellow="${a}FBB829"
green="${a}519F50"

clean()
{
	tr '\012\015\011' '   ' |
	    tr -d '\001-\010\013-\037\177' |
	    sed 's/%{/% {/g'
}

title()
{
	# Force byte-oriented awk, for portability.
	LC_ALL=C awk -v max="$TITLELEN" '
	{
		n = cut = 0

		for (i = 1; i <= length($0); i++) {
			if (substr($0, i, 1) ~ /[\200-\277]/)
				continue
			if (++n == max - 2)
				cut = i - 1
			if (n > max) {
				print substr($0, 1, cut) "..."
				next
			}
		}
		print
	}'
}

has_field()
{
	case ",$FIELDS," in
	*,"$1",*) return 0 ;;
	esac
	return 1
}

if [ -z "${GEOM:-}" ]; then
	dimensions=$(xdpyinfo 2>/dev/null |
	    awk '/dimensions:/ { print $2; exit }')

	width=${dimensions%%x*}
	is_uint "$width" 32768 || width=$WIDTH

	if [ "$BOTTOM" -eq 1 ]; then
		GEOM=${width}x${HEIGHT}
	else
		GEOM=${width}x${HEIGHT}+0+0
	fi
fi

if has_field host; then
	if [ -z "${HOST:-}" ]; then
		host_fields=$HOST_FIELDS,

		while [ -n "$host_fields" ]
		do
			field=${host_fields%%,*}
			host_fields=${host_fields#*,}
			case "$field" in
			vendor) oid=machdep.dmi.system-vendor ;;
			product) oid=machdep.dmi.system-product ;;
			version) oid=machdep.dmi.system-version ;;
			esac

			value=$(sysctl -n "$oid" 2>/dev/null) || continue
			[ -n "$value" ] || continue
			HOST="${HOST}${HOST:+ }${value}"
		done
	fi

	HOST=$(printf '%s\n' "${HOST:-unknown}" | clean)
fi

wm()
{
	wm_id=$(xprop -root -notype \
	    _NET_SUPPORTING_WM_CHECK 2>/dev/null |
	    awk '$NF ~ /^0x[[:xdigit:]]+$/ { print $NF; exit }')

	wm_name=

	if [ -n "$wm_id" ]; then
		wm_check=$(xprop -id "$wm_id" -notype \
		    _NET_SUPPORTING_WM_CHECK 2>/dev/null |
		    awk '{ print $NF }')

		if [ "$wm_check" = "$wm_id" ]; then
			wm_name=$(xprop -id "$wm_id" -notype \
			    _NET_WM_NAME 2>/dev/null |
			    sed -n 's/^[^=]*= "\(.*\)"$/\1/p')
		fi
	fi

	if [ -z "$wm_name" ]; then
		wm_name=$(ps -ax -o ucomm= 2>/dev/null |
		    awk '
			$1 ~ /^(ctwm|twm|cwm|dwm|spectrwm|i3|bspwm|awesome)$/ ||
			$1 ~ /^(xmonad|herbstluftwm|openbox|fluxbox|fvwm)$/ ||
			$1 ~ /^(fvwm3|icewm|jwm|windowmaker|wmaker|pekwm)$/ ||
			$1 ~ /^(9wm|evilwm|2bwm|ratpoison)$/ {
				print $1
				exit
			}')
	fi

	printf '%s\n' "${wm_name:-unknown}" | clean
}

desktop()
{
	desk_id=$(xprop -root -notype \
	    _NET_CURRENT_DESKTOP 2>/dev/null |
	    awk '$NF ~ /^[0-9]+$/ { print $NF; exit }')

	desk_win_id=$(xprop -root -notype \
	    _NET_ACTIVE_WINDOW 2>/dev/null |
	    awk '$NF ~ /^0x[[:xdigit:]]+$/ { print $NF; exit }')

	desk_win=Desktop

	if [ -n "$desk_win_id" ]; then
		desk_win=$(xprop -id "$desk_win_id" \
		    _NET_WM_NAME 2>/dev/null |
		    sed -n 's/^[^=]*= "\(.*\)"$/\1/p')

		if [ -z "$desk_win" ]; then
			desk_win=$(xprop -id "$desk_win_id" \
			    WM_NAME 2>/dev/null |
			    sed -n 's/^[^=]*= "\(.*\)"$/\1/p')
		fi
	fi

	desk_win=$(printf '%s\n' "$desk_win" | clean | title)

	printf '[%s] [%s]' \
	    "${desk_id:-?}" "${desk_win:-Desktop}"
}

cpu()
{
	CPU_LOAD=
	CPU_TEMP=
	CPU_LOAD_COLOR=$fg
	CPU_TEMP_COLOR=$fg

	cpu_data=$(sysctl -n kern.cp_time 2>/dev/null |
	    awk '
		BEGIN {
			expected = "user nice sys intr idle"
			n = split(expected, names, " ")
		}

		{
			for (i = 1; i <= n; i++) {
				if (match($0, names[i] " = [0-9]+") == 0)
					exit

				value = substr($0, RSTART, RLENGTH)
				sub(/^.* = /, "", value)
				counter[i] = value
			}

			printf "%s", counter[1]

			for (i = 2; i <= n; i++)
				printf " %s", counter[i]

			printf "\n"
			exit
		}
	    ')

	IFS=' ' read -r cpu_user cpu_nice cpu_sys \
	    cpu_intr cpu_idle <<EOF
$cpu_data
EOF

	cpu_valid=1

	for value in "$cpu_user" "$cpu_nice" "$cpu_sys" \
	    "$cpu_intr" "$cpu_idle"
	do
		case "$value" in
		''|*[!0-9]*) cpu_valid=0 ;;
		esac
	done

	if [ "$cpu_valid" -eq 1 ]; then
		if [ "${cpu_old_user+x}" ]; then
			CPU_LOAD=$(awk \
			    -v u="$cpu_user" -v n="$cpu_nice" \
			    -v s="$cpu_sys" -v i="$cpu_intr" \
			    -v d="$cpu_idle" \
			    -v ou="$cpu_old_user" \
			    -v on="$cpu_old_nice" \
			    -v os="$cpu_old_sys" \
			    -v oi="$cpu_old_intr" \
			    -v od="$cpu_old_idle" '
				BEGIN {
					du=u-ou
					dn=n-on
					ds=s-os
					di=i-oi
					dd=d-od

					if (du < 0 || dn < 0 || ds < 0 ||
					    di < 0 || dd < 0)
						exit

					busy=du+dn+ds+di
					total=busy+dd

					if (total > 0)
						printf "%.0f\n", busy*100/total
				}
			')
		fi

		cpu_old_user=$cpu_user
		cpu_old_nice=$cpu_nice
		cpu_old_sys=$cpu_sys
		cpu_old_intr=$cpu_intr
		cpu_old_idle=$cpu_idle
	fi

	CPU_TEMP=$(printf '%s\n' "$sensors" | awk '
		$1 ~ /^cpu[0-9]+$/ && $2 == "temperature:" &&
		    $3 ~ /^[0-9]+([.][0-9]+)?$/ {
			if (!found || $3 > max)
				max=$3
			found=1
		}
		END {
			if (found)
				printf "%.0f\n", max
		}
	')

	case "$CPU_LOAD" in
	''|*[!0-9]*) ;;
	*)
		if [ "$CPU_LOAD" -ge 90 ]; then
			CPU_LOAD_COLOR=$red
		elif [ "$CPU_LOAD" -ge 75 ]; then
			CPU_LOAD_COLOR=$yellow
		else
			CPU_LOAD_COLOR=$green
		fi
		;;
	esac

	case "$CPU_TEMP" in
	''|*[!0-9]*) ;;
	*)
		if [ "$CPU_TEMP" -ge 80 ]; then
			CPU_TEMP_COLOR=$red
		elif [ "$CPU_TEMP" -ge 65 ]; then
			CPU_TEMP_COLOR=$yellow
		else
			CPU_TEMP_COLOR=$green
		fi
		;;
	esac
}

mem()
{
	mem_pages=$(vmstat -s | awk '
		$2 == "pages" {
			if ($3 == "active")
				active = $1
			else if ($3 == "wired")
				wired = $1
			else if ($3 == "paging")
				paging = $1
		}
		END {
			if (active == "" || wired == "" || paging == "")
				exit 1
			printf "%.0f\n", active + wired + paging
		}
	') || return

	case "$MEMTOTAL:$PAGESIZE" in
	*[!0-9:]*|:*|*:) return ;;
	esac

	[ "$MEMTOTAL" -gt 0 ] && [ "$PAGESIZE" -gt 0 ] || return

	mem_used=$(($mem_pages * $PAGESIZE))
	mem_gb=1073741824

	MEM=$(awk -v used="$mem_used" -v total="$MEMTOTAL" \
	    -v gb="$mem_gb" '
		BEGIN {
			printf "%.1fG/%.1fG", used / gb, total / gb
		}
	')

	mem_pct=$((mem_used * 100 / MEMTOTAL))

	if [ "$mem_pct" -ge 90 ]; then
		MEM_COLOR=$red
	elif [ "$mem_pct" -ge 75 ]; then
		MEM_COLOR=$yellow
	else
		MEM_COLOR=$green
	fi
}

network()
{
	net_iface=$(route -n get default 2>/dev/null |
	    awk '$1 == "interface:" { print $2; exit }')

	[ -n "$net_iface" ] || return

	net_ip=$(ifconfig "$net_iface" 2>/dev/null |
	    awk '$1 == "inet" { print $2; exit }')

	[ -n "$net_ip" ] && printf '%s %s\n' "$net_iface" "$net_ip"
}

battery()
{
	printf '%s\n' "$sensors" | awk \
	    -v batteries="$BATTERIES" \
	    -v red="$red" \
	    -v yellow="$yellow" \
	    -v green="$green" '
		BEGIN {
			nsel=split(batteries, selection, ",")

			for (i=1; i<=nsel; i++) {
				if (selection[i] == "all")
					all=1
				else
					selected[selection[i]]=1
			}
		}

		/^\[/ {
			section=""

			if ($0 ~ /^\[acpiacad[0-9]+\]$/) {
				section="ac"
				next
			}

			if ($0 ~ /^\[acpibat[0-9]+\]$/) {
				section="bat"
				id=$0
				sub(/^\[acpibat/, "", id)
				sub(/\]$/, "", id)
				ids[++nbat]=id
				next
			}
		}

		section=="ac" && $1=="connected:" {
			ac_seen=1

			if ($2=="TRUE" || $2=="ON")
				ac=1
		}

		section=="bat" && $1=="present:" {
			present[id]=$2
		}

		section=="bat" && $1=="charging:" {
			charging[id]=$2
		}

		section=="bat" && $1=="charge:" &&
		    $NF ~ /^\([0-9]+([.][0-9]+)?%\)$/ {
			value=$NF
			gsub(/[()%]/, "", value)
			charge[id]=int(value+0.5)
		}

		END {
			for (i=1; i<=nbat; i++) {
				id=ids[i]

				if (!all && !(("bat" id) in selected))
					continue

				if (present[id]!="TRUE" && present[id]!="ON")
					continue

				if (!(id in charge))
					continue

				if (charging[id]=="TRUE" || charging[id]=="ON")
					state="CHG"
				else if (!ac_seen)
					state="?"
				else if (ac && charge[id]>=100)
					state="FULL"
				else if (ac)
					state="AC"
				else
					state="DIS"

				if (charge[id] <= 25)
					color=red
				else if (charge[id] <= 50)
					color=yellow
				else
					color=green

				printf "%s(%s) ", output ? " " : "", id
				printf "%%{F%s}%d%%%%", color, charge[id]
				printf " %s", state

				output=1
			}

			if (output)
				printf "\n"
		}'
}

volume()
{
	mixerctl -n "$MIXER" 2>/dev/null | awk -F, '
		NF==1 || NF==2 {
			sum=0
			valid=1

			for (i=1; i<=NF; i++) {
				gsub(/[[:space:]]/, "", $i)

				if ($i !~ /^[0-9]+$/ || $i>255) {
					valid=0
					break
				}

				sum+=$i
			}

			if (valid)
				printf "%.0f%%\n", sum*100/(NF*255)
		}'
}

disk()
{
	df -h "$DISK" 2>/dev/null |
	    awk '
		$1 != "Filesystem" && NF >= 5 {
			printf "%s/%s\n", $3, $2
			exit
		}
	    '
}

clock()
{
	date "+$DATEFMT"
}

add_left()
{
	[ -n "$1" ] || return

	if [ -n "$left" ]; then
		left="${left}  %{F${sp}}|%{F-}"
	fi

	left="${left} $1"
}

add_right()
{
	[ -n "$1" ] || return

	if [ -n "$right" ]; then
		right="${right}  %{F${sp}}|%{F-}"
	fi

	right="${right}${right:+ }$1"
}

statusbar()
{
	left=
	right=

	if has_field cpu || has_field batt; then
		sensors=$(envstat 2>/dev/null)
	else
		sensors=
	fi

	has_field cpu && cpu
	has_field mem && mem

	if has_field desktop; then
		desk=$(desktop)
	fi

	if has_field net; then
		net=$(network | clean)
	fi

	if has_field vol; then
		vol=$(volume)
	fi

	if has_field disk; then
		diskinfo=$(disk | clean)
	fi

	if has_field batt; then
		batt=$(battery)
	fi

	if has_field clock; then
		time=$(clock | clean)
	fi

	if has_field host; then
		add_left "%{F${hi}}${HOST}%{F-}"
	fi

	if has_field wm; then
		add_left "%{F${fg}}${WM}%{F-}"
	fi

	if has_field desktop; then
		add_left "%{F${fg}}${desk}%{F-}"
	fi

	if has_field cpu &&
	    { [ -n "$CPU_LOAD" ] || [ -n "$CPU_TEMP" ]; }; then
		cpu_info=

		if [ -n "$CPU_LOAD" ]; then
			cpu_info="%{F${CPU_LOAD_COLOR}}"
			cpu_info="${cpu_info}$(printf '%3s%%' "$CPU_LOAD")"
		fi

		if [ -n "$CPU_TEMP" ]; then
			cpu_info="${cpu_info}${cpu_info:+ }"
			cpu_info="${cpu_info}%{F${CPU_TEMP_COLOR}}"
			cpu_info="${cpu_info}(${CPU_TEMP}°C)"
		fi

		add_right "%{F${lb}}CPU %{F-}${cpu_info}%{F-}"
	fi

	if has_field mem && [ -n "$MEM" ]; then
		add_right "%{F${lb}}MEM %{F${MEM_COLOR}}${MEM}%{F-}"
	fi

	if has_field net && [ -n "$net" ]; then
		add_right "%{F${fg}}${net}%{F-}"
	fi

	if has_field batt && [ -n "$batt" ]; then
		add_right "%{F${lb}}BAT %{F${fg}}${batt}%{F-}"
	fi

	if has_field vol && [ -n "$vol" ]; then
		vol=${vol%\%}
		add_right "%{F${lb}}VOL%{F-} %{F${fg}}${vol}%"
	fi

	if has_field disk && [ -n "$diskinfo" ]; then
		add_right "%{F${lb}}DISK %{F${fg}}${diskinfo}%{F-}"
	fi

	if has_field clock && [ -n "$time" ]; then
		add_right "%{F${fg}}${time}%{F-}"
	fi

	printf '%%{l}%s%%{c}%%{r}%s\n' "$left" "$right"
}

if has_field wm; then
	WM=$(wm)
fi

if has_field mem; then
	MEMTOTAL=$(sysctl -n hw.physmem64 2>/dev/null)

	case "$MEMTOTAL" in
	''|*[!0-9]*)
		MEMTOTAL=$(sysctl -n hw.physmem 2>/dev/null)
		;;
	esac

	PAGESIZE=$(sysctl -n hw.pagesize 2>/dev/null)
fi

set -- -d

[ "$BOTTOM" -eq 1 ] && set -- "$@" -b

set -- "$@" \
	-n "$NAME" \
	-g "$GEOM" \
	-f "$FONT" \
	-B "$bg"

trap 'exit 0' HUP INT TERM

while :
do
	statusbar
	sleep "$INTERVAL"
done | lemonbar "$@"

status=$?

if [ "$status" -ne 0 ]; then
	printf '%s: lemonbar exited with status %d\n' \
	    "${0##*/}" "$status" >&2
	exit 3
fi

exit 0
